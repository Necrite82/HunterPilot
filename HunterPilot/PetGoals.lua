local _, HP = ...
local L, Call, Number = HP.L, HP.Call, HP.Number

local function samePet(a,b)
    if not (a and b) then return false end
    if a.petNumber and b.petNumber then return a.petNumber==b.petNumber end
    return a.guid~=nil and a.guid==b.guid
end

function HP.SavePetGoal(pet,spell,beastID)
    if not (pet and (pet.petNumber or pet.guid)) then return false end
    local rank=HP.GoalRank(spell,pet)
    if not rank or rank.state==6 then return false end
    HP.db.petGoal={spell=spell,beastID=beastID,pet={name=pet.name,petNumber=pet.petNumber,guid=pet.guid,
        family=pet.family,level=pet.level,ranks=pet.ranks,points=pet.points}}
    return true
end

function HP.GoalTitle(goal,rank)
    return ("%s · %s %d"):format(goal.pet.name,rank.name,rank.rank)
end

local stepLabels={
    stable="Stable your companion",verifyStable="Check the companion at the stable",
    tame="Find the teaching beast",practice="Use the teaching beast's ability",
    ["return"]="Retrieve your companion",teach="Teach the rank in Beast Training",level="Pet level %d required",
    points="%d more training points needed",trainer="Learn at the pet trainer",done="Rank learned by your companion",
    verifyBook="Check the companion's spellbook",unavailable="No confirmed teaching beast at your level",
}

function HP.GoalStepText(step,goal,rank)
    if step=="level" then return L(stepLabels.level):format(rank.level) end
    if step=="points" then return L(stepLabels.points):format(math.max(0,rank.points-goal.pet.points)) end
    return L(stepLabels[step])
end

function HP.ReadGoalLearnMessage(message)
    local goal=HP.db.petGoal
    local rank=goal and HP.GoalRank(goal.spell,goal.pet)
    local text=rank and HP.Text(message)
    if not text or rank.hunterKnown then return false end
    text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H[^|]+|h(.-)|h","%1")
    local name=rank.name.." ("..L("Rank %d"):format(rank.rank)..")"
    for _,pattern in pairs({ERR_LEARN_SPELL_S,ERR_LEARN_ABILITY_S}) do
        if type(pattern)=="string" and pattern:find("%s",1,true) then
            local expected=Call(string.format,pattern,name)
            local linked=Call(string.format,pattern,"["..name.."]")
            if text==expected or text==linked then
                HP.db.training[rank.spell]=true
                HP.InvalidateJournalRanks()
                return true
            end
        end
    end
    return false
end

function HP.PetGoalStep(active)
    local goal=HP.db.petGoal
    if not goal then return end
    local isMain=samePet(goal.pet,active)
    local snapshot=isMain and HP.CaptureTrainingPet(active)
    if isMain and snapshot then goal.pet=snapshot end
    local rank=HP.GoalRank(goal.spell,goal.pet)
    if not rank then return goal,nil,"unavailable" end
    if goal.completed or (isMain and snapshot and rank.state==6) then
        goal.completed=true
        return goal,rank,"done"
    end
    local stable=HP.db.journalStableInfo
    local stableSpot=stable and stable.spot
    if rank.hunterKnown then
        if not isMain then return goal,rank,"return",stableSpot end
        if not snapshot then return goal,rank,"verifyBook" end
        if rank.state==5 then return goal,rank,"level" end
        if rank.state==2 then return goal,rank,"points" end
        return goal,rank,"teach"
    end
    if rank.source~="tame" then return goal,rank,"trainer" end
    if isMain then return goal,rank,"stable",stableSpot end
    local stabled=goal.pet.petNumber and HP.db.journalStable[goal.pet.petNumber]
    if not stabled then return goal,rank,"verifyStable",stableSpot end
    snapshot=active and HP.CaptureTrainingPet(active)
    if snapshot and snapshot.ranks and snapshot.ranks[rank.key]==rank.rank then return goal,rank,"practice" end
    local hunterLevel=Number(Call(UnitLevel,"player"))
    local spots=HP.TeachingSpots(rank,hunterLevel)
    local destination
    for _,spot in ipairs(spots) do
        if spot.eligible then
            destination=destination or spot
            if spot.creatureID==goal.beastID then destination=spot;break end
        end
    end
    return goal,rank,destination and "tame" or "unavailable",destination
end
