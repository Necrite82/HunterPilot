local _, HP = ...
local Call, Number, Text = HP.Call, HP.Number, HP.Text

local function familyKey(family)
    local name=HP.Fold(family)
    return HP.Fold(HP.Reference.families[name] or name)
end

function HP.WishCandidate(id)
    local targetID=HP.CreatureID(Call(UnitGUID,"target"))
    if not id then
        if not targetID or Call(UnitPlayerControlled,"target")==true or Call(UnitIsDeadOrGhost,"target")==true then return end
        id=targetID
    end
    if HP.Reference.excludedBeasts[id] then return end
    local beast=HP.Reference.wildlife[id] or HP.Reference.teachers[id] or (HP.db.observedTames and HP.db.observedTames[id])
    local targeted=id==targetID
    local family=(targeted and Text(Call(UnitCreatureFamily,"target"))) or (beast and beast.family)
    local name=(targeted and Text(Call(UnitName,"target"))) or (beast and HP.JournalName(beast))
    if not (family and name) then return end
    return {creatureID=id,name=name,family=family,level=(targeted and Number(Call(UnitLevel,"target"))) or (beast and beast.level),
        role=HP.db.wishRole or "tank"}
end

function HP.SaveWish(project)
    if project then HP.db.wishPet=project end
end

function HP.WishMatches(project,pet)
    if not (project and pet) then return false end
    if project.petNumber and pet.petNumber then return project.petNumber==pet.petNumber end
    return project.guid~=nil and project.guid==pet.guid
end

function HP.CanLinkWish(project,pet)
    if not (project and pet and not project.guid and not project.petNumber and (pet.guid or pet.petNumber)) then return false end
    if project.creatureID and pet.creatureID then return project.creatureID==pet.creatureID end
    local family=familyKey(project.family)
    return family~="" and family==familyKey(pet.family)
end

function HP.LinkWish(project,pet)
    if not HP.CanLinkWish(project,pet) then return false end
    project.guid,project.petNumber=pet.guid,pet.petNumber
    return true
end

function HP.WishSpot(project)
    if not (project and project.creatureID) then return end
    return HP.BeastSpots({project.creatureID},Number(Call(UnitLevel,"player")))[1]
end

function HP.WishSkills(project)
    local ranks=HP.WildRanks(project.creatureID) or {}
    local known={}
    for _,rank in ipairs(ranks) do known[rank.key]=math.max(rank.rank,known[rank.key] or 0) end
    local ready,future={},{}
    for _,rank in ipairs(HP.PetTrainingPlanRows({family=project.family,level=project.level,ranks=known})) do
        if rank.hunterKnown and rank.state~=6 then
            local list=rank.state==5 and future or ready
            local current=list[rank.key]
            if not current or (rank.state==5 and rank.rank<current.rank) or (rank.state~=5 and rank.rank>current.rank) then list[rank.key]=rank end
        end
    end
    return ranks,ready,future
end
