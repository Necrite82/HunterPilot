-- The window as an instrument: a case with a screen, a key for every area below the glass and the pet's gauges beside it.
-- Same make as the cockpit of DPS-Pilot. Window.lua switches it on and draws the pages on the screen.
local _, HP = ...
local L, fmt = HP.L, string.format

local MEDIA = "Interface\\AddOns\\HunterPilot\\Media\\"
local HEAD, BODY = MEDIA .. "Fonts\\Head.ttf", MEDIA .. "Fonts\\Body.ttf"
-- Barlow has no Cyrillic, Chinese or Korean letters
if ({ ruRU = 1, koKR = 1, zhCN = 1, zhTW = 1 })[GetLocale()] then HEAD, BODY = STANDARD_TEXT_FONT, STANDARD_TEXT_FONT end
local WHITE = "Interface\\Buttons\\WHITE8X8"

local C = {
    case = { .098, .106, .122 }, edge = { .215, .232, .258 }, pit = { .018, .02, .025 }, key = { .165, .178, .2 },
    keyTop = { .235, .252, .28 }, mark = { .66, .7, .74 },
    -- the screen: white reads, cyan can be clicked, green is good, amber needs a look
    glass = { .012, .024, .036 }, line = { .11, .22, .27 }, text = { .91, .95, .97 }, soft = { .58, .66, .71 },
    cyan = { .32, .84, 1 }, green = { .38, .94, .52 }, amber = { 1, .73, .22 }, red = { 1, .38, .32 }, ink = { .01, .05, .07 },
}
local Cockpit = { C = C, WIDTH = 796, HEIGHT = 640, LEFT = 32, TOP = 122, SCREEN = 626 }
HP.Cockpit = Cockpit

local case, side
local SIDE_X = Cockpit.SCREEN + 20

