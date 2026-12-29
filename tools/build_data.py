"""Build HunterPilot/Data/Talents.lua, Spells.lua, Quests.lua and Enemies.lua.

Talents and spells come from the client tables on wago.tools for the Forever
build, the class quests and what enemies cast from ForeverDB.

    python tools/build_data.py <wago folder> <ForeverDB folder>
"""
import collections
import csv
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "HunterPilot" / "Data"
BUILD = "1.60.1.71619"
HUNTER = 4
SCHOOLS = {50: "beastmastery", 163: "marksmanship", 51: "survival"}
ZONES = None
# old or unused spells no trainer has, and what comes from the taming quests or with the class
NOT_TAUGHT = {"Aspect of the Falcon", "Enchanted Flare", "Black Arrow", "Auto Shot", "Call Pet", "Dismiss Pet", "Feed Pet",
              "Revive Pet", "Tame Beast", "Lacerate", "Improved Mend Pet"}
# talents that hand out a spell; its higher ranks come from the trainer
TALENT_SPELLS = {"Summon Hawk", "Counterattack", "Strider Kick", "Trueshot Aura", "Sniper Shot"}
# the trap you lay and the damage it does share name and level, this is the one you cast
CAST_ONLY = {13812, 14314, 14315, 13797, 14298, 14299, 14300, 14301}


def rows(folder, name):
    with open(Path(folder) / f"{name}.csv", encoding="utf-8") as handle:
        yield from csv.DictReader(handle)


