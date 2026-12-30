"""Export the Act 1 and Act 2 layouts (act1.json, act2.json) of a zone from an .mfa.

Reuses tools/fusion/mfa_reader.py, tools/fusion/export_final_fall.py and, per zone
(tools/fusion/zones.py, --zone, default final_fall), the manual classification
files <zone>_object_kinds.json and <zone>_collision_objects.json.

Usage:
    python -I tools/fusion/export_layout.py "<path-to-mfa>" port/assets/final_fall/layout
    python -I tools/fusion/export_layout.py "<path-to-mfa>" port/assets/peak_panic/layout --zone peak_panic
    python -I tools/fusion/export_layout.py "<path-to-mfa>" port/assets/final_fall/layout ^
        --visual-dir "C:\\ProyectosNE\\SXGPC\\decompiled\\layout" ^
        --images "C:\\...\\Images"
"""

from __future__ import annotations

import argparse
import functools
import hashlib
import json
import struct
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import export_final_fall  # noqa: E402
import mfa_reader  # noqa: E402
import zones  # noqa: E402

SCHEMA_VERSION = 1

VALID_KINDS: tuple[str, ...] = (
    "ring",
    "monitor",
    "spring",
    "spikes",
    "enemy",
    "checkpoint",
    "goal",
    "platform",
    "layer_switcher",
    "hazard",
    "start_marker",
    "water",
    "scenery",
    "trigger",
    "unknown",
)
VALID_KINDS_SET: frozenset[str] = frozenset(VALID_KINDS)

NON_EXPORTED_LAYER_NAMES: frozenset[str] = frozenset({"GUI", "Level Card"})

# Qualifier of the tunnel pieces that force rolling (frame 10, events #2042-#2046).
ROLL_TUNNEL_QUALIFIER = 80

# Alterable value index -> key in the exported entry.
PARALLAX_VALUE_KEYS: dict[int, str] = {3: "D", 4: "E", 5: "F", 6: "G"}

QUICK_SHAPE_NAMES: dict[int, str] = {
    0: "none",
    1: "line",
    2: "rectangle",
    3: "ellipse",
}

QUICK_FILL_NAMES: dict[int, str] = {
    0: "none",
    1: "solid",
    2: "gradient",
    3: "motif",
}

# Colors (RGB) for each kind on visual review overlays
KIND_COLORS: dict[str, tuple[int, int, int]] = {
    "ring": (255, 225, 0),          # Bright yellow
    "monitor": (0, 210, 255),       # Cyan
    "spring": (255, 130, 0),        # Orange
    "spikes": (200, 200, 220),      # Light silver
    "enemy": (255, 45, 130),        # Hot pink / crimson
    "checkpoint": (0, 255, 120),    # Spring green
    "goal": (120, 255, 40),         # Lime green
    "platform": (180, 110, 255),    # Violet
    "layer_switcher": (60, 140, 255),  # Blue
    "hazard": (255, 80, 40),        # Red-orange
    "start_marker": (255, 255, 255),   # White
    "water": (0, 110, 220),         # Deep blue
    "scenery": (150, 220, 180),     # Mint
    "trigger": (255, 190, 230),     # Pale pink
    "unknown": (140, 140, 140),     # Gray
}

DEFECT_COLOR = (255, 20, 20)


def compute_sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fp:
        while True:
            chunk = fp.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def load_object_kinds(path: Path) -> dict[str, Any]:
    """Load a classification file; "extends" names a sibling file whose entries it overrides."""
    raw = json.loads(path.read_text(encoding="utf-8"))
    base_name = raw.get("extends")
    if base_name is not None:
        base = load_object_kinds(path.parent / base_name)
        raw["objects"] = {**base["objects"], **raw.get("objects", {})}
        raw["frame_overrides"] = {**base.get("frame_overrides", {}), **raw.get("frame_overrides", {})}
        raw["hidden_decor_handles"] = {
            **base.get("hidden_decor_handles", {}),
            **raw.get("hidden_decor_handles", {}),
        }
    if raw.get("schema_version") != 1:
        raise ValueError(f"Unsupported object kinds schema_version in {path}: {raw.get('schema_version')!r}")
    objects = raw.get("objects")
    if not isinstance(objects, dict):
        raise ValueError(f"Missing 'objects' mapping in {path}")
    for name, entry in objects.items():
        _validate_kind_entry(name, entry, path)
    frame_overrides = raw.get("frame_overrides", {})
    if not isinstance(frame_overrides, dict):
        raise ValueError(f"Invalid 'frame_overrides' in {path}")
    for fi_s, ov_map in frame_overrides.items():
        if not isinstance(ov_map, dict):
            raise ValueError(f"Invalid frame_overrides[{fi_s!r}] in {path}")
        for name, entry in ov_map.items():
            _validate_kind_entry(f"{fi_s}:{name}", entry, path)
    hidden_decor = raw.get("hidden_decor_handles", {})
    if not isinstance(hidden_decor, dict):
        raise ValueError(f"Invalid 'hidden_decor_handles' in {path}")
    for fi_s, h_map in hidden_decor.items():
        if not isinstance(h_map, dict):
            raise ValueError(f"Invalid hidden_decor_handles[{fi_s!r}] in {path}")
        for handle_s, reason in h_map.items():
            if not isinstance(handle_s, str) or not handle_s.isdigit():
                raise ValueError(f"Invalid handle {handle_s!r} in hidden_decor_handles[{fi_s!r}] in {path}")
            if not isinstance(reason, str) or not reason.strip():
                raise ValueError(f"hidden_decor_handles[{fi_s!r}][{handle_s!r}] in {path} must have a non-empty reason")
    return raw


def _validate_kind_entry(label: str, entry: Any, path: Path) -> None:
    if not isinstance(entry, dict):
        raise ValueError(f"Entry {label!r} in {path} must be a dict")
    target = entry.get("target")
    if target not in ("objects", "decor", "skipped"):
        raise ValueError(f"Entry {label!r} in {path} has invalid target {target!r}")
    if target == "objects":
        kind = entry.get("kind")
        if kind not in VALID_KINDS_SET:
            raise ValueError(f"Entry {label!r} in {path} has invalid kind {kind!r}")
    elif "kind" in entry:
        raise ValueError(f"Non-object entry {label!r} in {path} must not define 'kind'")
    reason = entry.get("reason")
    if not isinstance(reason, str) or not reason.strip():
        raise ValueError(f"Entry {label!r} in {path} must have a non-empty 'reason'")


def load_static_collision_handles(path: Path, frame_index: int) -> set[int]:
    """Return set of Active object handles marked static_solid or static_platform in B3 classification."""
    raw = json.loads(path.read_text(encoding="utf-8"))
    fentry = raw.get("frames", {}).get(str(frame_index))
    if fentry is None:
        return set()
    handles: set[int] = set()
    for item in fentry.get("objects", []):
        if item.get("classification") in ("static_solid", "static_platform"):
            handles.add(int(item["handle"]))
    return handles


def resolve_object_classification(
    obj_name: str,
    frame_index: int,
    kinds_doc: dict[str, Any],
) -> dict[str, Any]:
    """Resolve classification strictly from the zone's object kinds file; fail if missing."""
    objects = kinds_doc["objects"]
    if obj_name not in objects:
        raise ValueError(
            f"Unclassified object name {obj_name!r} in frame {frame_index}: "
            f"add an explicit entry to the zone's object_kinds JSON"
        )
    # Peak Panic Act 2 (frame 12): "Active 48" is the underwater air bubbler
    # (F12 #2176-#2199), not the player_system skip inherited from Final Fall.
    if obj_name == "Active 48" and frame_index == 12:
        return {
            "target": "objects",
            "kind": "scenery",
            "params": {"behavior": "air_bubbler"},
            "reason": "Respiradero de burbujas (F12 #2176-#2199)",
        }
    ov_map = kinds_doc.get("frame_overrides", {}).get(str(frame_index), {})
    if obj_name in ov_map:
        return ov_map[obj_name]
    return objects[obj_name]


