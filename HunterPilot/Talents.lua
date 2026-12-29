local _, HP = ...
local Call, Number, L = HP.Call, HP.Number, HP.L

-- Talent recommendations. HunterPilot only reads the talents and points the
-- way; learning them stays in Blizzard's talent window.
HP.TalentUses = { { "leveling", "Leveling" }, { "dungeon", "Dungeons" }, { "raid", "Raid" } }
HP.SectionNames = { beastmastery = "Beast Mastery", marksmanship = "Marksmanship", survival = "Survival" }

-- the talent group in use: with dual spec each one follows a build of its own
function HP.TalentGroup()
    return Number(Call(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup))
        or Number(Call(GetActiveTalentGroup)) or 1
end

-- ranks you have in every talent, and the points still free
function HP.TalentState()
    local traits = C_Traits or {}
    local config = Number(Call(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
    local ranks, spent = {}, 0
    if config then
        for node in pairs(HP.Talents) do
            local info = Call(traits.GetNodeInfo, config, node)
            local rank = type(info) == "table" and (Number(info.ranksPurchased) or Number(info.activeRank)) or 0
            ranks[node] = rank
            spent = spent + rank
        end
    end
    local free
    local currency = config and Call(traits.GetTreeCurrencyInfo, config, HP.TalentTree, false)
    if type(currency) == "table" and type(currency[1]) == "table" then free = Number(currency[1].quantity) end
    if not free then
        local level = Number(Call(UnitLevel, "player")) or 1
        free = math.max(0, math.min(51, level - 9) - spent)
    end
    return { ranks = ranks, spent = spent, free = free }
end

function HP.BuildByKey(key)
    for _, build in ipairs(HP.TalentBuilds) do
        if build.key == key then return build end
    end
end

-- the tree most of your points are in
local function mainTree(state)
    local sums, best = {}, nil
    for node, rank in pairs(state.ranks) do
        local tree = HP.Talents[node].section
        sums[tree] = (sums[tree] or 0) + rank
    end
    for _, tree in ipairs({ "beastmastery", "marksmanship", "survival" }) do
        if (sums[tree] or 0) > (best and sums[best] or 0) then best = tree end
    end
    return best or "beastmastery"
end

-- the build you picked for this talent group, else the one that fits your points and level
function HP.ActiveBuild(state)
    local picked = HP.BuildByKey(HP.db.talentBuilds[HP.TalentGroup()])
    if picked then return picked end
    local tree = mainTree(state or HP.TalentState())
    local use = (Number(Call(UnitLevel, "player")) or 1) < 60 and "leveling" or "dungeon"
    for _, build in ipairs(HP.TalentBuilds) do
        if build.use == use and build.spec == tree then return build end
    end
    return HP.TalentBuilds[1]
end

function HP.PickBuild(key)
    HP.db.talentBuilds[HP.TalentGroup()] = key
    HP.RefreshTalentBar()
end

-- Walk the build: each step is one point. Returns the steps with "done"
-- set for points you already have, and the index of the next open step.
function HP.BuildSteps(build, state)
    local steps, counted, nextIndex = {}, {}, nil
    for index, node in ipairs(build.order) do
        counted[node] = (counted[node] or 0) + 1
        local done = (state.ranks[node] or 0) >= counted[node]
        steps[index] = { node = node, rank = counted[node], done = done, talent = HP.Talents[node] }
        if not done and not nextIndex then nextIndex = index end
    end
    return steps, nextIndex
end

-- points you put somewhere the build does not
function HP.OffBuild(build, state)
    local wanted, extra = {}, 0
    for _, node in ipairs(build.order) do wanted[node] = (wanted[node] or 0) + 1 end
    for node, rank in pairs(state.ranks) do extra = extra + math.max(0, rank - (wanted[node] or 0)) end
    return extra
end

-- the next talent to take, and how many points in a row go into it
function HP.NextTalent(build, state)
    local steps, index = HP.BuildSteps(build, state)
    if not index then return end
    local step, run = steps[index], 1
    while steps[index + run] and steps[index + run].node == step.node do run = run + 1 end
    return step, math.min(run, math.max(1, state.free))
end

function HP.TalentName(talent)
    return HP.SpellName(talent.spell, talent.name)
end

function HP.OpenTalentFrame()
    if HP.InCombat() then return end
    if PlayerSpellsUtil and PlayerSpellsUtil.ToggleClassTalentOrSpecFrame then
        pcall(PlayerSpellsUtil.ToggleClassTalentOrSpecFrame)
    elseif ToggleTalentFrame then
        pcall(ToggleTalentFrame)
    end
end

----------------------------------------------------------------------
-- the skill bar: shows the next talent while points are free
----------------------------------------------------------------------

local strip

function HP.RefreshTalentBar()
    if not strip then return end
    local state = HP.TalentState()
    local build = HP.ActiveBuild(state)
    local step, run = HP.NextTalent(build, state)
    local show = HP.db.talentBar and step ~= nil and (state.free > 0 or HP.db.talentBarAlways == true)
    strip:SetShown(show)
    if not show then return end
    strip.icon:SetTexture(HP.SpellIcon(step.talent.spell) or 134400)
    strip.name:SetText(HP.TalentName(step.talent))
    strip.detail:SetText(string.format(L("Rank %d/%d · %s"), step.rank + run - 1, step.talent.max, L(build.name)))
    strip.count:SetText(state.free > 0 and tostring(state.free) or "")
    strip.spell = step.talent.spell
end

function HP.PlaceTalentBar()
    if strip then HP.Style.position(strip, "talentBarPosition", "TOP", 0, -140) end
end

function HP.CreateTalentBar()
    if strip then return end
    strip = HP.Style.surface("Button", UIParent, "HunterPilotTalentBar")
    strip:SetSize(240, 46)
    HP.Style.draggable(strip, "talentBarPosition", function() return HP.db.lockPanels end)
    HP.PlaceTalentBar()
    strip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    strip:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then HP.OpenTalentFrame() else HP.Open("talents") end
    end)
    strip:SetScript("OnEnter", function(self)
        HP.Style.tooltip(self, { spell = self.spell, detail = L("Recommendation from the chosen build, not a must.") .. "\n"
            .. L("Left click: talent plan. Right click: talent window.") })
    end)
    strip:SetScript("OnLeave", HP.Style.hideTooltip)
    strip.icon = strip:CreateTexture(nil, "ARTWORK")
    strip.icon:SetSize(34, 34)
    strip.icon:SetPoint("LEFT", 6, 0)
    strip.icon:SetTexCoord(.08, .92, .08, .92)
    strip.count = strip:CreateFontString(nil, "OVERLAY")
    strip.count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    strip.count:SetPoint("BOTTOMRIGHT", strip.icon, "BOTTOMRIGHT", 1, -1)
    local function line(template, y)
        local text = strip:CreateFontString(nil, "OVERLAY", template)
        text:SetPoint("TOPLEFT", strip.icon, "TOPRIGHT", 7, y)
        text:SetWidth(184)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        return text
    end
    line("GameFontDisableSmall", 3):SetText(L("Next talent"))
    strip.name = line("GameFontHighlight", -10)
    strip.detail = line("GameFontHighlightSmall", -25)
    strip.detail:SetTextColor(.94, .82, .54)
    HP.RefreshTalentBar()
end
