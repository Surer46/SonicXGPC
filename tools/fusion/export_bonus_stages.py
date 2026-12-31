"""Export the seven Bonus Stages (frames 44..50) from the .mfa.

Reuses mfa_reader.py, export_animations.py, export_layout.py (layer filter,
visibility flag, KcBoxB decoding) and export_special_stages.py (image
deduplication). The rules behind the names used here are in
docs/eventos/bonus-stages.md.

Usage (from worktree root):
    python -I -B tools/fusion/export_bonus_stages.py "<path-to-mfa>" port/assets/bonus_stages

Outputs under port/assets/bonus_stages/:
  images/<handle>.png   only PNGs whose RGBA pixels exist nowhere else in port/assets/
  images/manifest.json  {schema_version, images: {handle: {path, reused, width,
                        height, hotspot, action_point}}}
  animations.json       same schema as port/assets/final_fall/animations.json
  stages.json           schema_version 1:
    schema_version, source_mfa_sha256
    phases[7]:
      phase (1..7), id ("green".."red"), frame_index, frame_name, width, height
      area {left, right, top, bottom}   playable rectangle, Fusion px
      start {sonic, tails, knuckles}    {x, y}: marker + (16, 16)
      quota          initial value of counter 'finalmaskbonustime 2'
      time_seconds   initial SpecialValues.B
      combo_ticks    initial SpecialValues.E
      special_values [initial alterable values of SpecialValues]
      background {color [r, g, b], layers [{object, x, y, layer, image,
                 factor_x, factor_y, drift_x, hidden?}]}
      objects [{object, kind, x, y, layer, hidden?, params?}]
                 playable area only (100 px margin). kind: blue_orb, red_orb,
                 green_orb, hazard, ring, hoop, shield_fire, shield_water,
                 shield_magnetic, life, decor. params: nonzero alterable values.
      object_types {name: {object_handle, object_type, images, ink_effect,
                 ink_effect_param, hidden?}}   every object the phase uses,
                 placed or created at runtime (images index the manifest)
      counts {name: instances in objects}
      missing_objects [names the frame does not define]
      unlisted {name: count}   objects inside the area that were not exported
    hoop_types {sensor: {beads [10 names], shape, needs_horizontal, effect}}
    hud {key: {object, object_handle, object_type, layer, position {x, y},
               wide_position? {x, y}, images, ink_effect, ink_effect_param,
               hidden?}}
    notes [str]

"hidden": true means the object lacks the 'visible at start' flag
(new_object_flags & 8). It is omitted otherwise.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import export_animations  # noqa: E402
import export_layout  # noqa: E402
import export_special_stages  # noqa: E402
import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1
ZONE_ID = "bonus_stages"
AREA_MARGIN = 100
START_OFFSET = 16

# (frame index, id) in the order of the stage selector.
PHASES: tuple[tuple[int, str], ...] = (
    (44, "green"),
    (45, "light_blue"),
    (46, "purple"),
    (47, "orange"),
    (48, "blue"),
    (49, "grey"),
    (50, "red"),
)

# hoop sensor -> (bead prefix, shape, needs horizontal heading, effect)
HOOPS: dict[str, tuple[str, str, bool, str]] = {
    "CircleGet": ("Hoop", "vertical", True, "speed"),
    "CircleGetA": ("Boop", "horizontal", False, "speed"),
    "CircleGetB": ("Doop", "vertical", True, "speed"),
    "CircleGetC": ("Soup", "horizontal", False, "speed"),
    "CircleGetE": ("Goop", "vertical", True, "launch"),
}
BEAD_COUNT = 10

# Placed objects the port needs, by name. Purple (B3) names its shields and 1up
# differently; the trailing space is in the original.
ITEM_KINDS: dict[str, str] = {
    "BlueOrb": "blue_orb",
    "RedOrb": "red_orb",
    "GreenOrb": "green_orb",
    "Active 15": "hazard",
    "Object_Ring": "ring",
    **{name: "hoop" for name in HOOPS},
    "fireshieldbubble": "shield_fire",
    "Fire Shield Orb": "shield_fire",
    "WaterShieldBubble": "shield_water",
    "BlueOrb 4": "shield_magnetic",
    "Lightning Shield Orb ": "shield_magnetic",
    "lifebubble": "life",
    "1up Orb": "life",
    **{f"Active {n}": "decor" for n in (14, 71, 72, 75, 77, 83, 84)},
}

# Objects without a fixed place in the area whose images the port also needs.
VISUAL_NAMES: tuple[str, ...] = (
    "sonicflyingspecial",
    "tailsspecialflying",
    "knucklesspecialflying",
    *(f"{prefix} {n}" for prefix, _, _, _ in HOOPS.values() for n in range(1, BEAD_COUNT + 1)),
    "secretsparkle 2",
    "Returntolevel",
    "endingfade",
    "Ring Flash 2",
    "LinkBonusCalculate",
    *(f"GreenOrb {n}" for n in range(2, 9)),
    "BlueOrbDestroy",
    *(f"Active {n}" for n in (10, 13, 25, 36, 37, 38, 39, 40, 68, 76, 78, 80, 81, 133, 134, 135, 137)),
    "blueorbs",
    "bonusscore",
    "linkchain",
    "linkbonus2",
    "specialorbbonus",
    "specialringbonus",
    "specialtotal",
    "scorebonusending",
    "finalmaskmilli 2",
    "finalmaskseconds 2",
    "finalmaskbonustime 2",
    "finalmaskrings",
    "GUI_Rings",
)

# HUD and results objects exported into the common 'hud' section of stages.json.
HUD_OBJECTS: tuple[str, ...] = (
    "Active 10",
    "Active 25",
    "Active 68",
    "Active 76",
    "Active 78",
    "Active 80",
    "Active 81",
    "Active 133",
    "Active 134",
    "Active 135",
    "Active 137",
    "blueorbs",
    "bonusscore",
    "linkchain",
    "linkbonus2",
    "specialorbbonus",
    "specialringbonus",
    "specialtotal",
    "scorebonusending",
    "finalmaskmilli 2",
    "finalmaskseconds 2",
    "finalmaskbonustime 2",
    "finalmaskrings",
    "GUI_Rings",
    "endingfade",
    "Ring Flash 2",
    "LinkBonusCalculate",
)

# Wide-aspect positions from B1 #2620 and #2623 (absolute {x, y} or relative {dx, dy}).
HUD_WIDE_POSITIONS: dict[str, dict[str, int]] = {
    "Active 76": {"x": 396, "y": 23},
    "bonusscore": {"x": 416, "y": 46},
    "Active 68": {"x": 231, "y": 18},
    "finalmaskmilli 2": {"dx": 55, "dy": 0},
    "Active 81": {"x": 217, "y": 67},
    "Active 25": {"x": 217, "y": 157},
    "Active 10": {"x": 218, "y": 170},
    "linkchain": {"x": 205, "y": 190},
    "Active 78": {"x": 220, "y": 198},
    "finalmaskseconds 2": {"dx": 55, "dy": 0},
    "specialringbonus": {"x": 275, "y": 149},
    "linkbonus2": {"x": 275, "y": 130},
    "scorebonusending": {"x": 275, "y": 89},
    "specialtotal": {"x": 275, "y": 188},
    "specialorbbonus": {"x": 275, "y": 168},
}

# Scroll factors and own movement per background layer (event B1 #376).
BACKGROUND_LAYERS: dict[str, tuple[float, float, float]] = {
    "Level_Parallax_Piece0": (0.99, 1.0, 0.0),
    "Level_Parallax_Piece 1": (0.9, 1.0, 0.0),
    "Level_Parallax_Piece 2": (0.85, 1.0, 0.0),
    "Level_Parallax_Piece 4": (0.93, 1.0, -0.1),
    "Level_Parallax_Piece 5": (0.97, 1.0, 0.0),
    "Level_Parallax_Piece 6": (0.96, 1.0, -0.2),
    "hp1.4": (0.9, 0.9, 0.0),
    "hp1.2": (0.8, 0.8, 0.0),
    "hp1. 3": (0.7, 0.7, 0.0),
}

BOUNDARIES: dict[str, tuple[str, str]] = {
    "left": ("LeftBoundary", "x"),
    "right": ("RightBoundary", "x"),
    "top": ("TopBoundary", "y"),
    "bottom": ("BottomBoundary", "y"),
}
START_MARKERS: dict[str, tuple[str, ...]] = {
    "sonic": ("Player_StartingPointSonic", "Player_StartingPoint"),
    "knuckles": ("Player_StartingPointKnuckles",),
}
# Exported as 'area' and 'start', so they never count as unlisted.
MARKER_NAMES: frozenset[str] = frozenset(
    [name for name, _ in BOUNDARIES.values()] + [name for names in START_MARKERS.values() for name in names]
)
QUOTA_COUNTER = "finalmaskbonustime 2"
VALUES_OBJECT = "SpecialValues"
TIME_VALUE = 1  # SpecialValues.B
COMBO_VALUE = 4  # SpecialValues.E


def _is_hidden(obj: mfa_reader.ObjectItem) -> bool:
    # Backdrops (types 0 and 1) carry no visibility flags.
    return obj.type_id not in (0, 1) and not export_layout.is_visible_at_start(obj)


def _with_hidden(entry: dict[str, Any], obj: mfa_reader.ObjectItem) -> dict[str, Any]:
    if _is_hidden(obj):
        entry["hidden"] = True
    return entry


def _params(obj: mfa_reader.ObjectItem) -> dict[str, int]:
    return {
        (value.get("name") or mfa_reader._alt_value_label(index)): int(value["value"])
        for index, value in enumerate(obj.extra.get("alterable_values", []))
        if value.get("value", 0) != 0
    }


def _placed(frame: mfa_reader.FrameData) -> list[tuple[mfa_reader.ObjectItem, mfa_reader.InstanceInfo]]:
    """Real instances: event-create references (flags & 8, parent) are not placed."""
    return [
        (frame.objects[inst.handle], inst)
        for inst in frame.instances
        if inst.handle in frame.objects and not inst.flags & 8 and inst.parent_type == 0
    ]


def _find_marker(frame: mfa_reader.FrameData, names: tuple[str, ...]) -> mfa_reader.InstanceInfo:
    for name in names:
        for obj, inst in _placed(frame):
            if obj.name == name and 0 <= inst.x < frame.width and 0 <= inst.y < frame.height:
                return inst
    raise ValueError(f"Frame {frame.index} ({frame.name}): no instance of {' / '.join(names)}")


def _find_objects(frame: mfa_reader.FrameData, name: str) -> list[mfa_reader.ObjectItem]:
    matches = [frame.objects[h] for h in sorted(frame.objects) if frame.objects[h].name == name]
    if not matches:
        return []
    placed = {inst.handle for _, inst in _placed(frame)}
    placed_matches = [o for o in matches if o.handle in placed]
    return placed_matches if placed_matches else [matches[0]]


def _find_object(frame: mfa_reader.FrameData, name: str) -> mfa_reader.ObjectItem:
    matches = _find_objects(frame, name)
    if not matches:
        raise ValueError(f"Frame {frame.index} ({frame.name}): object {name!r} not found")
    return matches[0]


def _visual_key(name: str, obj: mfa_reader.ObjectItem, index: int) -> str:
    return name if index == 0 else f"{name}#{obj.handle}"


def build_hud(frame: mfa_reader.FrameData) -> dict[str, Any]:
    """Common HUD and results object entries with normal and wide positions."""
    hud: dict[str, Any] = {}
    placed = _placed(frame)
    for name in HUD_OBJECTS:
        matches = _find_objects(frame, name)
        for index, obj in enumerate(matches):
            key = _visual_key(name, obj, index)
            inst = next((i for o, i in placed if o.handle == obj.handle), None)
            pos = {"x": inst.x, "y": inst.y} if inst is not None else {"x": 0, "y": 0}
            layer = inst.layer if inst is not None else 0
            entry: dict[str, Any] = {
                "object": name,
                "object_handle": obj.handle,
                "object_type": obj.type_name,
                "layer": layer,
                "position": pos,
                "images": _object_images(obj),
                "ink_effect": obj.ink_effect,
                "ink_effect_param": obj.ink_effect_param,
            }
            wide = HUD_WIDE_POSITIONS.get(key)
            if wide is not None:
                if "dx" in wide or "dy" in wide:
                    entry["wide_position"] = {
                        "x": pos["x"] + wide.get("dx", 0),
                        "y": pos["y"] + wide.get("dy", 0),
                    }
                else:
                    entry["wide_position"] = {"x": wide["x"], "y": wide["y"]}
            hud[key] = _with_hidden(entry, obj)
    return dict(sorted(hud.items()))


def _image_handle(obj: mfa_reader.ObjectItem) -> int | None:
    if obj.extra.get("extension_name") == "KcBoxB":
        return int(export_layout.decode_kcboxb(obj.extra["extension_data_raw"])["image"])
    return int(obj.images[0]) if obj.images else None


def _object_images(obj: mfa_reader.ObjectItem) -> list[int]:
    if obj.extra.get("extension_name") == "KcBoxB":
        return [_image_handle(obj)]
    return [int(h) for h in obj.images]


def build_phase(frame: mfa_reader.FrameData, phase: int, phase_id: str) -> tuple[dict[str, Any], list[str]]:
    """Data of one Bonus Stage frame and the notes about suspicious values."""
    area = {side: getattr(_find_marker(frame, (name,)), axis) for side, (name, axis) in BOUNDARIES.items()}

    start: dict[str, dict[str, int]] = {}
    for character, names in START_MARKERS.items():
        marker = _find_marker(frame, names)
        start[character] = {"x": marker.x + START_OFFSET, "y": marker.y + START_OFFSET}
    start["tails"] = dict(start["sonic"])

    values = [int(v["value"]) for v in _find_object(frame, VALUES_OBJECT).extra.get("alterable_values", [])]
    quota = int(_find_object(frame, QUOTA_COUNTER).extra["value"])
    time_seconds = values[TIME_VALUE] if len(values) > TIME_VALUE else 0
    combo_ticks = values[COMBO_VALUE] if len(values) > COMBO_VALUE else 0
    notes = [
        f"Fase {phase} (frame {frame.index}): {label} = {value} en el .mfa; revisar si un evento lo fija."
        for label, value in (("quota", quota), ("time_seconds", time_seconds), ("combo_ticks", combo_ticks))
        if value <= 0
    ]

    hidden_layers = {layer.index for layer in frame.layers if layer.name in export_layout.NON_EXPORTED_LAYER_NAMES}
    objects: list[dict[str, Any]] = []
    layers: list[dict[str, Any]] = []
    unlisted: dict[str, int] = {}
    used: dict[str, mfa_reader.ObjectItem] = {}
    for obj, inst in _placed(frame):
        place = {"x": inst.x, "y": inst.y, "layer": inst.layer}
        if obj.name in BACKGROUND_LAYERS:
            # Background pieces are kept wherever they are placed.
            factor_x, factor_y, drift_x = BACKGROUND_LAYERS[obj.name]
            used[obj.name] = obj
            layers.append(
                _with_hidden(
                    {
                        "object": obj.name,
                        **place,
                        "image": _image_handle(obj),
                        "factor_x": factor_x,
                        "factor_y": factor_y,
                        "drift_x": drift_x,
                    },
                    obj,
                )
            )
            continue
        inside = (
            area["left"] - AREA_MARGIN <= inst.x <= area["right"] + AREA_MARGIN
            and area["top"] - AREA_MARGIN <= inst.y <= area["bottom"] + AREA_MARGIN
        )
        if not inside or inst.layer in hidden_layers:
            continue
        kind = ITEM_KINDS.get(obj.name)
        if kind is None:
            if obj.name not in VISUAL_NAMES and obj.name not in MARKER_NAMES:
                unlisted[obj.name] = unlisted.get(obj.name, 0) + 1
            continue
        used[obj.name] = obj
        entry = _with_hidden({"object": obj.name, "kind": kind, **place}, obj)
        params = _params(obj)
        if params:
            entry["params"] = params
        objects.append(entry)

    defined = {obj.name for obj in frame.objects.values()}
    for name in VISUAL_NAMES:
        for index, obj in enumerate(_find_objects(frame, name)):
            used[_visual_key(name, obj, index)] = obj

    object_types = {
        name: _with_hidden(
            {
                "object_handle": obj.handle,
                "object_type": obj.type_name,
                "images": _object_images(obj),
                "ink_effect": obj.ink_effect,
                "ink_effect_param": obj.ink_effect_param,
            },
            obj,
        )
        for name, obj in sorted(used.items())
    }
    objects.sort(key=lambda o: (o["layer"], o["y"], o["x"], o["object"]))
    counts: dict[str, int] = {}
    for item in objects:
        counts[item["object"]] = counts.get(item["object"], 0) + 1

    data = {
        "phase": phase,
        "id": phase_id,
        "frame_index": frame.index,
        "frame_name": frame.name,
        "width": frame.width,
        "height": frame.height,
        "area": area,
        "start": start,
        "quota": quota,
        "time_seconds": time_seconds,
        "combo_ticks": combo_ticks,
        "special_values": values,
        # Frame instance order is the draw order of the background.
        "background": {"color": list(frame.background_color[:3]), "layers": layers},
        "objects": objects,
        "object_types": object_types,
        "counts": dict(sorted(counts.items())),
        "missing_objects": sorted(set(VISUAL_NAMES) - defined),
        "unlisted": dict(sorted(unlisted.items())),
    }
    return data, notes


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
    # Drop PNGs left over from a previous run.
    for png in images_dir.glob("*.png"):
        if png.name not in written:
            png.unlink()
            png.with_name(png.name + ".import").unlink(missing_ok=True)
    return {"schema_version": SCHEMA_VERSION, "images": images}


def _write_json(path: Path, doc: dict[str, Any]) -> None:
    path.write_bytes((json.dumps(doc, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))


def export_from_reader(mfa: mfa_reader.MFAReader, mfa_sha256: str, out_dir: Path) -> dict[str, Any]:
    """Write stages.json, animations.json and the images; return the stages document."""
    out_dir = Path(out_dir)
    phases: list[dict[str, Any]] = []
    notes: list[str] = []
    frames_objects: list[tuple[int, str, dict[int, mfa_reader.ObjectItem]]] = []
    handles: set[int] = set()
    hud: dict[str, Any] = {}
    for phase, (frame_index, phase_id) in enumerate(PHASES, 1):
        frame = mfa.read_frame(frame_index)
        if phase == 1:
            hud = build_hud(frame)
        data, phase_notes = build_phase(frame, phase, phase_id)
        phases.append(data)
        notes.extend(phase_notes)
        used_handles = {t["object_handle"] for t in data["object_types"].values()}
        frames_objects.append((frame.index, frame.name, {h: frame.objects[h] for h in used_handles}))
        for object_type in data["object_types"].values():
            handles.update(object_type["images"])
        # A background object placed twice with different handles keeps its own image.
        handles.update(layer["image"] for layer in data["background"]["layers"] if layer["image"] is not None)

    out_dir.mkdir(parents=True, exist_ok=True)
    manifest = _write_images(mfa, sorted(handles), out_dir)
    animations = export_animations.build_animations_manifest(
        frames_objects=frames_objects,
        source_mfa_sha256=mfa_sha256,
        image_manifest_handles=handles,
        image_png_handles=handles,
        zone_id=ZONE_ID,
    )
    stages_doc = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "phases": phases,
        "hoop_types": {
            sensor: {
                "beads": [f"{prefix} {n}" for n in range(1, BEAD_COUNT + 1)],
                "shape": shape,
                "needs_horizontal": needs_horizontal,
                "effect": effect,
            }
            for sensor, (prefix, shape, needs_horizontal, effect) in HOOPS.items()
        },
        "hud": hud,
        "notes": notes,
    }
    _write_json(out_dir / "stages.json", stages_doc)
    _write_json(out_dir / "animations.json", animations)
    _write_json(out_dir / "images" / "manifest.json", manifest)
    return stages_doc


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export the seven Bonus Stages (frames 44..50).")
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (port/assets/bonus_stages)")
    args = parser.parse_args(argv)

    with mfa_reader.MFAReader(args.mfa) as mfa:
        doc = export_from_reader(mfa, export_layout.compute_sha256(args.mfa), args.out_dir)

    for phase in doc["phases"]:
        print(
            f"[{phase['phase']} {phase['id']}] {phase['frame_name']!r} quota={phase['quota']} "
            f"time={phase['time_seconds']} combo={phase['combo_ticks']} area={phase['area']}\n"
            f"  counts={phase['counts']}\n"
            f"  missing={phase['missing_objects']}\n"
            f"  unlisted={phase['unlisted']}"
        )
    for note in doc["notes"]:
        print(f"NOTE: {note}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