def validate_all_frame_objects_classified(
    frame: mfa_reader.FrameData,
    kinds_doc: dict[str, Any],
) -> None:
    """Ensure every object defined in frame.objects exists in the zone's object kinds."""
    objects = kinds_doc["objects"]
    missing = sorted({obj.name for obj in frame.objects.values() if obj.name not in objects})
    if missing:
        raise ValueError(
            f"Frame {frame.index} ({frame.name}) has {len(missing)} unclassified object name(s): "
            + ", ".join(repr(n) for n in missing[:20])
        )


def decode_kcboxb(data: bytes) -> dict[str, Any]:
    """Decode the known fields of a KcBoxB extension_data_raw block (little-endian).

    Offsets:
        0      u16     box width           confirmado por el orquestador (A18a-bis)
        2      u16     box height          confirmado por el orquestador (A18a-bis)
        20     u32     image handle        confirmado por el orquestador (A18a-bis)
        4..7   u32     flags               sin confirmar (visto: 22 06 04 00)
        8..19  3x u32  colors              sin confirmar (visto: ffff0000 x3)
        24     u32     (visto: 18)         sin confirmar, no se exporta
        36..           parece un LOGFONT   sin confirmar, no se exporta
    """
    if len(data) < 24:
        raise ValueError(f"KcBoxB data too short: {len(data)} bytes")
    width, height, flags_raw, c0, c1, c2, image = struct.unpack_from("<HHIIIII", data, 0)
    return {
        "width": width,
        "height": height,
        "image": image,
        "flags_raw": flags_raw,
        "colors_raw": [c0, c1, c2],
    }


def extract_parallax_setup(
    fe: mfa_reader.FrameEventsData,
    piece_names: set[str],
    setup_event: int | tuple[int, ...],
) -> dict[str, dict[str, int | float]]:
    """Read the constants each parallax piece receives in AltVal D, E, F, G at frame setup."""
    indices = (setup_event,) if isinstance(setup_event, int) else setup_event
    events = [next(ev for ev in fe.events if ev.index == index) for index in indices]
    values: dict[str, dict[str, int | float]] = {}
    for a in (action for event in events for action in event.actions):
        if a.object_name not in piece_names or a.code != 31 or len(a.params) < 2:
            continue
        if a.params[0].kind != "alterable_value" or a.params[1].kind != "expression":
            continue
        key = PARALLAX_VALUE_KEYS.get(a.params[0].value.get("index"))
        if key is None:
            continue
        constant = a.params[1].value.get("constant_value")
        if not isinstance(constant, (int, float)):
            raise ValueError(
                f"Frame {fe.frame_index}: non-constant parallax value {key} for {a.object_name!r}"
            )
        values.setdefault(a.object_name, {})[key] = constant

    missing = sorted(piece_names - values.keys())
    if missing:
        raise ValueError(
            f"Frame {fe.frame_index}: {format_event_refs(setup_event)} assigns no value to "
            f"{', '.join(map(repr, missing))}"
        )
    return values


def format_event_refs(setup_event: int | tuple[int, ...]) -> str:
    """'event #236' or 'events #402, #403'."""
    if isinstance(setup_event, int):
        return f"event #{setup_event}"
    return "events " + ", ".join(f"#{index}" for index in setup_event)


def build_parallax_entry(
    obj: mfa_reader.ObjectItem,
    inst: mfa_reader.InstanceInfo,
    setup: dict[str, int | float],
) -> dict[str, Any]:
    """Build one 'parallax' entry; D..G stay None when the setup event does not assign them."""
    if obj.extra.get("extension_name") != "KcBoxB":
        raise ValueError(f"Parallax object {obj.name!r} is not a KcBoxB: {obj.extra.get('extension_name')!r}")
    box = decode_kcboxb(obj.extra["extension_data_raw"])
    return {
        "object": obj.name,
        "handle": obj.handle,
        "x": inst.x,
        "y": inst.y,
        "layer": inst.layer,
        "width": box["width"],
        "height": box["height"],
        "image": box["image"],
        "flags_raw": box["flags_raw"],
        "colors_raw": box["colors_raw"],
        "alterable_values": [
            {"name": av.get("name", ""), "value": av.get("value", 0)}
            for av in obj.extra.get("alterable_values", [])
        ],
        **{key: setup.get(key) for key in PARALLAX_VALUE_KEYS.values()},
    }


def _extract_marker_and_offset(expr_val: dict[str, Any], expected_expr_name: str) -> tuple[str | None, int]:
    """Parse expressions like X('Player_StartingPointSonic') + 16 or X('marker')."""
    tokens = expr_val.get("tokens", [])
    if not tokens:
        return None, 0
    t0 = tokens[0]
    if t0.get("kind") != "obj_expr" or t0.get("expr_name") != expected_expr_name:
        return None, 0
    marker_name = t0.get("object_name")
    if len(tokens) == 1:
        return marker_name, 0
    if (
        len(tokens) == 3
        and tokens[1].get("kind") == "op"
        and tokens[1].get("op") in ("+", "-")
        and tokens[2].get("kind") == "int"
    ):
        delta = int(tokens[2]["value"])
        if tokens[1]["op"] == "-":
            delta = -delta
        return marker_name, delta
    return None, 0


def _check_sprite_pixel_overlap(
    mfa: mfa_reader.MFAReader,
    img_a_handle: int,
    ax: int,
    ay: int,
    img_b_handle: int,
    bx: int,
    by: int,
) -> bool:
    """Return True if two Active sprites overlap on at least one opaque pixel."""
    ia = mfa.images.get(img_a_handle)
    ib = mfa.images.get(img_b_handle)
    if ia is None or ib is None:
        return False
    ax0, ay0 = ax - ia.hotspot_x, ay - ia.hotspot_y
    bx0, by0 = bx - ib.hotspot_x, by - ib.hotspot_y
    x0 = max(ax0, bx0)
    y0 = max(ay0, by0)
    x1 = min(ax0 + ia.width, bx0 + ib.width)
    y1 = min(ay0 + ia.height, by0 + ib.height)
    if x0 >= x1 or y0 >= y1:
        return False
    aa = mfa.decode_image(img_a_handle).getchannel("A")
    ab = mfa.decode_image(img_b_handle).getchannel("A")
    for py in range(y0, y1):
        for px in range(x0, x1):
            if aa.getpixel((px - ax0, py - ay0)) > 0 and ab.getpixel((px - bx0, py - by0)) > 0:
                return True
    return False


