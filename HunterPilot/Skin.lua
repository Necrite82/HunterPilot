local _, HP = ...
local Call = HP.Call

-- How the tracking bar and the pet bar draw their buttons. "auto" looks for
-- Masque or ElvUI and otherwise copies Blizzard's own action buttons, so the
-- bars sit next to the user's other bars without looking out of place.
local Skin={}
HP.Skin=Skin

Skin.Styles={{"auto","Automatic"},{"blizzard","Blizzard"},{"compact","Compact"}}

local white="Interface\\Buttons\\WHITE8X8"
local groups={}

local function hasAtlas(name)
    local api=C_Texture
    return api and api.GetAtlasInfo and Call(api.GetAtlasInfo,name)~=nil
end

local function masque()
    return LibStub and Call(LibStub,"Masque",true) or nil
end

local function elvui()
    local engine=type(ElvUI)=="table" and ElvUI[1]
    return type(engine)=="table" and engine or nil
end

-- what "auto" turns into on this UI
function Skin.Detect()
    if masque() then return "masque" end
    if elvui() then return "elvui" end
    return "blizzard"
end

function Skin.Setting()
    local value=HP.db and HP.db.barStyle
    for _,entry in ipairs(Skin.Styles) do
        if entry[1]==value then return value end
    end
    return "auto"
end

-- The look the buttons were built with. Masque and ElvUI hook into a button
-- once, so the bars pick a style when they are created and keep it until
-- the next reload.
function Skin.Mode()
    if not Skin.mode then
        local setting=Skin.Setting()
        Skin.mode=setting=="auto" and Skin.Detect() or setting
    end
    return Skin.mode
end

function Skin.NeedsReload()
    local setting=Skin.Setting()
    local wanted=setting=="auto" and Skin.Detect() or setting
    return Skin.mode~=nil and wanted~=Skin.mode
end

-- button size and gap for the current look
function Skin.Metrics()
    if Skin.Mode()=="compact" then return 26,3 end
    return 30,4
end

HP.BarGaps={0,2,4,6,8,10,14}

-- space between the buttons: the user's choice, else what suits the look
function Skin.Gap()
    local gap=HP.Number(HP.db and HP.db.barGap)
    if gap then return math.max(0,math.min(20,gap)) end
    local _,default=Skin.Metrics()
    return default
end

-- uses the border colour for states
local function tinted()
    local mode=Skin.Mode()
    return mode=="compact" or mode=="elvui"
end

-- the bar behind the buttons: a dark panel in the compact look, nothing in
-- the others unless the bar is being moved
function Skin.Bar(bar,moving)
    local mode=Skin.Mode()
    if mode=="compact" then
        bar:SetBackdropColor(.075,.085,.105,.92)
        local border=HP.Style.palette.border
        bar:SetBackdropBorderColor(border[1],border[2],border[3],1)
    elseif mode=="elvui" and bar.SetTemplate and not bar.elvSkinned then
        bar.elvSkinned=pcall(bar.SetTemplate,bar,"Transparent")
    elseif mode~="elvui" then
        bar:SetBackdropColor(0,0,0,moving and .35 or 0)
        bar:SetBackdropBorderColor(1,.82,0,moving and .6 or 0)
    end
end

local function frameTexture(btn,atlas,fallback,layer,blend)
    local texture=btn:CreateTexture(nil,layer or "OVERLAY")
    if hasAtlas(atlas) then
        texture:SetAtlas(atlas)
        texture:SetPoint("TOPLEFT",btn,"TOPLEFT",0,0)
        texture:SetPoint("BOTTOMRIGHT",btn,"BOTTOMRIGHT",1,-1)
    else
        -- the old square button art is larger than the button itself
        texture:SetTexture(fallback)
        texture:SetPoint("CENTER")
        local size=btn:GetWidth()*1.82
        texture:SetSize(size,size)
    end
    if blend then texture:SetBlendMode(blend) end
    return texture
end

