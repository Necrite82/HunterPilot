-- Talents, trainer, class quests, enemy scan, warnings and fight report.
-- run.lua calls this with its simulated client.
local HP, handler, frames = ...
local L = HP.L

local function row(title)
    for _, frame in ipairs(frames) do
        local label = rawget(frame, "title")
        if type(label) == "table" and label.text == title and frame:IsVisible() and frame.scripts.OnClick then return frame end
    end
end
local function has(text)
    for _, frame in ipairs(frames) do
        if frame.objectType == "FontString" and frame:IsVisible() and type(frame.text) == "string" and frame.text:find(text, 1, true) then return true end
    end
end

local clock, waiting = 5000, {}
local combat, level, race, group, target = false, 14, 4, 1, nil
local known, ranks, free, done, log = {}, {}, 5, {}, {}
local petAlive, petHealth, petExists = true, 600, true
local sounds, lines = 0, {}

GetTime = function() return clock end
C_Timer = { After = function(_, run) waiting[#waiting + 1] = run end }
local function settle()
    for _ = 1, 12 do
        local now = waiting
        waiting = {}
        for _, run in ipairs(now) do run() end
    end
end
PlaySound = function() sounds = sounds + 1 end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) lines[#lines + 1] = text end }
InCombatLockdown = function() return combat end
UnitAffectingCombat = InCombatLockdown
UnitLevel = function(unit) return unit == "pet" and 12 or level end
UnitRace = function() return "Nachtelf", "NightElf", race end
UnitFactionGroup = function() return "Alliance" end
UnitExists = function(unit) return unit == "pet" and petExists or unit == "target" and target ~= nil end
UnitGUID = function(unit)
    if unit == "player" then return "Player-1" end
    if unit == "target" then return target and ("Creature-0-1-1-1-" .. target .. "-00001") end
    return petExists and "Pet-9" or nil
end
UnitCanAttack = function() return target ~= nil end
UnitIsDeadOrGhost = function(unit) return unit == "pet" and not petAlive end
UnitHealth = function() return petHealth end
UnitHealthMax = function() return 600 end
IsMounted = function() return false end
IsPlayerSpell = function(id) return known[id] == true end
C_SpecializationInfo = { GetActiveSpecGroup = function() return group end }
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
    GetNodeInfo = function(_, node) return { ranksPurchased = ranks[node] or 0 } end,
    GetTreeCurrencyInfo = function() return { { quantity = free } } end,
}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return done[id] == true end,
    GetLogIndexForQuestID = function(id) return log[id] and 1 or 0 end,
}
known[883] = true
HP.db.layout = nil

