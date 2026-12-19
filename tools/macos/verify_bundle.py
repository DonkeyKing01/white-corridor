"""Read-only static White Corridor 2.6.0 checks. Does not evaluate Apple trust or launch the game."""
import hashlib
import plistlib
import stat
import struct
import sys
from pathlib import PurePosixPath
from zipfile import ZipFile


def need(ok, what):
    if not ok:
        raise ValueError(what)


def pck(data):
    magic, fmt, major, minor, patch, flags, base, idx = struct.unpack_from("<4s5IQQ", data)
    need((magic, fmt, major, minor, patch) == (b"GDPC", 3, 4, 5, 1), "Expected Godot 4.5.1 PCK v3")
    need(0 < base <= idx < len(data) and not flags & 1, "Invalid pack directory")
    count, = struct.unpack_from("<I", data, idx)
    view, names, off = memoryview(data), set(), idx + 4
    for _ in range(count):
        n, = struct.unpack_from("<I", view, off)
        name = data[off + 4:off + 4 + n].rstrip(b"\0").decode()
        off += 4 + n
        start, size, expected, entry_flags = struct.unpack_from("<QQ16sI", view, off)
        off += 36
        need(name and name not in names and not entry_flags and base + start + size <= idx, "PCK entry: " + name)
        names.add(name)
        need(hashlib.md5(view[base + start:base + start + size]).digest() == expected, "PCK MD5: " + name)
    required = {"project.binary", "fonts/FieldBold.res", "fonts/FieldBook.res",
                "vehicle/patina.res", "audio/theme.wav.import",
                "catalog.gdc", "hangar.gdc", "convoy.gdc", "scouting.gdc", "condition.gdc",
                "unit.gdc", "instruments.gdc", "hud/medical.svg.import", "hud/repair.svg.import",
                "hud/fire.svg.import", "bespoke.gdc", "atelier.gdc", "vehicle/patina.gdshader",
                "crew.gdc", "structures.gdc", "collapse.gdc", "audio/crew/breach.wav.import", "audio/crew/ram.wav.import", "crew_lines.gdc", "audio/crew/go.wav.import", "audio/crew/left.wav.import",
                "audio/machine/ap.wav.import", "audio/machine/he.wav.import"}
    need(sum(n.startswith("audio/crew/") and n.endswith(".wav.import") for n in names) == 63, "Incomplete crew")
    need(sum(n.startswith("audio/machine/") and n.endswith(".wav.import") for n in names) == 16, "Incomplete foley")
    required.update(a + "/terrain.scn" for a in "valley eastern pass timber desert pacific bocage".split())
    need(required <= names, f"Missing assets: {required - names}")
    need({"main.gd", "main.gdc"} & names and any(n.endswith("main.scn") or n == "main.tscn" for n in names),
         "Missing entry scene or script")
    need(any(n.endswith(".sample") for n in names), "Missing audio samples")
    print(f"PCK v{fmt} Godot {major}.{minor}.{patch}: {count} resource checksums OK, all seven terrains present")


