"""Read-only inspector for Clickteam Fusion standalone executables.

Inspects PE overlay, PackData entries, PAMU/PAME GameData header (runtime/product
build), top-level chunks, and searches uncompressed/zlib-compressed metadata chunks
for Fusion 2.5 vs 2.5+ indicators and game version strings.

Usage:
    python tools/fusion/inspect_exe.py "<path-to-exe>"
"""

from __future__ import annotations

import datetime
import re
import struct
import sys
import zlib
from pathlib import Path

PACKDATA_MAGIC = b"\x77\x77\x77\x77\x49\x87\x47\x12"

CHUNK_NAMES = {
    0x2222: "AppMiniHeader",
    0x2223: "AppHeader",
    0x2224: "AppName",
    0x2225: "AppAuthor",
    0x2226: "AppMenu",
    0x2227: "ExtPath",
    0x2228: "ExtensionsDeprecated",
    0x2229: "FrameItems",
    0x222A: "GlobalEvents",
    0x222B: "FrameHandles",
    0x222C: "ExtData",
    0x222D: "AdditionalExtensions",
    0x222E: "AppEditorFilename",
    0x222F: "AppTargetFilename",
    0x2230: "AppTransition",
    0x2231: "AppIcon",
    0x2232: "GlobalValues",
    0x2233: "GlobalStrings",
    0x2234: "ExtensionsList",
    0x2235: "Icon",
    0x2236: "DemoVersion",
    0x2237: "SecurityNumber",
    0x2238: "BinaryFiles",
    0x2239: "AppMenuImages",
    0x223A: "AboutText",
    0x223B: "Copyright",
    0x223C: "GlobalValueNames",
    0x223D: "GlobalStringNames",
    0x223E: "MovementExtensions",
    0x223F: "FrameItems2",
    0x2240: "ExeOnly",
    0x2241: "Protection",
    0x2242: "Shaders",
    0x2243: "Shaders2",
    0x2245: "ExtendedHeader",
    0x2246: "Spacer",
    0x2247: "Chunk2247",
    0x2248: "Chunk2248",
    0x224D: "AppCodePage",
    0x224F: "BuildVersion",
    0x2251: "PlusMarker",
    0x2253: "ObjectHeaders25Plus",
    0x2254: "ObjectNames25Plus",
    0x2255: "ObjectShaders25Plus",
    0x2256: "ObjectProperties25Plus",
    0x2257: "ObjectPropOffsets25Plus",
    0x3333: "Frame",
    0x5555: "ImageOffsets25Plus",
    0x5556: "FontOffsets25Plus",
    0x5557: "SoundOffsets25Plus",
    0x6666: "ImageBank",
    0x6667: "FontBank",
    0x6668: "SoundBank",
    0x6669: "MusicBank",
    0x7F7F: "Last",
}


def parse_pe(data: bytes) -> dict:
    if data[:2] != b"MZ":
        raise ValueError("Not a PE file (missing MZ header)")
    pe_offset = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe_offset : pe_offset + 4] != b"PE\x00\x00":
        raise ValueError("Invalid PE signature")

    machine, num_sections, timestamp, _, _, opt_header_size, characteristics = (
        struct.unpack_from("<HHIIIHH", data, pe_offset + 4)
    )
    sections_offset = pe_offset + 24 + opt_header_size
    sections = []
    max_end = 0
    for i in range(num_sections):
        off = sections_offset + i * 40
        name = data[off : off + 8].rstrip(b"\x00").decode("ascii", errors="replace")
        vsize, vaddr, raw_size, raw_ptr = struct.unpack_from("<IIII", data, off + 8)
        end = raw_ptr + raw_size
        if end > max_end:
            max_end = end
        sections.append((name, raw_ptr, raw_size, end))

    ts_utc = datetime.datetime.fromtimestamp(timestamp, tz=datetime.timezone.utc)
    return {
        "pe_offset": pe_offset,
        "machine": hex(machine),
        "timestamp": timestamp,
        "timestamp_utc": ts_utc.isoformat(),
        "sections": sections,
        "overlay_offset": max_end,
        "overlay_size": len(data) - max_end,
    }


