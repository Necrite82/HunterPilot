local _, HP = ...
local Call, Number, L = HP.Call, HP.Number, HP.L

-- Big warnings in the middle of the screen, with a sound: your pet dies or is
-- about to, it is unhappy, the ammo runs out. One line each with a large icon.
-- What is missing in a fight stays up until it is back.
local HEIGHT, ICON, WIDTH = 58, 50, 420
local SHORT, LONG = 5, 8
local ORDER = { "pet", "petHealth", "ammo", "mood", "food", "career" }
local COLORS = { gone = { 1, .25, .2 }, low = { 1, .65, .15 }, good = { .55, .9, .6 } }
local LOW_HEALTH, OK_HEALTH = .25, .4
local LOW_FOOD = 10
local FEED_PET, REVIVE_PET, CALL_PET, MEND_PET = 6991, 982, 883, 136

local holder
local rows, active, lastSound = {}, {}, {}
local previewUntil

function HP.AlertSound(key, bad)
    local now = HP.Now()
    if not HP.db.soundAlerts or lastSound[key] and now - lastSound[key] < 5 then return end
    lastSound[key] = now
    local kit = SOUNDKIT or {}
    pcall(PlaySound, bad and (kit.RAID_WARNING or 8959) or kit.ALARM_CLOCK_WARNING_3 or 12889, "Master")
end

