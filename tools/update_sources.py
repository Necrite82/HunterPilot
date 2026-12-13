"""Fetch the wildlife sources at the revisions in tools/sources.json and rebuild the data files.

    python tools/update_sources.py            # rebuild from the pinned revisions
    python tools/update_sources.py --latest   # move every GitHub source to its newest commit first

Runs import_reference.py, import_wildlife.py and import_speed.py in that order. HanksPets stays on the
release pinned in import_reference.py; a newer release on CurseForge is only reported, because its data
format has changed between releases before and needs a look by hand.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "tools/sources.json"
# file name in the import folder -> path in the upstream repository
WILDLIFE_FILES = {
    "TSL": ["LICENSE", "data/NPCs.lua", "src/data.lua", "data/Abilities.lua"],
    "FHP": ["LICENSE", "tools/data.json", "tools/eigene/eigene-melder.json", "tools/eigene/beobachtungen.json"],
    "BS": ["Handbook.lua", "Community.lua"],
    "FDB": ["ForeverDB/LICENSE-DATA.txt"],  # plus every ForeverDB/ForeverDB*.lua data file, see below
}
HHT_FILES = {"PetData.lua": "Data/PetData.lua", "PetDex.lua": "Modules/PetDex.lua", "AmmoList.lua": "Modules/AmmoList.lua",
             "NOTICE.txt": "Data/NOTICE.txt", "LICENSE": "LICENSE"}
HHT_WILDLIFE = ["Data/FoodVendorData.lua", "Data/PetFamilyData.lua", "Data/AmmoVendorData.lua"]


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=True).stdout.strip()


def latest_commit(repository):
    return git("ls-remote", repository, "HEAD").split()[0]


def checkout(repository, commit, target, only=None):
    """A checkout of one commit; with only, just that folder (ForeverDB keeps a lot of raw data next to it)."""
    git("clone", "--quiet", "--config", "core.autocrlf=false", "--filter=blob:none", "--no-checkout", repository, str(target))
    if only:
        git("sparse-checkout", "set", only, cwd=target)
    git("checkout", "--quiet", commit, cwd=target)
    return target


def latest_hankspets(project):
    url = f"https://api.cfwidget.com/{project}"
    try:
        with urllib.request.urlopen(url, timeout=30) as response:
            data = json.load(response)
        newest = (data.get("files") or [{}])[0]
        return newest.get("id"), newest.get("display")
    except (OSError, ValueError):
        return None, None


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--latest", action="store_true", help="move the GitHub sources to their newest commit")
    parser.add_argument("--summary", type=Path, help="write a Markdown summary of what changed")
    args = parser.parse_args()
    sources = json.loads(SOURCES.read_text(encoding="utf-8"))
    before = {name: entry.get("commit") for name, entry in sources.items()}
    if args.latest:
        for name, entry in sources.items():
            if "repository" in entry:
                entry["commit"] = latest_commit(entry["repository"])
        SOURCES.write_text(json.dumps(sources, indent=2) + "\n", encoding="utf-8", newline="\n")

    with tempfile.TemporaryDirectory() as temp:
        temp = Path(temp)
        repos = {name: checkout(entry["repository"], entry["commit"], temp / name, "ForeverDB" if name == "FDB" else None)
                 for name, entry in sources.items() if "repository" in entry}
        hanks = sources["HanksPets"]
        archive = temp / "HanksPets.zip"
        urllib.request.urlretrieve(
            f"https://www.curseforge.com/api/v1/mods/{hanks['project']}/files/{hanks['file']}/download", archive)

        reference = temp / "reference"
        reference.mkdir()
        for name, upstream in HHT_FILES.items():
            shutil.copy(repos["HHT"] / upstream, reference / name)
        (reference / "upstream.txt").write_text(sources["HHT"]["commit"] + "\n")

        wildlife = temp / "wildlife"
        wildlife.mkdir()
        for source, files in WILDLIFE_FILES.items():
            for upstream in files:
                shutil.copy(repos[source] / upstream, wildlife / f"{source}-{upstream.replace('/', '-')}")
        for path in sorted((repos["FDB"] / "ForeverDB").glob("ForeverDB*.lua")):
            if path.name != "ForeverDB_API.lua":
                shutil.copy(path, wildlife / f"FDB-ForeverDB-{path.name}")
        for upstream in HHT_WILDLIFE:
            shutil.copy(repos["HHT"] / upstream, wildlife / upstream.replace("/", "-"))

        python = sys.executable
        tools = ROOT / "tools"
        subprocess.run([python, tools / "import_reference.py", reference, "--hankspets", archive], check=True)
        subprocess.run([python, tools / "import_wildlife.py", wildlife, archive], check=True)
        subprocess.run([python, tools / "import_speed.py", repos["TSL"], repos["BS"], archive], check=True)

    newest_id, newest_name = latest_hankspets(hanks["project"])
    lines = []
    for name, entry in sources.items():
        if "repository" in entry and before[name] != entry["commit"]:
            lines.append(f"- **{name}**: [{before[name][:7]}...{entry['commit'][:7]}]"
                         f"({entry['repository']}/compare/{before[name]}...{entry['commit']})")
    if newest_id and newest_id != hanks["file"]:
        lines.append(f"- **HanksPets**: {newest_name} is out (pinned {hanks['version']}); update by hand.")
    print("\n".join(lines) or "No source changed.")
    if args.summary:
        args.summary.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
