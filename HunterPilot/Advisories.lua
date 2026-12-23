local _, HP = ...
local Call, Read, Number, Text = HP.Call, HP.Read, HP.Number, HP.Text
local trapCasts={[1499]=true,[14310]=true,[14311]=true}
local trapAuras={[3355]=true,[14308]=true,[14309]=true}
local hawkSummon=1312637
local hawkCasts={[1293241]=true,[1293525]=true,[1293526]=true,[1293527]=true}
local hawkLifetime=18
local activeHawks={}
local lastHawkCast, lastHawkGUID
local traps, casts, nativeCooldowns = {}, {}, {}
local placed

HP.UtilitySpells={{5384,"Feign Death"},{19263,"Deterrence"},{3045,"Rapid Fire"}}
HP.AdvisoryOptions={
    {"shotPractice","Shot timing feedback"},{"freezeWatch","Freezing Trap watch"},
    {"petMissing","Missing or dead pet"},{"petGrowl","Growl in dungeons and raids"},
    {"petTarget","Pet targeting a different enemy"},{"tameTracking","Pinned taming rank"},
    {"ammoRefill","Refill ammo at vendors"},{"utilityCooldowns","Hunter cooldowns"},
    {"aspectWarnings","Aspect warnings"},{"targetEffects","My stings and Hunter's Mark"},
}

local function expireHawks(now)
    for number,hawk in pairs(activeHawks) do
        if hawk.ends<=now then activeHawks[number]=nil end
    end
end

local function addHawk(started, duration)
    local number
    if not activeHawks[1] then number=1
    elseif not activeHawks[2] then number=2
    else number=activeHawks[1].started<=activeHawks[2].started and 1 or 2 end
    local hawk={started=started,duration=duration,ends=started+duration}
    activeHawks[number]=hawk
    return hawk
end

local function findHawk(started, matched)
    local best,difference
    for _,hawk in pairs(activeHawks) do
        local gap=math.abs(hawk.started-started)
        if not (matched and matched[hawk]) and gap<=2 and (not difference or gap<difference) then
            best,difference=hawk,gap
        end
    end
    return best
end

function HP.RecordHawkCast(spell, castGUID)
    spell=Number(spell)
    if not spell or not hawkCasts[spell] then return false end
    local now=HP.Now()
    castGUID=Text(castGUID)
    if lastHawkCast and ((castGUID and castGUID==lastHawkGUID) or now-lastHawkCast<.5) then return false end
    lastHawkCast,lastHawkGUID=now,castGUID
    expireHawks(now)
    if not findHawk(now) then addHawk(now,hawkLifetime) end
    return true
end

function HP.KnowsHawks()
    return Call(IsPlayerSpell,hawkSummon)==true or Call(IsSpellKnown,hawkSummon)==true
end

function HP.ResetHawks()
    activeHawks,lastHawkCast,lastHawkGUID={},nil,nil
end

