local _, HP = ...
local Call, Number, Text = HP.Call, HP.Number, HP.Text

-- Which spells the enemies around you use. ForeverDB knows none for the new
-- enemies of Forever, so HunterPilot writes down what it can see:
--   casts of your target and of nameplates, as far as the game shows them,
--   and after a fight the damage you and your group took, from the game's own
--   damage meter. The meter names the attacker, the units seen give the number.
local MELEE = 6603

local names = {}       -- enemy name = npc, from the units seen
local counted = {}     -- casts already written down: START and SUCCEEDED, target and nameplate
local done             -- newest meter session already read
local pending

local function stats()
    if type(HP.db.learnStats) ~= "table" then HP.db.learnStats = { casts = 0, hidden = 0, hits = 0, unnamed = 0 } end
    return HP.db.learnStats
end

local function note(npc, name, spell)
    if type(HP.db.learned) ~= "table" then HP.db.learned = {} end
    local entry = HP.db.learned[npc] or { spells = {} }
    HP.db.learned[npc] = entry
    entry.name = name or entry.name
    entry.spells[spell] = (entry.spells[spell] or 0) + 1
end

local function see(unit)
    if Call(UnitCanAttack, "player", unit) ~= true or Call(UnitPlayerControlled, unit) == true then return end
    local npc, name = HP.NpcID(unit), Text(Call(UnitName, unit))
    if npc and name then names[name] = npc end
    return npc, name
end

local function cast(unit, guid, spell)
    unit = Text(unit)
    if not unit or not (unit == "target" or unit:find("^nameplate")) then return end
    local npc, name = see(unit)
    if not npc then return end
    spell, guid = Number(spell), Text(guid)
    if not spell then stats().hidden = stats().hidden + 1 return end
    if spell == MELEE or guid and counted[guid] then return end
    if guid then counted[guid] = true end
    stats().casts = stats().casts + 1
    note(npc, name, spell)
end

----------------------------------------------------------------------
-- the damage meter, readable once the fight is over
----------------------------------------------------------------------

local function sessions()
    local list = Call(C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions)
    return type(list) == "table" and list or {}
end

local function newest()
    local top = 0
    for _, session in ipairs(sessions()) do top = math.max(top, Number(session.sessionID) or 0) end
    return top
end

-- you and everybody else in the session who was hit
local function victims(id, kind)
    local me = Text(Call(UnitGUID, "player"))
    local list, known = {}, {}
    local function add(guid)
        if guid and not known[guid] then known[guid] = true list[#list + 1] = guid end
    end
    add(me)
    local session = Call(C_DamageMeter.GetCombatSessionFromID, id, kind)
    local sources = type(session) == "table" and HP.Read(session.combatSources)
    for _, source in ipairs(type(sources) == "table" and sources or {}) do add(Text(source.sourceGUID)) end
    return list
end

local function readSession(id, kind)
    local found, fresh = false, {}
    for _, guid in ipairs(victims(id, kind)) do
        local taken = Call(C_DamageMeter.GetCombatSessionSourceFromID, id, kind, guid)
        local spells = type(taken) == "table" and HP.Read(taken.combatSpells)
        for _, line in ipairs(type(spells) == "table" and spells or {}) do
            local spell, detail = Number(line.spellID), HP.Read(line.combatSpellDetails)
            local name = type(detail) == "table" and Text(detail.unitName) or Text(line.creatureName)
            if spell and spell > 0 then
                found = true
                if spell ~= MELEE and name then
                    local npc = names[name]
                    local key = npc and npc .. ":" .. spell
                    if not npc then stats().unnamed = stats().unnamed + 1
                    elseif not fresh[key] then
                        fresh[key] = true
                        stats().hits = stats().hits + 1
                        note(npc, name, spell)
                    end
                end
            end
        end
    end
    return found
end

-- The numbers may take a few seconds to show; a new fight hides them again, then
-- its end reads both.
local function readMeter(tries)
    pending = nil
    if not HP.db.learnEnemies or Call(InCombatLockdown) == true then return end
    local kind = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageTaken
    if not kind or not C_DamageMeter then return end
    local top = newest()
    if top < (done or 0) then done = 0 end -- the meter was reset
    local found = top <= (done or 0)
    for _, session in ipairs(sessions()) do
        local id = Number(session.sessionID)
        if id and id > (done or 0) then found = readSession(id, kind) or found end
    end
    if not found and tries < 4 and C_Timer and C_Timer.After then
        pending = true
        C_Timer.After(2, function() readMeter(tries + 1) end)
        return
    end
    done = top
end

----------------------------------------------------------------------
-- what is known so far
----------------------------------------------------------------------

-- names of the spells seen from this enemy, the most frequent first
function HP.LearnedSpells(npc)
    local entry = type(HP.db.learned) == "table" and HP.db.learned[npc]
    local list = {}
    for spell, count in pairs(entry and entry.spells or {}) do
        list[#list + 1] = { name = HP.SpellName(spell, "#" .. spell), count = count }
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    local out, twice = {}, {}
    for _, line in ipairs(list) do
        if not twice[line.name] then twice[line.name] = true out[#out + 1] = line.name end
    end
    return out
end

function HP.LearnedCount()
    local enemies = 0
    for _ in pairs(type(HP.db.learned) == "table" and HP.db.learned or {}) do enemies = enemies + 1 end
    return enemies
end

local frame
function HP.StartLearning()
    if frame then return end
    done = newest() -- older fights: nobody knows who the names belong to
    frame = CreateFrame("Frame", "HunterPilotLearn")
    for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED",
        "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "PLAYER_REGEN_ENABLED" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    frame:SetScript("OnEvent", function(_, event, unit, guid, spell)
        if not HP.db.learnEnemies then return end
        if event == "PLAYER_TARGET_CHANGED" then see("target")
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            if Text(unit) then see(unit) end
        elseif event == "PLAYER_REGEN_ENABLED" then
            counted = {}
            if not pending and C_Timer and C_Timer.After then
                pending = true
                C_Timer.After(1.5, function() readMeter(1) end)
            end
        else cast(unit, guid, spell) end
    end)
end
