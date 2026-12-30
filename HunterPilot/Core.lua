local addon, HP = ...
local Call, Number = HP.Call, HP.Number
local events=CreateFrame("Frame")
local preparing, active, readJournalPet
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
    "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA",
    "PLAYER_TOTEM_UPDATE",
    "PLAYER_FOCUS_CHANGED", "NAME_PLATE_UNIT_ADDED", "MERCHANT_CLOSED", "PLAYER_MONEY", "SPELL_UPDATE_COOLDOWN",
    "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED_QUIET",
    "PET_INFO_UPDATE", "PET_STABLE_SHOW", "PET_STABLE_UPDATE", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
    "CHAT_MSG_SYSTEM", "CHAT_MSG_COMBAT_XP_GAIN", "GROUP_ROSTER_UPDATE", "PLAYER_LOGOUT", "UPDATE_MOUSEOVER_UNIT",
    "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "CHARACTER_POINTS_CHANGED", "TRAINER_SHOW", "TRAINER_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_LEAVING_WORLD",
}

-- events that can change your talents or your free points
local talentEvents={
    TRAIT_CONFIG_UPDATED=true,TRAIT_NODE_CHANGED=true,PLAYER_TALENT_UPDATE=true,ACTIVE_TALENT_GROUP_CHANGED=true,
    PLAYER_SPECIALIZATION_CHANGED=true,CHARACTER_POINTS_CHANGED=true,PLAYER_LEVEL_UP=true,PLAYER_ENTERING_WORLD=true,SPELLS_CHANGED=true,
}

-- After an update WoW reads new files only when it starts: until then their functions are missing.
local function part(name,...)
    local run=HP[name]
    if run then return run(...) end
end

function HP.Now()
    return Number(Call(GetTime)) or 0
end