-- Lua only knows the upper case of plain letters
local function upper(text)
    text = tostring(text):upper()
    for small, big in pairs({ ["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü", ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ" }) do
        text = text:gsub(small, big)
    end
    return text
end

-- Text is only sharp on whole pixels of the monitor. With most UI scales a unit is not one pixel, so the sizes and
-- places of the lettering are rounded to the next whole one.
local function perUnit()
    local _, height = HP.Call(GetPhysicalScreenSize)
    local scale = HP.Number(HP.Call(UIParent.GetEffectiveScale, UIParent))
    height = HP.Number(height)
    return height and scale and height > 0 and scale > 0 and height * scale / 768 or 1
end

function Cockpit.Pixel(value, down)
    local unit = perUnit()
    return math.floor(value * unit + (down and .01 or .5)) / unit
end

-- the window itself starts on a whole pixel as well
function Cockpit.Settle(frame)
    local left, top = HP.Number(HP.Call(frame.GetLeft, frame)), HP.Number(HP.Call(frame.GetTop, frame))
    if not left or not top then return end
    local x, y = Cockpit.Pixel(left), Cockpit.Pixel(top)
    if math.abs(x - left) < .01 and math.abs(y - top) < .01 then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function paint(texture, color, alpha) texture:SetVertexColor(color[1], color[2], color[3], alpha or 1) end

local function rect(parent, layer, color, alpha)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(WHITE)
    paint(texture, color, alpha)
    return texture
end

local function image(parent, layer, file, color)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(MEDIA .. file)
    if color then paint(texture, color) end
    return texture
end

local function text(parent, size, color, words, plain)
    local label = parent:CreateFontString(nil, "OVERLAY")
    size = Cockpit.Pixel(size)
    -- a font the game cannot load would leave the text invisible
    if label:SetFont(plain and BODY or HEAD, size, "") == false then label:SetFont(STANDARD_TEXT_FONT, size, "") end
    label:SetTextColor(color[1], color[2], color[3])
    if words then label:SetText(plain and words or upper(words)) end
    return label
end

-- A filled box with round corners: four quarter circles and three bars between them.
local function plate(parent, layer, level, radius, color, left, top, right, bottom)
    local parts = {}
    local function part(file)
        local texture = parent:CreateTexture(nil, layer, nil, level)
        texture:SetTexture(file)
        paint(texture, color)
        parts[#parts + 1] = texture
        return texture
    end
    for _, corner in ipairs({ { "TOPLEFT", 0, 0, left, top }, { "TOPRIGHT", .5, 0, right, top },
        { "BOTTOMLEFT", 0, .5, left, bottom }, { "BOTTOMRIGHT", .5, .5, right, bottom } }) do
        local texture = part(MEDIA .. "dot")
        texture:SetSize(radius, radius)
        texture:SetPoint(corner[1], parent, corner[1], corner[4], corner[5])
        texture:SetTexCoord(corner[2], corner[2] + .5, corner[3], corner[3] + .5)
    end
    local middle, west, east = part(WHITE), part(WHITE), part(WHITE)
    middle:SetPoint("TOPLEFT", parent, "TOPLEFT", left + radius, top)
    middle:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", right - radius, bottom)
    west:SetPoint("TOPLEFT", parent, "TOPLEFT", left, top - radius)
    west:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", left + radius, bottom + radius)
    east:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, top - radius)
    east:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", right - radius, bottom + radius)
    function parts:Tint(tone, alpha)
        for _, texture in ipairs(self) do paint(texture, tone, alpha) end
    end
    return parts
end

-- A key on the case, with a strip of light along its top
local function key(parent, words, width, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, 30)
    plate(btn, "BACKGROUND", -2, 6, C.pit, -2, 2, 2, -3)
    plate(btn, "BACKGROUND", 0, 5, C.key, 0, 0, 0, 0)
    local top = rect(btn, "BORDER", C.keyTop, .55)
    top:SetPoint("TOPLEFT", btn, "TOPLEFT", 4, -2)
    top:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -4, -2)
    top:SetHeight(11)
    btn.words = text(btn, 13, C.mark, words)
    btn.words:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.light = rect(btn, "OVERLAY", C.green)
    btn.light:SetPoint("TOPLEFT", btn, "TOPLEFT", 10, -3)
    btn.light:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -10, -3)
    btn.light:SetHeight(2)
    btn:SetScript("OnMouseDown", function() btn.words:SetPoint("CENTER", btn, "CENTER", 0, -1) end)
    btn:SetScript("OnMouseUp", function() btn.words:SetPoint("CENTER", btn, "CENTER", 0, 0) end)
    local function rest()
        local tone = btn.lit and C.text or C.mark
        btn.words:SetTextColor(tone[1], tone[2], tone[3])
    end
    btn:SetScript("OnEnter", function() btn.words:SetTextColor(C.cyan[1], C.cyan[2], C.cyan[3]) end)
    btn:SetScript("OnLeave", rest)
    btn:SetScript("OnClick", onClick)
    function btn:Lit(on)
        self.lit = on
        self.light:SetShown(on)
        rest()
    end
    btn:Lit(false)
    return btn
end

local function lamp(parent, size)
    local glass = image(parent, "ARTWORK", "dot", C.pit)
    glass:SetSize(size * .5, size * .5)
    local light = image(parent, "OVERLAY", "lamp")
    light:SetSize(size, size)
    light:SetPoint("CENTER", glass, "CENTER", 0, 0)
    return { glass = glass, Put = function(color)
        light:SetShown(color ~= nil)
        if color then paint(light, color) end
    end }
end

-- a word on the case, lit from behind when it applies
local function tile(parent, words, y, tone)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(106, 21)
    box:SetPoint("TOP", parent, "TOP", 0, y)
    plate(box, "BACKGROUND", -2, 4, C.pit, 0, 0, 0, 0)
    local glow = plate(box, "BACKGROUND", 0, 3, tone, 1, -1, -1, 1)
    local label = text(box, 13, C.soft, words)
    label:SetPoint("CENTER", box, "CENTER", 0, 0)
    return function(on)
        glow:Tint(tone, on and .22 or 0)
        local color = on and tone or C.edge
        label:SetTextColor(color[1], color[2], color[3])
    end
end

local function groove(y)
    local dark, light = rect(side, "ARTWORK", C.pit), rect(side, "ARTWORK", C.edge)
    dark:SetPoint("TOPLEFT", side, "TOPLEFT", 12, y)
    dark:SetPoint("TOPRIGHT", side, "TOPRIGHT", -12, y)
    dark:SetHeight(1)
    light:SetPoint("TOPLEFT", side, "TOPLEFT", 12, y - 1)
    light:SetPoint("TOPRIGHT", side, "TOPRIGHT", -12, y - 1)
    light:SetHeight(1)
end

local function caption(words, y)
    local label = text(side, 12, C.mark, words)
    label:SetPoint("TOP", side, "TOP", 0, y)
    return label
end

local MOODS = { { 3, "Happy", C.green }, { 2, "Content", C.amber }, { 1, "Unhappy", C.red } }

-- the gauges: level and experience, happiness, loyalty, training points, the switch for the hunter info
local function gauges()
    side = CreateFrame("Frame", nil, case)
    side:SetPoint("TOPLEFT", case, "TOPLEFT", SIDE_X, -58)
    side:SetSize(Cockpit.WIDTH - SIDE_X, Cockpit.HEIGHT - 70)
    caption(L("Pet"), 0)
    side.stage = text(side, 34, C.text, "")
    side.stage:SetPoint("TOP", side, "TOP", 0, -14)
    side.track = CreateFrame("StatusBar", nil, side)
    side.track:SetSize(106, 8)
    side.track:SetPoint("TOP", side, "TOP", 0, -56)
    side.track:SetStatusBarTexture(WHITE)
    side.track:SetStatusBarColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
    side.track:SetMinMaxValues(0, 1)
    rect(side.track, "BACKGROUND", C.pit):SetAllPoints()
    side.xp = text(side, 12, C.soft, "")
    side.xp:SetPoint("TOP", side, "TOP", 0, -69)
    groove(-92)
    caption(L("Happiness"), -102)
    side.moods = {}
    for index, mood in ipairs(MOODS) do side.moods[index] = tile(side, L(mood[2]), -118 - (index - 1) * 25, mood[3]) end
    groove(-202)
    caption(L("Loyalty"), -212)
    side.loyalty = {}
    for index = 1, 6 do
        local light = lamp(side, 22)
        light.glass:SetPoint("CENTER", side, "TOP", (index - 3.5) * 17, -238)
        side.loyalty[index] = light
    end
    groove(-258)
    caption(L("Training points"), -268)
    side.free = text(side, 26, C.text, "")
    side.free:SetPoint("TOP", side, "TOP", 0, -283)
    groove(-324)
    caption(L("Hunter info"), -334)
    local lever = CreateFrame("Button", nil, side)
    lever:SetSize(44, 44)
    lever:SetPoint("TOP", side, "TOP", 0, -350)
    lever.art = image(lever, "ARTWORK", "lever")
    lever.art:SetAllPoints()
    lever.lamp = lamp(lever, 22)
    lever.lamp.glass:SetPoint("LEFT", lever, "RIGHT", 6, 0)
    lever:SetScript("OnClick", function()
        HP.db.hud = not HP.db.hud
        HP.Render()
    end)
    side.lever = lever
    groove(-406)
end

-- areas: the keys below the glass. open(area), settings(): what the keys do
function Cockpit.Build(frame, areas, icon, open, settings)
    if case then return end
    case = CreateFrame("Frame", nil, frame)
    case:SetAllPoints()
    case:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1)))
    case.cockpitPart = true
    Cockpit.frame = case
    plate(case, "BACKGROUND", -8, 20, C.pit, -2, 2, 2, -2)
    plate(case, "BACKGROUND", -7, 19, C.edge, 0, 0, 0, 0)
    plate(case, "BACKGROUND", -6, 18, C.case, 1, -2, -1, 1)
    for _, corner in ipairs({ { "TOPLEFT", 9, -9 }, { "TOPRIGHT", -9, -9 }, { "BOTTOMLEFT", 9, 9 }, { "BOTTOMRIGHT", -9, 9 } }) do
        local screw = image(case, "BORDER", "screw")
        screw:SetSize(11, 11)
        screw:SetPoint(corner[1], case, corner[1], corner[2], corner[3])
    end
    local logo = case:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(icon)
    logo:SetSize(30, 30)
    logo:SetPoint("TOPLEFT", case, "TOPLEFT", 28, -12)
    text(case, 22, C.text, "HunterPilot"):SetPoint("TOPLEFT", case, "TOPLEFT", 66, -9)
    text(case, 11, C.mark, L("Flight computer")):SetPoint("TOPLEFT", case, "TOPLEFT", 67, -33)

    local off = CreateFrame("Button", nil, case)
    off:SetSize(28, 28)
    off:SetPoint("TOPRIGHT", case, "TOPRIGHT", -26, -13)
    local pit = image(off, "BACKGROUND", "dot", C.pit)
    pit:SetPoint("TOPLEFT", off, "TOPLEFT", -2, 2)
    pit:SetPoint("BOTTOMRIGHT", off, "BOTTOMRIGHT", 2, -2)
    image(off, "BORDER", "dot", C.key):SetAllPoints()
    local sign = image(off, "ARTWORK", "power", C.mark)
    sign:SetPoint("TOPLEFT", off, "TOPLEFT", 6, -6)
    sign:SetPoint("BOTTOMRIGHT", off, "BOTTOMRIGHT", -6, 6)
    off:SetScript("OnEnter", function() paint(sign, C.red) end)
    off:SetScript("OnLeave", function() paint(sign, C.mark) end)
    off:SetScript("OnClick", function() frame:Hide() end)

    -- the screen; its corners are measured from the case, so nothing lies between them and the pages
    local right, bottom = SIDE_X - Cockpit.WIDTH, 70
    plate(case, "BACKGROUND", -5, 9, C.pit, 16, -50, right + 4, bottom - 4)
    plate(case, "BACKGROUND", -4, 6, C.glass, 20, -54, right, bottom)
    local line = rect(case, "ARTWORK", C.line)
    line:SetPoint("TOPLEFT", case, "TOPLEFT", 32, -86)
    line:SetSize(Cockpit.SCREEN - 24, 1)
    -- the streak of light stays behind the lettering
    local shine = image(case, "BORDER", "glass")
    shine:SetPoint("TOPLEFT", case, "TOPLEFT", 20, -54)
    shine:SetPoint("BOTTOMRIGHT", case, "BOTTOMRIGHT", right, bottom)

    case.keys = {}
    local width = Cockpit.SCREEN / #areas
    for index, area in ipairs(areas) do
        local btn = key(case, L(area.label), width - 8, function() open(area.key) end)
        btn:SetPoint("BOTTOMLEFT", case, "BOTTOMLEFT", 24 + (index - 1) * width, 25)
        btn.area = area.key
        case.keys[index] = btn
    end
    case.settings = key(case, L("Settings"), 106, settings)
    case.settings:SetPoint("BOTTOMRIGHT", case, "BOTTOMRIGHT", -22, 25)
    gauges()
