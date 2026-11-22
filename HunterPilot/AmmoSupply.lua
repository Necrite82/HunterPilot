local _, HP = ...
local Call, Number, Text=HP.Call,HP.Number,HP.Text
local ref=HP.Reference
local sample

function HP.SampleAmmo()
    local _,id,count,weapon=HP.AmmoStock()
    local now=HP.Now()
    local combat=Call(UnitAffectingCombat,"player")==true or Call(InCombatLockdown)==true
    if not id or count==nil then sample=nil;return end
    if not sample or sample.id~=id or sample.weapon~=weapon then
        sample={id=id,count=count,weapon=weapon,at=now,combat=combat,history={}}
        return
    end
    if sample.combat~=combat then
        sample.count,sample.at,sample.combat=count,now,combat
        return
    end
    local spent,elapsed=sample.count-count,now-sample.at
    if combat and spent>0 and elapsed>0 and elapsed<=12 and spent<=math.max(3,math.ceil(elapsed/.4)) then
        sample.history[#sample.history+1]={at=now,spent=spent,elapsed=elapsed}
        sample.last=now
    end
    if spent~=0 or elapsed>12 then sample.count,sample.at=count,now end
    while sample.history[1] and now-sample.history[1].at>75 do table.remove(sample.history,1) end
end

function HP.AmmoRunTime(id,count)
    if not (id and count and count>0) then return end
    local now=HP.Now()
    if sample and sample.id==id and sample.last and now-sample.last<=16 then
        local shots,seconds=0,0
        for _,reading in ipairs(sample.history) do
            if now-reading.at<=75 then shots,seconds=shots+reading.spent,seconds+reading.elapsed end
        end
        if shots>=4 and seconds>=3 then return count*seconds/shots,true end
    end
    local speed=Number(Call(UnitRangedDamage,"player"))
    if speed and speed>0 then return count*speed,false end
end

local function knownOffers(item,db,maps,faction)
    local spots={}
    local seen=HP.db.ammoVendorSpots[item.id]
    local legacy=HP.db.vendors[item.id]
    for _,offer in pairs(seen or {}) do spots[#spots+1]=offer end
    if HP.HasLocation(legacy) then spots[#spots+1]=legacy end
    if not (db and faction) then return spots end
    local restricted=item.id==19316 or item.id==19317
    if restricted then
        local rep=faction=="A" and 730 or 729
        local data=Call(C_Reputation and C_Reputation.GetFactionDataByID,rep)
        local reaction=type(data)=="table" and Number(data.reaction)
        if not reaction or reaction<7 then return spots end
    end
    local ids=Call(db.Item.Get,item.id,"vendors")
    for _,npc in ipairs(type(ids)=="table" and ids or {}) do
        local friendly=Text(Call(db.Npc.Get,npc,"friendlyToFaction"))
        if friendly and friendly:find(faction,1,true) then
            for _,spot in ipairs(HP.QuestieNPCSpots(db,maps,npc)) do spots[#spots+1]=spot end
        end
    end
    return spots
end

function HP.FindAmmoVendor(setup)
    if not setup.kind then return end
    local db,maps=HP.ForeverQuestie()
    local faction=HP.SupplyFaction()
    local current=HP.MapPosition()
    local function reachable(spot)
        local info=Call(C_Map and C_Map.GetMapInfo,spot.map)
        local kind=type(info)=="table" and Number(info.mapType)
        return not kind or kind<=3 or spot.map==current
    end
    for _,item in ipairs(setup.vendorOptions) do
        local spot=HP.NearestSupplySpot(knownOffers(item,db,maps,faction),reachable)
        if spot then return spot,item end
    end
    local code=setup.kind=="arrow" and "a" or "b"
    local spot=HP.NearestSupplySpot(ref.ammoVendors,function(vendor)
        return (vendor.faction=="N" or vendor.faction==faction) and vendor.ammo:find(code,1,true)~=nil and reachable(vendor)
    end)
    return spot
end
