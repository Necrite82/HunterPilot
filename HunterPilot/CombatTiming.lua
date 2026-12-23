local _, HP = ...
local Call, Number=HP.Call,HP.Number
local swingType=Enum and Enum.PlayerSwingType
local mainHand,offHand,ranged=swingType and swingType.MainHand or 0,swingType and swingType.OffHand or 1,
    swingType and swingType.Ranged or 2
local timers={}
local autoShot=false
local moving
local shotFeedback
local metersPerYard=.9144

local function stopWindow()
    local _,_,_,world=Call(GetNetStats)
    -- Allow for one leg of the averaged round trip, with a bounded safety margin.
    return .5+math.min(.25,math.max(0,Number(world) or 0)/2000)
end

function HP.RecordSwing(duration,kind)
    kind=Number(kind)
    if kind==nil then timers={};return end
    if kind~=ranged and kind~=mainHand and kind~=offHand then return end
    duration=Number(duration)
    if duration and duration>0 then
        local now=HP.Now()
        if kind==ranged and autoShot and HP.db.shotPractice then
            local expected=timers[ranged]
            local late=expected and now-expected.ends
            shotFeedback=late and late<=expected.duration*2 and late>=-.25
                and {seconds=math.max(0,late),ends=now+3} or nil
        end
        timers[kind]={duration=duration,ends=now+duration,
            stop=kind==ranged and math.min(duration,stopWindow()) or nil}
    else
        timers[kind]=nil
    end
end

-- The time until the next shot goes on when auto shot stops: after a change of target it is still to be waited for.
function HP.SetAutoShot(enabled)
    autoShot=enabled
end

-- hands: "melee" or "ranged" for the weapons that were changed, nothing for all of them
function HP.ResetSwingTimers(hands)
    if hands~="ranged" then timers[mainHand],timers[offHand]=nil,nil end
    if hands~="melee" then timers[ranged],shotFeedback=nil,nil end
end

function HP.ShotFeedback()
    if shotFeedback and shotFeedback.ends>HP.Now() then return shotFeedback.seconds end
end

function HP.SetMoving(state)
    moving=state
end

function HP.ShotTiming()
    local now=HP.Now()
    local shot=timers[ranged]
    if shot and shot.ends>now then
        local remaining=shot.ends-now
        -- not shooting at the moment: just the time left, nobody has to stand still
        if not autoShot then return "shot",remaining,shot.duration end
        local phase=remaining>shot.stop and "move" or moving and "stop" or "hold"
        return "shot",remaining,shot.duration,phase,shot.stop
    end
    if autoShot then
        return "waiting",nil,shot and shot.duration,moving and "stop" or "hold",shot and shot.stop
    end
end

function HP.MeleeTiming()
    local melee=timers[mainHand]
    local now=HP.Now()
    if melee and melee.ends>now then return melee.ends-now,melee.duration end
end

function HP.OffhandTiming()
    local swing=timers[offHand]
    local now=HP.Now()
    if swing and swing.ends>now then return swing.ends-now,swing.duration end
end

-- two one-handers: the off hand swings on its own timer
function HP.DualWield()
    local paperDoll=C_PaperDollInfo
    local equipped=Call(paperDoll and paperDoll.OffhandHasWeapon)
    if type(equipped)=="boolean" then return equipped end
    local _,offSpeed=Call(UnitAttackSpeed,"player")
    return (Number(offSpeed) or 0)>0
end

local function inRange(kind,spell)
    local native=C_SwingTimer and Call(C_SwingTimer.IsTargetWithinSwingRange,kind)
    if type(native)=="boolean" then return native end
    if C_Spell and type(C_Spell.IsSpellInRange)=="function" then
        return Call(C_Spell.IsSpellInRange,spell,"target")
    end
    local legacy=Call(IsSpellInRange,HP.SpellName(spell),"target")
    if legacy==1 or legacy==0 then return legacy==1 end
end

local function spellInRange(spell)
    if C_Spell and type(C_Spell.IsSpellInRange)=="function" then
        return Call(C_Spell.IsSpellInRange,spell,"target")
    end
    local legacy=Call(IsSpellInRange,HP.SpellName(spell),"target")
    if legacy==1 or legacy==0 then return legacy==1 end
end

-- Too close to shoot, too far to strike: a spell that reaches from 0 to
-- 35 yards (Summon Hawk; Scatter Shot, Scare Beast) still reaches the target.
local DEAD_ZONE_PROBES={1293241,19503,1513}
local function inDeadZone()
    for _,spell in ipairs(DEAD_ZONE_PROBES) do
        if spellInRange(spell)==true then return true end
    end
    if Call(InCombatLockdown)~=true then return Call(CheckInteractDistance,"target",2)==true end
    return false
end

function HP.CombatRange()
    if Call(UnitExists,"target")~=true or Call(UnitCanAttack,"player","target")~=true
        or Call(UnitIsDeadOrGhost,"target")==true then return end
    local shot=HP.AmmoStock() and inRange(ranged,75)
    local melee=inRange(mainHand,2974)==true
    local state=shot==true and "shot" or melee and "melee"
        or shot==false and (inDeadZone() and "dead" or "out") or "unknown"

    local squared,checked=Call(UnitDistanceSquared,"target")
    squared=Number(squared)
    if checked==true and squared and squared>=0 then
        return state,math.sqrt(squared)*metersPerYard,nil,nil,melee
    end

    -- Successful interaction checks narrow the estimate. A failed check may
    -- reflect client restrictions, so it does not establish a lower bound.
    local upper
    if Call(InCombatLockdown)~=true then
        if Call(CheckInteractDistance,"target",2)==true then
            upper=11 -- trade distance, about 11 yards
        elseif Call(CheckInteractDistance,"target",1)==true then
            upper=28
        end
    end
    local lower
    if state=="dead" then
        -- past the reach of a blow (5 yards), short of the shot's minimum
        local info=Call(C_Spell and C_Spell.GetSpellInfo,75)
        local minRange=type(info)=="table" and Number(info.minRange) or 8
        return state,nil,5*metersPerYard,math.max(6,minRange)*metersPerYard,melee
    end
    if state=="shot" then
        local info=Call(C_Spell and C_Spell.GetSpellInfo,75)
        if type(info)=="table" then
            local minRange,maxRange=Number(info.minRange),Number(info.maxRange)
            if minRange and maxRange and maxRange>minRange and minRange>=0 then
                lower=minRange
                upper=math.min(upper or maxRange,maxRange)
            end
        end
    end
    if upper and (not lower or lower<upper) then
        return state,nil,lower and lower*metersPerYard,upper*metersPerYard,melee
    end
    return state,nil,nil,nil,melee
end