end

function Cockpit.Show(on)
    if case then case:SetShown(on) end
end

-- once, over the screen: the window looks new, and this is the way back
function Cockpit.Hint(on, back, stay)
    if not on or not case then
        if case and case.hint then case.hint:Hide() end
        return
    end
    if not case.hint then
        local note = CreateFrame("Frame", nil, case)
        note:SetSize(440, 176)
        note:SetPoint("CENTER", case, "TOPLEFT", 20 + Cockpit.SCREEN / 2, -300)
        note:SetFrameLevel((case:GetFrameLevel() or 1) + 60)
        note:EnableMouse(true)
        plate(note, "BACKGROUND", -3, 12, C.cyan, -1, 1, 1, -1)
        plate(note, "BACKGROUND", -1, 12, C.case, 0, 0, 0, 0)
        local title = text(note, 20, C.text, L("The new cockpit"))
        title:SetPoint("TOP", note, "TOP", 0, -16)
        local words = text(note, 14, C.text, L("Everything is still there, only the look is new.") .. "\n"
            .. L("You want the old window back? Press the key, or later: Settings, Window layout, or /hpilot cockpit."), true)
        words:SetPoint("TOP", note, "TOP", 0, -48)
        words:SetWidth(392)
        words:SetJustifyH("CENTER")
        words:SetSpacing(4)
        key(note, L("Old window"), 170, function() note.back() end):SetPoint("BOTTOMLEFT", note, "BOTTOMLEFT", 34, 20)
        local fine = key(note, L("Keep the cockpit"), 170, function() note.stay() end)
        fine:SetPoint("BOTTOMRIGHT", note, "BOTTOMRIGHT", -34, 20)
        fine:Lit(true)
        case.hint = note
    end
    case.hint.back, case.hint.stay = back, stay
    case.hint:Show()
