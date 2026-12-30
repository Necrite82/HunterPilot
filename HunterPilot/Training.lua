local _, HP = ...
local Call, Text, Number, L = HP.Call, HP.Text, HP.Number, HP.L
local ref = HP.Reference
local bySpell = {}
local byTeacher = {}
local liveCosts = {}
local costPet
local tameCast
local journalRevision=0

function HP.JournalDataRevision()
    return journalRevision
end

function HP.InvalidateJournalRanks()
    journalRevision=journalRevision+1
end
for _, group in ipairs(ref.abilities) do
    for _, rank in ipairs(group.ranks) do
        local entry = {group=group,rank=rank}
        bySpell[rank.spell] = entry
        for _, id in ipairs(rank.teachers or {}) do
            byTeacher[id] = byTeacher[id] or {}
            table.insert(byTeacher[id],entry)
        end
    end
end

function HP.StartTameObservation(target,castGUID,spell)
    target,castGUID,spell=Text(target),Text(castGUID),Number(spell)
    if not HP.db.recordOwnTames or spell~=1515 or not (target and castGUID) then return end
    local name=Text(Call(UnitName,"target"))
    local npc=HP.CreatureID(Call(UnitGUID,"target"))
    if not npc or target~=name or HP.Reference.excludedBeasts[npc] then return end
    local map,x,y=HP.MapPosition()
    tameCast={cast=castGUID,npc=npc,name=name,level=Number(Call(UnitLevel,"target")) or 0,
        family=Text(Call(UnitCreatureFamily,"target")),previous=Text(Call(UnitGUID,"pet")),expires=HP.Now()+35,
        spots=map and x and y and {{map,math.floor(x*1000+.5),math.floor(y*1000+.5)}} or {}}
end

function HP.EndTameObservation(castGUID,spell,success)
    if not tameCast or Number(spell)~=1515 or tameCast.cast~=Text(castGUID) then return end
    if success then tameCast.succeeded=true else tameCast=nil end
    return success
end

function HP.ResetTameObservation()
    tameCast=nil
end

local bookCache

-- Beast tooltips ask for this on every hover; the pet spellbook only changes
-- with SPELLS_CHANGED (new revision) or another pet, so keep it for a moment.
local function petSpellCount()
    local api = C_SpellBook or {}
    return Number(Call(api.HasPetSpells)) or Number(Call(HasPetSpells))
end

