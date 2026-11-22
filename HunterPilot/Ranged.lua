local _, HP = ...
local Call, Text, Number, L = HP.Call, HP.Text, HP.Number, HP.L
local reference = HP.Reference
local byAmmo, byBag = {arrow={},bullet={}}, {}
local requested={}
for _, item in ipairs(reference.ammo) do
    local index=byAmmo[item.kind]
    for _, id in ipairs(item.ids) do index[id]=index[id] or item end
end
for _, item in ipairs(reference.bags) do byBag[item.id]=item end

local function classOf(id)
    if not id then return end
    local _, _, _, _, _, class, subclass = Call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant,id)
    return Number(class),Number(subclass)
end

function HP.WeaponAmmo(class, subclass)
    if class~=2 then return nil end
    if subclass==3 then return "bullet" end
    if subclass==2 or subclass==18 then return "arrow" end
end

local function ammoKind(id)
    local class, sub = classOf(id)
    if class==6 then
        if sub==2 then return "arrow",true end
        if sub==3 then return "bullet",true end
    end
    return nil,class~=nil and (class~=6 or sub~=nil)
end

local function bagKind(id)
    local class, sub = classOf(id)
    if class==11 then
        if sub==2 then return "arrow" end
        if sub==3 then return "bullet" end
    end
end

local function inventory(slot)
    return Number(Call(GetInventoryItemID,"player",slot))
end

local function levelFor(id, fallback)
    local _, _, _, _, required = Call((C_Item and C_Item.GetItemInfo) or GetItemInfo,id)
    return Number(required) or fallback
end

local function count(id)
    local amount=Number(Call((C_Item and C_Item.GetItemCount) or GetItemCount,id,false))
    return amount and math.max(0,amount)
end

local function itemView(id, raw, kind)
    raw = raw or {}
    return {id=id,name=HP.ItemName(id,raw.name or "Item "..id),source=raw.source,
        kind=kind,level=levelFor(id,raw.level),dps=raw.dps,slots=raw.slots,haste=raw.haste,count=count(id) or 0,
        crafting=HP.CraftingStatus(id)}
end

local function bestDPS(a,b)
    return not b or a.dps>b.dps or (a.dps==b.dps and a.level<b.level)
end

local function bestBag(a,b)
    return not b or (a.haste or -1)>(b.haste or -1)
        or (a.haste==b.haste and (a.slots or 0)>(b.slots or 0))
end

local function priceFor(id)
    local ah = HP.AuctionPrice(id)
    local vendor = HP.db.vendors[id]
    if vendor and type(vendor.unit)=="number" and vendor.unit>0 and (not ah or ah<=0 or vendor.unit<=ah) then
        return vendor.unit,vendor
    end
    if ah and ah>0 then return ah,{name=L("Auctionator snapshot")} end
end

local function rangedWeapon()
    local weapon = inventory(Number(Call(GetInventorySlotInfo,"RangedSlot")) or 18)
    local class, sub = classOf(weapon)
    local pending=weapon~=nil and (class==nil or sub==nil)
    if pending and not requested[weapon] then
        requested[weapon]=true
        Call(C_Item and C_Item.RequestLoadItemDataByID,weapon)
    end
    return weapon,HP.WeaponAmmo(class,sub),pending
end

local function equippedAmmo(kind)
    local ammo = inventory(Number(Call(GetInventorySlotInfo,"AmmoSlot")) or 0)
    local detected,readable=ammoKind(ammo)
    if detected==kind then return ammo end
    if ammo and not readable then
        if byAmmo[kind][ammo] and not (byAmmo.arrow[ammo] and byAmmo.bullet[ammo]) then return ammo end
        if not requested[ammo] then
            requested[ammo]=true
            Call(C_Item and C_Item.RequestLoadItemDataByID,ammo)
        end
        return nil,true
    end
end

function HP.AmmoStock()
    local weapon,kind,pending=rangedWeapon()
    if not kind then return nil,nil,nil,weapon,pending end
    local ammo,ammoPending=equippedAmmo(kind)
    return kind,ammo,ammo and count(ammo),weapon,ammoPending
end

