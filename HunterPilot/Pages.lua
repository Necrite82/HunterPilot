local _, HP = ...
local L, fmt = HP.L, string.format

-- The pages for talents, trainer, class quests, enemies and the fight report,
-- and their part of the settings. Window.lua draws the frame around them.
HP.Pages = {}
local style = HP.Style
local palette, row, section, toggle = style.palette, style.row, style.section, style.settingToggle

local function map(spot, title)
    return { button = L("Show on map"), action = function() HP.ShowMap({ map = spot.map, x = spot.x, y = spot.y, name = title }, title) end }
end

-- the window with the side bar has no buttons for the parts of a page
local function switch(page, label, choices)
    if HP.WowLayout() then return end
    local current = HP.PageView(page) or choices[1][1]
    for index, choice in ipairs(choices) do
        if choice[1] == current then
            row(L(label), L(choice[2]), { button = L("Change"), action = function()
                HP.SetPageView(page, choices[index % #choices + 1][1])
                HP.Render()
            end })
        end
    end
end

HP.PageSwitch = switch

----------------------------------------------------------------------
-- skill path
----------------------------------------------------------------------

function HP.Pages.talents()
    local state = HP.TalentState()
    local active = HP.ActiveBuild(state)
    local use = HP.PageView("talents") or active.use
    section(L("Talent builds"), fmt(L("%d points spent · %d free"), state.spent, state.free) .. "\n"
        .. L("Recommendations from guides, not a must. You learn the talents in Blizzard's talent window."))
    for index, entry in ipairs(HP.TalentUses) do
        if entry[1] == use then
            row(fmt(L("Builds for: %s"), L(entry[2])), nil, { button = L("Change"), action = function()
                HP.SetPageView("talents", HP.TalentUses[index % #HP.TalentUses + 1][1])
                HP.Render()
            end })
        end
    end
    for _, build in ipairs(HP.TalentBuilds) do
        if build.use == use then
            local mine = build == active
            row(L(build.name), L(HP.SectionNames[build.spec]) .. " · " .. fmt(L("Source: %s"), L(build.source)), {
                selected = mine, button = L(mine and "Active build" or "Use this build"), action = function()
                    HP.PickBuild(build.key)
                    HP.Render()
                end,
            })
        end
    end
    local steps, nextIndex = HP.BuildSteps(active, state)
    local off = HP.OffBuild(active, state)
    section(fmt(L("Plan: %s"), L(active.name)), off > 0
        and fmt(L("%d of your points are outside this build. That is fine, it stays a recommendation."), off) or nil)
    if not nextIndex then row(L("Build complete."), nil, { color = palette.green }) end
    local index, shown = nextIndex or #steps + 1, 0
    while steps[index] and shown < 14 do
        -- several points in a row into one talent make one line
        local step, count = steps[index], 1
        while steps[index + count] and steps[index + count].node == step.node do count = count + 1 end
        local talent, first = step.talent, index == nextIndex
        local ranks = count > 1 and fmt(L("Rank %d–%d of %d"), step.rank, step.rank + count - 1, talent.max)
            or fmt(L("Rank %d of %d"), step.rank, talent.max)
        row(HP.TalentName(talent), ranks .. " · " .. fmt(L("from level %d"), 9 + index) .. " · " .. L(HP.SectionNames[talent.section]), {
            icon = HP.SpellIcon(talent.spell), selected = first, color = first and palette.gold or palette.muted,
            value = first and L("next") or nil, valueColor = palette.green, tip = { spell = talent.spell },
        })
        shown, index = shown + 1, index + count
    end
    local done = nextIndex and nextIndex - 1 or #steps
    if done > 0 then section(fmt(L("%d points of this build already learned"), done)) end
    row(L("Open talent window"), nil, { action = HP.OpenTalentFrame })
    if active.url ~= "" then row(L("Guide"), active.url, { color = palette.muted }) end
end

----------------------------------------------------------------------
-- trainer
----------------------------------------------------------------------

local function trainerLine(line)
    row(HP.DisplayName(line.entry) .. "  |cffa9adb6" .. fmt(L("Rank %d"), line.rank) .. "|r", fmt(L("Level %d"), line.level), {
        icon = HP.SpellIcon(line.id), value = line.cost and HP.Money(line.cost) or "–", tip = { spell = line.id },
    })
end

function HP.Pages.trainer()
    switch("trainer", "View", { { "now", "Learnable now" }, { "all", "All spells" } })
    if HP.PageView("trainer") == "all" then
        section(L("All spells"), L("Green ranks are yours, the numbers are the levels."))
        for _, entry in ipairs(HP.Spells) do
            local known = HP.KnownRank(entry) or 0
            local ranks = {}
            for index, rank in ipairs(entry.ranks) do ranks[index] = (index <= known and "|cff8dd8aa" or "|cffa9adb6") .. rank[2] .. "|r" end
            row(HP.DisplayName(entry), table.concat(ranks, " · ") .. (entry.talent and " · " .. L("talent") or ""), {
                icon = HP.SpellIcon(entry.ranks[1][1]), color = known > 0 and palette.gold or palette.muted,
                tip = { spell = entry.ranks[math.max(1, known)][1] },
            })
        end
        return
    end
    local now, soon, total, missing = HP.TrainerList(4)
    section(L("Learnable now"), total > 0 and fmt(L("Total: %s"), HP.Money(total)) or nil)
    if #now == 0 then row(L("Nothing new to learn right now.")) end
    for _, line in ipairs(now) do trainerLine(line) end
    if #soon > 0 then
        section(L("Coming up"))
        for _, line in ipairs(soon) do trainerLine(line) end
    end
    if missing then section(L("Visit a trainer once to see the costs.")) end
end

----------------------------------------------------------------------
-- class quests
----------------------------------------------------------------------

function HP.Pages.quests()
    section(L("Hunter quests"), L("Quest chains from ForeverDB. Which chain you get depends on your race."))
    for _, quest in ipairs(HP.ClassQuests()) do
        local spot = not quest.done and HP.GiverSpot(quest.giver) or nil
        local place = spot and HP.MapName(spot.map)
        local title = HP.QuestTitle(quest.id) or quest.title
        local text
        if quest.done then text = L("done")
        elseif quest.step > 1 or quest.inLog then
            -- the chain goes on with another quest: name it, so the first one does not look undone
            local coming = quest.step > 1 and HP.QuestTitle(quest.next)
            text = fmt(L("step %d of %d"), quest.step, quest.steps) .. (coming and ": " .. coming or "")
        else text = quest.locked and fmt(L("from level %d"), quest.level) or L("open") end
        local options = spot and map(spot, title) or {}
        options.color = (quest.done or quest.locked) and palette.muted or palette.gold
        options.detailColor = quest.done and palette.green or quest.inLog and palette.blue or palette.muted
        row(title, fmt(L("Level %d"), quest.level) .. (place and " · " .. place or "") .. " · " .. text, options)
    end
end

----------------------------------------------------------------------
-- enemies
----------------------------------------------------------------------

-- ForeverDB has no spells for the enemies that are new in Forever
local function nothingText(npc)
    return L((not npc or npc >= 200000) and "No data yet." or "Nothing special known about its spells.")
end

local function enemyRows(npc, name)
    local advice = HP.EnemyAdvice(npc)
    if not advice then
        local seen = HP.LearnedSpells and HP.LearnedSpells(npc) or {}
        row(name, #seen > 0 and fmt(L("Seen so far: %s"), table.concat(seen, ", ")) or nothingText(npc),
            { color = #seen > 0 and palette.gold or palette.muted })
        return
    end
    section(name, #advice.spells > 0 and fmt(L("Casts: %s"), table.concat(advice.spells, ", ")) or nil)
    for _, line in ipairs(advice.lines) do
        row(HP.AdviceName(line), L(line.text), {
            inset = 12, icon = HP.SpellIcon(line.id), color = line.known and palette.gold or palette.muted, tip = { spell = line.id },
        })
    end
end

local function dungeonRows(raid)
    section(L(raid and "Raid" or "Dungeons"), L("Open an instance to see its bosses. Recommendations from their spells (ForeverDB)."))
    for _, dungeon in ipairs(HP.Dungeons) do
        if (dungeon.raid == true) == raid then
            local open = HP.openDungeon == dungeon.map
            row(HP.Text(HP.Call(GetRealZoneText, dungeon.map)) or dungeon.name,
                (dungeon.level > 0 and fmt(L("Level %d"), dungeon.level) .. " · " or "") .. fmt(L("%d bosses"), #dungeon.bosses), {
                selected = open, value = open and "–" or "+", valueColor = palette.gold, action = function()
                    HP.openDungeon = not open and dungeon.map or nil
                    HP.Render()
                end,
            })
            for _, boss in ipairs(open and dungeon.bosses or {}) do
                local advice = HP.EnemyAdvice(boss.npc)
                local lines = {}
                for _, line in ipairs(advice and advice.lines or {}) do lines[#lines + 1] = L(line.text) .. ": " .. HP.AdviceName(line) end
                local text = #lines > 0 and table.concat(lines, "\n") or nothingText(boss.npc)
                row(boss.name, text, {
                    inset = 16, color = advice and palette.gold or palette.muted,
                    tip = advice and #advice.spells > 0 and { title = boss.name, detail = table.concat(advice.spells, ", ") } or nil,
                })
            end
        end
    end
end

function HP.Pages.enemies()
    switch("enemies", "View", { { "target", "Target" }, { "dungeon", "Dungeons" }, { "raid", "Raid" } })
    local view = HP.PageView("enemies") or "target"
    if view ~= "target" then dungeonRows(view == "raid") return end
    local npc = HP.Call(UnitCanAttack, "player", "target") == true and HP.NpcID("target")
    if npc then
        enemyRows(npc, HP.Text(HP.Call(UnitName, "target")) or "?")
    else
        section(L("No enemy targeted"), L("Target an enemy: the scan shows what its spells mean for you and your pet."))
    end
end

----------------------------------------------------------------------
-- fight report
----------------------------------------------------------------------

function HP.Pages.balance()
    local last = HP.LastBalance()
    if last then
        section(L("Last fight") .. " · " .. HP.Span(last.duration), HP.BalanceFooter(last))
        for _, line in ipairs(last.lines) do
            row(line.name, HP.BalanceDetail(line), { inset = 12, icon = HP.BalanceIcon(line), value = HP.Share(line.damage, last.damage) })
        end
    else
        local off = C_CVar and HP.Text(HP.Call(C_CVar.GetCVar, "damageMeterEnabled")) == "0"
        section(L("Last fight"), L(off and "Switch on the game's damage meter for this report: Options, Advanced."
            or "After your next fight its report is here."))
    end
    local career = HP.Career()
    section(L("Your hunter's career"), L("Since HunterPilot counts, for this character."))
    if career.fights > 0 then
        row(fmt(L("%s fights"), HP.Big(career.fights)), fmt(L("%s damage"), HP.Big(career.damage)) .. " · "
            .. fmt(L("Pet: %s"), HP.Share(career.pet, career.damage)) .. " · " .. fmt(L("%s ammo used"), HP.Big(career.shots)), {
            icon = HP.SpellIcon(75), value = HP.Span(career.seconds),
        })
        local list = {}
        for name, line in pairs(career.spells) do list[#list + 1] = { name = name, line = line } end
        table.sort(list, function(a, b)
            if a.line.damage ~= b.line.damage then return a.line.damage > b.line.damage end
            return a.name < b.name
        end)
        for index = 1, math.min(12, #list) do
            local line = list[index].line
            row(list[index].name, HP.BalanceDetail(line), {
                inset = 12, icon = HP.BalanceIcon(line), value = HP.Share(line.damage, career.damage),
            })
        end
    end
    section(L("Milestones"))
    for _, line in ipairs(HP.Milestones()) do
        row(fmt(L(line.text), HP.Big(line.now)), line.next and fmt(L("next: %s"), HP.Big(line.next)) or L("all reached"), {
            inset = 12, color = line.reached and palette.gold or palette.muted, value = line.reached and HP.Big(line.reached) or "–",
            valueColor = line.reached and palette.green or palette.muted,
        })
    end
end

----------------------------------------------------------------------
-- settings
----------------------------------------------------------------------

local CARD = { long = "After fights of 20 seconds or more", all = "After every fight", off = "Never" }
local CARD_NEXT = { long = "all", all = "off", off = "long" }

function HP.TalentSettings()
    section(L("Skill bar"))
    toggle("talentBar", "Show the next talent on screen", L("Appears when you have a free talent point."), HP.RefreshTalentBar)
    toggle("talentBarAlways", "Show it without free points too", nil, HP.RefreshTalentBar)
    section(L("Enemy scan"))
    toggle("enemyHint", "Show a hint for my target", L("What its spells mean for you, next to your bars."), HP.RefreshScan)
    toggle("learnEnemies", "Learn enemy spells", fmt(L("Writes down which spells enemies use. Enemies so far: %d"), HP.LearnedCount and HP.LearnedCount() or 0))
    section(L("Fight report"))
    row(L("Show the card"), L(CARD[HP.db.balanceCard] or CARD.long), { button = L("Change"), action = function()
        HP.db.balanceCard = CARD_NEXT[HP.db.balanceCard] or "long"
        HP.Render()
    end })
    row(L("Look at the card"), L("Shows it for a few seconds."), { button = L("Show"), action = HP.PreviewBalance })
    toggle("milestones", "Celebrate milestones", L("A large message when you reach one."))
    section(L("Position"))
    toggle("lockPanels", "Lock skill bar, enemy scan and report", L("Unlocked, you can drag them to where you want them."))
end

local SIZES = { .7, .85, 1, 1.2, 1.4 }

function HP.WarningSettings()
    section(L("Large warnings"), L("What is missing in a fight stays up until it is back."))
    toggle("bigWarnings", "Large warnings on the screen")
    toggle("soundAlerts", "Play a sound with warnings")
    toggle("warnPet", "Warn when the pet is dead, missing or almost dead")
    toggle("warnMood", "Warn when the pet gets unhappy")
    toggle("warnAmmo", "Warn when the ammo runs low", fmt(L("At %d shots, at half and a quarter of it, and when it is gone."), HP.db.ammoWarnAt))
    toggle("vendorReminder", "Remind me of pet food at vendors", L("When you carry fewer than 10 and the vendor sells what your pet eats."))
    row(L("Look at the warnings"), L("While they are shown you can drag them."), { button = L("Show"), action = HP.PreviewNotices })
    local size = HP.db.noticeScale
    row(L("Size of the large warnings"), fmt("%d %%", math.floor(size * 100 + .5)), { button = L("Change"), action = function()
        local index = 1
        for i, value in ipairs(SIZES) do if value == size then index = i end end
        HP.db.noticeScale = SIZES[index % #SIZES + 1]
        HP.PlaceNotice()
        HP.PreviewNotices()
        HP.Render()
    end })
end

function HP.ResetPanels()
    for _, key in ipairs({ "talentBarPosition", "scanPosition", "balancePosition", "noticePosition" }) do HP.db[key] = nil end
    HP.PlaceTalentBar()
    HP.PlaceScan()
    HP.PlaceBalance()
    HP.PlaceNotice()
end

-- after login: the values a new character starts with, then the frames
function HP.StartPanels()
    local db = HP.db
    for _, key in ipairs({ "talentBar", "bigWarnings", "soundAlerts", "warnPet", "warnMood", "warnAmmo", "vendorReminder", "milestones" }) do
        if type(db[key]) ~= "boolean" then db[key] = true end
    end
    if type(db.enemyHint) ~= "boolean" then db.enemyHint = false end
    if type(db.learnEnemies) ~= "boolean" then db.learnEnemies = true end
    if HP.StartLearning then HP.StartLearning() end
    db.enemyScan = nil -- was on for everybody in the first builds of 2.3.0
    for _, key in ipairs({ "talentBuilds", "trainerCosts" }) do
        if type(db[key]) ~= "table" then db[key] = {} end
    end
    if not CARD[db.balanceCard] then db.balanceCard = "long" end
    if type(db.noticeScale) ~= "number" then db.noticeScale = 1 end
    HP.CreateTalentBar()
    HP.CreateScanHint()
    HP.CreateNotices()
    HP.CreateBalance()
end