def signatures(image, pos, size, special):
    sig = image[pos:pos + size]
    magic, length, count = struct.unpack_from(">3I", sig)
    need(magic == 0xFADE0CC0 and length <= len(sig) == size, "Invalid embedded signature")
    entries = [struct.unpack_from(">2I", sig, 12 + k * 8) for k in range(count)]
    index = dict(entries)
    need(0 in index, "Missing primary CodeDirectory")
    if len(index) != count:
        # Godot 4.5.1's built-in ad hoc signer may put both SHA-256 and SHA-1 in slot zero.
        need([slot for slot, _ in entries].count(0) == 2 and len(index) == count - 1,
             "Unexpected repeated signature slot")
        print("  Note: Godot has two primary CodeDirectories in slot 0. Verifying both separately.")
    for i in (2, 5, 7):  # requirements, entitlements, DER entitlements
        if i in index:
            off = index[i]
            n, = struct.unpack_from(">I", sig, off + 4)
            need(n >= 8 and off + n <= length, f"Invalid embedded slot {i}")
            special[i] = sig[off:off + n]
    hashes_seen = set()
    for slot, offset in entries:
        if slot != 0 and not 0x1000 <= slot <= 0x1005:
            continue
        magic, length_cd, version, flags, hashes, ident, ns, nc, limit, hs, typ, _, shift = \
            struct.unpack_from(">9I4B", sig, offset)
        need(magic == 0xFADE0C02 and offset + length_cd <= length, "Malformed CodeDirectory")
        need(typ not in hashes_seen, "Duplicate signature hash type")
        hashes_seen.add(typ)
        cd = sig[offset:offset + length_cd]
        if version >= 0x20300 and limit == 0xFFFFFFFF:
            limit, = struct.unpack_from(">Q", cd, 56)
        algo = {1: "sha1", 2: "sha256", 3: "sha256", 4: "sha384"}[typ]
        page = (1 << shift) if shift else limit
        need(hs == (20 if typ == 3 else hashlib.new(algo).digest_size), "Wrong hash size")
        need(limit == pos and 0 < limit and nc == (limit + page - 1) // page, "Coverage mismatch")
        need(ns * hs <= hashes and hashes + nc * hs <= len(cd), "Invalid CodeDirectory hash offsets")
        for i in range(nc):
            digest = hashlib.new(algo, image[i * page:min(limit, (i + 1) * page)]).digest()[:hs]
            need(digest == cd[hashes + i * hs:hashes + (i + 1) * hs], f"Code page hash mismatch at {i}")
        for i, payload in special.items():
            need(i <= ns and hashlib.new(algo, payload).digest()[:hs] == cd[hashes - i * hs:hashes - (i - 1) * hs],
                 f"Signature special slot {i} differs")
        identity = bytes(cd[ident:hashes]).split(b"\0", 1)[0].decode()
        print(f"  {algo}, {nc} signed pages OK, id={identity}, ad hoc={bool(flags & 2)}, "
              f"cdhash={hashlib.new(algo, cd).hexdigest()[:40]}")


def macho(data, special):
    magic, n = struct.unpack_from(">II", data)
    need(magic in (0xCAFEBABE, 0xCAFEBABF) and n == 2, "Expected dual-architecture universal binary")
    fat = ">5I" if magic == 0xCAFEBABE else ">IIQQII"
    cpus = {0x01000007: "x86_64", 0x0100000C: "arm64"}
    for k in range(n):
        cpu, _, off, size, align, *_ = struct.unpack_from(fat, data, 8 + k * struct.calcsize(fat))
        need(cpu in cpus and align <= 31 and off % (1 << align) == 0 and off + size <= len(data), "Invalid slice")
        image = memoryview(data)[off:off + size]
        tag, cputype, _, kind, commands, total = struct.unpack_from("<6I", image)
        need(tag == 0xFEEDFACF and cputype == cpu and kind == 2, "Invalid 64-bit executable")
        pos, signed = 32, False
        print(f"{cpus.pop(cpu)}: {size:,} bytes")
        for _ in range(commands):
            cmd, length = struct.unpack_from("<II", image, pos)
            need(8 <= length <= 32 + total - pos, "Invalid load command")
            if cmd == 0x1D:
                sigpos, sigsize = struct.unpack_from("<II", image, pos + 8)
                signatures(image, sigpos, sigsize, special)
                signed = True
            if cmd in (0x24, 0x32):  # LC_VERSION_MIN_MACOSX, LC_BUILD_VERSION
                if cmd == 0x32:
                    need(struct.unpack_from("<I", image, pos + 8)[0] == 1, "Wrong build platform")
                target, = struct.unpack_from("<I", image, pos + (12 if cmd == 0x32 else 8))
                print(f"  Mach-O deployment target {target >> 16}.{target >> 8 & 255}.{target & 255}")
            pos += length
        need(pos == 32 + total and signed, "Missing LC_CODE_SIGNATURE or malformed load commands")


def verify(path):
    with ZipFile(path) as z:
        names = z.namelist()
        need(len(set(names)) == len(names) and z.testzip() is None, "Duplicate ZIP entries or CRC error")
        for name in names:
            p = PurePosixPath(name)
            need(not p.is_absolute() and ".." not in p.parts and "\\" not in name, "Invalid ZIP path")
        (info,) = [n for n in names if n.endswith(".app/Contents/Info.plist")]
        prefix = info[:-len("Info.plist")]
        raw_info = z.read(info)
        meta = plistlib.loads(raw_info)
        need(meta["CFBundlePackageType"] == "APPL" and meta["CFBundleIdentifier"], "Invalid Info.plist")
        need(meta["CFBundleShortVersionString"] == meta["CFBundleVersion"] == "2.6.0", "Check bundle version")
        need(meta["CFBundleIdentifier"] == "local.whitecorridor.tailpreview", "Wrong preview ID")
        need(meta.get("NSLocalNetworkUsageDescription"), "Missing network usage description")
        need(meta["CFBundleExecutable"] == "White Corridor Preview", "Executable name mismatch")
        exe = prefix + "MacOS/" + meta["CFBundleExecutable"]
        mode = z.getinfo(exe).external_attr >> 16
        need(z.getinfo(exe).create_system == 3 and stat.S_ISREG(mode) and mode & stat.S_IXUSR and mode & stat.S_IRUSR, f"Bad executable mode: {mode:o}")
        print(f"ZIP CRC OK, {len(names)} entries, {exe} mode {mode:o}")
        print(meta["CFBundleIdentifier"], meta["CFBundleShortVersionString"], "minimum",
              meta.get("LSMinimumSystemVersionByArchitecture", meta.get("LSMinimumSystemVersion")))
        raw_seal = z.read(prefix + "_CodeSignature/CodeResources")
        seals = plistlib.loads(raw_seal)["files2"]
        (pack,) = [n for n in names if n.startswith(prefix + "Resources/") and n.endswith(".pck")]
        data = z.read(pack)
        need("hash2" in seals[pack[len(prefix):]], "PCK not listed in CodeResources")
        for path, seal in seals.items():
            if "hash2" in seal:
                payload = data if prefix + path == pack else z.read(prefix + path)
                need(hashlib.sha256(payload).digest() == seal["hash2"], f"CodeResources SHA-256: {path}")
        pck(data)
        del data
        macho(z.read(exe), {1: raw_info, 3: raw_seal})
    print("Static checks passed. macOS runtime, notarization and Gatekeeper are outside this check.")


if __name__ == "__main__":
    verify(sys.argv[1])
