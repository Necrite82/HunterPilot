local _, HP = ...
local L, fmt, num = HP.L, string.format, HP.DisplayNumber
local W, H, SIDE = 780, 535, 158
local palette = {
    window={.082,.094,.114}, side={.071,.082,.102}, panel={.102,.122,.153},
    raised={.137,.165,.200}, border={.188,.216,.255}, gold={.937,.816,.541},
    muted={.663,.678,.714}, green={.553,.847,.667},
}
local white = "Interface\\Buttons\\WHITE8X8"
local icon = "Interface\\AddOns\\HunterPilot\\Media\\HunterPilot"
local backdrop = {bgFile=white,edgeFile=white,edgeSize=1}
local pages = {{"pet","Pet"},{"catchup","Catch-up guide"},{"training","Skills"},{"roles","Pet recommendations"},
    {"ranged","Ranged"},{"settings","Settings"}}
local U = {rows={},nav={}}

local function tint(object, color)
    object:SetTextColor(color[1],color[2],color[3])
end

local function shade(frame, color)
    frame:SetBackdropColor(color[1],color[2],color[3],1)
    local border=palette.border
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
    btn:SetScript("OnEnter",function(self) shade(self,palette.raised) end)
    btn:SetScript("OnLeave",function(self) shade(self,self.restingColor or palette.panel) end)
    return btn
end

local function highlight(btn, active)
    btn.restingColor=active and palette.raised or palette.panel
    shade(btn,btn.restingColor)
    tint(btn:GetFontString(),active and palette.gold or palette.muted)
end

local function bar(parent,width)
    local track=CreateFrame("StatusBar",nil,parent)
    track:SetSize(width,6)
    track:SetStatusBarTexture(white)
    track:SetStatusBarColor(.90,.74,.41,1)
    local background=track:CreateTexture(nil,"BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(.22,.25,.29,1)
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
        if not locked or not locked() then self:StartMoving();self.dragging=true end
    end)
    frame:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self.dragging=false
        local point,_,relative,x,y=self:GetPoint(1)
        HP.db[key]={point,relative,x,y}
    end)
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

local function mapWindow()
    local frame=surface("Frame",UIParent,"HunterPilotMap")
    frame:Hide()
    frame:SetSize(480,384)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    shade(frame,palette.window)
    draggable(frame,"mapPosition")
    position(frame,"mapPosition","CENTER",32,16)
    tinsert(UISpecialFrames,"HunterPilotMap")
    frame.heading=font(frame,"GameFontNormalLarge",12,10,411)
    frame.heading:SetWordWrap(false)
    frame.zone=font(frame,"GameFontHighlightSmall",12,33,450)
    tint(frame.zone,palette.muted)
    local close=button(frame,27,22,"×",function() frame:Hide() end)
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-10,-8)
    local view=surface("Frame",frame)
    view:SetSize(456,270);view:SetPoint("TOPLEFT",frame,"TOPLEFT",12,-52)
    frame.canvas=CreateFrame("Frame",nil,view)
    frame.canvas:SetPoint("CENTER",view,"CENTER")
    frame.empty=font(view,"GameFontHighlightSmall",14,106,428)
    frame.empty:SetJustifyH("CENTER")
    frame.empty:SetText(L("Zone map unavailable here. The waypoint still uses the coordinates shown."))
    frame.status=font(frame,"GameFontDisableSmall",12,330,452)
    frame.status:SetText(L("Select the marker to set a waypoint."))
    local function setPoint()
        local ok, source=HP.Waypoint(frame.spot,frame.targetName)
        local labels={
            tomtom="TomTom waypoint selected",
            tomtomPin="TomTom marker set. Check the arrow in TomTom settings.",
            native="Waypoint set on the world map",
        }
        frame.status:SetText(L(ok and labels[source] or "Waypoint unavailable for this location"))
    end
    local world=button(frame,140,24,L("Open world map"),function()
        if not WorldMapFrame then HP.Call(C_AddOns and C_AddOns.LoadAddOn,"Blizzard_WorldMap") end
        if WorldMapFrame then
            HP.Call(ShowUIPanel,WorldMapFrame)
            HP.Call(WorldMapFrame.SetMapID,WorldMapFrame,frame.spot.map)
            if WorldMapFrame:IsShown() then frame:Hide() end
        end
    end)
    world:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",12,8)
    local waypoint=button(frame,150,24,L("Set waypoint"),setPoint)
    waypoint:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-12,8)
    frame.pin=button(frame.canvas,24,24,"+",setPoint)
    frame.pin:SetScript("OnEnter",function(owner)
        tooltip(owner,{title=frame.targetName,detail=L("Set waypoint"),creatureID=frame.spot.creatureID})
    end)
    frame.pin:SetScript("OnLeave",hideTooltip)
    frame.player=frame.canvas:CreateTexture(nil,"ARTWORK")
    frame.player:SetSize(15,15);frame.player:SetTexture("Interface\\Minimap\\MinimapArrow")
    return frame