function HP.RangedSetup()
    local weapon,kind,pending=rangedWeapon()
    local result = {weapon=weapon,kind=kind,loading=pending}
    if not kind then return result end
    local level = Number(Call(UnitLevel,"player"))
    local faction = Text(Call(UnitFactionGroup,"player"))
    local ammo = equippedAmmo(kind)
    if ammo then result.equipped=itemView(ammo,byAmmo[kind][ammo],kind) end
    local seen, future = {}, {}
    result.crafted,result.vendorOptions={},{}
    for _, item in ipairs(reference.ammo) do
        if item.kind==kind then
            for _, id in ipairs(item.ids) do
                if not seen[id] and ammoKind(id)==kind then
                    seen[id]=true
                    local view=itemView(id,item,kind)
                    if view.crafting then result.crafted[#result.crafted+1]=view end
                    if level and view.level<=level then
                        result.vendorOptions[#result.vendorOptions+1]=view
                        if bestDPS(view,result.best) then result.best=view end
                        if view.count>0 and bestDPS(view,result.owned) then result.owned=view end
                        local floor=result.equipped and result.equipped.dps or 0
                        if view.dps>=floor then
                            view.unit,view.priceSource=priceFor(id)
                            if view.unit and (not result.refill or view.unit<result.refill.unit
                                or (view.unit==result.refill.unit and bestDPS(view,result.refill))) then
                                result.refill=view
                            end
                        end
                    elseif level then future[#future+1]=view end
                    break
                end
            end
        end
    end
    table.sort(result.vendorOptions,function(a,b)
        if a.dps~=b.dps then return a.dps>b.dps end
        if a.level~=b.level then return a.level<b.level end
        return a.id<b.id
    end)
    table.sort(result.crafted,function(a,b)
        if a.level~=b.level then return a.level<b.level end
        return a.id<b.id
    end)
    for _, view in ipairs(future) do
        if (not result.best or view.dps>result.best.dps)
            and (not result.next or view.level<result.next.level
                or (view.level==result.next.level and bestDPS(view,result.next))) then
            result.next=view
        end
    end
    local worn = {}
    for bag=1,NUM_BAG_SLOTS or 4 do
        local inv=Number(Call((C_Container and C_Container.ContainerIDToInventoryID) or ContainerIDToInventoryID,bag))
        local id=inventory(inv or bag+19)
        if bagKind(id)==kind then
            worn[id]=true
            local current=itemView(id,byBag[id],kind)
            if bestBag(current,result.bag) then result.bag=current end
        end
    end
    result.ownedBag=result.bag
    for _, raw in ipairs(reference.bags) do
        if raw.kind==kind and (not raw.faction or raw.faction==faction) and bagKind(raw.id)==kind then
            local view=itemView(raw.id,raw,kind)
            if level and view.level<=level then
                if view.count>0 and bestBag(view,result.ownedBag) then result.ownedBag=view end
                if not worn[raw.id] and bestBag(view,result.bag) and bestBag(view,result.bagUpgrade) then
                    result.bagUpgrade=view
                end
            end
        end
    end
    return result
end

-- Record only offers actually visible in the merchant window, with the stack size and position.
function HP.RecordMerchant()
    local items = Number(Call(GetMerchantNumItems))
    if not items or items<1 then return end
    local map,x,y=HP.MapPosition()
    local name=Text(Call(UnitName,"npc")) or L("Vendor")
    local now=Number(Call(time)) or 0
    for i=1,math.min(items,400) do
        local id=Number(Call(GetMerchantItemID,i))
        if not id then
            local link=Text(Call(GetMerchantItemLink,i))
            id=link and tonumber(link:match("item:(%d+)"))
        end
        if ammoKind(id) then
            local _,_,price,quantity,available,_,extended=Call(GetMerchantItemInfo,i)
            if price==nil and C_MerchantFrame then
                local info=Call(C_MerchantFrame.GetItemInfo,i)
                if type(info)=="table" then
                    price,quantity,available,extended=info.price,info.stackCount,info.numAvailable,info.hasExtendedCost
                end
            end
            price,quantity,available=Number(price),Number(quantity),Number(available)
            if price and price>0 and quantity and quantity>0 and available~=0 and not extended then
                local unit=price/quantity
                local old=HP.db.vendors[id]
                local offer={unit=unit,name=name,map=map,x=x,y=y,at=now}
                if not old or type(old.unit)~="number" or unit<=old.unit or (old.name==name and old.map==map) then
                    HP.db.vendors[id]=offer
                end
                if HP.HasLocation(offer) then
                    local spots=HP.db.ammoVendorSpots[id] or {}
                    HP.db.ammoVendorSpots[id]=spots
                    local key=map..":"..(HP.CreatureID(Call(UnitGUID,"npc")) or name)
                    spots[key]=offer
                end
            end
        end
    end
end

function HP.SourceText(source)
    if not source then return nil end
    local kind, name, place = source[1], source[2], source[3]
    if kind=="v" then return L("Vendor") end
    if kind=="l" then return L("Leatherworking") end
    if kind=="q" or kind=="qz" or kind=="d" or kind=="dz" then
        local label=(kind=="q" or kind=="qz") and L("Quest") or L("Drop")
        return label.." · "..name..(place and (" · "..place) or "")
    end
    return name and L(name) or L("Check source requirements")
end
