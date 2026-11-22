local addon, HP = ...
local Call, Number = HP.Call, HP.Number
local events=CreateFrame("Frame")
local preparing, active
local petEvents={
    UNIT_PET="player",UNIT_LEVEL="pet",UNIT_HAPPINESS="pet",
    UNIT_NAME_UPDATE="pet",UNIT_POWER_UPDATE="pet",UNIT_FLAGS="pet",UNIT_HEALTH="pet",UNIT_MAXHEALTH="pet",UNIT_MAXPOWER="pet",
    UNIT_RANGEDDAMAGE="player",
}
local refreshEvents={
    "UNIT_PET", "UNIT_PET_EXPERIENCE", "UNIT_LEVEL", "UNIT_HAPPINESS", "UNIT_NAME_UPDATE",
    "UNIT_POWER_UPDATE", "UNIT_FLAGS", "PET_UI_UPDATE", "PET_BAR_UPDATE", "SPELLS_CHANGED", "PET_SPELL_POWER_UPDATE",
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_LEVEL_UP", "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
    "CRAFT_SHOW", "CRAFT_UPDATE", "MERCHANT_SHOW", "MERCHANT_UPDATE", "AUCTION_HOUSE_SHOW", "UNIT_RANGEDDAMAGE",
    "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "PLAYER_SWING", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL", "PLAYER_LEAVE_COMBAT",
    "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING",
}

function HP.Now()
    return Number(Call(GetTime)) or 0
end

function HP.Refresh()
    if not active then return end
    HP.pet=HP.PetSnapshot()
    HP.SampleAmmo()
    HP.session=HP.ObserveXP(HP.session,HP.pet,HP.Now())
    HP.Render()
end

local function queueRefresh()
    if preparing then return end
    preparing=true
    local function refresh()
        preparing=false
        HP.Refresh()
    end
    if C_Timer and C_Timer.After then C_Timer.After(.12,refresh) else refresh() end
end

local function initialize()
    if active then return end
    local _, class=Call(UnitClass,"player")
    if class~="HUNTER" then return end
    active=true
    HP.version=Call(C_AddOns and C_AddOns.GetAddOnMetadata,addon,"Version") or "0.3.6"
    HunterPilotDB=type(HunterPilotDB)=="table" and HunterPilotDB or {}
    HP.db=HunterPilotDB
    HP.db.training=type(HP.db.training)=="table" and HP.db.training or {}
    HP.db.vendors=type(HP.db.vendors)=="table" and HP.db.vendors or {}
    HP.db.ammoVendorSpots=type(HP.db.ammoVendorSpots)=="table" and HP.db.ammoVendorSpots or {}
    HP.db.ammoHUD,HP.db.ammoPosition=nil,nil
    for _, key in ipairs({"hud","combatHUD","lockHUD","lockCombatHUD","minimap","beastTooltips","autoPetFood"}) do
        if type(HP.db[key])~="boolean" then HP.db[key]=true end
    end
    HP.db.combatDetached=HP.db.combatDetached==true
    HP.CreateUI()
    HP.RegisterBeastTooltip()
    for _, event in ipairs(refreshEvents) do pcall(events.RegisterEvent,events,event) end
    SLASH_HUNTERPILOT1="/hunterpilot"
    SLASH_HUNTERPILOT2="/hpilot"
    SlashCmdList.HUNTERPILOT=function() HP.Toggle() end
    HP.Refresh()
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(_, event, unit, ...)
    if event=="PLAYER_LOGIN" then initialize();return end
    if not active then return end
    if event=="PLAYER_SWING" then HP.RecordSwing(unit,...);return end
    if event=="PLAYER_STARTED_MOVING" or event=="PLAYER_STOPPED_MOVING" then
        HP.SetMoving(event=="PLAYER_STARTED_MOVING")
        return
    end
    if event=="START_AUTOREPEAT_SPELL" or event=="STOP_AUTOREPEAT_SPELL" then
        HP.SetAutoShot(event=="START_AUTOREPEAT_SPELL")
        return
    end
    if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_LEAVE_COMBAT" or event=="PLAYER_ENTERING_WORLD" then
        HP.ResetSwingTimers()
        HP.SetAutoShot(false)
        if event=="PLAYER_ENTERING_WORLD" then
            local speed=Number(Call(GetUnitSpeed,"player"))
            HP.SetMoving(speed and speed>0)
        end
    elseif event=="PLAYER_EQUIPMENT_CHANGED" and (unit==nil or unit==16 or unit==17 or unit==18) then
        HP.ResetSwingTimers()
    end
    if petEvents[event] and unit~=nil and unit~=petEvents[event] then return end
    if event=="UNIT_PET" or event=="PLAYER_ENTERING_WORLD" then HP.session=nil end
    if event=="UNIT_PET" or event=="GET_ITEM_INFO_RECEIVED" or event=="BAG_UPDATE_DELAYED" or event=="PLAYER_REGEN_ENABLED" then
        HP.InvalidatePetFood()
    end
    if event=="CRAFT_SHOW" or event=="CRAFT_UPDATE" then HP.RecordTraining() end
    if event=="MERCHANT_SHOW" or event=="MERCHANT_UPDATE" then HP.RecordMerchant() end
    queueRefresh()
end)
