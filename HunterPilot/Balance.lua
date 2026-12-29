local _, HP = ...
local Call, Number, L = HP.Call, HP.Number, HP.L

-- The fight report: what your shots, your pet and your hawks did, what it cost
-- in mana and ammo. The damage comes from the game's own damage meter, which
-- addons may read once the fight is over. Casts and mana are counted here.
local LONG_FIGHT = 20
local ROWS = 5
local HAWK = 1312637

local card, fight, last
local billed           -- the newest meter session that is already in a report
local bill = {}        -- casts and mana of this fight by spell
local recent = {}      -- casts just before a fight: the shot that pulled belongs to it

local function career()
    if type(HP.db.career) ~= "table" then
        HP.db.career = { fights = 0, seconds = 0, shots = 0, damage = 0, pet = 0, spells = {}, reached = {} }
    end
    return HP.db.career
end
HP.Career = career

-- ranks and the damage part of a trap or Volley have numbers of their own: the name brings them together
local function spellKey(spell)
    return HP.SpellName(spell) or tostring(spell)
end

local function manaCost(spell)
    local costs = Call(C_Spell and C_Spell.GetSpellPowerCost, spell)
    for _, cost in pairs(type(costs) == "table" and costs or {}) do
        if type(cost) == "table" and (Number(cost.type) or 0) == 0 then return Number(cost.cost) or 0 end
    end
    return 0
end

local function book(cast)
    local key = spellKey(cast.spell)
    local line = bill[key] or { spell = cast.spell, casts = 0, mana = 0 }
    bill[key] = line
    line.casts, line.mana = line.casts + 1, line.mana + cast.mana
end