def extract_player_starts(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    fe: mfa_reader.FrameEventsData,
) -> dict[str, dict[str, Any] | None]:
    """Derive player_start for sonic, tails, knuckles directly from FrameEvents and markers."""
    char_by_gv1 = {0: "sonic", 1: "tails", 2: "knuckles"}

    # Locate placed (flags==0) instances by object name
    inst_by_name: dict[str, list[mfa_reader.InstanceInfo]] = {}
    obj_by_name: dict[str, mfa_reader.ObjectItem] = {}
    for obj in frame.objects.values():
        obj_by_name[obj.name] = obj
    for inst_idx, inst in enumerate(frame.instances):
        if inst.flags != 0:
            continue
        obj = frame.objects.get(inst.handle)
        if obj is not None:
            inst_by_name.setdefault(obj.name, []).append(inst)

    # Locate facing-left event: Player overlaps 'Start the level facing left' -> AltVal(16:Q) = -1
    facing_left_event_ref: dict[str, Any] | None = None
    facing_left_obj_name: str | None = None
    for ev in fe.events:
        overlaps_fl = None
        for c in ev.conditions:
            if c.object_name == "Player" and c.code == -4 and c.params and c.params[0].kind == "object":
                cand = str(c.params[0].value.get("object_name", ""))
                if "facing left" in cand.lower():
                    overlaps_fl = cand
        if overlaps_fl is None:
            continue
        sets_q_neg1 = False
        for a in ev.actions:
            if (
                a.object_name == "Player_MovementValues"
                and a.code == 31
                and len(a.params) >= 2
                and a.params[0].kind == "alterable_value"
                and a.params[0].value.get("index") == 16
                and a.params[1].kind == "expression"
                and a.params[1].value.get("constant_value") == -1
            ):
                sets_q_neg1 = True
                break
        if sets_q_neg1:
            facing_left_obj_name = overlaps_fl
            facing_left_event_ref = {"group": ev.group_id, "event": ev.index}
            break

    player_obj = obj_by_name.get("Player")
    fl_obj = obj_by_name.get(facing_left_obj_name) if facing_left_obj_name else None
    fl_insts = inst_by_name.get(facing_left_obj_name, []) if facing_left_obj_name else []

    starts: dict[str, dict[str, Any] | None] = {
        "sonic": None,
        "tails": None,
        "knuckles": None,
    }

    for ev in fe.events:
        has_sof = any(c.object_type == -3 and c.code == -1 for c in ev.conditions)
        if not has_sof:
            continue
        char_id: int | None = None
        for c in ev.conditions:
            if (
                c.object_type == -1
                and c.code == -8
                and len(c.params) == 2
                and c.params[0].kind == "global_value"
                and c.params[0].value.get("index") == 1
                and c.params[1].kind == "comparison"
                and c.params[1].value.get("comparison") == 0
            ):
                cv = c.params[1].value.get("constant_value")
                if cv in char_by_gv1:
                    char_id = int(cv)
                    break
        if char_id is None:
            continue

        marker_x: str | None = None
        marker_y: str | None = None
        dx = 0
        dy = 0
        init_q = 1
        for a in ev.actions:
            if a.object_name == "Player_MovementValues" and a.code == 31 and len(a.params) >= 2:
                if a.params[0].kind != "alterable_value":
                    continue
                av_idx = a.params[0].value.get("index")
                if av_idx == 23 and a.params[1].kind == "expression":
                    marker_x, dx = _extract_marker_and_offset(a.params[1].value, "X")
                elif av_idx == 24 and a.params[1].kind == "expression":
                    marker_y, dy = _extract_marker_and_offset(a.params[1].value, "Y")
                elif av_idx == 16 and a.params[1].kind == "expression":
                    qv = a.params[1].value.get("constant_value")
                    if isinstance(qv, int):
                        init_q = qv

        if marker_x is None or marker_x != marker_y:
            continue
        m_insts = inst_by_name.get(marker_x, [])
        if not m_insts:
            continue
        m_inst = m_insts[0]
        px = m_inst.x + dx
        py = m_inst.y + dy
        facing_left = init_q < 0
        refs: list[dict[str, Any]] = [{"group": ev.group_id, "event": ev.index}]

        if (
            not facing_left
            and facing_left_event_ref is not None
            and player_obj is not None
            and player_obj.images
            and fl_obj is not None
            and fl_obj.images
            and fl_insts
        ):
            for fl_i in fl_insts:
                if _check_sprite_pixel_overlap(
                    mfa, player_obj.images[0], px, py, fl_obj.images[0], fl_i.x, fl_i.y
                ):
                    facing_left = True
                    refs.append(dict(facing_left_event_ref))
                    break

        char_key = char_by_gv1[char_id]
        starts[char_key] = {
            "x": px,
            "y": py,
            "facing_left": facing_left,
            "marker_object": marker_x,
            "offset": [dx, dy],
            "event_refs": refs,
        }

    return starts


def _detect_defects(
    frame: mfa_reader.FrameData,
    decor_list: list[dict[str, Any]],
    objects_list: list[dict[str, Any]],
    obj_comp_layer_idx: int | None,
    act: zones.Act,
) -> list[dict[str, Any]]:
    """Collect original-game defects (rule 11b) for notes and visual markers."""
    defects: list[dict[str, Any]] = []
    w, h = frame.width, frame.height

    # 1. Exact duplicate instances (same object_handle, x, y, layer)
    seen_decor: dict[tuple[int, int, int, int], list[dict[str, Any]]] = {}
    for d in decor_list:
        seen_decor.setdefault((d["object_handle"], d["x"], d["y"], d["layer"]), []).append(d)
    for key, items in sorted(seen_decor.items()):
        if len(items) > 1:
            d0 = items[0]
            defects.append(
                {
                    "category": "exact_duplicate",
                    "object": d0["object"],
                    "x": d0["x"],
                    "y": d0["y"],
                    "layer": d0["layer"],
                    "detail": f"Duplicado exacto x{len(items)} en ({d0['x']}, {d0['y']}) L{d0['layer']}",
                    "proposed_fix": "Eliminar la instancia duplicada al instanciar el nivel en Godot.",
                }
            )

    seen_obj: dict[tuple[int, int, int, int], list[dict[str, Any]]] = {}
    for o in objects_list:
        seen_obj.setdefault((o["object_handle"], o["x"], o["y"], o["layer"]), []).append(o)
    for key, items in sorted(seen_obj.items()):
        if len(items) > 1:
            o0 = items[0]
            defects.append(
                {
                    "category": "exact_duplicate",
                    "object": o0["object"],
                    "x": o0["x"],
                    "y": o0["y"],
                    "layer": o0["layer"],
                    "detail": f"Duplicado exacto x{len(items)} en ({o0['x']}, {o0['y']}) L{o0['layer']}",
                    "proposed_fix": "Eliminar la instancia duplicada al instanciar el nivel en Godot.",
                }
            )

    # 2. Test / debug / dead-naming objects inside the map
    for o in objects_list:
        in_map = 0 <= o["x"] < w and 0 <= o["y"] < h
        if o["object"] == "HazardEnemy_Test 2":
            defects.append(
                {
                    "category": "test_object_name",
                    "object": o["object"],
                    "x": o["x"],
                    "y": o["y"],
                    "layer": o["layer"],
                    "detail": f"Badnik Motobug funcional con nombre de prueba residual en ({o['x']}, {o['y']})",
                    "proposed_fix": "Instanciar como Motobug en el port y corregir el nombre lógico.",
                }
            )
        elif o["object"] == "ZoneSkipDebug":
            defects.append(
                {
                    "category": "debug_object",
                    "object": o["object"],
                    "x": o["x"],
                    "y": o["y"],
                    "layer": o["layer"],
                    "detail": f"Marcador de depuración residual dentro del mapa en ({o['x']}, {o['y']})",
                    "proposed_fix": "Ignorar ZoneSkipDebug en el port (no instanciar en juego).",
                }
            )
        elif o["object"] == "Boss_MechaSonic":
            defects.append(
                {
                    "category": "out_of_bounds_dead",
                    "object": o["object"],
                    "x": o["x"],
                    "y": o["y"],
                    "layer": o["layer"],
                    "detail": f"Jefe residual sin eventos fuera del borde derecho en ({o['x']}, {o['y']})",
                    "proposed_fix": "Descartar instancia residual fuera del mapa en el port.",
                }
            )
        elif not in_map:
            if o["object"] in act.intentional_out_of_bounds:
                continue
            # Object Composition Layer is the Sonic Worlds offscreen palette
            if obj_comp_layer_idx is not None and o["layer"] == obj_comp_layer_idx:
                continue
            defects.append(
                {
                    "category": "out_of_bounds",
                    "object": o["object"],
                    "x": o["x"],
                    "y": o["y"],
                    "layer": o["layer"],
                    "detail": f"Objeto en capa de nivel L{o['layer']} fuera del frame ({o['x']}, {o['y']})",
                    "proposed_fix": "No instanciar objetos de nivel fuera de [0..width_px, 0..height_px] (salvo drop inicial de Act 1 o plantillas activadas por evento).",
                }
            )

    # 3. Cross-layer duplicate of a loop half (Final Fall Act 1: Active 75)
    dup_name = act.cross_layer_duplicate_object
    if dup_name is not None:
        dup_xy: dict[tuple[int, int], list[int]] = {}
        for d in decor_list:
            if d["object"] == dup_name:
                dup_xy.setdefault((d["x"], d["y"]), []).append(d["layer"])
        for (ax, ay), ls in sorted(dup_xy.items()):
            if len(ls) > 1:
                defects.append(
                    {
                        "category": "cross_layer_duplicate",
                        "object": dup_name,
                        "x": ax,
                        "y": ay,
                        "layer": ls[-1],
                        "detail": f"{dup_name} repetido en ({ax}, {ay}) en capas {ls}",
                        "proposed_fix": "Mantener una sola instancia visual/colisión del loop en el port.",
                    }
                )

    return defects


