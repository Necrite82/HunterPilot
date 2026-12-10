local _, HP = ...
local Call, Number, L = HP.Call, HP.Number, HP.L

-- The pet's action bar: attack, follow, stay, passive / defensive / aggressive
-- and its abilities. Left click uses them, right click turns autocast on or off.
local SLOTS=NUM_PET_ACTION_SLOTS or 10
local EXTRA=6 -- abilities from the pet's spellbook that have no place on the bar
local SIZE,GAP,PAD,SEPARATOR=26,3,5,9
local bar,buttons,extras,layoutPending
local events=CreateFrame("Frame")

local function locked()
    return Call(InCombatLockdown)==true
end

local function enabled()
    return HP.db.petBar and (HP.db.petBarDetached or HP.db.hud)
end

local function scale()
    local value=Number(HP.db.petBarScale) or 1
    return math.max(.6,math.min(2,value))
end

-- docked, the hunter alerts sit on top of the pet bar instead of the HUD
function HP.PetBarDockAnchor()
    if bar and HP.db.petBar and not HP.db.petBarDetached and HP.db.hud and bar:IsShown() then return bar end
end

local function autocastMacro(name)
    return "/petautocasttoggle "..name
end

-- active pet spells the ten slots don't hold (the bar only has ten places)
function HP.PetExtraSpells()
    local book=C_SpellBook
    local count=Number(Call(book and book.HasPetSpells))
    if not count or count<=0 then return {} end
    local onBar={}
    for slot=1,SLOTS do
        local name,_,_,_,_,_,spell=Call(GetPetActionInfo,slot)
        if HP.Text(name) then onBar[name]=true end
        if Number(spell) then onBar[spell]=true end
    end
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1
    local types=Enum and Enum.SpellBookItemType
    local spellType,petAction=types and types.Spell or 1,types and types.PetAction or 3
    local list,seen={},{}
    for index=1,count do
        local info=Call(book.GetSpellBookItemInfo,index,bank)
        -- Pet abilities (Cower, Dash) may be listed as pet actions, like
        -- Attack and Follow. Those have no spell of their own name, the
        -- abilities do.
        local kind=type(info)=="table" and info.itemType
        local spell=type(info)=="table" and (Number(info.spellID) or kind==petAction and Number(info.actionID))
        local name=type(info)=="table" and HP.Text(info.name)
        local real=spell and name and (kind==spellType or HP.SpellName(spell)==name)
        local passive=type(info)=="table" and info.isPassive==true or spell and Call(C_Spell and C_Spell.IsSpellPassive,spell)==true
        if real and (kind==spellType or kind==petAction) and not passive then
            if not onBar[spell] and not onBar[name] and not seen[name] then
                seen[name]=true
                list[#list+1]={spell=spell,name=name,icon=info.iconID}
                if #list>=EXTRA then break end
            end
        end
    end
    return list
end

-- Moving, scaling, showing and the right-click macros: out of combat only,
-- the buttons are secure.
local function layout()
    if locked() then layoutPending=true;return end
    layoutPending=false
    if bar:GetScale()~=scale() then bar:SetScale(scale()) end
    local unlocked=HP.Style.layoutDock(bar)
    bar.grip:SetShown(unlocked)
    local visibility=not enabled() and "hide" or unlocked and "show" or "[@pet,exists,nodead] show; hide"
    if bar.visibility~=visibility then
        bar.visibility=visibility
        if RegisterStateDriver then RegisterStateDriver(bar,"visibility",visibility) end
        if visibility=="hide" then bar:Hide() elseif visibility=="show" then bar:Show() end
    end
    for _,btn in ipairs(buttons) do
        local name,_,isToken,_,allowed=Call(GetPetActionInfo,btn.slot)
        local macro=allowed and not isToken and HP.Text(name) and autocastMacro(name) or nil
        if btn:GetAttribute("macrotext2")~=macro then
            btn:SetAttribute("type2",macro and "macro" or nil)
            btn:SetAttribute("macrotext2",macro)
        end
    end
    local list=HP.PetExtraSpells()
    local x=PAD+SLOTS*SIZE+(SLOTS-1)*GAP+SEPARATOR
    for index,btn in ipairs(extras) do
        local entry=list[index]
        btn.entry=entry
        btn:SetAttribute("type1",entry and "spell" or nil)
        btn:SetAttribute("spell1",entry and entry.name or nil)
        local allowed=entry and Call(C_Spell and C_Spell.GetSpellAutoCast,entry.spell)
        local macro=allowed==true and autocastMacro(entry.name) or nil
        btn:SetAttribute("type2",macro and "macro" or nil)
        btn:SetAttribute("macrotext2",macro)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT",bar,"TOPLEFT",x+(index-1)*(SIZE+GAP),-PAD)
        btn:SetShown(entry~=nil)
    end
    local width=PAD*2+SLOTS*SIZE+(SLOTS-1)*GAP
    if #list>0 then width=width+SEPARATOR+#list*SIZE+(#list-1)*GAP end
    bar:SetWidth(width)
end

local function tint(btn,color,alpha)
    btn:SetBackdropBorderColor(color[1],color[2],color[3],alpha or 1)
end

local function updateExtra(btn)
    local entry=btn.entry
    if not entry then return end
    local palette=HP.Style.palette
    btn.icon:SetTexture(entry.icon)
    btn.name=entry.name
    local allowed,autocast=Call(C_Spell and C_Spell.GetSpellAutoCast,entry.spell)
    local usable=Call(C_Spell and C_Spell.IsSpellUsable,entry.spell)
    btn.icon:SetDesaturated(usable==false)
    btn.icon:SetAlpha(usable==false and .5 or 1)
    if autocast then tint(btn,palette.green) elseif allowed then tint(btn,palette.green,.35) else tint(btn,palette.border) end
    btn.autocast:SetShown(autocast==true)
    local ok,info=pcall(C_Spell.GetSpellCooldown,entry.spell)
    if not ok or type(info)~="table"
        or not pcall(btn.cooldown.SetCooldown,btn.cooldown,info.startTime or 0,info.duration or 0) then
        btn.cooldown:Hide()
    end
end

local function updateButton(btn)
    local palette=HP.Style.palette
    local name,texture,isToken,isActive,allowed,autocast=Call(GetPetActionInfo,btn.slot)
    if isToken and type(texture)=="string" then texture=_G[texture] or texture end
    btn.icon:SetTexture(texture)
    btn.icon:SetShown(texture~=nil)
    btn.name=name
    local usable=Call(GetPetActionSlotUsable,btn.slot)
    btn.icon:SetDesaturated(texture~=nil and usable==false)
    btn.icon:SetAlpha(usable==false and .5 or 1)
    if isActive then
        tint(btn,palette.gold)
    elseif autocast then
        tint(btn,palette.green)
    elseif allowed then
        tint(btn,palette.green,.35)
    else
        tint(btn,palette.border)
    end
    btn.autocast:SetShown(autocast==true)
    local ok,start,duration=pcall(GetPetActionCooldown,btn.slot)
    if not ok or not pcall(btn.cooldown.SetCooldown,btn.cooldown,start or 0,duration or 0) then
        btn.cooldown:Hide()
    end
end

function HP.InvalidatePetBar()
    layoutPending=true
    HP.RefreshPetBar()
end

function HP.RefreshPetBar()
    if not bar then return end
    if not locked() and (layoutPending or bar.enabledFor~=(enabled() and true or false)
        or bar.detached~=HP.db.petBarDetached or bar.unlocked~=(HP.db.petBarDetached and not HP.db.lockPetBar)) then
        bar.enabledFor=enabled() and true or false
        layout()
    end
    for _,btn in ipairs(buttons) do updateButton(btn) end
    for _,btn in ipairs(extras) do updateExtra(btn) end
end

function HP.CreatePetBar()
    if bar then return end
    local style=HP.Style
    bar=style.surface("Frame",UIParent,"HunterPilotPetBar")
    bar:SetSize(PAD*2+SLOTS*SIZE+(SLOTS-1)*GAP,SIZE+PAD*2)
    bar:SetFrameStrata("MEDIUM")
    bar:SetBackdropColor(.075,.085,.105,.92)
    bar:SetScale(scale())
    style.installDock(bar,{detached="petBarDetached",locked="lockPetBar",position="petBarPosition",
        point="BOTTOM",anchor=style.hud(),relative="TOP",x=0,y=4,fallback=-60})
    bar.grip=style.scaleGrip(bar,"petBarScale","petBarPosition")
    bar:SetScript("OnEnter",function(self)
        if not self.unlocked or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(L("Pet bar"))
        GameTooltip:AddLine(L("Drag to move. Lock it in the settings."),.66,.68,.71,true)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)

    buttons,extras={},{}
    local function newButton(name)
        local btn=CreateFrame("Button",name,bar,"SecureActionButtonTemplate,BackdropTemplate")
        btn:SetSize(SIZE,SIZE)
        btn:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
        btn:SetBackdropColor(0,0,0,.45)
        btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
        btn:SetAttribute("useOnKeyDown",false)
        btn.icon=btn:CreateTexture(nil,"ARTWORK")
        btn.icon:SetPoint("TOPLEFT",2,-2)
        btn.icon:SetPoint("BOTTOMRIGHT",-2,2)
        btn.icon:SetTexCoord(.08,.92,.08,.92)
        btn.cooldown=CreateFrame("Cooldown",nil,btn,"CooldownFrameTemplate")
        btn.cooldown:SetAllPoints(btn.icon)
        -- a small green corner: autocast is on
        btn.autocast=btn:CreateTexture(nil,"OVERLAY")
        btn.autocast:SetSize(7,7)
        btn.autocast:SetPoint("BOTTOMRIGHT",-2,2)
        btn.autocast:SetColorTexture(.55,.85,.67,1)
        btn.autocast:Hide()
        btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
        btn:SetScript("OnEnter",function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            local shown
            if self.slot then
                shown=pcall(GameTooltip.SetPetAction,GameTooltip,self.slot)
            elseif self.entry then
                shown=pcall(GameTooltip.SetSpellByID,GameTooltip,self.entry.spell)
            end
            if not shown then GameTooltip:SetText(self.name or "") end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        return btn
    end
    for slot=1,SLOTS do
        local btn=newButton("HunterPilotPetBarButton"..slot)
        btn:SetPoint("TOPLEFT",bar,"TOPLEFT",PAD+(slot-1)*(SIZE+GAP),-PAD)
        btn:SetAttribute("type1","pet")
        btn:SetAttribute("action",slot)
        btn.slot=slot
        buttons[slot]=btn
    end
    for index=1,EXTRA do
        local btn=newButton("HunterPilotPetBarExtra"..index)
        btn:Hide()
        extras[index]=btn
    end
    bar:Hide()
    layout()

    for _,event in ipairs({"PET_BAR_UPDATE","PET_BAR_UPDATE_COOLDOWN","PET_BAR_UPDATE_USABLE","UNIT_PET","PET_UI_UPDATE",
        "PLAYER_CONTROL_LOST","PLAYER_CONTROL_GAINED","UNIT_FLAGS","PLAYER_REGEN_ENABLED","SPELLS_CHANGED","SPELL_UPDATE_COOLDOWN"}) do
        pcall(events.RegisterEvent,events,event)
    end
    events:SetScript("OnEvent",function(_,event,unit)
        if event=="UNIT_FLAGS" and unit~="pet" then return end
        if event=="UNIT_PET" and unit~="player" then return end
        if event=="PET_BAR_UPDATE" or event=="UNIT_PET" or event=="SPELLS_CHANGED" or event=="PET_UI_UPDATE" then
            HP.InvalidatePetBar()
            return
        end
        HP.RefreshPetBar()
    end)
    HP.RefreshPetBar()
end
