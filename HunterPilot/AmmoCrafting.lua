local _, HP = ...
local Call, Number=HP.Call,HP.Number
local engineering=202
-- Raid ammo schematics are announced but not out yet; until this time they show as "soon".
-- Unix time 1796857200 = 2026-12-10 00:00 CET (update when Blizzard moves the date).
local RAID_RECIPES_AT=1796857200
-- Output item ID -> spell ID, minimum profession skill, optional schematic.
-- Small mapping of facts; see DATA_SOURCES.md.
local recipes={
    [8067]={spell=3920,skill=1}, [8068]={spell=3930,skill=75}, [8069]={spell=3947,skill=125},
    [10512]={spell=12596,skill=210}, [10513]={spell=12621,skill=245},
    [10579]={spell=12719},
    [15997]={spell=19800,skill=285,book=16051},
    [274387]={spell=1293849,skill=300,book=274389,raid=true},
    [274388]={spell=1293850,skill=300,book=274390,raid=true},
}

function HP.PlanAmmoProduct(itemID)
    local recipe,cp=recipes[itemID],CraftPilotPro
    if not (recipe and cp and cp.PlanExternalProduct) or Call(InCombatLockdown)==true then return end
    return Call(cp.PlanExternalProduct,cp,"HunterPilot",itemID,HP.db.ammoRefillGoal,"engineering",recipe.spell)
end

function HP.AuctionPrice(id)
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    local unit=Number(Call(api and api.GetAuctionPriceByItemID,"HunterPilot",id))
    if unit and unit>0 then
        local age=Number(Call(api.GetAuctionAgeByItemID,"HunterPilot",id))
        return unit,age and age>=0 and age or nil
    end
end

local function ownEngineering(api)
    local info=Call(api.GetProfessionInfoBySkillLineID,engineering)
    if type(info)=="table" and Number(info.professionID)==engineering then
        local skill,cap=Number(info.skillLevel),Number(info.maxSkillLevel)
        if cap and cap>0 and skill then return skill end
    end
    if GetProfessions and GetProfessionInfo then
        local a,b=Call(GetProfessions)
        for _, slot in pairs({a,b}) do
            local _,_,skill,_,_,_,id=Call(GetProfessionInfo,slot)
            if Number(id)==engineering then return Number(skill) end
        end
        return false
    end
end

local function foreignBook(api)
    return Call(api.IsTradeSkillLinked)==true or Call(api.IsTradeSkillGuild)==true or Call(api.IsNPCCrafting)==true
end

function HP.CraftingStatus(itemID)
    local recipe=recipes[itemID]
    if not recipe then return end
    local api=C_TradeSkillUI or {}
    local skill=ownEngineering(api)
    local learned
    local native
    if type(skill)=="number" and not foreignBook(api) then
        native=Call(api.GetRecipeInfo,recipe.spell)
        if type(native)=="table" and type(HP.Read(native.learned))=="boolean" then learned=HP.Read(native.learned) end
        if learned==nil and Call(IsPlayerSpell,recipe.spell)==true then learned=true end
    end
    local available=type(native)~="table" or HP.Read(native.disabled)~=true
    local state
    if skill==false then state="noProfession"
    elseif skill==nil then state="check"
    elseif recipe.skill and skill<recipe.skill then state="low"
    elseif learned==true and available then state="learned"
    elseif learned==true then state="disabled"
    elseif learned==false then state="unlearned"
    else state="check" end
    local unit,age=HP.AuctionPrice(itemID)
    local batches
    if state=="learned" then
        local current=Call(api.GetBaseProfessionInfo)
        if type(current)=="table" and Number(current.professionID)==engineering then
            batches=Number(Call(api.GetCraftableCount,recipe.spell))
        end
    end
    local now=Number(Call(GetServerTime)) or Number(Call(time)) or 0
    return {spell=recipe.spell,required=recipe.skill,book=recipe.book,skill=skill,state=state,unit=unit,age=age,
        raid=recipe.raid,soon=recipe.raid and state~="learned" and now<RAID_RECIPES_AT,
        batches=batches,canOpen=state=="learned" and type(api.OpenRecipe)=="function"}
end

function HP.OpenAmmoRecipe(itemID)
    if Call(InCombatLockdown)==true then return false end
    local info=HP.CraftingStatus(itemID)
    if not info or not info.canOpen then return false end
    -- This is called directly from the button click, as required by the game's recipe action.
    C_TradeSkillUI.OpenRecipe(info.spell)
    return true
end

function HP.AmmoLearningTarget(itemID)
    local recipe,cp=recipes[itemID],CraftPilotPro
    if not recipe or not (cp and cp.db and cp.LearnTarget and cp.GoLearn) then return end
    local target=Call(cp.LearnTarget,cp,"engineering",recipe.spell)
    if type(target)=="table" and (target.location or target.kind=="ah") then return target end
end

function HP.AmmoLearningLocation(itemID,target)
    local recipe,cp=recipes[itemID],CraftPilotPro
    if not recipe or not (cp and cp.db) then return end
    local location=target and (target.location or (target.alternativeTo and target.alternativeTo.location))
    if HP.HasLocation(location) then return location end
    local vendors=Call(cp.RecipeVendors,cp,"engineering",recipe.spell)
    if type(vendors)=="table" then
        for _, vendor in ipairs(vendors) do
            if not vendor.restricted and HP.HasLocation(vendor.location) then return vendor.location end
        end
    end
    local teachers=Call(cp.RecipeTeachers,cp,"engineering",recipe.spell)
    local first=type(teachers)=="table" and teachers[1]
    if first and HP.HasLocation(first.location) then return first.location end
end

function HP.GoLearnAmmo(itemID)
    local target=HP.AmmoLearningTarget(itemID)
    local spot=HP.AmmoLearningLocation(itemID,target)
    if spot then return HP.ShowMap(spot,spot.name or (target and target.name)) end
    if Call(InCombatLockdown)==true or not target or target.kind~="ah" then return false end
    return CraftPilotPro:GoLearn("engineering",recipes[itemID].spell)==true
end

function HP.AmmoMaterialPrice(item)
    local cp=CraftPilotPro
    local crafting=item.crafting
    if not (cp and cp.db and crafting and type(crafting.skill)=="number") then return end
    local entries=Call(cp.RecipesMaking,cp,item.id,"engineering",crafting.skill)
    for _,entry in ipairs(type(entries)=="table" and entries or {}) do
        if entry.key=="engineering" and entry.id==crafting.spell then
            local recipe=entry.recipe
            local output=recipe and Number(recipe.yield)
            if not (output and output>0 and type(recipe.mats)=="table" and next(recipe.mats)) then return end
            local total, oldest=0,0
            for id,quantity in pairs(recipe.mats) do
                local price,age=HP.AuctionPrice(id)
                if not (price and Number(quantity) and quantity>0) then return end
                total=total+price*quantity
                oldest=oldest and age and math.max(oldest,age) or nil
            end
            return total/output,oldest
        end
    end
end