-- every build spends 51 points, never more than a talent takes, and in an order the game allows
assert(#HP.TalentBuilds == 10)
for _, build in ipairs(HP.TalentBuilds) do
    local spent, trees = {}, {}
    assert(#build.order == 51, build.key)
    for _, node in ipairs(build.order) do
        local talent = assert(HP.Talents[node], build.key)
        assert((trees[talent.section] or 0) >= (talent.tier - 1) * 5, "Row too early in " .. build.key)
        if talent.requires then assert(spent[talent.requires] == HP.Talents[talent.requires].max, "Prerequisite in " .. build.key) end
        spent[node] = (spent[node] or 0) + 1
        trees[talent.section] = (trees[talent.section] or 0) + 1
        assert(spent[node] <= talent.max, build.key)
    end
    assert(L(build.name) ~= build.name and build.source ~= "", "Name and source of " .. build.key)
end

-- skill path: the bar, the page and a build for each talent group
handler(nil, "TRAIT_CONFIG_UPDATED")
local bar = HunterPilotTalentBar
assert(bar:IsShown() and bar.count.text == "5" and HP.ActiveBuild().key == "bm-leveling")
local first = HP.ActiveBuild().order[1]
assert(bar.spell == HP.Talents[first].spell)
ranks[first] = HP.Talents[first].max
free = 0
handler(nil, "TRAIT_CONFIG_UPDATED")
assert(not bar:IsShown(), "Nothing to spend, nothing to show")
HP.db.talentBarAlways = true
HP.RefreshTalentBar()
assert(bar:IsShown() and bar.spell ~= HP.Talents[first].spell and bar.count.text == "")
HP.db.talentBarAlways = false
HP.Open("talents")
assert(row("Talent-Builds") and row("Plan: Tierherrschaft · Leveln 31/20") and has("als Nächstes"))
local other = row("Treffsicherheit · Leveln 5/46")
other.control.scripts.OnClick(other.control)
assert(HP.ActiveBuild().key == "mm-leveling")
group = 2
handler(nil, "ACTIVE_TALENT_GROUP_CHANGED")
assert(HP.ActiveBuild().key == "bm-leveling", "The second talent group has a build of its own")
group = 1
assert(HP.ActiveBuild().key == "mm-leveling")
assert(HP.OffBuild(HP.BuildByKey("mm-leveling"), { ranks = { [first] = 5 } }) >= 0)
assert(HunterPilotAreaTab7, "Seven tabs")
do
    local width = 0
    for index = 1, 7 do width = width + 108 * _G["HunterPilotAreaTab" .. index]:GetScale() end
    assert(width <= 626, "All tabs fit below the window")
end

-- trainer: ranks above the ones you have, talent spells only with the talent
do
    known[1978], known[13549] = true, true
    local now, soon = HP.TrainerList(4)
    local function rank(list, name)
        for _, line in ipairs(list) do if line.entry.name == name then return line.rank end end
    end
    assert(not rank(now, "Serpent Sting") and rank(soon, "Serpent Sting") == 3, "Level 18 comes within four levels")
    assert(HP.SpellEntry("Aimed Shot").ranks[1][2] == 20 and not HP.SpellEntry("Aimed Shot").talent, "Every hunter learns it at 20")
    assert(rank(now, "Arcane Shot") == 1 and not rank(now, "Counterattack") and not rank(now, "Aimed Shot"))
    GetNumTrainerServices = function() return 1 end
    GetTrainerServiceInfo = function() return HP.SpellName(3044) or "x", "available", 1, 6, "" end
    GetTrainerServiceCost = function() return 100 end
    local name = C_Spell.GetSpellName
    C_Spell.GetSpellName = function(id) return id == 3044 and "Arkaner Schuss" or name(id) end
    handler(nil, "TRAINER_SHOW")
    assert(HP.db.trainerCosts["Arkaner Schuss|"] == 100)
    HP.Open("trainer")
    assert(has("Arkaner Schuss") and has("Jetzt lernbar"))
    HP.SetPageView("trainer", "all")
    HP.Render()
    assert(row("Alle Zauber"))
    C_Spell.GetSpellName = name
end

-- class quests: one line for the taming quests, whoever sends you there
do
    local function taming()
        local found
        for _, quest in ipairs(HP.ClassQuests()) do
            if quest.level == 10 then assert(not found, "One taming chain for a race") found = quest end
        end
        return found
    end
    assert(taming().step == 1)
    log[6101] = true
    done[6063] = true
    assert(taming().inLog and taming().step == 2 and taming().steps == 4)
    done[6101], done[6102], done[6103], log[6101] = true, true, true, nil
    assert(taming().done)
    HP.Open("quests")
    assert(row("Jägerquests") and has("erledigt"))
    local spot
    for _, quest in ipairs(HP.ClassQuests()) do spot = spot or not quest.done and HP.GiverSpot(quest.giver) end
    assert(spot and spot.map and spot.x > 0)
    for _, entry in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8 }) do race = entry HP.ClassQuests() end
    race = 4
end

-- enemies: every trait has an answer
do
    local traits = {}
    for npc, data in pairs(HP.Enemies) do
        for letter in data[1]:gmatch(".") do traits[letter] = npc end
    end
    for letter, npc in pairs(traits) do
        local found
        for _, line in ipairs(HP.EnemyAdvice(npc).lines) do
            found = found or line.trait == letter
            assert(L(line.text) ~= line.text and line.name and line.id)
        end
        assert(found, "Advice for " .. letter)
    end
    target = traits.E
    handler(nil, "PLAYER_TARGET_CHANGED")
    assert(HP.db.enemyHint == false and HP.db.enemyScan == nil and not HunterPilotScan:IsShown(), "The hint is off by default")
    HP.db.enemyHint = true
    target = 1
    assert(not HP.Enemies[target])
    handler(nil, "PLAYER_TARGET_CHANGED")
    assert(not HunterPilotScan:IsShown(), "Nothing to recommend: no box")
    target = traits.E
    handler(nil, "PLAYER_TARGET_CHANGED")
    assert(HunterPilotScan:IsShown() and HunterPilotScan.body.text:find("Raserei", 1, true) and HunterPilotScan.body.text:find("ab Stufe 60", 1, true))
    HP.SetPageView("enemies", "target")
    HP.Open("enemies")
    assert(has("Gerät in Raserei"))
    HP.SetPageView("enemies", "raid")
    HP.Render()
    local raid
    for _, dungeon in ipairs(HP.Dungeons) do if dungeon.raid and not raid then raid = dungeon end end
    row(raid.name).scripts.OnClick(row(raid.name), "LeftButton")
    assert(row(raid.bosses[1].name))
    target = nil
    handler(nil, "PLAYER_TARGET_CHANGED")
    assert(not HunterPilotScan:IsShown())
