"""Rebuild the standalone local edition from the supplied macOS beta and game/."""
import argparse
import hashlib
import io
import plistlib
import shutil
import struct
import subprocess
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
APP = HERE.parent / 'White Corridor Beta.app'
BACKUP = HERE / 'build/original' / APP.name
ORIGINAL = BACKUP if BACKUP.exists() else APP
ORIGINAL_SHA256 = '1b839804e8ce67140e11d137f075b4e1b4af043f75bcf6612bfb2a41fe021282'
BINARY = 'White Corridor Beta'
PCK = Path('Contents/Resources') / (BINARY + '.pck')


def read32(s):
    return struct.unpack('<I', s.read(4))[0]


def resources():
    if hashlib.sha256((ORIGINAL / PCK).read_bytes()).hexdigest() != ORIGINAL_SHA256:
        raise ValueError('Expected the original v2.5.0-beta.3 macOS resource pack')
    with (ORIGINAL / PCK).open('rb') as s:
        header = s.read(112)
        if struct.unpack_from('<4s5IQ', header) != (b'GDPC', 3, 4, 5, 1, 2, 112):
            raise ValueError('Expected White Corridor macOS 2.5.0-beta.3, Godot 4.5.1')
        s.seek(struct.unpack_from('<Q', header, 32)[0])
        entries = {}
        for _ in range(read32(s)):
            name = s.read(read32(s)).rstrip(b'\0').decode()
            offset, size, digest, flags = struct.unpack('<QQ16sI', s.read(36))
            assert not flags
            entries[name] = (112 + offset, size)
        result = {}
        for name, (offset, size) in entries.items():
            s.seek(offset)
            result[name] = s.read(size)
        return header, result


def configure(data, test):
    settings = {
        'application/config/name': '白色走廊 · 海峡篇',
        'application/config/name.macos': '白色走廊 · 海峡篇',
        'application/config/custom_user_dir_name': 'WhiteCorridor44_Straits' + ('_Test' if test else ''),
        'application/config/version': '2.5.0-b3 · S3',
    }
    src = io.BytesIO(data)
    out = io.BytesIO()
    out.write(src.read(8))
    for _ in range(struct.unpack_from('<I', data, 4)[0]):
        key = src.read(read32(src))
        value = src.read(read32(src))
        if key.decode() in settings:
            text = settings.pop(key.decode()).encode()
            value = struct.pack('<II', 4, len(text)) + text + bytes(-len(text) % 4)
        for buf in (key, value):
            out.write(struct.pack('<I', len(buf)))
            out.write(buf)
    assert not settings
    return out.getvalue()


def pack(dest, test):
    header, files = resources()
    files['project.binary'] = configure(files['project.binary'], test)
    for path in (HERE / 'game').rglob('*'):
        if '.godot' in path.parts or not path.is_file() or path.suffix not in ('.gd', '.gdshader', '.res', '.scn', '.tscn', '.mp3', '.bin'):
            continue
        name = path.relative_to(HERE / 'game').as_posix()
        if name.endswith(('.gd', '.tscn')):
            files.pop(name + '.remap', None)
            files.pop(name + 'c', None)
        files[name] = path.read_bytes()
    if test:
        for path in (HERE / 'tools/tests').glob('*.gd'):
            files['tests/' + path.name] = path.read_bytes()
    entries = []
    with dest.open('wb') as out:
        out.write(header)
        for key, content in sorted(files.items()):
            name = key.encode()
            name += bytes(-len(name) % 4)
            entries.append(struct.pack('<I', len(name)) + name + struct.pack(
                '<QQ16sI', out.tell()-112, len(content), hashlib.md5(content).digest(), 0))
            out.write(content)
            out.write(bytes(-out.tell() % 16))
        start = out.tell()
        out.write(struct.pack('<I', len(entries)))
        out.writelines(entries)
        out.seek(32)
        out.write(struct.pack('<Q', start))
    print(dest, len(entries), 'resources')


def build(stage):
    """Build an independent bundle, validate its signature, then run all arenas."""
    shutil.copytree(ORIGINAL, stage, copy_function=shutil.copyfile)
    engine = stage / 'Contents/MacOS' / BINARY
    engine.chmod(0o755)
    plist = stage / 'Contents/Info.plist'
    info = plistlib.loads(plist.read_bytes())
    info.update(CFBundleName='白色走廊 · 海峡篇', CFBundleDisplayName='白色走廊 · 海峡篇',
                CFBundleIdentifier='io.github.donkeyking01.whitecorridor.straits')
    plist.write_bytes(plistlib.dumps(info))
    pack(stage / PCK, False)
    subprocess.run(['codesign', '--force', '--sign', '-', '--timestamp=none', str(stage)], check=True)
    subprocess.run(['codesign', '--verify', '--strict', str(stage)], check=True)
    test = subprocess.run([str(engine), '--headless', '--audio-driver', 'Dummy',
                           '--fixed-fps', '60', '--', '--verify-assets'],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          timeout=120, text=True)
    print(test.stdout)
    if (test.returncode or 'ERROR:' in test.stdout or 'Verified profiles 36' not in test.stdout
            or test.stdout.count('Arena loaded |') != 10):
        raise RuntimeError('Asset verification failed. Local app unchanged.')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--test-pack', type=Path)
    parser.add_argument('--install', action='store_true', help='Back up the current app and install beside archipelago/')
    args = parser.parse_args()
    if args.test_pack:
        pack(args.test_pack, True)
        return
    root = HERE / 'build'
    root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        stage = Path(tmp) / APP.name
        build(stage)
        if not args.install:
            dst = root / '白色走廊 · 海峡篇.app'
            if dst.exists():
                raise FileExistsError(dst)
            stage.rename(dst)
            print(dst)
            return
        # Preserve the entire prior bundle. Do not modify an existing backup.
        dst = BACKUP if not BACKUP.exists() else root / str(time.time_ns()) / APP.name
        dst.parent.mkdir(exist_ok=True, parents=True)
        if dst.exists() or APP.is_symlink():
            raise FileExistsError(dst)
        APP.rename(dst)
        try:
            stage.rename(APP)
        except BaseException:
            dst.rename(APP)
            raise
        print('Previous:', dst, 'Installed:', APP)


if __name__ == '__main__':
    main()
