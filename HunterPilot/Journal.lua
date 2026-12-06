local _, HP = ...
local Call, Text, Number, L = HP.Call, HP.Text, HP.Number, HP.L
local ref = HP.Reference

local function fold(text)
    return HP.Fold(text):gsub("%s+", " "):match("^%s*(.-)%s*$")
end

local function contains(text, query)
    return fold(text):find(query, 1, true) ~= nil
end

function HP.JournalName(beast)
    return (GetLocale and GetLocale()=="deDE" and beast.de) or beast.name
end

local traitSpeeds={
    ["Faster Attack"]={1.7,1.6,1.5,1.4,1.3,1.2,1.0},
    ["Slower Attack"]={[2]=2.5,[3]=2.7},
}

function HP.JournalAttackSpeed(beast)
    local trait=beast.trait
    local speeds=trait and traitSpeeds[trait.name]
    return speeds and speeds[trait.rank]
end

local function journalMaps(beast, observed)
    local maps = {}
    for _, map in ipairs(beast.maps or {}) do maps[map] = true end
    for _, spot in ipairs(observed and observed.spots or {}) do maps[spot[1]] = true end
    return maps
end

local function rankMatches(rank, query)
    return contains(rank.name.." "..rank.rank,query)
        or contains(rank.name.." "..L("Rank %d"):format(rank.rank),query)
        or contains(rank.baseName.." "..rank.rank,query)
end

function HP.JournalFind(filters, playerMap, playerLevel)
    local query, results = fold(filters.query), {}
    local observed = HP.db.observedTames or {}
    local zones = {}
    local function consider(id, beast)
        if ref.excludedBeasts[id] or not beast.name then return end
        if filters.family and beast.family~=filters.family then return end
        local maps = journalMaps(beast, observed[id])
        local here = playerMap~=nil and maps[playerMap]==true
        if filters.zone and not here then return end
        local minimum = beast.minLevel or beast.level
        if filters.level and not (playerLevel and minimum and minimum>0 and minimum<=playerLevel) then return end
        local name = HP.JournalName(beast)
        local matched = query=="" or contains(name,query) or contains(beast.name,query)
            or contains(L(beast.family or ""),query)
        if not matched then
            for map in pairs(maps) do
                zones[map] = zones[map] or HP.MapName(map)
                if contains(zones[map],query) then matched=true;break end
            end
        end
        if not matched or filters.newRank then
            for _, rank in ipairs(HP.TamingRanks(id)) do
                if (matched or rankMatches(rank,query)) and (not filters.newRank or not rank.hunterKnown) then
                    matched=true
                    results[#results+1]={id=id,beast=beast,name=name,here=here,matchSpell=rank.spell}
                    return
                end
            end
            return
        end
        results[#results+1]={id=id,beast=beast,name=name,here=here}
    end
    for id,beast in pairs(ref.wildlife) do consider(id,beast) end
    for id,beast in pairs(observed) do
        if not ref.wildlife[id] then consider(id,beast) end
    end
    table.sort(results,function(a,b)
        if a.here~=b.here then return a.here end
        local first,second=fold(a.name),fold(b.name)
        if first~=second then return first<second end
        return a.id<b.id
    end)
    return results
end

function HP.JournalLocations(id)
    local beast=ref.wildlife[id]
    local observation=HP.db.observedTames and HP.db.observedTames[id]
    local source=beast or observation
    if not source then return {} end
    local playerMap,x,y=HP.MapPosition()
    local spots,seen={},{}
    local function add(record)
        for _,point in ipairs(record and record.spots or {}) do
            local key=table.concat(point,":")
            local here=point[1]==playerMap
            local spot={creatureID=id,name=HP.JournalName(source),map=point[1],x=point[2]/1000,y=point[3]/1000,here=here}
            if not seen[key] and HP.HasLocation(spot) then
                seen[key]=true
                spot.distance=here and x and y and (spot.x-x)^2+(spot.y-y)^2 or math.huge
                spots[#spots+1]=spot
            end
        end
    end
    add(observation)
    add(beast)
    table.sort(spots,function(a,b)
        if a.here~=b.here then return a.here end
        if a.distance~=b.distance then return a.distance<b.distance end
        if a.map~=b.map then return a.map<b.map end
        if a.x~=b.x then return a.x<b.x end
        return a.y<b.y
    end)
    return spots
end

function HP.JournalTamingStatus(id, ranks)
    if ref.disputed[id] then return L("Some ranks have conflicting reports") end
    local beast=ref.wildlife[id]
    if (HP.db.observedTames and HP.db.observedTames[id]) or (beast and beast.taming=="observed") then return L("Tame observed") end
    if #ranks>0 then return L("Ranks from the reference") end
    return HP.TamingStatus(id)
end

function HP.RecordJournalPet(pet)
    if not (pet and pet.petNumber) or Call(InCombatLockdown)==true then return end
    local snapshot=HP.CaptureTrainingPet(pet)
    if snapshot then HP.db.journalSpellbooks[pet.petNumber]=snapshot end
end

function HP.RecordJournalStable()
    local api=C_StableInfo
    if not api or Call(api.IsAtStableMaster)~=true then return end
    local list=Call(api.GetStabledPetList)
    if type(list)~="table" then return end
    local stable,count={},0
    for _,value in pairs(list) do
        local pet=HP.Read(value)
        if type(pet)=="table" then
            local number=Number(pet.petNumber)
            local name,family,level=Text(pet.name),Text(pet.familyName),Number(pet.level)
            if number and number>0 and name and family and level and level>0 then
                stable[number]={petNumber=number,name=name,family=family,level=level}
                count=count+1
            end
        end
    end
    local expected=Number(Call(api.GetNumStablePets))
    if expected and count~=expected then return end
    HP.db.journalStable=stable
    local slots=Number(Call(api.GetNumStableSlots))
    local map,x,y=HP.MapPosition()
    local spot={map=map,x=x,y=y,name=L("Last visited stable")}
    HP.db.journalStableInfo={free=slots and math.max(0,slots-count),spot=HP.HasLocation(spot) and spot or nil}
end

function HP.JournalPets(active)
    local others={}
    local pinned=HP.db.trainingPet
    for number,pet in pairs(HP.db.journalStable) do
        if not active or active.petNumber~=number then
            local saved=HP.db.journalSpellbooks[number]
            local samePet=saved and saved.name==pet.name and saved.family==pet.family and saved.level==pet.level
            others[#others+1]={name=pet.name,family=pet.family,level=pet.level,petNumber=number,
                ranks=samePet and saved.ranks or nil,stabled=true}
        end
    end
    local sameActive=pinned and active and ((pinned.petNumber and pinned.petNumber==active.petNumber)
        or (not pinned.petNumber and pinned.guid and pinned.guid==active.guid))
    if pinned and not sameActive and not (pinned.petNumber and HP.db.journalStable[pinned.petNumber]) then
        others[#others+1]=pinned
    end
    table.sort(others,function(a,b)
        if a.name~=b.name then return a.name<b.name end
        return (a.petNumber or 0)<(b.petNumber or 0)
    end)
    return active and (HP.CaptureTrainingPet(active) or active),others
end
