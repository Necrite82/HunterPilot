"""Build the HunterPilot reference from the pinned Forever addon data."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://github.com/x1ndlmeister-create/HamingwaysHunterTools-Forever"
HANKS_RELEASE = "https://www.curseforge.com/wow/addons/hankspets/files/9977852"
HANKS_SHA256 = "6e5d6e162511af6b030560889087544550802e1ebaf825bcbc0422c7a014c13b"
ROLE_FAMILIES = {"Bear", "Turtle", "Boar", "Cat", "Raptor", "Wind Serpent", "Spider", "Crocolisk", "Bat"}


def block(text, start, stop):
    return text.split(start, 1)[1].split(stop, 1)[0]


def numbers(values):
    return [int(value) for value in re.findall(r"\d+", values)]


def lua(value):
    if value is None:
        return "nil"
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, dict):
        return "{" + ", ".join(f"[{lua(k)}]={lua(v)}" for k, v in value.items()) + "}"
    return "{" + ", ".join(lua(part) for part in value) + "}"


def abilities(data, dex):
    groups = []
    for line in block(data, "  abilities = {", "  beasts = {").splitlines():
        group = re.search(r'key = "([^"]+)", name = "([^"]+)", families = \{([^}]*)\}', line)
        if group:
            key, name, raw_families = group.groups()
            families = re.findall(r'"([^"]+)"', raw_families)
            groups.append({"key": key, "name": name, "families": families, "source": "tame", "ranks": []})
        rank = re.search(r'rank = (\d+), spell = (\d+), level = (\d+), cost = (\d+), npcs = \{([^}]*)\}', line)
        if rank:
            number, spell, level, cost, npcs = rank.groups()
            groups[-1]["ranks"].append({"rank": int(number), "spell": int(spell), "level": int(level),
                                        "points": int(cost), "teachers": numbers(npcs)})
    trainer = block(dex, "local TRAINER_DEFS = {", "local teachSpell")
    base_levels = numbers(block(dex, "local TRAINER_LEVELS = {", "}"))
    for row in re.finditer(r'key = "([^"]+)", name = "([^"]+)", spells = \{([^}]+)\},\s*'
                           r'teach = \{([^}]+)\}(?:, levels = \{([^}]+)\})?', trainer):
        key, name, spells, teach, levels = row.groups()
        ranks = [{"rank": i, "spell": spell, "teach": known, "level": level}
                 for i, (spell, known, level) in enumerate(
                     zip(numbers(spells), numbers(teach), numbers(levels) if levels else base_levels, strict=True), 1)]
        groups.append({"key": key, "name": name, "families": [], "source": "trainer", "ranks": ranks})
    return groups


def teachers(data, groups):
    referenced = {npc for group in groups for rank in group["ranks"] for npc in rank.get("teachers", [])}
    result = {}
    for line in block(data, "  beasts = {", "\n  },").splitlines():
        row = re.search(r'\[(\d+)\] = \{ n="([^"]+)", f="([^"]+)", l="([^"]*)"', line)
        if not row or (int(row[1]) not in referenced and row[3] not in ROLE_FAMILIES):
            continue
        level = max(numbers(row[4]), default=0)
        spots = []
        for match in re.finditer(r'\[(\d+)\]="(\d+),(\d+)[;"]', line):
            ui_map, x, y = (int(part) for part in match.groups())
            if 0 < x < 1000 and 0 < y < 1000:
                spots.append([ui_map, x, y])
        if int(row[1]) in referenced or spots:
            result[int(row[1])] = {"name": row[2], "family": row[3], "level": level, "spots": spots}
    return result


def hanks_beasts(text):
    rows = []  # Upstream rank links use one-based array indexes, not NPC IDs.
    for line in block(text, "D.beasts = {", "\n}\n").splitlines():
        if not line.strip().startswith("{ name ="):
            continue
        name, family, level, ui_map, npc = re.search(
            r'name = "([^"]+)", family = "([^"]+)", minL = \d+, maxL = (\d+), '
            r'zone = "[^"]*", (?:map = (\d+), )?npc = (\d+)', line
        ).groups()
        coords = re.search(r'coords = \{([^}]*)\}', line)
        spots = []
        if coords and ui_map and int(ui_map) > 0:
            points = [round(float(value)*10) for value in re.findall(r'[\d.]+', coords[1])]
            for x, y in zip(points[::2], points[1::2], strict=True):
                if 0 < x < 1000 and 0 < y < 1000:
                    spots.append([int(ui_map), x, y])
                    break
        recorded = re.search(r'knowsTamed = "([^"]*)"', line)
        rows.append((int(npc), {"name": name, "family": family, "level": int(level), "spots": spots},
                     recorded[1] if recorded else ""))
    assert len(rows) >= 642  # 0.5.24 had 642 rows, later releases add beasts
    return rows


def forever_abilities(text, base_groups, confirmed=None):
    names = {group["name"]: group for group in base_groups}
    groups = {}
    for name, raw in re.findall(r'name = "([^"]+)"[^\n]+?fam = \{([^}]*)\}', block(text, "D.abilities = {", "D.ranks")):
        family = re.findall(r'"([^"]+)"', raw)
        key = names.get(name, {}).get("key") or re.sub(r"[^a-z0-9]", "", name.lower())
        groups[name] = {"key": key, "name": name, "families": [] if family == ["*"] else family,
                        "source": "tame", "ranks": []}

    indexed = hanks_beasts(text)
    current = {}
    for npc, beast, _ in indexed:
        if npc in current:
            known_maps = {spot[0] for spot in current[npc]["spots"]}
            current[npc]["spots"].extend(spot for spot in beast["spots"] if spot[0] not in known_maps)
            current[npc]["level"] = max(current[npc]["level"], beast["level"])
        else:
            current[npc] = beast

    rank_lines = block(text, "D.ranks = {", "D.families").splitlines()
    for line in rank_lines:
        if not line.strip().startswith('{ a = '):
            continue
        name, rank, level, points, source, spell, teach = re.search(
            r'a = "([^"]+)", r = (\d+), lvl = (\d+), tp = (\d+), src = "(\w+)", spell = (\d+)(?:, teach = (\d+))?', line
        ).groups()
        group = groups[name]
        data = {"rank": int(rank), "spell": int(spell), "level": int(level), "points": int(points)}
        if teach:
            data["teach"] = int(teach)
        if source == "trainer":
            group["source"] = "trainer"
        else:
            links = re.search(r'beasts = \{([^}]*)\}', line)
            data["teachers"] = sorted({indexed[i - 1][0] for i in numbers(links[1])}) if links else []
        group["ranks"].append(data)
    assert len(groups) == 31 and sum(len(group["ranks"]) for group in groups.values()) == 153

    labels = {}
    for npc, _, recorded in indexed:
        labels.setdefault(npc, set()).update(part.strip() for part in re.split(r"[,;]", recorded))
    for name, group in groups.items():
        group["ranks"].sort(key=lambda rank: rank["rank"])
        if group["source"] != "tame":
            continue
        primary = {}
        for rank in group["ranks"]:
            for npc in rank["teachers"]:
                primary.setdefault(npc, set()).add(rank["rank"])
        legacy = {rank["rank"]: rank for rank in names.get(name, {}).get("ranks", [])}
        for rank in group["ranks"]:
            number = rank["rank"]
            # Split out ambiguous modern links. Retain the explicit rank only when the beast record resolves it.
            teachers = {npc for npc in rank["teachers"] if len(primary[npc]) == 1 or f"{name} {number}" in labels[npc]}
            for npc in legacy.get(number, {}).get("teachers", []):
                beast = current.get(npc)
                if (npc not in primary and beast and 0 < beast["level"] <= 60
                        and (not group["families"] or beast["family"] in group["families"])):
                    # Positive rank links from the newer reference take precedence over the older table.
                    teachers.add(npc)
            rank["teachers"] = sorted(teachers)

    # Individually checked observations fill gaps in the versioned addon data.
    if confirmed:
        for observation in confirmed:
            if "ability" not in observation:
                continue  # an empty-spellbook conflict, handled by import_wildlife.py
            npc = observation["npc"]
            group = groups[observation["ability"]]
            if "beast" in observation:
                current[npc] = observation["beast"]
            assert npc in current
            for rank in group["ranks"]:
                teachers = set(rank["teachers"]) - {npc}
                if rank["rank"] == observation["rank"]:
                    teachers.add(npc)
                rank["teachers"] = sorted(teachers)
    return list(groups.values()), current


def gear(text):
    projectiles, bags = [], []
    for line in block(text, "local DATA = {", "local PROJECTILE_SUB").splitlines():
        row = re.search(r'\{ "(arrow|bullet)", "([^"]+)", (\d+), ([\d.]+), (\{[^}]+\}), (\d+|\{[^}]*\})', line)
        if row:
            kind, name, level, dps, source, ids = row.groups()
            if name == "Explosive Arrow":
                continue  # nobody can make, buy or find it in Forever
            if name == "Rockshard Pellets":
                ids = "11630"  # the list names an amulet
            projectiles.append({"kind": kind, "name": name, "level": int(level), "dps": float(dps),
                                "source": re.findall(r'"([^"]+)"', source), "ids": numbers(ids)})
    for line in block(text, "local BAGS = {", "local bagById").splitlines():
        row = re.search(r'\{ "(arrow|bullet)", (\d+), "([^"]+)", (\d+), (\d+), (\d+), (nil|"[^"]+"), (\{[^}]+\})', line)
        if row:
            kind, item, name, slots, haste, level, faction, source = row.groups()
            entry = {"kind": kind, "id": int(item), "name": name, "slots": int(slots), "haste": int(haste),
                     "level": int(level), "source": re.findall(r'"([^"]+)"', source)}
            if faction != "nil":
                entry["faction"] = faction.strip('"')
            bags.append(entry)
    return projectiles, bags


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path)
    parser.add_argument("--hankspets", required=True, type=Path, help="Original HanksPets 0.5.36 release ZIP")
    args = parser.parse_args()
    source_files = {"PetData.lua": "Data/PetData.lua", "PetDex.lua": "Modules/PetDex.lua",
                    "AmmoList.lua": "Modules/AmmoList.lua", "NOTICE.txt": "Data/NOTICE.txt", "LICENSE": "LICENSE"}
    inputs = {file: (args.inputs / file).read_bytes() for file in source_files}
    commit = (args.inputs / "upstream.txt").read_text().strip()
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise SystemExit("The upstream revision must be a full commit SHA.")
    dex = inputs["PetDex.lua"].decode()
    pet = inputs["PetData.lua"].decode()
    base_groups = abilities(pet, dex)
    base_beasts = teachers(pet, base_groups)
    if hashlib.sha256(args.hankspets.read_bytes()).hexdigest() != HANKS_SHA256:
        raise SystemExit("HanksPets ZIP must match the pinned 0.5.36 release.")
    with ZipFile(args.hankspets) as archive:
        hanks = archive.read("HanksPets/Data_Generated.lua")
        hanks_license = archive.read("HanksPets/LICENSE")
    facts_path = ROOT / "tools/forever_taming_facts.json"
    facts = json.loads(facts_path.read_text(encoding="utf-8"))
    groups, modern_beasts = forever_abilities(hanks.decode(), base_groups, facts)
    referenced = {npc for group in groups for rank in group["ranks"] for npc in rank.get("teachers", [])}
    groups_by_name = {group["name"]: group for group in groups}
    disputed = {}
    for fact in facts:
        if "ability" in fact and fact["rank"] is None:
            group = groups_by_name[fact["ability"]]
            disputed.setdefault(fact["npc"], []).append({"name": group["name"], "spell": group["ranks"][0]["spell"]})
    beasts = {npc: beast for npc, beast in modern_beasts.items()
              if npc in referenced or (beast["family"] in ROLE_FAMILIES and beast["spots"])}
    for npc, beast in beasts.items():
        if not beast["spots"] and npc in base_beasts and base_beasts[npc]["family"] == beast["family"]:
            beast["spots"] = base_beasts[npc]["spots"]
    ammo, bags = gear(inputs["AmmoList.lua"].decode())
    aliases = dict(re.findall(r'(\w+) = "([^"]+)"', block(dex, "local FAMILY_DE = {", "}")))
    aliases["krabbe"] = "Crab"
    assert len(groups) >= 15 and len(beasts) >= 50 and len(ammo) >= 20 and len(bags) >= 15 and aliases
    out = ["-- Generated reference. See DATA_SOURCES.md and ThirdParty/NOTICE.txt.",
           "-- SPDX-License-Identifier: GPL-3.0-or-later",
           "local _, HP = ...", "HP.Reference = {}",
           f"HP.Reference.families = {lua(aliases)}"]
    for field, rows in (("abilities", groups), ("ammo", ammo), ("bags", bags)):
        out.extend([f"HP.Reference.{field} = {{", *(f"    {lua(row)}," for row in rows), "}"])
    out.extend(["HP.Reference.teachers = {", *(f"    [{key}] = {lua(value)}," for key, value in sorted(beasts.items())), "}"])
    out.append(f"HP.Reference.disputed = {lua(disputed)}")
    (ROOT / "HunterPilot/Data").mkdir(parents=True, exist_ok=True)
    (ROOT / "HunterPilot/Data/Reference.lua").write_text("\n".join(out)+"\n", encoding="utf-8", newline="\n")
    manifest = {"repository": SOURCE, "commit": commit,
                "files": {source_files[file]: hashlib.sha256(data).hexdigest() for file, data in inputs.items()},
                "hankspets": {"release": HANKS_RELEASE, "version": "0.5.36", "client_build": "1.60.1.70425",
                              "archive_sha256": HANKS_SHA256, "license": "MIT", "copyright": "Copyright (c) 2026 Hank",
                              "files": {"Data_Generated.lua": hashlib.sha256(hanks).hexdigest(),
                                        "LICENSE": hashlib.sha256(hanks_license).hexdigest()}},
                "field_observations": [{k: value for k, value in fact.items() if k != "beast"} for fact in facts],
                "generated": {"ability_groups": len(groups), "ability_ranks": sum(len(group["ranks"]) for group in groups),
                              "teaching_beasts": len(referenced), "teaching_and_role_beasts": len(beasts),
                              "ammo_reference_rows": len(ammo), "ammo_bags": len(bags)}}
    (ROOT / "ThirdParty").mkdir(exist_ok=True)
    (ROOT / "ThirdParty/SOURCES.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf-8", newline="\n")
    # our own lines on top, then the upstream notice unchanged
    beastscout = json.loads((ROOT / "tools/sources.json").read_text(encoding="utf-8"))["BS"]
    header = ("HunterPilot's combined distribution is licensed under the GNU General Public License, version 3 (see LICENSE).\n"
              "DATA_SOURCES.md and WILDLIFE.json document the upstream releases, the imported data and their licenses.\n\n"
              "HunterPilot uses GPLv3 data from BeastScout by trevercomb, including records from Hunter's Handbook by Wood.\n"
              f"Upstream: {beastscout['repository']}/tree/{beastscout['commit']}\n\n")
    (ROOT / "ThirdParty/NOTICE.txt").write_bytes(header.encode() + inputs["NOTICE.txt"])
    (ROOT / "ThirdParty/HanksPets-LICENSE.txt").write_bytes(hanks_license)
    (ROOT / "LICENSE").write_bytes(inputs["LICENSE"])
    print(manifest["generated"])


if __name__ == "__main__":
    main()
