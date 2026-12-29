local _, HP = ...
local L, Call, Text = HP.L, HP.Call, HP.Text

-- short on purpose: the right column decides how wide the whole tooltip gets
local petLabels={
    known={"has it already",.58,.72,.68},
    higher={"has rank %d already",.58,.72,.68},
    missing={"new for your pet",.55,.88,.65},
    lower={"Upgrade · has rank %d",.55,.88,.65},
    later={"from pet level %d",.96,.75,.42},
    family={"not for its family",.62,.64,.68},
    unknown={"fit unknown",.62,.64,.68},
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
    return texture and ("|T"..texture..":0:0:0:0:64:64:5:59:5:59|t ") or ""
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

-- where it lives, in one short piece
local function whereText(creatureID,beast)
    local here,maps=places(creatureID,beast)
    if here and here>0 then return L(here==1 and "%d place here" or "%d places here"):format(here) end
    if maps and maps>0 then return L(maps==1 and "on %d map" or "on %d maps"):format(maps) end
end

local function speedText(creatureID,beast)
    local speed=HP.AttackSpeed(creatureID,beast)
    if not speed then return end
    local text=HP.AttackSpeedText(speed)
    -- 2.0 is the usual speed: faster in green, slower in orange
    if speed<2 then text="|cff8ce0a6"..text.."|r" elseif speed>2 then text="|cfff5bf6b"..text.."|r" end
    return L("Attack speed %s"):format(text)
end

-- family first, then what you can learn from it, the rest in one quiet line below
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
    tooltip:AddDoubleLine("HunterPilot",table.concat(about," · "),
        GOLD[1],GOLD[2],GOLD[3],WHITE[1],WHITE[2],WHITE[3])
    local pinned,petName=HP.PinnedTameRank(ranks)
    if pinned then
        local goal=L("Taming goal · %s"):format(pinned.name.." · "..L("Rank %d"):format(pinned.rank))
        if petName then goal=goal.." · "..petName end
        tooltip:AddLine(goal,GOLD[1],GOLD[2],GOLD[3],true)
    end
    if not ranks and not disputed then
        tooltip:AddLine(HP.TamingStatus(creatureID),MUTED[1],MUTED[2],MUTED[3],true)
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
    for _,rank in ipairs(ranks or {}) do
        local title=spellIcon(rank.spell)..rank.name.." · "..L("Rank %d"):format(rank.rank)
        if rank.hunterKnown then title=title.." · "..L("learned") end
        local left=rank.hunterKnown and MUTED or WHITE
        local label=petLabels[rank.petStatus]
        if label then
            local value=rank.petStatus=="later" and rank.level or rank.petRank
            tooltip:AddDoubleLine(title,L(label[1]):format(value),left[1],left[2],left[3],label[2],label[3],label[4])
        else
            -- without a pet there is nothing to compare
            tooltip:AddLine(title,left[1],left[2],left[3])
        end
    end
    for _,ability in ipairs(disputed or {}) do
        tooltip:AddDoubleLine(spellIcon(ability.spell)..HP.SpellName(ability.spell,ability.name),L("rank unclear"),
            WHITE[1],WHITE[2],WHITE[3],.96,.75,.42)
    end
    if beast and beast.trait then
        tooltip:AddDoubleLine(L(beast.trait.name).." · "..L("Rank %d"):format(beast.trait.rank),L("innate"),
            WHITE[1],WHITE[2],WHITE[3],MUTED[1],MUTED[2],MUTED[3])
    end
    local speed,where=speedText(creatureID,beast),whereText(creatureID,beast)
    if speed and where then
        tooltip:AddDoubleLine(speed,where,MUTED[1],MUTED[2],MUTED[3],MUTED[1],MUTED[2],MUTED[3])
    elseif speed or where then
        tooltip:AddLine(speed or where,MUTED[1],MUTED[2],MUTED[3])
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