def num(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def spells(wago):
    """Every spell a hunter learns, with the level of each rank."""
    names = {num(r["ID"]): r["Name_lang"] for r in rows(wago, "SpellName")}
    levels = {}
    for r in rows(wago, "SpellLevels"):
        if num(r["DifficultyID"]) == 0:
            levels[num(r["SpellID"])] = num(r["BaseLevel"]) or num(r["SpellLevel"])
    talents = {num(r[key]) for r in rows(wago, "Talent") for key in r if key == "SpellID" or key.startswith("SpellRank_")}
    found, school = collections.defaultdict(set), {}
    for r in rows(wago, "SkillLineAbility"):
        line, spell = num(r["SkillLine"]), num(r["Spell"])
        # Aimed Shot carries no class, the three skill lines are the hunter's anyway
        if line not in SCHOOLS or num(r["ClassMask"]) not in (0, HUNTER) or num(r["AcquireMethod"]) == 3:
            continue
        name = names.get(spell)
        # 400000-999999 are rune abilities Forever does not hand out
        if not name or not levels.get(spell) or 400000 <= spell < 1000000 or name in NOT_TAUGHT or spell in CAST_ONLY:
            continue
        # the old talent table still lists Aimed Shot; in Forever every hunter learns it from the trainer
        if spell in talents and name not in TALENT_SPELLS and name != "Aimed Shot":
            continue
        found[name].add(spell)
        school[name] = SCHOOLS[line]
    result = []
    for name in sorted(found):
        ranks, taken = [], set()
        # a second spell at the same level is a passive helper, not a rank
        for spell in sorted(found[name], key=lambda s: (levels[s], s)):
            if levels[spell] not in taken:
                taken.add(levels[spell])
                ranks.append((spell, levels[spell]))
        result.append({"name": name, "school": school[name], "talent": name in TALENT_SPELLS, "ranks": ranks})
    return result


def foreverdb(folder):
    from lupa import lua51
    lua = lua51.LuaRuntime()
    for part in ("ForeverDB.lua", "ForeverDB_2.lua", "ForeverDB_3.lua", "ForeverDB_4.lua", "ForeverDB_5.lua", "ForeverDB_6.lua"):
        lua.execute(Path(folder, part).read_text(encoding="utf-8"))
    return lua.globals().ForeverDB


def table(value):
    if value is None or isinstance(value, (int, float, str)):
        return value
    keys = list(value.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [table(value[k]) for k in sorted(keys)]
    return {k: table(value[k]) for k in keys}


def field(row, index):
    return row[index] if row is not None else None


def ids(value):
    value = table(value)
    if isinstance(value, dict):
        value = list(value.values())
    return value if isinstance(value, list) else ([value] if value else [])


class Zones:
    """Turns a server world position into a zone map and a spot on it (UiMapAssignment)."""

    def __init__(self, wago):
        kinds = {num(r["ID"]): num(r["Type"]) for r in rows(wago, "UiMap")}
        self.areas = []
        for r in rows(wago, "UiMapAssignment"):
            ui = num(r["UiMapID"])
            if kinds.get(ui) != 3 or num(r["OrderIndex"]) != 0:
                continue
            self.areas.append((num(r["MapID"]), ui, float(r["Region_0"]), float(r["Region_1"]),
                               float(r["Region_3"]), float(r["Region_4"])))

    def locate(self, instance, x, y):
        best = None
        for map_id, ui, min_x, min_y, max_x, max_y in self.areas:
            if map_id == instance and min_x <= x <= max_x and min_y <= y <= max_y:
                size = (max_x - min_x) * (max_y - min_y)
                if not best or size < best[0]:
                    best = (size, ui, (max_y - y) / (max_y - min_y), (max_x - x) / (max_x - min_x))
        return best and best[1:]


def giver_of(qg, spots, world, qid):
    """Map spot of the quest giver, else the server's world spawn."""
    sources = [source for source in ids(qg[qid]) if isinstance(source, str)]
    for source in sources:
        spot = table(spots[source])
        if isinstance(spot, dict) and spot:
            area = min(spot)
            return {"npc": num(source[1:]), "map": area, "x": spot[area][0] / 1000, "y": spot[area][1] / 1000}
    for source in sources:
        spawn = table(world[source])
        if isinstance(spawn, list) and spawn and isinstance(spawn[0], list):
            first = spawn[0]
            place = ZONES.locate(num(first[0]), first[1], first[2]) if ZONES else None
            if place:
                return {"npc": num(source[1:]), "map": place[0], "x": place[1], "y": place[2]}
            return {"npc": num(source[1:]), "world": (num(first[0]), first[1], first[2])}


def quests(db):
    """Every hunter quest chain."""
    quest, qx, qg, flags, spots, world = db.quest, db.qx, db.qg, db.qflag, db.spm, db.spw
    hunter = {}
    for qid in qx.keys():
        row, extra = quest[qid], qx[qid]
        flag = flags[qid] or ""
        # unobtainable and repeatable turn-ins are no quest line
        if row is None or "u" in flag or "p" in flag:
            continue
        if num(field(extra, 2)) == HUNTER:
            hunter[qid] = (row[1], num(row[2]), num(row[3]), flag)
    chains = []
    for qid, (title, level, minimum, flag) in hunter.items():
        extra = qx[qid]
        if any(p in hunter for p in ids(field(extra, 3)) + ids(field(extra, 4))):
            continue
        steps, current = [], qid
        while current in hunter and current not in steps:
            steps.append(current)
            current = field(qx[current], 7)
        chains.append({"title": title, "level": minimum or level, "races": num(field(extra, 1)),
                       "faction": "A" if "A" in flag else "H" if "H" in flag else "", "steps": steps,
                       "giver": giver_of(qg, spots, world, qid),
                       "givers": {step: giver_of(qg, spots, world, step) for step in steps[1:]}})
    chains.sort(key=lambda c: (c["level"], c["steps"][0]))
    return chains, str(db.meta.build)


# What an enemy's spells mean for a hunter. Letters: E frenzy; H hides (stealth or
# invisible); f fear, charm or sleep; C casts damage spells; F fire, R frost,
# N nature, S shadow, A arcane damage.
FEAR_MECHANICS = {1, 5, 10, 24}          # charm, fear, sleep, horror
FEAR_AURAS = {6, 7}                      # MOD_CHARM, MOD_FEAR
HIDE_AURAS = {16, 18}                    # MOD_STEALTH, MOD_INVISIBILITY
FRENZY = 9                               # dispel type of what Tranquilizing Shot removes
SCHOOL_BITS = {4: "F", 16: "R", 8: "N", 32: "S", 64: "A"}


def spell_traits(wago):
    school, dispel, mechanic = {}, {}, collections.defaultdict(set)
    for r in rows(wago, "SpellMisc"):
        if num(r["DifficultyID"]) == 0:
            school[num(r["SpellID"])] = num(r["SchoolMask"])
    for r in rows(wago, "SpellCategories"):
        if num(r["DifficultyID"]) == 0:
            dispel[num(r["SpellID"])] = num(r["DispelType"])
            mechanic[num(r["SpellID"])].add(num(r["Mechanic"]))
    damage, fear, hide = set(), set(), set()
    for r in rows(wago, "SpellEffect"):
        spell, aura = num(r["SpellID"]), num(r["EffectAura"])
        mechanic[spell].add(num(r["EffectMechanic"]))
        if num(r["Effect"]) == 2 or aura == 3:
            damage.add(spell)
        if aura in FEAR_AURAS:
            fear.add(spell)
        if aura in HIDE_AURAS:
            hide.add(spell)

    def traits(spell):
        out = set()
        if spell in fear or mechanic[spell] & FEAR_MECHANICS:
            out.add("f")
        if dispel.get(spell) == FRENZY:
            out.add("E")
        if spell in hide:
            out.add("H")
        if spell in damage:
            out |= {letter for bit, letter in SCHOOL_BITS.items() if school.get(spell, 0) & bit}
        return out

    return traits, damage


def enemies(db, wago):
    """Per enemy the traits of its spells and the spells behind them; dungeons with their bosses."""
    traits, damage = spell_traits(wago)
    spells_of, npc = db.nspell, db.npc
    result = {}
    for npc_id in spells_of.keys():
        found, why, casts = set(), [], 0
        table = spells_of[npc_id]
        for spell in table.keys():
            spell_traits_ = traits(spell)
            if spell in damage and table[spell][1] == "c":
                casts += 1
            if spell_traits_:
                found |= spell_traits_
                if len(why) < 5:
                    why.append(spell)
        if casts >= 2:
            found.add("C")
        if found:
            result[num(npc_id)] = ("".join(sorted(found)), why)
    by_name = collections.defaultdict(list)
    for npc_id in npc.keys():
        row = npc[npc_id]
        if row is not None and row[1]:
            by_name[row[1]].append(num(npc_id))
    # dungeons and raids with their bosses, from the client's encounter table
    kinds = {num(r["ID"]): (r["MapName_lang"], num(r["InstanceType"])) for r in rows(wago, "Map")}
    bosses, seen = collections.defaultdict(list), set()
    for r in sorted(rows(wago, "DungeonEncounter"), key=lambda r: (num(r["MapID"]), num(r["OrderIndex"]), num(r["ID"]))):
        instance, name = num(r["MapID"]), r["Name_lang"]
        if kinds.get(instance, ("", 0))[1] not in (1, 2) or (instance, name) in seen or name.lower().startswith(("test", "no longer")):
            continue
        seen.add((instance, name))
        candidates = by_name.get(name, [])
        best = next((c for c in candidates if c in result), candidates[0] if candidates else None)
        level = 0
        if best and npc[best] is not None:
            level = num(npc[best][4]) or num(npc[best][3])
        # bosses marked "??" carry a placeholder level
        level = level if level <= 63 else 63
        bosses[instance].append({"name": name, "npc": best, "level": level})
    dungeon_list = []
    for instance, boss_list in bosses.items():
        name, kind = kinds[instance]
        if name.lower().startswith("test") or not any(b["npc"] for b in boss_list):
            continue
        levels = [b["level"] for b in boss_list if b["level"]]
        dungeon_list.append({"name": name, "map": instance, "raid": kind == 2, "level": max(levels) if levels else 0, "bosses": boss_list})
    dungeon_list.sort(key=lambda d: (d["raid"], d["level"] or 99, d["name"]))
    return result, dungeon_list


def write_enemies(found, dungeons, build):
    out = ["-- Generated by tools/build_data.py from ForeverDB " + build + " (GPL-3.0) and the client spell data. Do not edit.",
           "local _, HP = ...",
           "-- npc = { traits, spells behind them }; E frenzy, H hides, f fear/charm/sleep, C caster, F fire, R frost, N nature, S shadow, A arcane",
           "HP.Enemies = {"]
    for npc_id in sorted(found):
        traits_, why = found[npc_id]
        out.append("    [%d] = { %s, {%s} }," % (npc_id, lua_string(traits_), ",".join(str(w) for w in why)))
    out.append("}")
    out.append("HP.Dungeons = {")
    for dungeon in dungeons:
        bosses = ", ".join("{ name = %s, npc = %s, level = %d }" % (lua_string(b["name"]), b["npc"] or "nil", b["level"]) for b in dungeon["bosses"])
        out.append("    { name = %s, map = %d, level = %d, raid = %s, bosses = { %s } }," % (
            lua_string(dungeon["name"]), dungeon["map"], dungeon["level"], "true" if dungeon["raid"] else "false", bosses))
    out.append("}")
    (DATA / "Enemies.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")


TREE = 1091          # the hunter's talent tree in Forever (SkillLineXTraitTree, skill line 50)
SECTIONS = ((0, 4000, "beastmastery"), (4000, 8000, "marksmanship"), (8000, 99999, "survival"))


def talents(wago):
    """The talent tree: one node per talent, its column (section), tier and prerequisite."""
    spells = {num(r["ID"]): r["Name_lang"] for r in rows(wago, "SpellName")}
    nodes = {num(r["ID"]): r for r in rows(wago, "TraitNode") if num(r["TraitTreeID"]) == TREE}
    entries = {num(r["ID"]): r for r in rows(wago, "TraitNodeEntry")}
    definitions = {num(r["ID"]): r for r in rows(wago, "TraitDefinition")}
    entry_of, first = {}, {}
    for r in rows(wago, "TraitNodeXTraitNodeEntry"):
        node_id, index = num(r["TraitNodeID"]), num(r["_Index"])
        if node_id in nodes and index <= first.get(node_id, index):
            first[node_id] = index
            entry_of[node_id] = num(r["TraitNodeEntryID"])
    tiers = sorted({round(float(n["PosY"])) for n in nodes.values()})
    result = {}
    for node_id, node in nodes.items():
        entry = entries[entry_of[node_id]]
        definition = definitions[num(entry["TraitDefinitionID"])]
        spell = num(definition["SpellID"])
        x = round(float(node["PosX"]))
        section = next(name for low, high, name in SECTIONS if low <= x < high)
        result[node_id] = {"node": node_id, "entry": entry_of[node_id], "name": definition["OverrideName_lang"] or spells.get(spell, "?"),
                           "spell": spell, "max": num(entry["MaxRanks"]), "section": section,
                           "tier": tiers.index(round(float(node["PosY"]))) + 1, "column": x, "requires": None}
    for r in rows(wago, "TraitEdge"):
        left, right = num(r["LeftTraitNodeID"]), num(r["RightTraitNodeID"])
        # some lines are stored in both directions: only a talent further up can be the condition
        if right in result and left in result and result[left]["tier"] < result[right]["tier"]:
            result[right]["requires"] = left
    return result


def check_build(build, tree):
    """Resolve a build's talent names to nodes and check it can be learned in that order."""
    by_name = {n["name"]: n for n in tree.values()}
    spent, ranks, order = {}, {}, []
    for step in build["order"]:
        name, count = step if isinstance(step, list) else (step, 1)
        node = by_name.get(name)
        if not node:
            raise SystemExit(f"{build['key']}: unknown talent {name!r}")
        for _ in range(count):
            section = node["section"]
            if spent.get(section, 0) < 5 * (node["tier"] - 1):
                raise SystemExit(f"{build['key']}: {name} needs {5 * (node['tier'] - 1)} points in {section}")
            if node["requires"] and ranks.get(node["requires"], 0) < tree[node["requires"]]["max"]:
                raise SystemExit(f"{build['key']}: {name} needs {tree[node['requires']]['name']} first")
            ranks[node["node"]] = ranks.get(node["node"], 0) + 1
            if ranks[node["node"]] > node["max"]:
                raise SystemExit(f"{build['key']}: {name} has only {node['max']} ranks")
            spent[section] = spent.get(section, 0) + 1
            order.append(node["node"])
    if len(order) > 51:
        raise SystemExit(f"{build['key']}: {len(order)} points, Forever gives 51")
    return order


def write_talents(tree, builds):
    out = ["-- Generated by tools/build_data.py from the client data of build " + BUILD + " and tools/talent_builds.json. Do not edit.",
           "local _, HP = ...", "HP.TalentTree = %d" % TREE, "HP.Talents = {"]
    for node in sorted(tree.values(), key=lambda n: (n["section"], n["tier"], n["column"])):
        requires = ", requires = %d" % node["requires"] if node["requires"] else ""
        out.append("    [%d] = { name = %s, spell = %d, max = %d, section = %s, tier = %d%s }," % (
            node["node"], lua_string(node["name"]), node["spell"], node["max"], lua_string(node["section"]), node["tier"], requires))
    out.append("}")
    out.append("HP.TalentBuilds = {")
    for build in builds:
        order = check_build(build, tree)
        out.append("    { key = %s, name = %s, use = %s, spec = %s, source = %s, url = %s, order = {%s} }," % (
            lua_string(build["key"]), lua_string(build["name"]), lua_string(build["use"]), lua_string(build["spec"]),
            lua_string(build.get("source", "")), lua_string(build.get("url", "")), ",".join(str(n) for n in order)))
    out.append("}")
    (DATA / "Talents.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")


def write_spells(entries):
    out = ["-- Generated by tools/build_data.py from the client data of build " + BUILD + ". Do not edit.",
           "local _, HP = ...", "-- ranks = { spell, level }", "HP.Spells = {"]
    for e in entries:
        ranks = ",".join("{%d,%d}" % r for r in e["ranks"])
        out.append("    { name = %s, school = %s, ranks = {%s}%s }," % (
            lua_string(e["name"]), lua_string(e["school"]), ranks, ", talent = true" if e["talent"] else ""))
    out.append("}")
    (DATA / "Spells.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")


def giver_lua(g):
    if g and "map" in g:
        return "{ npc = %d, map = %d, x = %.3f, y = %.3f }" % (g["npc"], g["map"], g["x"], g["y"])
    if g:
        return "{ npc = %d, world = { %d, %g, %g } }" % ((g["npc"],) + g["world"])
    return "nil"


def write_quests(chains, build):
    out = ["-- Generated by tools/build_data.py from ForeverDB " + build + " (GPL-3.0). Do not edit.",
           "local _, HP = ...", "HP.ClassQuestChains = {"]
    givers = {}
    for c in chains:
        givers.update({step: g for step, g in c["givers"].items() if g})
        out.append("    { level = %d, races = %d, faction = %s, title = %s, steps = {%s}, giver = %s }," % (
            c["level"], c["races"], lua_string(c["faction"]), lua_string(c["title"]),
            ",".join(str(s) for s in c["steps"]), giver_lua(c["giver"])))
    out += ["}", "-- who gives the later steps of a chain, so the map shows the next one", "HP.StepGivers = {"]
    out += ["    [%d] = %s," % (step, giver_lua(givers[step])) for step in sorted(givers)]
    out.append("}")
    (DATA / "Quests.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    wago, database = sys.argv[1:]
    tree = talents(wago)
    builds = json.loads((ROOT / "tools" / "talent_builds.json").read_text(encoding="utf-8"))
    write_talents(tree, builds)
    entries = spells(wago)
    write_spells(entries)
    global ZONES
    ZONES = Zones(wago)
    db = foreverdb(database)
    chains, build = quests(db)
    write_quests(chains, build)
    found, dungeons = enemies(db, wago)
    write_enemies(found, dungeons, build)
    print(f"{len(tree)} talents, {len(builds)} builds, {len(entries)} spells, {len(chains)} quest chains, "
          f"{len(found)} enemies, {len(dungeons)} instances")


if __name__ == "__main__":
    main()
