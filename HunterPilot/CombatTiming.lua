local _, HP = ...
local Call, Number=HP.Call,HP.Number
local swingType=Enum and Enum.PlayerSwingType
local mainHand,ranged=swingType and swingType.MainHand or 0,swingType and swingType.Ranged or 2
local timers={}
local autoShot=false

function HP.RecordSwing(duration,kind)
    kind=Number(kind)
    if kind==nil then timers={};return end
    if kind~=ranged and kind~=mainHand then return end
    duration=Number(duration)
    if duration and duration>0 then
        timers[kind]={duration=duration,ends=HP.Now()+duration}
    else
        timers[kind]=nil
    end
end

function HP.SetAutoShot(enabled)
    autoShot=enabled
    if not enabled then timers[ranged]=nil end
end

function HP.ResetSwingTimers()
    timers={}
end

function HP.SwingTiming()
    local now=HP.Now()
    local shot,melee=timers[ranged],timers[mainHand]
    if shot and shot.ends>now then return "shot",shot.ends-now,shot.duration end
    if melee and melee.ends>now then return "melee",melee.ends-now,melee.duration end
    if autoShot then return "waiting" end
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

function HP.CombatRange()
    if Call(UnitExists,"target")~=true or Call(UnitCanAttack,"player","target")~=true
        or Call(UnitIsDeadOrGhost,"target")==true then return end
    local shot=HP.AmmoStock() and inRange(ranged,75)
    if shot==true then return "shot" end
    if inRange(mainHand,2973)==true then return "melee" end
    if shot==false then return "out" end
    return "unknown"
end
