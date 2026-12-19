"""Assemble local 2.6.0-preview.2.1 distribution archives from a clean Godot export.

Run from the repository root with Python 3.9 or later. Uses only the standard
library. The script performs no network operations and grants no license.
"""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
NAME = "WhiteCorridor-2.6.0-preview.2.1"
DOCS = (
    "PREVIEW.zh-CN.md", "net-preview-2.1.csv", "net-preview-2.csv", "net-preview-1.csv", "vehicles.csv", "性能对比-2.2.csv", "说明与史料.md", "优化与实测.md", "自由作战实测.csv", "战区实测.csv",
    "版本交替实测.csv", "战场性能采样.csv", "长局实测.csv",
)
LEGAL = ("Anton-OFL.txt", "NotoSansSC-OFL.txt", "Godot.txt", "Godot-ThirdParty.txt")
ASSET_TYPES = {".gd", ".gdshader", ".uid", ".tscn", ".scn", ".tres", ".res",
               ".wav", ".ogg", ".png", ".svg", ".import"}
TOOL_TYPES = {".json", ".py", ".gd", ".ps1", ".md"}
EXCLUDE = {".godot", ".import", "__pycache__", "deps", "trailer", ".venv"}


def common():
    yield ROOT / "NOTICE.md"
    for name in DOCS:
        yield ROOT / "docs" / name
    for name in LEGAL:
        yield ROOT / "legal" / name
    for name in ("LICENSE", "LICENSE.txt", "LICENSE.md", "ASSET-LICENSE.md"):
        if (ROOT / name).is_file():
            yield ROOT / name


def sources():
    yield from common()
    for name in (".gitignore", ".gitattributes", "README.md", "README.zh-CN.md", "game/project.godot",
                 "game/export_presets.cfg", "tools/Anton-Regular.ttf",
                 "tools/macos/WhiteCorridor.svg", "tools/macos/START-HERE.txt", "tools/windows/Stable.cs",
                 "tools/windows/启动说明.txt", "tools/windows/itch.toml"):
        yield ROOT / name
    for folder, extensions in (
        ("game", ASSET_TYPES), ("tools", TOOL_TYPES),
        ("docs", {".md", ".jpg", ".gif", ".webp", ".png"}),
    ):
        for path in sorted((ROOT / folder).rglob("*")):
            relative = path.relative_to(ROOT)
            if EXCLUDE.intersection(relative.parts) or any(s.startswith(".") for s in relative.parts):
                continue
            if folder == "docs" and relative.relative_to("docs").as_posix() in DOCS:
                continue
            if path.is_file() and path.suffix.lower() in extensions:
                yield path


def archive(output, files):
    """Stream a deterministic archive, then verify its CRC and entry list."""
    tmp = output.with_suffix(".zip.tmp")
    with ZipFile(tmp, "w", compression=ZIP_DEFLATED) as z:
        for label, path in sorted(files.items()):
            if not path.is_file() or path.resolve() != path:
                raise ValueError(f"Missing file or link: {path}")
            info = ZipInfo(label, (2026, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=6)
    with ZipFile(tmp) as z:
        if z.testzip() is not None or sorted(z.namelist()) != sorted(files):
            raise RuntimeError(f"Failed to verify {tmp}")
    tmp.replace(output)
    print(output.name, len(files), "files")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--source-only", action="store_true", help="create only the source archive")
    args = parser.parse_args()
    BUILD.mkdir(exist_ok=True)
    binaries = []
    if not args.source_only:
        exe = BUILD / "WhiteCorridor.exe"
        if not exe.is_file():
            parser.error("Export Windows Desktop to build/WhiteCorridor.exe first.")
        # Stage only the current executable and documented release files.
        stable = BUILD / "WhiteCorridor-Stable.exe"
        if not stable.is_file():
            parser.error("Compile tools/windows/Stable.cs before packaging. See docs/BUILD.zh-CN.md.")
        files = {f"{NAME}/WhiteCorridor.exe": exe,
                 f"{NAME}/WhiteCorridor-Stable.exe": stable,
                 f"{NAME}/启动说明.txt": ROOT / "tools/windows/启动说明.txt"}
        for path in common():
            folder = "licenses/" if path.parent == ROOT / "legal" else ""
            files[f"{NAME}/{folder}{path.name}"] = path
        release = BUILD / f"{NAME}.zip"
        archive(release, files)
        binaries = [exe, stable, release]
    source = BUILD / f"{NAME}-Source.zip"
    archive(source, {p.relative_to(ROOT).as_posix(): p for p in sources()})
    manifest = BUILD / ("SHA256SUMS-source.txt" if args.source_only else "SHA256SUMS.txt")
    lines = [f"{sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in [*binaries, source]]
    manifest.write_bytes("".join(lines).encode("utf-8"))
    print(manifest.name)


if __name__ == "__main__":
    main()
