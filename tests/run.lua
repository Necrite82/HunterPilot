-- Simulated client. Load the real TOC and exercise the public entry points.
local frames, methods = {}, {}
local unpackValues=table.unpack or unpack
local function noop() end
local metatable={__index=function(_,key)
    return methods[key] or (key:match("^[A-Z]") and noop or nil)
end}
function CreateFrame(_,name,parent,template)
    local frame=setmetatable({parent=parent,scripts={},shown=true,attributes={},template=template},metatable)
    frames[#frames+1]=frame
    if name then _G[name]=frame end
    return frame
end
function methods:CreateFontString() local label=CreateFrame(nil,nil,self);label.objectType="FontString";return label end
function methods:CreateTexture() return CreateFrame(nil,nil,self) end
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:GetScript(event) return self.scripts[event] end
function methods:SetText(text) self.text=text end
function methods:GetNumber() return tonumber(self.text) or 0 end
function methods:SetJustifyH(value) self.justifyH=value end
function methods:SetFont(file,size,style) self.fontStyle=style;self.fontSize=size end
function methods:GetText() return self.text end
function methods:SetTextColor(r,g,b) self.textColor={r,g,b} end
function methods:SetFormattedText(format,...) self.text=format:format(...) end
function methods:SetStatusBarColor(r,g,b) self.barColor={r,g,b} end
function methods:SetMinMaxValues(minimum,maximum) self.range={minimum,maximum} end
function methods:SetFontString(label) self.fontString=label end
function methods:GetFontString() return self.fontString end
function methods:SetFrameStrata(strata) self.strata=strata end
function methods:GetFrameLevel() return 1 end
function methods:EnableMouse(on) self.mouseEnabled=on end
function methods:StartMoving() self.moving=true end
function methods:StartSizing(point) self.sizingPoint=point end
function methods:StopMovingOrSizing() self.moving=false;self.sizingPoint=nil end
function methods:Raise() self.raised=true end
function methods:SetShown(on) self.shown=on end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:Show() self.shown=true end
function methods:Hide()
    local shown=self.shown
    self.shown=false
    if shown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:GetStringHeight() return 14 end
function methods:SetValue(value) self.value=value end
function methods:SetPoint(...) self.anchor={...} end
function methods:GetPoint() return unpackValues(self.anchor) end
function methods:SetScale(value) self.scale=value end
function methods:GetScale() return self.scale or 1 end
function methods:GetObjectType() return self.objectType or "Frame" end
function methods:GetFont() return "Fonts\\FRIZQT__.TTF",self.fontSize or 10,self.fontStyle or "" end
function methods:GetRegions()
    local list={}
    for _,frame in ipairs(frames) do if frame.parent==self and frame.objectType=="FontString" then list[#list+1]=frame end end
    return unpackValues(list)
end
function methods:GetChildren()
    local list={}
    for _,frame in ipairs(frames) do if frame.parent==self and frame.objectType~="FontString" then list[#list+1]=frame end end
    return unpackValues(list)
end
function methods:SetSize(w,h)
    local changed=self.width~=w or self.height~=h
    self.width,self.height=w,h
    if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,w,h) end
end
function methods:SetWidth(w) self.width=w end
function methods:GetWidth() return self.width end
function methods:GetParent() return self.parent end
function methods:SetHeight(h) self.height=h end
function methods:GetHeight() return self.height end
function methods:SetTexture(file) self.file=file end
function methods:SetTexCoord(...) self.coords={...} end
function methods:SetColorTexture(r,g,b,a) self.textureColor={r,g,b,a} end
function methods:SetCreature(id) self.modelCreature=id end
function methods:SetAttribute(key,value) self.attributes[key]=value end
function methods:GetAttribute(key) return self.attributes[key] end
function RegisterStateDriver(frame, id)
    frame.attributes["state-"..id]="ready"
end

tinsert=table.insert
UIParent=CreateFrame("Frame")
UIParent:SetSize(1024,768)
Minimap=CreateFrame("Frame")
GameTooltip=CreateFrame("GameTooltip",nil,UIParent)
function GameTooltip:SetOwner() self.lines={} end
function GameTooltip:SetItemByID(id) self.itemID=id end
function GameTooltip:AddLine(text) table.insert(self.lines,text) end
function GameTooltip:AddDoubleLine(left,right) self:AddLine(left.." | "..right) end
local unitPostCall
TooltipDataProcessor={AddTooltipPostCall=function(kind,callback)
    assert(kind==2)
    unitPostCall=callback
end}
SlashCmdList,UISpecialFrames={},{}
function GetLocale() return "deDE" end
local hunter=false
function UnitClass() return hunter and "Jäger" or "Krieger",hunter and "HUNTER" or "WARRIOR" end
local xp, goal, petLevel, level, guid, stamp=100,500,12,25,"Pet-1",100
local stablePetNumber=101
local stableCreatureID
local petFamily="Wolf"
function GetTime() return stamp end
function time() return 1795270000 end
function UnitName(unit) return unit=="pet" and "Mithril" or "Händlerprobe" end
function UnitCreatureFamily() return petFamily end
function UnitExists(unit) return unit=="pet" and guid~=nil end
function UnitLevel(unit) return unit=="pet" and petLevel or level end
function UnitGUID() return guid end
function SetPortraitTexture(texture,unit)
    assert(unit=="pet")
    texture:SetTexture("portrait:"..guid)
end
function GetPetExperience() return xp,goal end
local health=450
function UnitHealth() return health end
function UnitHealthMax() return 600 end
function UnitPowerType() return 2,"FOCUS" end
function UnitPower() return 32 end
function UnitPowerMax() return 100 end
function UnitRangedDamage() return 2.5 end
function UnitFactionGroup() return "Alliance" end
local mood,damagePercentage,loyaltyRate=3,125,1
C_PetInfo={
    GetPetLoyalty=function() return "Verlässlich" end,
    GetPetTrainingPoints=function() return 30,12 end,
    GetPetHappiness=function() return mood,damagePercentage,loyaltyRate end,
}
C_StableInfo={GetActivePetList=function()
    return {{name="Mithril",familyName="Wolf",level=petLevel,loyaltyLevel=4,petNumber=stablePetNumber,creatureID=stableCreatureID}}
end}
Enum={SpellBookSpellBank={Pet=1},TooltipDataType={Unit=2}}
C_SpellBook={
    HasPetSpells=function() return 1 end,
    GetSpellBookItemName=function() return "Beißen","Rang 1" end,
    GetSpellBookItemInfo=function(_,bank) assert(bank==1);return {spellID=17253} end,
}
C_Spell={GetSpellName=function(id)
    if id==5149 then return "Tierausbildung" end
    if id==136 then return "Tier heilen" end
    if id==17253 or id==17255 then return "Beißen" end
    if id==1264739 or id==1264741 or id==1264742 then return "Zwicken" end
end}
local weapon, ammo = 1,2515
local inventory={[20]=5439,[21]=5441}
local carried={[2515]=41,[3030]=25,[3033]=80,[11362]=1}
local itemData={
    [1]={2,2,1},[2]={2,3,1},[3]={2,18,1},[2515]={6,2,10},[3030]={6,2,25},[11285]={6,2,40},
    [2519]={6,3,10},[3033]={6,3,25},[11284]={6,3,40},[15997]={6,3,52},[8068]={6,3,15},
    [5439]={11,2,1},[5441]={11,3,1},[11362]={11,2,10},[11363]={11,3,10},[7372]={11,3,30},
}
function GetInventoryItemID(_,slot)
    if slot==18 then return weapon end
    if slot==0 then return ammo end
    return inventory[slot]
end
C_Item={
    GetItemInfoInstant=function(id)
        local item=itemData[id]
        if item then return id,nil,nil,nil,nil,item[1],item[2] end
    end,
    GetItemInfo=function(id)
        local item=itemData[id]
        if item then return "Fixture "..id,nil,nil,nil,item[3] end
    end,
    GetItemCount=function(id) return carried[id] or 0 end,
}
C_Container={ContainerIDToInventoryID=function(i) return 19+i end}
local point
C_Map={GetBestMapForUnit=function() return 1429 end,GetPlayerMapPosition=function()
    return {GetXY=function() return .4,.6 end}
end,GetMapInfo=function() return {name="Elwynn"} end,SetUserWaypoint=function(value) point=value end}
UiMapPoint={CreateFromCoordinates=function(map,x,y) return {map,x,y} end}

local HP={}
for line in io.lines("HunterPilot/HunterPilot.toc") do
    if line:match("%.lua$") then assert(loadfile("HunterPilot/"..line:gsub("\\","/")))("HunterPilot",HP) end
end
local handler=frames[#frames].scripts.OnEvent
handler(nil,"PLAYER_LOGIN")
assert(not HunterPilotWindow and not unitPostCall,"Only hunters get the UI and wild beast tooltips")
hunter=true
HunterPilotDB={ammoHUD=false,ammoPosition={"CENTER","CENTER",25,25},layout="classic"}
handler(nil,"PLAYER_LOGIN")
assert(HunterPilotWindow and HunterPilotHUD:IsShown() and HunterPilotMinimap:IsShown())
assert(HunterPilotCombatHUD.distance.fontStyle=="OUTLINE" and HunterPilotHUD.ammo.stock.fontStyle=="OUTLINE"
    and HunterPilotHUD.label.fontStyle~="OUTLINE","Combat and ammo texts are outlined, the pet's are not")
assert(HP.pet.rank==4 and HP.pet.points==18 and HP.pet.mood==3)
assert(HunterPilotHUD.label.text=="Mithril" and HunterPilotHUD.portrait.file=="portrait:Pet-1")
local petLevelBadge=HunterPilotHUD.levelBadge
assert(petLevelBadge:IsVisible() and petLevelBadge.label.text=="St. 12")
do
    local savedName=HP.pet.name
    HP.pet.name="EinBegleiterMitEinemSehrLangenNamen"
    HP.Render()
    assert(HunterPilotHUD.label.text==HP.pet.name and petLevelBadge.label.text=="St. 12"
        and HunterPilotHUD.label.anchor[4]>petLevelBadge.anchor[4]+petLevelBadge.width)
    HP.pet.name=savedName
    HP.pet.level=0
    HP.Render()
    assert(not petLevelBadge:IsShown() and HunterPilotHUD.label.width==190)
    handler(nil,"UNIT_LEVEL","pet")
    assert(petLevelBadge:IsShown() and petLevelBadge.label.text=="St. 12")
end
assert(HunterPilotHUD.loyalty.track.value==4 and HunterPilotHUD.loyalty.track.range[2]==6)
assert(HunterPilotHUD.loyalty.label.text=="Treue 4/6")
do
    -- the pet went up, the stable list still has the old rank
    local name,list=C_PetInfo.GetPetLoyalty,C_StableInfo.GetActivePetList
    local current,record="(Treuestufe 2) Widerspenstig",{loyaltyLevel=1,loyaltyName="(Treuestufe 1) Rebellisch"}
    C_PetInfo.GetPetLoyalty=function() return current end
    C_StableInfo.GetActivePetList=function()
        local pets=list()
        for key,value in pairs(record) do pets[1][key]=value end
        return pets
    end
    HP.Refresh()
    assert(HunterPilotHUD.loyalty.track.value==2 and HunterPilotHUD.loyalty.label.text=="Treue 2/6")
    current="Unruly";assert(HP.PetSnapshot().rank==2,"English names carry no number")
    current="Rebelle";assert(HP.PetSnapshot().rank==nil,"no rank rather than an old one")
    record.loyaltyName=current;assert(HP.PetSnapshot().rank==1)
    current=nil;assert(HP.PetSnapshot().rank==1,"without a name the stable list has to do")
    C_PetInfo.GetPetLoyalty,C_StableInfo.GetActivePetList=name,list
    HP.Refresh()
end
HunterPilotHUD.loyalty.scripts.OnEnter(HunterPilotHUD.loyalty)
assert(GameTooltip.lines[1]=="Verlässlich\nStufe 4 von 6")
local moodArt=HunterPilotHUD.happiness.art
assert(HunterPilotHUD.happiness:IsVisible() and moodArt.textureColor[2]>moodArt.textureColor[1])
HunterPilotHUD.happiness.scripts.OnEnter(HunterPilotHUD.happiness)
assert(GameTooltip.lines[1]=="Glücklich (höchste Stufe)\n125 % des normalen Schadens\nTreue steigt")
mood,damagePercentage,loyaltyRate=2,100,0;handler(nil,"UNIT_HAPPINESS","pet")
assert(moodArt.textureColor[1]>moodArt.textureColor[2] and moodArt.textureColor[2]>moodArt.textureColor[3])
mood,damagePercentage,loyaltyRate=1,75,-1;handler(nil,"UNIT_HAPPINESS","pet")
assert(moodArt.textureColor[1]>.9 and moodArt.textureColor[2]<.5)
HunterPilotHUD.happiness.scripts.OnEnter(HunterPilotHUD.happiness)
assert(GameTooltip.lines[1]=="Unglücklich\n75 % des normalen Schadens\nTreue sinkt")
mood,damagePercentage,loyaltyRate=3,125,1;handler(nil,"UNIT_HAPPINESS","pet")
HP.db.portraitMood=false;HP.Render()
assert(not moodArt:IsShown() and HunterPilotHUD.happiness:IsVisible(),"Turning off the accent keeps the tooltip")
HP.db.portraitMood=true;HP.Render()
local ammoPanel=HunterPilotHUD.ammo
assert(ammoPanel:IsVisible() and ammoPanel.parent==HunterPilotHUD and ammoPanel.stock.text=="Pfeile 41" and ammoPanel.time.text=="ca. 2 Min.")
assert(ammoPanel.stock.justifyH=="CENTER" and ammoPanel.stock.fontStyle=="OUTLINE" and ammoPanel.stock.anchor[5]==0)
assert(not HunterPilotAmmoHUD and HP.db.ammoHUD==nil and HP.db.ammoPosition==nil)
assert(ammoPanel.stock.textColor[2]==.45 and ammoPanel.vendor:IsShown())
assert(ammoPanel.track.value==41 and ammoPanel.track.range[2]==600 and not ammoPanel.track:IsShown())
carried[2515]=200;handler(nil,"BAG_UPDATE_DELAYED")
assert(ammoPanel.stock.text=="Pfeile 200" and ammoPanel.time.text=="ca. 9 Min." and ammoPanel.vendor:IsShown())
carried[2515]=201;handler(nil,"BAG_UPDATE_DELAYED")
assert(ammoPanel.stock.text=="Pfeile 201" and ammoPanel.stock.textColor[2]==.816 and not ammoPanel.vendor:IsShown())
assert(ammoPanel.time.text=="" and ammoPanel.track:IsShown() and ammoPanel.width<200)
HP.db.ammoWarnAt=300;HP.Render()
assert(ammoPanel.vendor:IsShown() and ammoPanel.track.range[2]==900 and HP.db.ammoRefillGoal==1200)
HP.db.ammoWarnAt=200;HP.Render()
carried[2515]=800;handler(nil,"BAG_UPDATE_DELAYED")
assert(ammoPanel.stock.text=="Pfeile 800" and ammoPanel.stock.textColor[2]==.847 and ammoPanel.track.value==600)
local rangedSpeed=UnitRangedDamage
UnitRangedDamage=nil
carried[2515]=150;handler(nil,"BAG_UPDATE_DELAYED")
assert(ammoPanel.stock.text=="Pfeile 150" and ammoPanel.vendor:IsShown(),"Show the vendor even when time is unavailable")
UnitRangedDamage=rangedSpeed
carried[2515]=41
ammo=nil;handler(nil,"PLAYER_EQUIPMENT_CHANGED")
assert(ammoPanel:IsVisible() and ammoPanel.vendor:IsShown() and ammoPanel.stock.text=="Pfeile 0")
ammo=2515
weapon=nil;handler(nil,"PLAYER_EQUIPMENT_CHANGED")
assert(ammoPanel:IsVisible() and not ammoPanel.vendor:IsShown() and ammoPanel.stock.text=="Keine Fernkampfwaffe")
local requestedWeapon
C_Item.RequestLoadItemDataByID=function(id) requestedWeapon=id end
weapon=93;handler(nil,"PLAYER_EQUIPMENT_CHANGED")
assert(ammoPanel:IsVisible() and requestedWeapon==93 and not ammoPanel.vendor:IsShown())
itemData[93]={2,18,25}
handler(nil,"ITEM_DATA_LOAD_RESULT")
assert(ammoPanel.vendor:IsShown() and ammoPanel.stock.text=="Pfeile 41" and ammoPanel.time.text=="ca. 2 Min.")
weapon,ammo=2,3033;handler(nil,"PLAYER_EQUIPMENT_CHANGED")
assert(ammoPanel.stock.text=="Kugeln 80" and ammoPanel.time.text=="ca. 4 Min.")
ammoPanel.scripts.OnEnter(ammoPanel)
assert(GameTooltip.itemID==3033,"The ammo tooltip shows the exact equipped item")
ammo=2515
weapon=1;handler(nil,"PLAYER_EQUIPMENT_CHANGED")
local itemCount=C_Item.GetItemCount
C_Item.GetItemCount=function() end
handler(nil,"BAG_UPDATE_DELAYED")
assert(ammoPanel.stock.text=="Pfeile —" and ammoPanel.stock.textColor[2]==.678)
C_Item.GetItemCount=itemCount
handler(nil,"BAG_UPDATE_DELAYED")
HP.db.hud=false;HP.Render()
assert(not ammoPanel:IsVisible(),"Jägerinfo and ammo share a single visibility setting")
HP.db.hud=true;HP.Render()
local withAmmo=HunterPilotHUD.height
HP.db.ammoStrip=false;HP.Render()
assert(not ammoPanel:IsVisible() and HunterPilotHUD.height==withAmmo-21,"The ammo row can be hidden separately")
HP.db.ammoStrip=true;HP.Render()
assert(HP.HappinessLabel(3)=="Glücklich (höchste Stufe)" and HP.HappinessLabel(2)=="Zufrieden")
assert(HP.HappinessLabel(1)=="Unglücklich" and HP.HappinessLabel(nil)=="Stufe derzeit nicht lesbar")
assert(HP.Money(1):find("^1|T") and HP.Money(1):find("CopperIcon",1,true))
assert(HP.Money(1000):find("^10|T") and HP.Money(1000):find("SilverIcon",1,true))
assert(HP.Money(10000):find("^1|T") and HP.Money(10000):find("GoldIcon",1,true))
assert(HP.Money(10203):find("GoldIcon",1,true) and HP.Money(10203):find("SilverIcon",1,true)
    and HP.Money(10203):find("CopperIcon",1,true))

do
    local hud=HunterPilotHUD
    local combat=hud.combat
    local function tick(elapsed)
        for _,frame in ipairs(frames) do
            if frame:IsVisible() and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,elapsed) end
        end
    end
    local height=hud.height
    local originalExists,originalCanAttack,originalDead=UnitExists,UnitCanAttack,UnitIsDeadOrGhost
    local target,dead=true,false
    local near,far,deadZone=false,true,false
    local inspect,trade=false,false
    local squared,checked
    local savedStamp=stamp
    function UnitExists(unit) return (unit=="target" and target) or originalExists(unit) end
    function UnitCanAttack(_,unit) return unit=="target" and target end
    function UnitIsDeadOrGhost(unit) return unit=="target" and dead end
    C_SwingTimer={IsTargetWithinSwingRange=function(kind) if kind==0 then return near end end}
    C_Spell.IsSpellInRange=function(id,unit)
        assert(unit=="target")
        if id==1293241 then return deadZone end
        assert(id==75)
        return far
    end
    local oldSpellInfo=C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo=function(id)
        if id==75 then return {minRange=8,maxRange=35} end
        if oldSpellInfo then return oldSpellInfo(id) end
    end
    function UnitDistanceSquared(unit)
        assert(unit=="target")
        return squared,checked
    end
    function CheckInteractDistance(unit,index)
        assert(unit=="target")
        if index==1 then return inspect end
        if index==2 then return trade end
    end
    function GetNetStats() return 0,0,500,200 end
    handler(nil,"PLAYER_TARGET_CHANGED")
    assert(combat:IsVisible() and combat.range.text=="Schuss" and combat.distance.text=="7–33 m" and hud.height==height+24
        and combat.anchor[2]==hud.ammo and not combat.mouseEnabled)
    inspect=true
    tick(.2)
    assert(combat.range.text=="Schuss" and combat.distance.text=="7–26 m")
    checked,squared=true,900
    tick(.2)
    assert(combat.distance.text=="27 m")
    checked,inspect=false,false

    handler(nil,"START_AUTOREPEAT_SPELL")
    tick(.05)
    assert(combat.time.text=="Stillstehen" and combat.track.value==0 and not combat.zone:IsShown()
        and not combat.split:IsShown())
    handler(nil,"PLAYER_SWING",2.4,2)
    stamp=stamp+1.2;tick(.1)
    assert(combat.time.text=="Bewegen · 0.6 s" and math.abs(combat.track.value-.5)<.001
        and combat.zone:IsShown() and math.abs(combat.zone.width-combat.track.width*.6/2.4)<.001
        and combat.split:IsShown() and combat.split.width==2 and combat.split.anchor[2]==combat.zone
        and math.abs(combat.elapsed.width-combat.track.width*.5)<.001)
    HP.db.combatSize={520,40}
    HP.db.combatDetached=true
    HP.Render()
    assert(combat.track.width==401 and combat.track.height==34
        and math.abs(combat.zone.width-401*.6/2.4)<.001,"The boundary keeps its timing after resizing")
    HP.db.combatDetached,HP.db.combatSize=false,nil
    HP.Render()
    handler(nil,"PLAYER_STARTED_MOVING")
    stamp=stamp+.7;tick(.05)
    assert(combat.time.text=="Anhalten · 0.5 s" and combat.track.barColor[1]>combat.track.barColor[2]*2)
    handler(nil,"PLAYER_STOPPED_MOVING")
    tick(.05)
    assert(combat.time.text=="Stillstehen · 0.5 s")
    stamp=stamp+.6;tick(.05)
    assert(combat.time.text=="Stillstehen" and combat.zone:IsShown() and combat.track.value==1)
    handler(nil,"PLAYER_SWING",2.4,2)
    assert(math.abs(HP.ShotFeedback()-.1)<.001)
    assert(combat.time.justifyH=="CENTER" and combat.time.fontStyle=="OUTLINE" and combat.elapsed.height==4)
    HP.db.combatMode="both"
    handler(nil,"PLAYER_SWING",4,0)
    tick(.2)
    assert(combat.melee:IsVisible() and combat.height==46 and hud.height==height+48)
    stamp=stamp+.3;tick(.2)
    assert(combat.time.text=="Bewegen · 1.5 s" and combat.melee.caption.text=="Nahkampfschwung · 3.7 s")
    far,near=false,true
    tick(.2)
    assert(combat.time.text=="Autoschuss · 2.1 s" and combat.melee.caption.text=="Nahkampfschwung · 3.7 s")
    HP.db.combatMode="auto";HP.Render()
    assert(not combat.melee:IsShown() and combat.height==22 and combat.time.text=="Nahkampfschwung · 3.7 s")
    handler(nil,"STOP_AUTOREPEAT_SPELL")
    far,near=false,true
    handler(nil,"PLAYER_SWING",2,0)
    stamp=stamp+1;tick(.2)
    assert(combat.time.text=="Nahkampfschwung · 1.0 s" and combat.range.text=="Nahkampf" and combat.distance.text=="")
    C_PaperDollInfo={OffhandHasWeapon=function() return true end}
    handler(nil,"PLAYER_SWING",2,0);handler(nil,"PLAYER_SWING",1.5,1)
    stamp=stamp+.5;tick(.2)
    assert(combat.offhand:IsShown() and combat.height==46,"Two one-handers add the off-hand row")
    assert(combat.time.text=="Haupthand · 1.5 s" and combat.offhand.caption.text=="Nebenhand · 1.0 s")
    HP.db.combatMode="both";HP.Render();tick(.2)
    assert(combat.height==70 and combat.melee.caption.text=="Haupthand · 1.5 s"
        and combat.offhand.anchor[5]<combat.melee.anchor[5],"Shot, main hand and off hand in three rows")
    HP.db.combatMode="auto";C_PaperDollInfo={OffhandHasWeapon=function() return false end};HP.Render();tick(.2)
    assert(not combat.offhand:IsShown() and combat.height==22,"A two-hander keeps one melee row")
    C_PaperDollInfo=nil

    trade=true;tick(.2)
    assert(combat.range.text=="Nahkampf" and combat.distance.text=="bis 11 m") -- trade distance is about 11 yards
    trade=false
    near=false;tick(.2)
    assert(combat.range.text=="Zu weit")
    far,deadZone=false,true;tick(.2)
    assert(combat.range.text=="Totzone" and combat.distance.text=="4–8 m","Between blow and shot is the dead zone")
    far,deadZone=false,false
    far=nil;tick(.2)
    assert(combat.range.text=="Reichweite offen")
    assert(combat.time.text=="Autoschuss · 0.6 s","The shot that was running is still to be waited for")
    stamp=stamp+1
    handler(nil,"PLAYER_SWING",{},0)
    tick(.05)
    assert(combat.track.value==0 and combat.time.text=="Fernkampf")

    HP.db.combatDetached=true;HP.db.hud=false;HP.Render()
    assert(combat:IsVisible() and combat.anchor[2]==UIParent and not hud:IsShown())
    far=true;tick(.2)
    assert(combat.distance.text=="7–33 m","Detached range updates independently of the pet HUD")
    HP.db.combatDetached=false;HP.Render()
    assert(not combat:IsShown())
    HP.db.hud=true;HP.Render()
    HP.db.combatHUD=false;HP.Render()
    assert(not combat:IsShown() and hud.height==height)
    HP.db.combatHUD=true
    dead=true;HP.Render()
    assert(not combat:IsShown(),"Hide timing for a dead target")
    UnitExists,UnitCanAttack,UnitIsDeadOrGhost=originalExists,originalCanAttack,originalDead
    C_SwingTimer,C_Spell.IsSpellInRange=nil,nil
    C_Spell.GetSpellInfo=oldSpellInfo
    GetNetStats,UnitDistanceSquared,CheckInteractDistance=nil,nil,nil
    stamp=savedStamp
    handler(nil,"PLAYER_TARGET_CHANGED")
end

do
    local strip=HunterPilotAdvisoryHUD
    local savedStamp=stamp
    local beforeExists,beforeCanAttack,beforeGUID,beforeName=UnitExists,UnitCanAttack,UnitGUID,UnitName
    local hasPet=true
    local selected,petTarget="Enemy-1","Enemy-2"
    local activeAuras={}
    function UnitExists(unit) if unit=="pet" then return hasPet end;return beforeExists(unit) end
    function UnitCanAttack(_,unit) return unit=="target" or unit=="pettarget" or unit=="nameplate1" end
    function UnitGUID(unit)
        if unit=="target" then return selected end
        if unit=="pettarget" or unit=="nameplate1" then return petTarget end
        return beforeGUID(unit)
    end
    function UnitName(unit)
        if unit=="nameplate1" or unit=="pettarget" then return "Räuber" end
        return beforeName(unit)
    end
    function IsInInstance() return true,"party" end
    function IsPlayerSpell(id) return id==883 end
    function GetPetActionInfo(slot)
        if slot==1 then return "Knurren",nil,false,false,true,true,2649 end
    end
    local oldAuras=C_UnitAuras
    C_UnitAuras={GetUnitAuras=function(unit,filter)
        assert(filter=="HARMFUL|PLAYER")
        return (unit=="nameplate1" or unit=="target" and selected==petTarget) and activeAuras or {}
    end}
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","cast1",14310)
    HP.Render()
    assert(strip.tiles.trap.mark.text=="…" and strip.tiles.growl:IsVisible() and strip.tiles.target:IsVisible())
    activeAuras={{spellId=14308,expirationTime=stamp+10,auraInstanceID=19,sourceUnit="other"}}
    handler(nil,"UNIT_AURA","nameplate1",{})
    assert(HP.TrapAdvisory(stamp).guid==nil,"Another hunter's trap does not start a countdown")
    activeAuras[1].sourceUnit="player"
    handler(nil,"UNIT_AURA","nameplate1",{})
    selected=petTarget
    stamp=stamp+8
    handler(nil,"PLAYER_TARGET_CHANGED")
    assert(strip.tiles.trap.mark.text=="2s" and strip.tiles.trap.mark.textColor[1]==.96
        and not strip.tiles.target:IsVisible())
    activeAuras={}
    handler(nil,"UNIT_AURA","nameplate1",{removedAuraInstanceIDs={19}})
    HP.Render()
    assert(not strip.tiles.trap:IsShown())
    local trapDuration={}
    C_UnitAuras.GetAuraDuration=function(_,instance)
        if instance==20 then return trapDuration end
    end
    activeAuras={{spellId=14308,auraInstanceID=20,sourceUnit="player"}}
    handler(nil,"NAME_PLATE_UNIT_ADDED","nameplate1")
    HP.Render()
    assert(strip.tiles.trap:IsVisible() and strip.tiles.trap.duration==trapDuration)
    local trapCooldown=strip.tiles.trap.cooldown
    trapCooldown.scripts.OnCooldownDone(trapCooldown)
    HP.Render()
    assert(not strip.tiles.trap:IsShown())
    hasPet=false;HP.Render()
    assert(strip.tiles.pet:IsVisible() and not strip.tiles.growl:IsVisible())
    HP.db.petMissing=false;HP.Render()
    assert(not strip.tiles.pet:IsVisible())
    HP.db.petMissing=true
    local ready=false
    C_Spell.GetSpellCooldown=function(id)
        if id==5384 and not ready then return {startTime=stamp-10,duration=30,modRate=1,isActive=true,isOnGCD=false} end
        if id==3045 then return {startTime=stamp,duration=1,isActive=true,isOnGCD=true} end
    end
    HP.Render()
    assert(strip.tiles[5384]:IsVisible() and strip.tiles[5384].mark.text=="20s" and not strip.tiles[3045]:IsVisible())
    HP.db.cooldownSpells[5384]=false;HP.Render()
    assert(not strip.tiles[5384]:IsVisible())
    HP.db.cooldownSpells[5384]=true
    ready=true;HP.Render()
    assert(not strip.tiles[5384]:IsVisible())
    local duration={}
    C_Spell.GetSpellCooldownDuration=function(id,ignoreGCD)
        if id==5384 and ignoreGCD then return duration end
    end
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","cast2",5384)
    HP.Render()
    assert(strip.tiles[5384]:IsVisible() and strip.tiles[5384].duration==duration)
    local cooldown=strip.tiles[5384].cooldown
    cooldown.scripts.OnCooldownDone(cooldown)
    HP.Render()
    assert(not strip.tiles[5384]:IsVisible())
    C_Spell.GetSpellCooldown,C_Spell.GetSpellCooldownDuration=nil,nil
    UnitExists,UnitCanAttack,UnitGUID,UnitName=beforeExists,beforeCanAttack,beforeGUID,beforeName
    C_UnitAuras=oldAuras
    IsInInstance,IsPlayerSpell,GetPetActionInfo=nil,nil,nil
    stamp=savedStamp
    HP.ResetAdvisories()
    handler(nil,"PLAYER_TARGET_CHANGED")
end

xp=175;stamp=160
handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(HP.session.last==75 and HP.session.total==75 and HP.XPRate(HP.session,160)==4500)
assert(HunterPilotHUD.bar.value==175)
assert(HunterPilotHUD.bar.label.parent==HunterPilotHUD.bar and HunterPilotHUD.bar.width==HunterPilotHUD.power.width)
assert(HunterPilotHUD.bar.label.text=="175 / 500 EP · 35%")
assert(HunterPilotHUD.label.text=="Mithril")
assert(HunterPilotHUD.eta:IsVisible() and HunterPilotHUD.eta.text=="Ca. 5 Min. bis zum Levelaufstieg")
assert(HunterPilotHUD.health.value==450 and HunterPilotHUD.health.label.text=="Leben 450 / 600")
assert(HunterPilotHUD.power.value==32 and HunterPilotHUD.power.label.text=="Fokus 32 / 100")
assert(HunterPilotHUD.health.barColor[1]==.35)
health=300;handler(nil,"UNIT_HEALTH","pet")
assert(HunterPilotHUD.health.barColor[1]==.88)
health=120;handler(nil,"UNIT_HEALTH","pet")
assert(HunterPilotHUD.health.barColor[1]==.86)
local hiddenValue=setmetatable({},{
    __div=function() error("Protected health must not be calculated in Lua") end,
})
function issecretvalue(v) return rawequal(v,hiddenValue) end
function HunterPilotHUD.health.label:SetFormattedText(_,name,value,max)
    assert(name=="Leben" and max==600)
    self.rawValue=value
end
health=hiddenValue;handler(nil,"UNIT_HEALTH","pet")
assert(rawequal(HunterPilotHUD.health.value,hiddenValue) and rawequal(HunterPilotHUD.health.label.rawValue,hiddenValue))
health=450;HunterPilotHUD.health.label.SetFormattedText=nil;issecretvalue=nil
stamp=280
HunterPilotHUD.scripts.OnUpdate(HunterPilotHUD,10)
assert(HunterPilotHUD.eta.text=="EP-Messung pausiert")
stamp=160
xp,goal,petLevel=15,700,13
handler(nil,"UNIT_LEVEL","pet")
assert(HP.session.last==340 and HP.session.total==415,"Count the tail of the old level once")
assert(petLevelBadge.label.text=="St. 13","A level-up updates the badge")
xp=nil;handler(nil,"UNIT_PET_EXPERIENCE","pet")
xp=180;handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(HP.session.total==415,"Gaps must not manufacture a gain")
guid="Pet-2";handler(nil,"UNIT_PET","player")
assert(HP.session.total==0 and HP.session.last==nil)
guid=nil;handler(nil,"UNIT_PET","player")
assert(not HP.pet and not HP.session and HunterPilotHUD:IsShown())
assert(ammoPanel:IsVisible() and not HunterPilotHUD.health:IsShown() and HunterPilotHUD.height==71)
assert(not HunterPilotHUD.happiness:IsVisible() and not HunterPilotHUD.loyalty:IsVisible())
assert(not petLevelBadge:IsVisible())
guid="Pet-2";handler(nil,"UNIT_PET","player")
assert(HunterPilotHUD.health:IsVisible() and ammoPanel:IsVisible() and HunterPilotHUD.height<=188)
assert(HunterPilotHUD.portrait.file=="portrait:Pet-2")

function GetCraftDisplaySkillLine() return "Verzauberkunst" end
function GetNumCrafts() return 1 end
function GetCraftInfo() return "Beißen","Rang 2","optimal",nil,nil,3 end
handler(nil,"CRAFT_SHOW")
assert(not next(HP.db.training),"Other professions must not be read as Beast Training")
function GetCraftDisplaySkillLine() return "Tierausbildung" end
handler(nil,"CRAFT_SHOW")
local rows,book=HP.TrainingRows(HP.pet,true)
assert(book[1].name=="Beißen" and HP.db.training[17255]==true)
local byID={}
for _,rank in ipairs(rows) do byID[rank.spell]=rank end
assert(byID[17253].state==6 and byID[17255].state==1 and byID[17255].points==3)
assert(not byID[17253].hunterKnown and byID[17255].hunterKnown,
    "A pet's own rank is not proof the hunter has learned it")
assert(byID[17255].wildLevel==8 and HP.RankSourceText(byID[17255]):find("Bekanntes Lehrtier ab etwa Stufe 8",1,true))
assert(byID[17256].state==5)
local function wildTooltip(id,kind)
    -- these tests swap the pet spellbook without the SPELLS_CHANGED the game would send
    HP.InvalidateJournalRanks()
    GameTooltip:SetOwner()
    unitPostCall(GameTooltip,{guid=(kind or "Creature").."-0-1-2-3-"..id.."-ABC"})
    return table.concat(GameTooltip.lines,"\n")
end
local lower=wildTooltip(833)
assert(lower:find("Beißen · Rang 2 · gelernt | Upgrade · hat Rang 1",1,true),"A learned rank is marked on its row")
assert(lower:find("HunterPilot | Wolf",1,true),"The header names the family")
assert(lower:find("auf 2 Karten",1,true),"The tooltip says where the beast lives")
assert(lower:find("Furious Howl · Rang 1",1,true) and lower:find("neu für Begleiter",1,true))
assert(wildTooltip(1131):find("Beißen · Rang 1 | kennt er schon",1,true))
assert(wildTooltip(2408):find("passt nicht zur Familie",1,true))
assert(wildTooltip(1)=="" and wildTooltip(833,"Pet")=="")
local nativeUnitGUID=UnitGUID
function GameTooltip:GetUnit() return "Coyote Packleader","mouseover" end
function UnitGUID(unit)
    if unit=="mouseover" then return "Creature-0-1-2-3-833-ABC" end
    return nativeUnitGUID(unit)
end
GameTooltip:SetOwner()
unitPostCall(GameTooltip,{})
assert(table.concat(GameTooltip.lines,"\n")==lower)
local customTooltip=CreateFrame("GameTooltip",nil,UIParent)
customTooltip.SetOwner,customTooltip.AddLine,customTooltip.AddDoubleLine=GameTooltip.SetOwner,GameTooltip.AddLine,GameTooltip.AddDoubleLine
customTooltip:SetOwner()
function customTooltip:GetUnit() return nil,nil,"Creature-0-1-2-3-833-ABC" end
unitPostCall(customTooltip,{})
assert(table.concat(customTooltip.lines,"\n")==lower,"Use the displayed GUID on a compatible custom tooltip")
customTooltip:SetOwner()
customTooltip.GetUnit=nil
function customTooltip:GetProcessingTooltipInfo() return {getterName="GetUnit",getterArgs={"mouseover"}} end
unitPostCall(customTooltip,{})
assert(table.concat(customTooltip.lines,"\n")==lower,"Use the original unit token during tooltip reconstruction")
customTooltip:SetOwner()
function customTooltip:GetProcessingTooltipInfo() return {getterName="GetWorldCursor"} end
unitPostCall(customTooltip,{})
assert(table.concat(customTooltip.lines,"\n")==lower,"Use mouseover for native world-cursor unit tooltips")
function UnitCreatureType() return "Wildtier" end
customTooltip:SetOwner()
unitPostCall(customTooltip,{guid="Creature-0-1-2-3-1-ABC"})
assert(table.concat(customTooltip.lines,"\n"):find("Startfähigkeiten für dieses Wildtier noch nicht belegt",1,true))
UnitCreatureType=nil
UnitGUID=nativeUnitGUID
GameTooltip.GetUnit=nil
local hasPetSpells=C_SpellBook.HasPetSpells
C_SpellBook.HasPetSpells=function() return nil end
assert(wildTooltip(833):find("nicht prüfbar",1,true))
C_SpellBook.HasPetSpells=hasPetSpells
local petGUID=guid
guid=nil
assert(wildTooltip(833):find("Beißen · Rang 2 · gelernt\n",1,true),"without a pet the rank stands alone")
guid=petGUID
HP.db.beastTooltips=false
assert(wildTooltip(833)=="")
HP.db.beastTooltips=true
local shore=wildTooltip(256807)
assert(shore:find("Zwicken · Rang 4",1,true) and shore:find("passt nicht zur Familie",1,true))
assert(HP.Reference.teachers[256807].spots[1][1]==2548,"Pinch 4 points to the Riverglades NPC, not its Westfall namesake")
assert(wildTooltip(272377):find("Zwicken · Rang 5",1,true))
assert(wildTooltip(687):find("Savage Rend | Rang unklar",1,true))
assert(wildTooltip(213):find("Bei bestätigter Zähmung ohne lehrbare Startfähigkeit",1,true))
assert(wildTooltip(681):find("Cower · Rang 3",1,true))
assert(wildTooltip(682):find("Dash · Rang 1",1,true))
assert(wildTooltip(3939)=="","Explicitly untameable NPCs are excluded")
local originalLevel=petLevel
local originalSpellInfo=C_SpellBook.GetSpellBookItemInfo
petFamily,petLevel="Krebs",47
assert(wildTooltip(256807):find("ab Begleiterstufe 48",1,true))
petLevel=48
petFamily="Krabbe"
C_SpellBook.GetSpellBookItemInfo=function() return {spellID=1264739} end
assert(wildTooltip(256807):find("Upgrade · hat Rang 3",1,true))
petLevel=60
C_SpellBook.GetSpellBookItemInfo=function() return {spellID=1264742} end
assert(wildTooltip(256807):find("hat schon Rang 5",1,true))
C_SpellBook.GetSpellBookItemInfo=originalSpellInfo
petFamily,petLevel="Wolf",originalLevel
-- 2.1: every spawn point from ForeverDB next to the reference spots, one journal row per map
local withSpawns,most=nil,0
for id,beast in pairs(HP.Reference.wildlife) do
    local count=0
    for _,values in pairs(beast.spawns or {}) do count=count+#values/2 end
    if count>most then withSpawns,most=id,count end
end
assert(withSpawns and most>=20,"ForeverDB spawn points are part of the wildlife reference")
local points=HP.WildlifePoints(withSpawns,nil,HP.Reference.wildlife[withSpawns])
assert(#points>#HP.Reference.wildlife[withSpawns].spots,"All places, not one per map")
local cells={}
for _,point in ipairs(points) do
    local key=point[1]..":"..math.floor(point[2]/15)..":"..math.floor(point[3]/15)
    assert(not cells[key],"Places closer than 1.5 % are one");cells[key]=true
end
assert(#HP.JournalLocations(withSpawns)==#points)
local spots=HP.TeachingSpots(byID[17255],level)
assert(#spots>0 and spots[1].eligible and spots[1].here)
assert(HP.Waypoint(spots[1],spots[1].name) and point[1]==1429)

local setup=HP.RangedSetup()
assert(setup.kind=="arrow" and setup.owned.id==3030 and setup.next.id==11285)
assert(setup.bag.id==5439 and setup.ownedBag.id==11362,"Arrow pouch cannot be the best quiver")
local generic,unverified=HP.FindAmmoVendor(setup)
assert(generic.name=="Brog Hamfist" and not unverified,"Generic NPCs do not imply an exact shop offer")
LibQuestieDB={
    RequireContract=function(n) return n==1 end,
    ModeIndicator={GetStatus=function() return {mode="baked",contractVersion=4} end},
    Support={Get=function() return {private={areaIdToUiMapId="[12] = 1429"}} end},
    Item={Get=function(id,key) if id==3030 and key=="vendors" then return {401,402,403} end end},
    Npc={Get=function(id,key)
        if key=="friendlyToFaction" then return id==402 and "H" or "AH" end
        if key=="spawns" then return {[12]={{40,({[401]=55,[402]=60,[403]=59})[id]}}} end
        return "Munitionshändler "..id
    end},
}
C_AddOns={GetAddOnMetadata=function(_,tag) if tag=="X-Flavor" then return "Forever" end end}
local exact,tier=HP.FindAmmoVendor(setup)
assert(exact.name=="Munitionshändler 403" and tier.id==3030,"Select highest usable tier and closest friendly seller")
ammoPanel.vendor.scripts.OnClick()
assert(HunterPilotMap:IsShown() and HunterPilotMap.spot.name==exact.name)
LibQuestieDB,C_AddOns=nil,nil
weapon=3;assert(HP.RangedSetup().kind=="arrow")
weapon,ammo=2,2519
setup=HP.RangedSetup()
assert(setup.kind=="bullet" and setup.owned.id==3033 and setup.bag.id==5441)
ammo=15997;assert(HP.RangedSetup().equipped.dps==17.5,"Alternative arrow ID cannot replace bullet metadata")
ammo=2519
function GetMerchantNumItems() return 2 end
function GetMerchantItemID(i) return i==1 and 2519 or 3033 end
function GetMerchantItemInfo(i)
    return "Test",nil,i==1 and 450 or 800,200,-1,true,false
end
handler(nil,"MERCHANT_SHOW")
assert(HP.db.vendors[2519].unit==2.25)
do
    local bought={}
    local price=450
    local vendorOffer=GetMerchantItemInfo
    local money=10000
    function GetMoney() return money end
    function GetMerchantItemMaxStack() return 200 end
    function GetMerchantItemInfo(i)
        return "Test",nil,i==1 and price or 800,200,-1,true,false
    end
    function BuyMerchantItem(index,units)
        assert(index==1 and units==200)
        bought[#bought+1]=units
        carried[2519]=carried[2519]+units
    end
    MerchantFrame=CreateFrame("Frame",nil,UIParent)
    carried[2519]=720
    handler(nil,"MERCHANT_SHOW")
    local strip=HunterPilotAdvisoryHUD
    assert(strip.refill:IsVisible() and strip.refill.text:find("600 Schuss kaufen",1,true))
    assert(HP.AmmoRefillOffer().total==1350)
    price=500
    strip.refill.scripts.OnClick(strip.refill)
    assert(#bought==0 and HP.AmmoRefillOffer().total==1500,"Price changes must be reconfirmed")
    money=900;handler(nil,"PLAYER_MONEY")
    assert(not HP.AmmoRefillOffer().affordable)
    strip.refill.scripts.OnClick(strip.refill)
    assert(#bought==0)
    money=10000;handler(nil,"PLAYER_MONEY")
    strip.refill.scripts.OnClick(strip.refill)
    assert(#bought==3 and not HP.AmmoRefillOffer() and carried[2519]==1320)
    local stale={id=2519,amount=600,total=1500}
    handler(nil,"MERCHANT_CLOSED")
    HP.BuyAmmoRefill(stale)
    assert(#bought==3 and not strip.refill:IsVisible())
    GetMerchantItemInfo=vendorOffer
    MerchantFrame,GetMoney,GetMerchantItemMaxStack,BuyMerchantItem,carried[2519]=nil,nil,nil,nil,nil
end
Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) return id==3033 and 2 or 3 end}}}
setup=HP.RangedSetup()
assert(setup.refill.id==3033 and setup.refill.priceSource.name=="Auctionator-Scan")
ammo=3033;Auctionator=nil
assert(HP.RangedSetup().refill.id==3033,"A cheaper downgrade is not selected for refills")

local skill, learned, combat, linked, opened=50,false,false,false,nil
function InCombatLockdown() return combat end
local savedStamp, rounds = stamp, carried[3033]
ammo,combat=3033,true
handler(nil,"PLAYER_REGEN_DISABLED")
for i=1,4 do
    stamp,carried[3033]=savedStamp+i*2,rounds-i
    handler(nil,"BAG_UPDATE_DELAYED")
end
local estimate,measured=HP.AmmoRunTime(3033,76)
assert(estimate==152 and measured and ammoPanel.stock.text=="Kugeln 76" and ammoPanel.time.text=="ca. 3 Min.")
stamp=stamp+17
estimate,measured=HP.AmmoRunTime(3033,76)
assert(estimate==190 and not measured)
stamp,carried[3033],combat=savedStamp,rounds,false
handler(nil,"PLAYER_REGEN_ENABLED")
C_TradeSkillUI={
    GetProfessionInfoBySkillLineID=function(id) return {professionID=id,skillLevel=skill,maxSkillLevel=150} end,
    GetBaseProfessionInfo=function() return {professionID=202} end,
    GetCraftableCount=function(id) assert(id==3930);return 2 end,
    GetRecipeInfo=function(id) if id==3930 then return {learned=learned} end end,
    IsTradeSkillLinked=function() return linked end,
    OpenRecipe=function(id) opened=id end,
}
Auctionator={API={v1={
    GetAuctionPriceByItemID=function(_,id) if id==8068 then return 13 end end,
    GetAuctionAgeByItemID=function() return 2 end,
}}}
local crafting=HP.CraftingStatus(8068)
assert(crafting.state=="low" and crafting.required==75 and crafting.unit==13 and crafting.age==2)
skill=75
assert(HP.CraftingStatus(8068).state=="unlearned" and not HP.OpenAmmoRecipe(8068))
local handedOff
CraftPilotPro={db={},LearnTarget=function() return {kind="trainer",location={name="Ingenieurskunstlehrer",map=1429,x=.4,y=.6}} end,
    GoLearn=function(_,key,id) handedOff={key,id};return true end}
local oldPoint=point
C_Map.GetMapArtLayers=function(map)
    if map==1429 then return {{layerWidth=500,layerHeight=250,tileWidth=256,tileHeight=256}} end
end
C_Map.GetMapArtLayerTextures=function() return {10101,10102} end
C_MapExplorationInfo={GetExploredMapTextures=function()
    return {{textureWidth=256,textureHeight=128,offsetX=0,offsetY=0,fileDataIDs={10103}}}
end}
assert(HP.GoLearnAmmo(8068) and HunterPilotMap:IsShown() and not handedOff and point==oldPoint)
assert(#HunterPilotMap.canvas.tiles==2 and HunterPilotMap.canvas.tiles[2].file==10102)
assert(HunterPilotMap.canvas.overlays[1].file==10103)
assert(math.abs(HunterPilotMap.pin.anchor[4]-HunterPilotMap.canvas.width*.4)<.0001)
do
    -- the wheel zooms, the markers keep their size and stay on their place, pulling never leaves the map
    local map,before=HunterPilotMap,HunterPilotMap.pin.anchor[4]
    local view=map.view
    local scales={}
    map.canvas.SetScale=function(_,value) scales.canvas=value end
    map.pin.SetScale=function(_,value) scales.pin=value end
    view.scripts.OnMouseWheel(view,1)
    assert(scales.canvas==1.25 and math.abs(scales.pin-.8)<1e-9 and math.abs(map.pin.anchor[4]-before*1.25)<1e-6)
    for _=1,20 do view.scripts.OnMouseWheel(view,1) end
    assert(scales.canvas==6)
    for _=1,20 do view.scripts.OnMouseWheel(view,-1) end
    assert(scales.canvas==1 and view.panX==0 and view.panY==0,"Zoomed out the map is centred again")
    map.canvas.SetScale,map.pin.SetScale=nil,nil
end
local added,arrow
TomTom={profile={arrow={arrival=18}},AddWaypoint=function(_,map,x,y,opts)
    added={map=map,x=x,y=y,options=opts};return added
end,SetCrazyArrow=function(_,uid,dist,title)
    arrow={uid,dist,title}
end}
HunterPilotMap.pin.scripts.OnClick()
assert(added.map==1429 and added.options.crazy and not added.options.persistent)
assert(arrow[1]==added and arrow[2]==18 and arrow[3]=="Ingenieurskunstlehrer")
assert(HunterPilotMap.status.text=="TomTom-Ziel ausgewählt" and point==oldPoint)
TomTom.profile.arrow.enable=false
HunterPilotMap.pin.scripts.OnClick()
assert(HunterPilotMap.status.text:find("Pfeil",1,true))
TomTom=nil
HunterPilotMap.pin.scripts.OnClick()
assert(point~=oldPoint and point[1]==1429)
assert(HP.ShowMap({map=999,x=.1,y=.2},"Probe ohne Kartenbild") and HunterPilotMap.empty:IsShown())
assert(not HunterPilotMap.canvas:IsShown())
CraftPilotPro.LearnTarget=function() return {kind="ah",item=16051} end
assert(HP.AmmoLearningTarget(15997).kind=="ah")
assert(HP.GoLearnAmmo(15997) and handedOff[1]=="engineering" and handedOff[2]==19800)
learned=true;linked=true
assert(HP.CraftingStatus(8068).state=="check","A linked recipe book is not the player's recipe book")
linked=false;combat=true
assert(not HP.OpenAmmoRecipe(8068) and not opened)
combat=false
assert(HP.OpenAmmoRecipe(8068) and opened==3930)
assert(HP.CraftingStatus(8068).batches==2)
local recipes=HP.RangedSetup().crafted
assert(recipes[1].id==8068 and recipes[1].crafting.unit==13)

local picks,match=HP.RoleRecommendations("tank",{family="Bär"},25)
assert(#picks==3 and match and picks[1].active and picks[1].spots[1].eligible)
local pvp=HP.RoleRecommendations("pvp",{family="Spinne"},25)
assert(pvp[1].family=="Spinne" and pvp[1].spots[1].here and pvp[1].spots[1].map==1429)
assert(HP.Waypoint(pvp[1].spots[1],pvp[1].spots[1].name))

HunterPilotMinimap.scripts.OnClick(HunterPilotMinimap,"RightButton")
assert(HunterPilotWindow:IsShown())
HP.Open("training")
local function rowByTitle(title)
    for _, f in ipairs(frames) do
        local label=rawget(f,"title")
        if label and label.text==title and f:IsVisible() and f.scripts.OnClick then return f end
    end
end
local function click(control,text)
    assert(control and control:IsVisible() and control.text==text,"Expected visible control: "..text)
    control.scripts.OnClick(control)
end
local function buttonByText(text)
    for _, f in ipairs(frames) do
        if f.text==text and f:IsVisible() and f.scripts.OnClick then return f end
    end
end
HP.Open("settings")
do
    local row=assert(rowByTitle("Warnen ab dieser Schusszahl"))
    local field
    for _,frame in ipairs(frames) do
        if frame.anchor and frame.anchor[2]==row and frame.scripts.OnEnterPressed then field=frame;break end
    end
    assert(field and field.text=="200")
    field:SetText("350")
    field.scripts.OnEnterPressed(field)
    assert(HP.db.ammoWarnAt==350 and HP.db.ammoRefillGoal==1200)
    HP.db.ammoWarnAt=200
    click(buttonByText("Warnung testen"),"Warnung testen")
    local banner=HunterPilotAspectBanner
    assert(banner:IsVisible() and not banner.mouseEnabled)
    local lock=assert(rowByTitle("[x] Warnposition fixieren"))
    lock.scripts.OnClick(lock)
    assert(banner.mouseEnabled)
    banner.scripts.OnDragStart(banner)
    banner:SetPoint("CENTER",UIParent,"CENTER",42,132)
    banner.scripts.OnDragStop(banner)
    assert(HP.db.aspectBannerPosition[3]==42 and HP.db.aspectBannerPosition[4]==132)
    lock=assert(rowByTitle("[ ] Warnposition fixieren"))
    lock.scripts.OnClick(lock)
    click(buttonByText("Vorschau schließen"),"Vorschau schließen")
    assert(not banner:IsVisible())
end
local combatLine=HunterPilotCombatHUD
click(buttonByText("Lösen"),"Lösen")
assert(HP.db.combatDetached and not HP.db.lockCombatHUD and combatLine:IsShown()
    and combatLine.time.text=="Kampfzeile hier ziehen")
local resizeGrip=combatLine.grip
assert(resizeGrip:IsVisible())
resizeGrip.scripts.OnMouseDown(resizeGrip,"LeftButton")
assert(combatLine.resizing and combatLine.sizingPoint=="BOTTOMRIGHT")
combatLine:SetSize(420,38)
resizeGrip.scripts.OnMouseUp(resizeGrip,"LeftButton")
assert(not combatLine.resizing and not combatLine.sizingPoint and HP.db.combatSize[1]==420 and HP.db.combatSize[2]==38)
assert(combatLine.track.width==301 and combatLine.track.height==32)
click(buttonByText("Automatisch"),"Automatisch")
assert(combatLine.melee:IsVisible() and combatLine.height==78 and combatLine.melee.height==32)
click(buttonByText("Beide Timer"),"Beide Timer")
assert(not combatLine.melee:IsShown() and combatLine.height==38)
combatLine.scripts.OnDragStart(combatLine)
assert(combatLine.moving and combatLine.mouseEnabled)
combatLine:SetPoint("TOP",UIParent,"TOP",12,-60)
combatLine.scripts.OnDragStop(combatLine)
assert(HP.db.combatPosition[3]==12 and HP.db.combatPosition[4]==-60)
click(buttonByText("Fixieren"),"Fixieren")
combatLine.scripts.OnDragStart(combatLine)
assert(HP.db.lockCombatHUD and not combatLine.moving and not combatLine:IsShown() and not resizeGrip:IsVisible())
click(buttonByText("Andocken"),"Andocken")
assert(not HP.db.combatDetached and combatLine.anchor[2]==ammoPanel and combatLine.width==276 and combatLine.height==22)
click(buttonByText("Lösen"),"Lösen")
assert(HP.db.lockCombatHUD and combatLine.anchor[4]==12 and combatLine.anchor[5]==-60)
assert(combatLine.width==420 and combatLine.height==38)
click(buttonByText("Andocken"),"Andocken")
HP.db.combatPosition,HP.db.combatSize=nil,nil
local alerts=HunterPilotAdvisoryHUD
assert(alerts.anchor[2]==HunterPilotHUD)
click(buttonByText("Leiste lösen"),"Leiste lösen")
assert(alerts:IsVisible() and alerts.preview:IsShown() and alerts.mouseEnabled)
alerts.scripts.OnDragStart(alerts)
alerts:SetPoint("TOP",UIParent,"TOP",5,-100)
alerts.scripts.OnDragStop(alerts)
assert(HP.db.advisoriesPosition[4]==-100)
click(buttonByText("Fixieren"),"Fixieren")
assert(HP.db.lockAdvisories and not alerts.preview:IsShown() and not alerts.mouseEnabled)
click(buttonByText("Leiste andocken"),"Leiste andocken")
assert(alerts.anchor[2]==HunterPilotHUD)
click(buttonByText("Konfigurieren"),"Konfigurieren")
local trapOption=rowByTitle("[x] Eisfallenwache")
assert(trapOption)
trapOption.scripts.OnClick(trapOption)
assert(not HP.db.freezeWatch and rowByTitle("[ ] Eisfallenwache"))
rowByTitle("[ ] Eisfallenwache").scripts.OnClick(rowByTitle("[ ] Eisfallenwache"))
assert(HP.db.freezeWatch and rowByTitle("[x] Totstellen"))
click(buttonByText("Einklappen"),"Einklappen")
HP.Open("training")
click(buttonByText("Alle Ränge"),"Alle Ränge")
assert(rowByTitle("Beißen · Rang 1"),"All ranks includes ranks the pet already knows")
click(buttonByText("Nächste Ränge"),"Nächste Ränge")
assert(not rowByTitle("Beißen · Rang 1"))
click(buttonByText("Zauberbuch"),"Zauberbuch")
assert(rowByTitle("Begleiter-Zauberbuch"))
click(buttonByText("Zauberbuch"),"Zauberbuch")
local bite=rowByTitle("Beißen · Rang 2")
assert(bite and bite.values[1].label.text=="Voraussetzungen" and bite.values[2].label.text=="Lernquelle")
assert(bite.values[2].value.text:find("Durch Zähmen lernen",1,true))
bite.scripts.OnClick(bite)
assert(not rowByTitle(spots[1].name),"Clicking the rank text must not change the list")
click(bite.control,"Lehrtiere anzeigen")
local teacher=rowByTitle(spots[1].name)
assert(teacher and teacher.detail.text:find("Elwynn",1,true) and not teacher.action)
teacher.scripts.OnEnter(teacher)
assert(table.concat(GameTooltip.lines,"\n"):find("Beißen · Rang 2",1,true))
teacher.scripts.OnLeave(teacher)
HunterPilotMap:Hide()
teacher.scripts.OnClick(teacher)
assert(not HunterPilotMap:IsShown(),"Only the map button opens the location")
click(teacher.control,"Auf Karte zeigen")
assert(HunterPilotMap:IsShown() and HunterPilotMap.spot.name==spots[1].name)
assert(HunterPilotMap.strata=="FULLSCREEN_DIALOG" and HunterPilotMap.raised)
assert(rowByTitle(spots[1].name)==teacher and bite.control.text=="Lehrtiere ausblenden",
    "Opening a map keeps the rank expanded and the page in place")
local learnedRanks=HP.db.training
HP.db.training={}
HP.Render()
click(buttonByText("Rang merken"),"Rang merken")
local goal=HP.db.tameRank
assert(goal.spell==17255 and goal.pet=="Mithril")
local teacherRanks=HP.WildRanks(spots[1].creatureID)
assert(HP.PinnedTameRank(teacherRanks).spell==17255)
GameTooltip.lines={}
HP.AddBeastTooltip(GameTooltip,spots[1].creatureID)
assert(table.concat(GameTooltip.lines,"\n"):find("Zähmziel · Beißen · Rang 2 · Mithril",1,true))
click(buttonByText("Ziel lösen"),"Ziel lösen")
assert(not HP.PinnedTameRank(teacherRanks))
HP.db.training=learnedRanks
HP.Render()
local draw=HP.DrawZoneMap
HP.DrawZoneMap=function() error("Simulated map texture failure") end
click(teacher.control,"Auf Karte zeigen")
assert(HunterPilotMap:IsShown() and HunterPilotMap.empty:IsVisible() and not HunterPilotMap.canvas:IsShown(),
    "The dialog and waypoint controls remain available when map art fails")
HP.DrawZoneMap=draw
HunterPilotMap:Hide()
HP.Open("roles")
local recommended=rowByTitle(picks[1].spots[1].name)
assert(recommended and not recommended.action)
click(recommended.control,"Auf Karte zeigen")
assert(HunterPilotMap:IsVisible() and HunterPilotMap.spot.name==picks[1].spots[1].name)
HP.Open("ranged")
CraftPilotPro.RecipeTeachers=function()
    return {{location={name="Ingenieurskunstlehrer",map=1429,x=.4,y=.6}}}
end
HP.Render()
local trainer=rowByTitle("Ingenieurskunstlehrer")
click(trainer and trainer.control,"Auf Karte zeigen")
assert(HunterPilotMap:IsVisible() and HunterPilotMap.spot.name=="Ingenieurskunstlehrer" and trainer:IsVisible())
for _,tab in ipairs({"pet","training","roles","ranged","settings"}) do HP.Open(tab);assert(HunterPilotWindow:IsShown()) end
HP.Toggle();assert(not HunterPilotWindow:IsShown() and not HunterPilotMap:IsShown())

HP.Open("pet")
click(rowByTitle("Trainingspunkte").control,"Fehlende Fähigkeiten")
assert(rowByTitle("Fehlende Fähigkeiten für Mithril") and rowByTitle("Dein Jäger kennt diese Ränge bereits"))
click(rowByTitle("Beißen · Rang 2").control,"Auswählen")
assert(rowByTitle("Trainingspunkte für die Auswahl").detail.text=="3 benötigt · 18 frei")
HP.db.training[17255]=nil
HP.Render()
local plan=HP.TrainingPlan(HP.pet,level)
local grouped
for _,beast in ipairs(plan.beasts) do
    local bite, howl
    for _,rank in ipairs(beast.ranks) do
        assert(rank.level<=HP.pet.level)
        assert(rank.key~="shellshield","A wolf cannot learn a turtle skill")
        bite=bite or rank.spell==17255
        howl=howl or rank.spell==24604
    end
    if bite and howl then grouped=beast end
end
assert(grouped,"A wolf that teaches two missing ranks should appear once")
local blocked=HP.TrainingPlan(HP.pet,1)
assert(#blocked.beasts==0 and #blocked.unavailable>0,"Do not suggest taming beasts above the hunter's level")
local trainingBeast=rowByTitle(grouped.spot.name.." zähmen")
assert(trainingBeast.detail.text:find("Beißen · Rang 2",1,true))
click(trainingBeast.control,"Auf Karte zeigen")
assert(HunterPilotMap:IsShown() and HunterPilotMap.spot.creatureID==grouped.spot.creatureID)
HunterPilotMap:Hide()
click(rowByTitle("Fehlende Fähigkeiten für Mithril").control,"Begleiter merken")
assert(HP.db.trainingPet.petNumber==101)
guid=nil
handler(nil,"UNIT_PET","player")
assert(rowByTitle("Fehlende Fähigkeiten für Mithril").detail.text:find("Gespeichertes Zauberbuch",1,true))

guid,stablePetNumber="Pet-Temp",102
C_SpellBook.GetSpellBookItemInfo=function(_,bank) assert(bank==1);return {spellID=17255} end
handler(nil,"UNIT_PET","player")
plan=HP.TrainingPlan(HP.pet,level)
assert(not plan.live and plan.pinned and #plan.practice>0 and plan.practice[1].spell==17255)
assert(rowByTitle("Beißen · Rang 2").detail.text=="Fähigkeit mit dem aktiven Lehrtier einsetzen")
handler(nil,"CRAFT_UPDATE")
plan=HP.TrainingPlan(HP.pet,level)
assert(#plan.practice==0 and #plan.known==1 and plan.known[1].spell==17255)

guid,stablePetNumber="Pet-Returned",101
handler(nil,"UNIT_PET","player")
plan=HP.TrainingPlan(HP.pet,level)
assert(plan.live and plan.pet.ranks.bite==2 and #plan.known==0)
click(rowByTitle("Fehlende Fähigkeiten für Mithril").control,"Plan freigeben")
assert(not HP.db.trainingPet)

level,petLevel=45,12
local enemyLevel=12
function UnitEffectiveLevel() return enemyLevel end
function UnitCanAttack(_,unit) return unit=="target" end
C_QuestLog={GetTrivialRange=function() return 10 end}
handler(nil,"PLAYER_LEVEL_UP")
HP.Open("catchup")
assert(rowByTitle("Mithril · 33 Stufen Rückstand"))
assert(rowByTitle("Gegner prüfen").detail.text:find("Für deinen Jäger grau",1,true))
enemyLevel=42
handler(nil,"PLAYER_TARGET_CHANGED")
assert(rowByTitle("Gegner prüfen").detail.text:find("Kandidat für EP",1,true))
click(rowByTitle("Farmplätze vergleichen").control,"EP-Messung neu starten")
stamp,xp=stamp+120,xp+100
handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(rowByTitle("Farmplätze vergleichen").values[1].value.text=="50 EP/Min.\nElwynn · 120 Sek.")
click(rowByTitle("Farmplätze vergleichen").control,"EP-Messung neu starten")
assert(rowByTitle("Farmplätze vergleichen").values[2].value.text=="50 EP/Min.\nElwynn · 120 Sek.")
assert(not HunterPilotHUD.eta:IsShown())

local care=HunterPilotHUD.care
assert(care.template:find("SecureActionButtonTemplate",1,true) and care:GetAttribute("type1")==nil)
assert(care:GetAttribute("macrotext2")=="/cast [@pet,exists,nodead] Tier heilen")
C_Container.GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end
C_Container.GetContainerItemID=function(_,slot)
    local id=slot==1 and 117 or 118
    if (carried[id] or 0)>0 then return id end
end
C_Item.GetItemNameByID=function(id) return ({[117]="Dörrfleisch",[118]="Testfutter",[2672]="Wildfleisch"})[id] end
carried[117]=5
C_PetInfo.CanPetEatItem=function(id) return id==117 or id==118 or id==2672 end
handler(nil,"BAG_UPDATE_DELAYED")
local cheap=HP.SelectPetFood({{id=117,ah=8},{id=118,ah=4}},nil,true)
assert(cheap.id==118)
local fallback,market=HP.SelectPetFood({{id=117,sell=4},{id=118,sell=8}},nil,true)
assert(fallback.id==117 and market=="sell")
assert(HP.SelectPetFood({{id=117,ah=1,low=true},{id=118,ah=9}},nil,true).id==118,"Food far below the pet's level is refused, however cheap it is")
assert(HP.SelectPetFood({{id=117,ah=1,low=true}},nil,true).id==117)
HP.Open("settings")
click(rowByTitle("Futter für die Mini-Anzeige").control,"Futter wählen")
assert(#HP.PetFoods()==1)
local foodRow=rowByTitle("Dörrfleisch")
foodRow.scripts.OnClick(foodRow,"RightButton")
assert(HP.db.protectedFood[117] and not care:GetAttribute("target-item1"))
foodRow=rowByTitle("Dörrfleisch")
foodRow.scripts.OnClick(foodRow,"RightButton")
assert(not HP.db.protectedFood[117] and care:GetAttribute("target-item1")=="item:117")
click(rowByTitle("Dörrfleisch").control,"Auswählen")
assert(HP.db.petFood==117 and not HP.db.autoPetFood and care:GetAttribute("type1")=="spell" and care:GetAttribute("spell1")==6991)
assert(care:GetAttribute("target-item1")=="item:117")
local loadSnippet=loadstring or load
local feedState=assert(loadSnippet("return function(self,newstate) "..care:GetAttribute("_onstate-feeding").." end"))()
feedState(care,"off")
assert(care:GetAttribute("target-item1")==nil and care:GetAttribute("type1")==nil and care:GetAttribute("type2")=="macro")
feedState(care,"ready")
combat=true
carried[117]=0
HP.Render()
assert(care:GetAttribute("target-item1")=="item:117","Refresh must leave protected attributes alone in combat")
combat=false
handler(nil,"PLAYER_REGEN_ENABLED")
assert(care:GetAttribute("type1")==nil and care:GetAttribute("target-item1")==nil)
assert(HP.NearestFoodVendor(HP.pet).name=="Toddrick")
LibQuestieDB={
    RequireContract=function(n) return n==1 end,
    ModeIndicator={GetStatus=function() return {mode="baked",expansion="Forever",contractVersion=4} end},
    Support={Get=function() return {private={areaIdToUiMapId="[12] = 1429"}} end},
    Item={Get=function(id) if id==2672 then return {30} end end},
    Npc={Get=function(_,key) if key=="spawns" then return {[12]={{41,60}}} end;return "Fundortprobe" end},
}
assert(HP.NearbyFoodDrop(HP.pet).name=="Fundortprobe")
click(HunterPilotHUD.food,"Futter finden")
local vendorRow=rowByTitle("Nächster bekannter Futterhändler")
assert(vendorRow and vendorRow.detail.text:find("Toddrick",1,true))
click(vendorRow.control,"Wegpunkt setzen")
assert(point[1]==1429 and point[2]==.442)
LibQuestieDB=nil

local wishSpot=HP.BeastSpots({833},level)[1]
assert(HP.ShowMap(wishSpot,wishSpot.name))
click(HunterPilotMap.wish,"Als Wunschbegleiter merken")
assert(HP.db.wishPet.creatureID==833 and rowByTitle(wishSpot.name))
assert(rowByTitle("Zähmfähigkeiten").detail.text:find("Beißen · Rang 2",1,true))
assert(HunterPilotHUD.wish.text=="Karte")
stableCreatureID=833
HP.Refresh()
click(rowByTitle("Schon gezähmt?").control,"Begleiter zuordnen")
assert(HP.db.wishPet.petNumber==stablePetNumber and HunterPilotHUD.wish.text=="EP")
assert(rowByTitle("Zur Jägerstufe aufholen"))
guid,stablePetNumber="Pet-Other",104
handler(nil,"UNIT_PET","player")
assert(rowByTitle("Rufe deinen Wunschbegleiter, um weiterzumachen."))

CraftPilotPro.RecipesMaking=function(_,id,key,skill)
    assert(id==8068 and key=="engineering" and skill==75)
    return {{key=key,id=3930,recipe={yield=200,mats={[2840]=2,[4364]=1}}}}
end
Auctionator.API.v1.GetAuctionPriceByItemID=function(_,id) return ({[2840]=425,[4364]=150})[id] end
local perShot,priceAge=HP.AmmoMaterialPrice({id=8068,crafting={skill=75,spell=3930}})
assert(perShot==5 and priceAge==2)
do
    local oldGUID,oldName=UnitGUID,UnitName
    local beforeFamily=petFamily
    function UnitGUID(unit) if unit=="target" then return "Creature-0-1-2-3-772-ABC" end;return oldGUID(unit) end
    function UnitName(unit) if unit=="target" then return "Schlingendorntigerin" end;return oldName(unit) end
    petFamily="Katze"
    C_SpellBook.GetSpellBookItemInfo=function() return {spellID=17255} end
    handler(nil,"UNIT_SPELLCAST_SENT","player","Schlingendorntigerin","cast-1",1515)
    handler(nil,"UNIT_SPELLCAST_INTERRUPTED","player","cast-1",1515)
    assert(not HP.db.observedTames[772])
    handler(nil,"UNIT_SPELLCAST_SENT","player","Schlingendorntigerin","cast-2",1515)
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","cast-2",1515)
    assert(not HP.db.observedTames[772],"The cast alone does not confirm the tame")
    guid,stableCreatureID="Pet-New-Tame",772
    handler(nil,"UNIT_PET","player")
    local learned=HP.WildRanks(772)
    assert(learned and learned[1].spell==17255 and learned[1].observed)
    local tamed=HP.WildRanks(11738)
    assert(tamed and tamed[1].key=="web" and tamed[1].rank==4 and not tamed[1].observed)
    UnitGUID,UnitName,petFamily=oldGUID,oldName,beforeFamily
end
do
    function GetNumTotemSlots() return 3 end
    local ids={1312637,123,1293527}
    local active={true,true,true}
    local left={17,30,15}
    function GetTotemInfo(i) return active[i],nil,stamp-i,18,nil,1,ids[i] end
    function GetTotemTimeLeft(i) return left[i] end
    local hawks=HP.ActiveHawks(stamp)
    assert(#hawks==2 and hawks[1].remaining==15 and hawks[2].remaining==17 and hawks[1].duration==18)
    local hud,line=HunterPilotHUD,HunterPilotHawkHUD
    local beforeRange,beforeStamp=HP.CombatRange,stamp
    HP.CombatRange=function() return "shot",20 end
    HP.Open("settings")
    assert(line.anchor[2]==hud.combat and not HP.db.hawksDetached)
    assert(line.bars[1]:IsVisible() and line.bars[2]:IsVisible())
    assert(line.bars[1].anchor[5]==line.bars[2].anchor[5] and line.bars[2].anchor[4]>line.bars[1].width)
    assert(line.bars[1].value==15 and line.bars[1].range[2]==18 and line.bars[1].time.text=="15 Sek.")
    assert(line.bars[2].value==17 and line.bars[2].time.text=="17 Sek.")
    stamp=stamp+.1
    for _,frame in ipairs(frames) do
        if frame:IsVisible() and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,.1) end
    end
    assert(line.bars[1].value<15 and line.bars[1].value>14,"The bar moves between client samples")

    HP.db.combatHUD=false
    HP.Render()
    assert(line.anchor[2]==hud.ammo and line:IsVisible(),"Dock below ammo when the shot timer is hidden")

    click(rowByTitle("Falken-Balken angedockt").control,"Lösen")
    assert(HP.db.hawksDetached and not HP.db.lockHawkHUD and line.anchor[2]==UIParent)
    line.scripts.OnDragStart(line)
    assert(line.moving and line.mouseEnabled)
    line:SetPoint("TOP",UIParent,"TOP",26,-121)
    line.scripts.OnDragStop(line)
    assert(HP.db.hawkPosition[3]==26 and HP.db.hawkPosition[4]==-121)
    click(rowByTitle("Falken-Balken hier ziehen").control,"Fixieren")
    line.scripts.OnDragStart(line)
    assert(HP.db.lockHawkHUD and not line.moving)
    HP.db.hud,HP.db.showAdvisories=false,false
    HP.Render()
    assert(not hud:IsShown() and line:IsVisible(),"Detached timers run independently of both other HUDs")
    active[3]=false
    HP.Render()
    assert(line.bars[1]:IsVisible() and line.bars[1].time.text=="17 Sek." and not line.bars[2]:IsShown())
    assert(line.bars[1].label.text=="Falke 2","The surviving hawk keeps its number")
    left[1]=0
    HP.Render()
    assert(not line:IsVisible(),"An expired slot disappears even before the client clears the slot")
    click(rowByTitle("Falken-Balken frei platziert").control,"Andocken")
    HP.db.hud,HP.db.showAdvisories,HP.db.combatHUD=true,true,true
    left[1]=2
    HP.Render()
    assert(line.anchor[2]==hud.combat and line:IsVisible() and line.bars[1].barColor[1]>line.bars[1].barColor[2])
    local toggle=rowByTitle("[x] Falken-Balken einblenden")
    toggle.scripts.OnClick(toggle)
    assert(not HP.db.hawkTimers and not line:IsVisible())
    HP.CombatRange,stamp=beforeRange,beforeStamp
    GetNumTotemSlots,GetTotemInfo,GetTotemTimeLeft=nil,nil,nil
end
do
    local originalTime=stamp
    stamp=2000
    HP.ResetHawks()
    HP.db.hawkTimers=true
    local slots={}
    function GetNumTotemSlots() return 1 end
    function GetTotemInfo(i)
        local slot=slots[i]
        if not slot then return nil end
        return slot.active,slot.name,slot.started,18,nil,1,slot.id
    end
    function GetTotemTimeLeft(i)
        local slot=slots[i]
        return slot and slot.ends-stamp
    end
    local line=HunterPilotHawkHUD
    handler(nil,"UNIT_SPELLCAST_FAILED","player","hawk-failed",1293241)
    assert(#HP.ActiveHawks(stamp)==0)
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","hawk-1",1293525)
    assert(line.bars[1]:IsVisible() and line.bars[1].label.text=="Falke 1" and line.bars[1].time.text=="ca. 18 Sek.")
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","hawk-1",1293525)
    assert(#HP.ActiveHawks(stamp)==1,"The same cast event must not add another hawk")
    stamp=2002
    handler(nil,"PLAYER_REGEN_ENABLED")
    assert(line.bars[1]:IsVisible() and line.bars[1].time.text=="ca. 16 Sek.","Leaving combat keeps the first timer")

    stamp=2006
    slots[3]={active=true,name="Falke",started=stamp,ends=stamp+18,id=654321}
    handler(nil,"PLAYER_TOTEM_UPDATE",3)
    handler(nil,"UNIT_SPELLCAST_SUCCEEDED","player","hawk-2",1293525)
    assert(line.bars[1].label.text=="Falke 1" and line.bars[1].time.text=="ca. 12 Sek.")
    assert(line.bars[2].label.text=="Falke 2" and line.bars[2].time.text=="18 Sek.")
    assert(#HP.ActiveHawks(stamp)==2,"A native slot update before the cast event must not duplicate a hawk")
    slots[4]={active=true,started=2000,ends=2018,id=1312637}
    handler(nil,"PLAYER_TOTEM_UPDATE",4)
    assert(line.bars[1].label.text=="Falke 1" and line.bars[1].time.text=="12 Sek.","Late native data confirms the existing bar")
    slots[4].active=false
    handler(nil,"PLAYER_TOTEM_UPDATE",4)
    assert(line.bars[1].label.text=="Falke 2" and not line.bars[2]:IsShown())
    stamp=2007
    handler(nil,"PLAYER_LEAVE_COMBAT")
    assert(line.bars[1]:IsVisible() and line.bars[1].time.text=="17 Sek.")
    stamp=2024
    HP.RefreshHawkHUD()
    assert(not line:IsShown(),"The remaining hawk disappears at its actual expiry")
    GetNumTotemSlots,GetTotemInfo,GetTotemTimeLeft=nil,nil,nil
    HP.ResetHawks()
    stamp=originalTime
end
CraftPilotPro.PlanExternalProduct=function(_,source,id,count,key,spell)
    return source=="HunterPilot" and id==274388 and count==1200 and key=="engineering" and spell==1293850
end
assert(HP.PlanAmmoProduct(274388)==true)

do
    local results=HP.JournalFind({query="Klaue 6",family="Crab"},1435,60)
    assert(#results>0 and results[1].here and results[1].matchSpell==16832,"Search matches localized ranks and favors the current zone")
    assert(#HP.JournalFind({query="Klaue 6",zone=true},1429,60)==0,"Zone filter applies to ability search")
    assert(#HP.JournalFind({query="Klaue 6",level=true},1435,10)==0,"Level filter excludes untameable levels")
    assert(#HP.JournalFind({query="Beißen 2"},1429,60)>0)
    assert(HP.Reference.wildlife[772].taming=="disputed","An empty tame report must not erase a conflicting rank report")
    assert(HP.JournalAttackSpeed(HP.Reference.wildlife[772])==1.3)
    assert(#HP.TamingRanks(5985)>0,"The refreshed reference adds rank data for Snickerfang Hyena")

    C_StableInfo.IsAtStableMaster=function() return true end
    C_StableInfo.GetStabledPetList=function()
        return {{name="Stallprobe",familyName="Cat",petNumber=87,level=55},
            {name="Unbekannt",familyName="Cat",petNumber=88,level=55}}
    end
    C_StableInfo.GetNumStablePets=function() return 2 end
    HP.db.journalSpellbooks[87]={name="Stallprobe",family="Cat",level=55,ranks={claw=5}}
    handler(nil,"PET_STABLE_SHOW")
    local _,pets=HP.JournalPets(HP.pet)
    local profiles={}
    for _,pet in ipairs(pets) do profiles[pet.petNumber or 0]=pet end
    local claw
    for _,rank in ipairs(HP.TamingRanks(922)) do if rank.key=="claw" then claw=rank;break end end
    assert(claw and HP.WildRankFit(claw,profiles[87])=="lower")
    assert(HP.WildRankFit(claw,profiles[88])=="unknown","An unrecorded stable spellbook must not be treated as empty")
    C_StableInfo.GetStabledPetList=function() return {} end
    handler(nil,"PET_STABLE_UPDATE")
    assert(HP.db.journalStable[87],"Partial stable data cannot overwrite the last complete visit")

    HP.OpenJournal(922,"Klaue 6")
    local journal=HunterPilotJournal
    assert(journal:IsVisible() and journal.selection==922 and journal.model.modelCreature==922)
    local mapButton,goalButton
    local showsStableUpgrade=false
    for _,line in ipairs(journal.detailRows) do
        if line.body.text and line.body.text:find("Stallprobe",1,true) then showsStableUpgrade=true end
        if line.action:IsShown() and line.action.text=="Karte" then mapButton=line.action end
        if line.action:IsShown() and line.action.text=="Ziel" and line.title.text:find("Klaue",1,true) then goalButton=line.action end
    end
    assert(showsStableUpgrade,"The journal renders matching stable pets on the rank card")
    click(assert(mapButton),"Karte")
    assert(HunterPilotMap:IsVisible() and HunterPilotMap.spot.creatureID==922)
    local choices={}
    local oldMenu=MenuUtil
    MenuUtil={CreateContextMenu=function(owner,generate)
        assert(owner==goalButton)
        generate(owner,{CreateButton=function(_,name,action) choices[name]=action end})
    end}
    click(goalButton,"Ziel")
    assert(choices.Stallprobe and choices.Unbekannt)
    choices.Stallprobe()
    assert(HP.db.petGoal.pet.petNumber==87 and HP.db.petGoal.spell==16832
        and not journal:IsShown() and HunterPilotHUD.trainingGoal:IsVisible())
    HP.db.petGoal,MenuUtil=nil,oldMenu
    HP.OpenJournal(922,"Klaue 6")
    journal.search:SetText("Klaue 99")
    journal.search.scripts.OnTextChanged(journal.search)
    assert(journal.selection==nil and journal.empty:IsShown(),"Changing the query clears the old selection")
    HP.Open("pet")
    assert(not journal:IsShown() and rowByTitle("Trainingspunkte"),"The original companion page still opens")
end

do
    local originalAuras,originalExists,originalCombat=C_UnitAuras,UnitExists,InCombatLockdown
    local originalPlayerSpell=IsPlayerSpell
    local locked=false
    local buffs={{spellId=5118,name="Aspect of the Cheetah"}}
    local debuffs={
        {spellId=1978,sourceUnit="player",expirationTime=stamp+9},
        {spellId=1130,sourceUnit="party1",expirationTime=stamp+19},
        {spellId=3034,sourceUnit="player",auraInstanceID=17},
    }
    local nativeTimer={}
    C_UnitAuras={
        GetUnitAuras=function(unit,filter)
            if unit=="player" and filter=="HELPFUL" then return buffs end
            if unit=="target" and filter=="HARMFUL|PLAYER" then return debuffs end
            return {}
        end,
        GetAuraDuration=function(_,instance) if instance==17 then return nativeTimer end end,
    }
    IsPlayerSpell=function(id) return id==13165 end
    UnitExists=function(unit) return unit=="target" or originalExists(unit) end
    InCombatLockdown=function() return locked end
    HP.db.aspectWarnings,HP.db.targetEffects=true,true
    handler(nil,"UNIT_AURA","player")
    assert(not HP.AspectAdvisory(),"Cheetah is not a warning out of combat")
    locked=true
    assert(HP.AspectAdvisory()==5118,"Cheetah in combat raises an aspect warning")
    handler(nil,"PLAYER_REGEN_DISABLED")
    local banner=HunterPilotAspectBanner
    assert(banner:IsVisible() and banner.text.text=="Aspekt des Geparden aktiv" and not banner.mouseEnabled)
    local expires=banner.expires
    handler(nil,"UNIT_AURA","player")
    assert(banner.expires==expires,"Repeated aura updates must not extend the banner")
    buffs={{spellId=13165,name="Aspect of the Hawk"}}
    handler(nil,"UNIT_AURA","player")
    assert(not banner:IsVisible(),"Fixing the aspect dismisses the banner immediately")
    buffs={{spellId=13159,name="Aspect of the Pack"}}
    handler(nil,"UNIT_AURA","player")
    assert(banner:IsVisible() and banner.text.text=="Aspekt des Rudels aktiv")
    handler(nil,"UNIT_AURA","target")
    local spell,seconds=HP.TargetAdvisory(1978,stamp)
    assert(spell==1978 and seconds==9)
    assert(not HP.TargetAdvisory(1130,stamp),"Ignore another player's mark")
    local _,_,duration=HP.TargetAdvisory(3034,stamp)
    assert(duration==nativeTimer)
    assert(not HP.TargetAdvisory(1978,stamp+10),"Do not display expired effects")
    debuffs={}
    handler(nil,"PLAYER_TARGET_CHANGED")
    assert(not HP.TargetAdvisory(1978,stamp) and not HP.TargetAdvisory(3034,stamp),"Discard timers from the old target")
    locked,buffs=false,{}
    handler(nil,"UNIT_AURA","player")
    local _,label=HP.AspectAdvisory()
    assert(label=="No hunter aspect active","A known aspect is missing from a readable player aura list")
    locked=true
    handler(nil,"PLAYER_REGEN_DISABLED")
    assert(banner:IsVisible() and banner.text.text=="Kein Jägeraspekt aktiv")
    handler(nil,"UNIT_AURA","player")
    assert(banner:IsVisible(),"A readable refresh preserves a confirmed missing aspect")
    local previousStamp=stamp
    stamp=stamp+3.1
    banner.scripts.OnUpdate(banner)
    assert(not banner:IsVisible())
    HP.RefreshAspectBanner()
    assert(not banner:IsVisible(),"An expired warning must stay dismissed for the fight")
    stamp=previousStamp
    locked=false
    handler(nil,"PLAYER_REGEN_ENABLED")
    HP.db.aspectWarnings=false
    handler(nil,"UNIT_AURA","player")
    assert(not HP.AspectAdvisory())
    C_UnitAuras,UnitExists,InCombatLockdown=originalAuras,originalExists,originalCombat
    IsPlayerSpell=originalPlayerSpell
end

do
    local originalCapture,originalLearn=HP.CaptureTrainingPet,ERR_LEARN_SPELL_S
    local originalKnown,originalLevel=HP.db.training[16832],level
    local main={name="Fell",petNumber=777,guid="Pet-Main",family="Cat",level=45,ranks={claw=5},points=20}
    local donor={name="Lehrtier",petNumber=778,guid="Pet-Donor",family="Cat",level=38,ranks={claw=6}}
    local noPoints={name="Fell",petNumber=777,guid="Pet-Main",family="Cat",level=45,ranks={claw=5},points=0}
    HP.CaptureTrainingPet=function(pet) return pet end
    HP.db.training[16832]=nil
    ERR_LEARN_SPELL_S="Ihr habt eine neue Fähigkeit erlernt: %s."
    level=60
    local function expect(step,pet)
        local target,rank,actual,spot=HP.PetGoalStep(pet)
        assert(target.pet.name=="Fell" and rank.spell==16832 and actual==step,
            "Expected "..step..", got "..tostring(actual))
        return spot
    end
    assert(HP.SavePetGoal(main,16832,922))
    expect("stable",main)
    expect("verifyStable",nil)
    HP.db.journalStable[777]={name="Fell"}
    assert(expect("tame",nil).creatureID==922)
    expect("practice",donor)
    assert(not HP.ReadGoalLearnMessage("Ihr habt eine neue Fähigkeit erlernt: Klaue."))
    assert(not HP.ReadGoalLearnMessage("Ihr habt eine neue Fähigkeit erlernt: Klaue (Rang 5)."))
    handler(nil,"CHAT_MSG_SYSTEM","Ihr habt eine neue Fähigkeit erlernt: |cff71d5ff|Hspell:16832|h[Klaue (Rang 6)]|h|r.")
    expect("return",donor)
    expect("points",noPoints)
    expect("teach",main)
    main.ranks.claw=6
    expect("done",main)
    expect("done",nil)
    HP.db.petGoal,HP.db.journalStable[777]=nil,nil
    HP.db.training[16832],level=originalKnown,originalLevel
    HP.CaptureTrainingPet,ERR_LEARN_SPELL_S=originalCapture,originalLearn
    HP.Render()
end

do
    local originalBuild,originalMode,originalMap=GetBuildInfo,IsInInstance,C_Map.GetBestMapForUnit
    local originalLog=HP.db.xpJournal
    local map,build=1429,"70450"
    GetBuildInfo=function() return "1.60.1",build end
    IsInInstance=function() return false end
    C_Map.GetBestMapForUnit=function() return map end
    HP.db.xpJournal={}
    local pet={guid="Pet-XP",name="Fell",ownerLevel=28,level=26,xp=0,goal=2000}
    local function record(petLevel,gain)
        pet.level,pet.xp=petLevel,0
        assert(HP.StartXPRun(pet,0))
        pet.xp=gain
        HP.SampleXPRun(pet,60)
        assert(HP.SaveXPRun(60).total==gain)
    end
    record(26,500)
    local beast={level=26}
    assert(not HP.XPBeforeTame(beast,28).low,"One run cannot predict a level")
    record(26,1000)
    local forecast=HP.XPBeforeTame(beast,28)
    assert(forecast.low==2 and forecast.high==4 and not forecast.totalLow)
    record(27,1000)
    record(27,1000)
    forecast=HP.XPBeforeTame(beast,28)
    assert(forecast.totalLow==4 and forecast.totalHigh==6)
    local mixed=HP.XPBeforeTame({level=27,minLevel=26},28)
    assert(mixed.minGap==1 and mixed.maxGap==2 and mixed.totalLow==2 and mixed.totalHigh==6)
    build="70451"
    assert(not HP.XPBeforeTame(beast,28).low,"Runs from a different build cannot drive a forecast")
    pet.level,pet.xp=26,0
    assert(HP.StartXPRun(pet,0))
    pet.xp=100
    HP.SampleXPRun(pet,15)
    map,pet.xp=1435,500
    HP.SampleXPRun(pet,20)
    assert(not HP.XPRun() and HP.db.xpJournal[1].total==100 and HP.db.xpJournal[1].map==1429)
    HP.db.xpJournal=originalLog
    GetBuildInfo,IsInInstance,C_Map.GetBestMapForUnit=originalBuild,originalMode,originalMap
end

do
    local previousKnows,previousExists=IsPlayerSpell,UnitExists
    local loneWolf=false
    UnitExists=function() return false end
    IsPlayerSpell=function(id) return id==883 or (id==415370 and loneWolf) end
    assert(HP.PetAvailability()=="missing")
    loneWolf=true
    assert(not HP.PetAvailability(),"Lone Wolf does not need a missing pet warning")
    IsPlayerSpell,UnitExists=previousKnows,previousExists
end

do
    -- attack speed: reference, trait fallback, own sightings and "fastest first"
    local speed,source=HP.AttackSpeed(118)
    assert(speed==1.5 and (source=="tamed" or source=="wild"),"Prowler attacks every 1.5 s")
    local saved=HP.Reference.attackSpeed[118]
    HP.Reference.attackSpeed[118]=nil
    speed,source=HP.AttackSpeed(118)
    assert(speed==1.5 and source=="trait","Faster Attack 3 is 1.5 s")
    HP.Reference.attackSpeed[118]=saved
    assert(HP.AttackSpeedText(1.5,"own")=="1.5 s · selbst gemessen")
    local previous={UnitGUID,UnitAttackSpeed,UnitAffectingCombat,UnitPlayerControlled,UnitIsDeadOrGhost,InCombatLockdown}
    UnitGUID=function() return "Creature-0-1-2-3-43-ABC" end
    UnitAttackSpeed=function() return 1.6 end
    UnitAffectingCombat,UnitPlayerControlled,UnitIsDeadOrGhost,InCombatLockdown=
        function() return false end,function() return false end,function() return false end,function() return false end
    HP.db.attackSpeeds[43]=nil
    HP.RecordAttackSpeed("target")
    assert(HP.db.attackSpeeds[43]==nil,"One sighting is not enough")
    stamp=stamp+6
    HP.RecordAttackSpeed("target")
    assert(HP.db.attackSpeeds[43]==1.6,"A second sighting confirms the speed")
    assert(select(2,HP.AttackSpeed(43))=="own")
    UnitAttackSpeed=function() return 1.85 end
    stamp=stamp+6;HP.RecordAttackSpeed("target");stamp=stamp+6;HP.RecordAttackSpeed("target")
    assert(HP.db.attackSpeeds[43]==1.6,"A slowed or hasted beast is ignored")
    UnitGUID,UnitAttackSpeed,UnitAffectingCombat,UnitPlayerControlled,UnitIsDeadOrGhost,InCombatLockdown=unpackValues(previous)
    HP.db.attackSpeeds[43]=nil
    local results=HP.JournalFind({query="",fast=true},nil,60)
    assert(results[1].speed<=results[#results].speed and results[1].speed<2,"Fastest beasts come first")
    assert(wildTooltip(118):find("Angriffstempo |cff8ce0a61.5 s|r",1,true),"The tooltip names the attack speed")
end

do
    local bar=_G.HunterPilotTracking
    assert(bar,"The tracking bar exists")
    local saved={IsPlayerSpell,UnitExists,UnitCreatureType,C_Minimap,InCombatLockdown,UnitIsDeadOrGhost}
    local known={[1494]=true,[19883]=true,[19884]=true}
    local active,combat=1494,false
    IsPlayerSpell=function(id) return known[id]==true end
    UnitExists=function(unit) return unit=="target" end
    UnitIsDeadOrGhost=function() return false end
    UnitCreatureType=function() return "Humanoid",7 end
    InCombatLockdown=function() return combat end
    C_Minimap={GetNumTrackingTypes=function() return 2 end,GetTrackingInfo=function(index)
        local spell=index==1 and 1494 or 19883
        return {spellID=spell,active=spell==active}
    end}
    HP.db.trackingBar=true
    HP.CreateTrackingBar()
    HP.InvalidateTracking()
    local shownButtons,secure={},0
    for _,frame in ipairs(frames) do
        if frame.parent==bar and frame.template and frame.template:find("SecureActionButtonTemplate",1,true) then
            secure=secure+1
            if frame.shown then shownButtons[#shownButtons+1]=frame end
            assert(frame.attributes.type=="spell" and frame.attributes.spell,"Each symbol casts its tracking")
        end
    end
    assert(secure==11 and #shownButtons==3,"Only known tracking is shown")
    assert(bar.shown,"The bar is shown")
    assert(bar.target.text=="Humanoid","The target type is named")
    assert(bar.state.text:find("^> "),"The matching tracking is suggested")
    active=19883
    HP.RefreshTrackingBar()
    assert(bar.state.text=="Aufspüren passt","A matching tracking is confirmed")
    UnitCreatureType=function() return "Mechanisch",9 end
    HP.RefreshTrackingBar()
    assert(bar.state.text=="Kein Aufspüren für dieses Ziel","No tracking for mechanical targets")
    combat=true
    known[19880]=true
    HP.db.trackingBar=false
    HP.RefreshTrackingBar()
    assert(bar.shown,"The secure bar is not hidden in combat")
    combat=false
    HP.RefreshTrackingBar()
    assert(not bar.shown,"It hides after combat")
    HP.db.trackingBar=true
    HP.InvalidateTracking()
    local count=0
    for _,frame in ipairs(frames) do
        if frame.parent==bar and frame.template and frame.template:find("Secure",1,true) and frame.shown then count=count+1 end
    end
    assert(count==4,"Newly learned tracking appears after combat")
    known[2383]=true
    HP.db.trackingGathering=false
    HP.InvalidateTracking()
    count=0
    for _,frame in ipairs(frames) do
        if frame.parent==bar and frame.template and frame.template:find("Secure",1,true) and frame.shown then count=count+1 end
    end
    assert(count==4,"Herb search can be switched off")
    HP.db.trackingGathering=true
    HP.InvalidateTracking()
    count=0
    for _,frame in ipairs(frames) do
        if frame.parent==bar and frame.template and frame.template:find("Secure",1,true) and frame.shown then count=count+1 end
    end
    assert(count==5,"Herbalists get their herb search")
    assert(not bar.detached and bar.anchor[2]==HunterPilotHUD,"The bar docks under the HUD")
    HP.db.trackingDetached,HP.db.lockTracking,HP.db.trackingScale=true,false,1.5
    HP.InvalidateTracking()
    assert(bar.detached and bar.unlocked and bar.scale==1.5,"Detached, unlocked and scaled")
    assert(bar.grip.shown,"The corner grip scales an unlocked bar")
    do
        local grip=bar.grip
        local previousCursor,previousScale=GetCursorPosition,UIParent.GetEffectiveScale
        bar.GetLeft,bar.GetTop=function() return 200 end,function() return 400 end
        bar.GetWidth,bar.GetHeight=function() return 150 end,function() return 52 end
        UIParent.GetEffectiveScale=function() return 1 end
        GetCursorPosition=function() return 200*1.5+150*2,400*1.5-52*1.4 end
        grip.scripts.OnMouseDown(grip,"LeftButton")
        grip.scripts.OnUpdate(grip,.02)
        assert(bar.scale==2,"The dragged corner follows the mouse")
        assert(bar.anchor[1]=="TOPLEFT" and bar.anchor[2]==UIParent and bar.anchor[3]=="BOTTOMLEFT"
            and bar.anchor[4]==150 and bar.anchor[5]==300,"The top left corner stays put")
        grip.scripts.OnMouseUp(grip,"LeftButton")
        assert(HP.db.trackingScale==2 and HP.db.trackingPosition[1]=="TOPLEFT" and HP.db.trackingPosition[3]==150)
        bar.GetLeft,bar.GetTop,bar.GetWidth,bar.GetHeight=nil,nil,nil,nil
        GetCursorPosition,UIParent.GetEffectiveScale=previousCursor,previousScale
        HP.db.trackingScale=1.5
        HP.InvalidateTracking()
    end
    HP.db.lockTracking=true
    HP.RefreshTrackingBar()
    assert(not bar.grip.shown,"A locked bar has no grip")
    HP.db.trackingDetached,HP.db.lockTracking,HP.db.trackingScale=false,false,nil
    do
        local before={UnitAffectingCombat,UnitCanAttack,UnitGUID}
        UnitAffectingCombat=function(unit) return unit=="player" end
        UnitCanAttack=function() return true end
        UnitGUID=function() return "Creature-0-1-2-3-100-A" end
        UnitCreatureType=function() return "Humanoid",7 end
        active=1494
        HP.db.trackingWarning=true
        HP.CheckTrackingWarning()
        assert(not _G.HunterPilotTrackingWarning,"Without Improved Tracking there is no warning")
        assert(bar.shown,"The bar stays without the talent")
        UnitGUID=function() return "Creature-0-1-2-3-100-T" end
        known[24293]=true
        HP.CheckTrackingWarning()
        local warning=_G.HunterPilotTrackingWarning
        assert(warning and warning.shown and warning.text.text:find("^Falsches Aufspüren!"),"Wrong tracking warns")
        assert(warning.text.textColor[1]==1 and warning.text.textColor[3]<.5,"Red by default")
        HP.db.trackingWarningColor="blue"
        HP.ShowTrackingWarning(19883)
        assert(warning.text.textColor[3]==1 and warning.text.textColor[1]<.5,"The colour can be changed")
        HP.db.trackingWarningColor=nil
        warning:Hide()
        HP.CheckTrackingWarning()
        assert(not warning.shown,"Only once per target")
        UnitGUID=function() return "Creature-0-1-2-3-100-B" end
        HP.CheckTrackingWarning()
        assert(warning.shown,"A new target warns again")
        active=19883
        HP.CheckTrackingWarning()
        assert(not warning.shown,"Switching to the right tracking ends the warning")
        stamp=stamp+10
        UnitAffectingCombat,UnitCanAttack,UnitGUID=unpackValues(before)
    end
    IsPlayerSpell,UnitExists,UnitCreatureType,C_Minimap,InCombatLockdown,UnitIsDeadOrGhost=unpackValues(saved)
end

do
    local bar=assert(_G.HunterPilotPetBar,"The pet bar exists")
    local savedInfo,savedCombat=GetPetActionInfo,InCombatLockdown
    local combat=false
    InCombatLockdown=function() return combat end
    GetPetActionInfo=function(slot)
        if slot==1 then return "PET_ACTION_ATTACK","PET_ATTACK_TEXTURE",true,false,false,false end
        if slot==4 then return "Klaue",132140,false,false,true,true,16827 end
        if slot==5 then return "Knurren",132270,false,false,true,false,2649 end
        if slot==10 then return "PET_MODE_DEFENSIVE","PET_DEFENSIVE_TEXTURE",true,true,false,false end
    end
    PET_ATTACK_TEXTURE,PET_DEFENSIVE_TEXTURE="attack-icon","defensive-icon"
    HP.db.petBar=true
    HP.InvalidatePetBar()
    local attack,claw,growl,stance=HunterPilotPetBarButton1,HunterPilotPetBarButton4,HunterPilotPetBarButton5,HunterPilotPetBarButton10
    assert(attack.attributes.type1=="pet" and attack.attributes.action==1,"Left click uses the pet action")
    assert(claw.attributes.type2=="macro" and claw.attributes.macrotext2=="/petautocasttoggle Klaue","Right click toggles autocast")
    assert(attack.attributes.type2==nil,"Attack has no autocast")
    assert(claw.autocast.shown and not growl.autocast.shown,"Autocast is marked")
    assert(bar.attributes["state-visibility"],"Shown with the pet by a state driver")
    assert(not bar.detached and bar.anchor[2]==HunterPilotHUD and bar.anchor[3]=="TOP","Docked above the HUD")
    combat=true
    GetPetActionInfo=function(slot) if slot==4 then return "Biss",132278,false,false,true,false end end
    HP.InvalidatePetBar()
    assert(claw.attributes.macrotext2=="/petautocasttoggle Klaue","No secure changes in combat")
    combat=false
    HP.RefreshPetBar()
    assert(claw.attributes.macrotext2=="/petautocasttoggle Biss","After combat the new ability is set")
    do
        local savedBook,savedEnum,savedSpell=C_SpellBook,Enum,C_Spell
        Enum=setmetatable({SpellBookSpellBank={Pet=1},SpellBookItemType={Spell=1,PetAction=3}},{__index=savedEnum})
        C_SpellBook={HasPetSpells=function() return 5,"PET" end,GetSpellBookItemInfo=function(index,bank)
            assert(bank==1)
            return ({{itemType=3,name="Angreifen",actionID=2},{itemType=1,name="Biss",spellID=17253,iconID=1},
                {itemType=1,name="Spurt",spellID=23099,iconID=2},{itemType=1,name="Großer Ausdauer",spellID=4195,isPassive=true},
                {itemType=3,name="Ducken",actionID=1742,iconID=3}})[index]
        end}
        C_Spell=setmetatable({GetSpellAutoCast=function(spell) return spell==23099,false end,
            GetSpellName=function(spell) return ({[1742]="Ducken",[23099]="Spurt",[17253]="Biss"})[spell] end},{__index=savedSpell})
        GetPetActionInfo=function(slot) if slot==4 then return "Biss",132278,false,false,true,false,17253 end end
        HP.InvalidatePetBar()
        local extra=HunterPilotPetBarExtra1
        assert(extra.shown and extra.attributes.type1=="spell" and extra.attributes.spell1=="Spurt","Spurt gets its own button")
        assert(extra.attributes.macrotext2=="/petautocasttoggle Spurt","Autocast for Spurt")
        assert(HunterPilotPetBarExtra2.shown and HunterPilotPetBarExtra2.attributes.spell1=="Ducken"
            and not HunterPilotPetBarExtra3.shown,"Cower listed as a pet action gets a button, Attack does not")
        assert(bar.width>10*26+9*3+10,"The bar grows for extra buttons")
        C_SpellBook,Enum,C_Spell=savedBook,savedEnum,savedSpell
    end
    HP.db.petBarDetached,HP.db.lockPetBar=true,false
    HP.RefreshPetBar()
    assert(bar.detached and bar.unlocked and bar.grip.shown,"Detached, it moves and scales")
    HP.db.petBarDetached=false
    HP.RefreshPetBar()
    GetPetActionInfo,InCombatLockdown=savedInfo,savedCombat
end

do
    local skin,button=HP.Skin,HunterPilotPetBarButton1
    assert(skin.Mode()=="blizzard","Without Masque or ElvUI the bars copy Blizzard's buttons")
    assert(button.normal and button.checked and button.glow,"Blizzard frame, checked and glow art")
    skin.State(button,"active")
    assert(button.checked.shown and not button.glow.shown,"The active stance looks checked")
    skin.State(button,"wanted",.5)
    assert(button.glow.shown and not button.checked.shown,"The wanted tracking glows")
    skin.State(button,nil)
    assert(not button.checked.shown and not button.glow.shown and not button.autocast.shown,"Plain state clears all marks")
    HP.db.barStyle="compact"
    assert(skin.NeedsReload(),"Another look asks for a reload")
    HP.db.barStyle="auto"
    assert(not skin.NeedsReload(),"Automatic still finds Blizzard")
    local savedStub=LibStub
    LibStub=function(name) if name=="Masque" then return {} end end
    assert(skin.Detect()=="masque" and skin.NeedsReload(),"Masque is found once it is installed")
    LibStub=savedStub
    assert(HunterPilotHUD.hpPanel=="panel" and HunterPilotCombatHUD.hpPanel=="inner" and not HunterPilotHawkHUD.hpPanel,"HUD follows the look, combat bar and hawks sit inside it")
    HP.db.barGap=10
    HP.InvalidatePetBar()
    assert(HunterPilotPetBarButton2.anchor[4]==5+30+10,"The button spacing can be changed")
    HP.db.barGap=nil
    HP.InvalidatePetBar()
    assert(HunterPilotPetBarButton2.anchor[4]==5+30+4,"Default spacing suits the look")
    HP.db.barStyle="nonsense"
    assert(skin.Setting()=="auto","Unknown settings fall back to automatic")
    HP.db.barStyle=nil
end

do
    -- the Blizzard layout: tabs below the window, page buttons in the header, settings behind the gear
    local function visibleButton(text)
        for _,f in ipairs(frames) do
            if f.text==text and f:IsVisible() and f.scripts.OnClick then return f end
        end
    end
    HP.db.layout="wow"
    HP.Open("pet")
    local window=HunterPilotWindow
    assert(window.width==626,"The new layout drops the side list")
    local titleDrag
    for _,f in ipairs(frames) do if f.scripts.OnDragStart and f.parent and f.parent.parent==window and f.anchor and f.anchor[5]==22 then titleDrag=f end end
    assert(titleDrag,"The title bar above the window moves it")
    assert(HunterPilotAreaTab1 and HunterPilotAreaTab4 and HunterPilotAreaTab1.text=="Begleiter","Four tabs below the window")
    assert(visibleButton("Übersicht") and visibleButton("Aufholguide"),"The pet tab lists its pages")
    assert(visibleButton("Übersicht").red,"Header buttons use Blizzard's red buttons")
    HunterPilotAreaTab3.scripts.OnClick(HunterPilotAreaTab3)
    assert(visibleButton("Nächste Ränge") and visibleButton("Lernplan"),"Skills shows its views as header buttons")
    assert(visibleButton("Fehlt noch").redPressed and visibleButton("Familien"),"The tab starts with what is missing")
    visibleButton("Nächste Ränge").scripts.OnClick(visibleButton("Nächste Ränge"))
    assert(visibleButton("Lernhilfe") and visibleButton("Zauberbuch"),"Help and spellbook stay as switches")
    visibleButton("Lernplan").scripts.OnClick(visibleButton("Lernplan"))
    assert(not visibleButton("Lernhilfe"),"The plan has no help switch")
    HunterPilotAreaTab1.scripts.OnClick(HunterPilotAreaTab1)
    HunterPilotAreaTab3.scripts.OnClick(HunterPilotAreaTab3)
    assert(visibleButton("Lernplan").redPressed,"A tab remembers its last page")
    SlashCmdList.HUNTERPILOT("fernkampf")
    assert(visibleButton("Munition") and visibleButton("Munition").redPressed,"/hpilot fernkampf opens the ammo page")
    SlashCmdList.HUNTERPILOT("herstellen")
    assert(visibleButton("Herstellen & Köcher").redPressed,"Crafting has its own page")
    SlashCmdList.HUNTERPILOT("ziel")
    local goalButton
    for _,f in ipairs(frames) do if f.text=="Ziel" and f.red and f:IsVisible() then goalButton=f end end
    assert(goalButton and goalButton.redPressed,"/hpilot ziel opens the goal page")
    SlashCmdList.HUNTERPILOT("lernplan")
    assert(visibleButton("Lernplan").redPressed,"/hpilot lernplan opens the plan")
    local printed
    local savedPrint=print
    print=function(text) printed=text end
    SlashCmdList.HUNTERPILOT("quatsch")
    print=savedPrint
    assert(printed and printed:find("/hpilot",1,true),"Unknown words list the commands")
    HP.Open("settings")
    assert(visibleButton("Allgemein") and visibleButton("HUD & Leisten"),"Settings are split into parts")
    assert(not rowByTitle("Warnen ab dieser Schusszahl"),"Only one part at a time")
    visibleButton("HUD & Leisten").scripts.OnClick(visibleButton("HUD & Leisten"))
    assert(rowByTitle("Warnen ab dieser Schusszahl"),"The HUD part has the ammo settings")
    visibleButton("Hinweise").scripts.OnClick(visibleButton("Hinweise"))
    for _,f in ipairs(frames) do
        if f.template=="InputBoxTemplate" then assert(not f:IsVisible(),"Ammo boxes leave with their part") end
    end
    visibleButton("Allgemein").scripts.OnClick(visibleButton("Allgemein"))
    local layout=assert(rowByTitle("Fensterlayout"),"The layout can be switched")
    layout.control.scripts.OnClick(layout.control)
    assert(HP.db.layout=="cockpit" and window.width==796 and window.height==640,"The cockpit is the next layout")
    assert(not HunterPilotAreaTab1:IsVisible() and visibleButton("Allgemein").redPressed,"Keys on the case instead of tabs")
    local fresh=HP.db.hud
    for _,page in ipairs({"pet","journal","wish","catchup","training","learn","roles","ranged","gear","sets","talents","trainer","quests","enemies","balance","settings"}) do HP.Open(page) end
    local lever,key
    for _,f in ipairs(frames) do
        if rawget(f,"lamp") and rawget(f,"art") and f:IsVisible() then lever=f end
        if rawget(f,"area")=="skills" and rawget(f,"light") then key=f end
    end
    lever.scripts.OnClick(lever)
    assert(HP.db.hud==not fresh,"The switch turns the hunter info off and on")
    lever.scripts.OnClick(lever)
    assert(HP.db.hud==(fresh and true or false))
    key.scripts.OnClick(key)
    assert(visibleButton("Fehlt noch") and key.lit,"A key opens its area and lights up")
    SlashCmdList.HUNTERPILOT("cockpit")
    assert(HP.db.layout=="wow" and window.width==626 and HunterPilotAreaTab1:IsVisible(),"/hpilot cockpit switches there and back")
    SlashCmdList.HUNTERPILOT("cockpit")
    -- whole pixels: 1440 lines at a UI scale that makes a unit 1.2 pixels
    local size,scale=GetPhysicalScreenSize,rawget(UIParent,"GetEffectiveScale")
    GetPhysicalScreenSize=function() return 3440,1440 end
    UIParent.GetEffectiveScale=function() return .64 end
    for value=1,60 do
        local near,below=HP.Cockpit.Pixel(value)*1.2,HP.Cockpit.Pixel(value+.3,true)*1.2
        assert(math.abs(near-math.floor(near+.5))<.0001 and math.abs(near-value*1.2)<=.5001,"The nearest pixel")
        assert(math.abs(below-math.floor(below+.5))<.0001 and below<=(value+.3)*1.2+.011,"Never beyond the end of the page")
    end
    HP.Open("learn");HP.Open("pet")
    GetPhysicalScreenSize,UIParent.GetEffectiveScale=size,scale
    -- the cockpit is what a new hunter gets; whoever comes from an older version is told once how to go back
    HP.db.layout,HP.db.oldLayout=nil,nil
    HP.db.cockpitHint="window"
    HP.Open("pet")
    assert(HP.CockpitLayout() and window.width==796,"The cockpit is the standard window")
    local function noteKey(words)
        for _,f in ipairs(frames) do
            local label=rawget(f,"words")
            if type(label)=="table" and label.text==words and f:IsVisible() then return f end
        end
    end
    local old=assert(noteKey("ALTES FENSTER"),"The note offers the old window")
    old.scripts.OnClick(old)
    assert(HP.db.layout=="wow" and window.width==626 and HP.db.cockpitHint==false and not old:IsVisible(),"One key back to the old window")
    HP.db.layout,HP.db.cockpitHint=nil,"window"
    HP.Open("pet")
    local stay=assert(noteKey("COCKPIT BEHALTEN"),"And the cockpit")
    stay.scripts.OnClick(stay)
    HP.Open("pet")
    assert(HP.CockpitLayout() and HP.db.cockpitHint==false and not stay:IsVisible(),"The note comes once")
    HP.db.cockpitHint="window"
    HP.Open("journal")
    assert(stay:IsVisible())
    window:Hide()
    HP.Open("journal")
    assert(HP.db.cockpitHint==false and not stay:IsVisible(),"Closing the window counts as read")
    -- the buttons of the journal lose the look of the cockpit again
    local cleared,seen={},0
    for _,f in ipairs(frames) do
        if rawget(f,"red") and HP.InWindow(f) and f:IsVisible() then
            seen=seen+1
            f.SetBackdropColor=function(self,_,_,_,alpha) cleared[self]=alpha==0 end
            cleared[f]=true
        end
    end
    HP.db.layout="classic"
    HP.Open("journal")
    for f,clear in pairs(cleared) do
        assert(not clear or not f:IsVisible(),"Cockpit left on "..tostring(f.text))
        f.SetBackdropColor=nil
    end
    assert(seen>5)
    SlashCmdList.HUNTERPILOT("cockpit")
    assert(HP.CockpitLayout())
    SlashCmdList.HUNTERPILOT("cockpit")
    assert(HP.db.layout=="classic","Classic players return to their classic window")
    HP.db.layout="cockpit"
    HP.Open("settings")
    layout=assert(rowByTitle("Fensterlayout"))
    layout.control.scripts.OnClick(layout.control)
    assert(HP.db.layout=="classic" and window.width==780,"Back to the classic window")
    assert(not visibleButton("Übersicht") and not HunterPilotAreaTab1:IsVisible(),"Classic hides tabs and header buttons")
    HP.db.layout="classic"
    HP.Open("pet")
end

-- gear page: the best gear from simulated fights, the tree is your own choice
do
    local function visibleButton(text)
        for _,f in ipairs(frames) do
            if f.text==text and f:IsVisible() and f.scripts.OnClick then return f end
        end
    end
    local data=HP.Gear
    for _,faction in ipairs({"Horde","Alliance"}) do
        for _,spec in ipairs(HP.GearSpecs) do
            for _,phase in ipairs({"pre","raid"}) do
                local lists=data[faction][spec][phase]
                assert(type(lists.lead)=="number")
                for _,key in ipairs({1,2,3,5,6,7,8,9,10,11,13,15,16,17,18,19}) do
                    local last,free=math.huge,0
                    for _,entry in ipairs(lists[key] or {}) do
                        assert(entry[2]<=last and data.items[entry[1]],"Sorted, with a name and a source")
                        last=entry[2]
                        if not data.gates[entry[1]] then free=free+1 end
                    end
                    assert(free>=((key==11 or key==13) and 2 or 1),faction.." "..spec.." "..phase.." slot "..key)
                end
            end
        end
    end
    local realWorn,realFaction,realProfessions,realInfo,realTip=GetInventoryItemID,UnitFactionGroup,GetProfessions,GetProfessionInfo,C_TooltipInfo
    local worn,skills={},{}
    GetInventoryItemID=function(_,slot) return worn[slot] end
    UnitFactionGroup=function() return "Horde" end
    GetProfessions=function() return skills[1] and 1 end
    GetProfessionInfo=function(i) return "Ingenieurskunst",nil,skills[i][2],300,0,0,skills[i][1] end
    C_TooltipInfo=nil
    HP.Gear={date="x",items={},areas={},gates={[71]={"wear",202,225}},Horde={}}
    for _,spec in ipairs(HP.GearSpecs) do
        local list={lead=-2.1,[1]={{71,.6},{73,0},{74,-1.3}},[11]={{81,0},{82,0},{83,-.5}},[16]={{91,0}},[17]={{92,0}},[18]={{93,0}},[19]={{94,0}}}
        HP.Gear.Horde[spec]={pre=list,raid=list}
    end
    HP.db.layout="classic"
    SlashCmdList.HUNTERPILOT("bis")
    assert(HunterPilotGearSheet:IsVisible() and HunterPilotGear1_1.item==73,"Nothing for a profession you do not have")
    assert(rowByTitle("Talentbaum · Tierherrschaft"),"The classic window switches the tree in the page")
    local tree=rowByTitle("Talentbaum · Tierherrschaft")
    tree.control.scripts.OnClick(tree.control)
    assert(HP.GearSpec()=="Marksmanship")
    skills={{202,300}}
    HP.Render()
    assert(HunterPilotGear1_1.item==71 and HP.GearLoss("Survival","pre",1,2)=="-0,6 %","Goggles for an engineer")
    worn={[11]=82,[12]=81,[18]=93,[16]=91}
    HP.Render()
    assert(HunterPilotGear11_1.note.text:find("angelegt") and HunterPilotGear18_1.note.text:find("angelegt"),"Rings in any order, ranged weapon")
    assert(HP.GearProgress("Survival","pre")==3,"One of two weapons does not count yet")
    worn[17]=92
    assert(HP.GearProgress("Survival","pre")==4)
    HunterPilotGear16_1.scripts.OnClick(HunterPilotGear16_1)
    assert(rowByTitle("Waffenwahl"),"Two one-handers against a two-hander")
    HP.db.layout="wow"
    HP.Render()
    assert(visibleButton("Überleben"),"The trees are the pages of the tab")
    visibleButton("Überleben").scripts.OnClick(visibleButton("Überleben"))
    assert(HP.db.gearSpec=="Survival")
    HP.Open("pet")
    assert(not HunterPilotGearSheet:IsVisible(),"The sheet stays on its page")
    for _,name in ipairs({"Gear","Window"}) do
        local source=assert(io.open("HunterPilot/"..name..".lua")):read("*a")
        if name=="Window" then source=source:match("local function gearPage.-\nend") end
        for key in source:gmatch('[^%w]L%("(.-[^\\])"%)') do assert(HP.L(key)~=key or HP.Strings[key],"German for: "..key) end
    end
    local sheet=HP.ShowGearSheet
    HP.ShowGearSheet=nil
    HP.Open("gear")
    assert(rowByTitle("WoW einmal neu starten"),"New files need a restart")
    HP.ShowGearSheet=sheet
    HP.Gear,GetInventoryItemID,UnitFactionGroup,GetProfessions,GetProfessionInfo,C_TooltipInfo=data,realWorn,realFaction,realProfessions,realInfo,realTip
    HP.db.layout="classic"
    HP.Open("pet")
end

do
    local rares=HP.JournalFind({rare=true})
    assert(#rares>=60,"Rare beasts come with the data")
    for _,entry in ipairs(rares) do assert(entry.beast.class,"Only rare beasts with the rare filter") end
    local wolves=HP.JournalFind({rare=true,family="Wolf"})
    assert(#wolves>0 and #wolves<#rares,"Rare and family filters combine")
end

do
    local function specs(text)
        local list={}
        for spec in text:gmatch("%%[%d%.]*%a") do list[#list+1]=spec end
        table.sort(list)
        return table.concat(list," ")
    end
    local german=HP.Strings
    assert(HP.L("Pet")=="Begleiter" and HP.L("Not in any table")=="Not in any table")
    for key,text in pairs(german) do assert(specs(key)==specs(text),"German format for "..key) end
    for _,locale in ipairs({"esES","esMX"}) do
        GetLocale=function() return locale end
        local es,de={},{}
        assert(loadfile("HunterPilot/Locales/esES.lua"))("HunterPilot",es)
        assert(loadfile("HunterPilot/Locales/deDE.lua"))("HunterPilot",de)
        assert(not de.Strings and es.Strings and es.Strings.Pet=="Mascota","Spanish table for "..locale)
        for key in pairs(german) do
            local text=assert(es.Strings[key],"Spanish text for "..key)
            assert(specs(key)==specs(text),"Spanish format for "..key)
        end
    end
    GetLocale=function() return "deDE" end
end

-- Names of the Spanish client for families, the aspect that stays known, gear bound to its maker
do
    assert(HP.FamilyName("Felino")=="Cat" and HP.FamilyName("Ave rapaz")=="Bird of Prey" and HP.FamilyName("Katze")=="Cat")
    assert(HP.RoleStrength("Jabalí","tank"),"A boar is a boar in Spanish, too")
    for _,ammo in ipairs(HP.Reference.ammo) do
        assert(ammo.name~="Explosive Arrow","Nobody can get this one")
        for _,id in ipairs(ammo.ids) do assert(id~=17758,"An amulet is no ammunition") end
    end
end

-- using the game's world map from an addon taints it: no file of ours may touch it
do
    local files = 0
    for entry in io.lines("HunterPilot/HunterPilot.toc") do
        local file = entry:match("^([^#%s].-%.lua)%s*$")
        if file then
            file = "HunterPilot/" .. file:gsub("\\", "/")
            files = files + 1
            for line in io.lines(file) do
                local code = line:gsub("%-%-.*", "")
                assert(not (code:find("WorldMapFrame", 1, true) or code:find("ToggleWorldMap", 1, true)
                    or code:find("OpenWorldMap", 1, true)), file .. " uses the world map: " .. line)
            end
        end
    end
    assert(files > 5, "files read from the TOC")
end
do
    -- the way to the next loyalty rank is counted per pet
    COMBATLOG_XPGAIN_FIRSTPERSON="%1$s stirbt, Ihr bekommt %2$d Erfahrung."
    COMBATLOG_XPGAIN_EXHAUSTION1="%1$s stirbt, Ihr bekommt %2$d Erfahrung. (%3$s Erf. %4$s Bonus)"
    assert(HP.KillXP("Wolf stirbt, Ihr bekommt 90 Erfahrung.")==90)
    assert(HP.KillXP("Wolf stirbt, Ihr bekommt 90 Erfahrung. (+45 Erf. Erholt Bonus)")==45)
    assert(HP.KillXP("Wolf stirbt, Ihr bekommt 90 Erfahrung. (+45 Erf. Erholt Bonus, +9 Gruppen-Bonus)")==45)
    assert(HP.KillXP("Wolf stirbt, Ihr bekommt 90 Erfahrung. (+9 Gruppen-Bonus)")==90)
    assert(not HP.KillXP("Ihr bekommt 500 Erfahrung.") and not HP.KillXP(nil))
    local name,exists,maxXP,oldGUID=C_PetInfo.GetPetLoyalty,UnitExists,UnitXPMax,guid
    local oldLevel,oldXP,oldGoal,oldRate,oldNumber=petLevel,xp,goal,loyaltyRate,stablePetNumber
    local current="(Treuestufe 2) Widerspenstig"
    C_PetInfo.GetPetLoyalty=function() return current end
    UnitExists=function(unit) return unit=="pet" end
    UnitXPMax=function() return 8800 end
    guid,stablePetNumber,petLevel,xp,goal,loyaltyRate="Pet-treu",777,12,0,1000,1
    HP.session=nil
    HP.Refresh();stamp=stamp+3;HP.Refresh()
    local saved=HP.db.loyalty[777]
    assert(saved.rank==2 and saved.seconds==0 and not saved.whole)
    stamp=stamp+600;xp=110;HP.Refresh()
    assert(saved.seconds==600 and saved.xp==110)
    HP.Open("pet")
    local text=rowByTitle("Weg zu Treuestufe 3").detail.text
    assert(text:find("10 von 30 Min.",1,true) and text:find("110 von 440",1,true) and text:find("nicht gesehen",1,true),text)
    assert(HP.LoyaltyProgress(HP.pet).share==.25)
    HunterPilotHUD.loyalty.scripts.OnEnter(HunterPilotHUD.loyalty)
    level=60;HP.Refresh()
    text=rowByTitle("Weg zu Treuestufe 3").detail.text
    assert(not text:find("Erfahrung:",1,true) and text:find("10 von 30",1,true),text)
    level=25;HP.Refresh()
    -- losing loyalty or a dismissed pet stops the clock
    loyaltyRate=-1;HP.Refresh();stamp=stamp+100;HP.Refresh()
    assert(saved.seconds==600 and rowByTitle("Weg zu Treuestufe 3").detail.text:find("verliert",1,true))
    loyaltyRate=1;HP.Refresh()
    UnitExists=function() return false end
    HP.Refresh();stamp=stamp+500
    UnitExists=function(unit) return unit=="pet" end
    guid="Pet-treu-neu";HP.Refresh()
    assert(saved.seconds==600 and HP.db.loyalty[777]==saved,"the count goes on after a new summon")
    -- a pet at the hunter's level counts the kills
    petLevel=level;HP.Refresh()
    handler(nil,"CHAT_MSG_COMBAT_XP_GAIN","Wolf stirbt, Ihr bekommt 90 Erfahrung.")
    assert(saved.xp==200)
    -- a rank only counts once it stays
    current="(Treuestufe 3) Gehorsam";HP.Refresh();stamp=stamp+1
    current="(Treuestufe 2) Widerspenstig";HP.Refresh();stamp=stamp+5;HP.Refresh()
    assert(saved.rank==2)
    current="(Treuestufe 3) Gehorsam";HP.Refresh();stamp=stamp+3;HP.Refresh()
    assert(saved.rank==3 and saved.whole and saved.seconds==0 and not saved.steps[2],"half a rank is no measurement")
    stamp=stamp+2700;HP.Refresh()
    for _=1,5 do handler(nil,"CHAT_MSG_COMBAT_XP_GAIN","Wolf stirbt, Ihr bekommt 90 Erfahrung.") end
    HP.Refresh()
    assert(rowByTitle("Weg zu Treuestufe 4").detail.text:find("Beides erreicht",1,true))
    current="(Treuestufe 4) Verlässlich";HP.Refresh();stamp=stamp+3;HP.Refresh()
    assert(saved.steps[3].xp==450 and math.floor(saved.steps[3].seconds/60)==45)
    assert(rowByTitle("Weg zu Treuestufe 5").detail.text:find("Gemessen: Stufe 3 auf 4 in 45 Min. mit 450 EP",1,true))
    -- idle time counts even when the pet is dismissed before anything else happens
    stamp=stamp+60;UnitExists=function() return false end;HP.Refresh()
    assert(saved.seconds==60)
    -- away from the stable: the list is old or empty, the pet keeps its record
    UnitExists=function(unit) return unit=="pet" end
    local list=C_StableInfo.GetActivePetList
    C_StableInfo.GetActivePetList=function() return {{name="Mithril",familyName=petFamily,level=3,petNumber=777}} end
    assert(HP.PetSnapshot().petNumber==777,"an old level does not hide the only pet of that name")
    C_StableInfo.GetActivePetList=function() return {} end
    HP.db.loyalty={[777]=saved}
    guid="Pet-treu-draussen";HP.Refresh();stamp=stamp+60;HP.Refresh()
    assert(saved.seconds==120 and HP.db.loyalty[777]==saved)
    -- a pet the stable never named gets its number later
    local all=HP.db.loyalty
    HP.db.loyalty={};guid="Pet-neu";HP.Refresh();stamp=stamp+3;HP.Refresh();stamp=stamp+30;HP.Refresh()
    local fresh=HP.db.loyalty["Mithril|"..petFamily]
    assert(fresh.seconds==30)
    C_StableInfo.GetActivePetList=list;stablePetNumber=778;HP.Refresh()
    assert(HP.db.loyalty[778]==fresh and not HP.db.loyalty["Mithril|"..petFamily])
    -- a lost rank is no measurement
    HP.db.loyalty=all;guid="Pet-treu-zurueck";stablePetNumber=777;HP.Refresh()
    current="(Treuestufe 3) Gehorsam";HP.Refresh();stamp=stamp+3;HP.Refresh()
    assert(saved.rank==3 and not saved.whole)
    C_PetInfo.GetPetLoyalty,UnitExists,UnitXPMax,guid=name,exists,maxXP,oldGUID
    petLevel,xp,goal,loyaltyRate,stablePetNumber=oldLevel,oldXP,oldGoal,oldRate,oldNumber
    HP.session=nil;HP.Refresh()
end
do
    -- training points: the next steps, the table and a pet in debt
    local points,oldLevel,name=C_PetInfo.GetPetTrainingPoints,petLevel,C_PetInfo.GetPetLoyalty
    C_PetInfo.GetPetLoyalty=function() return "(Treuestufe 2) Widerspenstig" end
    petLevel=20
    C_PetInfo.GetPetTrainingPoints=function() return 20,25 end
    local exists=UnitExists
    UnitExists=function(unit) return unit=="pet" end
    HP.Refresh();HP.Open("pet")
    local text=rowByTitle("Trainingspunkte").detail.text
    assert(text:find("0 frei / 20",1,true) and text:find("5 Punkte im Minus",1,true),text)
    assert(text:find("Begleiterstufe 21: +1",1,true) and text:find("Treuestufe 3: +20",1,true),text)
    local cells=rowByTitle("Trainingspunkte nach Stufe und Treue").values
    assert(cells[1].label.text=="Loyalität" and cells[2].label.text=="St. 20" and cells[3].label.text=="St. 21" and cells[7].label.text=="St. 60")
    assert(cells[2].value.text=="0\n|cff8ad1b320|r\n40\n60\n80\n100" and cells[7].value.text:match("%d+$")=="300")
    assert(#HP.TrainingLevels(60)==1 and HP.TrainingLevels(59)[2]==60 and not HP.TrainingLevels(59)[3])
    petLevel=60;HP.Refresh()
    text=rowByTitle("Trainingspunkte").detail.text
    assert(not text:find("Treuestufe 3",1,true),"no forecast when the total does not fit the rule")
    cells=rowByTitle("Trainingspunkte nach Stufe und Treue").values
    assert(cells[2].value:IsShown() and not cells[3].value:IsShown(),"columns of an earlier table are gone")
    petLevel,C_PetInfo.GetPetTrainingPoints,C_PetInfo.GetPetLoyalty=oldLevel,points,name
    UnitExists=exists
    HP.Refresh()
end
assert(loadfile("tests/paths.lua"))(HP)
assert(loadfile("tests/skills.lua"))(HP,handler,frames)
print("PASS: TOC, HUD, pet goals, XP journal, stable snapshots, maps and hunter alerts")