def is_visible_at_start(obj: mfa_reader.ObjectItem) -> bool:
    """Return True if the Fusion object has the 'Visible at start' flag (0x08) set."""
    return (obj.new_object_flags & 0x08) != 0


def build_act_layout(
    mfa: mfa_reader.MFAReader,
    frame_index: int,
    mfa_sha256: str,
    kinds_doc: dict[str, Any],
    static_collision_handles: set[int],
    act: zones.Act,
) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    """Build contract-compliant layout dict and defect list for one act."""
    frame = mfa.read_frame(frame_index)
    fe = mfa.read_frame_events(frame_index)

    validate_all_frame_objects_classified(frame, kinds_doc)

    layers_out: list[dict[str, Any]] = []
    exported_layers: set[int] = set()
    layer_name_by_idx: dict[int, str] = {}
    obj_comp_layer_idx: int | None = None
    for layer in frame.layers:
        is_exported = layer.name not in NON_EXPORTED_LAYER_NAMES
        if is_exported:
            exported_layers.add(layer.index)
        if layer.name == "Object Composition Layer":
            obj_comp_layer_idx = layer.index
        layer_name_by_idx[layer.index] = layer.name
        layers_out.append(
            {
                "index": layer.index,
                "name": layer.name,
                "scroll_x": float(layer.scroll_x),
                "scroll_y": float(layer.scroll_y),
                "exported": is_exported,
            }
        )

    player_start = extract_player_starts(mfa, frame, fe)
    hidden_decor_handles = {
        int(h) for h in kinds_doc.get("hidden_decor_handles", {}).get(str(frame.index), {})
    }

    decor_raw: list[dict[str, Any]] = []
    objects_raw: list[dict[str, Any]] = []
    skipped_counts: dict[str, dict[str, Any]] = {}
    parallax_raw: list[tuple[mfa_reader.ObjectItem, mfa_reader.InstanceInfo]] = []

    def add_skipped(obj: mfa_reader.ObjectItem, reason: str) -> None:
        rec = skipped_counts.get(obj.name)
        if rec is None:
            skipped_counts[obj.name] = {
                "object": obj.name,
                "type": obj.type_name,
                "count": 1,
                "reason": reason,
            }
        else:
            rec["count"] += 1

    for inst_idx, inst in enumerate(frame.instances):
        obj = frame.objects[inst.handle]
        cls = resolve_object_classification(obj.name, frame.index, kinds_doc)
        target = cls["target"]

        # 1. Instances in non-exported layers (GUI, Level Card) always go to skipped
        if inst.layer not in exported_layers:
            lname = layer_name_by_idx.get(inst.layer, "")
            reason = "hud" if lname == "GUI" else ("level_card" if lname == "Level Card" else "non_exported_layer")
            add_skipped(obj, reason)
            continue

        # 2. Fusion event-create template refs (flags & 8 / parent_type != 0) are not placed instances
        if (inst.flags & 8) != 0 or inst.parent_type != 0:
            reason = cls["reason"] if target == "skipped" else "event_create_ref"
            add_skipped(obj, reason)
            continue

        # 3. Parallax pieces (KcBoxB) go to their own list instead of skipped
        if target == "skipped" and cls["reason"] == "parallax":
            parallax_raw.append((obj, inst))
            continue

        # 4. Objects explicitly marked skipped in final_fall_object_kinds.json
        if target == "skipped":
            add_skipped(obj, cls["reason"])
            continue

        first_image = obj.images[0] if obj.images else None

        if target == "decor":
            if obj.type_id == 0:  # Quick Backdrop
                in_col = obj.obstacle_type in ("solid", "platform")
                quick_info: dict[str, Any] | None = {
                    "width": int(obj.extra.get("width", 0)),
                    "height": int(obj.extra.get("height", 0)),
                    "shape": QUICK_SHAPE_NAMES.get(int(obj.extra.get("shape", 0)), f"unknown_{obj.extra.get('shape')}"),
                    "fill": QUICK_FILL_NAMES.get(int(obj.extra.get("fill_type", 0)), f"unknown_{obj.extra.get('fill_type')}"),
                }
            elif obj.type_id == 1:  # Backdrop
                in_col = obj.obstacle_type in ("solid", "platform")
                quick_info = None
            else:  # Active decor
                in_col = obj.handle in static_collision_handles
                quick_info = None

            decor_entry: dict[str, Any] = {
                "object": obj.name,
                "object_handle": obj.handle,
                "type": obj.type_name,
                "image": first_image,
                "x": inst.x,
                "y": inst.y,
                "layer": inst.layer,
                "draw_order": inst_idx,
                "in_collision": in_col,
                "quick": quick_info,
            }
            if obj.type_id == 2 and (not is_visible_at_start(obj) or obj.handle in hidden_decor_handles):
                decor_entry["visible_at_start"] = False
            if ROLL_TUNNEL_QUALIFIER in obj.qualifiers:
                decor_entry["roll_tunnel"] = True
            decor_raw.append(decor_entry)
            continue

        # target == "objects"
        kind = cls["kind"]
        params: dict[str, Any] = dict(cls.get("params", {}))

        if kind == "layer_switcher" and first_image is not None and first_image in mfa.images:
            ie = mfa.images[first_image]
            params["width"] = ie.width
            params["height"] = ie.height

        # Include non-zero object-level alterable values if present in MFA
        alt_vals = obj.extra.get("alterable_values", [])
        nonzero_alts = {
            (av["name"] if av.get("name") else str(idx)): av["value"]
            for idx, av in enumerate(alt_vals)
            if av.get("value", 0) != 0
        }
        if nonzero_alts:
            params["alterable_values"] = nonzero_alts

        objects_raw.append(
            {
                "id": 0,  # Assigned after sorting
                "object": obj.name,
                "object_handle": obj.handle,
                "kind": kind,
                "image": first_image,
                "x": inst.x,
                "y": inst.y,
                "layer": inst.layer,
                "params": params,
            }
        )

    # Sort deterministically by (layer, y, x, object_handle)
    decor_raw.sort(key=lambda d: (d["layer"], d["y"], d["x"], d["object_handle"]))
    objects_raw.sort(key=lambda o: (o["layer"], o["y"], o["x"], o["object_handle"]))
    for idx, item in enumerate(objects_raw):
        item["id"] = idx

    skipped_list = [skipped_counts[k] for k in sorted(skipped_counts.keys())]

    # Parallax entries keep the frame instance order
    assigned_names = {obj.name for obj, _ in parallax_raw} - set(act.parallax_unassigned)
    setup = extract_parallax_setup(fe, assigned_names, act.parallax_setup_event)
    parallax_list = [build_parallax_entry(obj, inst, setup.get(obj.name, {})) for obj, inst in parallax_raw]

    # Verify instance conservation invariant
    total_accounted = (
        len(decor_raw) + len(objects_raw) + len(parallax_list) + sum(s["count"] for s in skipped_list)
    )
    if total_accounted != len(frame.instances):
        raise AssertionError(
            f"Frame {frame.index}: instance count mismatch ({total_accounted} != {len(frame.instances)})"
        )

    defects = _detect_defects(frame, decor_raw, objects_raw, obj_comp_layer_idx, act)

    # Compose notes summarizing defects and structural quirks
    comp_count = sum(1 for o in objects_raw if obj_comp_layer_idx is not None and o["layer"] == obj_comp_layer_idx)
    note_parts: list[str] = [act.note] if act.note else []
    setup_refs = (
        f"del evento #{act.parallax_setup_event}"
        if isinstance(act.parallax_setup_event, int)
        else "de los eventos " + ", ".join(f"#{index}" for index in act.parallax_setup_event)
    )
    note_parts.append(
        f"Parallax de fondo en capa 0 mediante Extension:KcBoxB (en 'parallax': D, E, F, G salen "
        f"{setup_refs}, null si no se asignan; hipótesis sin confirmar: expr_111, expr_112 "
        f"y expr_115 son ancho de imagen, alto de imagen y desplazamiento Y). "
        f"Referencias de creación por evento (flags&8) en skipped (reason='event_create_ref'). "
        f"Instancias de plantilla en Object Composition Layer (x<0) exportadas tal cual ({comp_count} en objects) para fidelidad con el .mfa."
    )
    if defects:
        # Summarize defects concisely with exact names and coordinates
        dup_defs = [d for d in defects if d["category"] == "exact_duplicate"]
        cross_defs = [d for d in defects if d["category"] == "cross_layer_duplicate"]
        test_defs = [d for d in defects if d["category"] == "test_object_name"]
        dbg_defs = [d for d in defects if d["category"] == "debug_object"]
        dead_defs = [d for d in defects if d["category"] == "out_of_bounds_dead"]
        oob_defs = [d for d in defects if d["category"] == "out_of_bounds"]
        d_strs: list[str] = []
        if dup_defs:
            d_strs.append("duplicados exactos: " + "; ".join(f"{d['object']}@({d['x']},{d['y']}) L{d['layer']}" for d in dup_defs))
        if cross_defs:
            d_strs.append("duplicados multicapa: " + "; ".join(f"{d['object']}@({d['x']},{d['y']})" for d in cross_defs))
        if test_defs:
            d_strs.append(
                f"nombre de prueba residual HazardEnemy_Test 2 (Motobug, {len(test_defs)} inst: "
                + ", ".join(f"({d['x']},{d['y']})" for d in test_defs)
                + ")"
            )
        if dbg_defs:
            d_strs.append("debug residual: " + "; ".join(f"{d['object']}@({d['x']},{d['y']})" for d in dbg_defs))
        if dead_defs:
            d_strs.append("objeto muerto fuera del mapa: " + "; ".join(f"{d['object']}@({d['x']},{d['y']})" for d in dead_defs))
        if oob_defs:
            d_strs.append(
                f"objetos en capas de nivel fuera del mapa ({len(oob_defs)}): "
                + ", ".join(f"{d['object']}@({d['x']},{d['y']})" for d in oob_defs)
            )
        note_parts.append("Defectos del original (regla 11b): " + " | ".join(d_strs) + ".")

    layout_doc: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "frame_index": frame.index,
        "frame_name": frame.name,
        "width_px": frame.width,
        "height_px": frame.height,
        "background_color": list(frame.background_color[:3]),
        "layers": layers_out,
        "player_start": player_start,
        "decor": decor_raw,
        "objects": objects_raw,
        "skipped": skipped_list,
        "notes": " ".join(note_parts),
        "parallax": parallax_list,
    }
    return layout_doc, defects