local function blizzard(btn)
    btn:SetBackdrop(nil)
    btn.icon:ClearAllPoints()
    btn.icon:SetAllPoints(btn)
    btn.icon:SetTexCoord(0,1,0,1)
    if hasAtlas("UI-HUD-ActionBar-IconFrame-Mask") and btn.CreateMaskTexture then
        local mask=btn:CreateMaskTexture()
        mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask")
        mask:SetAllPoints(btn.icon)
        btn.icon:AddMaskTexture(mask)
    else
        btn.icon:SetTexCoord(.07,.93,.07,.93)
    end
    if hasAtlas("UI-HUD-ActionBar-IconFrame-Background") then
        local slot=btn:CreateTexture(nil,"BACKGROUND")
        slot:SetAtlas("UI-HUD-ActionBar-IconFrame-Background")
        slot:SetAllPoints(btn)
    end
    btn.normal=frameTexture(btn,"UI-HUD-ActionBar-IconFrame","Interface\\Buttons\\UI-Quickslot2","ARTWORK")
    btn.normal:SetDrawLayer("ARTWORK",1)
    local pushed=frameTexture(btn,"UI-HUD-ActionBar-IconFrame-Down","Interface\\Buttons\\UI-Quickslot-Depress")
    btn:SetPushedTexture(pushed)
    local highlight=frameTexture(btn,"UI-HUD-ActionBar-IconFrame-Mouseover","Interface\\Buttons\\ButtonHilight-Square","HIGHLIGHT","ADD")
    btn:SetHighlightTexture(highlight)
end

local function compact(btn)
    btn:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=2})
    btn:SetBackdropColor(0,0,0,.45)
    btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
end

local function autocastOverlay(btn)
    if not hasAtlas("UI-HUD-ActionBar-PetAutoCast-Corners") then return end
    local ok,overlay=pcall(CreateFrame,"Frame",nil,btn,"AutoCastOverlayTemplate")
    if not ok or not overlay or not overlay.ShowAutoCastEnabled then return end
    overlay:SetAllPoints(btn)
    overlay:SetFrameLevel(btn:GetFrameLevel()+2)
    overlay:Hide()
    return overlay
end

-- Builds the look of a button made with SecureActionButtonTemplate and
-- BackdropTemplate. The caller sets btn.icon and btn.cooldown first.
-- group: the Masque group name ("Pet bar", "Tracking bar").
function Skin.Button(btn,group)
    local mode=Skin.Mode()
    btn.skin=mode
    if mode=="compact" then compact(btn) else blizzard(btn) end

    -- shown for the active tracking or stance, Blizzard's checked look
    btn.checked=frameTexture(btn,"UI-HUD-ActionBar-IconFrame-Mouseover","Interface\\Buttons\\CheckButtonHilight","OVERLAY","ADD")
    btn.checked:Hide()
    -- a soft pulse for the tracking the target wants
    btn.glow=btn:CreateTexture(nil,"OVERLAY")
    btn.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    btn.glow:SetBlendMode("ADD")
    btn.glow:SetPoint("CENTER")
    btn.glow:SetSize(btn:GetWidth()*1.9,btn:GetHeight()*1.9)
    btn.glow:Hide()
    if mode~="compact" then btn.autocastOverlay=autocastOverlay(btn) end
    -- a small green corner when there is no Blizzard autocast art
    btn.autocast=btn:CreateTexture(nil,"OVERLAY")
    btn.autocast:SetSize(7,7)
    btn.autocast:SetPoint("BOTTOMRIGHT",-2,2)
    btn.autocast:SetColorTexture(.55,.85,.67,1)
    btn.autocast:Hide()

    if mode=="masque" then
        local lib=masque()
        local ok,masqueGroup=pcall(lib.Group,lib,"HunterPilot",group)
        if ok and masqueGroup then
            groups[group]=masqueGroup
            pcall(masqueGroup.AddButton,masqueGroup,btn,{Icon=btn.icon,Cooldown=btn.cooldown,Normal=btn.normal,
                Pushed=btn:GetPushedTexture(),Highlight=btn:GetHighlightTexture(),Checked=btn.checked})
        end
    elseif mode=="elvui" then
        if btn.normal then btn.normal:SetAlpha(0) end
        btn.icon:ClearAllPoints()
        btn.icon:SetPoint("TOPLEFT",1,-1)
        btn.icon:SetPoint("BOTTOMRIGHT",-1,1)
        btn.icon:SetTexCoord(.08,.92,.08,.92)
        if btn.SetTemplate then pcall(btn.SetTemplate,btn,"Default") end
        if btn.StyleButton then pcall(btn.StyleButton,btn) end
    end
end

local function border(btn,color,alpha)
    if btn.SetBackdropBorderColor then btn:SetBackdropBorderColor(color[1],color[2],color[3],alpha or 1) end
end

