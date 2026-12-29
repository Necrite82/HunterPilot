local _, HP = ...
local L, Number, Text, Call = HP.L, HP.Number, HP.Text, HP.Call
local englishRanks = {"Rebellious","Unruly","Submissive","Dependable","Faithful","Best Friend"}

function HP.LoyaltyName(rank)
    return Text(_G["PET_LOYALTY"..rank]) or (GetLocale and GetLocale()=="enUS" and englishRanks[rank]) or nil
end

-- The client names the current rank, in most languages with its number: "(Treuestufe 2) Widerspenstig".
local function rankFromName(name)
    if not name then return end
    local number=tonumber(name:match("%d+"))
    if number then return number>=1 and number<=6 and number or nil end
    for i=1,6 do
        if name==HP.LoyaltyName(i) or name==englishRanks[i] then return i end
    end
end

-- Every loyalty rank after the first gives one training point per pet level.
function HP.TrainingTotal(level,rank)
    return level*(rank-1)
end

-- the pet's level, the next one and then every tenth up to 60
function HP.TrainingLevels(level)
    local levels={level}
    if level<60 then levels[2]=level+1 end
    for step=10,60,10 do if step>level+1 then levels[#levels+1]=step end end
    return levels
end

function HP.HappinessLabel(mood)
    if mood==3 then return L("Happy (highest mood)") end
    if mood==2 then return L("Content") end
    if mood==1 then return L("Unhappy") end
    return L("Happiness unavailable")
end

function HP.PetSnapshot()
    if Call(UnitExists, "pet") ~= true then return nil end
    local info = C_PetInfo or {}
    local xp, goal = Call(GetPetExperience)
    local total, spent = Call(info.GetPetTrainingPoints)
    local mood, damagePercentage, loyaltyRate = Call(info.GetPetHappiness)
    total, spent = Number(total), Number(spent)
    local pet = {
        guid = Text(Call(UnitGUID, "pet")),
        name = Text(Call(UnitName, "pet")) or L("Pet"),
        family = Text(Call(UnitCreatureFamily, "pet")),
        level = Number(Call(UnitLevel, "pet")),
        ownerLevel = Number(Call(UnitLevel, "player")),
        dead = Call(UnitIsDeadOrGhost, "pet") == true,
        xp = Number(xp), goal = Number(goal),
        health = Number(Call(UnitHealth,"pet")), maxHealth = Number(Call(UnitHealthMax,"pet")),
        mood = Number(mood), damagePercentage = Number(damagePercentage), loyaltyRate = Number(loyaltyRate),
        loyalty = Text(Call(info.GetPetLoyalty)),
        points = total and spent and math.max(0, total-spent),
        total = total,
        debt = total and spent and spent>total and spent-total or nil,
    }
    local powerType,powerToken=Call(UnitPowerType,"pet")
    pet.powerType,pet.powerToken=Number(powerType),Text(powerToken)
    pet.power=Number(Call(UnitPower,"pet",pet.powerType))
    pet.maxPower=Number(Call(UnitPowerMax,"pet",pet.powerType))
    -- The client also exposes a numeric rank for stable pets. Match the active pet unambiguously.
    local active = Call(C_StableInfo and C_StableInfo.GetActivePetList)
    local rank, rankName, petNumber, creatureID, matches = nil, nil, nil, nil, 0
    if type(active) == "table" and pet.family and pet.level then
        local same, exact = {}, {}
        for _, record in pairs(active) do
            record = HP.Read(record)
            if type(record) == "table" and Text(record.name) == pet.name and Text(record.familyName) == pet.family then
                same[#same+1]=record
                if Number(record.level) == pet.level then exact[#exact+1]=record end
            end
        end
        -- the list keeps the level of the last stable visit, so the level only decides between namesakes
        local found = #exact>0 and exact or same
        matches=#found
        local record=found[1]
        if record then
            rank, rankName = Number(record.loyaltyLevel), Text(record.loyaltyName)
            petNumber, creatureID = Number(record.petNumber), Number(record.creatureID)
        end
    end
    -- the stable list can lag behind: it only counts when the current name tells no rank and does not disagree
    pet.liveRank = rankFromName(pet.loyalty)
    pet.rank = pet.liveRank
    if not pet.rank and matches == 1 and rank and rank>=1 and rank<=6
        and not (pet.loyalty and rankName and rankName~=pet.loyalty) then pet.rank = rank end
    if matches == 1 and petNumber and petNumber>0 then pet.petNumber = petNumber end
    if matches == 1 and creatureID and creatureID>0 then pet.creatureID=creatureID end
    return pet
end

-- Compare consecutive readable observations of the same active pet. A gap breaks continuity.
function HP.ObserveXP(session, pet, now)
    if not (pet and pet.guid and pet.level and pet.level>0 and not pet.dead) then return nil end
    if not session or session.guid ~= pet.guid then
        session = {guid=pet.guid,total=0,at=now}
    end
    local previous = session.previous
    local readable = pet.xp and pet.xp>=0 and pet.goal and pet.goal>0 and pet.xp<=pet.goal
    if readable then
        local delta
        if previous and pet.level == previous.level and pet.goal == previous.goal then
            delta = pet.xp-previous.xp
        elseif previous and pet.level == previous.level+1 and pet.goal ~= previous.goal then
            delta = previous.goal-previous.xp+pet.xp
        end
        if delta and delta>0 then
            session.last, session.total, session.lastAt = delta, session.total+delta, now
            local gains=session.gains or {}
            gains[#gains+1]={at=now,xp=delta}
            while #gains>32 or gains[1].at<now-180 do table.remove(gains,1) end
            session.gains=gains
        end
        session.previous = {xp=pet.xp,goal=pet.goal,level=pet.level}
    else
        session.previous = nil
    end
    return session
end

-- The game keeps the way to the next loyalty rank to itself. Players measured two conditions:
-- 5% of the experience the hunter needs for a level, and minutes together with the pet by rank.
local loyaltyMinutes={0,30,45,60,90}
local watched

local function fromTemplate(template)
    template=Text(template)
    if not template then return end
    template=template:gsub("%)$",""):gsub("%%%d*%$?([sd])","\1%1")
    template=template:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]","%%%0")
    return "^"..template:gsub("\1s","(.-)"):gsub("\1d","(%%d+)")
end

-- experience for a kill without the rested bonus, nil for quests and discoveries
function HP.KillXP(message)
    message=Text(message)
    local kill=fromTemplate(COMBATLOG_XPGAIN_FIRSTPERSON)
    if not (message and kill) then return end
    local _,xp=message:match((kill:gsub("%%%.$","")))
    xp=tonumber(xp)
    if not xp then return end
    local rested=fromTemplate(COMBATLOG_XPGAIN_EXHAUSTION1)
    local _,_,bonus=message:match(rested or "^$")
    bonus=bonus and tonumber(bonus:match("^%+(%d+)"))
    return bonus and math.max(0,xp-bonus) or xp
end

local function usable(record)
    return type(record)=="table" and type(record.steps)=="table" and Number(record.seconds) and Number(record.xp) and record
end

-- The stable number is not always known in the wild. Name and family stand in for it until it is.
local function loyaltyRecord(pet)
    local all,key=HP.db.loyalty,pet.name.."|"..pet.family
    local record=usable(all[pet.petNumber or key])
    if record then return record,pet.petNumber or key end
    if pet.petNumber then
        record,all[key]=usable(all[key]),nil
    else
        local number
        for id,saved in pairs(all) do
            if usable(saved) and saved.name==pet.name and saved.family==pet.family then
                if number then number=nil;break end
                number=id
            end
        end
        if number then return all[number],number end
    end
    record=record or {seconds=0,xp=0,steps={}}
    all[pet.petNumber or key]=record
    return record,pet.petNumber or key
end

local function countTime(now)
    if watched.at and watched.counts then
        watched.record.seconds=watched.record.seconds+math.max(0,now-watched.at)
    end
    watched.at=now
end

function HP.TrackLoyalty(pet,session,now)
    if watched and not (pet and pet.guid==watched.guid) then countTime(now);watched=nil end
    -- just summoned, the client may not know the name yet
    if not (pet and pet.guid and pet.family) or pet.name==UNKNOWNOBJECT or pet.name==L("Pet") then return end
    if not watched then
        local record,key=loyaltyRecord(pet)
        watched={guid=pet.guid,record=record,key=key}
    elseif pet.petNumber and watched.key~=pet.petNumber then
        HP.db.loyalty[watched.key]=nil
        HP.db.loyalty[pet.petNumber]=watched.record
        watched.key=pet.petNumber
    end
    local record=watched.record
    record.name,record.family=pet.name,pet.family
    countTime(now)
    watched.counts=not pet.dead and not (pet.loyaltyRate and pet.loyaltyRate<0)
    if session and watched.session==session then record.xp=record.xp+math.max(0,session.total-watched.total) end
    watched.session,watched.total=session,session and session.total
    watched.capped=pet.level and pet.ownerLevel and pet.level>=pet.ownerLevel

    local rank=pet.liveRank
    if not rank or rank==record.rank then watched.pending=nil;return end
    -- right after a pet change the client may still name the old pet's rank
    local pending=watched.pending
    if not pending or pending.rank~=rank then
        watched.pending={rank=rank,at=now}
        if C_Timer and C_Timer.After then C_Timer.After(2.5,HP.Refresh) end
        return
    end
    if now-pending.at<2 then return end
    if record.whole and rank==record.rank+1 then
        record.steps[record.rank]={seconds=math.floor(record.seconds),xp=record.xp}
    end
    -- after a loss nobody knows how much of the old progress the game keeps
    record.whole=record.rank~=nil and rank==record.rank+1
    record.rank,record.seconds,record.xp=rank,0,0
    watched.pending=nil
end

-- A pet at the hunter's level gains nothing itself, the kills still count for its loyalty.
function HP.LoyaltyKill(message)
    if not (watched and watched.capped and watched.counts) then return end
    local xp=HP.KillXP(message)
    if xp then watched.record.xp=watched.record.xp+xp end
end

function HP.LoyaltyProgress(pet)
    local record=watched and pet and pet.guid==watched.guid and watched.record
    if not (record and record.rank and record.rank==pet.rank) then return end
    local progress={steps=record.steps,whole=record.whole,seconds=record.seconds,xp=record.xp}
    if record.rank==6 then return progress end
    -- kills give no experience any more at level 60, only the time is left to compare
    local goal=(pet.ownerLevel or 0)<60 and Number(Call(UnitXPMax,"player"))
    progress.goalSeconds=loyaltyMinutes[record.rank]*60
    progress.goalXP=goal and goal>0 and math.ceil(goal*.05) or nil
    local share=1
    if progress.goalSeconds>0 then share=math.min(share,record.seconds/progress.goalSeconds) end
    if progress.goalXP then share=math.min(share,record.xp/progress.goalXP) end
    -- without either number there is nothing to compare with
    progress.share=(progress.goalSeconds>0 or progress.goalXP) and share or nil
    return progress
end

function HP.LoyaltyLines(progress)
    local lines={}
    if progress.goalSeconds and progress.goalSeconds>0 then
        lines[#lines+1]=string.format(L("Time together: %d of %d min"),math.floor(progress.seconds/60),progress.goalSeconds/60)
    end
    if progress.goalXP then
        lines[#lines+1]=string.format(L("Experience together: %d of %d"),progress.xp,progress.goalXP)
    end
    return lines
end

function HP.XPRate(session, now)
    if not session or not session.previous or session.total<=0 or now-session.at<60 then return nil end
    return session.total*3600/(now-session.at)
end

function HP.RecentXPRate(session, now)
    local rate=HP.XPRate(session,now)
    if not rate or now-session.lastAt>=120 then return end
    local gains=session.gains
    if not gains or #gains<3 then return rate end
    local first=gains[1].at
    if now-first<30 then return rate end
    local total=0
    for i=2,#gains do total=total+gains[i].xp end
    return total*3600/(now-first)
end

function HP.XPMinutes(pet, rate)
    if not (pet and rate and rate>0 and not pet.dead and pet.xp and pet.goal and pet.xp<pet.goal) then return end
    if pet.level and pet.ownerLevel and pet.level>=pet.ownerLevel then return end
    return math.ceil((pet.goal-pet.xp)*60/rate)
end

function HP.CatchupTarget(ownerLevel)
    if Call(UnitCanAttack,"player","target")~=true or Call(UnitIsPlayer,"target")==true
        or Call(UnitPlayerControlled,"target")==true then return end
    local level=Number(Call(UnitEffectiveLevel,"target")) or Number(Call(UnitLevel,"target"))
    local name=Text(Call(UnitName,"target"))
    if not name then return end
    local difficulty=Call(C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer,"target")
    local trivial=Enum and Enum.RelativeContentDifficulty and Enum.RelativeContentDifficulty.Trivial
    local status
    if trivial~=nil and difficulty~=nil then
        status=difficulty==trivial and "trivial" or "candidate"
    else
        local range=Number(Call(C_QuestLog and C_QuestLog.GetTrivialRange))
        if ownerLevel and level and level>0 and range and range>0 then
            status=level<=ownerLevel-range and "trivial" or "candidate"
        end
    end
    if Call(UnitIsDeadOrGhost,"target")==true then status="dead" end
    return name,level,status
end