local function readPetBook(count)
    local api = C_SpellBook or {}
    if not count or count < 1 then return {}, {}, false end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
    local entries, current, complete = {}, {}, count<=100
    for i=1,math.min(count,100) do
        local info = bank and Call(api.GetSpellBookItemInfo,i,bank)
        local name, sub
        if bank then name, sub = Call(api.GetSpellBookItemName,i,bank) end
        if not Text(name) then name, sub = Call(GetSpellBookItemName,i,"pet") end
        local spell = type(info)=="table" and (Number(info.spellID) or Number(info.actionID))
        if not spell and GetSpellBookItemInfo then
            local _, id = Call(GetSpellBookItemInfo,i,"pet")
            spell = Number(id)
        end
        if not spell then complete=false end
        if Text(name) or spell then
            local indexed = spell and bySpell[spell]
            entries[#entries+1] = {spell=spell,name=Text(name) or HP.SpellName(spell,"?"),sub=Text(sub)}
            if indexed then
                local key, rank = indexed.group.key, indexed.rank.rank
                current[key] = math.max(current[key] or 0,rank)
            end
        end
    end
    return entries, current, #entries>0, complete
end

local function petBook(cached)
    local guid, now, count = Text(Call(UnitGUID,"pet")), HP.Now(), petSpellCount()
    local c = bookCache
    if cached and c and c.guid==guid and c.count==count and c.revision==journalRevision and now-c.at<2 then
        return c.entries, c.current, c.readable, c.complete
    end
    local entries, current, readable, complete = readPetBook(count)
    bookCache = {guid=guid,count=count,revision=journalRevision,at=now,
        entries=entries,current=current,readable=readable,complete=complete}
    return entries, current, readable, complete
end

function HP.RememberTame(pet)
    local pending=tameCast
    if not pending then return end
    if not HP.db.recordOwnTames or pending.expires<HP.Now() then tameCast=nil;return end
    if not (pending.succeeded and pet and pet.guid and pet.guid~=pending.previous and pet.family) then return end
    if (pet.creatureID and pet.creatureID~=pending.npc) or (pending.family and pet.family~=pending.family) then
        tameCast=nil
        return
    end
    local entries,_,_,complete=petBook()
    if not complete then return end
    local spells={}
    for _,record in ipairs(entries) do
        local entry=bySpell[record.spell]
        if entry and entry.group.source=="tame" then spells[record.spell]=true end
    end
    if next(spells) then
        HP.db.observedTames[pending.npc]={spells=spells,name=pending.name,level=pending.level,family=pending.family,
            spots=pending.spots,build=Text(select(2,Call(GetBuildInfo)))}
        HP.InvalidateJournalRanks()
        tameCast=nil
    end
end

local function hunterKnows(rank)
    -- A newly tamed pet may know its own spell before the hunter can teach it.
    return HP.db.training[rank.spell]==true or (rank.teach
        and (HP.db.training[rank.teach]==true
        or (Call(C_SpellBook and C_SpellBook.IsSpellKnown,rank.teach) or Call(IsPlayerSpell,rank.teach))==true))
end

function HP.HunterKnowsRank(rank) return not not hunterKnows(rank) end

-- Observe ranks the hunter can teach when the native Beast Training window is open.
function HP.RecordTraining()
    local title = Text(Call(GetCraftDisplaySkillLine)) or Text(Call(GetCraftName))
    if not title or (title ~= HP.SpellName(5149,"Beast Training") and title~="Beast Training"
        and title~="Tierausbildung" and title~=BEAST_TRAINING) then return end
    costPet = Text(Call(UnitGUID,"pet"))
    liveCosts = {}
    local byName = {}
    for _, group in ipairs(ref.abilities) do
        for _, rank in ipairs(group.ranks) do
            local name = HP.Fold(HP.SpellName(rank.spell,group.name))
            byName[name] = byName[name] or {}
            byName[name][rank.rank] = rank
        end
    end
    for i=1,math.min(200,Number(Call(GetNumCrafts)) or 0) do
        local name, sub, kind, _, _, cost = Call(GetCraftInfo,i)
        if Text(name) and kind~="header" then
            local group = byName[HP.Fold(name)]
            local rank = group and group[tonumber((Text(sub) or ""):match("%d+")) or 1]
            if rank then
                local points = Number(cost)
                if not HP.db.training[rank.spell] then HP.InvalidateJournalRanks() end
                HP.db.training[rank.spell] = true
                if points and points>=0 then liveCosts[rank.spell]=points end
            end
        end
    end
end

local function validFamily(group, family)
    if #group.families==0 then return true end
    for _, name in ipairs(group.families) do if HP.Fold(name)==family then return true end end
    return false
end

local function wildEntries(creatureID)
    local entries,localGroups={},{}
    local observed=HP.db.observedTames and HP.db.observedTames[creatureID]
    for spell in pairs(observed and observed.spells or {}) do
        local entry=bySpell[spell]
        if entry then
            entries[#entries+1]={group=entry.group,rank=entry.rank,observed=true}
            localGroups[entry.group.key]=true
        end
    end
    for _,entry in ipairs(byTeacher[creatureID] or {}) do
        if not localGroups[entry.group.key] then entries[#entries+1]=entry end
    end
    return entries
end

function HP.TamingRanks(creatureID)
    local result={}
    for _,entry in ipairs(wildEntries(creatureID)) do
        local rank,group=entry.rank,entry.group
        result[#result+1]={key=group.key,spell=rank.spell,name=HP.SpellName(rank.spell,L(group.name)),
            baseName=group.name,families=group.families,rank=rank.rank,hunterKnown=not not hunterKnows(rank),
            level=rank.level,observed=entry.observed}
    end
    return result
end

function HP.WildRankFit(rank,pet)
    if not pet then return "absent" end
    local family=HP.Fold(ref.families[HP.Fold(pet.family)] or pet.family)
    local petRank=pet.ranks and pet.ranks[rank.key]
    if petRank and petRank>rank.rank then return "higher",petRank end
    if petRank==rank.rank then return "known",petRank end
    local compatible=#rank.families==0 or (family~="" and validFamily(rank,family))
    if family~="" and not compatible then return "family" end
    if compatible and pet.level and pet.level>0 then
        if pet.level<rank.level then return "later" end
        if pet.ranks then return petRank and "lower" or "missing",petRank end
    end
    return "unknown"
end

function HP.WildRanks(creatureID, cached)
    local ranks=HP.TamingRanks(creatureID)
    if #ranks==0 then return end
    local hasPet=Call(UnitExists,"pet")==true
    local family=hasPet and Text(Call(UnitCreatureFamily,"pet"))
    local level=hasPet and Number(Call(UnitLevel,"pet"))
    local locale=Call(GetLocale)
    if family and (locale=="deDE" or locale=="enUS" or locale=="enGB" or ref.families[HP.Fold(family)]) then
        family=HP.Fold(ref.families[HP.Fold(family)] or family)
    else family=nil end
    local current, complete
    if hasPet then
        local _, ranks, _, fullyRead=petBook(cached)
        current,complete=ranks,fullyRead
    end
    for _,rank in ipairs(ranks) do
        rank.petStatus,rank.petRank=HP.WildRankFit(rank,hasPet and {family=family,level=level,ranks=current} or nil)
        if not complete and (rank.petStatus=="lower" or rank.petStatus=="missing") then rank.petStatus="unknown" end
    end
    return ranks
end

function HP.PinnedTameRank(ranks)
    if not HP.db.tameTracking then return end
    local goal=HP.db.petGoal
    local legacy=HP.db.tameRank
    for _,rank in ipairs(ranks or {}) do
        if not rank.hunterKnown then
            if goal and not goal.completed and rank.spell==goal.spell then return rank,goal.pet.name end
            if type(legacy)=="table" and rank.spell==legacy.spell then return rank,HP.Text(legacy.pet) end
        end
    end
end

local function trainingCost(rank, group, already, cost)
    if cost~=nil then return cost end
    if not rank.points then return nil end
    local previous = group.ranks[already]
    if already>0 and not (previous and previous.points) then return nil end
    return math.max(0,rank.points-(previous and previous.points or 0))
end

function HP.GoalRank(spell,pet)
    local entry=bySpell[spell]
    if not (entry and pet) then return end
    local group,rank=entry.group,entry.rank
    local family=HP.Fold(ref.families[HP.Fold(pet.family)] or pet.family)
    if family=="" or not validFamily(group,family) then return end
    local already=pet.ranks and pet.ranks[group.key] or 0
    local points=trainingCost(rank,group,already,pet.guid and pet.guid==costPet and liveCosts[spell] or nil)
    local known=hunterKnows(rank)
    local state
    if already>=rank.rank then state=6
    elseif not pet.level or pet.level<rank.level then state=5
    elseif not known then state=3
    elseif not (points and pet.points) then state=4
    elseif points>pet.points then state=2
    else state=1 end
    return {spell=spell,key=group.key,name=HP.SpellName(spell,L(group.name)),rank=rank.rank,level=rank.level,
        points=points,state=state,hunterKnown=known,source=group.source,teachers=rank.teachers}
end

local function earliestWildLevel(teachers)
    local lowest
    for _, id in ipairs(teachers or {}) do
        local beast=ref.teachers[id]
        if beast and beast.level>0 and (not lowest or beast.level<lowest) then lowest=beast.level end
    end
    return lowest
end

function HP.RankSourceText(row)
    local source=L(row.source=="tame" and "Learn by taming" or "Pet trainer")
    if row.wildLevel then source=source.." · "..L("Known wild teacher around level %d"):format(row.wildLevel) end
    local known=L(row.hunterKnown and "Hunter knows this rank" or "Hunter knowledge not confirmed")
    return source.." · "..known
end

local function trainingRows(pet, current, readable, showAll)
    local rows = {}
    if not pet then return rows end
    local family = HP.Fold(ref.families[HP.Fold(pet.family)] or pet.family)
    for _, group in ipairs(ref.abilities) do
        local already = current[group.key] or 0
        if already>0 or validFamily(group,family) then
            local best, nextRank
            local visible = {}
            for _, rank in ipairs(group.ranks) do
                local knows = hunterKnows(rank)
                local points = trainingCost(rank,group,already,pet.guid and pet.guid==costPet and liveCosts[rank.spell] or nil)
                local state, label
                if already>=rank.rank then state,label=6,L("Known by your pet")
                elseif not pet.level or pet.level<rank.level then
                    state,label=5,L("Pet level %d required"):format(rank.level)
                elseif not readable then state,label=4,L("Check Beast Training")
                elseif not knows then
                    state,label=3,group.source=="trainer" and L("Pet trainer") or L("Learn by taming")
                elseif points and pet.points and points>pet.points then
                    state,label=2,L("%d more training points needed"):format(points-pet.points)
                elseif points and pet.points then state,label=1,L("Ready to teach")
                else state,label=2,L("Additional point cost unconfirmed") end
                local row = {
                    key=group.key, spell=rank.spell, name=HP.SpellName(rank.spell,group.name), rank=rank.rank, level=rank.level,
                    points=points, state=state, label=label, source=group.source, teachers=rank.teachers,
                    hunterKnown=not not knows,wildLevel=earliestWildLevel(rank.teachers),
                }
                visible[#visible+1]=row
                if state==5 then nextRank=nextRank or row
                elseif state<6 and (not best or state<=best.state) then best=row end
            end
            if showAll then
                for _, row in ipairs(visible) do rows[#rows+1]=row end
            else
                if best then rows[#rows+1]=best end
                if nextRank then rows[#rows+1]=nextRank end
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.state~=b.state then return a.state<b.state end
        if a.state==5 and a.level~=b.level then return a.level<b.level end
        if a.name~=b.name then return a.name<b.name end
        return a.rank<b.rank
    end)
    return rows
end

function HP.TrainingRows(pet, showAll)
    local book, current, readable, complete = petBook()
    return trainingRows(pet,current,readable,showAll),book,readable,complete
end

function HP.CaptureTrainingPet(pet)
    if not (pet and pet.family and pet.level) then return end
    local _, current, _, complete = petBook()
    if not complete then return end
    return {name=pet.name,family=pet.family,level=pet.level,points=pet.points,
        guid=pet.guid,petNumber=pet.petNumber,ranks=current}
end

function HP.PetTrainingPlanRows(pet)
    return trainingRows(pet,pet.ranks,true,true)
end

function HP.BeastPath(id)
    return id and ref.beastPaths and ref.beastPaths[id]
end

-- 2.1: every place a beast is known to stand: own tames first, then the reference spots, then all spawn
-- points from ForeverDB (QuestieDB, VMaNGOS and players' recordings). Points closer than 1.5 % are one.
function HP.WildlifePoints(id, observed, reference)
    local points, seen = {}, {}
    local function add(map, x, y)
        if not (map and x and y) then return end
        local key = map..":"..math.floor(x/15)..":"..math.floor(y/15)
        if not seen[key] then seen[key] = true; points[#points+1] = {map, x, y} end
    end
    for _, point in ipairs(observed and observed.spots or {}) do add(point[1], point[2], point[3]) end
    -- a beast that has to be called has one place only: where it is called
    local path = HP.BeastPath(id)
    if path then add(path.map, path.x, path.y) return points end
    for _, point in ipairs(reference and reference.spots or {}) do add(point[1], point[2], point[3]) end
    for map, values in pairs(reference and reference.spawns or {}) do
        for i = 1, #values - 1, 2 do add(map, values[i], values[i+1]) end
    end
    return points
end

function HP.BeastSpots(ids, playerLevel, outdoor)
    local map, x, y = HP.MapPosition()
    local spots = {}
    for _, id in ipairs(ids or {}) do
        local observed=HP.db.observedTames and HP.db.observedTames[id]
        local teacher = observed or ref.wildlife[id] or ref.teachers[id]
        if teacher then
            local closest
            local reference=ref.wildlife[id] or ref.teachers[id]
            local points=HP.WildlifePoints(id,observed,reference)
            for _, point in ipairs(points) do
                local mapInfo=outdoor and Call(C_Map and C_Map.GetMapInfo,point[1])
                local mapType=type(mapInfo)=="table" and Number(mapInfo.mapType)
                if not mapType or mapType<=3 then
                    local here = point[1]==map
                    local spot = {creatureID=id,name=observed and observed.name or HP.JournalName(reference or teacher),level=teacher.level,map=point[1],x=point[2]/1000,y=point[3]/1000,
                        here=here,distance=math.huge}
                    if here and x and y then spot.distance=(spot.x-x)^2+(spot.y-y)^2 end
                    if not closest or (spot.here and not closest.here) or spot.distance<closest.distance then closest=spot end
                end
            end
            if closest then
                local minimum=teacher.minLevel or closest.level
                -- an own tame whose level could not be read is stored as 0: use the
                -- reference level, and without one treat it as reachable
                if observed and (minimum or 0)<=0 and reference then
                    minimum=reference.minLevel or reference.level or minimum
                    closest.level=reference.level or closest.level
                end
                closest.eligible = playerLevel~=nil and ((minimum or 0)<=0 and observed~=nil or minimum>0 and minimum<=playerLevel)
                spots[#spots+1]=closest
            end
        end
    end
    table.sort(spots,function(a,b)
        if a.eligible~=b.eligible then return a.eligible end
        if a.here~=b.here then return a.here end
        if a.distance~=b.distance then return a.distance<b.distance end
        if a.level~=b.level then return a.level<b.level end
        return a.name<b.name
    end)
    return spots
end

function HP.TeachingSpots(row, playerLevel)
    if not row then return {} end
    local ids,seen={},{}
    local function include(id) if not seen[id] then ids[#ids+1]=id;seen[id]=true end end
    for _,id in ipairs(row.teachers or {}) do
        local observation=HP.db.observedTames and HP.db.observedTames[id]
        local otherRank
        for spell in pairs(observation and observation.spells or {}) do
            if bySpell[spell] and bySpell[spell].group.key==row.key and spell~=row.spell then otherRank=true;break end
        end
        if not otherRank then include(id) end
    end
    for id,observation in pairs(HP.db.observedTames or {}) do if observation.spells[row.spell] then include(id) end end
    return HP.BeastSpots(ids,playerLevel)
end
