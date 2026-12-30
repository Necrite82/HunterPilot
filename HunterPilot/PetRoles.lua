local _, HP = ...
local L=HP.L
-- the family names of the Spanish client
for name,family in pairs({Lobo="Wolf",Felino="Cat",["Araña"]="Spider",Oso="Bear",["Jabalí"]="Boar",Crocolisco="Crocolisk",
    ["Carroñero"]="Carrion Bird",Cangrejo="Crab",Gorila="Gorilla",Zancudo="Tallstrider",Zancaalta="Tallstrider",["Escórpido"]="Scorpid",Tortuga="Turtle",
    ["Murciélago"]="Bat",Hiena="Hyena",["Ave rapaz"]="Bird of Prey",["Serpiente alada"]="Wind Serpent",Zorro="Fox"}) do
    HP.Reference.families[HP.Fold(name)]=family
end
local profiles={
    tank={
        {"Bear","AoE threat with Swipe"},
        {"Turtle","Damage reduction with Shell Shield"},
        {"Boar","Charge helps pick up a target quickly"},
    },
    damage={
        {"Cat","Direct melee damage with Claw and Bite"},
        {"Raptor","Melee damage and a bleed with Savage Rend"},
        {"Wind Serpent","Ranged pressure with Lightning Breath"},
    },
    pvp={
        {"Spider","Web for stopping a target"},
        {"Crocolisk","Dismember reduces incoming healing"},
        {"Bat","Sonic Blast slows enemy spellcasting"},
    },
}
local families={}
local localized={
    Bear="Bär",Turtle="Schildkröte",Boar="Eber",Cat="Katze",Raptor="Raptor",["Wind Serpent"]="Windnatter",
    Spider="Spinne",Crocolisk="Krokilisk",Bat="Fledermaus",
}
local german=GetLocale and GetLocale()=="deDE"
local roles={"tank","damage","pvp"}
for id, beast in pairs(HP.Reference.teachers) do
    local family=beast.family
    if localized[family] and #beast.spots>0 then
        families[family]=families[family] or {}
        families[family][#families[family]+1]=id
    end
end

-- The English name of a family, whatever language it was saved in: the key for its translation.
function HP.FamilyName(family)
    return HP.Reference.families[HP.Fold(family)] or family
end

function HP.RoleStrength(family, preferred)
    local key=HP.Fold(family)
    key=HP.Fold(HP.Reference.families[key] or key)
    for _,profile in ipairs(profiles[preferred] or {}) do
        if HP.Fold(profile[1])==key then return L(profile[2]),preferred end
    end
    for _,role in ipairs(roles) do
        for _,profile in ipairs(profiles[role]) do
            if HP.Fold(profile[1])==key then return L(profile[2]),role end
        end
    end
    if key=="wolf" then return L("Group support with Furious Howl"),"damage" end
    if key=="crab" then return L("Slows enemy movement with Pinch"),"pvp" end
end

function HP.RoleRecommendations(role, pet, playerLevel)
    local active=pet and HP.Reference.families[HP.Fold(pet.family)] or (pet and pet.family)
    local result={}
    local activeReason
    for _, profile in ipairs(profiles[role] or profiles.tank) do
        local family, reason=profile[1],profile[2]
        local same=HP.Fold(active)==HP.Fold(family)
        if same then activeReason=L(reason) end
        result[#result+1]={family=german and localized[family] or L(family),reason=L(reason),active=same,
            spots=HP.BeastSpots(families[family],playerLevel,true)}
    end
    return result,activeReason
end