end

function HP.ShowMap(spot,title)
    if not HP.HasLocation(spot) then return false end
    U.map=U.map or mapWindow()
    local frame=U.map
    hideTooltip()
    frame.spot=spot
    frame.targetName=title or spot.name or L("Learning location")
    frame.heading:SetText(frame.targetName)
    frame.zone:SetText(HP.MapName(spot.map)..fmt(" · %.1f / %.1f",spot.x*100,spot.y*100))
    frame:Show()
    frame:Raise()
    local w,h=HP.Call(HP.DrawZoneMap,frame.canvas,spot.map,454,268)
    frame.canvas:SetShown(w~=nil);frame.empty:SetShown(w==nil)
    frame.status:SetText(w and L("Select the marker to set a waypoint.") or "")
    if w then
        frame.pin:ClearAllPoints();frame.pin:SetPoint("CENTER",frame.canvas,"TOPLEFT",spot.x*w,-spot.y*h)
        local map,x,y=HP.MapPosition()
        local visible=map==spot.map and x~=nil and y~=nil
        frame.player:SetShown(visible)
        if visible then
            frame.player:ClearAllPoints();frame.player:SetPoint("CENTER",frame.canvas,"TOPLEFT",x*w,-y*h)
            frame.player:SetRotation(HP.Number(HP.Call(GetPlayerFacing)) or 0)
        end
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
    local minutes=HP.XPMinutes(U.pet,HP.XPRate(HP.session,HP.Now()))
    hud.eta:SetShown(minutes~=nil)
    if minutes then hud.eta:SetText(fmt(L("Approx. %d min to level"),minutes)) end
    hud:SetHeight(minutes and 67 or 53)
end

function HP.Open(page)
    if not U.window then return end
    U.page=page or U.page
    U.window:Show()
    HP.Render()
end

function HP.Toggle()
    if not U.window then return end
    if U.window:IsShown() then U.window:Hide() else HP.Open() end
end

