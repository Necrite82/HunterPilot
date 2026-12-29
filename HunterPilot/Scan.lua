local _, HP = ...
local Call, L = HP.Call, HP.L

-- The enemy scan: what the spells of your target mean for a hunter. The data
-- says which spells an enemy has; the hint only recommends.

-- per trait: the answer and how to say it. "spell" is one of yours, "pet" a
-- resistance your pet can learn.
local ADVICE = {
    { trait = "E", spell = "Tranquilizing Shot", text = "Goes into a frenzy" },
    { trait = "H", spell = "Track Hidden", text = "Hides or turns invisible" },
    { trait = "f", id = 19574, name = "Bestial Wrath", text = "Fear, charm or sleep" },
    { trait = "C", spell = "Viper Sting", text = "Casts damage spells" },
    { trait = "N", spell = "Aspect of the Wild", text = "Nature damage" },
    { trait = "F", pet = "fireresistance", text = "Fire damage" },
    { trait = "R", pet = "frostresistance", text = "Frost damage" },
    { trait = "S", pet = "shadowresistance", text = "Shadow damage" },
    { trait = "A", pet = "arcaneresistance", text = "Arcane damage" },
}

local petSkill = {}
for _, ability in ipairs(HP.Reference.abilities) do petSkill[ability.key] = ability end

function HP.NpcID(unit)
    local guid = HP.Text(Call(UnitGUID, unit))
    return HP.CreatureID(guid) or guid and tonumber(guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

-- One line per trait of the enemy: what it does, your answer and whether you
-- know it (else the level it comes at). Plus the spells behind it.
function HP.EnemyAdvice(npc)
    local data = npc and HP.Enemies[npc]
    if not data then return end
    local lines = {}
    for _, rule in ipairs(ADVICE) do
        if data[1]:find(rule.trait, 1, true) then
            local line = { trait = rule.trait, text = rule.text }
            if rule.spell then
                local entry = HP.SpellEntry(rule.spell)
                local rank, id = HP.KnownRank(entry)
                line.id, line.name, line.known, line.level = id or entry.ranks[1][1], HP.DisplayName(entry), rank ~= nil, entry.ranks[1][2]
            elseif rule.pet then
                local ability = petSkill[rule.pet]
                line.id, line.pet, line.known = ability.ranks[1].spell, true, true
                line.name = HP.SpellName(line.id, ability.name)
            else
                line.id, line.name, line.known = rule.id, HP.SpellName(rule.id, rule.name), HP.Knows(rule.id)
            end
            lines[#lines + 1] = line
        end
    end
    local spells = {}
    for _, spell in ipairs(data[2]) do spells[#spells + 1] = HP.SpellName(spell) end
    return { lines = lines, spells = spells }
end

-- the answer in words: "Viper Sting", "your pet: Fire Resistance" or "Viper Sting (from level 36)"
function HP.AdviceName(line)
    if line.pet then return string.format(L("Pet: %s"), line.name) end
    if line.known then return line.name end
    return line.name .. " (" .. (line.level and string.format(L("from level %d"), line.level) or L("talent")) .. ")"
end

----------------------------------------------------------------------
-- the hint for your target
----------------------------------------------------------------------

local hint

function HP.RefreshScan()
    if not hint then return end
    local hostile = Call(UnitCanAttack, "player", "target") == true and Call(UnitIsDeadOrGhost, "target") ~= true
    local npc = HP.db.enemyHint and hostile and HP.NpcID("target")
    local advice = npc and HP.EnemyAdvice(npc)
    -- nothing to recommend: no box
    if not (advice and #advice.lines > 0) then hint:Hide() return end
    hint.title:SetText(HP.Text(Call(UnitName, "target")) or "")
    local parts = {}
    for _, line in ipairs(advice.lines) do
        parts[#parts + 1] = L(line.text) .. ": " .. (line.known and "|cff8dd8aa" or "|cffa9adb6") .. HP.AdviceName(line) .. "|r"
    end
    hint.body:SetText(table.concat(parts, "\n"))
    hint.spells = advice.spells
    hint:SetHeight(46 + (hint.body:GetStringHeight() or 14))
    hint:Show()
end

function HP.PlaceScan()
    if hint then HP.Style.position(hint, "scanPosition", "BOTTOM", 330, 260) end
end

function HP.CreateScanHint()
    if hint then return end
    hint = HP.Style.surface("Frame", UIParent, "HunterPilotScan")
    hint:SetSize(260, 60)
    HP.Style.draggable(hint, "scanPosition", function() return HP.db.lockPanels end)
    HP.PlaceScan()
    hint:SetScript("OnEnter", function(self)
        local detail = L("From the spells this enemy has (ForeverDB). A recommendation, not a must.")
        if self.spells and #self.spells > 0 then detail = detail .. "\n" .. table.concat(self.spells, ", ") end
        HP.Style.tooltip(self, { title = L("Enemy scan"), detail = detail })
    end)
    hint:SetScript("OnLeave", HP.Style.hideTooltip)
    local label = hint:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    label:SetPoint("TOPLEFT", 8, -6)
    label:SetText(L("Enemy scan"))
    hint.title = hint:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hint.title:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
    hint.title:SetWidth(244)
    hint.title:SetJustifyH("LEFT")
    hint.title:SetWordWrap(false)
    hint.body = hint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint.body:SetPoint("TOPLEFT", hint.title, "BOTTOMLEFT", 0, -4)
    hint.body:SetWidth(244)
    hint.body:SetJustifyH("LEFT")
    hint.body:SetSpacing(2)
    hint:Hide()
end
