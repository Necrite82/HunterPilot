"""Build or verify the install ZIP from the TOC and the notices."""
import argparse
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "HunterPilot"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    toc = ADDON / "HunterPilot.toc"
    lines = toc.read_text(encoding="utf-8").splitlines()
    version = next(line.split(":", 1)[1].strip() for line in lines if line.startswith("## Version:"))
    dist = ROOT / "dist"
    archive = dist / f"HunterPilot-{version}.zip"
    modules = {line.strip().replace("\\", "/"): ADDON / line.strip().replace("\\", "/")
               for line in lines if line.strip() and not line.startswith("#")}
    modules[toc.name] = toc
    modules["Bindings.xml"] = ADDON / "Bindings.xml"  # read by the game without a TOC line
    for path in sorted((ADDON / "Media").rglob("*")):
        if path.is_file():
            modules[path.relative_to(ADDON).as_posix()] = path
    for name in ("LICENSE", "DATA_SOURCES.md", "ThirdParty/NOTICE.txt", "ThirdParty/SOURCES.json", "ThirdParty/HanksPets-LICENSE.txt",
                 "tools/forever_taming_facts.json", "tools/tamed_ranks.json", "ThirdParty/WILDLIFE.json", "ThirdParty/TSL-LICENSE.txt",
                 "ThirdParty/FHP-LICENSE.txt", "ThirdParty/Tamed-LICENSE.txt", "ThirdParty/FDB-LICENSE.txt", "ThirdParty/WOWSIMS-LICENSE.txt"):
        modules[name] = ROOT / name
    entries = {}
    for name, path in modules.items():
        data = path.read_bytes()
        if path.suffix not in (".tga", ".ttf"):
            data = data.replace(b"\r\n", b"\n")
        entries[f"HunterPilot/{name}"] = data
    if not args.check:
        dist.mkdir(exist_ok=True)
        with ZipFile(archive, "w", compression=ZIP_DEFLATED) as output:
            for name, data in sorted(entries.items()):
                info = ZipInfo(name, (2026, 11, 21, 0, 0, 0))
                info.compress_type = ZIP_DEFLATED
                info.external_attr = 0o644 << 16
                output.writestr(info, data)
    with ZipFile(archive) as output:
        assert output.testzip() is None
        assert set(output.namelist()) == set(entries)
        for name, data in entries.items():
            assert output.read(name) == data, name
    print(f"PASS: {archive.name}, {len(entries)} files match the source")


if __name__ == "__main__":
    main()
