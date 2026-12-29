local _, HP = ...
local Call, Number, L = HP.Call, HP.Number, HP.L

-- Hunter tracking spells and the creature type (UnitCreatureType id) each one is for
HP.TrackingSpells={
    -- herbalism, mining and the dwarves' treasure search, if wanted: leftmost
    {2383,"Find Herbs",nil,true}, {2580,"Find Minerals",nil,true}, {2481,"Find Treasure",nil,true},
    {1494,"Track Beasts",1}, {19883,"Track Humanoids",7}, {19884,"Track Undead",6}, {19878,"Track Demons",3},
    {19880,"Track Elementals",4}, {19882,"Track Giants",5}, {19879,"Track Dragonkin",2}, {19885,"Track Hidden"},
}
local byType={}
for _,entry in ipairs(HP.TrackingSpells) do
    if entry[3] then byType[entry[3]]=entry end
    _G["BINDING_NAME_CLICK HunterPilotTrack"..entry[1]..":LeftButton"]=L(entry[2])
end

local SIZE,GAP,PAD,HEAD=26,4,6,20
local bar,buttons,layoutPending
local events=CreateFrame("Frame")

local function knownSpell(spell)
    local book=C_SpellBook
    return Call(book and book.IsSpellKnown,spell)==true or Call(IsPlayerSpell,spell)==true or Call(IsSpellKnown,spell)==true
end

local function locked()
    return Call(InCombatLockdown)==true
end

-- the tracking that is on right now, from the minimap's tracking list or the buff
function HP.ActiveTracking()
    local api=C_Minimap
    local count=Number(Call(api and api.GetNumTrackingTypes))
    if count then
        for index=1,count do
            local info=Call(api.GetTrackingInfo,index)
            if type(info)=="table" and info.active==true then
                local spell=Number(info.spellID)
                for _,entry in ipairs(HP.TrackingSpells) do
                    if entry[1]==spell then return spell end
                end
            end
        end
    end
    local auras=C_UnitAuras
    for _,entry in ipairs(HP.TrackingSpells) do
        if Call(auras and auras.GetPlayerAuraBySpellID,entry[1]) then return entry[1] end
    end
end

-- the target's creature type: its id (nil when the game keeps it hidden) and the raw name for display
function HP.TargetCreatureType()
    if Call(UnitExists,"target")~=true or Call(UnitIsDeadOrGhost,"target")==true then return end
    local ok,name,id=pcall(UnitCreatureType,"target")
    if not ok then return end
    return Number(id),name
end

function HP.TrackingFor(typeID)
    local entry=typeID and byType[typeID]
    return entry and knownSpell(entry[1]) and entry[1] or nil
end

local function enabled()
    return HP.db.trackingBar and (HP.db.trackingDetached or HP.db.hud)
end

local function scale()
    local value=Number(HP.db.trackingScale) or 1
    return math.max(.6,math.min(2,value))
end

-- Everything that moves, sizes or shows the bar: its symbols are secure
-- buttons, which the game only lets us touch out of combat.
local function layout()
    if locked() then layoutPending=true;return end
    layoutPending=false
    if bar:GetScale()~=scale() then bar:SetScale(scale()) end
    GAP=HP.Skin.Gap()+1
    bar.gap=HP.Skin.Gap()
    local unlocked=HP.Style.layoutDock(bar)
    bar.grip:SetShown(unlocked)
    HP.Skin.Bar(bar,unlocked)
    local shown=0
    for _,btn in ipairs(buttons) do
        local known=knownSpell(btn.spell) and (not btn.gathering or HP.db.trackingGathering)
        btn:ClearAllPoints()
        if known then
            btn:SetPoint("TOPLEFT",bar,"TOPLEFT",PAD+shown*(SIZE+GAP),-HEAD)
            shown=shown+1
        end
        btn:SetShown(known)
    end
    bar:SetWidth(math.max(150,PAD*2+shown*SIZE+math.max(0,shown-1)*GAP))
    bar:SetShown(enabled() and (shown>0 or unlocked) or false)
    bar.shownFor=enabled() and true or false
end

-- learned or forgot a tracking: lay the symbols out again (after combat)
function HP.InvalidateTracking()
    layoutPending=true
    HP.RefreshTrackingBar()
end

