"""Build the narrow HunterPilot reference from the pinned Hamingway's HunterTools inputs."""
import argparse
import hashlib
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://github.com/x1ndlmeister-create/HamingwaysHunterTools-Forever"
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


def gear(text):
    projectiles, bags = [], []
    for line in block(text, "local DATA = {", "local PROJECTILE_SUB").splitlines():
        row = re.search(r'\{ "(arrow|bullet)", "([^"]+)", (\d+), ([\d.]+), (\{[^}]+\}), (\d+|\{[^}]*\})', line)
        if row:
            kind, name, level, dps, source, ids = row.groups()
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
    args = parser.parse_args()
    source_files = {"PetData.lua": "Data/PetData.lua", "PetDex.lua": "Modules/PetDex.lua",
                    "AmmoList.lua": "Modules/AmmoList.lua", "NOTICE.txt": "Data/NOTICE.txt", "LICENSE": "LICENSE"}
    inputs = {file: (args.inputs / file).read_bytes() for file in source_files}
    commit = (args.inputs / "upstream.txt").read_text().strip()
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise SystemExit("The upstream revision must be a full commit SHA.")
    dex = inputs["PetDex.lua"].decode()
    pet = inputs["PetData.lua"].decode()
    groups = abilities(pet, dex)
    beasts = teachers(pet, groups)
    ammo, bags = gear(inputs["AmmoList.lua"].decode())
    aliases = dict(re.findall(r'(\w+) = "([^"]+)"', block(dex, "local FAMILY_DE = {", "}")))
    assert len(groups) >= 15 and len(beasts) >= 50 and len(ammo) >= 20 and len(bags) >= 15 and aliases
    out = ["-- Generated reference. See DATA_SOURCES.md and ThirdParty/NOTICE.txt.",
           "-- SPDX-License-Identifier: GPL-3.0-or-later",
           "local _, HP = ...", "HP.Reference = {}",
           f"HP.Reference.families = {lua(aliases)}"]
    for field, rows in (("abilities", groups), ("ammo", ammo), ("bags", bags)):
        out.extend([f"HP.Reference.{field} = {{", *(f"    {lua(row)}," for row in rows), "}"])
    out.extend(["HP.Reference.teachers = {", *(f"    [{key}] = {lua(value)}," for key, value in sorted(beasts.items())), "}"])
    (ROOT / "HunterPilot/Data").mkdir(parents=True, exist_ok=True)
    (ROOT / "HunterPilot/Data/Reference.lua").write_text("\n".join(out)+"\n", encoding="utf-8", newline="\n")
    manifest = {"repository": SOURCE, "commit": commit,
                "files": {source_files[file]: hashlib.sha256(data).hexdigest() for file, data in inputs.items()},
                "generated": {"ability_groups": len(groups), "teaching_and_role_beasts": len(beasts),
                              "ammo_reference_rows": len(ammo), "ammo_bags": len(bags)}}
    (ROOT / "ThirdParty").mkdir(exist_ok=True)
    (ROOT / "ThirdParty/SOURCES.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf-8", newline="\n")
    (ROOT / "ThirdParty/NOTICE.txt").write_bytes(inputs["NOTICE.txt"])
    (ROOT / "LICENSE").write_bytes(inputs["LICENSE"])
    print(manifest["generated"])


if __name__ == "__main__":
    main()
