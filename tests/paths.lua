-- beasts that have to be called: the way in the journal, its places on our map
local HP = ...
local L = HP.L
local position = HP.MapPosition

for id, path in pairs(HP.Reference.beastPaths) do
    assert(HP.Reference.wildlife[id], "the beast of a way is missing from the wildlife data: " .. id)
    assert(L(path.warning) ~= path.warning, "German for: " .. path.warning)
    for _, step in ipairs(path.steps) do
        assert(L(step.text) ~= step.text, "German for: " .. step.text)
        assert(step.item and step.name or L(step.title) ~= step.title, "title of a step")
        for _, spot in ipairs(HP.PathSpots(path, step)) do assert(HP.HasLocation(spot)) end
    end
end

local CAT = 268231
local path = HP.BeastPath(CAT)
assert(path and not HP.BeastPath(922) and not HP.BeastPath(nil))

-- one place for the cat itself, the lantern, wherever the addon asks for it
local places = HP.JournalLocations(CAT)
assert(#places == 1 and places[1].x == .264 and places[1].y == .649)
assert(HP.BeastSpots({ CAT }, 58)[1].x == .264)

-- the nearest figurine first
HP.MapPosition = function() return 2482, .48, .83 end
local figurines = HP.PathSpots(path, path.steps[1])
assert(#figurines == 8 and figurines[1].x == .483 and figurines[1].y == .827)

HP.OpenJournal(CAT)
local journal = HunterPilotJournal
assert(journal.selection == CAT)
local steps, warned = {}, false
for i = 1, journal.used do
    local line = journal.detailRows[i]
    local number = tonumber((line.title.text or ""):match("^Schritt (%d)"))
    if number then
        steps[number] = line
        assert(i == number, "the way comes first")
    end
    warned = warned or line.title.text == "Achtung, andere Jäger"
end
assert(#steps == 3 and warned)
assert(steps[1].title.text:find("Corrupted Cat Figurine", 1, true) and steps[1].body.text:find("8 Fundorte, nächster 48.3 / 82.7", 1, true),
    steps[1].body.text)
assert(steps[1].action:IsShown() and steps[2].action:IsShown() and not steps[3].action:IsShown())

-- the simulated client has pictures for one zone only
local layers = C_Map.GetMapArtLayers
C_Map.GetMapArtLayers = function() return layers(1429) end

-- all eight on our map, each can be made the target
steps[1].action.scripts.OnClick(steps[1].action)
local map = HunterPilotMap
assert(map:IsVisible() and map.spot.x == .483 and not map.wish:IsShown())
local seen = { [map.spot.x .. "/" .. map.spot.y] = true }
for i = 1, 7 do
    assert(map.dots[i]:IsShown())
    seen[map.dots[i].spot.x .. "/" .. map.dots[i].spot.y] = true
end
local count = 0
for _ in pairs(seen) do count = count + 1 end
assert(count == 8 and not (map.dots[8] and map.dots[8]:IsShown()))
local other = map.dots[3].spot
map.dots[3].scripts.OnClick(map.dots[3])
assert(map.spot == other)
steps[2].action.scripts.OnClick(steps[2].action)
assert(map.spot.x == .264 and not map.dots[1]:IsShown())

-- opened from anywhere else the map says that the cat does not just stand there
HP.ShowMap(places[1], "Ta'shkal")
assert(map.status.text:find("erst gerufen", 1, true))

-- without a position and with the item name of the client
HP.MapPosition = function() end
local names = C_Item.GetItemNameByID
C_Item.GetItemNameByID = function(id) return id == 276909 and "Name vom Client" or names(id) end
HP.OpenJournal(CAT)
assert(steps[1].title.text == "Schritt 1 · Name vom Client" and steps[1].body.text:find("einer davon", 1, true))

-- other beasts show no way, and a client without the new file still works
HP.OpenJournal(922)
assert(not (journal.detailRows[1].title.text or ""):find("^Schritt"))
local paths = HP.Reference.beastPaths
HP.Reference.beastPaths = nil
HP.OpenJournal(CAT)
assert(not (journal.detailRows[1].title.text or ""):find("^Schritt"))
HP.Reference.beastPaths, HP.MapPosition, C_Item.GetItemNameByID = paths, position, names
C_Map.GetMapArtLayers = layers
map:Hide()
