local _, HP = ...
local L, Call, Text = HP.L, HP.Call, HP.Text

local petLabels={
    known={"Pet knows this rank",.58,.72,.68},
    higher={"Pet already knows rank %d",.58,.72,.68},
    missing={"Matches your pet · rank missing",.55,.88,.65},
    lower={"Upgrade · pet knows rank %d",.55,.88,.65},
    later={"Matches at pet level %d",.96,.75,.42},
    family={"Pet family cannot learn it",.62,.64,.68},
    absent={"No active pet",.62,.64,.68},
    unknown={"Pet compatibility unconfirmed",.62,.64,.68},
}
local relevance={lower=1,missing=1,later=2}
local names={}
for id,beast in pairs(HP.Reference.wildlife) do
    for _,name in pairs({beast.name,beast.de}) do
        local key=HP.Fold(name)
        names[key]=names[key] or {}
        names[key][id]=true
    end
end

local function idByUnit(unit)
    local name=unit and Text(Call(UnitName,unit))
    if not name then return end
    local choices=names[HP.Fold(name)]
    if not choices then return end
    local map=HP.MapPosition()
    local result, localMatch, count, localCount=nil,nil,0,0
    for id in pairs(choices) do
        result,count=id,count+1
        for _,knownMap in ipairs(HP.Reference.wildlife[id].maps) do
            if knownMap==map then localMatch,localCount=id,localCount+1;break end
        end
    end
    if count==1 then return result end
    if localCount==1 then return localMatch end
end

function HP.TamingStatus(creatureID)
    local beast=HP.Reference.wildlife[creatureID]
    if beast and beast.taming=="disputed" then return L("Some ranks have conflicting reports") end
    return L(beast and beast.taming=="empty" and "No teachable abilities observed"
        or "Taming abilities not yet confirmed for this beast")
end

local GOLD,MUTED,WHITE={.94,.82,.54},{.62,.64,.68},{1,1,1}

local function spellIcon(spell)
    local texture=spell and Call(C_Spell and C_Spell.GetSpellTexture,spell)
    return texture and ("|T"..texture..":14:14:0:0|t ") or ""
end

-- how many places of the beast lie on the map the player is on, and on how many maps it lives
local function places(creatureID,beast)
    if not (beast and HP.WildlifePoints) then return end
    local map=HP.MapPosition()
    local here,maps=0,{}
    for _,point in ipairs(HP.WildlifePoints(creatureID,HP.db.observedTames and HP.db.observedTames[creatureID],beast)) do
        maps[point[1]]=true
        if point[1]==map then here=here+1 end
    end
    local count=0
    for _ in pairs(maps) do count=count+1 end
    return here,count
end