end

local function number(value) return value and tostring(value) or "–" end

function Cockpit.Update(pet, area, settings)
    if not case then return end
    for _, btn in ipairs(case.keys) do btn:Lit(btn.area == area) end
    case.settings:Lit(settings)
    side.stage:SetText(number(pet and pet.level))
    local xp, goal = pet and pet.xp, pet and pet.goal
    local share = xp and goal and goal > 0 and math.min(1, xp / goal)
    side.track:SetValue(share or 0)
    side.xp:SetText(share and fmt(L("XP %d %%"), math.floor(share * 100)) or "")
    for index, mood in ipairs(MOODS) do side.moods[index](pet ~= nil and pet.mood == mood[1]) end
    for index, light in ipairs(side.loyalty) do light.Put(pet and pet.rank and index <= pet.rank and C.green or nil) end
    side.free:SetText(pet and pet.debt and "-" .. pet.debt or number(pet and pet.points))
    local tone = pet and pet.debt and C.red or pet and (pet.points or 0) > 0 and C.green or C.text
    side.free:SetTextColor(tone[1], tone[2], tone[3])
    local on = HP.db.hud and true or false
    if on then side.lever.art:SetTexCoord(0, 1, 0, 1) else side.lever.art:SetTexCoord(0, 1, 1, 0) end
    side.lever.lamp.Put(on and C.green or nil)