function HP.CreateUI()
    U.page="pet"
    local frame=surface("Frame",UIParent,"HunterPilotWindow")
    U.window=frame
    frame:SetSize(W,H);frame:SetFrameStrata("HIGH");shade(frame,palette.window)
    draggable(frame,"windowPosition")
    position(frame,"windowPosition","CENTER",0,0)
    tinsert(UISpecialFrames,"HunterPilotWindow")
    frame:SetScript("OnHide",function() if U.map then U.map:Hide() end end)

    local side=surface("Frame",frame)
    side:SetPoint("TOPLEFT");side:SetPoint("BOTTOMLEFT");side:SetWidth(SIDE);shade(side,palette.side)
    local emblem=side:CreateTexture(nil,"ARTWORK")
    emblem:SetTexture(icon);emblem:SetSize(32,32);emblem:SetPoint("TOPLEFT",side,"TOPLEFT",9,-8)
    local title=font(side,"GameFontNormalLarge",46,15,SIDE-51)
    title:SetText("HunterPilot");tint(title,palette.gold)
    for i,page in ipairs(pages) do
        local tab=button(side,SIDE-16,33,L(page[2]),function() HP.Open(page[1]) end)
        tab:SetPoint("TOPLEFT",side,"TOPLEFT",8,-59-(i-1)*39)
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
    frame:Hide()

    local hud=surface("Button",UIParent,"HunterPilotHUD")
    U.hud=hud
    hud:SetSize(246,53);hud:SetFrameStrata("MEDIUM")
    draggable(hud,"hudPosition",function() return HP.db.lockHUD end)
    position(hud,"hudPosition","BOTTOM",0,178)
    hud:SetScript("OnClick",function() HP.Toggle() end)
    hud.label=font(hud,"GameFontHighlightSmall",9,7,229);hud.label:SetWordWrap(false)
    hud.sub=font(hud,"GameFontDisableSmall",9,24,229);hud.sub:SetWordWrap(false)
    hud.eta=font(hud,"GameFontHighlightSmall",9,38,229);hud.eta:SetWordWrap(false)
    tint(hud.eta,palette.gold);hud.eta:Hide()
    hud.bar=bar(hud,228);hud.bar:SetPoint("BOTTOMLEFT",hud,"BOTTOMLEFT",9,7)
    hud:SetScript("OnUpdate",function(self,elapsed)
        self.predictionElapsed=(self.predictionElapsed or 0)+elapsed
        if self.predictionElapsed<10 then return end
        self.predictionElapsed=0
        updateHUDPrediction(self)
    end)
    hud:SetScript("OnEnter",function(self)
        tooltip(self,{title=U.pet and U.pet.name,detail=xpText(U.pet).."\n"..L("Drag the HUD with the left mouse button when unlocked. Click to open HunterPilot.")})
    end)
    hud:SetScript("OnLeave",hideTooltip)
    hud:Hide()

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
        btn.title=font(btn,"GameFontHighlight",10,8,U.contentWidth-20)
        btn.detail=font(btn,"GameFontHighlightSmall",10,27,U.contentWidth-20)
        tint(btn.detail,palette.muted)
        btn:SetScript("OnClick",function(self) if self.action then self.action() end end)
        btn:SetScript("OnEnter",function(self) if self.tip then tooltip(self,self.tip) end end)
        btn:SetScript("OnLeave",hideTooltip)
        U.rows[U.used]=btn
    end
    local inset=options.inset or 0
    local rowWidth=U.contentWidth-inset
    btn:ClearAllPoints();btn:SetPoint("TOPLEFT",U.body,"TOPLEFT",inset,-U.y)
    local width=rowWidth-20-(options.button and 140 or 0)
    btn.title:SetWidth(width)
    btn.detail:SetWidth(width)
    btn.title:SetText(title);tint(btn.title,options.color or palette.gold)
    btn.detail:SetText(detail or "")
    tint(btn.detail,options.detailColor or palette.muted)
    btn.detail:ClearAllPoints()
    local titleHeight=math.max(15,btn.title:GetStringHeight() or 0)
    btn.detail:SetPoint("TOPLEFT",btn,"TOPLEFT",10,-(titleHeight+12))
    local detailHeight=detail and detail~="" and math.max(13,btn.detail:GetStringHeight() or 0) or 0
    local height=titleHeight+detailHeight+20

    if options.values then
        if not btn.values then btn.values={} end
        local columnWidth=(width-12)/2
        local fieldHeight=0
        for i,field in ipairs(options.values) do
            if not btn.values[i] then
                btn.values[i]={
                    label=font(btn,"GameFontDisableSmall",0,0,columnWidth),
                    value=font(btn,"GameFontHighlightSmall",0,0,columnWidth),
                }
            end
            local label,value=btn.values[i].label,btn.values[i].value
            local x=10+(i-1)*(columnWidth+12)
            label:ClearAllPoints();label:SetPoint("TOPLEFT",btn,"TOPLEFT",x,-height)
            label:SetWidth(columnWidth);label:SetText(field[1]);label:Show()
            local labelHeight=math.max(13,label:GetStringHeight() or 0)
            value:ClearAllPoints();value:SetPoint("TOPLEFT",btn,"TOPLEFT",x,-height-labelHeight-3)
            value:SetWidth(columnWidth);value:SetText(field[2]);value:Show()
            tint(value,field[3] or {1,1,1})
            fieldHeight=math.max(fieldHeight,labelHeight+3+math.max(13,value:GetStringHeight() or 0))
        end
        height=height+fieldHeight+10
    elseif btn.values then
        for _,field in ipairs(btn.values) do field.label:Hide();field.value:Hide() end
    end

    if options.progress then
        btn.progress=btn.progress or bar(btn,U.contentWidth-20)
        btn.progress:ClearAllPoints();btn.progress:SetPoint("TOPLEFT",btn,"TOPLEFT",10,-height)
        barValue(btn.progress,options.progress)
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
        highlight(btn.control,true)
        btn.control:Show()
        height=math.max(height,42)
    elseif btn.control then
        btn.control:Hide()
        btn.control.action=nil
    end
    btn:SetSize(rowWidth,height)
    btn.action,btn.tip=not options.button and options.action or nil,options.tip
    shade(btn,options.selected and palette.raised or palette.panel)
    if options.section then
        btn:SetBackdropColor(0,0,0,0)
        btn:SetBackdropBorderColor(0,0,0,0)
    end
    btn:Show()
    U.y=U.y+height+6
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

