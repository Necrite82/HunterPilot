local _, HP = ...
local L, fmt, num = HP.L, string.format, HP.DisplayNumber
local W, H, SIDE = 780, 535, 158
local palette = {
    window={.082,.094,.114}, side={.071,.082,.102}, panel={.102,.122,.153},
    raised={.137,.165,.200}, border={.188,.216,.255}, gold={.937,.816,.541},
    muted={.663,.678,.714}, green={.553,.847,.667}, red={.96,.45,.42},
}
local white = "Interface\\Buttons\\WHITE8X8"
local icon = "Interface\\AddOns\\HunterPilot\\Media\\HunterPilot"
local backdrop = {bgFile=white,edgeFile=white,edgeSize=1}
local pages = {{"pet","Pet"},{"journal","Beast journal"},{"wish","My dream pet"},{"catchup","Catch-up guide"},{"training","Skills"},{"learn","Learning list"},{"roles","Pet recommendations"},
    {"ranged","Ranged"},{"gear","Best gear"},{"sets","Tier sets"},
    {"talents","Skill path"},{"trainer","Trainer"},{"quests","Class quests"},{"enemies","Enemies"},{"balance","Fight report"},{"settings","Settings"}}
local newPages = {talents=true,trainer=true,quests=true,enemies=true,balance=true,sets=true,learn=true}
local U = {views={},rows={},nav={},ammoInputs={}}

-- the cockpit: only frames of the window itself, the bars and the HUD keep their look
local function onScreen(object)
    if not U.cockpit then return false end
    if object.inWindow==nil then object.inWindow=HP.InWindow(object) end
    return object.inWindow
end

local function tint(object, color)
    if onScreen(object) then
        local C=HP.Cockpit.C
        color=color==palette.gold and C.text or color==palette.muted and C.soft or color==palette.green and C.green
            or color==palette.red and C.red or color
    end
    object:SetTextColor(color[1],color[2],color[3])
end

-- the dark blue-grey turned into a warm brown, for Blizzard's frame
function HP.Warm(color)
    if color[3]>color[1] then return {color[3],color[2],color[1]} end
    return color
end

local function shade(frame, color)
    if frame.hpPanel then HP.Skin.PaintPanel(frame,color);return end
    if onScreen(frame) then
        local C,raised=HP.Cockpit.C,color==palette.raised
        if raised then frame:SetBackdropColor(C.cyan[1],C.cyan[2],C.cyan[3],.1) else frame:SetBackdropColor(C.glass[1],C.glass[2],C.glass[3],.6) end
        -- a line of a list has no box, only a rule below it
        frame:SetBackdropBorderColor(C.line[1],C.line[2],C.line[3],frame.listRow and 0 or 1)
        return
    end
    local border=palette.border
    local alpha=1
    if U.wow then
        if frame.inWindow==nil then frame.inWindow=HP.InWindow(frame) end
        if frame.inWindow then color,border,alpha=HP.Warm(color),HP.Warm(border),.88 end
    end
    frame:SetBackdropColor(color[1],color[2],color[3],alpha)
    frame:SetBackdropBorderColor(border[1],border[2],border[3],1)
end

local function surface(kind,parent,name)
    local frame=CreateFrame(kind,name,parent,"BackdropTemplate")
    frame:SetBackdrop(backdrop)
    shade(frame,palette.panel)
    return frame
end

local function font(parent, template, x, y, width)
    local label=parent:CreateFontString(nil,"OVERLAY",template)
    label:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    if onScreen(label) then HP.Cockpit.Dress(label) end
    return label
end

local function strongLabel(parent,width,size)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"OUTLINE")
    label:SetWidth(width)
    label:SetWordWrap(false)
    label:SetJustifyH("CENTER")
    return label
end

local function button(parent, width, height, text, action)
    local btn=surface("Button",parent)
    btn:SetSize(width,height)
    local label=btn:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    label:SetAllPoints()
    btn:SetFontString(label)
    btn:SetText(text)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetScript("OnClick",action)
    btn:SetScript("OnEnter",function(self) if not self.red then shade(self,palette.raised) end end)
    btn:SetScript("OnLeave",function(self) if not self.red then shade(self,self.restingColor or palette.panel) end end)
    U.buttons=U.buttons or {}
    U.buttons[#U.buttons+1]=btn
    if onScreen(btn) then HP.Cockpit.Dress(label,true) end
    if U.wow and HP.InWindow(btn) then HP.RedButton(btn,true) end
    return btn
end

-- Blizzard's red panel button, drawn in three parts so it stretches to any width.
local RED="Interface\\Buttons\\UI-Panel-Button-"
local RED_PARTS={{0,.09375},{.09375,.53125},{.53125,.625}}

function HP.InWindow(frame)
    local parent=frame
    while parent do
        if parent==U.window then return true end
        parent=parent.GetParent and parent:GetParent() or nil
    end
    return false
end

function HP.RedButton(btn,on,pressed)
    if on and onScreen(btn) then
        for _,part in ipairs(btn.redParts or {}) do part:Hide() end
        if btn.redGlow then btn.redGlow:Hide() end
        btn.red,btn.redPressed=true,pressed or nil
        HP.Cockpit.Button(btn,pressed and "open")
        return
    end
    if not on then btn.red=nil end
    if on and not btn.redParts then
        local parts={}
        for i=1,3 do parts[i]=btn:CreateTexture(nil,"BACKGROUND",nil,1) end
        parts[1]:SetPoint("TOPLEFT",btn,"TOPLEFT");parts[1]:SetPoint("BOTTOMLEFT",btn,"BOTTOMLEFT");parts[1]:SetWidth(12)
        parts[3]:SetPoint("TOPRIGHT",btn,"TOPRIGHT");parts[3]:SetPoint("BOTTOMRIGHT",btn,"BOTTOMRIGHT");parts[3]:SetWidth(12)
        parts[2]:SetPoint("TOPLEFT",parts[1],"TOPRIGHT");parts[2]:SetPoint("BOTTOMRIGHT",parts[3],"BOTTOMLEFT")
        btn.redParts=parts
        local glow=btn:CreateTexture(nil,"HIGHLIGHT")
        glow:SetAllPoints(btn)
        glow:SetTexture(RED.."Highlight")
        glow:SetTexCoord(0,.625,0,.6875)
        glow:SetBlendMode("ADD")
        btn.redGlow=glow
    end
    if not btn.redParts then
        shade(btn,btn.restingColor or palette.panel)
        return
    end
    btn.red=on or nil
    btn.redPressed=pressed or nil
    local file=RED..(pressed and "Down" or "Up")
    for i,part in ipairs(btn.redParts) do
        part:SetTexture(file)
        part:SetTexCoord(RED_PARTS[i][1],RED_PARTS[i][2],0,.6875)
        part:SetShown(on and true or false)
    end
    btn.redGlow:SetShown(on and true or false)
    if on then
        btn:SetBackdropColor(0,0,0,0)
        btn:SetBackdropBorderColor(0,0,0,0)
    else
        shade(btn,btn.restingColor or palette.panel)
    end
end

local function highlight(btn, active)
    btn.restingColor=active and palette.raised or palette.panel
    if btn.red and onScreen(btn) then HP.Cockpit.Button(btn,active and "chosen");return end
    if btn.red then
        HP.RedButton(btn,true,false)
        if active then btn:GetFontString():SetTextColor(1,1,1) else tint(btn:GetFontString(),palette.gold) end
        return
    end
    shade(btn,btn.restingColor)
    tint(btn:GetFontString(),active and palette.gold or palette.muted)
end

-- a page button in the header: pressed when its page is open
local function segment(btn, active)
    if btn.red then
        HP.RedButton(btn,true,active)
        if onScreen(btn) then return end
        if active then btn:GetFontString():SetTextColor(1,1,1) else tint(btn:GetFontString(),palette.gold) end
    else
        highlight(btn,active)
    end
end

local function bar(parent,width)
    local track=CreateFrame("StatusBar",nil,parent)
    track:SetSize(width,6)
    track:SetStatusBarTexture(white)
    track:SetStatusBarColor(.90,.74,.41,1)
    local background=track:CreateTexture(nil,"BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(.22,.25,.29,1)
    track.background=background
    U.statusBars=U.statusBars or {}
    U.statusBars[#U.statusBars+1]=track
    return track
end

local function tooltip(owner, data)
    if not GameTooltip or not data then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    if data.item and GameTooltip.SetItemByID then
        pcall(GameTooltip.SetItemByID,GameTooltip,data.item)
    elseif data.spell and GameTooltip.SetSpellByID then
        pcall(GameTooltip.SetSpellByID,GameTooltip,data.spell)
    else
        GameTooltip:SetText(data.title or "HunterPilot")
    end
    if data.detail and data.detail~="" then GameTooltip:AddLine(data.detail,.8,.83,.86,true) end
    if data.creatureID then HP.AddBeastTooltip(GameTooltip,data.creatureID) end
    GameTooltip:Show()
end

local function hideTooltip()
    if GameTooltip then GameTooltip:Hide() end
end

local function draggable(frame, key, locked)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self)
        if HP.Call(InCombatLockdown)==true and self.IsProtected and self:IsProtected()==true then return end
        if not locked or not locked() then self:StartMoving();self.dragging=true;U.dragged=self end
    end)
    frame:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self.dragging=false
        local point,_,relative,x,y=self:GetPoint(1)
        HP.db[key]={point,relative,x,y}
    end)
end

-- A fight starts with the mouse button still down: bars with secure buttons have to be let go before it.
function HP.StopDragging()
    local frame=U.dragged
    if frame and frame.dragging then frame:GetScript("OnDragStop")(frame) end
end

local function position(frame,key,initial,x,y)
    local saved=HP.db[key]
    frame:ClearAllPoints()
    if type(saved)=="table" and type(saved[1])=="string" and type(saved[2])=="string"
        and type(saved[3])=="number" and type(saved[4])=="number" then
        local ok=pcall(frame.SetPoint,frame,saved[1],UIParent,saved[2],saved[3],saved[4])
        if ok then return end
    end
    frame:SetPoint(initial,UIParent,initial,x,y)
end

-- The map can be zoomed with the wheel and pulled around with the mouse. The canvas is scaled as a whole; markers are
-- scaled back, so they keep their size and drift apart where they lay on top of each other.
local MAP_W,MAP_H,MAX_ZOOM=620,500,6
local VIEW_W,VIEW_H=MAP_W-24,MAP_H-114

local function placeMap(frame)
    local map=frame.view
    local zoom=map.zoom or 1
    local w,h=map.w or VIEW_W,map.h or VIEW_H
    -- no empty border: the picture always covers the window or stays in its middle
    local roomX,roomY=math.max(0,(w*zoom-VIEW_W)/2),math.max(0,(h*zoom-VIEW_H)/2)
    map.panX=math.max(-roomX,math.min(roomX,map.panX or 0))
    map.panY=math.max(-roomY,math.min(roomY,map.panY or 0))
    frame.canvas:SetScale(zoom)
    frame.canvas:ClearAllPoints()
    frame.canvas:SetPoint("CENTER",map,"CENTER",map.panX/zoom,map.panY/zoom)
    for _,mark in ipairs(frame.marks or {}) do
        -- a frame's own scale counts for its offsets as well
        mark[1]:SetScale(1/zoom)
        mark[1]:ClearAllPoints()
        mark[1]:SetPoint("CENTER",frame.canvas,"TOPLEFT",mark[2]*w*zoom,-mark[3]*h*zoom)
    end
end

local function zoomMap(frame,step)
    local map=frame.view
    local old=map.zoom or 1
    local zoom=math.max(1,math.min(MAX_ZOOM,old*(step>0 and 1.25 or .8)))
    if zoom==old then return end
    -- the place under the mouse stays there
    local x,y=HP.Call(GetCursorPosition)
    local scale=HP.Number(map:GetEffectiveScale()) or 1
    local cx,cy=map:GetCenter()
    local dx,dy=0,0
    if HP.Number(x) and HP.Number(y) and HP.Number(cx) and HP.Number(cy) then dx,dy=x/scale-cx,y/scale-cy end
    map.panX=dx-(dx-(map.panX or 0))*zoom/old
    map.panY=dy-(dy-(map.panY or 0))*zoom/old
    map.zoom=zoom
    placeMap(frame)
end

local function movableMap(frame,view)
    frame.view=view
    if view.SetClipsChildren then view:SetClipsChildren(true) end
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel",function(_,step) zoomMap(frame,step) end)
    view:SetScript("OnMouseDown",function(self,mouse)
        if mouse~="LeftButton" then return end
        local x,y=HP.Call(GetCursorPosition)
        self.pull=HP.Number(x) and HP.Number(y) and {x,y,self.panX or 0,self.panY or 0} or nil
    end)
    local function release(self) self.pull=nil end
    view:SetScript("OnMouseUp",release)
    view:SetScript("OnHide",release)
    view:SetScript("OnUpdate",function(self)
        local pull=self.pull
        if not pull then return end
        local x,y=HP.Call(GetCursorPosition)
        local scale=HP.Number(self:GetEffectiveScale()) or 1
        if not (HP.Number(x) and HP.Number(y)) then return end
        self.panX,self.panY=pull[3]+(x-pull[1])/scale,pull[4]+(y-pull[2])/scale
        placeMap(frame)
    end)
end

-- Leaves WorldMapFrame alone: using it from an addon taints it and the game then blocks the world map in combat.
local function mapWindow()
    local frame=surface("Frame",UIParent,"HunterPilotMap")
    frame:Hide()
    frame:SetSize(MAP_W,MAP_H)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    shade(frame,palette.window)
    draggable(frame,"mapPosition")
    position(frame,"mapPosition","CENTER",32,16)
    tinsert(UISpecialFrames,"HunterPilotMap")
    frame.heading=font(frame,"GameFontNormalLarge",12,10,MAP_W-69)
    frame.heading:SetWordWrap(false)
    frame.zone=font(frame,"GameFontHighlightSmall",12,33,MAP_W-30)
    tint(frame.zone,palette.muted)
    local close=button(frame,27,22,"×",function() frame:Hide() end)
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-10,-8)
    local view=surface("Frame",frame)
    view:SetSize(VIEW_W,VIEW_H);view:SetPoint("TOPLEFT",frame,"TOPLEFT",12,-52)
    movableMap(frame,view)
    frame.canvas=CreateFrame("Frame",nil,view)
    frame.canvas:SetPoint("CENTER",view,"CENTER")
    frame.empty=font(view,"GameFontHighlightSmall",14,VIEW_H/2-20,VIEW_W-28)
    frame.empty:SetJustifyH("CENTER")
    frame.empty:SetText(L("Zone map unavailable here. The waypoint still uses the coordinates shown."))
    frame.status=font(frame,"GameFontDisableSmall",12,MAP_H-54,MAP_W-28)
    frame.status:SetText(L("Select the marker to set a waypoint. Mouse wheel: zoom · drag: move the map"))
    local function setPoint()
        local ok, source=HP.Waypoint(frame.spot,frame.targetName)
        local labels={
            tomtom="TomTom waypoint selected",
            tomtomPin="TomTom marker set. Check the arrow in TomTom settings.",
            native="Waypoint set on the world map",
        }
        frame.status:SetText(L(ok and labels[source] or "Waypoint unavailable for this location"))
    end
    local waypoint=button(frame,150,24,L("Set waypoint"),setPoint)
    waypoint:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-12,8)
    frame.wish=button(frame,145,24,L("Save as dream pet"),function()
        local project=HP.WishCandidate(frame.spot.creatureID)
        if project then HP.SaveWish(project);frame:Hide();HP.Open("wish") end
    end)
    frame.wish:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",12,8)
    -- the other places of the same beast on this map; a click makes one the target
    frame.dots={}
    frame.pin=button(frame.canvas,24,24,"+",setPoint)
    frame.pin:SetScript("OnEnter",function(owner)
        tooltip(owner,{title=frame.targetName,detail=L("Set waypoint"),creatureID=frame.spot.creatureID})
    end)
    frame.pin:SetScript("OnLeave",hideTooltip)
    frame.player=CreateFrame("Frame",nil,frame.canvas)
    frame.player:SetSize(15,15)
    frame.player.arrow=frame.player:CreateTexture(nil,"ARTWORK")
    frame.player.arrow:SetAllPoints()
    frame.player.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    return frame
end

