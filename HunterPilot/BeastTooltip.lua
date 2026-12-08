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

function HP.AddBeastTooltip(tooltip,creatureID,showMissing)
    if not HP.db.beastTooltips or HP.Reference.excludedBeasts[creatureID] then return end
    -- cached: a tooltip shows on every hover, the pet's spellbook rarely changes
    local ranks=HP.WildRanks(creatureID,true)
    local disputed=HP.Reference.disputed[creatureID]
    local beast=HP.Reference.wildlife[creatureID]
    if not ranks and not disputed and not showMissing and not beast and not HP.Reference.teachers[creatureID] then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("HunterPilot · "..L("Skills from taming"),.94,.82,.54)
    local speed,source=HP.AttackSpeed(creatureID,beast)
    if speed then
        -- faster than the usual 2.0 in green, slower in orange
        local r,g,b=.70,.73,.76
        if speed<2 then r,g,b=.55,.88,.65 elseif speed>2 then r,g,b=.96,.75,.42 end
        tooltip:AddLine(L("Attack speed after taming · %s"):format(HP.AttackSpeedText(speed,source)),r,g,b,true)
    end
    local pinned,petName=HP.PinnedTameRank(ranks)
    if pinned then
        local goal=L("Taming goal · %s"):format(pinned.name.." · "..L("Rank %d"):format(pinned.rank))
        if petName then goal=goal.." · "..petName end
        tooltip:AddLine(goal,.94,.82,.54,true)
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
    for _,rank in ipairs(ranks or {}) do
        local title=rank.name.." · "..L("Rank %d"):format(rank.rank)
        if rank.observed then title=title.." · "..L("Own tame") end
        local hunter=L(rank.hunterKnown and "Hunter knows this rank" or "Hunter knowledge not confirmed")
        local colors=petLabels[rank.petStatus]
        local value=rank.petStatus=="later" and rank.level or rank.petRank
        local pet=L(colors[1]):format(value)
        local hunterGreen=rank.hunterKnown and .85 or .71
        tooltip:AddDoubleLine(title,pet,1,1,1,colors[2],colors[3],colors[4])
        tooltip:AddLine(hunter,.57,hunterGreen,.65,true)
    end
    for _,ability in ipairs(disputed or {}) do
        tooltip:AddLine(HP.SpellName(ability.spell,ability.name).." · "..L("Rank disputed"),.96,.75,.42,true)
    end
    if beast and beast.trait then
        tooltip:AddLine(L(beast.trait.name).." · "..L("Rank %d"):format(beast.trait.rank).." · "..L("Innate trait"),.70,.73,.76,true)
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