def parse_packdata(data: bytes, start: int) -> dict | None:
    pos = data.find(PACKDATA_MAGIC, start)
    if pos == -1:
        return None
    header_size, data_size, format_version, reserved1, reserved2, count = (
        struct.unpack_from("<IIIIII", data, pos + 8)
    )
    cursor = pos + header_size
    # If format_version >= 2 or similar, filenames are UTF-16LE with uint16 len
    entries = []
    # Check if next bytes look like a UTF-16LE filename length
    try:
        for _ in range(count):
            name_len = struct.unpack_from("<H", data, cursor)[0]
            cursor += 2
            name_bytes = data[cursor : cursor + name_len * 2]
            cursor += name_len * 2
            name = name_bytes.decode("utf-16le", errors="replace")
            bingo = struct.unpack_from("<I", data, cursor)[0]
            cursor += 4
            file_size = struct.unpack_from("<I", data, cursor)[0]
            cursor += 4
            file_offset = cursor
            entries.append(
                {
                    "name": name,
                    "bingo": hex(bingo),
                    "size": file_size,
                    "offset": file_offset,
                }
            )
            cursor += file_size
    except Exception as exc:
        return {
            "offset": pos,
            "header_size": header_size,
            "data_size": data_size,
            "format_version": format_version,
            "count": count,
            "error": str(exc),
            "entries": entries,
        }

    return {
        "offset": pos,
        "header_size": header_size,
        "data_size": data_size,
        "format_version": format_version,
        "count": count,
        "end_offset": cursor,
        "entries": entries,
    }


def extract_pe_version_strings(blob: bytes) -> dict[str, str]:
    """Extract common VS_VERSIONINFO UTF-16LE string fields from a PE binary."""
    keys = [
        "FileVersion",
        "ProductVersion",
        "ProductName",
        "FileDescription",
        "CompanyName",
        "LegalCopyright",
        "OriginalFilename",
        "InternalName",
    ]
    found = {}
    for key in keys:
        needle = key.encode("utf-16le") + b"\x00\x00"
        idx = blob.find(needle)
        if idx == -1:
            continue
        val_start = idx + len(needle)
        # Skip null padding (4-byte aligned in VS_VERSIONINFO)
        while val_start < len(blob) - 1 and blob[val_start : val_start + 2] == b"\x00\x00":
            val_start += 2
        val_end = val_start
        while val_end < len(blob) - 1 and blob[val_end : val_end + 2] != b"\x00\x00":
            val_end += 2
        val = blob[val_start:val_end].decode("utf-16le", errors="replace")
        found[key] = val
    return found


def parse_gamedata(data: bytes, start: int) -> dict | None:
    pos = -1
    magic = None
    for candidate in (b"PAMU", b"PAME"):
        p = data.find(candidate, start)
        if p != -1 and (pos == -1 or p < pos):
            pos = p
            magic = candidate.decode("ascii")
    if pos == -1:
        return None

    rt_ver, rt_subver, prod_ver, prod_build = struct.unpack_from("<HHii", data, pos + 4)
    cursor = pos + 16
    chunks = []
    while cursor + 8 <= len(data):
        cid, cflag, csize = struct.unpack_from("<HHI", data, cursor)
        data_off = cursor + 8
        if data_off + csize > len(data):
            chunks.append(
                {
                    "id": cid,
                    "name": CHUNK_NAMES.get(cid, f"Unknown_{cid:04X}"),
                    "flag": cflag,
                    "size": csize,
                    "offset": data_off,
                    "truncated": True,
                }
            )
            break
        chunks.append(
            {
                "id": cid,
                "name": CHUNK_NAMES.get(cid, f"Unknown_{cid:04X}"),
                "flag": cflag,
                "size": csize,
                "offset": data_off,
                "truncated": False,
            }
        )
        cursor = data_off + csize
        if cid == 0x7F7F:
            break

    return {
        "offset": pos,
        "magic": magic,
        "runtime_version": rt_ver,
        "runtime_subversion": rt_subver,
        "product_version": prod_ver,
        "product_build": prod_build,
        "chunks": chunks,
    }