function HP.ShowMap(spot,title)
    if not HP.HasLocation(spot) then return false end
    U.map=U.map or mapWindow()
    local frame=U.map
    hideTooltip()
    frame.spot=spot
    frame.wish:SetShown(spot.creatureID~=nil)
    frame.targetName=title or spot.name or L("Learning location")
    frame.heading:SetText(frame.targetName)
    local count=0
    for _,other in ipairs(spot.others or {}) do if other.map==spot.map then count=count+1 end end
    frame.zone:SetText(HP.MapName(spot.map)..fmt(" · %.1f / %.1f",spot.x*100,spot.y*100)..
        (count>1 and (" · "..fmt(L("%d places on this map"),count)) or ""))
    frame:Show()
    frame:Raise()
    local w,h=HP.Call(HP.DrawZoneMap,frame.canvas,spot.map,VIEW_W-2,VIEW_H-2)
    if frame.view.map~=spot.map then frame.view.map,frame.view.zoom,frame.view.panX,frame.view.panY=spot.map,1,0,0 end
    frame.view.w,frame.view.h=w,h
    frame.marks={}
    frame.canvas:SetShown(w~=nil);frame.empty:SetShown(w==nil)
    frame.status:SetText(HP.BeastPath(spot.creatureID) and L("This beast has to be called first. The way is in the beast journal.")
        or w and L("Select the marker to set a waypoint. Mouse wheel: zoom · drag: move the map") or "")
    for _,dot in ipairs(frame.dots) do dot:Hide() end
    if w then
        local others=spot.others or {}
        local used=0
        for _,other in ipairs(others) do
            if other~=spot and other.map==spot.map then
                used=used+1
                local dot=frame.dots[used]
                if not dot then
                    dot=CreateFrame("Button",nil,frame.canvas)
                    dot:SetSize(12,12)
                    dot.mark=dot:CreateTexture(nil,"OVERLAY")
                    dot.mark:SetPoint("CENTER");dot.mark:SetSize(9,9)
                    -- a round mark: the portrait mask is a white circle
                    dot.mark:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
                    dot.mark:SetVertexColor(1,.72,.25,.9)
                    dot:SetScript("OnClick",function(self)
                        local target=self.spot
                        target.others=others
                        HP.ShowMap(target,frame.targetName)
                    end)
                    dot:SetScript("OnEnter",function(self)
                        tooltip(self,{title=frame.targetName,detail=fmt("%.1f / %.1f",self.spot.x*100,self.spot.y*100).."\n"..L("Select to make it the target")})
                    end)
                    dot:SetScript("OnLeave",hideTooltip)
                    frame.dots[used]=dot
                end
                dot.spot=other
                frame.marks[#frame.marks+1]={dot,other.x,other.y}
                dot:Show()
            end
        end
        frame.marks[#frame.marks+1]={frame.pin,spot.x,spot.y}
        frame.pin:SetFrameLevel(frame.canvas:GetFrameLevel()+5)
        local map,x,y=HP.MapPosition()
        local visible=map==spot.map and x~=nil and y~=nil
        frame.player:SetShown(visible)
        if visible then
            frame.marks[#frame.marks+1]={frame.player,x,y}
            frame.player.arrow:SetRotation(HP.Number(HP.Call(GetPlayerFacing)) or 0)
        end
        placeMap(frame)
    end
    return true
end

local function xpText(pet)
    if not pet then return L("No active pet") end
    if pet.dead then return L("Pet dead") end
    if pet.level and pet.ownerLevel and pet.level>=pet.ownerLevel and (not pet.goal or pet.goal<=0) then
        return L("Pet at your level")
    end
    if pet.xp and pet.goal and pet.goal>0 then return fmt(L("%s / %s XP"),num(pet.xp),num(pet.goal)) end
    return L("XP unavailable")
end

local function barValue(track, pet)
    local goal=pet and not pet.dead and pet.goal
    local xp=goal and goal>0 and pet.xp
    track:SetMinMaxValues(0,xp and goal or 1)
    track:SetValue(xp and math.max(0,math.min(xp,goal)) or 0)
end

local function updateHUDPrediction(hud)
    local now=HP.Now()
    local minutes=HP.XPMinutes(U.pet,HP.RecentXPRate(HP.session,now))
    local paused=HP.session and HP.session.lastAt and now-HP.session.lastAt>=120
    local message=minutes and fmt(L("Approx. %d min to level"),minutes) or paused and L("XP measurement paused") or ""
    hud.eta:SetText(message)
    hud.eta:SetShown(message~="")
end

local combatWidth,combatHeight=276,22
local minCombatWidth,combatSideWidth=228,119
local combatRowGap=2

local function updateHUDAmmo(ammo)
    local kind,id,count,_,pending=HP.AmmoStock()
    local rounds=L(kind=="arrow" and "Arrows" or "Bullets")
    local empty=kind and not id and not pending
    local threshold=HP.db.ammoWarnAt
    local critical=empty or (count~=nil and count<=threshold)
    local showVendor=kind~=nil and critical==true
    ammo.item=id
    ammo.vendor:SetShown(showVendor)
    ammo:SetWidth(showVendor and 276 or 199)
    ammo.iconArt:SetTexture(id and HP.Call(C_Item and C_Item.GetItemIconByID,id)
        or (kind=="arrow" and "Interface\\Icons\\INV_Ammo_Arrow_02" or "Interface\\Icons\\INV_Misc_Ammo_Bullet_01"))

    local color=palette.muted
    if count~=nil then
        color=critical and palette.red or count<=threshold*2 and palette.gold or palette.green
    elseif empty then color=palette.red end
    tint(ammo.stock,color)
    ammo.track:SetStatusBarColor(color[1],color[2],color[3],1)
    ammo.track:SetMinMaxValues(0,threshold*3)
    ammo.track:SetValue(math.min(count or 0,threshold*3))

    local detail=not kind and L(pending and "Unknown ranged data" or "No compatible ranged weapon")
        or pending and L("Ammo data unavailable") or empty and L("No compatible ammo loaded")
        or count==nil and L("Ammo count unavailable")
    local seconds=critical and count and HP.AmmoRunTime(id,count)
    local time=seconds and fmt(L("about %s"),(seconds<60 and fmt(L("%d sec"),math.max(1,math.ceil(seconds)))
        or fmt(L("%d min"),math.ceil(seconds/60))))
    ammo.stock:SetText(kind and (rounds.." "..num(empty and 0 or count))
        or L(pending and "Ammo" or "No ranged weapon"))
    ammo.stock:SetWidth(not kind and 166 or time and 92 or 111)
    ammo.time:SetText(time or "")
    ammo.track:SetShown(kind~=nil and not time)
    ammo.detail=detail or ammo.stock:GetText()..(time and (" · "..time) or "")
end

local function layoutDock(line, anchor)
    local dock=line.dock
    anchor=anchor or dock.anchor
    local detached=HP.db[dock.detached]
    local inCombat=HP.Call(InCombatLockdown)==true
    local unlocked=detached and not HP.db[dock.locked] and not inCombat
    if line.dragging and (not unlocked or line.detached~=detached) then
        line:GetScript("OnDragStop")(line)
    end
    if line.detached~=detached or (not detached and line.dockedAnchor~=anchor) then
        if detached then
            local x,y=line:GetCenter()
            local screenX,screenY=UIParent:GetCenter()
            local dx,dy=x and screenX and x-screenX or 0,y and screenY and y-screenY or dock.fallback
            position(line,dock.position,"CENTER",dx,dy)
            -- remembered at once: without dragging it would stand somewhere else after the next login
            if not HP.db[dock.position] and x and screenX then HP.db[dock.position]={"CENTER","CENTER",dx,dy} end
        else
            line:ClearAllPoints()
            line:SetPoint(dock.point,anchor,dock.relative,dock.x,dock.y)
            line.dockedAnchor=anchor
        end
        line.detached=detached
    end
    if line.unlocked~=unlocked then
        line.unlocked=unlocked
        line:EnableMouse(unlocked)
    end
    return unlocked
end

local function isDockedAndShown(line)
    return not line.detached and line:IsShown()
end

local function resizeHUD(hud,force)
    if not hud.ammoY or (not force and HP.Call(InCombatLockdown)==true) then return end
    local height=hud.ammoY+(hud.ammo:IsShown() and 30 or 9)
    local reserve=U.reserveCombat
    if isDockedAndShown(hud.combat) or (reserve and HP.db.combatHUD and not hud.combat.detached) then
        height=height+hud.combat:GetHeight()+2
    end
    if isDockedAndShown(hud.hawks) or (reserve and HP.db.hawkTimers and not hud.hawks.detached and HP.KnowsHawks()) then
        height=height+3+hud.hawks:GetHeight()
    end
    if hud.layoutHeight~=height then
        hud.layoutHeight=height
        hud:SetHeight(height)
    end
end

local function installDock(line,dock)
    line.dock=dock
    draggable(line,dock.position,function()
        return not HP.db[dock.detached] or HP.db[dock.locked] or HP.Call(InCombatLockdown)==true
    end)
    line:SetScript("OnHide",function(self)
        if self.dragging then self:GetScript("OnDragStop")(self) end
    end)
end

-- Drag the corner to scale a whole bar, buttons included: its top left
-- corner stays put and the dragged corner follows the mouse.
local function scaleGrip(frame,scaleKey,positionKey)
    local grip=CreateFrame("Button",nil,frame)
    grip:SetSize(12,12)
    grip:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-1,1)
    grip:SetFrameLevel(frame:GetFrameLevel()+5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    -- The top left corner stays where it is and the dragged corner follows
    -- the mouse. (Scaled around its anchor the bar grew away from the cursor.)
    local function cursor()
        local x,y=HP.Call(GetCursorPosition)
        local ui=HP.Number(UIParent:GetEffectiveScale()) or 1
        return (HP.Number(x) or 0)/ui,(HP.Number(y) or 0)/ui
    end
    local function pin(value)
        frame:SetScale(value)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",grip.left/value,grip.top/value)
    end
    grip:SetScript("OnMouseDown",function(_,mouse)
        if mouse~="LeftButton" or not frame.unlocked or HP.Call(InCombatLockdown)==true then return end
        local left,top=HP.Number(frame:GetLeft()),HP.Number(frame:GetTop())
        if not left or not top then return end
        hideTooltip()
        local current=frame:GetScale()
        grip.left,grip.top=left*current,top*current
        grip.width,grip.height=frame:GetWidth(),frame:GetHeight()
        grip.sizing=true
        grip:SetScript("OnUpdate",function()
            if HP.Call(InCombatLockdown)==true then grip:GetScript("OnMouseUp")(grip,"LeftButton");return end
            local x,y=cursor()
            local value=math.max((x-grip.left)/grip.width,(grip.top-y)/grip.height)
            value=math.floor(math.max(.6,math.min(2,value))*100+.5)/100
            if value~=frame:GetScale() then pin(value) end
        end)
    end)
    grip:SetScript("OnMouseUp",function(_,mouse)
        if mouse~="LeftButton" or not grip.sizing then return end
        grip:SetScript("OnUpdate",nil)
        grip.sizing=nil
        local value=frame:GetScale()
        HP.db[scaleKey]=value
        HP.db[positionKey]={"TOPLEFT","BOTTOMLEFT",grip.left/value,grip.top/value}
    end)
    grip:SetScript("OnEnter",function(self) tooltip(self,{title=L("Drag corner to resize")}) end)
    grip:SetScript("OnLeave",hideTooltip)
    grip:Hide()
    return grip
end

-- On the bars you play with, every text gets the same clean outlined font
-- as the timers; Blizzard's small fonts look thin and blurry over the world.
local function crisp(frame)
    if not frame or type(frame.GetRegions)~="function" then return end
    for _,region in ipairs({frame:GetRegions()}) do
        if type(region)=="table" and region.GetObjectType and region:GetObjectType()=="FontString" then
            local _,size,flags=region:GetFont()
            size=HP.Number(size)
            if size and not (type(flags)=="string" and flags:find("OUTLINE",1,true)) then
                region:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",math.max(10,size),"OUTLINE")
                region:SetShadowOffset(0,0)
            end
        end
    end
    if type(frame.GetChildren)=="function" then
        for _,child in ipairs({frame:GetChildren()}) do crisp(child) end
    end
end

HP.Style={palette=palette,surface=surface,position=position,installDock=installDock,layoutDock=layoutDock,
    tooltip=tooltip,hideTooltip=hideTooltip,draggable=draggable,crisp=crisp,scaleGrip=scaleGrip,hud=function() return U.hud end}

-- what the range is ("Shot range") and, apart from it, how far ("7–33 m")
local function rangeText(line,state,meters,lower,upper)
    if not state then return "","" end
    local distance
    if meters then
        distance=fmt("%d m",math.floor(meters+.5))
    elseif upper then
        -- a range of whole metres needs no "about" sign (the font draws ~ high up)
        distance=lower and lower>0 and fmt("%d–%d m",math.floor(lower),math.ceil(upper))
            or fmt(L("up to %d m"),math.ceil(upper))
    end
    if distance then return L(line.rangeShortNames[state]),distance end
    return L(state=="unknown" and "Range unknown" or line.rangeShortNames[state]),""
end

local function stopCombatResize(line)
    if not line.resizing then return end
    line:StopMovingOrSizing()
    line.resizing=false
    local height=line:GetHeight()
    local rows=line.rows or 1
    HP.db.combatSize={line:GetWidth(),(height-combatRowGap*(rows-1))/rows}
    local point,_,relative,x,y=line:GetPoint(1)
    HP.db.combatPosition={point,relative,x,y}
end

local function newAspectBanner()
    local banner=surface("Frame",UIParent,"HunterPilotAspectBanner")
    banner:SetSize(352,48)
    banner:SetFrameStrata("DIALOG")
    banner:SetBackdropColor(.075,.085,.105,.97)
    position(banner,"aspectBannerPosition","CENTER",0,160)
    banner.text=strongLabel(banner,326,17)
    banner.text:SetPoint("CENTER",banner,"CENTER",0,0)
    draggable(banner,"aspectBannerPosition",function()
        return HP.db.lockAspectBanner or not banner.preview
    end)
    banner:SetScript("OnHide",function(self)
        if self.dragging then self:GetScript("OnDragStop")(self) end
    end)
    banner:SetScript("OnUpdate",function(self)
        if not self.preview and HP.Now()>=(self.expires or 0) then self:Hide() end
    end)
    banner:EnableMouse(false)
    banner:Hide()
    return banner
end

function HP.RefreshAspectBanner()
    local banner=U.aspectBanner
    if not banner then return end
    local inFight=HP.Call(UnitAffectingCombat,"player")==true or HP.Call(InCombatLockdown)==true
    local preview=not inFight and U.aspectPreview and U.page=="settings" and U.window:IsShown()
    if not preview then U.aspectPreview=nil end
    banner.preview=preview
    local warning,title
    if inFight and HP.db.aspectBanner and HP.db.aspectWarnings then warning,title=HP.AspectAdvisory() end
    if not inFight then banner.seen=nil end
    if preview then
        title="Aspect of the Cheetah active"
    elseif warning then
        banner.seen=banner.seen or {}
        if warning~=banner.warning then
            banner.expires=not banner.seen[warning] and HP.Now()+3 or nil
            if banner.expires and HP.AlertSound then HP.AlertSound("aspect") end
            banner.seen[warning]=true
        end
    else
        banner.expires=nil
    end
    banner.warning=warning
    local show=preview or (warning and banner.expires and HP.Now()<banner.expires)
    if show then
        local color=title=="No hunter aspect active" and palette.gold or palette.red
        banner.text:SetText(L(title))
        tint(banner.text,color)
        banner:SetBackdropBorderColor(color[1],color[2],color[3],1)
    end
    banner:EnableMouse(preview and not HP.db.lockAspectBanner or false)
    banner:SetShown(not not show)
end

local function updateHUDCombat(hud, checkRange)
    local line=hud.combat
    if checkRange then
        local enabled=HP.db.combatHUD and (HP.db.combatDetached or HP.db.hud)
        if line.resizing and (not enabled or not HP.db.combatDetached or HP.db.lockCombatHUD
            or HP.Call(InCombatLockdown)==true) then stopCombatResize(line) end
        local unlocked=layoutDock(line)
        local dual=HP.db.combatMode=="both"
        -- two one-handers get their own off-hand row
        local offhand=HP.DualWield()
        local rows=1+(dual and 1 or 0)+(offhand and 1 or 0)
        if line.sizeDetached~=line.detached or line.dual~=dual or line.rows~=rows then
            if line.resizing then stopCombatResize(line) end
            local saved=line.detached and HP.db.combatSize
            local width=type(saved)=="table" and HP.Number(saved[1]) or combatWidth
            local height=type(saved)=="table" and HP.Number(saved[2]) or combatHeight
            line.dual,line.rows,line.hasOffhand=dual,rows,offhand
            line.melee:SetShown(dual)
            line.offhand:SetShown(offhand)
            local minHeight=combatHeight*rows+combatRowGap*(rows-1)
            local actualHeight=height*rows+combatRowGap*(rows-1)
            local maxHeight=math.max(minHeight,line.maxHeight)
            line:SetResizeBounds(minCombatWidth,minHeight,line.maxWidth,maxHeight)
            line:SetSize(math.min(line.maxWidth,math.max(minCombatWidth,width)),
                math.min(maxHeight,math.max(minHeight,actualHeight)))
            line:GetScript("OnSizeChanged")(line,line:GetWidth(),line:GetHeight())
            line.sizeDetached=line.detached
        end
        local state,meters,lower,upper,melee
        if enabled then state,meters,lower,upper,melee=HP.CombatRange() end
        line.rangeState,line.meleeRange=state,melee
        line:SetShown(enabled and (state~=nil or unlocked))
        line.grip:SetShown(enabled and unlocked)
        local displayRange=state=="shot" and melee and "both" or state
        local label,distance=rangeText(line,displayRange,meters,lower,upper)
        line.range:SetText(label)
        line.distance:SetText(distance)
        if line.rows==1 then
            -- the label gets all the room the distance leaves
            local taken=HP.Number(line.distance:GetStringWidth()) or 30
            line.range:SetWidth(math.max(60,combatSideWidth-4-taken))
        end
        tint(line.range,line.rangeColors[displayRange] or palette.muted)
    end
    if not line:IsShown() then return end
    local mode,remaining,duration,phase,stop=HP.ShotTiming()
    local meleeRemaining,meleeDuration=HP.MeleeTiming()
    local narrow=line.track:GetWidth()<140
    local meleeLabel=line.hasOffhand and (narrow and "MH" or "Main hand") or narrow and "Melee" or "Melee swing"
    if line.dual then
        local progress=line.rangeState and meleeRemaining and (1-meleeRemaining/meleeDuration) or 0
        line.melee:SetValue(progress)
        line.melee.caption:SetText(line.rangeState and meleeRemaining
            and fmt("%s · %.1f s",L(meleeLabel),meleeRemaining) or L(meleeLabel))
    elseif line.rangeState=="melee" or (line.meleeRange and meleeRemaining)
        or (line.rangeState~="shot" and meleeRemaining and not remaining)
        or (not mode and meleeRemaining) then
        mode,remaining,duration,phase,stop="melee",meleeRemaining,meleeDuration,nil,nil
    end
    if line.hasOffhand then
        local offRemaining,offDuration=HP.OffhandTiming()
        local active=line.rangeState and offRemaining and (line.dual or mode=="melee" or not remaining)
        local label=narrow and "OH" or "Off hand"
        line.offhand:SetValue(active and (1-offRemaining/offDuration) or 0)
        line.offhand.caption:SetText(active and fmt("%s · %.1f s",L(label),offRemaining) or L(label))
    end
    if line.rangeState~="shot" then phase,stop=nil,nil end
    if not line.rangeState then mode,remaining=nil,nil end
    local idle=line.dual and "Auto Shot" or "Ranged"
    local caption=L(line.rangeState and (line.phaseNames[phase] or (mode=="melee" and meleeLabel) or line.timerNames[mode] or idle)
        or "Drag combat bar")
    local shownTime=phase=="move" and remaining-stop or remaining
    local color=line.phaseColors[phase] or (mode=="melee" and line.meleeColor or palette.gold)
    line.time:SetText(shownTime and fmt("%s · %.1f s",caption,shownTime) or caption)
    line.time:SetTextColor(.96,.96,.96)
    local progress=remaining and (1-remaining/duration) or (stop and 1 or 0)
    line.track:SetValue(progress)
    line.track:SetStatusBarColor(color[1]*.83,color[2]*.83,color[3]*.83,stop and .82 or 1)
    line.travel:SetShown(stop~=nil)
    line.zone:SetShown(stop~=nil)
    line.split:SetShown(stop~=nil and stop<duration)
    line.elapsed:SetShown(progress>0)
    local width=line.track:GetWidth()
    if progress>0 then line.elapsed:SetWidth(width*progress) end
    if stop then
        local zoneColor=phase=="stop" and palette.red or palette.gold
        line.zone:SetColorTexture(zoneColor[1]*.59,zoneColor[2]*.49,zoneColor[3]*.35,1)
        line.zone:SetWidth(math.max(1,width*stop/duration))
    end
end

local function newHawkHUD(hud)
    local line=surface("Frame",UIParent,"HunterPilotHawkHUD")
    line:SetSize(276,23)
    line:SetFrameStrata("MEDIUM")
    line:SetFrameLevel(hud:GetFrameLevel()+1)
    line:SetBackdropColor(0,0,0,0)
    line:SetBackdropBorderColor(0,0,0,0)
    installDock(line,{detached="hawksDetached",locked="lockHawkHUD",position="hawkPosition",
        point="TOPLEFT",anchor=hud.ammo,relative="BOTTOMLEFT",x=0,y=-3,fallback=-165})
    line.preview=font(line,"GameFontHighlightSmall",8,5,260)
    line.preview:SetText(L("Drag hawk timers"))
    line.preview:SetJustifyH("CENTER")
    line.bars={}
    for i=1,2 do
        local track=bar(line,135)
        track:SetHeight(22)
        track:SetPoint("TOPLEFT",line,"TOPLEFT",(i-1)*141,0)
        local art=track:CreateTexture(nil,"ARTWORK")
        art:SetSize(15,15);art:SetPoint("LEFT",track,"LEFT",4,0)
        art:SetTexture("Interface\\Icons\\Ability_Hunter_Pet_Owl")
        track.label=font(track,"GameFontHighlightSmall",23,5,46)
        track.label:SetWordWrap(false)
        -- "ca. 17 Sek." needs the room, and must stay on one line
        track.time=font(track,"GameFontHighlightSmall",68,5,63)
        track.time:SetJustifyH("RIGHT")
        track.time:SetWordWrap(false)
        line.bars[i]=track
    end
    line:Hide()
    return line
end

local function updateHUDHawks(hud, sample)
    local line=hud.hawks
    local now=HP.Now()
    if sample then
        local anchor=isDockedAndShown(hud.combat) and hud.combat or hud.ammo
        local unlocked=layoutDock(line,anchor)
        local enabled=HP.db.hawkTimers and (line.detached or HP.db.hud)
        if not enabled then line:Hide();return end
        line.entries=HP.ActiveHawks(now)
        line.sampledAt=now
        local count=math.min(#line.entries,#line.bars)
        line.preview:SetShown(unlocked and count==0)
        line:SetShown(count>0 or unlocked)
    end
    if not line:IsShown() then return end
    local elapsed=math.max(0,now-line.sampledAt)
    for i,track in ipairs(line.bars) do
        local hawk=line.entries[i]
        local left=hawk and hawk.remaining-elapsed
        local active=left~=nil and left>0
        track:SetShown(active)
        if active then
            track.label:SetText(fmt(L("Hawk %d"),hawk.number))
            track:SetMinMaxValues(0,hawk.duration)
            track:SetValue(left)
            local seconds=fmt(L("%d sec"),math.ceil(left))
            track.time:SetText(hawk.estimated and fmt(L("about %s"),seconds) or seconds)
            local color=left<=3 and palette.red or left<=6 and palette.gold or palette.green
            track:SetStatusBarColor(color[1]*.48,color[2]*.48,color[3]*.48,1)
        end
    end
end

function HP.RefreshHawkHUD()
    local hud=U.hud
    if not hud then return end
    updateHUDHawks(hud,true)
    resizeHUD(hud)
end

local function newAdvisoryStrip(hud)
    local strip=surface("Frame",UIParent,"HunterPilotAdvisoryHUD")
    strip:SetSize(276,32)
    strip:SetFrameStrata("MEDIUM")
    strip:SetFrameLevel(hud:GetFrameLevel()+2)
    shade(strip,palette.side)
    installDock(strip,{detached="advisoriesDetached",locked="lockAdvisories",position="advisoriesPosition",
        point="BOTTOMLEFT",anchor=hud,relative="TOPLEFT",x=9,y=3,fallback=-80})
    strip.preview=font(strip,"GameFontHighlightSmall",8,10,260)
    strip.preview:SetText(L("Drag hunter alerts"))
    strip.preview:SetJustifyH("CENTER")
    strip.tiles={}
    local keys={"trap","shot","pet","growl","target","tame","aspect",5384,19263,3045}
    local targetKeys={}
    for _,entry in ipairs(HP.HunterTargetSpells) do
        keys[#keys+1]=entry[1]
        targetKeys[entry[1]]=true
    end
    for _,key in ipairs(keys) do
        local tile=surface("Frame",strip)
        tile:SetSize(27,26)
        tile:EnableMouse(true)
        tile.art=tile:CreateTexture(nil,"ARTWORK")
        tile.art:SetPoint("TOPLEFT",1,-1);tile.art:SetPoint("BOTTOMRIGHT",-1,1)
        if type(key)=="number" or key=="trap" then
            tile.cooldown=CreateFrame("Cooldown",nil,tile,"CooldownFrameTemplate")
            tile.cooldown:SetAllPoints(tile.art)
            tile.cooldown:SetScript("OnCooldownDone",function()
                if key=="trap" then HP.FinishTrapTimer(tile.trap)
                elseif targetKeys[key] then HP.FinishTargetEffect(key,tile.duration)
                else HP.UtilityCooldownDone(key) end
            end)
        end
        tile.mark=tile:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        tile.mark:SetPoint("BOTTOM",tile,"BOTTOM",0,2)
        tile:SetScript("OnEnter",function(self) tooltip(self,self.tip) end)
        tile:SetScript("OnLeave",hideTooltip)
        strip.tiles[key]=tile
    end
    strip.refill=button(strip,260,22,"",function(self)
        HP.BuyAmmoRefill(self.quote)
        HP.Render()
    end)
    strip.refill:HookScript("OnEnter",function(self)
        if self.quote then tooltip(self,{item=self.quote.id,detail=L("Refills the ammunition you have equipped.")}) end
    end)
    strip.refill:HookScript("OnLeave",hideTooltip)
    strip:Hide()
    return strip
end

local function advisoryTile(strip,key,spell,title,info,label,alert,duration)
    local tile=strip.tiles[key]
    strip.used=strip.used+1
    tile.tip={title=title,detail=info}
    tile.art:SetTexture(spell and HP.Call(C_Spell and C_Spell.GetSpellTexture,spell) or icon)
    tile.mark:SetText(label or "")
    tint(tile.mark,alert and palette.red or palette.gold)
    if tile.index~=strip.used then
        tile.index=strip.used
        tile:ClearAllPoints()
        local column,line=(strip.used-1)%10,math.floor((strip.used-1)/10)
        tile:SetPoint("TOPLEFT",strip,"TOPLEFT",3+column*27,-3-line*27)
    end
    if tile.cooldown then
        if duration and tile.duration~=duration and tile.cooldown.SetCooldownFromDurationObject then
            tile.cooldown:SetCooldownFromDurationObject(duration)
        end
        tile.duration=duration
        tile.cooldown:SetShown(duration~=nil)
    end
    tile.active=true
    tile:Show()
end

local function updateAdvisoryStrip(hud)
    local strip=hud.advisories
    local unlocked=layoutDock(strip,HP.PetBarDockAnchor and HP.PetBarDockAnchor() or nil)
    local enabled=HP.db.showAdvisories and (strip.detached or HP.db.hud)
    if not enabled then strip:Hide();return end
    local now=HP.Now()
    strip.used=0
    for _,tile in pairs(strip.tiles) do tile.active=false end
    if not unlocked then
        if HP.db.freezeWatch then
            local trap,remaining=HP.TrapAdvisory(now)
            if trap then
                strip.tiles.trap.trap=trap
                advisoryTile(strip,"trap",trap.spell,L("Freezing Trap watch"),
                    trap.guid and (trap.name or L("Frozen enemy")) or L("Trap placed. Waiting for a confirmed freeze."),
                    remaining and fmt("%ds",math.ceil(remaining)) or (not trap.guid and "…" or nil),
                    remaining and remaining<=3,not remaining and trap.timer or nil)
            end
        end
        local delay=HP.db.shotPractice and HP.ShotFeedback()
        if delay then
            advisoryTile(strip,"shot",75,L("Shot timing feedback"),fmt(L("Shot arrived %.2f s after the prediction."),delay),
                delay<.05 and "OK" or fmt("+%.1f",delay),delay>.2)
        end
        local pet=HP.db.petMissing and HP.PetAvailability()
        if pet then advisoryTile(strip,"pet",pet=="dead" and 982 or 883,L(pet=="dead" and "Pet is dead" or "Pet is missing"),nil,"!",true) end
        if HP.db.petGrowl and HP.DungeonGrowl() then
            advisoryTile(strip,"growl",2649,L("Growl is on in this instance"),nil,"!",true)
        end
        local target=HP.db.petTarget and HP.PetOtherTarget()
        if target then advisoryTile(strip,"target",75,L("Pet targeting a different enemy"),HP.Text(target),"!",true) end
        if HP.db.aspectWarnings then
            local spell,title=HP.AspectAdvisory()
            if spell then advisoryTile(strip,"aspect",spell,L(title),nil,"!",true) end
        end
        if HP.db.targetEffects then
            for _,entry in ipairs(HP.HunterTargetSpells) do
                local spell,remaining,duration=HP.TargetAdvisory(entry[1],now)
                if spell then
                    local label=remaining and fmt("%ds",math.ceil(remaining))
                    advisoryTile(strip,entry[1],spell,HP.SpellName(spell,L(entry[2])),L("Your effect on the current target"),
                        label,remaining and remaining<=3,duration)
                end
            end
        end
        if HP.db.tameTracking and (HP.db.tameRank or HP.db.petGoal) then
            local creature=HP.CreatureID(HP.Call(UnitGUID,"target"))
            if creature and HP.Call(UnitPlayerControlled,"target")~=true and HP.Call(UnitIsDeadOrGhost,"target")~=true then
                local rank,petName=HP.PinnedTameRank(HP.WildRanks(creature,true))
                if rank then
                    advisoryTile(strip,"tame",rank.spell,L("Pinned taming rank"),
                        rank.name.." · "..fmt(L("Rank %d"),rank.rank)..(petName and (" · "..petName) or ""),"+")
                end
            end
        end
        if HP.db.utilityCooldowns then
            for _,entry in ipairs(HP.UtilitySpells) do
                local id=entry[1]
                if HP.db.cooldownSpells[id] then
                    local spell,remaining,duration=HP.UtilityCooldown(id,now)
                    if spell then
                        local seconds=remaining and math.ceil(remaining)
                        local label=seconds and (seconds>=60 and fmt("%dm",math.ceil(seconds/60)) or fmt("%ds",seconds))
                        advisoryTile(strip,id,spell,HP.SpellName(spell,L(entry[2])),
                            remaining and fmt(L("%d sec"),seconds) or nil,label,false,duration)
                    end
                end
            end
        end
    end
    for _,tile in pairs(strip.tiles) do
        if not tile.active then tile:Hide() end
    end
    local offer=not unlocked and HP.db.ammoRefill and HP.Call(InCombatLockdown)~=true and HP.AmmoRefillOffer()
    local newHeight=(strip.used>0 and 5+math.ceil(strip.used/10)*27 or 0)+(offer and 28 or 0)
    strip.preview:SetShown(unlocked)
    strip:SetWidth((unlocked or offer) and 276 or math.max(32,math.min(strip.used,10)*27+6))
    strip:SetHeight(unlocked and 32 or math.max(28,newHeight))
    strip.refill.quote=offer or nil
    strip.refill:SetShown(not not offer)
    if offer then
        local y=strip.used>0 and -32 or -3
        strip.refill:ClearAllPoints()
        strip.refill:SetPoint("TOPLEFT",strip,"TOPLEFT",8,y)
        strip.refill:SetText(fmt(L(offer.affordable and "Buy %d rounds · %s" or "%d rounds · %s (not enough money)"),
            offer.amount,HP.Money(offer.total)))
        strip.refill:SetEnabled(offer.affordable)
    end
    strip:SetShown(unlocked or newHeight>0)
end

local function hudVital(hud,y,height,label,color)
    local track=bar(hud,230)
    track:SetHeight(height)
    track:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-y)
    track:SetStatusBarColor(color[1],color[2],color[3],1)
    track.label=track:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    track.label:SetPoint("CENTER",track,"CENTER")
    track.label:SetText(label)
    return track
end

local function paintHUDXP(track, pet)
    local maximum=pet and not pet.dead and pet.goal
    local current=maximum and maximum>0 and pet.xp
    if current then
        local value=math.max(0,math.min(current,maximum))
        track:SetMinMaxValues(0,maximum)
        track:SetValue(value)
        track.label:SetText(fmt("%s / %s %s · %d%%",num(value),num(maximum),L("XP"),math.floor(value*100/maximum)))
    else
        track:SetMinMaxValues(0,1)
        track:SetValue(0)
        track.label:SetText(xpText(pet))
    end
end

local function updatePetPortrait(hud)
    if U.pet then HP.Call(SetPortraitTexture,hud.portrait,"pet")
    else hud.portrait:SetTexture(icon) end
end

local function updateHUDPetStatus(hud, pet)
    local rank=pet and pet.rank
    -- the room for it is only made out of combat
    local room=pet~=nil and hud.showPet~=false
    hud.loyalty:SetShown(room)
    hud.loyalty.track:SetValue(rank or 0)
    hud.loyalty.label:SetText(L("Pet loyalty").." "..(rank and (rank.."/6") or "—"))

    local mood=pet and pet.mood
    local happiness=hud.happiness
    happiness:SetShown(room)
    local status=mood==3 and palette.green or mood==2 and palette.gold or mood==1 and palette.red or palette.border
    local color=HP.db.portraitMood and status or palette.border
    happiness:SetBackdropBorderColor(color[1],color[2],color[3],.95)
    happiness.art:SetColorTexture(color[1],color[2],color[3],1)
    happiness.art:SetShown(HP.db.portraitMood and (mood==1 or mood==2 or mood==3))
end

function HP.Open(page)
    if not U.window then return end
    U.page=page or U.page
    U.window:Show()
    HP.Render()
end

local function journalView()
    if not U.journal then
        U.journal=HP.CreateJournalView(U.window,U.contentWidth,{surface=surface,font=font,button=button,
            highlight=highlight,tooltip=tooltip,hideTooltip=hideTooltip,icon=icon})
        U.journal:ClearAllPoints()
        U.journal:SetPoint("TOPLEFT",U.window,"TOPLEFT",U.contentLeft or SIDE+12,-(U.contentTop or 65))
    end
    return U.journal
end

function HP.OpenJournal(id,query)
    if not U.window then return end
    local journal=journalView()
    journal.pet=HP.pet
    HP.SelectJournalBeast(journal,id,query)
    HP.Open("journal")
end

function HP.Toggle()
    if not U.window then return end
    if U.window:IsShown() then U.window:Hide() else HP.Open() end
end

----------------------------------------------------------------------
-- The window in Blizzard's look: five tabs below the frame, the pages of
-- the open tab as red buttons in the header, settings behind the gear.
-- The old layout with the side bar stays available in the settings.
----------------------------------------------------------------------

local AREAS={
    {key="pet",label="Pet",subs={{"Overview","pet"},{"Goal","wish"},{"Catch-up guide","catchup"}}},
    {key="tame",label="Taming",subs={{"Beast journal","journal"},{"Pet recommendations","roles"}}},
    {key="skills",label="Skills",subs={{"Still missing","learn","missing"},{"Families","learn","families"},{"Next ranks","training","next"},{"All ranks","training","all"},
        {"Training plan","training","plan"}}},
    {key="ranged",label="Ranged",subs={{"Ammo","ranged","ammo"},{"Crafting and quiver","ranged","craft"}}},
    {key="gear",label="Gear",subs={{"Beast Mastery","gear","Beast Mastery"},{"Marksmanship","gear","Marksmanship"},
        {"Survival","gear","Survival"},{"Tier 0.5","sets","path"},{"Materials","sets","materials"},{"Tier 1","sets","tier1"}}},
    {key="hunter",label="Hunter",subs={{"Skill path","talents"},{"Trainer","trainer","now"},{"All spells","trainer","all"},{"Class quests","quests"}}},
    {key="fight",label="Combat",subs={{"Target","enemies","target"},{"Dungeons","enemies","dungeon"},{"Raid","enemies","raid"},{"Fight report","balance"}}},
}
local SETTINGS={{"General","general"},{"Pet food","food"},{"HUD and bars","hud"},{"Alerts","alerts"},{"Talents and combat","talents"}}
local WOW_W,HEADER=626,80

function HP.WowLayout()
    return HP.db.layout~="classic"
end

-- the pages work as in Blizzard's frame, only the case around them is another one
function HP.CockpitLayout()
    return HP.Cockpit~=nil and (HP.db.layout==nil or HP.db.layout=="cockpit")
end

-- back to the window that was open before the cockpit
function HP.LeaveCockpit()
    HP.db.layout=HP.db.oldLayout=="classic" and "classic" or "wow"
    HP.db.cockpitHint=false
end

local function skillView()
    if U.trainingPlan then return "plan" end
    return U.allRanks and "all" or "next"
end

-- which part of a page is open
function HP.PageView(page) return U.views[page] end
function HP.SetPageView(page,view) U.views[page]=view end
local firstView={trainer="now",enemies="target",sets="path",learn="missing"}

local function viewOf(page)
    if firstView[page] then return U.views[page] or firstView[page] end
    if page=="training" then return skillView() end
    if page=="ranged" then return U.rangedView or "ammo" end
    if page=="gear" then return HP.GearSpec and HP.GearSpec() or "Beast Mastery" end
end

local function subActive(sub)
    if U.page~=sub[2] then return false end
    return not sub[3] or sub[3]==viewOf(sub[2])
end

local function areaFor()
    for _,area in ipairs(AREAS) do
        for _,sub in ipairs(area.subs) do
            if subActive(sub) then return area end
        end
    end
end

local function openSub(sub)
    if sub[2]=="ranged" then
        U.rangedView=sub[3]
    elseif sub[2]=="gear" then
        HP.db.gearSpec=sub[3]
    elseif newPages[sub[2]] then
        if sub[3] then U.views[sub[2]]=sub[3] end
    elseif sub[3] then
        U.trainingPlan=sub[3]=="plan"
        U.allRanks=sub[3]=="all"
        U.useActivePlan=nil
        U.skill=nil
    end
    HP.Open(sub[2])
end

function HP.OpenArea(key)
    for _,area in ipairs(AREAS) do
        if area.key==key then
            local last=U.areaPage and U.areaPage[key]
            local target=area.subs[1]
            for _,sub in ipairs(area.subs) do
                if sub[1]==last then target=sub end
            end
            openSub(target)
        end
    end
end

-- /hpilot <page>: German and English words for the pages
local SLASH={
    pet="pet",begleiter="pet",ziel="wish",goal="wish",wunsch="wish",wish="wish",aufholen="catchup",catchup="catchup",
    journal="journal",zaehmen="journal",["zähmen"]="journal",tame="journal",empfehlungen="roles",roles="roles",
    ["fähigkeiten"]="skills",faehigkeiten="skills",skills="skills",plan="plan",lernplan="plan",lernliste="learn",learn="learn",fehlt="learn",missing="learn",familien="families",families="families",
    fernkampf="ranged",ranged="ranged",munition="ranged",ammo="ranged",herstellen="craft",craft="craft",
    ["ausrüstung"]="gear",ausruestung="gear",gear="gear",bis="gear",
    sets="sets",set="sets",tier="sets",talente="talents",talents="talents",skillweg="talents",lehrer="trainer",trainer="trainer",quests="quests",klassenquests="quests",
    gegner="enemies",enemies="enemies",scan="enemies",bosse="enemies",bosses="enemies",bilanz="balance",report="balance",kampf="balance",
    einstellungen="settings",settings="settings",optionen="settings",options="settings",config="settings",
}

function HP.Slash(message)
    local word=HP.Text(message) and message:lower():match("^%s*(%S+)")
    if not word then HP.Toggle();return end
    if word=="cockpit" then
        if not HP.Cockpit then print("|cffefd08aHunterPilot|r "..L("Restart WoW once"));return end
        if HP.CockpitLayout() then HP.LeaveCockpit() else
            HP.db.oldLayout=HP.db.layout
            HP.db.layout="cockpit"
        end
        HP.Open()
        return
    end
    local target=SLASH[word]
    if not target then
        print("|cffefd08aHunterPilot|r "..L("Commands: /hpilot pet, goal, catchup, journal, roles, skills, plan, ranged, craft, gear, sets, talents, trainer, quests, enemies, report, settings"))
        return
    end
    if target=="skills" then HP.OpenArea("skills")
    elseif target=="learn" or target=="families" then openSub({"","learn",target=="learn" and "missing" or "families"})
    elseif target=="gear" then HP.Open("gear")
    elseif target=="plan" then openSub({"Training plan","training","plan"})
    elseif target=="ranged" or target=="craft" then openSub({"","ranged",target=="craft" and "craft" or "ammo"})
    else HP.Open(target) end
end

local function headerButton(index)
    U.headerButtons=U.headerButtons or {}
    local btn=U.headerButtons[index]
    if not btn then
        btn=button(U.window,100,24,"",function(self) if self.run then self.run() end end)
        U.headerButtons[index]=btn
    end
    return btn
end

local function wowFrame()
    local frame=U.window
    if U.rock then return end
    U.rock=frame:CreateTexture(nil,"BACKGROUND",nil,-7)
    U.rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock","REPEAT","REPEAT")
    if U.rock.SetHorizTile then U.rock:SetHorizTile(true);U.rock:SetVertTile(true) end
    U.rock:SetPoint("TOPLEFT",frame,"TOPLEFT",2,20)
    U.rock:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-2,2)
    U.metal=CreateFrame("Frame",nil,frame)
    U.metal:SetPoint("TOPLEFT",frame,"TOPLEFT",0,22)
    U.metal:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",0,0)
    U.metal:SetFrameLevel((frame:GetFrameLevel() or 1)+40)
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
        pcall(NineSliceUtil.ApplyLayoutByName,U.metal,"ButtonFrameTemplateNoPortrait")
    end
    U.wowTitle=U.metal:CreateFontString(nil,"OVERLAY","GameFontNormal")
    U.wowTitle:SetPoint("TOP",U.metal,"TOP",0,-5)
    U.wowTitle:SetText("HunterPilot")
    -- the title bar sits above the window itself: dragging it moves the window
    local titleBar=CreateFrame("Frame",nil,U.metal)
    titleBar:SetPoint("TOPLEFT",frame,"TOPLEFT",0,22)
    titleBar:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-26,22)
    titleBar:SetHeight(22)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart",function() frame:GetScript("OnDragStart")(frame) end)
    titleBar:SetScript("OnDragStop",function() frame:GetScript("OnDragStop")(frame) end)
    U.titleBar=titleBar
    local ok,close=pcall(CreateFrame,"Button",nil,U.metal,"UIPanelCloseButton")
    if ok and close then
        close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",3,24)
        close:SetScript("OnClick",function() frame:Hide() end)
        U.wowClose=close
    end
    U.logo=frame:CreateTexture(nil,"ARTWORK")
    U.logo:SetSize(28,28)
    U.logo:SetPoint("TOPLEFT",frame,"TOPLEFT",14,-8)
    U.logo:SetTexture(icon)
    U.tabs={}
    for index,area in ipairs(AREAS) do
        local made,tab=pcall(CreateFrame,"Button","HunterPilotAreaTab"..index,frame,"PanelTabButtonTemplate")
        if not made or not tab then tab=button(frame,110,30,"",nil);tab.fallback=true end
        tab:SetText(L(area.label))
        if not tab.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize,tab,0) end
        tab:SetScript("OnClick",function() HP.OpenArea(area.key) end)
        tab.area=area.key
        U.tabs[index]=tab
    end
    U.gear=button(frame,26,24,"",function()
        if U.page=="settings" then HP.OpenArea(U.area or "pet") else HP.Open("settings") end
    end)
    U.gear:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-14,-10)
    U.gear.art=U.gear:CreateTexture(nil,"OVERLAY")
    U.gear.art:SetSize(16,16)
    U.gear.art:SetPoint("CENTER")
    U.gear.art:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
    U.gear:SetScript("OnEnter",function(self) tooltip(self,{title=L("Settings")}) end)
    U.gear:SetScript("OnLeave",hideTooltip)
