"""Normalize the Forever wildlife and food vendor references without running upstream Lua."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
from zipfile import ZipFile

from import_reference import ROOT, block, hanks_beasts, lua, numbers


# Revisions live in tools/sources.json, which tools/update_sources.py moves forward.
SOURCES = {name: (entry["repository"], entry["commit"], entry["license"])
           for name, entry in json.loads((ROOT / "tools/sources.json").read_text(encoding="utf-8")).items()
           if "repository" in entry}


def canonical():
    """Read the fields produced by our own reference builder."""
    text = (ROOT / "HunterPilot/Data/Reference.lua").read_text(encoding="utf-8")
    catalog, original = {}, defaultdict(set)
    for line in block(text, "HP.Reference.abilities = {", "\n}").splitlines():
        group = re.search(r'\["key"\]="([^"]+)", \["name"\]="([^"]+)".*?\["source"\]="tame"', line)
        if not group:
            continue
        key, name = group.groups()
        for rank, spell, teachers in re.findall(
                r'\["rank"\]=(\d+), \["spell"\]=(\d+)[^{}]+?\["teachers"\]=\{([^}]*)\}', line):
            catalog[name, int(rank)] = (key, int(spell))
            original[int(spell)].update(numbers(teachers))
    return catalog, original


def locations(entries):
    maps = {}
    for ui_map, point in entries:
        if ui_map and 0 < point[0] < 1000 and 0 < point[1] < 1000:
            maps.setdefault(ui_map, [ui_map, *point])
    return list(maps.values())


def tsl_locations(line, alphabet):
    # Three digits encode x * 501 + y, each coordinate in steps of 0.2%.
    for ui_map, points in re.findall(r'\[(\d+)\] = "([A-Za-z0-9+/]+)"', line):
        assert len(points) % 3 == 0
        digits = [alphabet.index(char) for char in points[:3]]
        x, y = divmod(digits[0] * 4096 + digits[1] * 64 + digits[2], 501)
        assert x <= 500
        yield int(ui_map), (2*x, 2*y)


def merge_beast(beasts, npc, name, family, level, maps=(), spots=(), german=None):
    data = beasts.setdefault(npc, {"name": name, "family": family, "level": level, "maps": [], "spots": []})
    data["maps"] = sorted(set(data["maps"]) | set(maps) | {spot[0] for spot in spots})
    known = {point[0] for point in data["spots"]}
    data["spots"].extend(point for point in spots if point[0] not in known)
    if not data["level"]:
        data["level"] = level
    if german:
        data["de"] = german


SPAWN_GRID = 15  # spawn points closer than 1.5 % of a map count as one


def foreverdb_spawns(texts):
    """Every creature's map spawns from ForeverDB's spm table: {npc: {uiMap: [x, y, ...]}} (0-1000)."""
    spawns = {}
    for text in texts:
        start = text.find("D.spm = D.spm or {}")
        if start < 0:
            continue
        end = text.find("\nD.", start + 10)
        for npc, maps in re.findall(r'^t\["c(\d+)"\]=\{(.*)\}$', text[start:end if end > 0 else None], re.M):
            spawns[int(npc)] = {int(ui_map): [int(value) for value in values.split(",")]
                                for ui_map, values in re.findall(r"\[(\d+)\]=\{([\d,]+)\}", maps)}
    return spawns


def thin(points, taken):
    """Keep one point per grid cell, leaving out cells the reference spots already cover."""
    out = []
    for x, y in zip(points[::2], points[1::2]):
        cell = (x // SPAWN_GRID, y // SPAWN_GRID)
        if 0 < x < 1000 and 0 < y < 1000 and cell not in taken:
            taken.add(cell)
            out.extend((x, y))
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path)
    parser.add_argument("hankspets", type=Path)
    args = parser.parse_args()
    used = defaultdict(dict)
    licenses = {}

    def read(source, upstream, file=None):
        data = (args.inputs / (file or f"{source}-{upstream.replace('/', '-')}")).read_bytes()
        used[source][upstream] = hashlib.sha256(data).hexdigest()
        return data.decode("utf-8-sig")

    for source in ("TSL", "FHP"):
        licenses[source] = read(source, "LICENSE")
        assert "MIT License" in licenses[source]
    licenses["FDB"] = read("FDB", "ForeverDB/LICENSE-DATA.txt")
    assert "GNU General Public License" in licenses["FDB"]
    with ZipFile(args.hankspets) as archive:
        hanks = archive.read("HanksPets/Data_Generated.lua").decode("utf-8")
    zone_map = {name: int(ui_map) for name, ui_map in re.findall(
        r'\["([^"]+)"\] = (\d+)', block(hanks, "D.maps = {", "\nD.entrances"))}
    catalog, original = canonical()
    by_spell = {spell: key for key, spell in catalog.values()}
    beasts, evidence, trait = {}, defaultdict(lambda: defaultdict(dict)), {}
    for npc, data, _ in hanks_beasts(hanks):
        merge_beast(beasts, npc, data["name"], data["family"], data["level"], spots=data["spots"])

    def report(npc, spell, priority):
        if spell in by_spell:
            ratings = evidence[npc][by_spell[spell]]
            ratings[spell] = max(ratings.get(spell, 0), priority)

    for spell, npcs in original.items():
        for npc in npcs:
            report(npc, spell, 1)

    tsl = read("TSL", "data/NPCs.lua")
    alphabet = re.search(r'PACK_ALPHABET = "([^"]+)"', read("TSL", "src/data.lua"))[1]
    blocked = set(map(int, re.findall(r"\[(\d+)\]", block(tsl, "Addon.TameableHidden = {", "}"))))
    blocked.update(map(int, re.findall(r"\[(\d+)\]", block(tsl, "Addon.TameableUntamables = {", "\n}"))))
    tsl_count, rare = 0, {}
    for line in block(tsl, "Addon.TameableNPCs = {", "\n}").splitlines():
        row = re.match(r'\s*\[(\d+)\] = \{ name = "([^"]+)", family = "([^"]+)"', line)
        if not row:
            continue
        npc = int(row[1])
        minimum = re.search(r'\bmin = (\d+)', line)
        level = re.search(r'\bmax = (\d+)', line) or minimum
        maps = re.search(r'maps = \{([^}]+)\}', line)
        ids = [int(value) for value in re.findall(r'\[(\d+)\]', maps[1])] if maps else []
        only_map = re.search(r'\bmap = (\d+)', line)
        if only_map:
            ids.append(int(only_map[1]))
        spots = locations(tsl_locations(maps[1], alphabet)) if maps else []
        merge_beast(beasts, npc, row[2], row[3], int(level[1]) if level else 0, ids, spots)
        rank = re.search(r'\bclass = "(Rare(?: Elite)?)"', line)
        if rank:
            rare[npc] = rank[1]
        if minimum and 0 < int(minimum[1]) <= beasts[npc]["level"]:
            beasts[npc]["minLevel"] = int(minimum[1])
        tsl_count += 1
    assert tsl_count >= 800
    for line in read("TSL", "data/Abilities.lua").splitlines():
        spell = re.search(r'\bspell_id = (\d+)', line)
        npcs = re.search(r'\bnpc_ids = \{([^}]*)\}', line)
        if spell and npcs:
            for npc in numbers(npcs[1]):
                report(npc, int(spell[1]), 2)

    passive_only = set()
    for upstream, priority in (("Handbook.lua", 1), ("Community.lua", 3)):
        for line in read("BS", upstream).splitlines():
            row = re.match(r'\s*\[(\d+)\] = \{ name="([^"]+)", family="([^"]+)"', line)
            if not row:
                continue
            npc = int(row[1])
            level = re.search(r'levelMax=(\d+)', line)
            spots = locations((zone_map.get(zone), (round(float(x)*10), round(float(y)*10)))
                              for zone, x, y in re.findall(r'\{"([^"]+)", ([\d.]+), ([\d.]+)\}', line))
            merge_beast(beasts, npc, row[2], row[3], int(level[1]) if level else 0, spots=spots)
            ranks = re.search(r'teaches=\{\s*(.*?)\s*\},\s*(?:teachesSource|passive|spots|zones)', line)
            if not ranks:
                continue
            actual_tame = 'teachesSource="tame"' in line
            entries = re.findall(r'\{"([^"]+)", (\d+)\}', ranks[1])
            reports = re.search(r"teachesReports=(\d+)", line)
            if (priority == 3 and actual_tame and reports and int(reports[1]) >= 2 and entries
                    and all(name in ("Faster Attack", "Slower Attack") for name, _ in entries)):
                passive_only.add(npc)
            for name, number in entries:
                if name == "Screech":
                    name = "Demoralizing Screech"
                rank = catalog.get((name, int(number)))
                if rank:
                    report(npc, rank[1], priority if actual_tame else 1)
                elif name in ("Faster Attack", "Slower Attack") and (actual_tame or npc not in trait):
                    trait[npc] = {"name": name, "rank": int(number)}

    fhp = json.loads(read("FHP", "tools/data.json"))
    family_aliases = {"Krebs": "Crab", "Krabbe": "Crab", "Fuchs": "Fox", "Katze": "Cat", "Spinne": "Spider",
                      "Bär": "Bear", "Eber": "Boar", "Fledermaus": "Bat", "Krokilisk": "Crocolisk", "Windnatter": "Wind Serpent",
                      "Weitschreiter": "Tallstrider", "Aasvogel": "Carrion Bird", "Raubvogel": "Bird of Prey",
                      "Schildkröte": "Turtle", "Hyäne": "Hyena", "Skorpid": "Scorpid"}
    for raw, data in fhp["beasts"].items():
        npc = int(raw)
        family = fhp["families"].get(str(data["fam"])) or {}
        family = family.get("en") or family_aliases.get(family.get("de"), family.get("de"))
        if not family or not (data["en"] or data["de"]):
            continue
        coords = fhp["coords"].get(raw, {})
        spots = locations((int(ui_map), (x, y)) for ui_map, values in coords.items()
                          for x, y in zip(values[::2], values[1::2], strict=True))
        merge_beast(beasts, npc, data["en"] or data["de"], family, data["max"] or data["min"] or 0,
                    spots=spots, german=data["de"])
    for ability in fhp["abilities"]:
        confirmed_spells = {rank["rank"]: rank["id"] for rank in ability["ranks"]}
        if ability["source"] == "tame":
            for link in ability["teach"]:
                if link["conf"] == 1:
                    report(link["id"], confirmed_spells.get(link["rank"]), 3)

    own_reporters = set(json.loads(read("FHP", "tools/eigene/eigene-melder.json")))
    empty_reports, nonempty = defaultdict(set), set()
    for observation in json.loads(read("FHP", "tools/eigene/beobachtungen.json")):
        npc = observation["npc"]
        if observation["zauber"]:
            nonempty.add(npc)
        elif (observation["zauber"] == [] and npc in beasts and beasts[npc]["level"]
              and observation["stufe"] >= beasts[npc]["level"]):
            empty_reports[npc].add(observation["melder"])
    # Use a trusted first-hand observation. Keep player details out of the output.
    empty = {npc for npc, reporters in empty_reports.items() if reporters & own_reporters} - nonempty

    facts = json.loads((ROOT / "tools/forever_taming_facts.json").read_text(encoding="utf-8"))
    unresolved, conflicting_empty = set(), set()
    for fact in facts:
        npc = fact["npc"]
        if "beast" in fact:
            data = fact["beast"]
            merge_beast(beasts, npc, data["name"], data["family"], data["level"], spots=data["spots"])
        if fact.get("empty_conflict"):
            unresolved.add(npc)
            conflicting_empty.add(npc)
            continue
        if fact["rank"]:
            report(npc, catalog[fact["ability"], fact["rank"]][1], 3)
        else:
            unresolved.add(npc)
            key = next(key for (name, _), (key, _) in catalog.items() if name == fact["ability"])
            evidence[npc].pop(key, None)

    tamed = json.loads((ROOT / "tools/tamed_ranks.json").read_text(encoding="utf-8"))
    assert hashlib.sha256((ROOT / "ThirdParty/Tamed-LICENSE.txt").read_bytes()).hexdigest() == tamed["license_sha256"]
    keyed = {(key, rank): spell for (_, rank), (key, spell) in catalog.items()}
    for row in tamed["npcs"]:
        npc = row["npc"]
        assert npc in beasts and npc not in blocked and npc not in unresolved
        for key, rank in row["ranks"].items():
            report(npc, keyed[key, rank], 1)

    empty |= passive_only
    for npc in blocked:
        beasts.pop(npc, None)

    selected = {spell: [] for spell in original}
    conflicts = defaultdict(list)
    confirmed, reported = set(), set()
    for npc, groups in sorted(evidence.items()):
        if npc not in beasts:
            continue
        for key, spells in groups.items():
            best = max(spells.values(), default=0)
            winners = [spell for spell, priority in spells.items() if priority == best]
            if len(winners) != 1:
                if winners:
                    conflicts[npc].append({"name": next(name for (name, _), (k, _) in catalog.items() if k == key),
                                           "spell": min(winners)})
                continue
            selected.setdefault(winners[0], []).append(npc)
            reported.add(npc)
            if best >= 3:
                confirmed.add(npc)

    empty &= beasts.keys()
    empty -= reported | conflicts.keys() | unresolved | nonempty
    unknown = beasts.keys() - reported - empty
    # every spawn point ForeverDB knows (QuestieDB, VMaNGOS and players' recordings), next to the reference spots
    fdb_texts = [read("FDB", path.name.split("-", 1)[1].replace("ForeverDB-", "ForeverDB/"), path.name)
                 for path in sorted(args.inputs.glob("FDB-ForeverDB-ForeverDB*.lua"))]
    spawn_points = 0
    for npc, maps in foreverdb_spawns(fdb_texts).items():
        data = beasts.get(npc)
        if not data:
            continue
        spawns = {}
        for ui_map, points in sorted(maps.items()):
            taken = {(x // SPAWN_GRID, y // SPAWN_GRID) for m, x, y in data["spots"] if m == ui_map}
            kept = thin(points, taken)
            if kept:
                spawns[ui_map] = kept
                spawn_points += len(kept) // 2
        if spawns:
            data["spawns"] = spawns
            data["maps"] = sorted(set(data["maps"]) | spawns.keys())
    for npc, data in beasts.items():
        if npc in trait:
            data["trait"] = trait[npc]
        if npc in rare:
            data["class"] = rare[npc]
        data["taming"] = ("observed" if npc in confirmed else "listed" if npc in reported
                          else "empty" if npc in empty else "disputed" if npc in conflicting_empty else "unknown")
    coverage = {name: len(values) for name, values in (("npc_variants", beasts), ("with_abilities", reported),
                 ("observed_ranks", confirmed), ("confirmed_empty", empty), ("unknown_abilities", unknown),
                 ("conflicts", conflicts))}
    coverage["maps"] = len({ui_map for data in beasts.values() for ui_map in data["maps"]})
    coverage["with_spawns"] = sum(1 for data in beasts.values() if data.get("spawns"))
    coverage["spawn_points"] = spawn_points
    coverage["by_map"] = {ui_map: {"npc_variants": len(entries), "with_abilities": len(entries & reported),
                                  "confirmed_empty": len(entries & empty), "unknown_abilities": len(entries & unknown)}
                          for ui_map, entries in sorted((m, {npc for npc, d in beasts.items() if m in d["maps"]})
                                                       for m in {m for d in beasts.values() for m in d["maps"]})}
    vendors = []
    for name, faction, diets, ui_map, x, y in re.findall(
            r'n = "([^"]+)", fa = "([AHN])", d = "([a-z]+)", m = (\d+), x = (\d+), y = (\d+)',
            read("HHT", "Data/FoodVendorData.lua", "Data-FoodVendorData.lua")):
        vendors.append({"name": name, "faction": faction, "diet": diets, "map": int(ui_map),
                        "x": int(x)/1000, "y": int(y)/1000})
    diets = {}
    codes = {"Meat": "m", "Fish": "f", "Fungus": "u", "Bread": "b", "Cheese": "c", "Fruit": "r"}
    for name, diet in re.findall(r'n = "([^"]+)".*?diet = \{([^}]*)\}',
                                 read("HHT", "Data/PetFamilyData.lua", "Data-PetFamilyData.lua")):
        diets[name] = "".join(codes[food] for food in re.findall(r'"([^"]+)"', diet))
    assert len(vendors) >= 100 and diets.get("Cat") == "fm"
    ammo_vendors = [
        {"name": name, "faction": faction, "ammo": kind, "map": int(ui_map), "x": int(x)/1000, "y": int(y)/1000}
        for name, faction, kind, ui_map, x, y in re.findall(
            r'n = "([^"]+)", fa = "([AHN])", t = "(ab|a|b)", m = (\d+), z = "[^"]+", p = \{\{(\d+),(\d+)\}',
            read("HHT", "Data/AmmoVendorData.lua", "Data-AmmoVendorData.lua"))]
    assert len(ammo_vendors) >= 60

    output = ["-- Generated by tools/import_wildlife.py. See DATA_SOURCES.md.", "local _, HP = ...", "local ref = HP.Reference",
              "ref.wildlife = {", *(f"    [{npc}] = {lua(data)}," for npc, data in sorted(beasts.items())), "}",
              "local corrections = {", *(f"    [{spell}] = {lua(ids)}," for spell, ids in sorted(selected.items())), "}",
              f"ref.excludedBeasts = {lua(dict.fromkeys(sorted(blocked), True))}",
              "for id in pairs(ref.excludedBeasts) do ref.teachers[id]=nil end",
              "for _,group in ipairs(ref.abilities) do",
              "    for _,rank in ipairs(group.ranks) do",
              "        if corrections[rank.spell] then rank.teachers=corrections[rank.spell] end",
              "        for _,id in ipairs(rank.teachers or {}) do",
              "            if not ref.teachers[id] then ref.teachers[id]=ref.wildlife[id] end",
              "        end", "    end", "end",
              f"local conflicts = {lua(dict(conflicts))}",
              "for npc,entries in pairs(conflicts) do ref.disputed[npc]=entries end",
              f"ref.foodDiets = {lua(diets)}", "ref.foodVendors = {", *(f"    {lua(row)}," for row in vendors), "}",
              "ref.ammoVendors = {", *(f"    {lua(row)}," for row in ammo_vendors), "}"]
    (ROOT / "HunterPilot/Data/Wildlife.lua").write_text("\n".join(output)+"\n", encoding="utf-8", newline="\n")
    manifest = {name: {"repository": url, "commit": sha, "license": license, "files": used[name]}
                for name, (url, sha, license) in SOURCES.items()}
    manifest["Tamed"] = {"repository": tamed["repository"], "commit": tamed["revision"], "license": tamed["license"],
                         "files": {"LICENSE": tamed["license_sha256"], **{row["path"]: row["sha256"] for row in tamed["npcs"]}},
                         "checked": tamed["checked"], "excluded": tamed["excluded"]}
    manifest["coverage"] = coverage
    manifest["excluded_untameable_or_hidden"] = len(blocked)
    manifest["food_vendors"] = len(vendors)
    manifest["ammo_vendor_locations"] = len(ammo_vendors)
    (ROOT / "ThirdParty/WILDLIFE.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf-8", newline="\n")
    for name, license in licenses.items():
        (ROOT / f"ThirdParty/{name}-LICENSE.txt").write_text(license, encoding="utf-8", newline="\n")
    print({k: v for k, v in coverage.items() if k != "by_map"}, "food vendors", len(vendors))


if __name__ == "__main__":
    main()
