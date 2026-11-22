local _, HP = ...
local L, Number, Text, Call = HP.L, HP.Number, HP.Text, HP.Call
local englishRanks = {"Rebellious","Unruly","Submissive","Dependable","Faithful","Best Friend"}

function HP.LoyaltyName(rank)
    return Text(_G["PET_LOYALTY"..rank]) or (GetLocale and GetLocale()=="enUS" and englishRanks[rank]) or nil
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
    }
    local powerType,powerToken=Call(UnitPowerType,"pet")
    pet.powerType,pet.powerToken=Number(powerType),Text(powerToken)
    pet.power=Number(Call(UnitPower,"pet",pet.powerType))
    pet.maxPower=Number(Call(UnitPowerMax,"pet",pet.powerType))
    -- The client also exposes a numeric rank for stable pets. Match the active pet unambiguously.
    local active = Call(C_StableInfo and C_StableInfo.GetActivePetList)
    local rank, petNumber, creatureID, matches = nil, nil, nil, 0
    if type(active) == "table" and pet.family and pet.level then
        for _, record in pairs(active) do
            record = HP.Read(record)
            if type(record) == "table" and Text(record.name) == pet.name
                and Text(record.familyName) == pet.family and Number(record.level) == pet.level then
                rank, petNumber, creatureID = Number(record.loyaltyLevel), Number(record.petNumber), Number(record.creatureID)
                matches=matches+1
            end
        end
    end
    if matches == 1 and rank and rank>=1 and rank<=6 then pet.rank = rank end
    if matches == 1 and petNumber and petNumber>0 then pet.petNumber = petNumber end
    if matches == 1 and creatureID and creatureID>0 then pet.creatureID=creatureID end
    if not pet.rank and pet.loyalty then
        local embedded=tonumber(pet.loyalty:match("%d+"))
        if embedded and embedded>=1 and embedded<=6 then pet.rank=embedded end
        for i=1,6 do
            if HP.LoyaltyName(i) == pet.loyalty then pet.rank=i;break end
        end
    end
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
