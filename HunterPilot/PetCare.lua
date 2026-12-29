local _, HP = ...
local Call, Number = HP.Call, HP.Number
local options,optionsFor, optionsUntil

local function canEat(id)
    return Call(C_PetInfo and C_PetInfo.CanPetEatItem,id)==true
end

HP.CanFeedItem=canEat

function HP.InvalidatePetFood()
    options=nil
end

function HP.PetFoods()
    local foods, seen = {}, {}
    local containers=C_Container or {}
    if Call(InCombatLockdown)==true or Call(UnitExists,"pet")~=true then return foods end
    local guid=HP.Text(Call(UnitGUID,"pet"))
    local now=HP.Now()
    if options and optionsFor==guid and now<optionsUntil then return options end
    for bag=0,(NUM_BAG_SLOTS or 4) do
        local slots=Number(Call(containers.GetContainerNumSlots,bag)) or 0
        for slot=1,slots do
            local id=Number(Call(containers.GetContainerItemID,bag,slot))
            if id and id>0 and not seen[id] then
                seen[id]=true
                local name=canEat(id) and HP.ItemName(id)
                if name then
                    local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
                    local sell,low
                    if info then
                        local ok,_,_,_,itemLevel,_,_,_,_,_,_,raw=pcall(info,id)
                        if ok then
                            sell=Number(raw)
                            -- a pet turns away food more than thirty levels below its own
                            local level,petLevel=Number(itemLevel),Number(Call(UnitLevel,"pet"))
                            low=level and petLevel and level<petLevel-30 or nil
                        end
                    end
                    foods[#foods+1]={id=id,name=name,low=low,ah=HP.AuctionPrice(id),sell=sell and sell>0 and sell or nil}
                end
            end
        end
    end
    table.sort(foods,function(a,b) return a.name<b.name end)
    options,optionsFor,optionsUntil=foods,guid,now+10
    return foods
end

function HP.SelectPetFood(foods, manualID, auto,protected)
    if not auto then
        for _,item in ipairs(foods) do if item.id==manualID then return item,"manual" end end
        return
    end
    local best, market
    local fitting={}
    for _,item in ipairs(foods) do if not item.low then fitting[#fitting+1]=item end end
    if #fitting>0 then foods=fitting end
    for _,key in ipairs({"ah","sell"}) do
        for _,item in ipairs(foods) do
            if (not protected or not protected[item.id]) and item[key] and (not best or item[key]<best[key]) then
                best=item;market=key
            end
        end
        if best then return best,market end
    end
    for _,item in ipairs(foods) do if not protected or not protected[item.id] then return item,"unknown" end end
end

-- names in the game's key binding window (Bindings.xml)
BINDING_HEADER_HUNTERPILOT="HunterPilot"
BINDING_NAME_HUNTERPILOT_TOGGLE=HP.L("Open or close HunterPilot")
_G["BINDING_NAME_CLICK HunterPilotCare:LeftButton"]=HP.L("Feed pet")
_G["BINDING_NAME_CLICK HunterPilotCare:RightButton"]=HP.L("Mend pet")

function HP.NewPetCare(parent)
    local btn=CreateFrame("Button","HunterPilotCare",parent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
    btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
    btn:SetAttribute("useOnKeyDown",false)
    btn:SetAttribute("spell1",6991)
    btn:SetAttribute("_onstate-feeding",[[
        local food = newstate == "ready" and self:GetAttribute("selected-food")
        self:SetAttribute("target-item1", food or nil)
        self:SetAttribute("type1", food and "spell" or nil)
    ]])
    if RegisterStateDriver then
        RegisterStateDriver(btn,"feeding","[@pet,exists,nodead,nocombat] ready; off")
    end
    return btn
end

function HP.UpdatePetCare(button, pet)
    if Call(InCombatLockdown)==true then return end
    local foods=pet and not pet.dead and HP.PetFoods() or {}
    local choice,market=HP.SelectPetFood(foods,HP.db.petFood,HP.db.autoPetFood,
        HP.db.foodProtection and HP.db.protectedFood)
    local item=choice and ("item:"..choice.id)
    local feed=button:GetAttribute("state-feeding")=="ready" and item or nil
    if button:GetAttribute("selected-food")~=item then button:SetAttribute("selected-food",item) end
    if button:GetAttribute("target-item1")~=feed then
        button:SetAttribute("target-item1",feed)
        button:SetAttribute("type1",feed and "spell" or nil)
    end
    local heal=HP.SpellName(136)
    if heal and button.heal~=heal then
        button:SetAttribute("type2","macro")
        button:SetAttribute("macrotext2","/cast [@pet,exists,nodead] "..heal)
        button.heal=heal
    end
    button.food=choice and choice.name
    button.foodMarket=market
    button.foodPrice=choice and market and choice[market]
    button.noFood=pet and not pet.dead and #foods==0
end