def _draw_diamond(draw: ImageDraw.ImageDraw, cx: int, cy: int, radius: int, fill: tuple[int, int, int], outline: tuple[int, int, int]) -> None:
    pts = [(cx, cy - radius), (cx + radius, cy), (cx, cy + radius), (cx - radius, cy)]
    draw.polygon(pts, fill=fill, outline=outline)


def _draw_legend(canvas: Image.Image, kinds_present: list[str]) -> None:
    draw = ImageDraw.Draw(canvas)
    entries = [(k, KIND_COLORS[k]) for k in VALID_KINDS if k in kinds_present]
    entries.append(("player_start (rombo)", (255, 255, 255)))
    entries.append(("defecto (rojo)", DEFECT_COLOR))
    pad = 6
    row_h = 13
    box_w = 158
    box_h = pad * 2 + row_h * len(entries)
    x0 = canvas.width - box_w - 8
    y0 = 8
    draw.rectangle([x0, y0, x0 + box_w, y0 + box_h], fill=(16, 16, 24), outline=(220, 220, 220))
    for i, (label, col) in enumerate(entries):
        ry = y0 + pad + i * row_h
        if label.startswith("player_start"):
            _draw_diamond(draw, x0 + 10, ry + 5, 4, col, (0, 0, 0))
        elif label.startswith("defecto"):
            draw.rectangle([x0 + 6, ry + 1, x0 + 14, ry + 9], outline=col, width=2)
        else:
            draw.ellipse([x0 + 6, ry + 1, x0 + 14, ry + 9], fill=col, outline=(0, 0, 0))
        draw.text((x0 + 20, ry), label, fill=(240, 240, 240))


