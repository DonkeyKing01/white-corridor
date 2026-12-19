"""Make a Mac release from Godot's exported ZIP, preserving the executable bit.

Run at the project root after exporting the macOS preset. With --rcodesign,
re-sign the bundle in a temporary directory using the specified rcodesign binary.
"""
import argparse
import hashlib
import plistlib
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "build"
NAME = "WhiteCorridor-2.6.0"


def build():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rcodesign", type=Path, help="Path to apple-codesign rcodesign")
    args = parser.parse_args()
    src = BUILD / "WhiteCorridor-macOS.zip"
    out = BUILD / f"{NAME}-macOS-Universal.zip"
    tmp = out.with_suffix(".zip.tmp")
    app = "White Corridor Preview.app"
    with TemporaryDirectory() as td, ZipFile(src) as raw:
        root = Path(td)
        info = plistlib.loads(raw.read(f"{app}/Contents/Info.plist"))
        exe = f"{app}/Contents/MacOS/{info['CFBundleExecutable']}"
        names = [n for n in raw.namelist() if not n.endswith("/")]
        if any(not n.startswith(app + "/") or ".." in n.split("/") for n in names):
            raise ValueError("Unexpected app archive layout")
        raw.extractall(root)
        (root / exe).chmod(0o755)
        if args.rcodesign:
            config = root / "signing.toml"
            config.write_text("", encoding="utf-8")
            subprocess.run([str(args.rcodesign.resolve()), "sign", "--config-file", str(config),
                            "--code-signature-flags", "runtime", str(root/app)], check=True)
        files = {p.relative_to(root).as_posix():p for p in (root / app).rglob("*") if p.is_file()}
        files["先读我.txt"] = Path(__file__).with_name("START-HERE.txt")
        for item in ("NOTICE.md", "PREVIEW.zh-CN.md", "车辆数据来源.md", "车辆机动实测.md"):
            files[item] = ROOT / item
        for path in (ROOT / "legal").rglob("*"):
            if path.is_file():
                files[path.relative_to(ROOT).as_posix()] = path
        with ZipFile(tmp, "w") as result:
            for name, path in sorted(files.items()):
                zi = ZipInfo(name, date_time=(2026, 12, 17, 0, 0, 0))
                zi.create_system = 3
                zi.external_attr = (0o100755 if name == exe else 0o100644) << 16
                result.writestr(zi, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=6)
    with ZipFile(tmp) as test:
        if test.testzip() is not None or not (test.getinfo(exe).external_attr >> 16 & 0o111):
            raise ValueError("Archive failed verification")
    tmp.replace(out)
    checksum = hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_name(out.name + ".sha256").write_bytes(f"{checksum}  {out.name}\n".encode())
    print(out.name, out.stat().st_size, checksum)


if __name__ == "__main__":
    build()
