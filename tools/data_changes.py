"""What the last data update changed, for the pull request and the release.

    python tools/data_changes.py summary    # Markdown summary; exit code 3 when no data file changed
    python tools/data_changes.py plausible  # exit code 1 (with reasons) when a lot went missing
    python tools/data_changes.py release    # next patch version in the TOC, release notes, prints the version

Compares ThirdParty/WILDLIFE.json and the generated data files with the last commit (git HEAD).
"""
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
DATA = ["HunterPilot/Data/Wildlife.lua", "HunterPilot/Data/Reference.lua", "HunterPilot/Data/AttackSpeed.lua"]
TOC = ROOT / "HunterPilot/HunterPilot.toc"
LABELS = {
    "npc_variants": "Wildtiere",
    "with_abilities": "mit bekannten Fähigkeiten",
    "observed_ranks": "Ränge aus echten Zähmungen",
    "confirmed_empty": "bestätigt ohne Fähigkeit",
    "unknown_abilities": "Fähigkeiten noch offen",
    "maps": "Karten",
    "with_spawns": "mit Spawnpunkten aus ForeverDB",
    "spawn_points": "Spawnpunkte",
}


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True, check=True).stdout


def manifests():
    old = json.loads(git("show", "HEAD:ThirdParty/WILDLIFE.json"))
    new = json.loads((ROOT / "ThirdParty/WILDLIFE.json").read_text(encoding="utf-8"))
    return old, new


def summary():
    changed = [path for path in DATA if git("diff", "--name-only", "--", path).strip()]
    if not changed:
        return None
    old, new = manifests()
    lines = ["| | vorher | jetzt |", "|---|---|---|"]
    for key, label in LABELS.items():
        before, after = old["coverage"].get(key, 0), new["coverage"].get(key, 0)
        lines.append(f"| {label} | {before} | {after} |")
    for key, label in (("beasts", "Angriffstempo bekannt"), ("measured_on_tame", "davon an Zähmungen gemessen")):
        lines.append(f"| {label} | {old['attack_speed'].get(key, 0)} | {new['attack_speed'].get(key, 0)} |")
    sources = []
    for name in ("TSL", "FHP", "BS", "HHT", "FDB"):
        a, b = old.get(name, {}).get("commit"), new.get(name, {}).get("commit")
        if a and b and a != b:
            repo = new[name]["repository"]
            sources.append(f"- {name}: [{a[:7]} … {b[:7]}]({repo}/compare/{a}...{b})")
    return "\n".join(lines + ([""] + ["Neue Quellstände:"] + sources if sources else []))


def plausible():
    old, new = manifests()
    reasons = []
    for key in ("npc_variants", "with_abilities", "observed_ranks", "maps"):
        before, after = old["coverage"].get(key, 0), new["coverage"].get(key, 0)
        if after < before * 0.95:
            reasons.append(f"{LABELS[key]}: {before} -> {after}")
    before, after = old["coverage"].get("spawn_points", 0), new["coverage"].get("spawn_points", 0)
    if after < before * 0.8:
        reasons.append(f"Spawnpunkte: {before} -> {after}")
    for key in ("food_vendors", "ammo_vendor_locations"):
        if new.get(key, 0) < old.get(key, 0) * 0.9:
            reasons.append(f"{key}: {old.get(key)} -> {new.get(key)}")
    return reasons


def release():
    text = TOC.read_text(encoding="utf-8")
    current = re.search(r"^## Version: *(\d+)\.(\d+)\.(\d+)", text, re.M)
    version = f"{current[1]}.{current[2]}.{int(current[3]) + 1}"
    TOC.write_text(text.replace(current[0], f"## Version: {version}", 1), encoding="utf-8", newline="\n")
    notes = ROOT / f"docs/RELEASE_{version}.md"
    notes.write_text(f"## HunterPilot {version}\n\n"
                     "Aktualisierte Tierdaten aus den Quellen in DATA_SOURCES.md: Fundorte, Fähigkeitsränge aus "
                     "Zähmungen und Angriffstempo.\n\n" + (summary() or "") + "\n", encoding="utf-8", newline="\n")
    return version


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else "summary"
    if command == "summary":
        text = summary()
        if text is None:
            sys.exit(3)
        print(text)
    elif command == "plausible":
        reasons = plausible()
        print("\n".join(reasons))
        sys.exit(1 if reasons else 0)
    elif command == "release":
        print(release())
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