def _render_crop_scaled(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    images_dir: Path | None,
    crop_x0: int,
    crop_y0: int,
    crop_w: int,
    crop_h: int,
    scale: int = 2,
) -> Image.Image:
    """Render only a world crop [crop_x0..crop_x0+crop_w, crop_y0..crop_y0+crop_h] at 1/scale without full-frame RAM."""
    cw = max(1, (crop_w + scale - 1) // scale)
    ch = max(1, (crop_h + scale - 1) // scale)
    crop_x1 = crop_x0 + crop_w
    crop_y1 = crop_y0 + crop_h

    @functools.lru_cache(maxsize=256)
    def get_scaled(handle: int) -> Image.Image:
        if images_dir is not None:
            p = images_dir / f"{handle}.png"
            if p.exists():
                with Image.open(p) as im:
                    rgba = im.convert("RGBA")
            else:
                rgba = mfa.decode_image(handle)
        else:
            rgba = mfa.decode_image(handle)
        if scale == 1:
            return rgba
        sw = max(1, (rgba.width + scale // 2) // scale)
        sh = max(1, (rgba.height + scale // 2) // scale)
        return rgba.resize((sw, sh), Image.Resampling.BOX)

    bg = tuple(frame.background_color[:3])
    canvas = Image.new("RGB", (cw, ch), bg)
    draw = ImageDraw.Draw(canvas)

    non_exp = {l.index for l in frame.layers if l.name in NON_EXPORTED_LAYER_NAMES}
    by_layer: dict[int, list[mfa_reader.InstanceInfo]] = {}
    for inst_idx, inst in enumerate(frame.instances):
        if inst.flags == 0 and inst.layer not in non_exp:
            by_layer.setdefault(inst.layer, []).append(inst)

    for layer_idx in sorted(by_layer.keys()):
        for inst in by_layer[layer_idx]:
            obj = frame.objects.get(inst.handle)
            if obj is None:
                continue
            if obj.type_id == 0:
                raw_w = int(obj.extra.get("width", 0))
                raw_h = int(obj.extra.get("height", 0))
                qx, qy = inst.x, inst.y
                if raw_w < 0:
                    qx += raw_w
                    raw_w = -raw_w
                if raw_h < 0:
                    qy += raw_h
                    raw_h = -raw_h
                if qx >= crop_x1 or qy >= crop_y1 or qx + raw_w <= crop_x0 or qy + raw_h <= crop_y0:
                    continue
                rx0 = max(0, (qx - crop_x0) // scale)
                ry0 = max(0, (qy - crop_y0) // scale)
                rx1 = min(cw, (qx + raw_w - crop_x0 + scale - 1) // scale)
                ry1 = min(ch, (qy + raw_h - crop_y0 + scale - 1) // scale)
                if rx0 >= rx1 or ry0 >= ry1:
                    continue
                fill_type = obj.extra.get("fill_type", 0)
                if fill_type == 3 and obj.images:
                    tile = get_scaled(obj.images[0])
                    tw, th = tile.size
                    if tw > 0 and th > 0:
                        base_tx = (qx - crop_x0) // scale
                        base_ty = (qy - crop_y0) // scale
                        for ty in range(base_ty, ry1, th):
                            if ty + th <= ry0:
                                continue
                            for tx in range(base_tx, rx1, tw):
                                if tx + tw <= rx0:
                                    continue
                                cx0, cy0 = max(rx0, tx), max(ry0, ty)
                                cx1, cy1 = min(rx1, tx + tw), min(ry1, ty + th)
                                sub = tile.crop((cx0 - tx, cy0 - ty, cx1 - tx, cy1 - ty))
                                canvas.paste(sub, (cx0, cy0), sub)
                elif fill_type in (1, 2):
                    c1 = obj.extra.get("color1", [128, 128, 128, 255])
                    draw.rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=(c1[0], c1[1], c1[2]))
            elif obj.type_id == 1 and obj.images:
                ie = mfa.images.get(obj.images[0])
                if ie is None:
                    continue
                if inst.x >= crop_x1 or inst.y >= crop_y1 or inst.x + ie.width <= crop_x0 or inst.y + ie.height <= crop_y0:
                    continue
                sprite = get_scaled(obj.images[0])
                export_final_fall._paste_clipped(canvas, sprite, (inst.x - crop_x0) // scale, (inst.y - crop_y0) // scale)
            elif obj.type_id == 2 and obj.images:
                ie = mfa.images.get(obj.images[0])
                if ie is None:
                    continue
                dx = inst.x - ie.hotspot_x
                dy = inst.y - ie.hotspot_y
                if dx >= crop_x1 or dy >= crop_y1 or dx + ie.width <= crop_x0 or dy + ie.height <= crop_y0:
                    continue
                sprite = get_scaled(obj.images[0])
                export_final_fall._paste_clipped(canvas, sprite, (dx - crop_x0) // scale, (dy - crop_y0) // scale)

    get_scaled.cache_clear()
    return canvas


def render_layout_visuals(
    mfa: mfa_reader.MFAReader,
    frame_index: int,
    layout_doc: dict[str, Any],
    defects: list[dict[str, Any]],
    visual_dir: Path,
    images_dir: Path | None = None,
    tag: str = "act1",
    zone_id: str = zones.DEFAULT_ZONE_ID,
) -> list[Path]:
    """Render 1/8 full-act overlay and 1/2 1600x1000 Sonic start crop in visual_dir."""
    visual_dir.mkdir(parents=True, exist_ok=True)
    frame = mfa.read_frame(frame_index)
    w, h = frame.width, frame.height

    # 1) Full-act 1/8 view reusing B2/B4 render_frame_visual_scaled
    scale_full = 8
    img_full = export_final_fall.render_frame_visual_scaled(mfa, frame, images_dir, scale=scale_full)
    draw_full = ImageDraw.Draw(img_full)
    kinds_present = sorted({o["kind"] for o in layout_doc["objects"] if 0 <= o["x"] < w and 0 <= o["y"] < h})

    for o in layout_doc["objects"]:
        if 0 <= o["x"] < w and 0 <= o["y"] < h:
            px = o["x"] // scale_full
            py = o["y"] // scale_full
            col = KIND_COLORS.get(o["kind"], (200, 200, 200))
            draw_full.ellipse([px - 2, py - 2, px + 2, py + 2], fill=col, outline=(0, 0, 0))

    # Draw defects in red (clamped to border if outside map)
    for d in defects:
        dx = max(4, min(img_full.width - 5, d["x"] // scale_full))
        dy = max(4, min(img_full.height - 5, d["y"] // scale_full))
        draw_full.rectangle([dx - 4, dy - 4, dx + 4, dy + 4], outline=DEFECT_COLOR, width=2)

    # Draw white diamonds at each player_start
    for cname, ps in layout_doc["player_start"].items():
        if ps is None:
            continue
        sx = max(6, min(img_full.width - 7, ps["x"] // scale_full))
        sy_raw = ps["y"] // scale_full
        sy = max(6, min(img_full.height - 7, sy_raw))
        if sy_raw < 0:
            # Draw vertical drop guide down from top border
            draw_full.line([(sx, 6), (sx, min(img_full.height - 1, 2000 // scale_full))], fill=(255, 255, 255), width=1)
        _draw_diamond(draw_full, sx, sy, 6, (255, 255, 255), (0, 0, 0))
        if cname != "tails":  # Sonic & Tails share exact start coords
            lbl = f"S/T ({ps['x']},{ps['y']})" if cname == "sonic" else f"K ({ps['x']},{ps['y']})"
            lx = sx + 8
            ly = max(2, sy - 6) if cname == "sonic" else min(img_full.height - 14, sy + 8)
            tw = len(lbl) * 6 + 4
            draw_full.rectangle([lx - 2, ly - 1, lx + tw, ly + 11], fill=(16, 16, 24))
            draw_full.text((lx, ly), lbl, fill=(255, 255, 255))

    _draw_legend(img_full, kinds_present)
    full_path = visual_dir / f"{zone_id}_{tag}_1_8.png"
    img_full.save(full_path, format="PNG", optimize=True)

    # 2) 1/2 crop of 1600x1000 world px around Sonic start (800x500 output px)
    # If Sonic starts above y=0 (Act 1: y=-915), show the landing zone straight below Sonic
    # AND draw a top-edge diamond + drop guide; also clamp cleanly to frame bounds.
    sonic_ps = layout_doc["player_start"].get("sonic")
    assert sonic_ps is not None
    crop_w, crop_h = 1600, 1000
    scale_crop = 2
    target_cx = sonic_ps["x"]
    if sonic_ps["y"] < 0:
        # Center vertically around the landing floor below Sonic (y ~ 1984 -> crop y=1500..2500)
        # Wait: also keep top-edge indicator visible! Check: in Act 1, floor at x=381 is y=1984.
        target_cy = 1984
    else:
        target_cy = sonic_ps["y"]
    crop_x0 = max(0, min(w - crop_w, target_cx - crop_w // 2))
    crop_y0 = max(0, min(h - crop_h, target_cy - crop_h // 2))

    img_crop = _render_crop_scaled(mfa, frame, images_dir, crop_x0, crop_y0, crop_w, crop_h, scale=scale_crop)
    draw_crop = ImageDraw.Draw(img_crop)
    crop_kinds: set[str] = set()

    for o in layout_doc["objects"]:
        if crop_x0 <= o["x"] < crop_x0 + crop_w and crop_y0 <= o["y"] < crop_y0 + crop_h:
            px = (o["x"] - crop_x0) // scale_crop
            py = (o["y"] - crop_y0) // scale_crop
            col = KIND_COLORS.get(o["kind"], (200, 200, 200))
            crop_kinds.add(o["kind"])
            draw_crop.ellipse([px - 4, py - 4, px + 4, py + 4], fill=col, outline=(0, 0, 0))

    for d in defects:
        if crop_x0 <= d["x"] < crop_x0 + crop_w and crop_y0 <= d["y"] < crop_y0 + crop_h:
            dx = (d["x"] - crop_x0) // scale_crop
            dy = (d["y"] - crop_y0) // scale_crop
            draw_crop.rectangle([dx - 7, dy - 7, dx + 7, dy + 7], outline=DEFECT_COLOR, width=2)

    for cname, ps in layout_doc["player_start"].items():
        if ps is None or cname == "tails":
            continue
        if crop_x0 <= ps["x"] < crop_x0 + crop_w:
            sx = (ps["x"] - crop_x0) // scale_crop
            if crop_y0 <= ps["y"] < crop_y0 + crop_h:
                sy = (ps["y"] - crop_y0) // scale_crop
                _draw_diamond(draw_crop, sx, sy, 8, (255, 255, 255), (0, 0, 0))
                lbl = (
                    f"SONIC/TAILS ({ps['x']},{ps['y']}) {'<-' if ps['facing_left'] else '->'}"
                    if cname == "sonic"
                    else f"KNUCKLES ({ps['x']},{ps['y']}) {'<-' if ps['facing_left'] else '->'}"
                )
                lx = sx + 10
                ly = max(4, sy - 16) if cname == "sonic" else min(img_crop.height - 16, sy + 10)
                tw = len(lbl) * 6 + 4
                draw_crop.rectangle([lx - 2, ly - 1, lx + tw, ly + 11], fill=(16, 16, 24))
                draw_crop.text((lx, ly), lbl, fill=(255, 255, 255))
            elif cname == "sonic" and ps["y"] < crop_y0:
                # Sonic drops from above crop: draw drop trajectory + white diamond at top border
                draw_crop.line([(sx, 10), (sx, (1984 - crop_y0) // scale_crop)], fill=(255, 255, 255), width=2)
                _draw_diamond(draw_crop, sx, 10, 8, (255, 255, 255), (0, 0, 0))
                lbl = f"SONIC/TAILS drop from ({ps['x']},{ps['y']}) -> floor y=1984"
                lx, ly = sx + 12, 4
                tw = len(lbl) * 6 + 4
                draw_crop.rectangle([lx - 2, ly - 1, lx + tw, ly + 11], fill=(16, 16, 24))
                draw_crop.text((lx, ly), lbl, fill=(255, 255, 255))

    _draw_legend(img_crop, sorted(crop_kinds))
    crop_path = visual_dir / f"{zone_id}_{tag}_start_1_2.png"
    img_crop.save(crop_path, format="PNG", optimize=True)

    return [full_path, crop_path]


def build_gui_frame_entry(
    frame: mfa_reader.FrameData,
    kinds_doc: dict[str, Any],
) -> dict[str, Any]:
    """Build HUD/GUI instance metadata for one frame from objects classified as reason='hud'."""
    validate_all_frame_objects_classified(frame, kinds_doc)
    layer_name_by_idx = {layer.index: layer.name for layer in frame.layers}
    gui_layers = [layer.index for layer in frame.layers if layer.name == "GUI"]
    gui_layer_idx = gui_layers[0] if len(gui_layers) == 1 else None

    instances_out: list[dict[str, Any]] = []
    for inst_idx, inst in enumerate(frame.instances):
        if (inst.flags & 8) != 0 or inst.parent_type != 0:
            continue
        obj = frame.objects[inst.handle]
        cls = resolve_object_classification(obj.name, frame.index, kinds_doc)
        if cls["target"] != "skipped" or cls["reason"] != "hud":
            continue

        entry: dict[str, Any] = {
            "object": obj.name,
            "object_handle": obj.handle,
            "type": obj.type_name,
            "image": obj.images[0] if obj.images else None,
            "x": inst.x,
            "y": inst.y,
            "layer": inst.layer,
            "layer_name": layer_name_by_idx.get(inst.layer, ""),
            "draw_order": inst_idx,
            "visible_at_start": is_visible_at_start(obj),
        }
        if obj.type_id == 7:  # Counter
            if len(obj.images) < 10:
                raise ValueError(
                    f"Frame {frame.index}: Counter {obj.name!r} has {len(obj.images)} images (< 10 digits)"
                )
            entry["digits"] = list(obj.images[:10])
        instances_out.append(entry)

    return {
        "frame_index": frame.index,
        "frame_name": frame.name,
        "gui_layer": gui_layer_idx,
        "instances": instances_out,
    }


def build_gui_layout(
    mfa: mfa_reader.MFAReader,
    frame_indices: list[int],
    mfa_sha256: str,
    kinds_doc: dict[str, Any],
) -> dict[str, Any]:
    """Build contract-compliant gui.json dictionary across the requested frames."""
    frames_out: dict[str, Any] = {}
    for fi in frame_indices:
        frame = mfa.read_frame(fi)
        frames_out[str(fi)] = build_gui_frame_entry(frame, kinds_doc)
    return {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "frames": frames_out,
    }


def build_object_inventory(mfa: mfa_reader.MFAReader, zone: zones.Zone, kinds_doc: dict[str, Any]) -> dict[str, Any]:
    """List every object of each act with what is needed to classify it by hand."""

    def image_digest(obj: mfa_reader.ObjectItem) -> str | None:
        if not obj.images or obj.images[0] not in mfa.images:
            return None
        return hashlib.sha1(mfa.decode_image(obj.images[0]).tobytes()).hexdigest()

    # (name, first image) pairs of the base zone: a match means the same thing under the same name.
    base_looks: set[tuple[str, str | None]] = set()
    for act in zones.FINAL_FALL.acts:
        for obj in mfa.read_frame(act.frame_index).objects.values():
            base_looks.add((obj.name, image_digest(obj)))

    acts: dict[str, Any] = {}
    for act in zone.acts:
        frame = mfa.read_frame(act.frame_index)
        used_by: dict[str, list[int]] = {}
        for event in mfa.read_frame_events(act.frame_index).events:
            for name in {clause.object_name for clause in (*event.conditions, *event.actions)}:
                used_by.setdefault(name, []).append(event.index)
        by_handle: dict[int, list[mfa_reader.InstanceInfo]] = {}
        for inst in frame.instances:
            by_handle.setdefault(inst.handle, []).append(inst)
        entries: list[dict[str, Any]] = []
        for handle, obj in sorted(frame.objects.items(), key=lambda kv: (kv[1].name, kv[0])):
            insts = by_handle.get(handle, [])
            inside = [i for i in insts if 0 <= i.x < frame.width and 0 <= i.y < frame.height]
            image = mfa.images.get(obj.images[0]) if obj.images else None
            known = obj.name in kinds_doc["objects"]
            entries.append(
                {
                    "name": obj.name,
                    "handle": handle,
                    "type": obj.type_name,
                    "classification": resolve_object_classification(obj.name, frame.index, kinds_doc) if known else None,
                    "qualifiers": list(obj.qualifiers),
                    "obstacle": obj.obstacle_type,
                    "size": [image.width, image.height] if image is not None else None,
                    "instances": len(insts),
                    "inside": len(inside),
                    "layers": sorted({i.layer for i in insts}),
                    "positions": [[i.x, i.y, i.layer, i.flags] for i in (inside or insts)[:4]],
                    "same_as_base": (obj.name, image_digest(obj)) in base_looks,
                    "events": used_by.get(obj.name, []),
                }
            )
        acts[act.tag] = {
            "frame_index": frame.index,
            "frame_name": frame.name,
            "layers": [layer.name for layer in frame.layers],
            "objects": entries,
        }
    return acts


def format_object_inventory(inventory: dict[str, Any]) -> str:
    """One compact line per object, so it can be searched by name while classifying."""
    lines: list[str] = []
    for tag, act_doc in inventory.items():
        lines.append(f"# {tag} frame {act_doc['frame_index']} {act_doc['frame_name']} layers={act_doc['layers']}")
        for e in act_doc["objects"]:
            cls = e["classification"]
            known = "?" if cls is None else f"{cls['target']}:{cls.get('kind', cls['reason'][:20])}"
            size = "x".join(map(str, e["size"])) if e["size"] else "-"
            lines.append(
                f"{tag}|{e['name']}|h{e['handle']}|{e['type']}|{known}|q{e['qualifiers']}|{e['obstacle']}|{size}"
                f"|in{e['inside']}/{e['instances']}|L{e['layers']}|{e['positions'][:1]}"
                f"|{'same' if e['same_as_base'] else 'DIFF'}|ev{len(e['events'])}:{e['events'][:5]}"
            )
    return "\n".join(lines) + "\n"


def format_object_events(mfa: mfa_reader.MFAReader, zone: zones.Zone, names: set[str]) -> str:
    """The events that name any of the given objects, one clause per line."""
    lines: list[str] = []
    for act in zone.acts if names else ():
        for event in mfa.read_frame_events(act.frame_index).events:
            clauses = [("C", c) for c in event.conditions] + [("A", a) for a in event.actions]
            if not any(clause.object_name in names for _, clause in clauses):
                continue
            body = "; ".join(
                f"{mark}{'!' if mark == 'C' and clause.other_flags & 0x01 else ''} "
                f"{clause.object_name}({clause.code}) "
                f"[{', '.join(mfa_reader._format_event_param(p) for p in clause.params)}]"
                for mark, clause in clauses
            )
            lines.append(f"{act.tag}#{event.index} {body}")
    return "".join(line + "\n" for line in lines)


def export_zone_layouts(
    mfa_path: Path,
    out_dir: Path,
    zone: zones.Zone = zones.FINAL_FALL,
    kinds_path: Path | None = None,
    collision_cls_path: Path | None = None,
    visual_dir: Path | None = None,
    images_dir: Path | None = None,
) -> dict[str, Any]:
    """Export one layout JSON per act (plus gui.json) to out_dir and optionally render visual review PNGs."""
    kinds_path = kinds_path or zone.kinds_path
    collision_cls_path = collision_cls_path or zone.collision_cls_path
    kinds_doc = load_object_kinds(kinds_path)
    mfa_sha256 = compute_sha256(mfa_path)
    out_dir.mkdir(parents=True, exist_ok=True)

    results: dict[str, Any] = {}
    with mfa_reader.MFAReader(mfa_path) as mfa:
        for act in zone.acts:
            tag, fi = act.tag, act.frame_index
            static_handles = load_static_collision_handles(collision_cls_path, fi)
            layout_doc, defects = build_act_layout(mfa, fi, mfa_sha256, kinds_doc, static_handles, act)

            out_path = out_dir / f"{tag}.json"
            payload = json.dumps(layout_doc, ensure_ascii=False, indent=2) + "\n"
            out_path.write_text(payload, encoding="utf-8", newline="\n")

            visuals: list[str] = []
            if visual_dir is not None:
                vpaths = render_layout_visuals(
                    mfa, fi, layout_doc, defects, visual_dir, images_dir, tag=tag, zone_id=zone.id
                )
                visuals = [str(p) for p in vpaths]

            results[tag] = {
                "path": str(out_path),
                "bytes": out_path.stat().st_size,
                "frame_index": fi,
                "decor": len(layout_doc["decor"]),
                "objects": len(layout_doc["objects"]),
                "skipped_instances": sum(s["count"] for s in layout_doc["skipped"]),
                "parallax": len(layout_doc["parallax"]),
                "defects": len(defects),
                "visuals": visuals,
            }

        if not zone.export_gui:
            return results
        gui_doc = build_gui_layout(mfa, zone.frame_indices, mfa_sha256, kinds_doc)
        gui_path = out_dir / "gui.json"
        gui_payload = json.dumps(gui_doc, ensure_ascii=False, indent=2) + "\n"
        gui_path.write_text(gui_payload, encoding="utf-8", newline="\n")
        results["gui"] = {
            "path": str(gui_path),
            "bytes": gui_path.stat().st_size,
            "frames": {fi_s: len(fentry["instances"]) for fi_s, fentry in gui_doc["frames"].items()},
        }
    return results


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Export Act 1 and Act 2 layout JSONs of a zone from a Fusion .mfa"
    )
    parser.add_argument("mfa", type=Path, help="Path to extracted .mfa")
    parser.add_argument("out_dir", type=Path, help="Output directory for act1.json and act2.json")
    zones.add_zone_argument(parser)
    parser.add_argument("--kinds", type=Path, default=None, help="Default: <zone>_object_kinds.json")
    parser.add_argument(
        "--collision-cls", type=Path, default=None, help="Default: <zone>_collision_objects.json"
    )
    parser.add_argument(
        "--inventory",
        type=Path,
        default=None,
        help="Only write the object inventory used to classify a zone to this text file",
    )
    parser.add_argument(
        "--inventory-events",
        default="",
        help="With --inventory: comma-separated object names whose events are appended to the file",
    )
    parser.add_argument(
        "--visual-dir",
        type=Path,
        default=None,
        help="Optional directory for 1/8 and 1/2 visual review PNGs",
    )
    parser.add_argument(
        "--images",
        type=Path,
        default=None,
        help="Optional DUMP/Images directory to speed up visual rendering",
    )
    args = parser.parse_args(argv)

    zone = zones.get_zone(args.zone)
    if args.inventory is not None:
        kinds_doc = load_object_kinds(args.kinds or zone.kinds_path)
        with mfa_reader.MFAReader(args.mfa) as mfa:
            inventory = build_object_inventory(mfa, zone, kinds_doc)
            names = {n.strip() for n in args.inventory_events.split(",") if n.strip()}
            text = format_object_inventory(inventory) + format_object_events(mfa, zone, names)
        args.inventory.parent.mkdir(parents=True, exist_ok=True)
        args.inventory.write_text(text, encoding="utf-8", newline="\n")
        print(f"Wrote {args.inventory}")
        return 0

    res = export_zone_layouts(
        mfa_path=args.mfa,
        out_dir=args.out_dir,
        zone=zone,
        kinds_path=args.kinds,
        collision_cls_path=args.collision_cls,
        visual_dir=args.visual_dir,
        images_dir=args.images,
    )
    for tag, info in res.items():
        if tag == "gui":
            counts_s = ", ".join(f"F{fi_s}={cnt}" for fi_s, cnt in info["frames"].items())
            print(f"[gui] {info['path']} ({info['bytes']:,} B) | instances: {counts_s}")
            continue
        print(
            f"[{tag}] {info['path']} ({info['bytes']:,} B) | "
            f"decor={info['decor']}, objects={info['objects']}, "
            f"skipped={info['skipped_instances']}, parallax={info['parallax']}, defects={info['defects']}"
        )
        for vp in info["visuals"]:
            print(f"  visual: {vp}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
