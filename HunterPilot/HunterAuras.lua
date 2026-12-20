local _, HP = ...
local Call, Read, Text, Number = HP.Call, HP.Read, HP.Text, HP.Number

local aspects={
    {13165,"Aspect of the Hawk"}, {13163,"Aspect of the Monkey"}, {5118,"Aspect of the Cheetah",true},
    {13159,"Aspect of the Pack",true}, {20043,"Aspect of the Wild"}, {13161,"Aspect of the Beast"},
    {34074,"Aspect of the Viper"}, {61846,"Aspect of the Dragonhawk"},
}
HP.HunterTargetSpells={
    {1978,"Serpent Sting"}, {3043,"Scorpid Sting"}, {3034,"Viper Sting"}, {1130,"Hunter's Mark"},
}
local aspect, target = nil, {}
local spellNames={}

local function knownSpell(spell)
    local book=C_SpellBook
    return Call(book and book.IsSpellKnown,spell)==true or Call(book and book.IsSpellInSpellBook,spell)==true
        or Call(IsPlayerSpell,spell)==true or Call(IsSpellKnown,spell)==true
end

local function identify(aura,groups)
    local id,name=Number(aura.spellId),Text(aura.name)
    local base=id and Number(Call(C_Spell and C_Spell.GetBaseSpell,id))
    for _,entry in ipairs(groups) do
        local key=entry[1]
        if name and not spellNames[key] then spellNames[key]=HP.SpellName(key,HP.L(entry[2])) end
        if id==key or base==key or (name and name==spellNames[key]) then
            return entry,id
        end
    end
end

function HP.ObserveAspect()
    local previous=aspect
    local previouslyMissing=aspect and aspect.missing
    aspect=nil
    if not HP.db.aspectWarnings then return end
    local api=C_UnitAuras
    local current=Call(api and api.GetUnitAuras,"player","HELPFUL")
    if type(current)~="table" then return end
    local complete=true
    for _,value in ipairs(current) do
        local aura=Read(value)
        if type(aura)=="table" then
            local entry,spell=identify(aura,aspects)
            if entry then aspect={entry=entry,spell=spell or entry[1]};return end
            if not (Number(aura.spellId) and Text(aura.name)) then complete=false end
        else
            complete=false
        end
    end
    if complete and (previouslyMissing or Call(InCombatLockdown)~=true) then
        for _,entry in ipairs(aspects) do
            if knownSpell(entry[1]) then aspect={missing=true};return end
        end
    end
    -- hidden from addons in combat: what was there before still is, as far as anybody can tell
    if not complete and Call(InCombatLockdown)==true then aspect=previous end
end

function HP.AspectAdvisory()
    if not aspect or Call(UnitIsDeadOrGhost,"player")==true then return end
    if aspect.missing then return 13165,"No hunter aspect active" end
    if aspect.entry[3] and (Call(UnitAffectingCombat,"player")==true or Call(InCombatLockdown)==true) then
        return aspect.spell,aspect.entry[1]==5118 and "Aspect of the Cheetah active" or "Aspect of the Pack active"
    end
end

function HP.ObserveTargetAuras()
    target={}
    if not HP.db.targetEffects then return end
    local api=C_UnitAuras
    if not api or Call(UnitExists,"target")~=true or Call(UnitIsDeadOrGhost,"target")==true then return end
    local filter="HARMFUL|PLAYER"
    local auras=Call(api.GetUnitAuras,"target",filter)
    if type(auras)~="table" then return end
    local now=HP.Now()
    for _,value in ipairs(auras) do
        local aura=Read(value)
        if type(aura)=="table" then
            local instance=Number(aura.auraInstanceID)
            local source=Text(aura.sourceUnit)
            local ours=source=="player" or (source==nil and instance
                and Call(api.IsAuraFilteredOutByInstanceID,"target",instance,filter)==false)
            if ours then
                local entry,spell=identify(aura,HP.HunterTargetSpells)
                if entry then
                    local expires=Number(aura.expirationTime)
                    local timer=not expires and instance and Call(api.GetAuraDuration,"target",instance) or nil
                    if (expires and expires>now) or timer then
                        target[entry[1]]={spell=spell or entry[1],expires=expires,timer=timer}
                    end
                end
            end
        end
    end
end

function HP.TargetAdvisory(id,now)
    local aura=target[id]
    if not aura then return end
    local remaining=aura.expires and aura.expires-now
    if remaining and remaining<=0 then return end
    return aura.spell,remaining,aura.timer
end

function HP.FinishTargetEffect(id,timer)
    if timer and target[id] and timer==target[id].timer then target[id]=nil end
end