function HP.RefreshTrackingBar()
    if not bar then return end
    if not locked() and (layoutPending or bar.gap~=HP.Skin.Gap() or bar.shownFor~=(enabled() and true or false)
        or bar.detached~=HP.db.trackingDetached or bar.unlocked~=(HP.db.trackingDetached and not HP.db.lockTracking)) then
        layout()
    end
    if not bar:IsShown() then return end
    local style=HP.Style
    local active=HP.ActiveTracking()
    local typeID,typeName=HP.TargetCreatureType()
    local wanted=HP.TrackingFor(typeID)
    local hasTarget=Call(UnitExists,"target")==true
    if not hasTarget then
        bar.target:SetText(L("No target"))
    elseif type(typeName)~="string" or not pcall(bar.target.SetText,bar.target,typeName) then
        bar.target:SetText(L("Unknown"))
    end
    local state,color
    if not hasTarget then
        state,color="",style.palette.muted
    elseif wanted and wanted==active then
        state,color=L("Tracking matches"),style.palette.green
    elseif wanted then
        state,color="> "..HP.SpellName(wanted,L(byType[typeID][2])),style.palette.gold
    elseif typeID then
        state,color=L("No tracking for this target"),style.palette.muted
    else
        state,color="",style.palette.muted
    end
    bar.state:SetText(state)
    bar.state:SetTextColor(color[1],color[2],color[3])
    for _,btn in ipairs(buttons) do
        local on,best=btn.spell==active,btn.spell==wanted
        btn.icon:SetDesaturated(not on and not best)
        btn.icon:SetAlpha((on or best) and 1 or .55)
        local state=best and on and "both" or best and "wanted" or on and "active" or nil
        HP.Skin.State(btn,state,math.abs(math.sin(HP.Now()*4)))
    end
    local pulsing=wanted and wanted~=active
    bar:SetScript("OnUpdate",pulsing and function(self,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        if self.elapsed<=.05 then return end
        self.elapsed=0
        -- only the glow moves, nothing is read again
        for _,btn in ipairs(buttons) do
            if btn.spell==wanted then HP.Skin.State(btn,"wanted",math.abs(math.sin(HP.Now()*4))) end
        end
    end or nil)
end

----------------------------------------------------------------------
-- a short red warning in the middle of the screen when a fight starts
-- with the wrong tracking
----------------------------------------------------------------------

HP.TrackingWarningTimes={1.5,3,5}
-- red by default; blue, yellow and white read well with red-green colour blindness
HP.TrackingWarningColors={
    {"red","Red",{1,.25,.2}}, {"orange","Orange",{1,.6,.15}}, {"yellow","Yellow",{1,.9,.2}},
    {"blue","Blue",{.35,.65,1}}, {"magenta","Magenta",{1,.35,.9}}, {"white","White",{1,1,1}},
}

function HP.WarningColor()
    for _,entry in ipairs(HP.TrackingWarningColors) do
        if entry[1]==HP.db.trackingWarningColor then return entry end
    end
    return HP.TrackingWarningColors[1]
end
local warning
local warned={}

local function newWarning()
    local frame=CreateFrame("Frame","HunterPilotTrackingWarning",UIParent)
    frame:SetSize(520,40)
    frame:SetPoint("CENTER",UIParent,"CENTER",0,120)
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(false)
    frame.text=frame:CreateFontString(nil,"OVERLAY")
    frame.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",22,"OUTLINE")
    frame.text:SetShadowColor(0,0,0,1)
    frame.text:SetShadowOffset(1,-1)
    frame.text:SetPoint("CENTER")
    frame:SetScript("OnUpdate",function(self)
        local left=(self.ends or 0)-HP.Now()
        if left<=0 then self:Hide();return end
        -- blink: fully visible, then fading, four times a second
        self:SetAlpha(.45+.55*math.abs(math.cos(HP.Now()*math.pi*2)))
    end)
    frame:Hide()
    return frame
end

function HP.WarningSeconds()
    local seconds=Number(HP.db.trackingWarningTime) or 3
    return math.max(.5,math.min(10,seconds))
end

-- spell: the tracking to switch to (Track Humanoids for the settings preview)
function HP.ShowTrackingWarning(spell)
    warning=warning or newWarning()
    local entry
    for _,candidate in ipairs(HP.TrackingSpells) do
        if candidate[1]==spell then entry=candidate end
    end
    warning.text:SetText(L("Wrong tracking!").."  >  "..HP.SpellName(spell,entry and L(entry[2]) or ""))
    local color=HP.WarningColor()[3]
    warning.text:SetTextColor(color[1],color[2],color[3])
    warning.spell=spell
    warning.ends=HP.Now()+HP.WarningSeconds()
    warning:SetAlpha(1)
    warning:Show()
end

-- Improved Tracking (Survival, first row) and the two later versions of it:
-- only then does the right tracking add damage, and only then is a wrong
-- one worth a warning.
HP.TrackingTalents={24293,456341,457324}

function HP.HasTrackingTalent()
    local auras=C_UnitAuras
    for _,spell in ipairs(HP.TrackingTalents) do
        if knownSpell(spell) or Call(auras and auras.GetPlayerAuraBySpellID,spell) then return true end
    end
    return false
end

-- the first time you fight a target: is the matching tracking on?
function HP.CheckTrackingWarning()
    if warning and warning:IsShown() and warning.spell and HP.ActiveTracking()==warning.spell then warning:Hide() end
    if not HP.db.trackingWarning or not HP.HasTrackingTalent() then return end
    if Call(UnitAffectingCombat,"player")~=true or Call(UnitCanAttack,"player","target")~=true then return end
    local guid=HP.Text(Call(UnitGUID,"target")) or "target"
    if warned[guid] then return end
    local typeID=HP.TargetCreatureType()
    local wanted=HP.TrackingFor(typeID)
    if not typeID then return end
    warned[guid]=true
    if wanted and wanted~=HP.ActiveTracking() then HP.ShowTrackingWarning(wanted) end
end

function HP.CreateTrackingBar()
    if bar then return end
    local style=HP.Style
    SIZE,GAP=HP.Skin.Metrics()
    GAP=HP.Skin.Gap()+1
    bar=style.surface("Frame",UIParent,"HunterPilotTracking")
    bar:SetSize(150,HEAD+SIZE+PAD)
    bar:SetFrameStrata("MEDIUM")
    HP.Skin.Bar(bar)
    bar:SetScale(scale())
    style.installDock(bar,{detached="trackingDetached",locked="lockTracking",position="trackingPosition",
        point="TOP",anchor=style.hud(),relative="BOTTOM",x=0,y=-4,fallback=-200})

    bar.grip=style.scaleGrip(bar,"trackingScale","trackingPosition")
    bar.target=bar:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    bar.target:SetPoint("TOPLEFT",bar,"TOPLEFT",PAD,-5)
    bar.target:SetJustifyH("LEFT")
    bar.target:SetTextColor(.94,.82,.54)
    bar.state=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    bar.state:SetPoint("TOPRIGHT",bar,"TOPRIGHT",-PAD,-5)
    bar.state:SetPoint("LEFT",bar.target,"RIGHT",6,0)
    bar.state:SetJustifyH("RIGHT")
    bar.state:SetWordWrap(false)
    bar:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(L("Tracking bar"))
        GameTooltip:AddLine(L("Click a symbol to switch tracking, also in combat."),.8,.83,.86,true)
        if self.unlocked then GameTooltip:AddLine(L("Drag to move. Lock it in the settings."),.66,.68,.71,true) end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)

    buttons={}
    for _,entry in ipairs(HP.TrackingSpells) do
        local btn=CreateFrame("Button","HunterPilotTrack"..entry[1],bar,"SecureActionButtonTemplate,BackdropTemplate")
        btn:SetSize(SIZE,SIZE)
        btn:RegisterForClicks("LeftButtonUp")
        btn:SetAttribute("useOnKeyDown",false)
        btn:SetAttribute("type","spell")
        btn:SetAttribute("spell",entry[1])
        btn.spell,btn.gathering=entry[1],entry[4]
        btn.icon=btn:CreateTexture(nil,"ARTWORK")
        btn.icon:SetPoint("TOPLEFT",2,-2)
        btn.icon:SetPoint("BOTTOMRIGHT",-2,2)
        btn.icon:SetTexCoord(.08,.92,.08,.92)
        btn.icon:SetTexture(Call(C_Spell and C_Spell.GetSpellTexture,entry[1]) or 136243)
        HP.Skin.Button(btn,"Tracking bar")
        btn:SetScript("OnEnter",function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            if not pcall(GameTooltip.SetSpellByID,GameTooltip,self.spell) then
                GameTooltip:SetText(HP.SpellName(self.spell,L(entry[2])))
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        btn:Hide()
        buttons[#buttons+1]=btn
    end
    style.crisp(bar)
    bar:Hide()
    layout()

    for _,event in ipairs({"PLAYER_TARGET_CHANGED","UNIT_AURA","MINIMAP_UPDATE_TRACKING","SPELLS_CHANGED",
        "LEARNED_SPELL_IN_SKILL_LINE","CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","UNIT_COMBAT"}) do
        pcall(events.RegisterEvent,events,event)
    end
    events:SetScript("OnEvent",function(_,event,unit)
        if event=="UNIT_COMBAT" then
            if unit=="target" then HP.CheckTrackingWarning() end
            return
        end
        if event=="UNIT_AURA" and unit~="player" then return end
        if event=="PLAYER_REGEN_ENABLED" then warned={} end
        if event=="SPELLS_CHANGED" or event=="LEARNED_SPELL_IN_SKILL_LINE" then HP.InvalidateTracking();return end
        if event~="PLAYER_REGEN_ENABLED" then HP.CheckTrackingWarning() end
        HP.RefreshTrackingBar()
    end)
    HP.RefreshTrackingBar()
end
