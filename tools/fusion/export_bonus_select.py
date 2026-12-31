"""Export the Bonus Stage Selector (frame 5, 'Bonus Stage Controller') from the .mfa.

Reuses mfa_reader.py, export_layout.py and export_special_stages.py (image
deduplication). Rules are in docs/eventos/bonus-stages.md section 1.2.

Usage (from worktree root):
    python -I -B tools/fusion/export_bonus_select.py "<path-to-mfa>" port/assets/bonus_stages/select

Outputs under port/assets/bonus_stages/select/:
  images/<handle>.png   only PNGs whose RGBA pixels exist nowhere else in port/assets/
  images/manifest.json  {schema_version, images: {handle: {path, reused, width,
                        height, hotspot, action_point}}}
  select.json           schema_version 1:
    schema_version, source_mfa_sha256
    frame {index, name, width, height, background_color}
    layers [{index, name, flags, scroll_x, scroll_y}]
    objects [{object, kind, handle, x, y, layer, ink_effect, ink_effect_param,
              animations, speed_x?, size?, slot?, phase?, id?,
              character_animations?}]
    backgrounds [{object, x, y, layer, speed_x, size, images}]
    cursor_slots [{slot, phase, id, object, parent_x, parent_y,
                   offset_x, offset_y, x, y}]
    images {handle: {path, reused, width, height, hotspot, action_point}}
    notes [str]
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path
from typing import Any

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import export_layout  # noqa: E402
import export_special_stages  # noqa: E402
import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1
SELECT_FRAME_INDEX = 5
PARALLAXER_HEADER_SIZE = 40

# Slot order from docs/eventos/bonus-stages.md §1.2 (C #17..#23, #26..#32).
EMERALD_SLOTS: tuple[tuple[str, str], ...] = (
    ("1green", "green"),
    ("2lightblue", "light_blue"),
    ("3pink", "purple"),
    ("4orange", "orange"),
    ("5blue", "blue"),
    ("6silver", "grey"),
    ("7red", "red"),
)
SLOT_BY_NAME: dict[str, tuple[int, str]] = {
    name: (index, phase_id) for index, (name, phase_id) in enumerate(EMERALD_SLOTS)
}

CURSOR_NAME = "Active"
PREVIEW_NAME = "Emerald"
PORTRAIT_NAME = "Active 9"
BACKDROP_NAMES: frozenset[str] = frozenset({"Active 6"})
LABEL_NAMES: frozenset[str] = frozenset({"Active 136", "Active 2", "Active 3"})
COUNTER_NAMES: frozenset[str] = frozenset({"bestlink", "bestscore", "bestorbs"})
# Active 4 is destroyed immediately at frame start (C #4).
# Active 5 is the exit fade created on confirm (C #17..#23).
# bonusstages is placed off-screen (y=-10) and only feeds empty Group 3 (C #7).
IGNORED_NAMES: frozenset[str] = frozenset({"Active 4", "Active 5", "bonusstages"})

# GlobalVal(1:B) character id -> key in select.json portrait.character_animations.
CHARACTER_KEYS: dict[int, str] = {0: "sonic", 1: "tails", 2: "knuckles"}


def decode_parallaxer(raw: bytes) -> dict[str, Any]:
    """Decode size and image handles from a Fusion Parallaxer extension payload."""
    if len(raw) < PARALLAXER_HEADER_SIZE:
        raise ValueError(f"Parallaxer payload too short: {len(raw)} bytes")
    width, height = struct.unpack_from("<HH", raw, 4)
    image_count = struct.unpack_from("<I", raw, 16)[0]
    end = PARALLAXER_HEADER_SIZE + 2 * image_count
    if len(raw) < end:
        raise ValueError(
            f"Parallaxer payload truncated: need {end} bytes for {image_count} images, got {len(raw)}"
        )
    images = list(struct.unpack_from(f"<{image_count}H", raw, PARALLAXER_HEADER_SIZE))
    return {"size": [int(width), int(height)], "images": [int(h) for h in images]}


def _object_image_handles(obj: mfa_reader.ObjectItem) -> list[int]:
    if obj.extra.get("extension_name") == "Parallaxer":
        return decode_parallaxer(obj.extra["extension_data_raw"])["images"]
    if obj.images:
        return [int(h) for h in obj.images]
    return []


def _parse_background_speeds(events: list[mfa_reader.EventEntry]) -> dict[str, float]:
    """Read per-tick horizontal scroll speeds for Parallaxer objects (event C #5)."""
    speeds: dict[str, float] = {}
    for event in events:
        for action in event.actions:
            if action.object_type != 37 or action.code != 80 or not action.params:
                continue
            tokens = action.params[0].value.get("tokens", [])
            if len(tokens) != 3:
                continue
            op = tokens[1].get("op")
            val = tokens[2].get("value")
            if op not in ("+", "-") or not isinstance(val, (int, float)):
                continue
            speeds[action.object_name] = float(val) if op == "+" else -float(val)
    return speeds


def _parse_cursor_slots(
    events: list[mfa_reader.EventEntry],
    frame: mfa_reader.FrameData,
) -> list[dict[str, Any]]:
    """Read cursor target position for each slot 0..6 from events C #26..#32."""
    by_slot: dict[int, dict[str, Any]] = {}
    placed_by_handle = {
        inst.handle: inst
        for inst in frame.instances
        if inst.handle in frame.objects and not inst.flags & 8 and inst.parent_type == 0
    }
    for event in events:
        slot: int | None = None
        for cond in event.conditions:
            if cond.object_name == CURSOR_NAME and cond.code == -27 and len(cond.params) >= 2:
                alt_idx = cond.params[0].value.get("index")
                cmp_op = cond.params[1].value.get("comparison_op")
                const_val = cond.params[1].value.get("constant_value")
                if alt_idx == 0 and cmp_op == "==" and isinstance(const_val, int):
                    slot = const_val
        if slot is None or not (0 <= slot < len(EMERALD_SLOTS)):
            continue
        for action in event.actions:
            if action.object_name != CURSOR_NAME or action.code != 1 or not action.params:
                continue
            pos = action.params[0].value
            parent_handle = pos.get("object_info_parent")
            parent_inst = placed_by_handle.get(parent_handle)
            if parent_inst is None:
                continue
            offset_x = int(pos.get("x", 0))
            offset_y = int(pos.get("y", 0))
            obj_name, phase_id = EMERALD_SLOTS[slot]
            by_slot[slot] = {
                "slot": slot,
                "phase": slot + 1,
                "id": phase_id,
                "object": obj_name,
                "parent_x": int(parent_inst.x),
                "parent_y": int(parent_inst.y),
                "offset_x": offset_x,
                "offset_y": offset_y,
                "x": int(parent_inst.x) + offset_x,
                "y": int(parent_inst.y) + offset_y,
            }
    return [by_slot[i] for i in sorted(by_slot)]


def _parse_portrait_animations(events: list[mfa_reader.EventEntry]) -> dict[str, int]:
    """Read GlobalVal(1:B) -> Active 9 animation index mapping (events C #12..#14)."""
    mapping: dict[str, int] = {}
    for event in events:
        char_id: int | None = None
        for cond in event.conditions:
            if cond.object_type == -1 and cond.code == -8 and len(cond.params) >= 2:
                if cond.params[0].value.get("index") == 1:
                    const_val = cond.params[1].value.get("constant_value")
                    if isinstance(const_val, int) and const_val in CHARACTER_KEYS:
                        char_id = const_val
        if char_id is None:
            continue
        for action in event.actions:
            if action.object_name == PORTRAIT_NAME and action.code == 17 and action.params:
                anim_val = action.params[0].value
                if isinstance(anim_val, int):
                    mapping[CHARACTER_KEYS[char_id]] = anim_val
    return mapping


def _object_kind(obj: mfa_reader.ObjectItem) -> str | None:
    if obj.name in IGNORED_NAMES:
        return None
    if obj.extra.get("extension_name") == "Parallaxer" or obj.name in BACKDROP_NAMES:
        return "background"
    if obj.name in SLOT_BY_NAME:
        return "emerald_slot"
    if obj.name == PREVIEW_NAME:
        return "emerald_preview"
    if obj.name == CURSOR_NAME:
        return "cursor"
    if obj.name == PORTRAIT_NAME:
        return "portrait"
    if obj.name in LABEL_NAMES:
        return "label"
    if obj.name in COUNTER_NAMES:
        return "counter"
    return None


def _is_visible_object(obj: mfa_reader.ObjectItem) -> bool:
    if obj.type_id in (0, 1):
        return True
    return export_layout.is_visible_at_start(obj)


def _frame_entry(handle: int, images_meta: dict[str, Any], speed: int = 0) -> dict[str, Any]:
    meta = images_meta[str(handle)]
    return {
        "handle": int(handle),
        "path": meta["path"],
        "reused": bool(meta["reused"]),
        "width": int(meta["width"]),
        "height": int(meta["height"]),
        "hotspot": list(meta["hotspot"]),
        "action_point": list(meta["action_point"]),
        "speed": int(speed),
    }


def _build_animations(obj: mfa_reader.ObjectItem, images_meta: dict[str, Any]) -> dict[str, list[dict[str, Any]]]:
    if obj.animations:
        result: dict[str, list[dict[str, Any]]] = {}
        for anim_id in sorted(obj.animations):
            dirs = obj.animations[anim_id].get("directions", [])
            if not dirs:
                continue
            d0 = dirs[0]
            speed = int(d0.get("min_speed", 0))
            frames = [_frame_entry(int(h), images_meta, speed) for h in d0.get("frames", [])]
            if frames:
                result[str(anim_id)] = frames
        return result
    handles = _object_image_handles(obj)
    if handles:
        return {"0": [_frame_entry(h, images_meta, 0) for h in handles]}
    return {}


def _write_images(mfa: mfa_reader.MFAReader, handles: list[int], out_dir: Path) -> dict[str, Any]:
    repo_root = export_special_stages.REPO_ROOT.resolve()
    existing = export_special_stages._index_existing_port_images(repo_root / "port" / "assets", out_dir)
    images_dir = out_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)
    images: dict[str, Any] = {}
    written: set[str] = set()
    for handle in handles:
        info = mfa.get_image_info(handle)
        decoded = mfa.decode_image(handle).convert("RGBA")
        path = existing.get(export_special_stages._rgba_key(decoded))
        reused = path is not None
        if not reused:
            png = images_dir / f"{handle}.png"
            export_special_stages.save_deterministic_png(decoded, png)
            written.add(png.name)
            path = png.resolve().relative_to(repo_root).as_posix()
        images[str(handle)] = {
            "path": path,
            "reused": reused,
            "width": int(info.width),
            "height": int(info.height),
            "hotspot": [int(info.hotspot_x), int(info.hotspot_y)],
            "action_point": [int(info.action_x), int(info.action_y)],
        }
    for png in images_dir.glob("*.png"):
        if png.name not in written:
            png.unlink()
            png.with_name(png.name + ".import").unlink(missing_ok=True)
    return {"schema_version": SCHEMA_VERSION, "images": images}


