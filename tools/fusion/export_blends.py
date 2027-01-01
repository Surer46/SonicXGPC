"""Export object ink/blend effects (ink_effect in {1, 5, 9}) from the .mfa.

Reads all frames from the read-only Clickteam Fusion 2.5 .mfa via
tools/fusion/mfa_reader.py and writes a deterministic, handle-sorted JSON file
(default: port/assets/common/blends.json).

Ink codes in Clickteam Fusion 2.5:
  1 = BLEND (semi-transparent, alpha = (128 - param) / 128)
  5 = OR (mapped to ADD in Godot)
  9 = ADD (additive)
Water (ink 11 = SUB) is intentionally excluded.

Usage:
    python -I -B tools/fusion/export_blends.py "<path-to-mfa>" [--out port/assets/common/blends.json]
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import mfa_reader  # noqa: E402

EXPORTED_INKS = (1, 5, 9)
DEFAULT_OUT = SCRIPT_DIR.parents[1] / "port" / "assets" / "common" / "blends.json"


def extract_blends(mfa_path: Path) -> dict[str, Any]:
    """Read all frames and return sorted blend entries for ink_effect in {1, 5, 9}."""
    by_handle: dict[int, dict[str, Any]] = {}
    with mfa_reader.MFAReader(mfa_path) as mfa:
        for frame_index in range(len(mfa.frame_offsets)):
            frame = mfa.read_frame(frame_index)
            for obj in frame.objects.values():
                ink = int(obj.ink_effect)
                if ink not in EXPORTED_INKS:
                    continue
                handle = int(obj.handle)
                entry = {
                    "handle": handle,
                    "nombre": str(obj.name),
                    "tinta": ink,
                    "parametro": int(obj.ink_effect_param),
                }
                existing = by_handle.get(handle)
                if existing is not None:
                    if existing["tinta"] != entry["tinta"] or existing["parametro"] != entry["parametro"]:
                        raise ValueError(
                            f"Conflicto de tinta en handle {handle} (frame {frame_index}): "
                            f"{existing} vs {entry}"
                        )
                    continue
                by_handle[handle] = entry

    entries = [by_handle[h] for h in sorted(by_handle)]
    return {"objects": entries}


def write_blends_json(mfa_path: Path, out_path: Path) -> dict[str, Any]:
    """Extract blends from mfa_path and write stable UTF-8 JSON to out_path."""
    data = extract_blends(mfa_path)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    out_path.write_text(text, encoding="utf-8", newline="\n")
    return data


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Export Fusion ink/blend table (ink 1, 5, 9) to blends.json."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument(
        "--out",
        type=Path,
        default=DEFAULT_OUT,
        help="Output JSON path (default: port/assets/common/blends.json)",
    )
    args = parser.parse_args(argv)
    data = write_blends_json(args.mfa, args.out)
    print(f"Exportados {len(data['objects'])} objetos con tinta 1/5/9 a {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
