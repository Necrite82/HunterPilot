local _, HP = ...
local Call, Number, Text=HP.Call,HP.Number,HP.Text
local ref=HP.Reference
local foodType={meat="m",fleisch="m",fish="f",fisch="f",fungus="u",pilz="u",pilze="u",
    bread="b",brot="b",cheese="c",kaese="c",fruit="r",obst="r",fruechte="r",
    carne="m",pescado="f",hongo="u",hongos="u",pan="b",queso="c",fruta="r"}

local function petDiet(pet)
    local types=Call(C_PetInfo and C_PetInfo.GetPetFoodTypes)
    local codes={}
    for _,name in ipairs(type(types)=="table" and types or {}) do
        local code=foodType[HP.Fold(name)]
        if code then codes[#codes+1]=code end
    end
    if #codes>0 then return table.concat(codes) end
    local family=HP.Fold(pet and pet.family)
    for name,diet in pairs(ref.foodDiets) do
        if HP.Fold(ref.families[family] or family)==HP.Fold(name) then return diet end
    end
end

local function world(map,x,y)
    local vector=Call(CreateVector2D,x,y)
    if not vector then return end
    local continent,point=Call(C_Map and C_Map.GetWorldPosFromMapPos,map,vector)
    if not point then return end
    local wx,wy=Call(point.GetXY,point)
    if Number(continent) and Number(wx) and Number(wy) then return continent,wx,wy end
end

function HP.NearestSupplySpot(spots, matches)
    local map,x,y=HP.MapPosition()
    if not (map and x and y) then return end
    local continent,px,py=world(map,x,y)
    local best,distance,localSpot,localDistance
    for _,vendor in ipairs(spots) do
        if HP.HasLocation(vendor) and (not matches or matches(vendor)) then
            local length
            if vendor.map==map then
                length=(x-vendor.x)^2+(y-vendor.y)^2
                if not localDistance or length<localDistance then localSpot,localDistance=vendor,length end
            end
            if continent then
                local area,vx,vy=world(vendor.map,vendor.x,vendor.y)
                length=area==continent and (px-vx)^2+(py-vy)^2 or nil
            else length=nil end
            if length and (not distance or length<distance) then best,distance=vendor,length end
        end
    end
    return best or localSpot
end

function HP.SupplyFaction()
    local faction=Text(Call(UnitFactionGroup,"player"))
    return faction and faction:sub(1,1)
end

function HP.NearestFoodVendor(pet)
    local diet,faction=petDiet(pet),HP.SupplyFaction()
    if not diet then return end
    return HP.NearestSupplySpot(ref.foodVendors,function(vendor)
        return (vendor.faction=="N" or vendor.faction==faction) and vendor.diet:find("["..diet.."]")~=nil
    end)
end

-- Food candidates that can appear as NPC loot. The active client filters suitability,
-- the installed Forever dataset supplies the actual item-to-NPC links and positions.
local foodItems={769,1015,1080,1468,2672,2673,2674,2677,2886,3172,3173,3404,3685,
    3730,3731,4337,5465,5466,5467,5468,5469,5470,5503,5504,6289,6308,6361,6362,
    729,731,723,12037,12184,12202,12203,12204,12205,12206,12207,12208,13754,13755,13756,13758,13759}
local questieMaps,questieSource

function HP.ForeverQuestie()
    local db=LibQuestieDB
    if type(db)~="table" or Call(db.RequireContract,1)~=true then return end
    local status=db.ModeIndicator and Call(db.ModeIndicator.GetStatus)
    local flavor=type(status)=="table" and Text(status.expansion)
    if not flavor then
        flavor=Text(Call((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata,db.addonName or "QuestieDB","X-Flavor"))
    end
    if flavor~="Forever" or not (db.Item and db.Npc and db.Support) then return end
    if db~=questieSource or not questieMaps then
        local zone=Call(db.Support.Get,"ZoneDB")
        local private=type(zone)=="table" and zone.private
        local values=type(private)=="table" and Text(private.areaIdToUiMapId)
        if not values then return end
        questieMaps={}
        for area,map in values:gmatch("%[(%d+)%]%s*=%s*(%d+)") do questieMaps[tonumber(area)]=tonumber(map) end
        for area,map in (Text(private.areaIdToUiMapIdOverride) or ""):gmatch("%[(%d+)%]%s*=%s*(%d+)") do
            questieMaps[tonumber(area)]=tonumber(map)
        end
        questieSource=db
    end
    return db,questieMaps
end

function HP.QuestieNPCSpots(db,maps,id,onlyMap)
    local spots={}
    local spawns=Call(db.Npc.Get,id,"spawns")
    if type(spawns)~="table" then return spots end
    local name=Text(Call(db.Npc.Get,id,"name"))
    if not name then return spots end
    for area,points in pairs(spawns) do
        local map=maps[area]
        if map and (not onlyMap or map==onlyMap) and type(points)=="table" then
            for _,point in ipairs(points) do
                if type(point)=="table" then
                    local sx,sy=Number(point[1]),Number(point[2])
                    if sx and sy and sx>=0 and sy>=0 and sx<=100 and sy<=100
                        and (sx>0 or sy>0) and (not point[3] or point[3]==0) then
                        spots[#spots+1]={map=map,x=sx/100,y=sy/100,name=name}
                    end
                end
            end
        end
    end
    return spots
end

function HP.NearbyFoodDrop(pet)
    local map,x,y=HP.MapPosition()
    local db,maps=HP.ForeverQuestie()
    if not (pet and map and x and y and db) then return end
    local best,distance
    for _,item in ipairs(foodItems) do
        if HP.CanFeedItem(item) then
            local ids=Call(db.Item.Get,item,"npcDrops")
            for _,npc in ipairs(type(ids)=="table" and ids or {}) do
                for _,spot in ipairs(HP.QuestieNPCSpots(db,maps,npc,map)) do
                    local length=(x-spot.x)^2+(y-spot.y)^2
                    if not distance or length<distance then spot.item=item;best,distance=spot,length end
                end
            end
        end
    end
    return best
end