def _write_json(path: Path, doc: dict[str, Any]) -> None:
    path.write_bytes((json.dumps(doc, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))


def export_from_reader(mfa: mfa_reader.MFAReader, mfa_sha256: str, out_dir: Path) -> dict[str, Any]:
    """Export frame 5 selector assets and select.json; return the select document."""
    out_dir = Path(out_dir)
    frame = mfa.read_frame(SELECT_FRAME_INDEX)
    events = mfa.read_frame_events(SELECT_FRAME_INDEX).events
    bg_speeds = _parse_background_speeds(events)
    cursor_slots = _parse_cursor_slots(events, frame)
    portrait_anims = _parse_portrait_animations(events)

    selected_instances: list[tuple[mfa_reader.ObjectItem, mfa_reader.InstanceInfo, str]] = []
    handles: set[int] = set()
    notes: list[str] = []

    for inst in frame.instances:
        if inst.flags & 8 or inst.parent_type != 0 or inst.handle not in frame.objects:
            continue
        obj = frame.objects[inst.handle]
        kind = _object_kind(obj)
        if kind is None:
            continue
        if not _is_visible_object(obj):
            notes.append(f"Omitido {obj.name!r} (invisible al inicio).")
            continue
        img_handles = _object_image_handles(obj)
        if not img_handles:
            continue
        selected_instances.append((obj, inst, kind))
        handles.update(img_handles)

    if len(cursor_slots) != len(EMERALD_SLOTS):
        notes.append(
            f"Esperadas {len(EMERALD_SLOTS)} casillas de cursor (C #26-#32), encontradas {len(cursor_slots)}."
        )

    out_dir.mkdir(parents=True, exist_ok=True)
    manifest = _write_images(mfa, sorted(handles), out_dir)
    images_meta = manifest["images"]

    objects_out: list[dict[str, Any]] = []
    backgrounds_out: list[dict[str, Any]] = []
    # Deduplicate identical placed instances (frame 5 has two Active 9 at (48, 37)).
    seen_instances: set[tuple[str, int, int, int]] = set()
    for obj, inst, kind in selected_instances:
        key = (obj.name, int(inst.x), int(inst.y), int(inst.layer))
        if key in seen_instances:
            continue
        seen_instances.add(key)

        entry: dict[str, Any] = {
            "object": obj.name,
            "kind": kind,
            "handle": int(obj.handle),
            "x": int(inst.x),
            "y": int(inst.y),
            "layer": int(inst.layer),
            "ink_effect": int(obj.ink_effect),
            "ink_effect_param": int(obj.ink_effect_param),
            "animations": _build_animations(obj, images_meta),
        }
        if obj.extra.get("extension_name") == "Parallaxer":
            decoded = decode_parallaxer(obj.extra["extension_data_raw"])
            speed_x = bg_speeds.get(obj.name, 0.0)
            entry["speed_x"] = speed_x
            entry["size"] = decoded["size"]
            backgrounds_out.append(
                {
                    "object": obj.name,
                    "x": int(inst.x),
                    "y": int(inst.y),
                    "layer": int(inst.layer),
                    "speed_x": speed_x,
                    "size": decoded["size"],
                    "images": decoded["images"],
                }
            )
        if obj.name in SLOT_BY_NAME:
            slot_idx, phase_id = SLOT_BY_NAME[obj.name]
            entry["slot"] = slot_idx
            entry["phase"] = slot_idx + 1
            entry["id"] = phase_id
        if obj.name == PORTRAIT_NAME and portrait_anims:
            entry["character_animations"] = portrait_anims
        objects_out.append(entry)

    objects_out.sort(key=lambda o: o["layer"])

    select_doc: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "frame": {
            "index": frame.index,
            "name": frame.name,
            "width": frame.width,
            "height": frame.height,
            "background_color": list(frame.background_color[:3]),
        },
        "layers": [
            {
                "index": layer.index,
                "name": layer.name,
                "flags": layer.flags,
                "scroll_x": layer.scroll_x,
                "scroll_y": layer.scroll_y,
            }
            for layer in frame.layers
        ],
        "objects": objects_out,
        "backgrounds": backgrounds_out,
        "cursor_slots": cursor_slots,
        "images": images_meta,
        "notes": notes,
    }
    _write_json(out_dir / "select.json", select_doc)
    _write_json(out_dir / "images" / "manifest.json", manifest)
    return select_doc


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export the Bonus Stage Selector (frame 5).")
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (port/assets/bonus_stages/select)")
    args = parser.parse_args(argv)

    with mfa_reader.MFAReader(args.mfa) as mfa:
        doc = export_from_reader(mfa, export_layout.compute_sha256(args.mfa), args.out_dir)

    print(
        f"[select] frame={doc['frame']['index']} {doc['frame']['name']!r} "
        f"objects={len(doc['objects'])} backgrounds={len(doc['backgrounds'])} "
        f"cursor_slots={len(doc['cursor_slots'])} images={len(doc['images'])}"
    )
    for note in doc["notes"]:
        print(f"NOTE: {note}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