local function readHawkSlots(now)
    local api=C_Spell or {}
    local override=Number(Call(api.GetOverrideSpell,hawkSummon))
    local texture=Number(Call(api.GetSpellTexture,override or hawkSummon))
    local name=HP.SpellName(hawkSummon)
    local slots=math.max(Number(Call(GetNumTotemSlots)) or 0,Number(MAX_TOTEMS) or 4)
    local native,empty={},{}
    for slot=1,math.min(slots,20) do
        local active,slotName,starts,duration,icon,rate,id=Call(GetTotemInfo,slot)
        local known=id and (hawkCasts[id] or id==hawkSummon or id==override)
        local named=slotName and (slotName==name or slotName=="Hawk" or slotName=="Falke")
        local knownIcon=texture and icon==texture and (not id or id==0)
        if active==false then
            empty[slot]=true
        elseif active==true and (known or named or knownIcon) then
            starts,duration,rate=Number(starts),Number(duration),Number(rate)
            local lifetime=duration and duration>0 and duration/(rate and rate>0 and rate or 1)
            local left=Number(Call(GetTotemTimeLeft,slot))
            if not left and starts and starts>0 and lifetime then left=starts+lifetime-now end
            if left and left>0 then
                lifetime=math.max(lifetime or hawkLifetime,left)
                local started=starts and starts>0 and starts or now+left-lifetime
                native[#native+1]={slot=slot,started=started,duration=lifetime,ends=now+left}
            elseif left then
                empty[slot]=true
            end
        end
    end
    table.sort(native,function(a,b) return a.started<b.started or (a.started==b.started and a.slot<b.slot) end)
    return native,empty
end

function HP.ActiveHawks(now)
    expireHawks(now)
    local native,empty=readHawkSlots(now)
    local matched={}
    for _,entry in ipairs(native) do
        local hawk=findHawk(entry.started,matched) or addHawk(entry.started,entry.duration)
        hawk.started,hawk.duration,hawk.ends,hawk.slot=entry.started,entry.duration,entry.ends,entry.slot
        matched[hawk]=true
    end
    local hawks={}
    for number=1,2 do
        local hawk=activeHawks[number]
        if hawk and hawk.slot and empty[hawk.slot] and not matched[hawk] then
            activeHawks[number]=nil
        elseif hawk then
            hawks[#hawks+1]={number=number,remaining=hawk.ends-now,duration=hawk.duration,estimated=not hawk.slot}
        end
    end
    return hawks
end

function HP.AdvisoryCast(spell)
    spell=Number(spell)
    if HP.db.freezeWatch and trapCasts[spell] then placed={spell=spell,ends=HP.Now()+4} end
    if not HP.db.utilityCooldowns then return end
    for _, entry in ipairs(HP.UtilitySpells) do
        local id=entry[1]
        local override=Call(C_Spell and C_Spell.GetOverrideSpell,id)
        if spell and (spell==id or spell==override) then
            casts[id]=HP.Now()
            nativeCooldowns[id]=nil
        end
    end
end

function HP.ResetAdvisories()
    traps,casts,nativeCooldowns,placed={},{},{},nil
end

function HP.InvalidateUtilityCooldowns()
    nativeCooldowns={}
end

function HP.ObserveFreezingTrap(unit,update)
    unit=Text(unit)
    if not HP.db.freezeWatch or not unit then return end
    local guid=Text(Call(UnitGUID,unit))
    if not guid then return end
    local tracked=traps[guid]
    local attackable=Call(UnitCanAttack,"player",unit)==true
    if not tracked and not attackable then return end
    if Call(UnitIsDeadOrGhost,unit)==true then traps[guid]=nil;return end
    update=Read(update)
    local removed=type(update)=="table" and Read(update.removedAuraInstanceIDs)
    if tracked and type(removed)=="table" then
        for _, instance in ipairs(removed) do
            if Number(instance)==tracked.instance then traps[guid]=nil;break end
        end
    end
    if not attackable then return end
    local auras=Call(C_UnitAuras and C_UnitAuras.GetUnitAuras,unit,"HARMFUL|PLAYER",40)
    if type(auras)~="table" then return end
    local now=HP.Now()
    local readable,still=true,false
    for _, value in ipairs(auras) do
        local aura=Read(value)
        local instance=type(aura)=="table" and Number(aura.auraInstanceID)
        if not instance then readable=false elseif tracked and instance==tracked.instance then still=true end
    end
    -- the trap broke while nobody could see it
    if tracked and readable and not still then traps[guid]=nil end
    for _, value in ipairs(auras) do
        local aura=Read(value)
        if type(aura)=="table" then
            local spell=Number(aura.spellId)
            local expires=Number(aura.expirationTime)
            local instance=Number(aura.auraInstanceID)
            local source=Text(aura.sourceUnit)
            local ours=Read(aura.isFromPlayerOrPlayerPet)==true or source=="player"
                or (source and Call(UnitIsUnit,source,"player")==true)
            if trapAuras[spell] and instance and ours then
                local timer
                local previous=traps[guid]
                if not expires then
                    timer=previous and previous.instance==instance and previous.timer
                        or Call(C_UnitAuras.GetAuraDuration,unit,instance)
                    local left=timer and Number(Call(timer.GetRemainingDuration,timer))
                    if left then expires=now+left end
                end
                if (expires and expires>now) or (not expires and timer) then
                    traps[guid]={guid=guid,spell=spell,ends=expires,timer=timer,instance=instance,
                        name=Text(Call(UnitName,unit))}
                    placed=nil
                end
            end
        end
    end
end

function HP.TrapAdvisory(now)
    local nextTrap
    for guid,trap in pairs(traps) do
        if trap.ends and trap.ends<=now then traps[guid]=nil
        elseif not nextTrap or (trap.ends or math.huge)<(nextTrap.ends or math.huge) then nextTrap=trap end
    end
    if nextTrap then return nextTrap,nextTrap.ends and nextTrap.ends-now end
    if placed and placed.ends>now then return placed end
end

function HP.FinishTrapTimer(trap)
    if trap and trap.guid then
        local current=traps[trap.guid]
        if current and current.instance==trap.instance and not current.ends then traps[trap.guid]=nil end
    end
end

local function playerKnows(spell)
    local api=C_SpellBook or {}
    return Call(api.IsSpellKnown,spell)==true or Call(api.IsSpellInSpellBook,spell)==true
        or Call(IsPlayerSpell,spell)==true or Call(IsSpellKnown,spell)==true
end

function HP.PetAvailability()
    if Call(IsMounted)==true or Call(UnitOnTaxi,"player")==true or Call(UnitIsDeadOrGhost,"player")==true then return end
    local exists=Call(UnitExists,"pet")
    if exists==true then
        if Call(UnitIsDeadOrGhost,"pet")==true then return "dead" end
    elseif exists==false and playerKnows(883) and not playerKnows(415370) then
        return "missing"
    end
end

function HP.DungeonGrowl()
    local _,kind=Call(IsInInstance)
    if (kind~="party" and kind~="raid") or Call(UnitExists,"pet")~=true then return end
    local growl=HP.SpellName(2649)
    for slot=1,NUM_PET_ACTION_SLOTS or 10 do
        local name,_,_,_,allowed,enabled,spell=Call(GetPetActionInfo,slot)
        if allowed==true and enabled==true and (spell==2649 or (growl and name==growl)) then return true end
    end
end

function HP.PetOtherTarget()
    if Call(UnitCanAttack,"player","target")~=true or Call(UnitCanAttack,"player","pettarget")~=true
        or Call(UnitIsDeadOrGhost,"target")==true or Call(UnitIsDeadOrGhost,"pettarget")==true then return end
    local same=Call(UnitIsUnit,"target","pettarget")
    if same==nil then
        local target,petTarget=Text(Call(UnitGUID,"target")),Text(Call(UnitGUID,"pettarget"))
        if target and petTarget then same=target==petTarget end
    end
    if same==false then return Text(Call(UnitName,"pettarget")) or true end
end

function HP.UtilityCooldown(id,now)
    local api=C_Spell or {}
    local spell=Number(Call(api.GetOverrideSpell,id)) or id
    local info=Call(api.GetSpellCooldown,spell)
    local active
    if type(info)=="table" then
        active=Read(info.isActive)
        local start,duration,rate=Number(info.startTime),Number(info.duration),Number(info.modRate)
        if Read(info.isOnGCD)==true then return end
        if active==false then
            if casts[id] and now-casts[id]>.75 then casts[id]=nil end
            return
        end
        if start and duration and start>0 and duration>1.5 then
            local remaining=start+duration/(rate and rate>0 and rate or 1)-now
            if remaining>0 then return spell,remaining end
            casts[id]=nil
            return
        end
    end
    if active==true or casts[id] then
        if nativeCooldowns[id]==nil then nativeCooldowns[id]=Call(api.GetSpellCooldownDuration,spell,true) or false end
        local duration=nativeCooldowns[id]
        if duration then return spell,nil,duration end
    end
end

function HP.UtilityCooldownDone(spell)
    casts[spell]=nil
    nativeCooldowns[spell]=false
end