end

local function letter(frame)
    if frame.cockpitPart then return end
    if type(frame.GetRegions)=="function" then
        for _,region in ipairs({frame:GetRegions()}) do
            if region~=U.title and type(region.GetObjectType)=="function" and region:GetObjectType()=="FontString" then
                if U.cockpit then HP.Cockpit.Dress(region,type(frame.GetFontString)=="function" and frame:GetFontString()==region) else HP.Cockpit.Undress(region) end
            end
        end
    end
    if type(frame.GetChildren)=="function" then
        for _,child in ipairs({frame:GetChildren()}) do letter(child) end
    end
end

HP.Letter=letter

local function placeContent(left,top,right,bottom)
    U.scroll:ClearAllPoints()
    U.scroll:SetPoint("TOPLEFT",U.window,"TOPLEFT",left,-top)
    U.scroll:SetPoint("BOTTOMRIGHT",U.window,"BOTTOMRIGHT",-(right or 32),bottom or 12)
    if U.journal then
        U.journal:ClearAllPoints()
        U.journal:SetPoint("TOPLEFT",U.window,"TOPLEFT",left,-top)
    end
    U.contentLeft,U.contentTop=left,top
end

local function applyLayout()
    local wow=HP.WowLayout()
    local cockpit=HP.CockpitLayout()
    if U.wow==wow and U.cockpit==cockpit then return end
    U.wow,U.cockpit=wow,cockpit
    local frame=U.window
    if wow then wowFrame() end
    if cockpit then
        HP.Cockpit.Build(frame,AREAS,icon,HP.OpenArea,function()
            if U.page=="settings" then HP.OpenArea(U.area or "pet") else HP.Open("settings") end
        end)
    end
    if HP.Cockpit then HP.Cockpit.Show(cockpit);letter(frame) end
    if U.rock then
        local blizzard=wow and not cockpit
        U.rock:SetShown(blizzard);U.metal:SetShown(blizzard);U.logo:SetShown(blizzard);U.gear:SetShown(blizzard)
        for _,tab in ipairs(U.tabs) do tab:SetShown(blizzard) end
    end
    U.side:SetShown(not wow)
    U.close:SetShown(not cockpit and not (wow and U.wowClose))
    if wow then frame:SetBackdropColor(0,0,0,0);frame:SetBackdropBorderColor(0,0,0,0) else shade(frame,palette.window) end
    frame:SetSize(cockpit and HP.Cockpit.WIDTH or wow and WOW_W or W,cockpit and HP.Cockpit.HEIGHT or H)
    if frame.SetClampRectInsets then frame:SetClampRectInsets(0,0,wow and not cockpit and 22 or 0,wow and not cockpit and -32 or 0) end
    U.title:ClearAllPoints();U.sub:ClearAllPoints()
    -- the title lies on the glass, not behind it
    for _,label in ipairs({U.title,U.sub}) do
        label:SetParent(cockpit and HP.Cockpit.frame or frame)
        if cockpit then HP.Cockpit.Dress(label,label==U.title) elseif HP.Cockpit then HP.Cockpit.Undress(label) end
    end
    U.sub:SetJustifyH(cockpit and "RIGHT" or "LEFT")
    U.sub:SetWidth(cockpit and 300 or W-SIDE-65)
    if cockpit then
        U.title:SetPoint("TOPLEFT",frame,"TOPLEFT",HP.Cockpit.LEFT,-63)
        U.sub:SetPoint("TOPRIGHT",frame,"TOPLEFT",HP.Cockpit.SCREEN+8,-66)
        placeContent(HP.Cockpit.Pixel(HP.Cockpit.LEFT),HP.Cockpit.Pixel(HP.Cockpit.TOP),HP.Cockpit.WIDTH-HP.Cockpit.SCREEN+10,78)
    elseif wow then
        U.title:SetPoint("TOPLEFT",frame,"TOPLEFT",50,-9)
        U.sub:SetPoint("TOPLEFT",frame,"TOPLEFT",50,-27)
        placeContent(16,HEADER)
    else
        U.title:SetPoint("TOPLEFT",frame,"TOPLEFT",SIDE+15,-14)
        U.sub:SetPoint("TOPLEFT",frame,"TOPLEFT",SIDE+15,-39)
        placeContent(SIDE+12,65)
    end
    for _,btn in ipairs(U.buttons or {}) do
        if HP.InWindow(btn) and btn~=U.close and not btn.plain then
            if wow then HP.RedButton(btn,true,btn.redPressed) elseif btn.red then HP.RedButton(btn,false) end
        end
    end
    if not wow and U.headerButtons then for _,btn in ipairs(U.headerButtons) do btn:Hide() end end
    tint(U.title,palette.gold);tint(U.sub,palette.muted)
