-- Simulated client. Load the real TOC and exercise the public entry points.
local frames, methods = {}, {}
local function noop() end
local metatable={__index=function(_,key)
    return methods[key] or (key:match("^[A-Z]") and noop or nil)
end}
function CreateFrame(_,name,parent)
    local frame=setmetatable({parent=parent,scripts={},shown=true},metatable)
    frames[#frames+1]=frame
    if name then _G[name]=frame end
    return frame
end
function methods:CreateFontString() return CreateFrame(nil,nil,self) end
methods.CreateTexture=methods.CreateFontString
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:SetText(text) self.text=text end
function methods:SetShown(on) self.shown=on end
function methods:IsShown() return self.shown end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:GetStringHeight() return 14 end
function methods:SetValue(value) self.value=value end

tinsert=table.insert
UIParent=CreateFrame("Frame")
Minimap=CreateFrame("Frame")
SlashCmdList,UISpecialFrames={},{}
function GetLocale() return "deDE" end
local hunter=false
function UnitClass() return hunter and "Jäger" or "Krieger",hunter and "HUNTER" or "WARRIOR" end
local xp, goal, petLevel, level, guid, stamp=100,500,12,25,"Pet-1",100
function GetTime() return stamp end
function time() return 1795270000 end
function UnitName(unit) return unit=="pet" and "Mithril" or "Händlerprobe" end
function UnitCreatureFamily() return "Wolf" end
function UnitExists(unit) return unit=="pet" and guid~=nil end
function UnitLevel(unit) return unit=="pet" and petLevel or level end
function UnitGUID() return guid end
function GetPetExperience() return xp,goal end
function UnitFactionGroup() return "Alliance" end
C_PetInfo={
    GetPetLoyalty=function() return "Verlässlich" end,
    GetPetTrainingPoints=function() return 30,12 end,
    GetPetHappiness=function() return 3,125,1 end,
}
C_StableInfo={GetActivePetList=function()
    return {{name="Mithril",familyName="Wolf",level=petLevel,loyaltyLevel=4}}
end}
Enum={SpellBookSpellBank={Pet=1}}
C_SpellBook={
    HasPetSpells=function() return 1 end,
    GetSpellBookItemName=function() return "Beißen","Rang 1" end,
    GetSpellBookItemInfo=function(_,bank) assert(bank==1);return {spellID=17253} end,
}
C_Spell={GetSpellName=function(id)
    if id==5149 then return "Tierausbildung" end
    if id==17253 or id==17255 then return "Beißen" end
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
assert(not HunterPilotWindow,"Only hunters get the UI")
hunter=true
handler(nil,"PLAYER_LOGIN")
assert(HunterPilotWindow and HunterPilotHUD:IsShown() and HunterPilotMinimap:IsShown())
assert(HP.pet.rank==4 and HP.pet.points==18 and HP.pet.mood==3)

xp=175;stamp=160
handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(HP.session.last==75 and HP.session.total==75 and HP.XPRate(HP.session,160)==4500)
assert(HunterPilotHUD.bar.value==175)
xp,goal,petLevel=15,700,13
handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(HP.session.last==340 and HP.session.total==415,"Count the tail of the old level once")
xp=nil;handler(nil,"UNIT_PET_EXPERIENCE","pet")
xp=180;handler(nil,"UNIT_PET_EXPERIENCE","pet")
assert(HP.session.total==415,"Gaps must not manufacture a gain")
guid="Pet-2";handler(nil,"UNIT_PET","player")
assert(HP.session.total==0 and HP.session.last==nil)
guid=nil;handler(nil,"UNIT_PET","player")
assert(not HP.pet and not HP.session and not HunterPilotHUD:IsShown())
guid="Pet-2";handler(nil,"UNIT_PET","player")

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
assert(byID[17256].state==5)
local spots=HP.TeachingSpots(byID[17255],level)
assert(#spots>0 and spots[1].eligible and spots[1].here)
assert(HP.Waypoint(spots[1],spots[1].name) and point[1]==1429)

local setup=HP.RangedSetup()
assert(setup.kind=="arrow" and setup.owned.id==3030 and setup.next.id==11285)
assert(setup.bag.id==5439 and setup.ownedBag.id==11362,"Arrow pouch cannot be the best quiver")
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
Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) return id==3033 and 2 or 3 end}}}
setup=HP.RangedSetup()
assert(setup.refill.id==3033 and setup.refill.priceSource.name=="Auctionator-Scan")
ammo=3033;Auctionator=nil
assert(HP.RangedSetup().refill.id==3033,"A cheaper downgrade is not selected for refills")

local skill, learned, combat, linked, opened=50,false,false,false,nil
function InCombatLockdown() return combat end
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
CraftPilotPro={db={},LearnTarget=function() return {kind="trainer",location={map=1429,x=.4,y=.6}} end,
    GoLearn=function(_,key,id) handedOff={key,id};return true end}
assert(HP.GoLearnAmmo(8068) and handedOff[1]=="engineering" and handedOff[2]==3930)
CraftPilotPro.LearnTarget=function() return {kind="ah",item=16051} end
assert(HP.AmmoLearningTarget(15997).kind=="ah")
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
for _,tab in ipairs({"pet","training","roles","ranged","settings"}) do HP.Open(tab);assert(HunterPilotWindow:IsShown()) end
HP.Toggle();assert(not HunterPilotWindow:IsShown())
print("PASS: TOC, pet XP and roles, taming waypoints, ammo and scan prices, profession checks, recipe actions and UI")
