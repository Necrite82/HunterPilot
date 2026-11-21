local _, HP = ...
local L, Call, Text = HP.L, HP.Call, HP.Text

local petLabels={
    known="Pet knows this rank",
    missing="Pet lacks this rank",
    family="Pet family cannot learn it",
    absent="No active pet",
    unknown="Pet spellbook unavailable",
}

function HP.AddBeastTooltip(tooltip,creatureID,showMissing)
    if not HP.db.beastTooltips then return end
    local ranks=HP.WildRanks(creatureID)
    if not ranks and not showMissing and not HP.Reference.teachers[creatureID] then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("HunterPilot · "..L("Skills from taming"),.94,.82,.54)
    if not ranks then
        tooltip:AddLine(L("No taming abilities recorded for this beast"),.70,.73,.76,true)
        return
    end
    for _,rank in ipairs(ranks) do
        tooltip:AddLine(rank.name.." · "..L("Rank %d"):format(rank.rank),1,1,1,true)
        local hunter=L(rank.hunterKnown and "Hunter knows this rank" or "Hunter knowledge not confirmed")
        local pet=rank.petStatus=="lower" and L("Pet only knows rank %d"):format(rank.petRank) or L(petLabels[rank.petStatus])
        local hunterGreen=rank.hunterKnown and .85 or .71
        local petGreen=rank.petStatus=="known" and .85 or .71
        tooltip:AddDoubleLine(hunter,pet,.57,hunterGreen,.65,.57,petGreen,.65)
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
    local id=guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if not id then return end
    if not unit then unit=Text(Call(UnitTokenFromGUID,guid)) end
    if unit and Call(UnitPlayerControlled,unit)==true then return end
    local creatureType=unit and Text(Call(UnitCreatureType,unit))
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