-- state: "active" (tracking or stance in use), "wanted" (the target wants
-- this one; pulse 0..1), "both", "autocast", "allowed" (autocast possible)
-- or nil
function Skin.State(btn,state,pulse)
    local palette=HP.Style.palette
    local autocast=state=="autocast"
    if tinted() then
        btn.checked:Hide()
        btn.glow:Hide()
        if state=="both" then border(btn,palette.green)
        elseif state=="wanted" then border(btn,palette.green,.5+.5*(pulse or 1))
        elseif state=="active" then border(btn,palette.gold)
        elseif autocast then border(btn,palette.green)
        elseif state=="allowed" then border(btn,palette.green,.35)
        elseif btn.skin=="elvui" then border(btn,{0,0,0})
        else border(btn,palette.border) end
        btn.autocast:SetShown(autocast)
        return
    end
    btn.checked:SetShown(state=="active" or state=="both")
    local wanted=state=="wanted" or state=="both"
    btn.glow:SetShown(wanted)
    if wanted then
        local green=palette.green
        btn.glow:SetVertexColor(green[1],green[2],green[3])
        btn.glow:SetAlpha(state=="both" and .55 or .35+.65*(pulse or 1))
    end
    local overlay=btn.autocastOverlay
    if overlay then
        overlay:SetShown(autocast or state=="allowed")
        pcall(overlay.ShowAutoCastEnabled,overlay,autocast)
        btn.autocast:Hide()
    else
        btn.autocast:SetShown(autocast)
    end
end

----------------------------------------------------------------------
-- The HUD, the combat bar, hawk timers and alerts: tooltip frames and
-- Blizzard's status bar texture, ElvUI's own panels, or the dark look.
----------------------------------------------------------------------

local tooltip={bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}

-- frames painted by the window code keep calling this with their colour
function Skin.PaintPanel(frame,color)
    local kind=frame.hpPanel
    if kind=="elvui" then return end
    if kind=="inner" then
        frame:SetBackdropColor(0,0,0,.35)
        frame:SetBackdropBorderColor(0,0,0,0)
        return
    end
    color=HP.Warm(color)
    frame:SetBackdropColor(color[1]*.5,color[2]*.5,color[3]*.5,.85)
    frame:SetBackdropBorderColor(.62,.62,.62,1)
end

function Skin.Panel(frame)
    local mode=Skin.Mode()
    if mode=="compact" or not frame or frame.hpPanel then return end
    if mode=="elvui" and frame.SetTemplate and pcall(frame.SetTemplate,frame,"Transparent") then
        frame.hpPanel="elvui"
        return
    end
    frame:SetBackdrop(tooltip)
    frame.hpPanel="panel"
    Skin.PaintPanel(frame,HP.Style.palette.side)
end

-- boxes inside a panel: no frame of their own, only a darker ground
function Skin.Inner(frame)
    if Skin.Mode()=="compact" or not frame or frame.hpPanel then return end
    frame:SetBackdrop({bgFile=white})
    frame.hpPanel="inner"
    Skin.PaintPanel(frame)
end

function Skin.StatusBar(bar)
    local mode=Skin.Mode()
    if mode=="compact" or not bar or not bar.SetStatusBarTexture then return end
    local texture="Interface\\TargetingFrame\\UI-StatusBar"
    local engine=mode=="elvui" and elvui()
    if engine and type(engine.media)=="table" and engine.media.normTex then texture=engine.media.normTex end
    bar:SetStatusBarTexture(texture)
    if bar.background then bar.background:SetColorTexture(0,0,0,.45) end
end

local function children(frame,each)
    if not frame or not frame.GetChildren then return end
    for _,child in ipairs({frame:GetChildren()}) do
        each(child)
        children(child,each)
    end
end

-- panels: the outer frames; buttons: turned into Blizzard's red buttons
-- inner: frames that sit inside the HUD (the combat bar) and get no frame of their own
function Skin.HUD(panels,buttons,bars,inner)
    if Skin.Mode()=="compact" then return end
    for _,frame in ipairs(inner or {}) do Skin.Inner(frame) end
    local red={}
    for _,btn in ipairs(buttons) do red[btn]=true end
    for _,panel in ipairs(panels) do
        Skin.Panel(panel)
        children(panel,function(child)
            if red[child] or child.hpPanel or not child.GetBackdrop or not child:GetBackdrop() then return end
            -- see-through boxes (the mood ring over the portrait) stay see-through
            local _,_,_,alpha=child:GetBackdropColor()
            if alpha and alpha<.05 then return end
            Skin.Inner(child)
        end)
    end
    if Skin.Mode()~="elvui" then
        for _,btn in ipairs(buttons) do HP.RedButton(btn,true) end
    end
    for _,bar in ipairs(bars) do Skin.StatusBar(bar) end
end

function Skin.ReskinGroups()
    for _,group in pairs(groups) do
        if group.ReSkin then pcall(group.ReSkin,group) end
    end
end