def decompress_chunk(data: bytes, chunk: dict) -> bytes | None:
    raw = data[chunk["offset"] : chunk["offset"] + chunk["size"]]
    flag = chunk["flag"]
    if flag == 0:
        return raw
    if flag == 1:
        # Standard Fusion compressed chunk: uint32 decompressed_size + uint32 compressed_size + zlib stream
        if len(raw) >= 8:
            try:
                return zlib.decompress(raw[8:])
            except zlib.error:
                pass
        # Fallback: direct zlib stream or 4-byte prefix
        for skip in (0, 4):
            try:
                return zlib.decompress(raw[skip:])
            except zlib.error:
                continue
    return None


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: python inspect_exe.py <path-to-exe>", file=sys.stderr)
        return 2

    exe_path = Path(sys.argv[1])
    data = exe_path.read_bytes()
    print(f"File: {exe_path}")
    print(f"Size: {len(data):,} bytes")

    pe = parse_pe(data)
    print("\n=== PE Header ===")
    print(f"PE offset: 0x{pe['pe_offset']:X}, Machine: {pe['machine']}")
    print(f"Timestamp: {pe['timestamp']} ({pe['timestamp_utc']})")
    print(f"Overlay offset: 0x{pe['overlay_offset']:X} ({pe['overlay_offset']:,})")
    print(f"Overlay size: {pe['overlay_size']:,} bytes")
    for name, ptr, sz, end in pe["sections"]:
        print(f"  Section {name:8s}: raw=0x{ptr:08X} size=0x{sz:08X} end=0x{end:08X}")

    print("\n=== EXE PE Version Strings ===")
    exe_ver = extract_pe_version_strings(data[: pe["overlay_offset"]])
    for k, v in exe_ver.items():
        print(f"  {k}: {v!r}")

    pack = parse_packdata(data, pe["overlay_offset"])
    search_start = pe["overlay_offset"]
    print("\n=== PackData ===")
    if pack:
        print(
            f"Offset: 0x{pack['offset']:X}, HeaderSize: {pack['header_size']}, "
            f"DataSize: {pack['data_size']:,}, FormatVer: {pack['format_version']}, Count: {pack['count']}"
        )
        if "error" in pack:
            print(f"Parse error: {pack['error']}")
        for e in pack["entries"]:
            print(
                f"  - {e['name']} (size={e['size']:,}, offset=0x{e['offset']:X}, bingo={e['bingo']})"
            )
            if e["name"].lower().endswith((".dll", ".mfx", ".exe")):
                blob = data[e["offset"] : e["offset"] + e["size"]]
                # Check if raw PE or zlib-compressed
                if blob[:2] != b"MZ":
                    try:
                        blob = zlib.decompress(blob)
                    except zlib.error:
                        blob = b""
                if blob[:2] == b"MZ":
                    vinfo = extract_pe_version_strings(blob)
                    if vinfo:
                        print(f"      PE VersionInfo: {vinfo}")
        if "end_offset" in pack:
            search_start = pack["end_offset"]
    else:
        print("No PackData magic found.")

    gd = parse_gamedata(data, search_start)
    if gd is None:
        gd = parse_gamedata(data, pe["overlay_offset"])

    print("\n=== GameData ===")
    if not gd:
        print("No PAMU/PAME header found.")
        return 1

    print(f"Offset: 0x{gd['offset']:X}, Magic: {gd['magic']}")
    print(
        f"RuntimeVersion: 0x{gd['runtime_version']:04X} ({gd['runtime_version']}), "
        f"RuntimeSubversion: {gd['runtime_subversion']}"
    )
    print(f"ProductVersion: {gd['product_version']}, ProductBuild: {gd['product_build']}")
    print(f"Total top-level chunks: {len(gd['chunks'])}")

    flag_counts: dict[int, int] = {}
    frame_count = 0
    for ch in gd["chunks"]:
        flag_counts[ch["flag"]] = flag_counts.get(ch["flag"], 0) + 1
        if ch["id"] == 0x3333:
            frame_count += 1
        if ch["id"] != 0x3333:
            print(
                f"  Chunk 0x{ch['id']:04X} ({ch['name']:24s}) "
                f"flag={ch['flag']} size={ch['size']:10,} off=0x{ch['offset']:X}"
            )
    print(f"Frame chunks (0x3333): {frame_count}")
    print(f"Chunk flag distribution: {flag_counts}")

    # Inspect key metadata chunks if readable (flag 0 or 1)
    print("\n=== Readable Metadata Chunks ===")
    inspect_ids = {
        0x2222,
        0x2223,
        0x2224,
        0x2225,
        0x2227,
        0x222E,
        0x222F,
        0x2234,
        0x223A,
        0x223B,
        0x2245,
        0x224D,
        0x224F,
        0x2251,
        0x2253,
        0x2255,
        0x2257,
        0x5555,
        0x5556,
        0x5557,
    }
    version_hits = []
    ver_pattern = re.compile(r"(1\.2\.0|v?1\.\d+(\.\d+)?|community'?s cut)", re.IGNORECASE)

    for ch in gd["chunks"]:
        if ch["id"] not in inspect_ids and ch["size"] > 512_000:
            continue
        blob = decompress_chunk(data, ch)
        if blob is None:
            continue

        if ch["id"] in {0x2224, 0x2225, 0x2227, 0x222E, 0x222F, 0x223A, 0x223B}:
            text = blob.decode("utf-16le", errors="replace").rstrip("\x00")
            print(f"  0x{ch['id']:04X} ({ch['name']}): {text!r}")
        elif ch["id"] == 0x2223 and len(blob) >= 16:
            hdr_sz, flags, new_flags, mode, other_flags, w, h = struct.unpack_from(
                "<IHHHHHH", blob, 0
            )
            print(
                f"  0x2223 (AppHeader): hdrSize={hdr_sz}, flags=0x{flags:04X}, "
                f"newFlags=0x{new_flags:04X}, mode={mode}, otherFlags=0x{other_flags:04X}, "
                f"window={w}x{h}"
            )
        elif ch["id"] == 0x2245:
            print(f"  0x2245 (ExtendedHeader): len={len(blob)}, hex={blob[:32].hex()}")
        elif ch["id"] == 0x224D and len(blob) >= 4:
            cp = struct.unpack_from("<I", blob, 0)[0]
            print(f"  0x224D (AppCodePage): {cp}")
        elif ch["id"] == 0x224F and len(blob) >= 12:
            b_major, b_minor, b_flag = struct.unpack_from("<III", blob, 0)
            print(f"  0x224F (BuildVersion): build={b_major}.{b_minor}, flag={b_flag}")
        elif ch["id"] == 0x2251 and len(blob) >= 4:
            val = struct.unpack_from("<I", blob, 0)[0]
            print(f"  0x2251 (PlusMarker): 0x{val:08X} ({val})")
        elif ch["id"] in {0x2253, 0x2255, 0x2257, 0x5555, 0x5556, 0x5557}:
            print(
                f"  0x{ch['id']:04X} ({ch['name']}): decompressed_len={len(blob):,}, "
                f"head_hex={blob[:24].hex()}"
            )

        # Scan readable chunk text (UTF-16LE and ASCII) for version strings
        for enc in ("utf-16le", "ascii"):
            try:
                decoded = blob.decode(enc, errors="ignore")
            except Exception:
                continue
            for m in ver_pattern.finditer(decoded):
                ctx_start = max(0, m.start() - 25)
                ctx_end = min(len(decoded), m.end() + 25)
                snippet = decoded[ctx_start:ctx_end].replace("\x00", " ").replace("\r", " ").replace("\n", " ")
                version_hits.append((hex(ch["id"]), ch["name"], enc, m.group(0), snippet.strip()))

    print("\n=== Version Pattern Hits in Readable Chunks ===")
    if version_hits:
        for hit in version_hits[:40]:
            print(f"  {hit[0]} ({hit[1]}) [{hit[2]}] match={hit[3]!r} ctx={hit[4]!r}")
    else:
        print("  None found in uncompressed/zlib-only chunks.")

    # Inspect Frame (0x3333) sub-chunks for frame names, flags, and version strings
    print("\n=== Frame Sub-Chunks Summary ===")
    sub_flag_counts: dict[int, int] = {}
    frame_names: list[tuple[int, str]] = []
    frame_ver_hits = []
    strict_ver_re = re.compile(r"(1\.2\.0|v\d+\.\d+(\.\d+)?|version\s*\d|community'?s cut)", re.IGNORECASE)

    f_idx = 0
    for ch in gd["chunks"]:
        if ch["id"] != 0x3333:
            continue
        f_idx += 1
        f_start = ch["offset"]
        f_end = f_start + ch["size"]
        cur = f_start
        fname = "<encrypted/missing>"
        while cur + 8 <= f_end:
            sid, sflag, ssize = struct.unpack_from("<HHI", data, cur)
            sdata_off = cur + 8
            if sdata_off + ssize > f_end:
                break
            sub_flag_counts[sflag] = sub_flag_counts.get(sflag, 0) + 1
            sub = {"id": sid, "flag": sflag, "size": ssize, "offset": sdata_off}
            if sid == 0x3335:  # FrameName
                sblob = decompress_chunk(data, sub)
                if sblob is not None:
                    fname = sblob.decode("utf-16le", errors="replace").rstrip("\x00")
            elif sflag in (0, 1) and ssize <= 2_000_000:
                sblob = decompress_chunk(data, sub)
                if sblob is not None:
                    for enc in ("utf-16le", "ascii"):
                        dec = sblob.decode(enc, errors="ignore")
                        for m in strict_ver_re.finditer(dec):
                            cs = max(0, m.start() - 25)
                            ce = min(len(dec), m.end() + 25)
                            snip = dec[cs:ce].replace("\x00", " ").replace("\r", " ").replace("\n", " ").strip()
                            frame_ver_hits.append((f_idx, hex(sid), enc, m.group(0), snip))
            cur = sdata_off + ssize
            if sid == 0x7F7F:
                break
        frame_names.append((f_idx, fname))

    print(f"Frame sub-chunk flag distribution: {sub_flag_counts}")
    print(f"Frames discovered ({len(frame_names)}):")
    for idx, name in frame_names:
        print(f"  [{idx:02d}] {name}")

    print("\n=== Strict Version Hits in Readable Frame Sub-Chunks ===")
    if frame_ver_hits:
        for h in frame_ver_hits[:30]:
            print(f"  Frame {h[0]:02d} sub=0x{h[1][2:]} [{h[2]}] match={h[3]!r} ctx={h[4]!r}")
    else:
        print("  None found.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