local function petPage(pet)
    if not pet then
        row(L("No active pet"),nil,{button=L("Find a pet"),action=function() HP.Open("roles") end})
        return
    end
    local session=HP.session
    local rate=HP.XPRate(session,HP.Now())
    local remaining=pet.xp and pet.goal and pet.goal>0 and pet.xp<=pet.goal and pet.goal-pet.xp
    local nextLevel=pet.level and remaining and fmt(L("%s XP to level %d"),num(remaining),pet.level+1)
    local minutes=HP.XPMinutes(pet,rate)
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
    row(L("Training points"),pet.points and fmt(L("%d free / %d total"),pet.points,pet.total) or "—",{
        button=L("Missing skills"),action=function() U.trainingPlan=true;HP.Open("training") end,
    })
end

local catchupTargetLabels={
    trivial="Grey for your hunter. Try a stronger enemy.",
    candidate="In range for experience. Verify the pet's XP gain after a kill.",
    dead="Target is already dead.",
}

local function catchupPage(pet)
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
    local previous=U.catchupPrevious
    if previous and previous.guid~=pet.guid then previous=nil;U.catchupPrevious=nil end
    row(L("Compare training spots"),L("Fight for about three minutes per spot. Keep the spot with higher pet XP per minute."),{
        button=L("Restart XP test"),action=function()
            local measured=HP.XPRate(HP.session,HP.Now())
            if measured then U.catchupPrevious={guid=pet.guid,rate=measured} end
            HP.session=nil
            HP.Refresh()
        end,
        values={
            {L("Current test"),rate and fmt(L("%s XP/min"),num(rate/60)) or L("Waiting for XP measurement")},
            {L("Previous test"),previous and fmt(L("%s XP/min"),num(previous.rate/60)) or "—"},
        },
    })
end

local function rankTitle(rank)
    return rank.name.." · "..fmt(L("Rank %d"),rank.rank)
end

