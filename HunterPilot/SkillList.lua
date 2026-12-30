local _, HP = ...
local L, fmt = HP.L, string.format
local ref = HP.Reference

-- What a pet still has to learn, one line per ability, and what the other
-- families can do. A rank leaves the list as soon as the pet has it.
local style = HP.Style
local palette, row, section = style.palette, style.row, style.section

local GREEN, GOLD, ORANGE, GREY = "|cff8dd8aa", "|cffefd08a", "|cffe59a5c", "|cff8f8f8f"
local open = {}

local function paint(color, text) return color .. text .. "|r" end

local function abilityName(group)
    return HP.SpellName(group.ranks[1].spell, L(group.name))
end

local function takes(group, family)
    if #group.families == 0 then return true end
    for _, name in ipairs(group.families) do
        if name == family then return true end
    end
    return false
end

-- English name of a family; the pet itself carries the word of the client
local function familyKey(name)
    local key = HP.Fold(HP.FamilyName(name))
    for _, group in ipairs(ref.abilities) do
        for _, family in ipairs(group.families) do
            if HP.Fold(family) == key then return family end
        end
    end
end

----------------------------------------------------------------------
-- the data behind both pages
----------------------------------------------------------------------

-- open ranks by ability, the ones to teach right now first; nil while the spellbook is not there
function HP.MissingSkills(pet)
    local rows, readable, complete, _ = nil, true, true, nil
    if pet.ranks then rows = HP.PetTrainingPlanRows(pet)
    else rows, _, readable, complete = HP.TrainingRows(pet, true) end
    -- half a spellbook would call the rest missing
    if not readable or not complete then return end
    local byKey, list, known, total = {}, {}, 0, 0
    for _, rank in ipairs(rows) do
        total = total + 1
        -- known by the hunter, but the game or the last visit to the stable did not tell the points
        if rank.state == 2 and not (rank.points and pet.points) then rank.state = 2.5 end
        if rank.state == 6 then known = known + 1
        else
            local entry = byKey[rank.key]
            if not entry then
                entry = { key = rank.key, name = rank.name, spell = rank.spell, state = rank.state, ranks = {} }
                byKey[rank.key] = entry
                list[#list + 1] = entry
            end
            entry.state = math.min(entry.state, rank.state)
            entry.ranks[#entry.ranks + 1] = rank
        end
    end
    for _, entry in ipairs(list) do
        table.sort(entry.ranks, function(a, b) return a.rank < b.rank end)
        -- the best rank to teach right now covers the lower ones, nobody has to hunt for those
        local best = 0
        for _, rank in ipairs(entry.ranks) do if rank.state == 1 then best = rank.rank end end
        for index = #entry.ranks, 1, -1 do
            local rank = entry.ranks[index]
            if rank.rank < best and not rank.hunterKnown then table.remove(entry.ranks, index) end
        end
    end
    table.sort(list, function(a, b)
        if a.state ~= b.state then return a.state < b.state end
        return a.name < b.name
    end)
    return list, known, total
end

-- every family with the abilities only some families have
function HP.FamilySkills()
    local byName, list, shared = {}, {}, {}
    for _, group in ipairs(ref.abilities) do
        if #group.families == 0 then shared[#shared + 1] = group end
        for _, name in ipairs(group.families) do
            if not byName[name] then
                byName[name] = { family = name, name = L(name), can = {}, cannot = {} }
                list[#list + 1] = byName[name]
            end
        end
    end
    for _, entry in ipairs(list) do
        for _, group in ipairs(ref.abilities) do
            if #group.families > 0 then
                local target = takes(group, entry.family) and entry.can or entry.cannot
                target[#target + 1] = group
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list, shared
end

local function names(groups)
    local list = {}
    for index, group in ipairs(groups) do list[index] = abilityName(group) end
    table.sort(list)
    return table.concat(list, ", ")
end

----------------------------------------------------------------------
-- rows
----------------------------------------------------------------------

local function rankColor(rank)
    if rank.state == 5 then return GREY end
    if rank.state == 2 then return ORANGE end
    return rank.hunterKnown and GREEN or GOLD
end

local function numbers(ranks)
    local list = {}
    for index, rank in ipairs(ranks) do list[index] = paint(rankColor(rank), rank.rank) end
    return table.concat(list, "  ")
end

-- where the rank comes from, with the way there when it has to be tamed
local function rankRow(rank, inset)
    local title = fmt(L("Rank %d"), rank.rank) .. " · " .. fmt(L("from pet level %d"), rank.level)
    if rank.points then title = title .. " · " .. fmt(L("%d training points"), rank.points) end
    local detail, spot
    if rank.hunterKnown then
        detail = rank.state == 1 and paint(GREEN, L("Ready to teach")) .. " · " .. L("Spellbook › General › Beast Training")
            or L("Hunter knows this rank")
        if rank.state == 2 or rank.state == 2.5 or rank.state == 4 then detail = detail .. " · " .. rank.label end
    elseif rank.source == "trainer" then
        detail = L("Learn at the pet trainer")
    else
        spot = HP.TeachingSpots(rank, HP.Number(HP.Call(UnitLevel, "player")))[1]
        if spot then
            detail = fmt(L("Tame %s"), spot.name) .. " · " .. (HP.MapName(spot.map) or "?")
            if spot.level and spot.level > 0 then detail = detail .. " · " .. fmt(L("Level %d"), spot.level) end
            if not spot.eligible then detail = detail .. "\n" .. paint(ORANGE, L("Not yet tameable by level")) end
        else detail = L("No confirmed location in the reference") end
    end
    row(title, detail, {
        inset = inset, compact = true, color = rank.state == 5 and palette.muted or nil,
        tip = { spell = rank.spell, title = rank.name .. " · " .. fmt(L("Rank %d"), rank.rank) },
        button = spot and L("Show on map") or nil,
        action = spot and function() HP.ShowMap(spot, spot.name) end or nil,
    })
end

local function skillRow(key, name, ranks, inset)
    local shown = open[key]
    row(name, nil, {
        inset = inset, compact = true, icon = HP.SpellIcon(ranks[1].spell), selected = shown,
        value = numbers(ranks), valueWidth = 210,
        tip = { spell = ranks[1].spell, title = name, detail = L("Click for the ranks and where to get them.") },
        action = function() open[key] = not shown HP.Render() end,
    })
    if not shown then return end
    for _, rank in ipairs(ranks) do rankRow(rank, (inset or 0) + 20) end
end

----------------------------------------------------------------------
-- learning list
----------------------------------------------------------------------

local chosen

-- the pet at your side and the stabled ones whose spellbook has been seen
local function readPets()
    local active, others = HP.JournalPets(HP.pet)
    local list = {}
    if HP.pet then list[1] = HP.pet end
    for _, pet in ipairs(others) do
        if pet.ranks and pet.family and pet.level then list[#list + 1] = pet end
    end
    return list, active
end

local function petKey(pet)
    return pet == HP.pet and "active" or pet.petNumber or pet.guid or pet.name
end

local HEADS = {
    { 1, 1, "Teach now" },
    { 2, 2, "Training points are short" },
    { 2.5, 2.5, "Hunter knows these, points unknown" },
    { 3, 4, "Your hunter has to learn it first" },
    { 5, 5, "Later" },
}

local function listPage()
    local pets = readPets()
    local index = 1
    for i, pet in ipairs(pets) do
        if petKey(pet) == chosen then index = i end
    end
    local pet = pets[index]
    if not pet then
        row(L("No active pet"), L("Call your pet to see what it can still learn."))
        return
    end
    if #pets > 1 then
        row(fmt(L("Pet: %s"), pet.name), pet == HP.pet and L("At your side") or L("In the stable, as last seen"), {
            button = L("Next pet"), action = function()
                chosen = petKey(pets[index % #pets + 1])
                HP.Render()
            end,
        })
    end
    if not familyKey(pet.family) then
        row(L("Pet family unknown"), L("The game has not told the family yet, or HunterPilot does not know it."))
        return
    end
    local list, known, total = HP.MissingSkills(pet)
    if not list then
        row(L("Pet spellbook unavailable"))
        return
    end
    section(fmt(L("%s can do %d of %d ranks"), pet.name, known, total), L("Only what is missing. A learned rank leaves the list.") .. "\n"
        .. paint(GREEN, L("green: teach it")) .. " · " .. paint(GOLD, L("gold: learn it first")) .. " · "
        .. paint(ORANGE, L("orange: points are short")) .. " · " .. paint(GREY, L("grey: pet level too low")))
    if not next(HP.db.training) then row(L("Open Beast Training once to read the ranks you can teach.")) end
    if #list == 0 then
        row(L("Nothing left to learn. Your pet can do it all."), nil, { color = palette.green })
        return
    end
    for _, head in ipairs(HEADS) do
        local titled
        for _, entry in ipairs(list) do
            if entry.state >= head[1] and entry.state <= head[2] then
                if not titled then row(L(head[3]), nil, { section = true, compact = true, color = palette.muted }) titled = true end
                skillRow("list:" .. entry.key, entry.name, entry.ranks)
            end
        end
    end
end

----------------------------------------------------------------------
-- families
----------------------------------------------------------------------

-- the ranks of an ability from the hunter's side: known or still to be learned
local function hunterRanks(group)
    local list, known = {}, 0
    local level = HP.Number(HP.Call(UnitLevel, "player")) or 60
    for index, rank in ipairs(group.ranks) do
        local has = HP.HunterKnowsRank(rank)
        if has then known = known + 1 end
        list[index] = {
            key = group.key, name = abilityName(group), spell = rank.spell, rank = rank.rank, level = rank.level, points = rank.points,
            source = group.source, teachers = rank.teachers, hunterKnown = has, state = not has and rank.level > level and 5 or nil,
        }
    end
    return list, known
end

local function without(groups, family)
    local list = {}
    for _, group in ipairs(groups) do
        if not takes(group, family) then list[#list + 1] = group end
    end
    return list
end

local function familyRow(entry, mine)
    local own = mine and entry.family == mine.family
    local known, total = 0, 0
    for _, group in ipairs(entry.can) do
        local ranks, have = hunterRanks(group)
        known, total = known + have, total + #ranks
    end
    local detail
    if own or not mine then detail = names(entry.can)
    else
        local more, less = without(entry.can, mine.family), without(mine.can, entry.family)
        detail = (#more > 0 and paint(GREEN, "+ " .. names(more)) or L("Nothing your pet's family could not do"))
            .. (#less > 0 and "\n" .. paint(GREY, "– " .. names(less)) or "")
    end
    local key = "family:" .. entry.family
    local shown = open[key]
    row(own and fmt(L("%s (your pet)"), entry.name) or entry.name, detail, {
        compact = true, selected = shown or own, value = fmt(L("%d of %d ranks"), known, total),
        valueColor = known == total and palette.green or palette.muted,
        action = function() open[key] = not shown HP.Render() end,
    })
    if not shown then return end
    for _, group in ipairs(entry.can) do
        skillRow(key .. ":" .. group.key, abilityName(group), (hunterRanks(group)), 16)
    end
    row(L("Cannot learn"), names(entry.cannot), { inset = 16, compact = true, color = palette.muted })
end

local function familyPage()
    local list, shared = HP.FamilySkills()
    local mine
    local family = HP.pet and HP.pet.family and familyKey(HP.pet.family)
    for _, entry in ipairs(list) do
        if entry.family == family then mine = entry end
    end
    local text = mine and paint(GREEN, L("+ can do more than your pet")) .. " · " .. paint(GREY, L("– cannot do what your pet can")) .. "\n" or ""
    section(L("Families compared"), text .. L("On the right: ranks your hunter knows. A click shows skills and places."))
    if mine then familyRow(mine, mine) end
    for _, entry in ipairs(list) do
        if entry ~= mine then familyRow(entry, mine) end
    end
    section(L("Every family can learn"))
    for _, group in ipairs(shared) do skillRow("shared:" .. group.key, abilityName(group), (hunterRanks(group))) end
end

function HP.Pages.learn()
    HP.PageSwitch("learn", "View", { { "missing", "Still missing" }, { "families", "Families" } })
    if HP.PageView("learn") == "families" then familyPage() else listPage() end
end