end

-- warnings: a dead pet stays on the screen until it is back
do
    HP.WatchWarnings()
    assert(not HP.ActiveNotice("pet"))
    combat = true
    HP.WatchWarnings()
    petHealth = 100
    HP.WatchWarnings()
    assert(HP.ActiveNotice("petHealth") and sounds == 1)
    petAlive = false
    HP.WatchWarnings()
    assert(HP.ActiveNotice("pet").keep and HP.ActiveNotice("pet").title == "Dein Begleiter ist tot!" and not HP.ActiveNotice("petHealth"))
    clock = clock + 60
    HunterPilotNotices.scripts.OnUpdate(HunterPilotNotices)
    assert(HP.ActiveNotice("pet"))
    petAlive, petHealth = true, 600
    HP.WatchWarnings()
    assert(not HP.ActiveNotice("pet"))
    combat, petExists = false, false
    HP.WatchWarnings()
    assert(not HP.ActiveNotice("pet"), "Dismissed outside a fight is your choice")
    combat = true
    HP.WatchWarnings()
    assert(not HP.ActiveNotice("pet"), "It may just be coming back after a ride")
    clock = clock + 2
    HP.WatchWarnings()
    assert(HP.ActiveNotice("pet").title == "Du kämpfst ohne Begleiter!")
    combat, petExists = false, true
    HP.WatchWarnings()
    clock = clock + 60
    HP.db.bigWarnings = false
    combat, petAlive = true, false
    HP.WatchWarnings()
    assert(not HP.ActiveNotice("pet"), "Switched off")
    combat, petAlive, HP.db.bigWarnings = false, true, true
    HP.WatchWarnings()

    local stock, count = HP.AmmoStock, 210
    HP.AmmoStock = function() return "arrow", count > 0 and 2515 or nil, count > 0 and count or nil, 1 end
    HP.WatchAmmo()
    count = 199
    handler(nil, "BAG_UPDATE_DELAYED")
    assert(HP.ActiveNotice("ammo").title == "Nur noch 199 Schuss")
    HP.ClearNotice("ammo")
    count = 150
    HP.WatchAmmo()
    assert(not HP.ActiveNotice("ammo"), "Once per mark")
    handler(nil, "PLAYER_LEAVING_WORLD")
    count = 0
    HP.WatchAmmo()
    assert(not HP.ActiveNotice("ammo"), "Bags read empty at a loading screen")
    count = 150
    handler(nil, "PLAYER_ENTERING_WORLD")
    HP.WatchAmmo()
    count = 0
    HP.WatchAmmo()
    assert(HP.ActiveNotice("ammo").title == "Keine Munition mehr!")
    HP.AmmoStock = stock

    local realFoods = HP.PetFoods
    HP.PetFoods = function() return {} end
    C_PetInfo.CanPetEatItem = function(id) return id == 117 end
    GetMerchantNumItems = function() return 2 end
    GetMerchantItemID = function(index) return index == 1 and 2515 or 117 end
    lines = {}
    HP.CheckFoodVendor()
    assert(HP.ActiveNotice("food") and #lines == 1)
    HP.PetFoods = realFoods
    HP.PreviewNotices()
end

-- fight report: hits come from the meter, casts and mana from the addon
do
    Enum.DamageMeterType = { DamageDone = 0 }
    local list, spells = { { sessionID = 3 } }, {}
    C_DamageMeter = {
        GetAvailableCombatSessions = function() return list end,
        GetCombatSessionSourceFromID = function(id) return { combatSpells = spells[id] } end,
    }
    spells[3] = { { spellID = 75, totalAmount = 999 } }
    handler(nil, "PLAYER_REGEN_ENABLED")
    HP.BalanceStart()
    HP.BalanceEnd()
    settle()
    local before = HP.Career().fights
    C_Spell.GetSpellPowerCost = function(id) return id == 1978 and { { type = 0, cost = 15 } } or {} end
    handler(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 1978)
    clock = clock + 1
    combat = true
    list[2] = { sessionID = 4 }
    handler(nil, "PLAYER_REGEN_DISABLED")
    clock = clock + 30
    spells[4] = { { spellID = 1978, totalAmount = 150 }, { spellID = 75, totalAmount = 450 }, { spellID = 17253, totalAmount = 400, creatureName = "Mithril" } }
    combat = false
    handler(nil, "PLAYER_REGEN_ENABLED")
    settle()
    local report = HP.LastBalance()
    assert(HP.Career().fights == before + 1 and report.damage == 1000 and report.pet == 400 and report.mana == 15, "The shot that pulled counts")
    assert(report.lines[2].name == "Mithril" and report.lines[2].pet and report.duration >= 30)
    assert(HunterPilotBalance:IsShown() and HunterPilotBalance.footer.text:find("40 %", 1, true))
    HP.Open("balance")
    assert(has("Letzter Kampf") and has("Mithril") and has("Meilensteine"))
    -- shots: a change of weapon or a loading screen is no empty quiver
    local stock, ammo, count, weapon, pending = HP.AmmoStock, 2515, 1200, 1, nil
    HP.AmmoStock = function() return "arrow", ammo, count, weapon, pending end
    local function fight(change)
        ammo, count, weapon, pending = 2515, 1200, 1, nil
        local shots = HP.Career().shots
        list[#list + 1] = { sessionID = #list + 10 }
        spells[#list + 9] = { { spellID = 75, totalAmount = 10 } }
        HP.BalanceStart()
        change()
        HP.BalanceEnd()
        settle()
        HP.leaving = nil
        return HP.Career().shots - shots
    end
    assert(fight(function() count = 1190 end) == 10)
    assert(fight(function() ammo, count = nil, nil end) == 1200, "the last arrow is gone")
    assert(fight(function() ammo, count, weapon = nil, nil, 2 end) == 0)
    assert(fight(function() ammo, count, pending = nil, nil, true end) == 0)
    assert(fight(function() count, HP.leaving = 0, true end) == 0)
    HP.AmmoStock = stock
    C_DamageMeter = nil
end

-- learning enemy spells: casts of units seen, damage taken by name after the fight
do
    local NEW, CASTER = 260422, "Aschenakolyth"
    assert(not HP.Enemies[NEW] and HP.db.learnEnemies == true)
    local oldName, oldAttack = UnitName, UnitCanAttack
    UnitName = function(unit) return unit == "target" and target == NEW and CASTER or oldName(unit) end
    target = NEW
    local function fire(event, ...)
        HunterPilotLearn.scripts.OnEvent(HunterPilotLearn, event, ...)
    end
    HP.SetPageView("enemies", "target")
    HP.Open("enemies")
    assert(has("Noch keine Daten."), "New enemy without data")
    fire("PLAYER_TARGET_CHANGED")
    fire("UNIT_SPELLCAST_START", "target", "cast1", 9613)
    fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast1", 9613)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast2", 1978)
    fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast3", nil)
    local entry = HP.db.learned[NEW]
    assert(entry.name == CASTER and entry.spells[9613] == 1 and not entry.spells[1978] and HP.db.learnStats.hidden == 1)
    Enum.DamageMeterType.DamageTaken = 7
    local ready = false
    C_DamageMeter = {
        GetAvailableCombatSessions = function() return { { sessionID = 1 } } end,
        GetCombatSessionFromID = function() return { combatSources = { { sourceGUID = "Player-1-tank" } } } end,
        GetCombatSessionSourceFromID = function(_, _, guid)
            if not ready then ready = true return { combatSpells = {} } end
            if guid ~= "Player-1-tank" then return { combatSpells = {} } end
            return { combatSpells = {
                { spellID = 20801, totalAmount = 5, combatSpellDetails = { unitName = CASTER } },
                { spellID = 6603, totalAmount = 5, combatSpellDetails = { unitName = CASTER } },
                { spellID = 11962, totalAmount = 5, combatSpellDetails = { unitName = "Never seen" } },
            } }
        end,
    }
    combat = false
    fire("PLAYER_REGEN_ENABLED")
    settle()
    assert(entry.spells[20801] == 1 and not entry.spells[6603] and not entry.spells[11962] and HP.db.learnStats.unnamed == 1)
    fire("PLAYER_REGEN_ENABLED")
    settle()
    assert(entry.spells[20801] == 1, "A fight counts once")
    HP.Render()
    assert(has("Bisher gesehen: ") and HP.LearnedCount() == 1)
    HP.db.learnEnemies = false
    fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast4", 9613)
    assert(entry.spells[9613] == 1, "Switched off")
    HP.db.learnEnemies = true
    UnitName, UnitCanAttack, target, C_DamageMeter = oldName, oldAttack, nil, nil
end

-- gear with and without PvP items
do
    HP.db.gearSpec, HP.db.gearPhase, HP.db.gearPvp = "Marksmanship", "raid", false
    local function lists()
        local text = {}
        for _, key in ipairs({ 1, 2, 3, 5, 8, 10, 11, 15, 18 }) do text[#text + 1] = table.concat(HP.GearList("Marksmanship", "raid", key), ",") end
        return table.concat(text, ";")
    end
    local without = lists()
    HP.db.gearPvp = true
    assert(lists() ~= without, "PvP items change the lists")
    HP.db.gearPvp = false
    for _, faction in ipairs({ "Horde", "Alliance" }) do
        for _, spec in ipairs(HP.GearSpecs) do
            for _, phase in ipairs({ "pre", "prePvp", "raid", "raidPvp" }) do
                for key, list in pairs(HP.Gear[faction][spec][phase]) do
                    if key ~= "lead" then for _, entry in ipairs(list) do assert(HP.Gear.items[entry[1]], "Item data for " .. entry[1]) end end
                end
            end
        end
    end
end

-- both layouts draw every page and setting
for _, layout in ipairs({ "wow", "classic" }) do
    HP.db.layout = layout
    for _, page in ipairs({ "talents", "trainer", "quests", "enemies", "balance", "gear", "settings" }) do HP.Open(page) end
end
for _, word in ipairs({ "talente", "lehrer", "quests", "gegner", "bilanz" }) do SlashCmdList.HUNTERPILOT(word) end
assert(row("Letzter Kampf · 31 s") or has("Letzter Kampf"))
HP.ResetPanels()

-- the way to the tier sets, in both layouts
local sets = assert(loadfile("tests/sets.lua"))
for _, layout in ipairs({ "classic", "wow" }) do
    HP.db.layout = layout
    sets(HP, {
        folder = "HunterPilot", same = { ["Tier 1"] = true, ["Magma Lord Bokk"] = true, ["Lord Incendius"] = true, ["Pyroguard Emberseer"] = true, ["Orcs"] = true }, visible = has,
        open = function(view) HP.SetPageView("sets", view) HP.Open("sets") end,
        press = function(text)
            for _, frame in ipairs(frames) do
                local label = rawget(frame, "title")
                if type(label) == "table" and type(label.text) == "string" and label.text:find(text, 1, true) == 1 and frame:IsVisible() then
                    return frame.scripts.OnClick(frame, "LeftButton")
                end
            end
        end,
    })
end
SlashCmdList.HUNTERPILOT("tier")
assert(has("Tier 1 · Wildstalker Armor"), "the part opened last")
do
    HP.Open("gear")
    local right, shown = 0, 0
    for _, frame in ipairs(frames) do
        if rawget(frame, "run") and frame:IsVisible() then shown, right = shown + 1, right + (frame:GetWidth() or 0) + 4 end
    end
    assert(shown == 6 and right <= 626 - 20, "All six pages of the gear tab fit in the header: " .. right)
end

-- German and Spanish for every text of the new files
for _, name in ipairs({ "Talents", "Scan", "Alerts", "Balance", "Pages" }) do
    local file = assert(io.open("HunterPilot/" .. name .. ".lua"))
    local source = file:read("*a")
    file:close()
    for text in source:gmatch('[^%w]L%("(.-[^\\])"%)') do assert(HP.Strings[text], "German for: " .. text) end
    for text in source:gmatch('toggle%("%w+", "(.-)"') do assert(HP.Strings[text], "German for: " .. text) end
    for text in source:gmatch('text = "(.-)"') do assert(HP.Strings[text], "German for: " .. text) end
end

-- key bindings point at buttons that exist
do
    local file = assert(io.open("HunterPilot/Bindings.xml"))
    local source = file:read("*a")
    file:close()
    for frame, mouse in source:gmatch('"CLICK (%w+):(%w+)"') do
        assert(_G[frame], frame)
        assert(_G["BINDING_NAME_CLICK " .. frame .. ":" .. mouse], "Name of the binding for " .. frame)
    end
end

-- files that only load with a restart: the rest keeps working without them
do
    local pages = HP.Pages
    HP.Pages = nil
    HP.Open("talents")
    assert(row("WoW einmal neu starten"))
    HP.Pages = pages
end