function HP.Refresh()
    if not active then return end
    HP.pet=HP.PetSnapshot()
    if readJournalPet then
        HP.RecordJournalPet(HP.pet)
        if HP.db.petGoal and (not HP.db.petGoalHUD or Call(InCombatLockdown)==true) then HP.PetGoalStep(HP.pet) end
        readJournalPet=false
    end
    HP.RememberTame(HP.pet)
    HP.SampleAmmo()
    HP.session=HP.ObserveXP(HP.session,HP.pet,HP.Now())
    HP.TrackLoyalty(HP.pet,HP.session,HP.Now())
    HP.SampleXPRun(HP.pet,HP.Now())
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
    HP.version=Call(C_AddOns and C_AddOns.GetAddOnMetadata,addon,"Version") or "?"
    HunterPilotDB=type(HunterPilotDB)=="table" and HunterPilotDB or {}
    HP.db=HunterPilotDB
    -- 2.4: the cockpit is the window now. Whoever knows the old one is told once how to get it back.
    if HP.db.cockpitHint==nil then
        HP.db.cockpitHint=next(HP.db)~=nil and "chat" or false
        if HP.db.layout=="wow" then HP.db.layout=nil end
    end
    HP.db.training=type(HP.db.training)=="table" and HP.db.training or {}
    HP.db.observedTames=type(HP.db.observedTames)=="table" and HP.db.observedTames or {}
    HP.db.journalStable=type(HP.db.journalStable)=="table" and HP.db.journalStable or {}
    HP.db.journalSpellbooks=type(HP.db.journalSpellbooks)=="table" and HP.db.journalSpellbooks or {}
    HP.db.loyalty=type(HP.db.loyalty)=="table" and HP.db.loyalty or {}
    HP.db.xpJournal=type(HP.db.xpJournal)=="table" and HP.db.xpJournal or {}
    HP.db.attackSpeeds=type(HP.db.attackSpeeds)=="table" and HP.db.attackSpeeds or {}
    if type(HP.db.recordOwnTames)~="boolean" then HP.db.recordOwnTames=true end
    HP.db.vendors=type(HP.db.vendors)=="table" and HP.db.vendors or {}
    HP.db.ammoVendorSpots=type(HP.db.ammoVendorSpots)=="table" and HP.db.ammoVendorSpots or {}
    HP.db.ammoHUD,HP.db.ammoPosition=nil,nil
    for _, key in ipairs({"hud","combatHUD","hawkTimers","lockHUD","lockCombatHUD","lockHawkHUD","minimap",
        "beastTooltips","autoPetFood","ammoStrip","petGoalHUD","portraitMood","aspectBanner","lockAspectBanner","trackingBar","trackingGathering","trackingWarning","petBar"}) do
        if type(HP.db[key])~="boolean" then HP.db[key]=true end
    end
    HP.db.lockTracking=HP.db.lockTracking==true
    HP.db.trackingDetached=HP.db.trackingDetached==true
    HP.db.petBarDetached=HP.db.petBarDetached==true
    HP.db.lockPetBar=HP.db.lockPetBar==true
    HP.db.combatDetached=HP.db.combatDetached==true
    HP.db.hawksDetached=HP.db.hawksDetached==true
    HP.db.advisoriesDetached=HP.db.advisoriesDetached==true
    if type(HP.db.showAdvisories)~="boolean" then HP.db.showAdvisories=true end
    if type(HP.db.lockAdvisories)~="boolean" then HP.db.lockAdvisories=true end
    if type(HP.db.foodProtection)~="boolean" then HP.db.foodProtection=true end
    HP.db.protectedFood=type(HP.db.protectedFood)=="table" and HP.db.protectedFood or {}
    local goal=Number(HP.db.ammoRefillGoal) or 1200
    HP.db.ammoRefillGoal=math.max(1,math.min(9999,math.floor(goal)))
    local warning=Number(HP.db.ammoWarnAt) or 200
    HP.db.ammoWarnAt=math.max(1,math.min(9999,math.floor(warning)))
    HP.db.combatMode=HP.db.combatMode=="both" and "both" or "auto"
    HP.db.cooldownSpells=type(HP.db.cooldownSpells)=="table" and HP.db.cooldownSpells or {}
    for _, entry in ipairs(HP.UtilitySpells) do
        if type(HP.db.cooldownSpells[entry[1]])~="boolean" then HP.db.cooldownSpells[entry[1]]=true end
    end
    for _, option in ipairs(HP.AdvisoryOptions) do
        if type(HP.db[option[1]])~="boolean" then HP.db[option[1]]=true end
    end
    HP.CreateUI()
    HP.CreateTrackingBar()
    HP.CreatePetBar()
    HP.RegisterBeastTooltip()
    part("StartPanels")
    for _, event in ipairs(refreshEvents) do pcall(events.RegisterEvent,events,event) end
    SLASH_HUNTERPILOT1="/hunterpilot"
    SLASH_HUNTERPILOT2="/hpilot"
    SlashCmdList.HUNTERPILOT=function(message) HP.Slash(message) end
    readJournalPet=true
    HP.ObserveAspect()
    HP.ObserveTargetAuras()
    HP.Refresh()
    if HP.db.cockpitHint=="chat" and HP.Cockpit then
        HP.db.cockpitHint=HP.CockpitLayout() and "window" or false
        print("|cffefd08aHunterPilot|r "..HP.L(HP.CockpitLayout() and "New window: the cockpit. /hpilot cockpit brings the old one back."
            or "There is a new window: /hpilot cockpit shows it."))
    end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(_, event, unit, ...)
    if event=="PLAYER_LOGIN" then initialize();return end
    if not active then return end
    if event=="PLAYER_LOGOUT" then
        HP.TrackLoyalty(HP.pet,HP.session,HP.Now())
        HP.SaveXPRun(HP.Now())
        return
    end
    if event=="CHAT_MSG_COMBAT_XP_GAIN" then HP.LoyaltyKill(unit);queueRefresh();return end
    if event=="CHAT_MSG_SYSTEM" then
        if HP.ReadGoalLearnMessage(unit) then queueRefresh() end
        return
    end
    if event=="PLAYER_TOTEM_UPDATE" then HP.RefreshHawkHUD();return end
    if event=="SPELL_UPDATE_COOLDOWN" then HP.InvalidateUtilityCooldowns();return end
    if event=="UNIT_SPELLCAST_SENT" then
        if unit=="player" then HP.StartTameObservation(...) end
        return
    end
    if event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_FAILED_QUIET" then
        local castGUID,spell=...
        if unit=="player" then HP.EndTameObservation(castGUID,spell,false) end
        return
    end
    if event=="UNIT_SPELLCAST_SUCCEEDED" then
        if unit=="player" then
            local castGUID,spell=...
            if HP.EndTameObservation(castGUID,spell,true) then queueRefresh() end
            HP.AdvisoryCast(spell)
            part("BillCast",spell)
            if HP.RecordHawkCast(spell,castGUID) then HP.RefreshHawkHUD() end
        end
        return
    end
    if event=="UNIT_AURA" then
        if unit=="player" then
            HP.ObserveAspect()
            HP.RefreshAspectBanner()
        end
        if unit=="target" then HP.ObserveTargetAuras() end
        HP.ObserveFreezingTrap(unit,...)
        return
    end
    if event=="UPDATE_MOUSEOVER_UNIT" then HP.RecordAttackSpeed("mouseover");return end
    if event=="NAME_PLATE_UNIT_ADDED" then
        HP.ObserveFreezingTrap(unit)
        HP.RecordAttackSpeed(unit)
        return
    end
    if event=="PLAYER_FOCUS_CHANGED" then HP.ObserveFreezingTrap("focus");return end
    if event=="PLAYER_TARGET_CHANGED" then
        HP.ObserveFreezingTrap("target")
        HP.RecordAttackSpeed("target")
        HP.ObserveTargetAuras()
        part("RefreshScan")
    end
    if talentEvents[event] then part("RefreshTalentBar") end
    if event=="PLAYER_LEAVING_WORLD" then HP.leaving=true;return end
    if event=="TRAINER_SHOW" or event=="TRAINER_UPDATE" then part("RecordTrainer") end
    if event=="PLAYER_SWING" then HP.RecordSwing(unit,...);return end
    if event=="PLAYER_STARTED_MOVING" or event=="PLAYER_STOPPED_MOVING" then
        HP.SetMoving(event=="PLAYER_STARTED_MOVING")
        return
    end
    if event=="START_AUTOREPEAT_SPELL" or event=="STOP_AUTOREPEAT_SPELL" then
        HP.SetAutoShot(event=="START_AUTOREPEAT_SPELL")
        return
    end
    if event=="PLAYER_REGEN_DISABLED" and HP.StopDragging then HP.StopDragging() end
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then HP.RefreshAspectBanner() end
    if event=="PLAYER_REGEN_DISABLED" then part("BalanceStart") end
    if event=="PLAYER_REGEN_ENABLED" then part("BalanceEnd") end
    -- Leaving combat with one enemy or the melee range says nothing about auto shot: only its own event ends it.
    if event=="PLAYER_LEAVE_COMBAT" then HP.ResetSwingTimers("melee") end
    if event=="PLAYER_ENTERING_WORLD" then
        HP.leaving=nil
        HP.ResetSwingTimers()
        HP.SetAutoShot(false)
        do
            HP.ResetTameObservation()
            HP.ResetAdvisories()
            HP.ResetHawks()
            HP.SetAmmoMerchant(false)
            local speed=Number(Call(GetUnitSpeed,"player"))
            HP.SetMoving(speed and speed>0)
        end
    elseif event=="PLAYER_EQUIPMENT_CHANGED" and (unit==nil or unit==16 or unit==17 or unit==18) then
        HP.ResetSwingTimers(unit==18 and "ranged" or unit and "melee" or nil)
    end
    if petEvents[event] and unit~=nil and unit~=petEvents[event] then return end
    if event=="UNIT_PET" or event=="PLAYER_ENTERING_WORLD" then HP.session=nil end
    if event=="UNIT_PET" or event=="PET_UI_UPDATE" or event=="SPELLS_CHANGED" or event=="PET_INFO_UPDATE"
        or (event=="CRAFT_UPDATE" and HP.db.petGoal)
        or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then
        readJournalPet=true
    end
    if event=="PET_STABLE_SHOW" or event=="PET_STABLE_UPDATE" then
        HP.RecordJournalStable()
        readJournalPet=true
    end
    if event=="SPELLS_CHANGED" then HP.InvalidateJournalRanks() end
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" or event=="SPELLS_CHANGED" then
        HP.ObserveAspect()
        HP.ObserveTargetAuras()
    end
    if event=="UNIT_PET" or event=="GET_ITEM_INFO_RECEIVED" or event=="BAG_UPDATE_DELAYED" or event=="PLAYER_REGEN_ENABLED" then
        HP.InvalidatePetFood()
    end
    if event=="CRAFT_SHOW" or event=="CRAFT_UPDATE" then HP.RecordTraining() end
    if event=="BAG_UPDATE_DELAYED" or event=="PLAYER_EQUIPMENT_CHANGED" then part("WatchAmmo") end
    if event=="MERCHANT_SHOW" then
        HP.SetAmmoMerchant(true)
        -- the vendor's list needs a moment
        if C_Timer and C_Timer.After then C_Timer.After(.5,function() part("CheckFoodVendor") end) end
    end
    if event=="MERCHANT_CLOSED" then HP.SetAmmoMerchant(false) end
    if event=="MERCHANT_SHOW" or event=="MERCHANT_UPDATE" then HP.RecordMerchant() end
    if event=="MERCHANT_SHOW" or event=="MERCHANT_UPDATE" or event=="PLAYER_MONEY"
        or event=="BAG_UPDATE_DELAYED" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="ITEM_DATA_LOAD_RESULT"
        or event=="PLAYER_REGEN_ENABLED" then HP.RefreshAmmoRefill() end
    queueRefresh()
end)
