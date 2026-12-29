local _, HP = ...
local Call, Number = HP.Call, HP.Number

local function key(name, rank)
    return (name or "") .. "|" .. (rank or "")
end

-- The highest rank you have. The spellbook drops the lower ones, so a rank
-- counts as known when any higher one is.
function HP.KnownRank(entry)
    for index = #entry.ranks, 1, -1 do
        local id = entry.ranks[index][1]
        if HP.Knows(id) then return index, id end
    end
end

function HP.SpellEntry(name)
    for _, entry in ipairs(HP.Spells) do
        if entry.name == name then return entry end
    end
end

function HP.DisplayName(entry)
    return HP.SpellName(entry.ranks[1][1], entry.name)
end

-- The trainer window only lists names, ranks and prices, so the prices are
-- kept by name and rank text and matched to the spell data later.
function HP.RecordTrainer()
    for index = 1, Number(Call(GetNumTrainerServices)) or 0 do
        local name, _, _, _, rank = Call(GetTrainerServiceInfo, index)
        local cost = Number(Call(GetTrainerServiceCost, index))
        if HP.Text(name) and cost and cost > 0 then HP.db.trainerCosts[key(name, HP.Text(rank))] = cost end
    end
end

-- Every rank you could learn now, and those of the next few levels. A talent
-- spell only counts once you have the talent.
function HP.TrainerList(ahead)
    local level = Number(Call(UnitLevel, "player")) or 1
    local now, soon = {}, {}
    for _, entry in ipairs(HP.Spells) do
        local known = HP.KnownRank(entry) or 0
        if known > 0 or not entry.talent then
            for index = known + 1, #entry.ranks do
                local id, needs = entry.ranks[index][1], entry.ranks[index][2]
                local list = needs <= level and now or needs <= level + ahead and soon
                if list then
                    list[#list + 1] = { entry = entry, id = id, rank = index, level = needs,
                        cost = HP.db.trainerCosts[key(HP.SpellName(id), HP.SpellRankText(id))] }
                end
            end
        end
    end
    local function order(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.entry.name ~= b.entry.name then return a.entry.name < b.entry.name end
        return a.rank < b.rank
    end
    table.sort(now, order)
    table.sort(soon, order)
    local total, missing = 0, false
    for _, line in ipairs(now) do
        if line.cost then total = total + line.cost else missing = true end
    end
    return now, soon, total, missing
end
