local _, HP = ...
local Call, Number = HP.Call, HP.Number

local function hasBit(mask, bit)
    return math.floor(mask / 2 ^ (bit - 1)) % 2 == 1
end

local function fitsPlayer(chain)
    local _, _, race = Call(UnitRace, "player")
    race = Number(race)
    if race and chain.races > 0 and not hasBit(chain.races, race) then return false end
    local faction = Call(UnitFactionGroup, "player")
    return not (chain.faction == "A" and faction == "Horde" or chain.faction == "H" and faction == "Alliance")
end

local function done(id)
    return Call(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted, id) == true
end

local function inLog(id)
    return (Number(Call(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, id)) or 0) > 0
end

function HP.QuestTitle(id)
    return HP.Text(Call(C_QuestLog and C_QuestLog.GetTitleForQuestID, id))
end

-- A giver without a map spot carries the server's world position. The client
-- turns that into a spot on the continent, then on the zone below it.
local spots = {}

function HP.GiverSpot(giver)
    if not giver or giver.map then return giver end
    if spots[giver] ~= nil then return spots[giver] or nil end
    spots[giver] = false
    local world, api = giver.world, C_Map
    if not (world and api and api.GetMapPosFromWorldPos and CreateVector2D) then return end
    local where = CreateVector2D(world[2], world[3])
    local map, position = Call(api.GetMapPosFromWorldPos, world[1], where)
    if not map or not position then return end
    local x, y = position:GetXY()
    local zone = Call(api.GetMapInfoAtPosition, map, x, y)
    if type(zone) == "table" and zone.mapID and zone.mapID ~= map then
        local inner, place = Call(api.GetMapPosFromWorldPos, world[1], where, zone.mapID)
        if inner and place then
            map = inner
            x, y = place:GetXY()
        end
    end
    local spot = { map = map, x = x, y = y }
    if HP.HasLocation(spot) then
        spots[giver] = spot
        return spot
    end
end

local function continentOf(map)
    for _ = 1, 6 do
        local info = map and Call(C_Map and C_Map.GetMapInfo, map)
        if type(info) ~= "table" then return end
        if info.mapType == 2 or not info.parentMapID or info.parentMapID == 0 then return map end
        map = info.parentMapID
    end
end

-- how close a quest giver is: 2 in your zone, 1 on your continent
local function nearness(giver)
    local spot = HP.GiverSpot(giver)
    local here = Number(Call(C_Map and C_Map.GetBestMapForUnit, "player"))
    if not spot or not here then return 0 end
    if here == spot.map then return 2 end
    local mine = continentOf(here)
    return mine and mine == continentOf(spot.map) and 1 or 0
end

-- One line per quest chain that fits you. Several trainers send you to the
-- same taming quests: they count as one chain, and the giver closest to you
-- (or the one you already went to) stands for it.
function HP.ClassQuests()
    local level = Number(Call(UnitLevel, "player")) or 1
    local result, byEnd = {}, {}
    for _, chain in ipairs(HP.ClassQuestChains) do
        if fitsPlayer(chain) then
            local steps = #chain.steps
            local finished, current = 0, nil
            for index, id in ipairs(chain.steps) do
                if done(id) then finished = index end
                if not current and inLog(id) then current = index end
            end
            local step = current or math.min(finished + 1, steps)
            local id = chain.steps[step]
            local giver = step > 1 and HP.StepGivers[id] or chain.giver
            local line = {
                id = chain.steps[1], next = id, title = chain.title, level = chain.level, giver = giver, step = step, steps = steps,
                done = finished == steps, inLog = current ~= nil, locked = level < chain.level,
                -- the start another trainer gives is no longer needed once you are on the way
                score = (finished > 0 or current) and 10 + (chain.steps[1] == id and 1 or 0) or nearness(chain.giver),
            }
            local last = chain.steps[steps]
            local other = byEnd[last]
            if not other then
                result[#result + 1] = line
                byEnd[last] = #result
            elseif line.score > result[other].score then
                result[other] = line
            end
        end
    end
    return result
end