end

local function renderChrome()
    if not U.wow then return end
    local settings=U.page=="settings"
    local area=not settings and areaFor()
    if area then U.area=area.key end
    -- long words in some languages: all tabs shrink a little until they fit
    local total=0
    for _,tab in ipairs(U.tabs) do total=total+(tab:GetWidth() or 110)-2 end
    local size=math.min(1,(WOW_W-20)/total)
    local x=12/size
    for index,tab in ipairs(U.tabs) do
        tab:SetScale(size)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT",U.window,"BOTTOMLEFT",x,2)
        local on=area and tab.area==area.key
        if tab.fallback then segment(tab,on)
        elseif on and PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab,tab)
        elseif PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab,tab) end
        x=x+(tab:GetWidth() or 110)-2
    end
    if U.cockpit then HP.Cockpit.Update(U.pet,area and area.key,settings) end
    segment(U.gear,settings)
    local list={}
    if settings then
        for _,entry in ipairs(SETTINGS) do
            list[#list+1]={label=entry[1],on=(U.settingsTab or "general")==entry[2],
                run=function() U.settingsTab=entry[2];HP.Render() end}
        end
    elseif area then
        for _,sub in ipairs(area.subs) do
            list[#list+1]={label=sub[1],on=subActive(sub),run=function() openSub(sub) end}
            if subActive(sub) then
                U.areaPage=U.areaPage or {}
                U.areaPage[area.key]=sub[1]
            end
        end
    end
    -- one page alone needs no button
    if #list<2 then list={} end
    local bx,sum,widths=U.cockpit and HP.Cockpit.LEFT or 16,0,{}
    for index,entry in ipairs(list) do
        local btn=headerButton(index)
        btn.run=entry.run
        btn:SetText(L(entry.label))
        local label=btn:GetFontString()
        if label and label.SetWidth then label:SetWidth(0) end
        local width=label and label.GetStringWidth and label:GetStringWidth() or 0
        if type(width)~="number" or width<=0 then width=#L(entry.label)*6 end
        widths[index]=math.max(#list>5 and 56 or 80,math.floor(width+(#list>5 and 18 or 30)))
        sum=sum+widths[index]+4
    end
    -- many pages with long names: all a little narrower, so the last one stays in the window
    local room=WOW_W-32
    local by=U.cockpit and -91 or -48
    for index,entry in ipairs(list) do
        local btn,width=headerButton(index),widths[index]
        if sum>room then
            width=math.floor(width*room/sum)
            local label=btn:GetFontString()
            if label and label.SetWidth then label:SetWidth(width-8);label:SetWordWrap(false) end
        end
        if U.cockpit then bx,by,width=HP.Cockpit.Pixel(bx),HP.Cockpit.Pixel(by),HP.Cockpit.Pixel(width) end
        btn:SetWidth(width)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT",U.window,"TOPLEFT",bx,by)
        bx=bx+width+4
        segment(btn,entry.on)
        btn:Show()
    end
    -- hiding and showing them all on every refresh would swallow a click now and then
    for index=#list+1,#(U.headerButtons or {}) do U.headerButtons[index]:Hide() end
end

function HP.CreateUI()
    U.page="pet"
    local frame=surface("Frame",UIParent,"HunterPilotWindow")
    U.window=frame
    frame:SetSize(W,H);frame:SetFrameStrata("HIGH");shade(frame,palette.window)
    draggable(frame,"windowPosition")
    frame:HookScript("OnDragStop",function(self) if U.cockpit then HP.Cockpit.Settle(self) end end)
    position(frame,"windowPosition","CENTER",0,0)
    tinsert(UISpecialFrames,"HunterPilotWindow")
    frame:SetScript("OnHide",function()
        -- closing the window with the note open counts as read
        if U.hinted and HP.db.cockpitHint=="window" then HP.db.cockpitHint=false end
        if U.map then U.map:Hide() end
        if U.journal then U.journal.search:ClearFocus() end
        HP.RefreshAspectBanner()
    end)

    local side=surface("Frame",frame)
    U.side=side
    side:SetPoint("TOPLEFT");side:SetPoint("BOTTOMLEFT");side:SetWidth(SIDE);shade(side,palette.side)
    local emblem=side:CreateTexture(nil,"ARTWORK")
    emblem:SetTexture(icon);emblem:SetSize(32,32);emblem:SetPoint("TOPLEFT",side,"TOPLEFT",9,-8)
    local title=font(side,"GameFontNormalLarge",46,15,SIDE-51)
    title:SetText("HunterPilot");tint(title,palette.gold)
    for i,page in ipairs(pages) do
        local tab=button(side,SIDE-16,27,L(page[2]),function() HP.Open(page[1]) end)
        tab:SetPoint("TOPLEFT",side,"TOPLEFT",8,-54-(i-1)*28)
        tab.selected=tab:CreateTexture(nil,"ARTWORK")
        tab.selected:SetColorTexture(.90,.74,.41,1)
        tab.selected:SetPoint("TOPLEFT",tab,"TOPLEFT",0,-3);tab.selected:SetPoint("BOTTOMLEFT",tab,"BOTTOMLEFT",0,3)
        tab.selected:SetWidth(2)
        U.nav[page[1]]=tab
    end
    local version=font(side,"GameFontDisableSmall",12,0,SIDE-22)
    version:ClearAllPoints();version:SetPoint("BOTTOMLEFT",side,"BOTTOMLEFT",12,12)
    version:SetText(HP.version)
    local close=button(frame,30,26,"×",function() frame:Hide() end)
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-10,-10)
    U.close=close
    U.title=font(frame,"GameFontNormalLarge",SIDE+15,14,W-SIDE-65)
    tint(U.title,palette.gold)
    U.sub=font(frame,"GameFontHighlightSmall",SIDE+15,39,W-SIDE-65)
    tint(U.sub,palette.muted)

    U.scroll=CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate")
    U.scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",SIDE+12,-65)
    U.scroll:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-32,12)
    U.body=CreateFrame("Frame",nil,U.scroll)
    U.contentWidth=W-SIDE-44
    U.body:SetSize(U.contentWidth,60)
    U.scroll:SetScrollChild(U.body)
    -- scrolling stops on whole pixels, too
    U.scroll:HookScript("OnVerticalScroll",function(self,offset)
        offset=HP.Number(offset)
        if not U.cockpit or not offset or self.settling then return end
        -- the scroll bar answers with an event of its own, and never beyond the end of the page
        local whole=HP.Cockpit.Pixel(offset,true)
        if math.abs(whole-offset)>.01 then
            self.settling=true
            self:SetVerticalScroll(whole)
            self.settling=nil
        end
    end)
    frame:Hide()

    local hud=surface("Button",UIParent,"HunterPilotHUD")
    U.hud=hud
    hud:SetSize(294,188);hud:SetFrameStrata("MEDIUM")
    draggable(hud,"hudPosition",function() return HP.db.lockHUD or HP.Call(InCombatLockdown)==true end)
    position(hud,"hudPosition","BOTTOM",0,178)
    hud:SetScript("OnClick",function() HP.Toggle() end)
    hud.portrait=hud:CreateTexture(nil,"ARTWORK")
    hud.portrait:SetSize(28,28);hud.portrait:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-7)
    hud.portrait:SetTexture(icon)
    hud:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE","pet")
    hud:SetScript("OnEvent",updatePetPortrait)
    hud.label=font(hud,"GameFontNormalLarge",44,12,190);hud.label:SetWordWrap(false)
    tint(hud.label,{.94,.95,.98})
    hud.levelBadge=surface("Frame",hud)
    hud.levelBadge:SetSize(43,18)
    hud.levelBadge:SetPoint("TOPLEFT",hud,"TOPLEFT",44,-12)
    hud.levelBadge.label=hud.levelBadge:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    hud.levelBadge.label:SetAllPoints()
    hud.levelBadge.label:SetJustifyH("CENTER")
    tint(hud.levelBadge.label,palette.gold)
    hud.levelBadge:Hide()
    hud.eta=font(hud,"GameFontHighlightSmall",9,114,226);hud.eta:SetWordWrap(false)
    tint(hud.eta,palette.gold);hud.eta:Hide()
    hud.health=hudVital(hud,40,19,L("Health"),palette.green)
    hud.power=hudVital(hud,64,13,L("Focus"),{.92,.55,.26})
    hud.bar=hudVital(hud,82,13,L("XP"),palette.gold)
    local loyalty=CreateFrame("Frame",nil,hud)
    hud.loyalty=loyalty
    loyalty:SetSize(191,14);loyalty:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-99)
    loyalty:EnableMouse(true)
    loyalty.label=font(loyalty,"GameFontHighlightSmall",0,0,90)
    tint(loyalty.label,palette.muted)
    loyalty.track=bar(loyalty,96)
    loyalty.track:SetHeight(5);loyalty.track:SetPoint("TOPLEFT",loyalty,"TOPLEFT",91,-3)
    loyalty.track:SetMinMaxValues(0,6)
    for rank=1,5 do
        local mark=loyalty.track:CreateTexture(nil,"OVERLAY")
        mark:SetSize(1,5);mark:SetPoint("LEFT",loyalty.track,"LEFT",rank*16,0)
        mark:SetColorTexture(palette.panel[1],palette.panel[2],palette.panel[3],1)
    end
    loyalty:SetScript("OnEnter",function(self)
        local pet=U.pet
        if not pet then return end
        local rank=pet.rank
        local detail=rank and fmt(L("Rank %d of 6"),rank) or L("Loyalty rank unavailable")
        local name=pet.loyalty or (rank and HP.LoyaltyName(rank))
        if name then detail=name.."\n"..detail end
        local progress=rank and rank<6 and HP.LoyaltyProgress(pet)
        if progress and progress.share then
            detail=detail.."\n"..fmt(L("Loyalty rank %d, estimated: %d%%"),rank+1,math.floor(progress.share*100))
                .."\n"..table.concat(HP.LoyaltyLines(progress),"\n")
        end
        tooltip(self,{title=L("Pet loyalty"),detail=detail})
    end)
    loyalty:SetScript("OnLeave",hideTooltip)

    local happiness=surface("Button",hud)
    hud.happiness=happiness
    happiness:SetSize(32,32);happiness:SetPoint("CENTER",hud.portrait,"CENTER")
    happiness:SetBackdropColor(0,0,0,0)
    happiness:RegisterForClicks("LeftButtonUp")
    happiness:SetScript("OnClick",function() HP.Toggle() end)
    happiness.art=happiness:CreateTexture(nil,"OVERLAY")
    happiness.art:SetSize(6,6)
    happiness.art:SetPoint("BOTTOMRIGHT",happiness,"BOTTOMRIGHT",-1,1)
    happiness:SetScript("OnEnter",function(self)
        local pet=U.pet
        if not pet then return end
        local detail=HP.HappinessLabel(pet.mood)
        if pet.damagePercentage then detail=detail.."\n"..fmt(L("%d%% of normal damage"),pet.damagePercentage) end
        if pet.loyaltyRate and pet.loyaltyRate~=0 then
            detail=detail.."\n"..L(pet.loyaltyRate>0 and "Loyalty increasing" or "Loyalty decreasing")
        end
        tooltip(self,{title=L("Happiness"),detail=detail})
    end)
    happiness:SetScript("OnLeave",hideTooltip)

    hud.wish=button(hud,46,20,L("Goal"),function()
        local project=HP.db.wishPet
        local spot=project and not project.guid and not project.petNumber and HP.WishSpot(project)
        if spot then HP.ShowMap(spot,project.name) else HP.Open(hud.wishPage or "wish") end
    end)
    hud.wish:SetPoint("TOPRIGHT",hud,"TOPRIGHT",-9,-129)
    hud.food=button(hud,124,21,L("Find pet food"),function()
        U.foodSources=true
        HP.Open("pet")
    end)
    hud.food:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-129)
    hud.food:Hide()
    hud.trainingGoal=button(hud,276,19,"",function(self)
        if self.spot then HP.ShowMap(self.spot,self.spot.name) else HP.Open("training") end
    end)
    hud.trainingGoal:GetFontString():SetWordWrap(false)
    hud.trainingGoal:SetScript("OnEnter",function(self)
        shade(self,palette.raised)
        tooltip(self,{title=self.goalTitle,detail=self.goalDetail})
    end)
    hud.trainingGoal:SetScript("OnLeave",function(self)
        shade(self,palette.panel)
        hideTooltip()
    end)
    hud.trainingGoal:Hide()
    hud:SetScript("OnUpdate",function(self,elapsed)
        self.predictionElapsed=(self.predictionElapsed or 0)+elapsed
        if self.predictionElapsed<10 then return end
        self.predictionElapsed=0
        updateHUDPrediction(self)
        if self.ammo:IsShown() then updateHUDAmmo(self.ammo) end
    end)
    hud:SetScript("OnEnter",function(self)
        local detail=self.detail and self.detail~="" and (self.detail.."\n") or ""
        tooltip(self,{title=U.pet and U.pet.name,detail=detail..L("Drag the HUD with the left mouse button when unlocked. Click to open HunterPilot.")})
    end)
    hud:SetScript("OnLeave",hideTooltip)
    hud:Hide()

    local ammo=surface("Button",hud)
    hud.ammo=ammo
    shade(ammo,palette.side)
    ammo:SetSize(199,22)
    ammo:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-153)
    ammo:SetScript("OnClick",function() HP.Open("ranged") end)
    ammo.iconArt=ammo:CreateTexture(nil,"ARTWORK")
    ammo.iconArt:SetSize(15,15);ammo.iconArt:SetPoint("LEFT",ammo,"LEFT",4,0)
    ammo.stock=strongLabel(ammo,111,12)
    ammo.stock:SetPoint("LEFT",ammo,"LEFT",23,0)
    ammo.time=strongLabel(ammo,80,12)
    ammo.time:SetJustifyH("RIGHT")
    ammo.time:SetPoint("RIGHT",ammo,"RIGHT",-4,0)
    tint(ammo.time,palette.gold)
    ammo.track=bar(ammo,55)
    ammo.track:SetHeight(4)
    ammo.track:SetPoint("LEFT",ammo,"LEFT",135,0)
    ammo:SetScript("OnEnter",function(owner)
        tooltip(owner,{title=HP.ItemName(owner.item,L("Ammo")),item=owner.item,detail=owner.detail})
    end)
    ammo:SetScript("OnLeave",hideTooltip)
    ammo.vendor=button(ammo,68,17,L("Vendor"),function()
        local spot,item=HP.FindAmmoVendor(HP.RangedSetup())
        if spot then HP.ShowMap(spot,spot.name..(item and (" · "..item.name) or ""))
        else HP.Open("ranged") end
    end)
    ammo.vendor:SetPoint("RIGHT",ammo,"RIGHT",-5,0)
    hud.trainingGoal:SetPoint("BOTTOMLEFT",ammo,"TOPLEFT",0,3)

    local combat=surface("Frame",UIParent,"HunterPilotCombatHUD")
    hud.combat=combat
    shade(combat,palette.side)
    combat:SetFrameStrata("MEDIUM")
    combat:SetFrameLevel(hud:GetFrameLevel()+1)
    combat:SetSize(combatWidth,combatHeight)
    combat:SetResizable(true)
    combat:SetDontSavePosition(true)
    combat.maxWidth=math.max(combatWidth,HP.Number(UIParent:GetWidth()) or combatWidth)
    combat.maxHeight=math.max(combatHeight,HP.Number(UIParent:GetHeight()) or combatHeight)
    combat:SetResizeBounds(minCombatWidth,combatHeight,combat.maxWidth,combat.maxHeight)
    installDock(combat,{detached="combatDetached",locked="lockCombatHUD",position="combatPosition",
        point="TOPLEFT",anchor=ammo,relative="BOTTOMLEFT",x=0,y=-3,fallback=-140})
    combat.track=bar(combat,combatWidth-combatSideWidth)
    combat.track:SetHeight(combatHeight-6);combat.track:SetPoint("TOPLEFT",combat,"TOPLEFT",4,-3)
    -- the side panel: range in its colour, the distance below it (or beside it on a single row)
    combat.side=CreateFrame("Frame",nil,combat)
    combat.side:SetPoint("TOPLEFT",combat.track,"TOPRIGHT",6,0)
    combat.side:SetPoint("BOTTOMRIGHT",combat,"BOTTOMRIGHT",-5,3)
    combat.range=strongLabel(combat.side,combatSideWidth-12,13)
    combat.range:SetShadowColor(0,0,0,1)
    combat.range:SetShadowOffset(1,-1)
    combat.distance=strongLabel(combat.side,combatSideWidth-12,11)
    combat.distance:SetTextColor(.86,.87,.89)
    combat.time=strongLabel(combat.track,combatWidth-combatSideWidth-10,12)
    combat.time:SetPoint("CENTER",combat.track,"CENTER",0,1)
    combat.time:SetDrawLayer("OVERLAY",2)
    combat.time:SetWordWrap(false)
    combat.track:SetMinMaxValues(0,1)
    combat.travel=combat.track:CreateTexture(nil,"BACKGROUND",nil,1)
    combat.travel:SetAllPoints()
    combat.travel:SetColorTexture(.13,.36,.25,1)
    combat.zone=combat.track:CreateTexture(nil,"BACKGROUND",nil,2)
    combat.zone:SetPoint("TOPRIGHT",combat.track,"TOPRIGHT")
    combat.zone:SetPoint("BOTTOMRIGHT",combat.track,"BOTTOMRIGHT")
    combat.split=combat.track:CreateTexture(nil,"OVERLAY",nil,1)
    combat.split:SetPoint("TOP",combat.zone,"TOPLEFT")
    combat.split:SetPoint("BOTTOM",combat.zone,"BOTTOMLEFT")
    combat.split:SetWidth(2)
    combat.split:SetColorTexture(.99,.88,.66,1)
    combat.elapsed=combat.track:CreateTexture(nil,"OVERLAY")
    combat.elapsed:SetPoint("BOTTOMLEFT",combat.track,"BOTTOMLEFT")
    combat.elapsed:SetHeight(4)
    combat.elapsed:SetColorTexture(1,1,1,1)
    combat.meleeColor={.49,.72,.98}
    combat.melee=bar(combat,combatWidth-combatSideWidth)
    combat.melee:SetMinMaxValues(0,1)
    combat.melee:SetStatusBarColor(.31,.53,.78,1)
    combat.melee.caption=strongLabel(combat.melee,combatWidth-combatSideWidth-10,12)
    combat.melee.caption:SetPoint("CENTER",combat.melee,"CENTER")
    combat.melee:Hide()
    combat.offhand=bar(combat,combatWidth-combatSideWidth)
    combat.offhand:SetMinMaxValues(0,1)
    combat.offhand:SetStatusBarColor(.47,.40,.78,1)
    combat.offhand.caption=strongLabel(combat.offhand,combatWidth-combatSideWidth-10,12)
    combat.offhand.caption:SetPoint("CENTER",combat.offhand,"CENTER")
    combat.offhand:Hide()
    combat:SetScript("OnSizeChanged",function(self,width,height)
        local rows=self.rows or 1
        local rowHeight=(height-combatRowGap*(rows-1))/rows
        self.track:SetSize(width-combatSideWidth,rowHeight-6)
        self.range:ClearAllPoints()
        self.distance:ClearAllPoints()
        if rows>1 then
            self.range:SetPoint("BOTTOM",self.side,"CENTER",0,1)
            self.range:SetJustifyH("CENTER")
            self.distance:SetPoint("TOP",self.side,"CENTER",0,-2)
            self.distance:SetJustifyH("CENTER")
            self.range:SetWidth(combatSideWidth-12)
        else
            self.range:SetPoint("LEFT",self.side,"LEFT",0,0)
            self.range:SetJustifyH("LEFT")
            self.distance:SetPoint("RIGHT",self.side,"RIGHT",0,0)
            self.distance:SetJustifyH("RIGHT")
            self.range:SetWidth(60)
        end
        self.time:SetWidth(width-combatSideWidth-10)
        local row=1
        for _,extra in ipairs({self.dual and self.melee or false,self.hasOffhand and self.offhand or false}) do
            if extra then
                extra:ClearAllPoints()
                extra:SetPoint("TOPLEFT",self,"TOPLEFT",4,-(row*(rowHeight+combatRowGap)+3))
                extra:SetSize(width-combatSideWidth,rowHeight-6)
                extra.caption:SetWidth(width-combatSideWidth-10)
                row=row+1
            end
        end
    end)
    local grip=CreateFrame("Button",nil,combat)
    combat.grip=grip
    grip:SetSize(15,15)
    grip:SetPoint("BOTTOMRIGHT",combat,"BOTTOMRIGHT",-1,1)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown",function(_,mouse)
        if mouse~="LeftButton" or not combat.unlocked or HP.Call(InCombatLockdown)==true then return end
        hideTooltip()
        combat:StartSizing("BOTTOMRIGHT")
        combat.resizing=true
    end)
    grip:SetScript("OnMouseUp",function(_,mouse)
        if mouse=="LeftButton" then stopCombatResize(combat) end
    end)
    grip:SetScript("OnEnter",function(self) tooltip(self,{title=L("Drag corner to resize")}) end)
    grip:SetScript("OnLeave",hideTooltip)
    grip:Hide()
    combat.rangeShortNames={shot="In shot range",melee="In melee range",both="Melee and shot",dead="Dead zone",
        out="Too far",unknown="Distance"}
    combat.rangeColors={shot=palette.green,melee=palette.gold,both=palette.green,dead={1,.55,.25},out=palette.red,
        unknown=palette.muted}
    combat.timerNames={shot="Auto Shot",waiting="Waiting for shot"}
    combat.phaseNames={move="Move",hold="Stand still",stop="Stop moving"}
    combat.phaseColors={move=palette.green,hold=palette.gold,stop=palette.red}
    combat:Hide()
    hud.hawks=newHawkHUD(hud)
    hud.advisories=newAdvisoryStrip(hud)
    U.aspectBanner=newAspectBanner()
    -- (the pet's name, health and focus keep the game's own font)
    for _,frame in ipairs({hud.ammo,hud.combat,hud.hawks,hud.advisories,U.aspectBanner}) do crisp(frame) end
    local hudBars={}
    for _,track in ipairs(U.statusBars or {}) do
        if not HP.InWindow(track) then hudBars[#hudBars+1]=track end
    end
    -- the combat bar and the hawk timers live inside the HUD: no frame of their own
    HP.Skin.HUD({hud,hud.advisories,U.aspectBanner},{hud.wish,hud.food,ammo.vendor},hudBars,{hud.combat})

    -- In combat the HUD cannot grow: the secure pet and tracking bars hang on
    -- it. So it makes room for the combat bar and the hawks when a fight starts.
    local guard=CreateFrame("Frame")
    guard:RegisterEvent("PLAYER_REGEN_DISABLED")
    guard:RegisterEvent("PLAYER_REGEN_ENABLED")
    guard:SetScript("OnEvent",function(_,event)
        U.reserveCombat=event=="PLAYER_REGEN_DISABLED"
        pcall(resizeHUD,hud,true)
    end)

    local driver=CreateFrame("Frame",nil,UIParent)
    local animationElapsed,rangeElapsed=0,0
    driver:SetScript("OnUpdate",function(_,elapsed)
        local combatEnabled=HP.db.combatHUD and (HP.db.combatDetached or HP.db.hud)
        local hawksEnabled=HP.db.hawkTimers and (HP.db.hawksDetached or HP.db.hud)
        local advisoriesEnabled=HP.db.showAdvisories and (HP.db.advisoriesDetached or HP.db.hud)
        if not combatEnabled and not hawksEnabled and not advisoriesEnabled then return end
        animationElapsed=animationElapsed+elapsed
        rangeElapsed=rangeElapsed+elapsed
        if animationElapsed<.05 then return end
        local checkRange=rangeElapsed>=.2
        if checkRange then rangeElapsed=0 end
        animationElapsed=0
        if combatEnabled then updateHUDCombat(hud,checkRange) end
        if hawksEnabled then updateHUDHawks(hud,checkRange) end
        if checkRange then resizeHUD(hud) end
        if advisoriesEnabled and checkRange then updateAdvisoryStrip(hud) end
    end)

    if Minimap then
        local mini=CreateFrame("Button","HunterPilotMinimap",Minimap)
        U.mini=mini
        mini:SetSize(26,26);mini:SetPoint("TOPLEFT",Minimap,"TOPLEFT",1,-1)
        mini:SetNormalTexture(icon)
        mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
        mini:RegisterForClicks("LeftButtonUp","RightButtonUp")
        mini:SetScript("OnClick",function(_,mouse) if mouse=="RightButton" then HP.Open("settings") else HP.Toggle() end end)
        mini:SetScript("OnEnter",function(self) tooltip(self,{title="HunterPilot",detail=L("Right-click for settings")}) end)
        mini:SetScript("OnLeave",hideTooltip)
    end
end

local function row(title,detail,options)
    options=options or {}
    U.used=U.used+1
    local btn=U.rows[U.used]
    if not btn then
        btn=surface("Button",U.body)
        btn.listRow=true
        btn.rule=btn:CreateTexture(nil,"ARTWORK")
        btn.rule:SetPoint("BOTTOMLEFT",btn,"BOTTOMLEFT",0,-2)
        btn.rule:SetPoint("BOTTOMRIGHT",btn,"BOTTOMRIGHT",0,-2)
        btn.rule:SetHeight(1)
        btn.rule:SetColorTexture(.11,.22,.27,1)
        btn.title=font(btn,"GameFontHighlight",10,10,U.contentWidth-20)
        btn.detail=font(btn,"GameFontHighlightSmall",10,29,U.contentWidth-20)
        -- a little air between wrapped lines, the texts read less cramped
        btn.detail:SetSpacing(3)
        tint(btn.detail,palette.muted)
        btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
        btn:SetScript("OnClick",function(self,mouse)
            if mouse=="RightButton" then
                if self.rightAction then self.rightAction() end
            elseif self.action then self.action() end
        end)
        btn:SetScript("OnEnter",function(self) if self.tip then tooltip(self,self.tip) end end)
        btn:SetScript("OnLeave",hideTooltip)
        U.rows[U.used]=btn
    end
    local inset=options.inset or 0
    local rowWidth=U.contentWidth-inset
    local place=U.cockpit and HP.Cockpit.Pixel or function(value) return value end
    U.y=place(U.y)
    btn:ClearAllPoints();btn:SetPoint("TOPLEFT",U.body,"TOPLEFT",place(inset),-U.y)
    -- compact rows: small icon, little air, for long lists
    local compact=options.compact
    local top=compact and 6 or 10
    local valueWidth=options.valueWidth or 104
    local left=options.icon and (compact and 34 or 50) or 10
    local width=rowWidth-left-10-(options.button and 140 or 0)-(options.value and valueWidth+6 or 0)
    btn.title:ClearAllPoints();btn.title:SetPoint("TOPLEFT",btn,"TOPLEFT",place(left),-place(top))
    btn.title:SetWidth(width)
    btn.detail:SetWidth(width)
    btn.title:SetText(title);tint(btn.title,options.color or palette.gold)
    btn.detail:SetText(detail or "")
    tint(btn.detail,options.detailColor or palette.muted)
    btn.detail:ClearAllPoints()
    local titleHeight=math.max(15,btn.title:GetStringHeight() or 0)
    btn.detail:SetPoint("TOPLEFT",btn,"TOPLEFT",place(left),-place(titleHeight+top+(compact and 3 or 5)))
    local detailHeight=detail and detail~="" and math.max(13,btn.detail:GetStringHeight() or 0)+3 or 0
    local height=titleHeight+detailHeight+(compact and 13 or 24)
    if options.icon then
        if not btn.icon then
            btn.icon=btn:CreateTexture(nil,"ARTWORK")
            btn.icon:SetPoint("LEFT",btn,"LEFT",9,0)
            btn.icon:SetTexCoord(.08,.92,.08,.92)
        end
        btn.icon:SetSize(compact and 18 or 32,compact and 18 or 32)
        btn.icon:SetTexture(options.icon)
        btn.icon:Show()
        height=math.max(height,compact and 28 or 44)
    elseif btn.icon then btn.icon:Hide() end
    if options.value then
        if not btn.value then
            btn.value=font(btn,"GameFontHighlight",0,0,104)
            btn.value:SetJustifyH("RIGHT")
            btn.value:ClearAllPoints();btn.value:SetPoint("RIGHT",btn,"RIGHT",-10,0)
        end
        btn.value:SetWidth(valueWidth)
        btn.value:SetText(options.value)
        tint(btn.value,options.valueColor or {1,1,1})
        btn.value:Show()
    elseif btn.value then btn.value:Hide() end

    if options.values then
        if not btn.values then btn.values={} end
        local columns=options.columns or 2
        local columnWidth=(width-12*(columns-1))/columns
        local fieldHeight=0
        for i=#options.values+1,#btn.values do btn.values[i].label:Hide();btn.values[i].value:Hide() end
        for i,field in ipairs(options.values) do
            if not btn.values[i] then
                btn.values[i]={
                    label=font(btn,"GameFontDisableSmall",0,0,columnWidth),
                    value=font(btn,"GameFontHighlightSmall",0,0,columnWidth),
                }
                btn.values[i].value:SetSpacing(3)
            end
            local label,value=btn.values[i].label,btn.values[i].value
            local x=10+(i-1)*(columnWidth+12)
            label:ClearAllPoints();label:SetPoint("TOPLEFT",btn,"TOPLEFT",place(x),-place(height))
            label:SetWidth(columnWidth);label:SetText(field[1]);label:Show()
            local labelHeight=math.max(13,label:GetStringHeight() or 0)
            value:ClearAllPoints();value:SetPoint("TOPLEFT",btn,"TOPLEFT",place(x),-place(height+labelHeight+5))
            value:SetWidth(columnWidth);value:SetText(field[2]);value:Show()
            tint(value,field[3] or {1,1,1})
            fieldHeight=math.max(fieldHeight,labelHeight+5+math.max(13,value:GetStringHeight() or 0))
        end
        height=height+fieldHeight+14
    elseif btn.values then
        for _,field in ipairs(btn.values) do field.label:Hide();field.value:Hide() end
    end

    if options.progress then
        btn.progress=btn.progress or bar(btn,U.contentWidth-20)
        btn.progress:ClearAllPoints();btn.progress:SetPoint("TOPLEFT",btn,"TOPLEFT",10,-height)
        barValue(btn.progress,options.progress)
        local ground=U.cockpit and HP.Cockpit.C.line or U.wow and HP.Warm({.22,.25,.29}) or {.22,.25,.29}
        local fill=U.cockpit and HP.Cockpit.C.cyan or {.90,.74,.41}
        btn.progress:SetStatusBarColor(fill[1],fill[2],fill[3],1)
        btn.progress.background:SetColorTexture(ground[1],ground[2],ground[3],1)
        btn.progress:Show()
        height=height+16
    elseif btn.progress then btn.progress:Hide() end

    if options.button then
        if not btn.control then
            btn.control=button(btn,132,24,"",function(self) self.action() end)
            btn.control:SetPoint("RIGHT",btn,"RIGHT",-9,0)
        end
        btn.control.action=options.action
        btn.control:SetText(options.button)
        highlight(btn.control,not U.cockpit)
        btn.control:Show()
        height=math.max(height,compact and 34 or 42)
    elseif btn.control then
        btn.control:Hide()
        btn.control.action=nil
    end
    height=place(height)
    btn:SetSize(rowWidth,height)
    btn.action,btn.tip,btn.rightAction=not options.button and options.action or nil,options.tip,options.rightAction
    shade(btn,options.selected and palette.raised or palette.panel)
    if options.section then
        btn:SetBackdropColor(0,0,0,0)
        btn:SetBackdropBorderColor(0,0,0,0)
    end
    btn.rule:SetShown(U.cockpit and not options.section or false)
    btn:Show()
    U.y=U.y+height+(compact and 3 or 6)
    return btn
end

local function section(title, detail)
    row(title,detail,{section=true})
end

local function locationRow(spot, training)
    local place=HP.MapName(spot.map)..fmt("  (%.1f / %.1f)",spot.x*100,spot.y*100)
    local level=spot.level and spot.level>0 and fmt(L("Wild beast level approx. %d"),spot.level)
    if level and not spot.eligible then level=level.." · "..L("Not yet tameable by level") end
    local detail=place..(level and ("\n"..level) or "")
    if training then detail=training.."\n\n"..detail end
    row(training and fmt(L("Tame %s"),spot.name) or spot.name,detail,{
        inset=16,button=L("Show on map"),action=function() HP.ShowMap(spot,spot.name) end,
        tip={title=spot.name,detail=place,creatureID=spot.creatureID},
    })
end

local function foodSourceRows(pet)
    if not U.foodSources then return end
    local spot=HP.NearestFoodVendor(pet)
    if spot then
        row(L("Nearest known food vendor"),spot.name.." · "..HP.MapName(spot.map),{
            button=L("Set waypoint"),action=function() HP.Waypoint(spot,spot.name);HP.ShowMap(spot,spot.name) end,
        })
    else row(L("No confirmed food vendor within range")) end
    local map=HP.MapPosition()
    local cache=U.foodDrops
    if not cache or cache.guid~=pet.guid or cache.map~=map or HP.Now()>=cache.expires then
        cache={guid=pet.guid,map=map,expires=HP.Now()+15,spot=HP.NearbyFoodDrop(pet)}
        U.foodDrops=cache
    end
    local drop=cache.spot
    if drop then
        local text=HP.ItemName(drop.item,tostring(drop.item)).." · "..drop.name.."\n"..HP.MapName(drop.map)
        row(L("Food dropped nearby"),text,{button=L("Show on map"),action=function() HP.ShowMap(drop,drop.name) end})
    else row(L("No matching local food drop recorded"),L("Local drop hints use QuestieDB Forever.")) end
end

local function trainingPointRows(pet)
    local detail=pet.points and fmt(L("%d free / %d total"),pet.points,pet.total) or "—"
    if pet.debt then detail=detail.."\n"..fmt(L("%d points short. Levels and loyalty make up for it."),pet.debt) end
    local level,rank=pet.level,pet.rank
    if not (level and level>0) then level=nil end
    -- no forecast when the game counts differently
    local known=level and rank and (not pet.total or pet.total==HP.TrainingTotal(level,rank))
    if known then
        local total=HP.TrainingTotal(level,rank)
        if level<60 and rank>1 then
            detail=detail.."\n"..fmt(L("Pet level %d: +%d"),level+1,HP.TrainingTotal(level+1,rank)-total)
        end
        if rank<6 then detail=detail.."\n"..fmt(L("Loyalty rank %d: +%d"),rank+1,HP.TrainingTotal(level,rank+1)-total) end
    end
    row(L("Training points"),detail,{
        button=L("Missing skills"),action=function() U.trainingPlan=true;U.useActivePlan=nil;HP.Open("training") end,
    })
    if not level then return end
    local ranks={}
    for i=1,6 do ranks[i]=i==rank and "|cff8ad1b3"..fmt(L("Rank %d"),i).."|r" or fmt(L("Rank %d"),i) end
    local values={{L("Loyalty"),table.concat(ranks,"\n")}}
    for column,step in ipairs(HP.TrainingLevels(level)) do
        local lines={}
        for i=1,6 do
            local points=HP.TrainingTotal(step,i)
            lines[i]=column==1 and i==rank and "|cff8ad1b3"..points.."|r" or tostring(points)
        end
        values[#values+1]={fmt(L("Lv. %d"),step),table.concat(lines,"\n")}
    end
    row(L("Training points by level and loyalty"),
        L("Total points: pet level × (loyalty rank − 1). Your pet's place is green."),{values=values,columns=#values})
end

local function loyaltyRow(pet)
    local progress=HP.LoyaltyProgress(pet)
    if not progress then return end
    local lines=HP.LoyaltyLines(progress)
    if progress.share then
        if pet.loyaltyRate and pet.loyaltyRate<0 then
            lines[#lines+1]=L("Your pet is losing loyalty and the time stands still. Feed it.")
        elseif progress.share>=1 then
            lines[#lines+1]=L("Both reached, the next rank should come soon.")
        elseif not progress.whole then
            lines[#lines+1]=L("HunterPilot did not see this rank begin, so the next one may come sooner.")
        end
        lines[#lines+1]=L("Estimated by the rules from Classic. The game does not show this progress.")
    end
    for i=1,5 do
        local step=progress.steps[i]
        if step then
            lines[#lines+1]=fmt(L("Measured: rank %d to %d in %d min with %d XP"),i,i+1,math.floor(step.seconds/60),step.xp)
        end
    end
    if #lines==0 then return end
    row(progress.share and fmt(L("Way to loyalty rank %d"),pet.rank+1) or L("Loyalty"),table.concat(lines,"\n"),
        {progress=progress.share and {xp=progress.share*100,goal=100}})
end

local function petPage(pet)
    if not pet then
        row(L("No active pet"),nil,{button=L("Find a pet"),action=function() HP.Open("journal") end})
        return
    end
    if U.hud.care and U.hud.care.noFood then
        row(L("No compatible pet food"),nil,{
            button=L(U.foodSources and "Hide food sources" or "Find pet food"),
            action=function() U.foodSources=not U.foodSources;HP.Render() end,
        })
        foodSourceRows(pet)
    end
    local session=HP.session
    local rate=HP.XPRate(session,HP.Now())
    local remaining=pet.xp and pet.goal and pet.goal>0 and pet.xp<=pet.goal and pet.goal-pet.xp
    local nextLevel=pet.level and remaining and fmt(L("%s XP to level %d"),num(remaining),pet.level+1)
    local minutes=HP.XPMinutes(pet,HP.RecentXPRate(session,HP.Now()))
    if nextLevel and minutes then
        nextLevel=nextLevel.."\n"..fmt(L("Approx. %d min to level"),minutes)
    end
    row(xpText(pet),nextLevel,{progress=pet})
    row(L("XP since summoning"),rate and fmt(L("%s XP/h"),num(rate)),{
        button=L("Reset XP counter"),action=function() HP.session=nil;HP.Refresh() end,
        values={
            {L("Last gain"),session and session.last and fmt(L("+%s XP"),num(session.last)) or "—"},
            {L("Total XP gained"),fmt(L("%s XP"),num(session and session.total or 0))},
        },
    })

    local loyalty=pet.loyalty or "—"
    if pet.rank then
        loyalty=loyalty.."\n"..fmt(L("Rank %d of 6"),pet.rank)
        if pet.rank<6 then
            loyalty=loyalty.."\n"..fmt(L("Next: %s"),HP.LoyaltyName(pet.rank+1) or fmt(L("Rank %d"),pet.rank+1))
        else
            loyalty=loyalty.."\n"..L("Maximum loyalty")
        end
    end
    local moodColor=pet.mood==3 and palette.green or pet.mood==1 and {1,.55,.55}
    row(L("Pet status"),nil,{values={
        {L("Happiness"),HP.HappinessLabel(pet.mood),moodColor},
        {L("Loyalty"),loyalty},
    }})
    loyaltyRow(pet)
    trainingPointRows(pet)
end

local catchupTargetLabels={
    trivial="Grey for your hunter. Try a stronger enemy.",
    candidate="In range for experience. Verify the pet's XP gain after a kill.",
    dead="Target is already dead.",
}

local function xpJournalRows(pet)
    local now=HP.Now()
    local run=HP.XPRun()
    local canStart=pet and pet.guid and pet.level and pet.ownerLevel and pet.level<pet.ownerLevel
        and pet.xp and pet.goal and pet.goal>0 and not pet.dead
    local detail=run and fmt(L("%s XP recorded · %d min"),num(run.total),math.floor((now-run.started)/60))
        or L("Save a run to compare pet XP between areas.")
    if U.xpRunResult then detail=detail.."\n"..L(U.xpRunResult) end
    row(L("Pet XP journal"),detail,{
        button=(run or canStart) and L(run and "Save XP run" or "Start XP run"),
        action=function()
            if HP.XPRun() then
                local previous=HP.db.xpJournal[1]
                local now=HP.Now()
                HP.SampleXPRun(HP.pet,now)
                local saved=HP.SaveXPRun(now) or HP.db.xpJournal[1]~=previous
                U.xpRunResult=saved and "XP run saved" or "No pet XP recorded"
            elseif HP.StartXPRun(HP.pet,HP.Now()) then U.xpRunResult=nil end
            HP.Render()
        end,
    })
    local log=HP.db.xpJournal
    local count=math.min(U.showXPRuns and #log or 3,#log)
    for i=1,count do
        local sample=log[i]
        local zone=sample.map and HP.MapName(sample.map) or L("Unknown area")
        local mode=L(({solo="Solo",group="Group",party="Dungeon",raid="Raid"})[sample.mode] or "Group")
        local spot={map=sample.map,x=sample.x,y=sample.y}
        row(sample.name.." · "..zone,fmt(L("%s XP/min · %s · %d min"),num(sample.total*60/sample.seconds),mode,
            math.max(1,math.ceil(sample.seconds/60))).."\n"..fmt(L("Pet level %d"),sample.level)
                .." · "..fmt(L("Hunter level %d"),sample.ownerLevel),{
            button=HP.HasLocation(spot) and L("Map"),action=function() HP.ShowMap(spot,zone) end,
        })
    end
    if #log>3 then row(L(U.showXPRuns and "Show fewer XP runs" or "Show all XP runs"),nil,{action=function()
        U.showXPRuns=not U.showXPRuns
        HP.Render()
    end}) end
end

local function catchupPage(pet)
    xpJournalRows(pet)
    if not pet then row(L("No active pet"));return end
    local owner=pet.ownerLevel
    local petLevel=pet.level
    if not (owner and petLevel and owner>0 and petLevel>0) then
        row(L("Pet or hunter level unavailable"));return
    end
    if petLevel>=owner then row(L("Pet at your level"));return end
    row(fmt(L("%s · %d levels to catch up"),pet.name,owner-petLevel),nil,{values={
        {L("Pet"),tostring(petLevel)},{L("Hunter"),tostring(owner)},
    }})
    local name,level,status=HP.CatchupTarget(owner)
    local caption=L("Target an enemy to check its level for your hunter.")
    if name then
        caption=name..(level and level>0 and (" · "..fmt(L("Level %d"),level)) or "")
        caption=caption.."\n"..L(catchupTargetLabels[status] or "Target difficulty unavailable")
    end
    row(L("Target check"),caption,{detailColor=status=="candidate" and palette.green})
    row(L("Fighting with a low-level pet"),L("Start with green, non-elite outdoor enemies. Keep your pet alive and close, and attack the enemies yourself. Pull one at a time while the level gap is large."))

    local rate=HP.XPRate(HP.session,HP.Now())
    local map=HP.MapPosition()
    local zone=map and HP.MapName(map) or L("Unknown area")
    local previous=U.catchupPrevious
    if previous and previous.guid~=pet.guid then previous=nil;U.catchupPrevious=nil end
    row(L("Compare training spots"),L("Fight for about three minutes per spot. Keep the spot with higher pet XP per minute."),{
        button=L("Restart XP test"),action=function()
            local measured=HP.XPRate(HP.session,HP.Now())
            if measured then
                U.catchupPrevious={guid=pet.guid,rate=measured,zone=HP.session.testZone or zone,elapsed=HP.Now()-HP.session.at}
            end
            HP.session=nil
            HP.Refresh()
            if HP.session then HP.session.testZone=zone end
        end,
        values={
            {L("Current test"),rate and fmt(L("%s XP/min"),num(rate/60)).."\n"..fmt(L("%s · %d sec"),HP.session.testZone or zone,HP.Now()-HP.session.at)
                or L("Waiting for XP measurement")},
            {L("Previous test"),previous and fmt(L("%s XP/min"),num(previous.rate/60)).."\n"..fmt(L("%s · %d sec"),previous.zone,previous.elapsed) or "—"},
        },
    })
end

local function rankTitle(rank)
    return rank.name.." · "..fmt(L("Rank %d"),rank.rank)
end

local function openActivePlan()
    U.trainingPlan=true
    U.useActivePlan=true
    HP.Open("training")
end

local roleKeys={tank="Tank",damage="Damage",pvp="PvP"}
local function roleDetail(family, role)
    local name,strength=HP.RoleStrength(family,role)
    return name and (L(roleKeys[strength]).." · "..name) or (family and L(HP.FamilyName(family)) or "—")
end

local function rankList(ranks)
    local names={}
    for _,rank in pairs(ranks) do names[#names+1]=rankTitle(rank) end
    table.sort(names)
    return #names>0 and table.concat(names,"\n") or "—"
end

local petGoalRow

-- In the new layout the goal page gathers everything you are working
-- towards: the training goal, a pinned taming rank and the dream pet.
local function goalChain(pet)
    local training=HP.PetGoalStep(pet)
    local taming=HP.db.tameTracking and type(HP.db.tameRank)=="table" and HP.db.tameRank
    if not training and not taming then return end
    section(L("Your goals"),L("Work from top to bottom: the HUD always shows the next step."))
    if training then petGoalRow(pet) end
    if taming then
        row(L("Pinned taming rank"),HP.Text(taming.title),{
            button=L("Unpin taming rank"),action=function() HP.db.tameRank=nil;HP.Render() end,
        })
    end
    section(L("My dream pet"))
end

local function wishPage(pet)
    if U.wow then goalChain(pet) end
    local project=HP.db.wishPet
    local candidate=HP.WishCandidate()
    if candidate and (not project or candidate.creatureID~=project.creatureID) then
        row(candidate.name,L("Save the targeted beast to compare it with your active pet."),{
            button=L("Save as dream pet"),action=function() HP.SaveWish(candidate);HP.Render() end,
        })
    end
    if not project then
        if not candidate then row(L("Save a beast from its map or target it in the world.")) end
        return
    end
    local role=roleKeys[project.role] and project.role or "tank"
    local speed,speedSource=HP.AttackSpeed(project.creatureID)
    row(project.name,(project.family and L(HP.FamilyName(project.family)) or "—")..(project.level and (" · "..fmt(L("Level %d"),project.level)) or "")
        ..(speed and ("\n"..fmt(L("Attack speed after taming · %s"),HP.AttackSpeedText(speed,speedSource))) or ""),{
        button=fmt(L("Role · %s"),L(roleKeys[role])),action=function()
            project.role=role=="tank" and "damage" or role=="damage" and "pvp" or "tank"
            HP.db.wishRole=project.role;HP.Render()
        end,
        values={{L("Dream pet"),roleDetail(project.family,role)},{L("Current pet"),roleDetail(pet and pet.family,role)}},
    })
    local matches=HP.WishMatches(project,pet)
    if matches then
        local plan=HP.TrainingPlan(pet,pet.ownerLevel,true)
        local ready
        for _,rank in ipairs(plan and plan.known or {}) do if rank.state==1 then ready=rank;break end end
        if ready then
            row(fmt(L("Teach %s now"),rankTitle(ready)),ready.label,{button=L("Training plan"),action=openActivePlan})
        elseif pet.level and pet.ownerLevel and pet.level<pet.ownerLevel then
            local eta=HP.XPMinutes(pet,HP.RecentXPRate(HP.session,HP.Now()))
            row(L("Catch up to your hunter"),eta and fmt(L("Approx. %d min to level"),eta) or xpText(pet),{
                button=L("Catch-up guide"),action=function() HP.Open("catchup") end,
            })
        elseif plan and plan.beasts[1] then
            locationRow(plan.beasts[1].spot,rankList(plan.beasts[1].ranks))
        end
        row(L("Skills for this pet"),nil,{button=L("Training plan"),action=openActivePlan})
    elseif project.guid or project.petNumber then
        row(L("Call your dream pet to continue"))
    else
        local spot=HP.WishSpot(project)
        if spot then locationRow(spot) else row(L("No confirmed location in the reference")) end
        if HP.CanLinkWish(project,pet) then
            row(L("Already tamed?"),fmt(L("Active pet · %s"),pet.name),{
                button=L("Link active pet"),action=function() HP.LinkWish(project,HP.pet);HP.Render() end,
            })
        end
        local initial,ready,future=HP.WishSkills(project)
        row(L("Skills from taming"),#initial>0 and rankList(initial) or HP.TamingStatus(project.creatureID))
        row(L("Known ranks for your dream pet"),L("Check training points after taming."),{values={
            {L("On this pet level"),rankList(ready)},{L("At later pet levels"),rankList(future)},
        }})
    end
    row(L("Remove dream pet"),nil,{button=L("Remove"),action=function() HP.db.wishPet=nil;HP.Render() end})
end

local function tamingPinRow(rank,petName)
    if not HP.db.tameTracking or rank.hunterKnown then return end
    local goal=HP.db.tameRank
    local pinned=type(goal)=="table" and goal.spell==rank.spell and goal.pet==petName
    row(rankTitle(rank),petName,{
        inset=10,selected=pinned,
        button=L(pinned and "Unpin taming rank" or "Pin taming rank"),
        action=function()
            HP.db.tameRank=not pinned and {spell=rank.spell,title=rankTitle(rank),pet=petName} or nil
            HP.Render()
        end,
    })
end

local function planPage(pet)
    local hunterLevel=HP.Number(HP.Call(UnitLevel,"player"))
    local plan=HP.TrainingPlan(pet,hunterLevel,U.useActivePlan)
    if not plan then
        row(L("Training plan"),pet and L("Pet spellbook unavailable") or L("No active pet"))
        return
    end
    row(fmt(L("Missing skills for %s"),plan.pet.name),plan.live and fmt(L("Pet level %d"),plan.pet.level)
        or fmt(L("Saved pet spellbook at level %d"),plan.pet.level),{
        button=not U.useActivePlan and L(plan.pinned and "Release training plan" or "Keep this pet"),
        action=function()
            if U.useActivePlan then return end
            if plan.pinned then HP.db.trainingPet=nil else HP.db.trainingPet=plan.pet end
            HP.Render()
        end,
    })
    local nextRank
    for _,rank in ipairs(plan.known) do if rank.state==1 then nextRank=rank;break end end
    if nextRank then row(L("Next action"),fmt(L("Teach %s now"),rankTitle(nextRank)))
    elseif plan.practice[1] then row(L("Next action"),L("Use your active teaching pet").." · "..rankTitle(plan.practice[1]))
    elseif plan.beasts[1] then
        local beast=plan.beasts[1]
        row(L("Next action"),fmt(L("Tame %s"),beast.spot.name),{
            button=L("Show on map"),action=function() HP.ShowMap(beast.spot,beast.spot.name) end,
        })
        tamingPinRow(beast.ranks[1],plan.pet.name)
    elseif plan.trainer[1] then row(L("Next action"),L("Learn at the pet trainer").." · "..rankTitle(plan.trainer[1])) end
    if #plan.beasts>0 or #plan.practice>0 then
        section(L("Learn from wild beasts"),L(plan.pinned and "Use the teaching pet's abilities, then check Beast Training."
            or "Check Beast Training first. Keep this pet in the plan before stabling it."))
        for _,rank in ipairs(plan.practice) do row(rankTitle(rank),L("Use your active teaching pet")) end
        for _,beast in ipairs(plan.beasts) do
            local names={}
            for _,rank in ipairs(beast.ranks) do names[#names+1]=rankTitle(rank) end
            locationRow(beast.spot,table.concat(names,"\n"))
            if not beast.spot.here then
                for _,rank in ipairs(beast.ranks) do
                    local alt=HP.TeachingSpots(rank,hunterLevel)[1]
                    if alt and alt.here and alt.eligible then
                        locationRow(alt,L("Local alternative").." · "..rankTitle(rank))
                        break
                    end
                end
            end
        end
    end
    if #plan.known>0 then
        section(L("Already learned by your hunter"))
        local identity=plan.pet.petNumber or plan.pet.guid or plan.pet.name
        if U.planPet~=identity then U.planPet=identity;U.planSelected={} end
        local selected,total,unknown=0,0,false
        for _,rank in ipairs(plan.known) do
            if U.planSelected[rank.spell] then
                selected=selected+1;total=total+(rank.points or 0);unknown=unknown or rank.points==nil
            end
            local detail=rank.label
            if rank.state==1 then detail=detail.." · "..fmt(L("%d training points"),rank.points) end
            row(rankTitle(rank),detail,{detailColor=rank.state==1 and palette.green,selected=U.planSelected[rank.spell],
                button=L(U.planSelected[rank.spell] and "Remove from selection" or "Add to selection"),action=function()
                    U.planSelected[rank.spell]=not U.planSelected[rank.spell];HP.Render()
                end})
        end
        if selected>0 then
            local price=unknown and L("Training points incomplete") or fmt(L("%d needed · %s free"),total,plan.pet.points or "—")
            if not unknown and plan.pet.points and total>plan.pet.points then price=price.."\n"..fmt(L("%d more training points needed"),total-plan.pet.points) end
            row(L("Selected training costs"),price)
        end
    end
    if #plan.trainer>0 then
        section(L("Learn at the pet trainer"))
        for _,rank in ipairs(plan.trainer) do row(rankTitle(rank)) end
    end
    if #plan.unavailable>0 then
        section(L("No reachable teaching beast found"))
        for _,rank in ipairs(plan.unavailable) do
            row(rankTitle(rank),rank.wildLevel and fmt(L("Known wild teacher around level %d"),rank.wildLevel)
                or L("No confirmed location in the reference"))
        end
    end
    if #plan.known+#plan.trainer+#plan.beasts+#plan.practice+#plan.unavailable==0 then
        row(L("No missing ranks at this pet level"))
    end
end

function petGoalRow(pet)
    local goal,rank,step,spot=HP.PetGoalStep(pet)
    if not goal then return end
    local title=rank and HP.GoalTitle(goal,rank) or L("Training goal")
    local detail=HP.GoalStepText(step,goal,rank)
    if step=="stable" or step=="verifyStable" then
        local info=HP.db.journalStableInfo
        detail=detail.."\n"..(info and info.free==0 and L("No free slots at the last visit")
            or info and info.free and fmt(L("Free slots at last stable visit · %d"),info.free)
            or L("Visit a stable master to check free slots."))
    elseif step=="practice" then
        detail=detail.."\n"..L("Use the rank and check Beast Training if the learning message does not include its rank.")
    elseif step=="teach" or step=="verifyBook" then
        detail=detail.."\n"..L("Spellbook › General › Beast Training")
    elseif step=="tame" and spot then
        detail=detail.."\n"..spot.name.." · "..HP.MapName(spot.map)
    end
    row(title,detail,{
        selected=true,button=spot and L("Map") or step=="done" and L("Done"),
        action=spot and function() HP.ShowMap(spot,spot.name) end
            or step=="done" and function() HP.db.petGoal=nil;HP.Render() end,
    })
    if step~="done" then row(L("Remove training goal"),nil,{action=function() HP.db.petGoal=nil;HP.Render() end}) end
end

local function skillsPage(pet)
    if not U.skillButtons then
        U.skillButtons={}
        for i,label in ipairs({"Next ranks","All ranks","Training help","Spellbook","Training plan"}) do
            local b=button(U.body,108,28,L(label),function()
                if i==3 then U.trainingHelp=not U.trainingHelp
                elseif i==4 then U.showBook=not U.showBook
                elseif i~=5 then U.allRanks=i==2;U.skill=nil end
                -- in the new layout the header buttons switch the views, these two only toggle
                if not U.wow or i==5 then U.trainingPlan=i==5 and not U.trainingPlan end
                U.useActivePlan=nil
                U.scroll:SetVerticalScroll(0)
                HP.Render()
            end)
            b:SetPoint("TOPLEFT",U.body,"TOPLEFT",(i-1)*116,0)
            U.skillButtons[i]=b
        end
    end
    for i,b in ipairs(U.skillButtons) do
        local active=(i==1 and not U.allRanks) or (i==2 and U.allRanks) or (i==3 and U.trainingHelp) or (i==4 and U.showBook)
        b:ClearAllPoints()
        if U.wow then
            -- views are header buttons now; help and spellbook stay as switches
            b:SetPoint("TOPLEFT",U.body,"TOPLEFT",(i-3)*116,0)
            b:SetShown((i==3 or i==4) and not U.trainingPlan)
            segment(b,active)
        else
            b:SetPoint("TOPLEFT",U.body,"TOPLEFT",(i-1)*116,0)
            highlight(b,(U.trainingPlan and i==5) or (not U.trainingPlan and active))
            b:Show()
        end
    end
    U.y=(U.wow and U.trainingPlan) and 0 or 36
    petGoalRow(pet)
    local tamingGoal=HP.db.tameRank
    if HP.db.tameTracking and type(tamingGoal)=="table" then
        row(L("Pinned taming rank"),HP.Text(tamingGoal.title),{
            button=L("Unpin taming rank"),action=function() HP.db.tameRank=nil;HP.Render() end,
        })
    end
    if U.trainingPlan then planPage(pet);return end
    if not pet then row(L("No active pet"));return end
    if U.trainingHelp then
        row(L("Learn by taming"),L("Use the wild pet's ability until your hunter learns the rank. Teach it to compatible pets through Beast Training."))
    end
    if not next(HP.db.training) then section(L("Open Beast Training once to read the ranks you can teach.")) end
    local ranks,book,readable=HP.TrainingRows(pet,U.allRanks)
    if U.showBook then
        section(L("Pet spellbook"),not readable and L("Pet spellbook unavailable"))
        for _,known in ipairs(book) do
            row(known.name,known.sub,{tip={spell=known.spell,title=known.name}})
        end
    end
    if #ranks==0 then row(L("No rank details for this pet")) end
    for _, rank in ipairs(ranks) do
        local title=rankTitle(rank)
        local requirements=fmt(L("Pet level %d required"),rank.level)
        if rank.points then requirements=requirements.."\n"..fmt(L("%d training points"),rank.points) end
        local tame=rank.source=="tame"
        local source=L(tame and "Learn by taming" or "Pet trainer")
        if rank.wildLevel then source=source.."\n"..fmt(L("Known wild teacher around level %d"),rank.wildLevel) end
        local expanded=tame and U.skill==rank.spell
        local status=rank.state==3 and L("Rank still needed") or rank.state~=5 and rank.label or nil
        if rank.hunterKnown and rank.state>=3 then
            status=(status and status.."\n" or "")..L("Hunter knows this rank")
        end
        row(title,status,{
            color=rank.state==5 and palette.muted,detailColor=(rank.state==1 or rank.state==6) and palette.green,
            selected=expanded,tip={spell=rank.spell,title=title,detail=HP.RankSourceText(rank)},
            values={{L("Requirements"),requirements},{L("Learning source"),source}},
            button=tame and L(expanded and "Hide teaching beasts" or "Show teaching beasts"),
            action=tame and function() U.skill=not expanded and rank.spell or nil;HP.Render() end,
        })
        if expanded then
            if not (type(tamingGoal)=="table" and tamingGoal.spell==rank.spell) then tamingPinRow(rank,pet.name) end
            if rank.state~=6 then
                row(L("Training goal"),title,{button=L("Set training goal"),action=function()
                    HP.SavePetGoal(HP.CaptureTrainingPet(pet) or pet,rank.spell)
                    HP.Render()
                end})
            end
            row(L("Beast journal"),nil,{button=L("Open journal"),action=function()
                HP.OpenJournal(nil,rank.name.." "..rank.rank)
            end})
            local spots=HP.TeachingSpots(rank,pet.ownerLevel)
            if #spots==0 then section(L("No confirmed location in the reference")) end
            for i=1,math.min(3,#spots) do locationRow(spots[i]) end
        end
    end
end

local function rolesPage(pet)
    if not U.roleButtons then
        U.roleButtons={}
        for i, entry in ipairs({{"tank","Tank"},{"damage","Damage"},{"pvp","PvP"}}) do
            local mode=entry[1]
            local b=button(U.body,120,28,L(entry[2]),function()
                U.role=mode;U.moreSpots=nil;U.scroll:SetVerticalScroll(0);HP.Render()
            end)
            b:SetPoint("TOPLEFT",U.body,"TOPLEFT",(i-1)*128,0)
            U.roleButtons[mode]=b
        end
    end
    local mode=U.role or "tank"
    for key,b in pairs(U.roleButtons) do
        highlight(b,mode==key);b:Show()
    end
    U.y=36
    local level=HP.Number(HP.Call(UnitLevel,"player"))
    local picks,active=HP.RoleRecommendations(mode,pet,level)
    local current=pet and (pet.name..(pet.family and (" · "..pet.family) or "")) or L("No active pet")
    row(L("Current pet"),current..(pet and ("\n"..roleDetail(pet.family,mode)) or ""),
        {detailColor=active and palette.green,selected=active~=nil})
    for _, pick in ipairs(picks) do
        local expanded=U.moreSpots==pick.family
        local count=expanded and math.min(4,#pick.spots) or math.min(1,#pick.spots)
        row(pick.family,pick.reason,{color=pick.active and palette.green,selected=expanded,
            button=#pick.spots>1 and L(expanded and "Fewer taming spots" or "More taming spots"),
            action=#pick.spots>1 and function()
                if expanded then U.moreSpots=nil else U.moreSpots=pick.family end
                HP.Render()
            end})
        if count==0 then section(L("No confirmed location in the reference")) end
        for i=1,count do locationRow(pick.spots[i]) end
    end
end

local function ammoScan(info)
    if not info.unit then return L("No AH scan price") end
    local detail=fmt(L("AH scan · %s per shot"),HP.Money(info.unit))
        .." · "..fmt(L("%s / 1,000 shots"),HP.Money(math.ceil(info.unit*1000)))
    return detail..(info.age and (" · "..fmt(L("Scan age: %d d"),math.floor(info.age))) or "")
end

local function craftingLine(item)
    local info=item.crafting
    local labels={noProfession="Engineering not learned",check="Check in Engineering",learned="Recipe learned",
        disabled="Recipe currently unavailable",unlearned="Recipe not learned"}
    local skill=type(info.skill)=="number" and info.skill
    local condition=info.state=="low" and fmt(L("Engineering %d / %d required"),skill,info.required)
        or L(labels[info.state])
    if info.state~="low" and skill then condition=fmt(L("Engineering %d"),skill).." · "..condition end
    if info.batches then condition=condition.." · "..(info.batches>0
        and fmt(L("Materials for %d crafts"),info.batches) or L("Materials missing")) end
    local detail=ammoScan(info).."\n"..condition
    if info.soon then detail=detail.."\n"..L("Available from the raid opening")
    elseif info.raid and info.state~="learned" then detail=detail.."\n"..L("Schematic source unconfirmed") end
    local target=info.state~="learned" and HP.AmmoLearningTarget(item.id)
    local location=HP.AmmoLearningLocation(item.id,target)
    local action, caption
    if info.canOpen then
        caption=L("Open recipe")
        action=function() HP.OpenAmmoRecipe(item.id) end
    elseif location then
        caption=L("Show on map")
        action=function() HP.ShowMap(location,location.name or item.name) end
    elseif target then
        caption=L("Show learning source")
        action=function() HP.GoLearnAmmo(item.id) end
    else
        caption=L("Show recipe info")
        action=function() if U.recipeInfo==item.id then U.recipeInfo=nil else U.recipeInfo=item.id end;HP.Render() end
    end
    row(item.name,detail,{
        tip={item=item.id,title=item.name,detail=detail},button=caption,action=action,color=info.canOpen and palette.green,
    })
    if CraftPilotPro and HP.Call(CraftPilotPro.CanPlanProduct,CraftPilotPro,item.id,"engineering",info.spell)==true then
        row(fmt(L("Plan %d rounds in CraftPilot"),HP.db.ammoRefillGoal),nil,{
            button=L("Plan ammo"),action=function() HP.PlanAmmoProduct(item.id) end,
        })
    end
    if info.canOpen and location then
        row(location.name or item.name,L("Learning location"),{button=L("Show on map"),
            action=function() HP.ShowMap(location,location.name or item.name) end})
    end
    if U.recipeInfo==item.id then
        local name=HP.SpellName(info.spell,item.name)
        local need=info.required and fmt(L("Engineering %d"),info.required) or L("Engineering requirement unconfirmed")
        local recipe=info.book and (L("Schematic").." · "..HP.ItemName(info.book,tostring(info.book))) or L("Check the in-game source")
        row(name,need.." · "..recipe,{tip=info.book and {item=info.book} or {spell=info.spell,title=name}})
    end
end

local function gearLine(label, item, missing, isBag)
    if not item then row(label,missing);return end
    local stats
    if isBag then
        stats=item.haste and item.slots and fmt(L("%d slots · +%d%% ranged speed"),item.slots,item.haste)
            or L("Slots / speed unconfirmed")
    else
        stats=item.dps and fmt(L("+%.1f ammo DPS"),item.dps) or L("Ammo DPS unconfirmed")
        stats=stats.." · "..fmt(L("%s carried"),num(item.count))
    end
    if item.level then stats=stats.." · "..fmt(L("Required level %d"),item.level) end
    local source=HP.SourceText(item.source)
    if source then stats=stats.." · "..source end
    if item.crafting then stats=stats.."\n"..ammoScan(item.crafting) end
    row(label.." · "..item.name,stats,{tip={item=item.id,title=item.name,detail=stats}})
end

local function showRefill(item)
    if not item then row(L("Cheapest observed refill"),L("Open an ammo merchant to record actual stack prices."));return end
    local vendor=HP.db.vendors[item.id]
    local ah,age=HP.AuctionPrice(item.id)
    local craft,craftAge=HP.AmmoMaterialPrice(item)
    local best=item.unit and fmt(L("%s / 1,000 shots"),HP.Money(math.ceil(item.unit*1000))) or nil
    row(L("Cheapest observed refill").." · "..item.name,best,{tip={item=item.id,title=item.name}})
    local function price(value)
        return value and fmt(L("%s / 1,000 shots"),HP.Money(math.ceil(value*1000))) or L("Price unavailable")
    end
    local function scanAge(days)
        return days and (" · "..fmt(L("Scan age: %d d"),math.floor(days))) or ""
    end
    local seen=vendor and vendor.at and date and date("%d.%m.",vendor.at)
    local location=HP.HasLocation(vendor)
    row(L("Vendor"),price(vendor and vendor.unit)..(vendor and ("\n"..vendor.name) or "")..(seen and (" · "..fmt(L("last seen %s"),seen)) or ""),{
        button=location and L("Show on map"),action=location and function() HP.ShowMap(vendor,vendor.name) end,
    })
    row(L("Auctionator snapshot"),price(ah)..scanAge(age))
    if item.crafting then
        local canOpen=item.crafting.canOpen
        local source=not canOpen and HP.AmmoLearningLocation(item.id,HP.AmmoLearningTarget(item.id))
        row(L("Crafting materials"),price(craft)..scanAge(craftAge),{
            button=canOpen and L("Open recipe") or source and L("Show on map"),
            action=canOpen and function() HP.OpenAmmoRecipe(item.id) end or source and function() HP.ShowMap(source,source.name or item.name) end,
        })
    end
end

local function rangedPage()
    local setup=HP.RangedSetup()
    if not setup.kind then
        row(setup.loading and L("Unknown ranged data") or L("Equip a bow, crossbow or gun to compare ammo."))
        return
    end
    -- the new layout splits the page: ammo first, bags and crafting on their own
    local craftOnly=U.wow and U.rangedView=="craft"
    local ammoOnly=U.wow and not craftOnly
    local weapon=HP.ItemName(setup.weapon,L("Weapon"))
    if craftOnly then
        gearLine(L("Equipped bag"),setup.bag,setup.kind=="arrow" and L("No matching quiver equipped") or L("No matching ammo pouch equipped"),true)
        if setup.ownedBag and (not setup.bag or setup.ownedBag.id~=setup.bag.id) then
            gearLine(L("Better bag in your bags"),setup.ownedBag,nil,true)
        end
        gearLine(L(setup.kind=="arrow" and "Quiver upgrade" or "Ammo pouch upgrade"),setup.bagUpgrade,L("No known upgrade"),true)
        if #setup.crafted==0 then row(L("No craftable ammo known for you")) end
        for _, item in ipairs(setup.crafted) do craftingLine(item) end
        return
    end
    row(L("Weapon").." · "..weapon,L(setup.kind=="arrow" and "Arrows" or "Bullets"),
        {tip={item=setup.weapon,title=weapon}})
    local absent=setup.kind=="arrow" and L("No matching quiver equipped") or L("No matching ammo pouch equipped")
    gearLine(L("Equipped setup"),setup.equipped,L("No compatible ammo equipped"))
    gearLine(L("Best from your bags"),setup.owned,L("No matching ammo in bags"))
    local map=HP.MapPosition()
    local last=U.ammoVendor
    local level=HP.Number(HP.Call(UnitLevel,"player"))
    if not last or last.map~=map or last.kind~=setup.kind or last.level~=level or HP.Now()>=last.expires then
        local spot,item=HP.FindAmmoVendor(setup)
        last={map=map,kind=setup.kind,level=level,expires=HP.Now()+3,spot=spot,item=item}
        U.ammoVendor=last
    end
    local spot,merchantAmmo=last.spot,last.item
    if spot then
        local title=L(merchantAmmo and "Nearest vendor for the best known shop ammo" or "Nearest known ammo vendor")
        local offer=spot.name.." · "..HP.MapName(spot.map).."\n"
            ..(merchantAmmo and merchantAmmo.name or L("Check the exact ammo tier at the vendor"))
        row(title,offer,{button=L("Show on map"),action=function() HP.ShowMap(spot,spot.name) end})
    end
    showRefill(setup.refill or setup.equipped or setup.owned)
    if ammoOnly then
        gearLine(L("Best known ammo at your level"),setup.best,L("No known upgrade"))
        gearLine(L("Next ammo tier"),setup.next,L("No known upgrade"))
        row(L("Ammo damage and bag speed are shown separately. Item requirements can still depend on the source."))
        return
    end
    gearLine(L("Equipped bag"),setup.bag,absent,true)
    if setup.ownedBag and (not setup.bag or setup.ownedBag.id~=setup.bag.id) then
        gearLine(L("Better bag in your bags"),setup.ownedBag,nil,true)
    end
    gearLine(L("Best known ammo at your level"),setup.best,L("No known upgrade"))
    gearLine(L("Next ammo tier"),setup.next,L("No known upgrade"))
    if #setup.crafted>0 then
        row(L("Craftable ammo"),L(U.hideCrafted and "Show crafting options" or "Hide crafting options"),{selected=not U.hideCrafted,action=function()
            U.hideCrafted=not U.hideCrafted;HP.Render()
        end})
        if not U.hideCrafted then for _, item in ipairs(setup.crafted) do craftingLine(item) end end
    end
    gearLine(L(setup.kind=="arrow" and "Quiver upgrade" or "Ammo pouch upgrade"),setup.bagUpgrade,L("No known upgrade"),true)
    row(L("Ammo damage and bag speed are shown separately. Item requirements can still depend on the source."))
end

local function restartNotice()
    section(L("Restart WoW once"),L("This update brings new files. WoW only reads them when it starts, a reload is not enough."))
end

local settingToggle

-- the best gear for level 60: the sheet, then the best three of the picked slot
local function gearPage()
    if not HP.ShowGearSheet then
        restartNotice()
        return
    end
    local spec,phase,slot=HP.GearSpec(),HP.GearPhase(),HP.PickedGearSlot()
    if not U.wow then
        row(L("Talent tree").." · "..L(spec),nil,{button=L("Change"),action=function()
            for index,name in ipairs(HP.GearSpecs) do
                if name==spec then HP.db.gearSpec=HP.GearSpecs[index%#HP.GearSpecs+1] end
            end
            HP.Render()
        end})
    end
    U.y=U.y+HP.ShowGearSheet(U.body,U.contentWidth,U.y)+6
    settingToggle("gearPvp","With items that only PvP brings",L("Rank rewards and battleground items join the lists."))
    section(HP.GearSlotName(slot).." · "..L(spec).." · "..L(phase=="raid" and "With raids" or "Before raids"),
        L("For level 60. You pick the talent tree yourself, your own talents do not matter."))
    local better,lead=HP.GearWeapons(spec,phase)
    if (slot.key==16 or slot.key==17 or slot.key==19) and better then
        row(L("Weapon choice"),fmt(L(better=="two" and "Here a two-hand weapon is %.1f %% ahead of two one-handers."
            or "Here two one-handers are %.1f %% ahead of a two-hand weapon."),lead))
    end
    for rank,id in ipairs(HP.GearList(spec,phase,slot.key)) do
        local item=HP.GearItem(id)
        local lines=HP.GearSources(id)
        if #lines==0 then lines[1]=L("Source unknown") end
        local _,gate=HP.GearAllowed(id)
        if gate then lines[#lines+1]=L("Only with your profession") end
        local worn,owned=false,(HP.Number(HP.Call(C_Item and C_Item.GetItemCount,id,true)) or 0)>0
        for _,inventory in ipairs(slot.worn) do worn=worn or HP.Call(GetInventoryItemID,"player",inventory)==id end
        local loss=HP.GearLoss(spec,phase,slot.key,rank)
        local state=worn and L("worn") or owned and L("in bags or bank")
        row(rank..". "..item.name.."  |cffa9adb6"..(loss or L("best"))..(state and " · "..state or "").."|r",table.concat(lines,"\n"),{
            color={item.r,item.g,item.b},selected=worn,tip={item=id},action=function() HP.GearClick(id) end,
        })
    end
    section(L("How the ranks are made"),fmt(L("Simulated fights with whole outfits (WoWSims Forever, %s), with hit caps, set bonuses and item effects as far as the simulator knows them. The percentages say what the whole outfit loses. Rare world drops are left out, profession items only show when you can use them."),HP.Gear.date))
end

function settingToggle(key,label,detail,onChange)
    row((HP.db[key] and "[x] " or "[ ] ")..L(label),detail,{
        selected=HP.db[key],action=function()
            HP.db[key]=not HP.db[key]
            if onChange then onChange() end
            HP.Render()
        end,
    })
end

local function dockSettings(frame,docked,detached,attachButton,detachButton,locked,drag)
    local dock=frame.dock
    row(L(HP.db[dock.detached] and detached or docked),nil,{
        button=L(HP.db[dock.detached] and attachButton or detachButton),
        action=function()
            if HP.Call(InCombatLockdown)==true then return end
            HP.db[dock.detached]=not HP.db[dock.detached]
            if HP.db[dock.detached] and not HP.db[dock.position] then HP.db[dock.locked]=false end
            HP.Render()
        end,
    })
    if HP.db[dock.detached] then
        row(L(HP.db[dock.locked] and locked or drag),nil,{
            button=L(HP.db[dock.locked] and "Unlock" or "Lock"),
            action=function()
                if HP.Call(InCombatLockdown)==true then return end
                HP.db[dock.locked]=not HP.db[dock.locked]
                HP.Render()
            end,
        })
    end
end

local function ammoAmountSetting(key,title,detail)
    local owner=row(L(title),L(detail))
    local edit=U.ammoInputs[key]
    if not edit then
        edit=CreateFrame("EditBox",nil,U.body,"InputBoxTemplate")
        U.ammoInputs[key]=edit
        edit:SetSize(92,24)
        edit:SetAutoFocus(false)
        edit:SetNumeric(true)
        edit:SetMaxLetters(4)
        local function apply(self)
            local amount=self:GetNumber()
            if amount>=1 and amount<=9999 and HP.db[key]~=amount then
                HP.db[key]=amount
                if key=="ammoRefillGoal" then HP.RefreshAmmoRefill() end
            end
        end
        edit:SetScript("OnEnterPressed",function(self) apply(self);self:ClearFocus();HP.Render() end)
        -- clicking somewhere else keeps the number too, not only Enter
        edit:SetScript("OnEditFocusLost",function(self)
            if not self.cancelled then apply(self) end
            self.cancelled=nil
            HP.Render()
        end)
        edit:SetScript("OnEscapePressed",function(self) self.cancelled=true;self:ClearFocus() end)
    end
    edit:ClearAllPoints()
    edit:SetPoint("RIGHT",owner,"RIGHT",-12,0)
    -- the row is a button of its own and would catch the clicks meant for the box
    edit:SetFrameLevel(owner:GetFrameLevel()+3)
    if not edit:HasFocus() then edit:SetText(tostring(HP.db[key])) end
    edit:Show()
    U.ammoUsed[key]=true
end

local function generalSettings()
    for _, item in ipairs({{"hud","Show hunter info"},{"lockHUD","Lock HUD position"},{"minimap","Show Minimap button"},
        {"portraitMood","Color companion portrait by happiness"},{"ammoStrip","Show ammo on HUD"},
        {"petGoalHUD","Show training goal on HUD"},
        {"beastTooltips","Show taming abilities in tooltips"},{"recordOwnTames","Record my tames locally"}}) do
        settingToggle(item[1],item[2])
    end
end

local function layoutSetting()
    local now=HP.CockpitLayout() and "cockpit" or HP.WowLayout() and "wow" or "classic"
    local following={wow=HP.Cockpit and "cockpit" or "classic",cockpit="classic",classic="wow"}
    local about={wow="Blizzard frame with tabs below the window.",cockpit="Instrument with keys and gauges for your pet.",
        classic="Dark window with the page list on the left."}
    local use={wow="Use Blizzard layout",cockpit="Use the cockpit",classic="Use classic layout"}
    row(L("Window layout"),L(about[now]),{
        button=L(use[following[now]]),action=function()
            if now~="cockpit" then HP.db.oldLayout=now end
            HP.db.layout=following[now]
            HP.db.cockpitHint=false
            if U.page=="settings" then U.settingsTab="general" end
            HP.Render()
        end,
    })
end

local function foodSettings()
    local food=HP.db.petFood and HP.ItemName(HP.db.petFood)
    local care=U.hud.care
    local current=care and care.food
    local choice=HP.db.autoPetFood and L("Automatic food choice") or L("Manual food choice")
    row(choice,current or L("No food selected"),{
        button=L(HP.db.autoPetFood and "Use manual food" or "Use cheapest food"),action=function()
            if HP.Call(InCombatLockdown)==true then return end
            HP.db.autoPetFood=not HP.db.autoPetFood;HP.Render()
        end,
    })
    row(L("Pet food for the mini display"),food or L("No food selected"),{
        button=L(U.showFood and "Hide food choices" or "Choose food"),action=function() U.showFood=not U.showFood;HP.Render() end,
    })
    settingToggle("foodProtection","Protect food from automatic feeding")
    if U.showFood then
        local options=HP.PetFoods()
        if #options==0 then section(L("No confirmed food available in bags")) end
        for _,item in ipairs(options) do
            local protected=HP.db.protectedFood[item.id]
            row(item.name,L(protected and "Protected from automatic feeding" or "Right-click to protect from automatic feeding"),{
                button=L("Select food"),tip={item=item.id},
                rightAction=function()
                    if HP.Call(InCombatLockdown)==true then return end
                    HP.db.protectedFood[item.id]=not protected and true or nil
                    HP.Render()
                end,action=function()
                if HP.Call(InCombatLockdown)==true then return end
                HP.db.petFood=item.id;HP.db.autoPetFood=false;U.showFood=nil;HP.Render()
            end})
        end
        if HP.db.petFood then row(L("Clear food selection"),nil,{action=function()
            if HP.Call(InCombatLockdown)==true then return end
            HP.db.petFood=nil;HP.Render()
        end}) end
    end
end

local function hudSettings()
    section(L("Ammo"))
    ammoAmountSetting("ammoWarnAt","Warn at this ammo count","The ammo bar shows time and a vendor shortcut at this count.")
    ammoAmountSetting("ammoRefillGoal","Refill to this ammo count","Enter the desired number of rounds and press Enter.")
    local combatHelp=L("Move on green. Stand still on amber. Stop moving if the bar turns red.")
    if HP.db.combatDetached and not HP.db.lockCombatHUD then
        combatHelp=combatHelp.."\n"..L("Drag corner to resize")
    end
    section(L("Combat bar"),combatHelp)
    settingToggle("combatHUD","Show combat info")
    if HP.db.combatHUD then
        local dual=HP.db.combatMode=="both"
        row(L("Combat timer display"),L(dual and "Auto Shot and main-hand swing run separately." or "Switch between the shot and the main-hand swing."),{
            button=L(dual and "Both timers" or "Automatic"),selected=dual,action=function()
                if U.hud.combat.resizing then stopCombatResize(U.hud.combat) end
                HP.db.combatMode=dual and "auto" or "both"
                HP.Render()
            end,
        })
        dockSettings(U.hud.combat,"Combat bar docked","Combat bar detached","Dock combat bar","Detach combat bar",
            "Combat bar locked","Drag combat bar")
    end
    section(L("Summoned hawks"))
    settingToggle("hawkTimers","Show hawk timers")
    if HP.db.hawkTimers then
        dockSettings(U.hud.hawks,"Hawk timers docked","Hawk timers detached","Dock hawk timers","Detach hawk timers",
            "Hawk timers locked","Drag hawk timers")
    end
    section(L("Bar look"),L("How the tracking bar and the pet bar draw their buttons."))
    local skin=HP.Skin
    local current=skin.Setting()
    local styleName,nextStyle
    for index,entry in ipairs(skin.Styles) do
        if entry[1]==current then
            styleName=L(entry[2])
            nextStyle=skin.Styles[index%#skin.Styles+1][1]
        end
    end
    local found={masque="Masque",elvui="ElvUI",blizzard="Blizzard"}
    local styleDetail=current=="auto" and fmt(L("Found: %s"),found[skin.Detect()])
        or current=="blizzard" and L("Looks like Blizzard's action bars.") or L("The dark HunterPilot buttons.")
    row(L("Button look"),styleDetail,{button=styleName,action=function()
        HP.db.barStyle=nextStyle
        HP.Render()
    end})
    local gap=skin.Gap()
    row(fmt(L("Button spacing · %d px"),gap),L("Space between the buttons of the tracking bar and the pet bar."),{
        button=L("Change"),action=function()
            if HP.Call(InCombatLockdown)==true then return end
            local nextGap=HP.BarGaps[1]
            for index,value in ipairs(HP.BarGaps) do
                if value==gap then nextGap=HP.BarGaps[index%#HP.BarGaps+1] end
            end
            HP.db.barGap=nextGap
            HP.InvalidatePetBar()
            HP.InvalidateTracking()
            HP.Render()
        end,
    })
    if skin.NeedsReload() then
        row(L("The new look shows after a reload."),nil,{button=L("Reload"),action=function() HP.Call(ReloadUI) end})
    end
    section(L("Tracking bar"),L("Shows your target's creature type and the matching tracking. Click a symbol to switch, also in combat."))
    settingToggle("trackingBar","Show tracking bar",nil,HP.RefreshTrackingBar)
    local tracking=_G.HunterPilotTracking
    if HP.db.trackingBar and tracking then
        settingToggle("trackingGathering","Show herb and mineral search",nil,HP.InvalidateTracking)
        dockSettings(tracking,"Tracking bar docked","Tracking bar detached","Dock tracking bar","Detach tracking bar",
            "Tracking bar locked","Drag tracking bar")
    end
    section(L("Pet bar"),L("Your pet's actions: attack, follow, stay, its stances and abilities. Right click turns autocast on or off."))
    settingToggle("petBar","Show pet bar",nil,HP.InvalidatePetBar)
    local petBar=_G.HunterPilotPetBar
    if HP.db.petBar and petBar then
        dockSettings(petBar,"Pet bar docked","Pet bar detached","Dock pet bar","Detach pet bar","Pet bar locked","Drag pet bar")
    end
end

local function alertSettings()
    section(L("Tracking warning"))
    settingToggle("trackingWarning","Warn about the wrong tracking",
        L("A short red warning in the middle of the screen when you attack a target and another tracking would fit.")
        .."\n"..L(HP.HasTrackingTalent() and "Improved Tracking is learned: the warning is active."
            or "Only with Improved Tracking (Survival): without the talent the wrong tracking costs no damage."))
    if HP.db.trackingWarning then
        local seconds=HP.WarningSeconds()
        row(fmt(L("Warning shows for %s s"),(("%.1f"):format(seconds):gsub("%.0$",""))),nil,{
            button=L("Change"),action=function()
                local times=HP.TrackingWarningTimes
                local nextTime=times[1]
                for index,value in ipairs(times) do
                    if value==seconds then nextTime=times[index%#times+1] end
                end
                HP.db.trackingWarningTime=nextTime
                HP.Render()
            end,
        })
        local color=HP.WarningColor()
        row(fmt(L("Warning colour: %s"),L(color[2])),L("Blue, yellow or white for red-green colour blindness."),{
            button=L("Change"),action=function()
                local colors=HP.TrackingWarningColors
                for index,entry in ipairs(colors) do
                    if entry==color then HP.db.trackingWarningColor=colors[index%#colors+1][1] end
                end
                local warningFrame=_G.HunterPilotTrackingWarning
                if warningFrame and warningFrame:IsShown() then HP.ShowTrackingWarning(warningFrame.spell) end
                HP.Render()
            end,
        })
        row(L("Tracking warning"),nil,{button=L("Show test warning"),action=function() HP.ShowTrackingWarning(19883) end})
    end
    if HP.WarningSettings then HP.WarningSettings() end
    section(L("Hunter alerts"))
    settingToggle("aspectBanner","Show aspect warning banner")
    row(L("Aspect warning banner"),L("Preview the banner and drag it when unlocked."),{
        button=L(U.aspectPreview and "Hide preview" or "Test warning"),action=function()
            if HP.Call(InCombatLockdown)==true then return end
            U.aspectPreview=not U.aspectPreview
            HP.Render()
        end,
    })
    if U.aspectPreview then settingToggle("lockAspectBanner","Lock warning position") end
    settingToggle("showAdvisories","Show hunter alerts")
    if HP.db.showAdvisories then
        dockSettings(U.hud.advisories,"Hunter alerts docked","Hunter alerts detached","Dock alerts","Detach alerts",
            "Hunter alerts locked","Drag hunter alerts")
    end
    row(L("Choose alerts"),nil,{
        button=L(U.showAdvisoryOptions and "Collapse" or "Configure"),
        action=function() U.showAdvisoryOptions=not U.showAdvisoryOptions;HP.Render() end,
    })
    if U.showAdvisoryOptions then
        local refresh={ammoRefill=HP.RefreshAmmoRefill,aspectWarnings=HP.ObserveAspect,targetEffects=HP.ObserveTargetAuras}
        for _,entry in ipairs(HP.AdvisoryOptions) do
            settingToggle(entry[1],entry[2],nil,refresh[entry[1]])
        end
        if HP.db.utilityCooldowns then
            for _,entry in ipairs(HP.UtilitySpells) do
                local id,name=entry[1],HP.SpellName(entry[1],L(entry[2]))
                row((HP.db.cooldownSpells[id] and "[x] " or "[ ] ")..name,nil,{
                    selected=HP.db.cooldownSpells[id],inset=10,
                    action=function() HP.db.cooldownSpells[id]=not HP.db.cooldownSpells[id];HP.Render() end,
                })
            end
        end
    end
end

local function resetPositions()
    row(L("Reset window positions"),nil,{action=function()
        if HP.Call(InCombatLockdown)==true then return end
        HP.db.windowPosition,HP.db.hudPosition,HP.db.mapPosition,HP.db.aspectBannerPosition=nil,nil,nil,nil
        position(U.window,"windowPosition","CENTER",0,0)
        position(U.hud,"hudPosition","BOTTOM",0,178)
        if U.map then position(U.map,"mapPosition","CENTER",32,16) end
        position(U.aspectBanner,"aspectBannerPosition","CENTER",0,160)
        if HP.ResetPanels then HP.ResetPanels() end
        local docks={U.hud.combat,U.hud.hawks,U.hud.advisories}
        for _,name in ipairs({"HunterPilotTracking","HunterPilotPetBar"}) do
            if _G[name] then docks[#docks+1]=_G[name] end
        end
        for _,frame in ipairs(docks) do
            local dock=frame.dock
            HP.db[dock.position]=nil
            if frame.detached then position(frame,dock.position,"CENTER",0,dock.fallback) end
        end
    end})
end

HP.Style.row,HP.Style.section,HP.Style.settingToggle=row,section,settingToggle

local function settingsPage()
    if not U.wow then
        foodSettings();generalSettings();hudSettings();alertSettings()
        if HP.TalentSettings then HP.TalentSettings() end
        layoutSetting();resetPositions()
        return
    end
    local part=U.settingsTab or "general"
    if part=="food" then foodSettings()
    elseif part=="hud" then hudSettings()
    elseif part=="alerts" then alertSettings()
    elseif part=="talents" then if HP.TalentSettings then HP.TalentSettings() else restartNotice() end
    else generalSettings();layoutSetting();resetPositions() end
end

local function renderHUD(pet)
    local hud=U.hud
    local project=HP.db.wishPet
    local combat=HP.Call(InCombatLockdown)==true
    if not combat then
        hud:SetShown(HP.db.hud)
        local showPet=pet~=nil or project~=nil
        if hud.showPet~=showPet then
            hud.showPet=showPet
            hud.health:SetShown(showPet)
            hud.power:SetShown(showPet)
            hud.bar:SetShown(showPet)
            hud.bar.label:SetShown(showPet)
        end
        if not hud.care then
            local care=HP.NewPetCare(hud)
            hud.care=care
            care:SetSize(37,37);care:SetPoint("TOPRIGHT",hud,"TOPRIGHT",-7,-9)
            care:SetNormalTexture(icon)
            care:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
            care.label=font(care,"GameFontHighlightSmall",-6,39,49)
            care.label:SetJustifyH("CENTER")
            care.label:SetText(L("Care"))
            care:SetScript("OnEnter",function(self)
                local food=self.food or L("Select compatible food in Settings")
                local pricing=self.foodPrice and ("\n"..L(self.foodMarket=="ah" and "Known AH price" or "Vendor sell value").." · "..HP.Money(self.foodPrice))
                    or (self.food and self.foodMarket=="unknown" and ("\n"..L("Price unavailable"))) or ""
                tooltip(self,{title=L("Pet care"),detail=fmt(L("Left click · Feed (%s)"),food)..pricing.."\n"..L("Right click · Mend Pet")})
            end)
            care:SetScript("OnLeave",hideTooltip)
        end
        hud.care:SetShown(pet~=nil)
        HP.UpdatePetCare(hud.care,pet)
        hud.ammo:SetShown(HP.db.ammoStrip)
        hud.ammo:SetHeight(HP.db.ammoStrip and 22 or 1)
        local showFood=hud.care.noFood==true
        local goal,rank,step,spot
        if HP.db.petGoalHUD then goal,rank,step,spot=HP.PetGoalStep(pet) end
        local showGoal=goal and rank and step~="done"
        local goalButton=hud.trainingGoal
        goalButton:SetShown(not not showGoal)
        if showGoal then
            goalButton.goalTitle=HP.GoalTitle(goal,rank)
            goalButton.goalDetail=HP.GoalStepText(step,goal,rank)
            goalButton.spot=spot
            goalButton:SetText(L("Goal").." · "..goalButton.goalDetail)
        end
        local ammoY=(showPet and ((project or showFood) and 153 or 131) or 41)+(showGoal and 22 or 0)
        if hud.ammoY~=ammoY then
            hud.ammoY=ammoY
            hud.ammo:ClearAllPoints()
            hud.ammo:SetPoint("TOPLEFT",hud,"TOPLEFT",9,-ammoY)
        end
    end
    hud.wish:SetShown(project~=nil)
    local catchingUp=HP.WishMatches(project,pet) and pet.level and pet.ownerLevel and pet.level<pet.ownerLevel
    hud.wishPage=catchingUp and "catchup" or "wish"
    hud.wish:SetText(catchingUp and L("XP") or project and not project.petNumber and not project.guid and L("Map") or L("Goal"))
    local portraitPet=pet and (pet.guid or pet.name)
    if hud.portraitPet~=portraitPet then
        hud.portraitPet=portraitPet
        updatePetPortrait(hud)
    end
    hud.label:SetText(pet and pet.name or L("No active pet"))
    local petLevel=pet and pet.level
    local showLevel=petLevel~=nil and petLevel>0
    if hud.levelBadge:IsShown()~=showLevel then
        hud.levelBadge:SetShown(showLevel)
        hud.label:ClearAllPoints()
        hud.label:SetPoint("TOPLEFT",hud,"TOPLEFT",showLevel and 94 or 44,-12)
        hud.label:SetWidth(showLevel and 140 or 190)
    end
    if showLevel then hud.levelBadge.label:SetText(fmt(L("Lv. %d"),petLevel)) end
    local extra=pet and HP.session and HP.session.last and fmt(L("+%s XP"),num(HP.session.last))
    local detail=project and fmt(L("Dream pet · %s"),project.name)
    hud.detail=detail and (detail..(extra and (" · "..extra) or "")) or extra
    local power=pet and (pet.powerToken=="FOCUS" and L("Focus") or pet.powerToken=="MANA" and L("Mana")) or L("Resource")
    if pet and pet.powerToken=="MANA" then hud.power:SetStatusBarColor(.32,.66,.98,1)
    else hud.power:SetStatusBarColor(.92,.55,.26,1) end
    if hud.care then
        local wounded=pet and not pet.dead and pet.health and pet.maxHealth and pet.health<pet.maxHealth*.6
        local hungry=pet and not pet.dead and pet.mood and pet.mood<3 and hud.care.food
        hud.care.label:SetText(L(wounded and "Mend" or hungry and "Feed" or "Care"))
        tint(hud.care.label,(wounded or hungry) and palette.gold or palette.muted)
        hud.food:SetShown(hud.care.noFood and not combat)
    end
    HP.PaintPetVital(hud.health,pet,L("Health"),true)
    HP.PaintPetVital(hud.power,pet,power,false)
    paintHUDXP(hud.bar,pet)
    updateHUDPetStatus(hud,pet)
    updateHUDPrediction(hud)
    if hud.ammo:IsShown() then updateHUDAmmo(hud.ammo) end
    updateHUDCombat(hud,true)
    updateHUDHawks(hud,true)
    resizeHUD(hud)
    updateAdvisoryStrip(hud)
end

function HP.ScrollWindow(y)
    local range=U.scroll and HP.Number(HP.Call(U.scroll.GetVerticalScrollRange,U.scroll))
    if range then U.scroll:SetVerticalScroll(math.max(0,math.min(y,range))) end
end

function HP.Render()
    if not U.window then return end
    local pet=HP.pet
    U.pet=pet
    if U.mini then U.mini:SetShown(HP.db.minimap) end
    renderHUD(pet)
    HP.RefreshAspectBanner()
    if HP.RefreshTrackingBar then HP.RefreshTrackingBar() end
    if HP.RefreshPetBar then HP.RefreshPetBar() end
    if not U.window:IsShown() then return end
    applyLayout()
    if U.cockpit then
        if not U.window.dragging then HP.Cockpit.Settle(U.window) end
        U.hinted=HP.db.cockpitHint=="window"
        HP.Cockpit.Hint(U.hinted,function() HP.LeaveCockpit();HP.Render() end,
            function() HP.db.cockpitHint=false;HP.Render() end)
    end
    renderChrome()
    U.ammoUsed={}
    local place=table.concat({U.page,tostring(U.trainingPlan),tostring(U.allRanks),tostring(U.rangedView),tostring(U.settingsTab),tostring(U.views[U.page])},":")
    if U.lastPage~=place then
        U.scroll:SetVerticalScroll(0);U.lastPage=place
    end
    for _, page in ipairs(pages) do
        local active=U.page==page[1]
        U.nav[page[1]].selected:SetShown(active)
        highlight(U.nav[page[1]],active)
        if active then U.title:SetText(L(page[2])) end
    end
    if U.wow then
        local area=U.page~="settings" and areaFor()
        for _,entry in ipairs(AREAS) do
            if area==entry then U.title:SetText(L(entry.label)) end
        end
    end
    U.sub:SetText(pet and (pet.name..(pet.level and (" · "..fmt(L("Pet level %d"),pet.level)) or "")) or L("No active pet"))
    local journal=U.page=="journal"
    U.scroll:SetShown(not journal)
    if U.journal then
        U.journal:SetShown(journal)
        if not journal then U.journal.search:ClearFocus() end
    end
    if journal then
        local view=journalView()
        view:Show()
        HP.RenderJournal(view,pet)
        return
    end
    U.y,U.used=0,0
    if HP.HideGearSheet and U.page~="gear" then HP.HideGearSheet() end
    if U.roleButtons and U.page~="roles" then for _, b in pairs(U.roleButtons) do b:Hide() end end
    if U.skillButtons and U.page~="training" then
        for _, b in ipairs(U.skillButtons) do b:Hide() end
    end
    if U.page=="wish" then wishPage(pet)
    elseif U.page=="catchup" then catchupPage(pet)
    elseif U.page=="training" then skillsPage(pet)
    elseif U.page=="roles" then rolesPage(pet)
    elseif U.page=="ranged" then rangedPage()
    elseif U.page=="gear" then gearPage()
    elseif U.page=="settings" then settingsPage()
    elseif newPages[U.page] then
        local draw=HP.Pages and HP.Pages[U.page]
        if draw then draw() else restartNotice() end
    else petPage(pet) end
    for i=U.used+1,#U.rows do U.rows[i]:Hide() end
    -- the ammo boxes belong to one part of the settings only
    for key,edit in pairs(U.ammoInputs) do
        if not U.ammoUsed[key] then edit:Hide() end
    end
    U.body:SetHeight(math.max(30,U.y))
end
