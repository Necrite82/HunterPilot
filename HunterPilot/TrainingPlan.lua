local _, HP = ...

local function samePet(saved, active)
    if not active then return false end
    if saved.petNumber and active.petNumber then return saved.petNumber==active.petNumber end
    return saved.guid~=nil and saved.guid==active.guid
end

local function byName(a,b)
    if a.name~=b.name then return a.name<b.name end
    return a.spell<b.spell
end

local function bestSpot(a,b)
    if a.here~=b.here then return a.here end
    if a.distance~=b.distance then return a.distance<b.distance end
    if a.level~=b.level then return a.level<b.level end
    return a.creatureID<b.creatureID
end

local function addWildRank(candidates,rank,spots)
    for _,spot in ipairs(spots) do
        if spot.eligible then
            local beast=candidates[spot.creatureID]
            if not beast then
                beast={spot=spot,ranks={}}
                candidates[spot.creatureID]=beast
            end
            beast.ranks[#beast.ranks+1]=rank
        end
    end
end

local function chooseBeasts(candidates)
    local beasts, covered = {}, {}
    while true do
        local best, pending
        for _,beast in pairs(candidates) do
            local ranks={}
            for _,rank in ipairs(beast.ranks) do
                if not covered[rank] then ranks[#ranks+1]=rank end
            end
            if #ranks>0 and (not best or #ranks>#pending or (#ranks==#pending and bestSpot(beast.spot,best.spot))) then
                best,pending=beast,ranks
            end
        end
        if not best then break end
        table.sort(pending,byName)
        beasts[#beasts+1]={spot=best.spot,ranks=pending}
        for _,rank in ipairs(pending) do covered[rank]=true end
        candidates[best.spot.creatureID]=nil
    end
    return beasts
end

function HP.TrainingPlan(active, hunterLevel, useActive)
    local saved=not useActive and HP.db.trainingPet or nil
    local snapshot=HP.CaptureTrainingPet(active)
    local live=(not saved or samePet(saved,active)) and snapshot
    if saved and live then HP.db.trainingPet=live end
    local pet=live or saved
    if not pet then return end

    local plan={pet=pet,live=not not live,pinned=saved~=nil,known={},trainer={},practice={},unavailable={}}
    local groups,candidates={},{}
    for _,rank in ipairs(HP.PetTrainingPlanRows(pet)) do
        if rank.state<5 then
            groups[rank.key]=groups[rank.key] or {wild={}}
            local group=groups[rank.key]
            if rank.hunterKnown then
                if not group.known or rank.rank>group.known.rank then group.known=rank end
                if rank.state==1 and (not group.ready or rank.rank>group.ready.rank) then group.ready=rank end
            elseif rank.source=="tame" then
                group.wild[#group.wild+1]=rank
            elseif not group.trainer or rank.rank>group.trainer.rank then group.trainer=rank end
        end
    end
    for _,group in pairs(groups) do
        local known=group.known and group.known.rank or 0
        if group.known then plan.known[#plan.known+1]=group.ready or group.known end
        if group.trainer and group.trainer.rank>known then plan.trainer[#plan.trainer+1]=group.trainer end
        table.sort(group.wild,function(a,b) return a.rank>b.rank end)
        local found, highest
        for _,rank in ipairs(group.wild) do
            if rank.rank<=known then break end
            highest=highest or rank
            if snapshot and not live and snapshot.ranks[rank.key]==rank.rank then
                plan.practice[#plan.practice+1]=rank
                found=true
                break
            end
            local spots=HP.TeachingSpots(rank,hunterLevel)
            if spots[1] and spots[1].eligible then
                addWildRank(candidates,rank,spots)
                found=true
                break
            end
        end
        if highest and not found then plan.unavailable[#plan.unavailable+1]=highest end
    end
    table.sort(plan.known,byName)
    table.sort(plan.trainer,byName)
    table.sort(plan.practice,byName)
    table.sort(plan.unavailable,byName)
    plan.beasts=chooseBeasts(candidates)
    return plan
end