-- 2.1: a header with family, level and rarity, value rows in two columns, one row per rank
function HP.AddBeastTooltip(tooltip,creatureID,showMissing)
    if not HP.db.beastTooltips or HP.Reference.excludedBeasts[creatureID] then return end
    -- cached: a tooltip shows on every hover, the pet's spellbook rarely changes
    local ranks=HP.WildRanks(creatureID,true)
    local disputed=HP.Reference.disputed[creatureID]
    local beast=HP.Reference.wildlife[creatureID]
    if not ranks and not disputed and not showMissing and not beast and not HP.Reference.teachers[creatureID] then return end
    tooltip:AddLine(" ")
    local about={}
    if beast and beast.family then about[#about+1]=L(beast.family) end
    if beast and beast.class then about[#about+1]="|cffff8000"..L(beast.class).."|r" end
    tooltip:AddDoubleLine("HunterPilot · "..L("Skills from taming"),table.concat(about," · "),
        GOLD[1],GOLD[2],GOLD[3],MUTED[1],MUTED[2],MUTED[3])
    local speed,source=HP.AttackSpeed(creatureID,beast)
    if speed then
        -- faster than the usual 2.0 in green, slower in orange
        local r,g,b=.70,.73,.76
        if speed<2 then r,g,b=.55,.88,.65 elseif speed>2 then r,g,b=.96,.75,.42 end
        tooltip:AddDoubleLine(L("Attack speed after taming"),HP.AttackSpeedText(speed,source),MUTED[1],MUTED[2],MUTED[3],r,g,b)
    end
    if beast and beast.trait then
        tooltip:AddDoubleLine(L("Innate trait"),L(beast.trait.name).." · "..L("Rank %d"):format(beast.trait.rank),
            MUTED[1],MUTED[2],MUTED[3],.70,.73,.76)
    end
    local here,maps=places(creatureID,beast)
    if here and here>0 then
        tooltip:AddDoubleLine(L("Places on this map"),tostring(here),MUTED[1],MUTED[2],MUTED[3],WHITE[1],WHITE[2],WHITE[3])
    elseif maps and maps>0 then
        tooltip:AddDoubleLine(L("Lives on"),L(maps==1 and "%d map" or "%d maps"):format(maps),MUTED[1],MUTED[2],MUTED[3],WHITE[1],WHITE[2],WHITE[3])
    end
    local pinned,petName=HP.PinnedTameRank(ranks)
    if pinned then
        local goal=L("Taming goal · %s"):format(pinned.name.." · "..L("Rank %d"):format(pinned.rank))
        if petName then goal=goal.." · "..petName end
        tooltip:AddLine(goal,GOLD[1],GOLD[2],GOLD[3],true)
    end
    if not ranks and not disputed then
        tooltip:AddLine(HP.TamingStatus(creatureID),.70,.73,.76,true)
    end
    if ranks then
        table.sort(ranks,function(a,b)
            local first,second=relevance[a.petStatus] or 3,relevance[b.petStatus] or 3
            if first~=second then return first<second end
            if a.name~=b.name then return a.name<b.name end
            return a.rank<b.rank
        end)
    end
    -- one row per rank: white is new for the hunter, grey is already learned
    local learnedSome
    for _,rank in ipairs(ranks or {}) do
        local title=spellIcon(rank.spell)..rank.name.." · "..L("Rank %d"):format(rank.rank)
        if rank.observed then title=title.." · "..L("Own tame") end
        local left=rank.hunterKnown and MUTED or WHITE
        if rank.hunterKnown then title=title.." · "..L("learned");learnedSome=true end
        local colors=petLabels[rank.petStatus]
        local value=rank.petStatus=="later" and rank.level or rank.petRank
        tooltip:AddDoubleLine(title,L(colors[1]):format(value),left[1],left[2],left[3],colors[2],colors[3],colors[4])
    end
    for _,ability in ipairs(disputed or {}) do
        tooltip:AddDoubleLine(spellIcon(ability.spell)..HP.SpellName(ability.spell,ability.name),L("Rank disputed"),
            WHITE[1],WHITE[2],WHITE[3],.96,.75,.42)
    end
    if ranks and #ranks>0 and not learnedSome then
        tooltip:AddLine(L("You have not learned any of these ranks yet"),MUTED[1],MUTED[2],MUTED[3],true)
    end
end

local function addUnit(tooltip,data)
    if not HP.db.beastTooltips or Call(tooltip.IsForbidden,tooltip)==true then return end
    local guid=type(HP.Read(data))=="table" and Text(data.guid)
    local _,unit,displayedGUID=Call(tooltip.GetUnit,tooltip)
    unit=Text(unit)
    guid=guid or Text(displayedGUID)
    if not unit then
        local info=Call(tooltip.GetProcessingTooltipInfo,tooltip)
        if type(info)=="table" then
            local getter=Text(info.getterName)
            if getter=="GetUnit" and type(HP.Read(info.getterArgs))=="table" then
                unit=Text(info.getterArgs[1])
            elseif getter=="GetWorldCursor" then unit="mouseover" end
        end
    end
    if not guid and unit then guid=Text(Call(UnitGUID,unit)) end
    -- A creature GUID carries the NPC ID. Pet and player GUIDs use other formats.
    if not unit then unit=Text(Call(UnitTokenFromGUID,guid)) end
    if unit and Call(UnitPlayerControlled,unit)==true then return end
    local creatureType=unit and Text(Call(UnitCreatureType,unit))
    local id=HP.CreatureID(guid)
    if not id and not guid and (creatureType=="Beast" or creatureType=="Wildtier") then id=idByUnit(unit) end
    if not id then return end
    HP.AddBeastTooltip(tooltip,id,creatureType=="Beast" or creatureType=="Wildtier")
end

function HP.RegisterBeastTooltip()
    local unitType=Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if unitType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        TooltipDataProcessor.AddTooltipPostCall(unitType,addUnit)
    elseif GameTooltip and Call(GameTooltip.HasScript,GameTooltip,"OnTooltipSetUnit") then
        GameTooltip:HookScript("OnTooltipSetUnit",addUnit)
    end
end