function HP.BillCast(spell)
    spell = Number(spell)
    if not spell then return end
    local cast = { spell = spell, mana = manaCost(spell), time = HP.Now() }
    if fight then book(cast) return end
    while recent[1] and cast.time - recent[1].time > 4 do table.remove(recent, 1) end
    recent[#recent + 1] = cast
end

----------------------------------------------------------------------
-- the game's damage meter
----------------------------------------------------------------------

local function sessions()
    local list = Call(C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions)
    return type(list) == "table" and list or {}
end

local function newestSession()
    local newest = 0
    for _, session in ipairs(sessions()) do newest = math.max(newest, Number(session.sessionID) or 0) end
    return newest
end

local function isHawk(name)
    return name == HP.SpellName(HAWK) or name == "Hawk" or name == "Falke" or name == "Halcón"
end

-- damage since the last report: { key = { spell, damage, pet } }, the pet's
-- attacks in one line under its name
local function readMeter(from)
    local lines, found = {}, false
    local kind = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone
    local me = HP.Text(Call(UnitGUID, "player"))
    if not kind or not me then return lines, found end
    for _, session in ipairs(sessions()) do
        local id = Number(session.sessionID)
        local mine = id and id > from and Call(C_DamageMeter.GetCombatSessionSourceFromID, id, kind, me)
        local spells = type(mine) == "table" and HP.Read(mine.combatSpells)
        for _, spell in ipairs(type(spells) == "table" and spells or {}) do
            local amount, spellID, creature = Number(spell.totalAmount), Number(spell.spellID), HP.Text(spell.creatureName)
            if amount and amount > 0 then
                found = true
                local key = creature and (isHawk(creature) and HP.SpellName(HAWK, creature) or creature) or spellID and spellKey(spellID)
                if key then
                    local line = lines[key] or { spell = creature and (isHawk(creature) and HAWK or nil) or spellID, damage = 0,
                        pet = creature ~= nil and not isHawk(creature) }
                    line.damage = line.damage + amount
                    lines[key] = line
                end
            end
        end
    end
    return lines, found
end

----------------------------------------------------------------------
-- milestones over your hunter's whole life
----------------------------------------------------------------------

local STEPS = {
    { key = "fights", text = "%s fights", at = { 100, 500, 1000, 5000, 10000 } },
    { key = "shots", text = "%s shots fired", at = { 500, 2000, 10000, 50000, 100000 } },
    { key = "damage", text = "%s damage", at = { 10000, 100000, 500000, 1000000, 5000000 } },
    { key = "pet", text = "%s damage by your pets", at = { 5000, 50000, 250000, 1000000 } },
}

-- per milestone line: reached step, next step, where you are
function HP.Milestones()
    local own, list = career(), {}
    for _, step in ipairs(STEPS) do
        local line = { key = step.key, text = step.text, now = own[step.key] or 0 }
        for _, value in ipairs(step.at) do
            if line.now >= value then line.reached = value elseif not line.next then line.next = value end
        end
        list[#list + 1] = line
    end
    return list
end

local function checkMilestones()
    local reached = career().reached
    for _, line in ipairs(HP.Milestones()) do
        if line.reached and (reached[line.key] or 0) < line.reached then
            reached[line.key] = line.reached
            local text = string.format(L(line.text), HP.Big(line.reached))
            HP.Print(L("Milestone") .. ": " .. text)
            if HP.db.bigWarnings and HP.db.milestones and HP.Notice then
                HP.Notice("career", { level = "good", icon = HP.SpellIcon(75), title = L("Milestone") .. "!", sub = text })
            end
        end
    end
end

----------------------------------------------------------------------
-- one fight
----------------------------------------------------------------------

local function ammoCount()
    local _, item, count, weapon, pending = HP.AmmoStock()
    return item, count, weapon, pending
end

local function later(run)
    if C_Timer and C_Timer.After then C_Timer.After(1, run) else run() end
end

function HP.BalanceStart()
    if fight then return end
    fight = { start = HP.Now(), before = 0, shots = 0 }
    fight.ammo, fight.count, fight.weapon = ammoCount()
    bill = {}
    for _, cast in ipairs(recent) do
        if fight.start - cast.time <= 4 then book(cast) end
    end
    recent = {}
end

local function settle(done, damage)
    local lines, sum, pet, mana = {}, 0, 0, 0
    local own = career()
    for key, hit in pairs(damage) do
        local cast = done.bill[key]
        lines[#lines + 1] = { name = key, spell = cast and cast.spell or hit.spell, pet = hit.pet, damage = hit.damage,
            casts = cast and cast.casts or 0, mana = cast and cast.mana or 0 }
        sum = sum + hit.damage
        if hit.pet then pet = pet + hit.damage end
        if not hit.pet then
            local total = own.spells[key] or { casts = 0, mana = 0, damage = 0 }
            own.spells[key] = total
            total.spell, total.damage = lines[#lines].spell, total.damage + hit.damage
            total.casts, total.mana = total.casts + lines[#lines].casts, total.mana + lines[#lines].mana
        end
    end
    for _, cast in pairs(done.bill) do mana = mana + cast.mana end
    table.sort(lines, function(a, b)
        if a.damage ~= b.damage then return a.damage > b.damage end
        return a.name < b.name
    end)
    own.fights, own.seconds, own.shots = own.fights + 1, own.seconds + done.duration, own.shots + done.shots
    own.damage, own.pet = own.damage + sum, own.pet + pet
    last = { duration = done.duration, lines = lines, damage = sum, pet = pet, mana = mana, shots = done.shots }
    checkMilestones()
    return last
end

function HP.BalanceEnd()
    if not fight then return end
    local done = { duration = HP.Now() - fight.start + fight.before, bill = {}, shots = fight.shots }
    local ammo, count, weapon, pending = ammoCount()
    -- The last arrow may take the stack with it, a refill in between tells nothing. After a change
    -- of weapon or at a loading screen the ammo only seems to be gone.
    local readable = weapon == fight.weapon and not pending and not HP.leaving
    if fight.count and readable and (ammo == fight.ammo or not ammo) then done.shots = done.shots + math.max(0, fight.count - (count or 0)) end
    for key, line in pairs(bill) do done.bill[key] = line end
    fight = nil
    -- The meter opens a session a moment before the game reports the fight, so
    -- what counts is which sessions were not in a report yet. Its numbers may
    -- take a few seconds to show.
    local tries = 0
    local function ask()
        tries = tries + 1
        if fight then
            -- pulled the next one already: both fights make one report
            fight.before, fight.shots = fight.before + done.duration, fight.shots + done.shots
            for key, line in pairs(done.bill) do
                local now = bill[key] or { spell = line.spell, casts = 0, mana = 0 }
                bill[key] = now
                now.casts, now.mana = now.casts + line.casts, now.mana + line.mana
            end
            return
        end
        local newest = newestSession()
        if newest < (billed or 0) then billed = 0 end -- the meter was reset
        local damage, found = readMeter(billed or 0)
        if not found and tries < 8 and C_DamageMeter then later(ask) return end
        billed = newest
        if not found then return end
        local report = settle(done, damage)
        local mode = HP.db.balanceCard
        if mode == "all" or mode == "long" and report.duration >= LONG_FIGHT then HP.ShowBalance(report) end
        HP.Render()
    end
    later(ask)
end

function HP.LastBalance()
    return last
end

function HP.Span(seconds)
    if seconds >= 3600 then return string.format("%d h %d min", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)) end
    if seconds >= 60 then return string.format("%d min", math.floor(seconds / 60 + .5)) end
    return string.format("%d s", math.floor(seconds + .5))
end

local function share(part, whole)
    return whole > 0 and string.format("%d %%", math.floor(100 * part / whole + .5)) or "–"
end
HP.Share = share

function HP.BalanceIcon(line)
    return line.pet and HP.SpellIcon(883) or line.spell and HP.SpellIcon(line.spell) or 134400
end

function HP.BalanceDetail(line)
    local parts = { string.format(L("%s damage"), HP.Big(line.damage)) }
    if line.casts > 0 then parts[#parts + 1] = string.format(L("%s casts"), HP.Big(line.casts)) end
    if line.mana > 0 then
        parts[#parts + 1] = string.format(L("%s mana"), HP.Big(line.mana))
        local value = string.format("%.1f", line.damage / line.mana)
        parts[#parts + 1] = string.format(L("%s per mana"), HP.DecimalComma() and (value:gsub("%.", ",")) or value)
    end
    return table.concat(parts, " · ")
end

function HP.BalanceFooter(report)
    local parts = { string.format(L("%s damage per second"), HP.Big(report.damage / math.max(1, report.duration))) }
    if report.pet > 0 then parts[#parts + 1] = string.format(L("Pet: %s"), share(report.pet, report.damage)) end
    if report.shots > 0 then parts[#parts + 1] = string.format(L("%s ammo used"), HP.Big(report.shots)) end
    if report.mana > 0 then parts[#parts + 1] = string.format(L("%s mana"), HP.Big(report.mana)) end
    return table.concat(parts, " · ")
end

----------------------------------------------------------------------
-- the card after a fight
----------------------------------------------------------------------

function HP.ShowBalance(report)
    if not card then return end
    card.title:SetText(L("Fight report") .. " · " .. HP.Span(report.duration))
    local y = 30
    for index = 1, ROWS do
        local row, line = card.rows[index], report.lines[index]
        row:SetShown(line ~= nil)
        if line then
            row.icon:SetTexture(HP.BalanceIcon(line))
            row.name:SetText(line.name)
            row.detail:SetText(HP.BalanceDetail(line))
            row.value:SetText(share(line.damage, report.damage))
            y = y + 34
        end
    end
    card.footer:SetText(HP.BalanceFooter(report))
    card.footer:ClearAllPoints()
    card.footer:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -(y + 2))
    card:SetHeight(y + 14 + (card.footer:GetStringHeight() or 14))
    card.ends = HP.Now() + 12
    card:SetAlpha(1)
    card:Show()
end

-- an example for the settings page
function HP.PreviewBalance()
    HP.ShowBalance(last or {
        duration = 48, damage = 5230, pet = 1980, mana = 410, shots = 31, lines = {
            { name = HP.SpellName(75, "Auto Shot"), spell = 75, damage = 2100, casts = 19, mana = 0 },
            { name = HP.pet and HP.pet.name or L("Pet"), pet = true, damage = 1980, casts = 0, mana = 0 },
            { name = HP.SpellName(1978, "Serpent Sting"), spell = 1978, damage = 1150, casts = 4, mana = 410 },
        },
    })
end

function HP.PlaceBalance()
    if card then HP.Style.position(card, "balancePosition", "RIGHT", -300, 160) end
end

function HP.CreateBalance()
    if card then return end
    card = HP.Style.surface("Button", UIParent, "HunterPilotBalance")
    card:SetSize(330, 100)
    HP.Style.draggable(card, "balancePosition", function() return HP.db.lockPanels end)
    HP.PlaceBalance()
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card:SetScript("OnClick", function(self, mouse)
        self:Hide()
        if mouse ~= "RightButton" then HP.Open("balance") end
    end)
    card:SetScript("OnUpdate", function(self)
        -- stays while the mouse is on it, then fades
        if self:IsMouseOver() then self.ends = math.max(self.ends, HP.Now() + 3) end
        local left = self.ends - HP.Now()
        if left <= 0 then self:Hide() else self:SetAlpha(math.min(1, left)) end
    end)
    local function text(parent, template, width)
        local label = parent:CreateFontString(nil, "OVERLAY", template)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetWidth(width)
        return label
    end
    card.title = text(card, "GameFontNormal", 300)
    card.title:SetPoint("TOPLEFT", 10, -9)
    card.rows = {}
    for index = 1, ROWS do
        local row = CreateFrame("Frame", nil, card)
        row:SetSize(314, 32)
        row:SetPoint("TOPLEFT", 8, -30 - (index - 1) * 34)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(28, 28)
        row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetTexCoord(.08, .92, .08, .92)
        row.name = text(row, "GameFontHighlight", 216)
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, -1)
        row.detail = text(row, "GameFontDisableSmall", 274)
        row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.value = text(row, "GameFontNormal", 50)
        row.value:SetPoint("TOPRIGHT", -2, -2)
        row.value:SetJustifyH("RIGHT")
        card.rows[index] = row
    end
    card.footer = text(card, "GameFontHighlightSmall", 310)
    card.footer:SetWordWrap(true)
    card:Hide()
    -- fights from before HunterPilot was listening are not its business
    billed = newestSession()
    if HP.InCombat() then
        -- a reload in the middle of a fight: its session is already there
        billed = math.max(0, billed - 1)
        HP.BalanceStart()
    end
end