local function newRow(key)
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local row = CreateFrame("Frame", "HunterPilotNotice_" .. key, holder)
    row:SetSize(WIDTH, HEIGHT)
    row.back = row:CreateTexture(nil, "BACKGROUND")
    row.back:SetAllPoints()
    row.back:SetColorTexture(.03, .04, .06, .72)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(4)
    row.badge = CreateFrame("Frame", nil, row)
    row.badge:SetSize(ICON, ICON)
    row.badge:SetPoint("CENTER", row, "LEFT", 8 + ICON / 2, 0)
    row.glow = row.badge:CreateTexture(nil, "BACKGROUND")
    row.glow:SetPoint("TOPLEFT", -3, 3)
    row.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    row.icon = row.badge:CreateTexture(nil, "ARTWORK")
    row.icon:SetAllPoints()
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.title = row:CreateFontString(nil, "OVERLAY")
    row.title:SetFont(font, 22, "OUTLINE")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 20, -8)
    row.title:SetPoint("RIGHT", -10, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.sub = row:CreateFontString(nil, "OVERLAY")
    row.sub:SetFont(font, 13, "OUTLINE")
    row.sub:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
    row.sub:SetJustifyH("LEFT")
    row:Hide()
    return row
end

local function fitTitle(row, text)
    local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    row.title:SetFont(font, 22, "OUTLINE")
    row.title:SetText(text)
    -- a long text gets smaller rather than losing its end
    local wide = Number(Call(row.title.GetUnboundedStringWidth or row.title.GetStringWidth, row.title))
    local room = WIDTH - ICON - 32
    if wide and wide > room then row.title:SetFont(font, math.max(13, math.floor(22 * room / wide)), "OUTLINE") end
end

local function layout()
    local index = 0
    for _, key in ipairs(ORDER) do
        local row, notice = rows[key], active[key]
        if notice then
            row = row or newRow(key)
            rows[key] = row
            row:ClearAllPoints()
            row:SetPoint("TOP", holder, "TOP", 0, -index * (HEIGHT + 5))
            local color = COLORS[notice.level]
            row.edge:SetColorTexture(color[1], color[2], color[3], 1)
            row.glow:SetColorTexture(color[1], color[2], color[3], 1)
            row.title:SetTextColor(color[1], color[2], color[3])
            row.icon:SetTexture(notice.icon or 134400)
            fitTitle(row, notice.title)
            row.sub:SetText(notice.sub or "")
            row:Show()
            index = index + 1
        elseif row then
            row:Hide()
        end
    end
    holder:SetShown(index > 0)
end

-- notice: level ("gone", "low" or "good"), icon, title, sub, keep (stays until cleared)
function HP.Notice(key, notice)
    if not holder then return end
    local now = HP.Now()
    notice.born = now
    notice.ends = not notice.keep and now + (notice.level == "gone" and LONG or SHORT) or nil
    active[key] = notice
    layout()
end

function HP.ClearNotice(key)
    if not active[key] then return end
    active[key] = nil
    layout()
end

function HP.ActiveNotice(key)
    return active[key]
end

local function animate()
    local now, ended = HP.Now(), false
    for key, notice in pairs(active) do
        if notice.ends and now >= notice.ends then
            active[key] = nil
            ended = true
        else
            local row, age = rows[key], now - notice.born
            -- the icon jumps in, then its frame keeps pulsing
            row.badge:SetScale(age < .25 and 1 + .7 * (1 - age / .25) or 1)
            row.glow:SetAlpha(.55 + .45 * math.cos(age * 7))
            row:SetAlpha(notice.ends and math.min(1, math.max(0, (notice.ends - now) / .5)) or 1)
        end
    end
    if previewUntil and now >= previewUntil then
        previewUntil = nil
        holder:EnableMouse(false)
    end
    if ended then layout() end
end

function HP.PlaceNotice()
    if not holder then return end
    holder:SetScale(HP.db.noticeScale or 1)
    HP.Style.position(holder, "noticePosition", "CENTER", 0, 230)
end

-- examples from the settings page; while they are up the warnings can be dragged
function HP.PreviewNotices()
    HP.Notice("pet", { level = "gone", icon = HP.SpellIcon(REVIVE_PET), title = L("Your pet is dead!"), sub = L("Drag me to where you want the warnings.") })
    HP.Notice("ammo", { level = "low", icon = 132382, title = string.format(L("Only %d shots left"), 100), sub = L("Buy ammo at the next vendor") })
    active.ammo.ends = active.pet.ends
    previewUntil = active.pet.ends
    holder:EnableMouse(true)
end

----------------------------------------------------------------------
-- what to warn about
----------------------------------------------------------------------

local seen = {} -- last level of every warning: "ok", "low", "gone"
local ammoSeen
local missingSince
local elapsed = 0

-- A warning goes off when things get worse, and again when a fight starts
-- with something missing.
local function step(key, level, make)
    local before, combat = seen[key], HP.InCombat()
    local started = combat and not seen.combat
    seen[key] = level
    if level == "ok" then
        if before ~= "ok" and not previewUntil then HP.ClearNotice(key) end
        return
    end
    local shown = active[key]
    if not combat and shown and shown.keep then shown.keep, shown.ends = nil, HP.Now() + 2 end
    local worse = before and before ~= level and not (before == "gone" and level == "low")
    if not worse and not (started and level == "gone") then return end
    local notice = make()
    notice.level, notice.keep = level, combat and level == "gone"
    if HP.db.bigWarnings then HP.Notice(key, notice) end
    HP.AlertSound(key, level == "gone")
end

local function drop(...)
    for index = 1, select("#", ...) do
        local key = select(index, ...)
        seen[key] = nil
        if not previewUntil then HP.ClearNotice(key) end
    end
end

local function watchPet()
    if not HP.db.warnPet then drop("pet", "petHealth") return end
    -- "dead", "missing" or nothing; dismissing the pet outside a fight is your own choice
    local gone = HP.PetAvailability()
    if gone == "missing" and not HP.InCombat() then gone = nil end
    -- after dismounting the pet needs a moment to come back
    if gone == "missing" then
        missingSince = missingSince or HP.Now()
        if HP.Now() - missingSince < 1.5 then return end
    else missingSince = nil end
    step("pet", gone and "gone" or "ok", function()
        if gone == "dead" then return { icon = HP.SpellIcon(REVIVE_PET), title = L("Your pet is dead!"), sub = HP.SpellName(REVIVE_PET, "Revive Pet") } end
        return { icon = HP.SpellIcon(CALL_PET), title = L("You fight without your pet!"), sub = HP.SpellName(CALL_PET, "Call Pet") }
    end)
    if gone or Call(UnitExists, "pet") ~= true then drop("petHealth") return end
    -- the client may keep these numbers to itself in a fight: then there is nothing to say
    local health, full = Number(Call(UnitHealth, "pet")), Number(Call(UnitHealthMax, "pet"))
    if not health or not full or full <= 0 then return end
    local share = health / full
    local level = share < LOW_HEALTH and "low" or (share >= OK_HEALTH or seen.petHealth ~= "low") and "ok" or "low"
    if not HP.InCombat() then level = "ok" end
    step("petHealth", level, function()
        return { icon = HP.SpellIcon(MEND_PET), title = L("Your pet is almost dead!"), sub = HP.SpellName(MEND_PET, "Mend Pet") }
    end)
end

local function watchMood()
    local pet = HP.pet
    if not HP.db.warnMood or not pet or pet.dead or not pet.mood then drop("mood") return end
    step("mood", pet.mood == 1 and "low" or "ok", function()
        return { icon = HP.SpellIcon(FEED_PET), title = L("Your pet is unhappy"), sub = L("It deals less damage. Feed it after the fight.") }
    end)
end

-- called when the bags change
function HP.WatchAmmo()
    if HP.leaving then return end -- at a loading screen the bags read empty
    local kind, item, count, weapon, pending = HP.AmmoStock()
    if not kind or pending then ammoSeen = nil return end
    count = item and count or 0
    if ammoSeen and ammoSeen.weapon == weapon and count < ammoSeen.count and HP.db.warnAmmo then
        local at = HP.db.ammoWarnAt
        -- at your own mark, at half of it, at a quarter, and when the last one is gone
        for _, mark in ipairs({ 0, math.floor(at / 4), math.floor(at / 2), at }) do
            if count <= mark and ammoSeen.count > mark then
                if HP.db.bigWarnings then
                    HP.Notice("ammo", {
                        level = count == 0 and "gone" or "low", icon = item and Call(C_Item and C_Item.GetItemIconByID, item) or 132382,
                        title = count == 0 and L("Out of ammo!") or string.format(L("Only %d shots left"), count), sub = L("Buy ammo at the next vendor"),
                    })
                end
                HP.AlertSound("ammo", count == 0)
                break
            end
        end
    elseif active.ammo and not previewUntil and count > HP.db.ammoWarnAt then
        HP.ClearNotice("ammo")
    end
    ammoSeen = { weapon = weapon, count = count }
end

----------------------------------------------------------------------
-- at the vendor: food for your pet
----------------------------------------------------------------------

local function offered(index)
    local id = Number(Call(GetMerchantItemID, index))
    if id then return id end
    local link = HP.Text(Call(GetMerchantItemLink, index))
    return link and tonumber(link:match("item:(%d+)"))
end

-- the best food for your pet this vendor sells: the highest item level it eats
local function vendorFood()
    local best, bestLevel
    local petLevel = Number(Call(UnitLevel, "pet")) or 1
    for index = 1, Number(Call(GetMerchantNumItems)) or 0 do
        local id = offered(index)
        if id and HP.CanFeedItem(id) then
            local _, _, _, level = Call(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
            level = Number(level) or 0
            -- food far below its level is turned away
            if level >= petLevel - 30 and level <= petLevel + 10 and (not best or level > bestLevel) then best, bestLevel = id, level end
        end
    end
    return best
end

function HP.CheckFoodVendor()
    if not HP.db.vendorReminder or HP.InCombat() or Call(UnitExists, "pet") ~= true then return end
    local have = 0
    for _, food in ipairs(HP.PetFoods()) do
        if not food.low then have = have + (Number(Call(C_Item and C_Item.GetItemCount, food.id)) or 0) end
    end
    local id = have < LOW_FOOD and vendorFood()
    if not id then return end
    local name = HP.ItemName(id, "")
    local title = have == 0 and L("No food for your pet") or string.format(L("Only %d food for your pet"), have)
    HP.Print(title .. ". " .. string.format(L("This vendor sells %s."), name))
    if HP.db.bigWarnings then
        HP.Notice("food", { level = "low", icon = Call(C_Item and C_Item.GetItemIconByID, id), title = title, sub = string.format(L("This vendor sells %s."), name) })
    end
end

function HP.WatchWarnings()
    if Call(UnitIsDeadOrGhost, "player") == true or Call(UnitOnTaxi, "player") == true then
        drop("pet", "petHealth", "mood")
    else
        watchPet()
        watchMood()
    end
    seen.combat = HP.InCombat()
end

function HP.CreateNotices()
    if holder then return end
    holder = CreateFrame("Frame", "HunterPilotNotices", UIParent)
    holder:SetSize(WIDTH, HEIGHT)
    holder:SetFrameStrata("HIGH")
    HP.Style.draggable(holder, "noticePosition")
    holder:EnableMouse(false)
    holder:SetScript("OnUpdate", animate)
    holder:Hide()
    HP.PlaceNotice()
    HP.WatchAmmo()
    CreateFrame("Frame", "HunterPilotWatch", UIParent):SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .25 then return end
        elapsed = 0
        HP.WatchWarnings()
    end)
end