end

-- a button on the screen. state: "open" for the page on display, "chosen" for one of several, nil otherwise
function Cockpit.Button(btn, state)
    local label = btn:GetFontString()
    local tone, border = C.cyan, state == "chosen" and C.cyan or C.line
    if state == "open" then
        btn:SetBackdropColor(C.cyan[1], C.cyan[2], C.cyan[3], 1)
        tone, border = C.ink, C.cyan
    else
        btn:SetBackdropColor(0, 0, 0, 0)
    end
    btn:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    if label then label:SetTextColor(tone[1], tone[2], tone[3]) end
end

-- the lettering of the pages: Barlow while the cockpit is on, the old font back afterwards
function Cockpit.Dress(label, head)
    if label.cockpitFont then return end
    local file, size, flags = label:GetFont()
    if type(size) ~= "number" or size <= 0 then return end
    local x, y = label:GetShadowOffset()
    local r, g, b = label:GetTextColor()
    label.cockpitFont = { file, size, flags, x or 0, y or 0 }
    -- the cockpit colours the buttons itself, everything else is coloured by its page
    if head then label.cockpitFont.color = { r, g, b } end
    if label:SetFont(head and HEAD or BODY, Cockpit.Pixel(math.max(12, size + 1)), "") == false then label:SetFont(file, size, flags) end
    -- the shadow of the game's fonts only smears dark lettering on a light key
    label:SetShadowOffset(0, 0)
    -- the game's grey for side notes is too dim on black glass
    if HP.Number(r) and r < .6 and r == g and g == b then
        label.cockpitFont.color = { r, g, b }
        label:SetTextColor(C.soft[1], C.soft[2], C.soft[3])
    end
end

function Cockpit.Undress(label)
    local old = label.cockpitFont
    if not old then return end
    label.cockpitFont = nil
    label:SetFont(old[1], old[2], old[3])
    label:SetShadowOffset(old[4], old[5])
    if old.color and old.color[1] then label:SetTextColor(old.color[1], old.color[2], old.color[3]) end
end
