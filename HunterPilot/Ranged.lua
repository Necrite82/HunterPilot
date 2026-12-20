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
                        -- loaded ammo this list does not know: no telling what would be worse
                        local unknown=result.equipped and not result.equipped.dps
                        local floor=result.equipped and result.equipped.dps or 0
                        if view.dps>=floor then
                            view.unit,view.priceSource=priceFor(id)
                            if view.unit and unknown then
                                if not result.refill or bestDPS(view,result.refill) then result.refill=view end
                            elseif view.unit and (not result.refill or view.unit<result.refill.unit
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

local function merchantItemID(index)
    local id=Number(Call(GetMerchantItemID,index))
    if id then return id end
    local link=Text(Call(GetMerchantItemLink,index))
    return link and tonumber(link:match("item:(%d+)"))
end

local function merchantItemOffer(index)
    local name,_,price,quantity,available,usable,extended=Call(GetMerchantItemInfo,index)
    local info=Call(C_MerchantFrame and C_MerchantFrame.GetItemInfo,index)
    if type(info)=="table" then
        return Number(info.price),Number(info.stackCount),Number(info.numAvailable),
            HP.Read(info.hasExtendedCost),HP.Read(info.isPurchasable),Text(info.name)
    end
    return Number(price),Number(quantity),Number(available),extended,usable,Text(name)
end

-- Record offers from the visible merchant window with the stack size and position.
function HP.RecordMerchant()
    local items = Number(Call(GetMerchantNumItems)) or 0
    if items<1 then return end
    local map,x,y=HP.MapPosition()
    local name=Text(Call(UnitName,"npc")) or L("Vendor")
    local now=Number(Call(time)) or 0
    for i=1,math.min(items,400) do
        local id=merchantItemID(i)
        if ammoKind(id) then
            local price,quantity,available,extended=merchantItemOffer(i)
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

local merchantOpen,visit,quote,pending=false,0

function HP.SetAmmoMerchant(open)
    merchantOpen,visit,quote,pending=open,visit+1,nil,nil
end

local function refillQuote()
    if not HP.db.ammoRefill or not merchantOpen or pending or Call(InCombatLockdown)==true
        or type(BuyMerchantItem)~="function" or Call(MerchantFrame and MerchantFrame.IsShown,MerchantFrame)~=true then return end
    local _,id,have=HP.AmmoStock()
    local goal=HP.db.ammoRefillGoal
    if not (id and have and have<goal) then return end
    local items=Number(Call(GetMerchantNumItems)) or 0
    for index=1,math.min(items,400) do
        if merchantItemID(index)==id then
            local price,stack,stock,extended,usable,name=merchantItemOffer(index)
            local max=Number(Call(GetMerchantItemMaxStack,index))
            local money=Number(Call(GetMoney))
            if price and price>0 and stack and stack>0 and stock and stock~=0 and extended==false
                and usable~=false and max and max>=stack and money then
                local amount=math.ceil((goal-have)/stack)*stack
                if stock>0 then amount=math.min(amount,math.floor(stock/stack)*stack) end
                local limit=math.floor(max/stack)*stack
                amount=math.min(amount,limit*20)
                if amount<=0 then return end
                local total=math.ceil(amount/stack*price)
                return {index=index,id=id,visit=visit,amount=amount,total=total,have=have,
                    limit=limit,stack=stack,price=price,affordable=money>=total,name=name or HP.ItemName(id)}
            end
        end
    end
end

function HP.RefreshAmmoRefill()
    quote=refillQuote()
end

function HP.AmmoRefillOffer()
    return quote
end

function HP.BuyAmmoRefill(displayed)
    if not displayed then return end
    local current=refillQuote()
    if not current or current.amount<=0 or not current.affordable or current.visit~=displayed.visit
        or current.id~=displayed.id or current.amount~=displayed.amount or current.total~=displayed.total
        or current.have~=displayed.have then
        quote=current
        return
    end
    pending,quote=true,nil
    local left=current.amount
    while left>0 and merchantOpen and visit==current.visit do
        local amount=math.min(current.limit,left)
        local price,stack,_,extended=merchantItemOffer(current.index)
        if merchantItemID(current.index)~=current.id or price~=current.price or stack~=current.stack
            or extended~=false or not pcall(BuyMerchantItem,current.index,amount) then break end
        left=left-amount
    end
    local function unlock()
        if visit~=current.visit then return end
        pending=nil
        HP.RefreshAmmoRefill()
    end
    if C_Timer and C_Timer.After then C_Timer.After(1.2,unlock) else unlock() end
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