local function planPage(pet)
    local plan=HP.TrainingPlan(pet,HP.Number(HP.Call(UnitLevel,"player")))
    if not plan then
        row(L("Training plan"),pet and L("Pet spellbook unavailable") or L("No active pet"))
        return
    end
    row(fmt(L("Missing skills for %s"),plan.pet.name),plan.live and fmt(L("Pet level %d"),plan.pet.level)
        or fmt(L("Saved pet spellbook at level %d"),plan.pet.level),{
        button=L(plan.pinned and "Release training plan" or "Keep this pet"),
        action=function()
            if plan.pinned then HP.db.trainingPet=nil else HP.db.trainingPet=plan.pet end
            HP.Render()
        end,
    })
    if #plan.beasts>0 or #plan.practice>0 then
        section(L("Learn from wild beasts"),L(plan.pinned and "Use the teaching pet's abilities, then check Beast Training."
            or "Check Beast Training first. Keep this pet in the plan before stabling it."))
        for _,rank in ipairs(plan.practice) do row(rankTitle(rank),L("Use your active teaching pet")) end
        for _,beast in ipairs(plan.beasts) do
            local names={}
            for _,rank in ipairs(beast.ranks) do names[#names+1]=rankTitle(rank) end
            locationRow(beast.spot,table.concat(names,"\n"))
        end
    end
    if #plan.known>0 then
        section(L("Already learned by your hunter"))
        for _,rank in ipairs(plan.known) do
            local detail=rank.label
            if rank.state==1 then detail=detail.." · "..fmt(L("%d training points"),rank.points) end
            row(rankTitle(rank),detail,{detailColor=rank.state==1 and palette.green})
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

local function skillsPage(pet)
    if not U.skillButtons then
        U.skillButtons={}
        for i,label in ipairs({"Next ranks","All ranks","Training help","Spellbook","Training plan"}) do
            local b=button(U.body,108,28,L(label),function()
                if i==3 then U.trainingHelp=not U.trainingHelp
                elseif i==4 then U.showBook=not U.showBook
                elseif i~=5 then U.allRanks=i==2;U.skill=nil end
                U.trainingPlan=i==5 and not U.trainingPlan
                U.scroll:SetVerticalScroll(0)
                HP.Render()
            end)
            b:SetPoint("TOPLEFT",U.body,"TOPLEFT",(i-1)*116,0)
            U.skillButtons[i]=b
        end
    end
    for i,b in ipairs(U.skillButtons) do
        local active=(i==1 and not U.allRanks) or (i==2 and U.allRanks) or (i==3 and U.trainingHelp) or (i==4 and U.showBook)
        highlight(b,(U.trainingPlan and i==5) or (not U.trainingPlan and active))
        b:Show()
    end
    U.y=36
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
    row(L("Current pet"),current..(active and ("\n"..L("Fits this role")) or ""),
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

local function rangedPage()
    local setup=HP.RangedSetup()
    if not setup.kind then
        row(setup.loading and L("Unknown ranged data") or L("Equip a bow, crossbow or gun to compare ammo."))
        return
    end
    local weapon=HP.ItemName(setup.weapon,L("Weapon"))
    row(L("Weapon").." · "..weapon,L(setup.kind=="arrow" and "Arrows" or "Bullets"),
        {tip={item=setup.weapon,title=weapon}})
    local absent=setup.kind=="arrow" and L("No matching quiver equipped") or L("No matching ammo pouch equipped")
    gearLine(L("Equipped setup"),setup.equipped,L("No compatible ammo equipped"))
    gearLine(L("Equipped bag"),setup.bag,absent,true)
    gearLine(L("Best from your bags"),setup.owned,L("No matching ammo in bags"))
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
    local refill=setup.refill
    if refill then
        local source=refill.priceSource
        local detail=fmt(L("%s / 1,000 shots"),HP.Money(math.ceil(refill.unit*1000))).." · "..source.name
        local last=source.at and date and date("%d.%m.",source.at)
        if last then detail=detail.." · "..fmt(L("last seen %s"),last) end
        local location=HP.HasLocation(source)
        row(L("Cheapest observed refill").." · "..refill.name,detail,{
            tip={item=refill.id,title=refill.name,detail=detail},
            button=location and L("Show on map"),
            action=location and function() HP.ShowMap(source,source.name) end,
        })
    else row(L("Cheapest observed refill"),L("Open an ammo merchant to record actual stack prices.")) end
    row(L("Ammo damage and bag speed are shown separately. Item requirements can still depend on the source."))
end

local function settingsPage()
    for _, item in ipairs({{"hud","Show pet HUD"},{"lockHUD","Lock HUD position"},{"minimap","Show Minimap button"},
        {"beastTooltips","Show taming abilities in tooltips"}}) do
        local key=item[1]
        row((HP.db[key] and "[x] " or "[ ] ")..L(item[2]),nil,{
            selected=HP.db[key],action=function() HP.db[key]=not HP.db[key];HP.Render() end,
        })
    end
    row(L("Reset window positions"),nil,{action=function()
        HP.db.windowPosition,HP.db.hudPosition,HP.db.mapPosition=nil,nil,nil
        position(U.window,"windowPosition","CENTER",0,0)
        position(U.hud,"hudPosition","BOTTOM",0,178)
        if U.map then position(U.map,"mapPosition","CENTER",32,16) end
    end})
end

function HP.Render()
    if not U.window then return end
    local pet=HP.pet
    U.pet=pet
    if U.mini then U.mini:SetShown(HP.db.minimap) end
    U.hud:SetShown(pet~=nil and HP.db.hud)
    if pet then
        U.hud.label:SetText(pet.name.." · "..xpText(pet))
        local extra=HP.session and HP.session.last and fmt(L("+%s XP"),num(HP.session.last))
        U.hud.sub:SetText((pet.loyalty or "—")..(extra and (" · "..extra) or ""))
        barValue(U.hud.bar,pet)
        updateHUDPrediction(U.hud)
    end
    if not U.window:IsShown() then return end
    if U.lastPage~=U.page then
        U.scroll:SetVerticalScroll(0);U.lastPage=U.page
    end
    for _, page in ipairs(pages) do
        local active=U.page==page[1]
        U.nav[page[1]].selected:SetShown(active)
        highlight(U.nav[page[1]],active)
        if active then U.title:SetText(L(page[2])) end
    end
    U.sub:SetText(pet and (pet.name..(pet.level and (" · "..fmt(L("Pet level %d"),pet.level)) or "")) or L("No active pet"))
    U.y,U.used=0,0
    if U.roleButtons and U.page~="roles" then for _, b in pairs(U.roleButtons) do b:Hide() end end
    if U.skillButtons and U.page~="training" then
        for _, b in ipairs(U.skillButtons) do b:Hide() end
    end
    if U.page=="catchup" then catchupPage(pet)
    elseif U.page=="training" then skillsPage(pet)
    elseif U.page=="roles" then rolesPage(pet)
    elseif U.page=="ranged" then rangedPage()
    elseif U.page=="settings" then settingsPage()
    else petPage(pet) end
    for i=U.used+1,#U.rows do U.rows[i]:Hide() end
    U.body:SetHeight(math.max(30,U.y))
end
