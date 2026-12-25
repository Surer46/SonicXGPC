"""Export Special Stages (frame 6) and medium Chaos Emeralds (frame 51) from the .mfa.

Reuses tools/fusion/mfa_reader.py, tools/fusion/export_animations.py, and
tools/fusion/export_logo.py without duplicating MFA binary parsing.

Outputs under port/assets/special_stages/:
  - stages.json: 7 stage columns (assigned by real bounding-box overlap with
    Active object 41), marker catalog parsed from events #36/#53/#71-#76/
    #103-#320/#469/#555-#567, Mode 7 ex parameters + texture handle, sound
    inventory, unassigned markers, and original-defect notes.
  - animations.json: schema_version=1 manifest in the exact same format as
    port/assets/final_fall/animations.json.
  - images/manifest.json + images/<handle>.png: only new PNGs not already
    present (by exact RGBA pixels) elsewhere in port/assets/; existing images
    are referenced by path without duplication.

Usage (from worktree root):
    python -I -B tools/fusion/export_special_stages.py "<path-to-mfa>" ^
        port/assets/special_stages ^
        --sheet .scratch/especiales/hoja.png
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import export_animations  # noqa: E402
import mfa_reader  # noqa: E402
from export_logo import save_deterministic_png  # noqa: E402

SCHEMA_VERSION = 1
SPECIAL_FRAME_INDEX = 6
EMERALDS_FRAME_INDEX = 51

EMERALD_NAMES: tuple[str, ...] = (
    "green",
    "light_blue",
    "pink",
    "orange",
    "blue",
    "silver",
    "red",
)

# Visual Active objects in frame 6 to export into animations.json.
FRAME6_ACTIVE_VISUAL_NAMES: tuple[str, ...] = (
    # Characters
    "Special Sonic",
    "Special Tails",
    "Special Knuckles",
    # Roads
    "RoadBottom",
    "RoadTop",
    # In-stage goal emerald
    "Active 10",
    # Rings & sparkle
    "Object_Ring Fake",
    "Object_MovingRing",
    "Active 24",
    # Bombs
    "Active 3",
    "BombRowLeft1",
    "BombRowLeft2",
    "BombRowCentre",
    "BombRight1",
    "BombRowRight2",
    # Shadows
    "SonicShadowBottom",
    "SonicShadowTop",
    "RingShadow",
    "BombShadow",
    "BombShadowLeft",
    "BombShadowLeft 2",
    "BombShadowLeft 3",
    "BombShadowLeft 4",
    "BombShadowLeft 5",
    # Explosion
    "Boss Explosion",
    # Background stars
    "FarStars",
    "MediumStars",
    "BigStars",
    # Start card & fades
    "Card",
    "Active 50",
    "Active 51",
    "StartFade",
    "LoseFade",
    "WinFade",
    "Fade In 3",
    # Notices & results texts
    "Active 6",
    "Active 2",
    "Active 7",
    "Active 11",
    "Active 12",
    "GetEmeraldText",
    "RingBonusText",
    "PerfectText",
    "TotalText",
    "Active 17",
    # HUD Active graphics
    "GUI_ScoreTimeRings ",
    "Active 60",
    "Active 68",
    # End emeralds (results screen)
    "1green",
    "2lightblue",
    "3pink",
    "4orange",
    "5blue",
    "6silver",
    "7red",
)

# Non-Active visual objects in frame 6 (HUD counters & space backdrops).
FRAME6_NON_ACTIVE_VISUAL_NAMES: tuple[str, ...] = (
    "GUI_Rings",
    "finalmaskrings",
    "finalmaskbonustime 2",
    "finalmaskmilli 2",
    "finalmaskseconds 2",
    "Ring Bonus",
    "Perfect",
    "Total",
    "Backdrop 2",
    "Backdrop 3",
)

# Medium Chaos Emeralds in frame 51.
FRAME51_EMERALD_NAMES: tuple[str, ...] = (
    "Green Emerald",
    "L. Blue Emerald",
    "Purple Emerald",
    "Orange Emerald",
    "Blue Emerald",
    "Grey / Silver Emerald",
    "Red Emerald",
)

BOMB_ROW_LANES: dict[str, str] = {
    "BombRowLeft1": "far_left",
    "BombRowLeft2": "mid_left",
    "BombRowCentre": "center",
    "BombRight1": "mid_right",
    "BombRowRight2": "far_right",
}

RING_OR_SINGLE_BOMB_LANES: dict[int, str] = {
    0: "center",
    1: "right",
    2: "left",
}

ROAD_AND_CONTROL_ACTIONS: dict[str, tuple[str, str]] = {
    "Ringscheck": ("ring_check", "check_ring_goal"),
    "topappear": ("road", "top_road_appear"),
    "destroybottomroad": ("road", "bottom_road_destroy"),
    "bottomre-appear": ("road", "bottom_road_reappear"),
    "destroytoproad": ("road", "top_road_destroy"),
    "emeraldfinish": ("finish", "spawn_emerald_finish"),
}

# Dead/unwired marker-like objects placed in the column area of frame 6.
DEAD_COLUMN_OBJECT_NAMES: frozenset[str] = frozenset(
    {"3BBL 2", "3BBR 2", "Bottom road disappear warning"}
)


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fp:
        for chunk in iter(lambda: fp.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _rgba_key(im: Image.Image) -> tuple[int, int, str]:
    rgba = im.convert("RGBA")
    return (rgba.size[0], rgba.size[1], hashlib.sha256(rgba.tobytes()).hexdigest())


def _index_existing_port_images(assets_root: Path, exclude_dir: Path) -> dict[tuple[int, int, str], str]:
    """Map (w, h, rgba_sha256) -> repo-relative POSIX path for existing PNGs."""
    exclude_resolved = exclude_dir.resolve()
    candidates: dict[tuple[int, int, str], list[str]] = {}
    if not assets_root.is_dir():
        return {}
    for p in sorted(assets_root.rglob("*.png")):
        if exclude_resolved in p.resolve().parents or p.resolve() == exclude_resolved:
            continue
        with Image.open(p) as img:
            key = _rgba_key(img)
        rel = p.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
        candidates.setdefault(key, []).append(rel)

    # Prefer final_fall, then ui, then alphabetical for deterministic choice.
    def _rank(rel_path: str) -> tuple[int, str]:
        if "/final_fall/" in rel_path:
            return (0, rel_path)
        if "/ui/" in rel_path:
            return (1, rel_path)
        return (2, rel_path)

    return {k: sorted(v, key=_rank)[0] for k, v in candidates.items()}


def _eval_simple_timer_expr(tokens: list[dict[str, Any]], base_a: int) -> int:
    """Evaluate SpecialValues timer init expressions: A, A + k, A * k."""
    if len(tokens) == 1 and tokens[0].get("kind") == "alterable_value":
        return base_a
    if (
        len(tokens) == 3
        and tokens[0].get("kind") == "alterable_value"
        and tokens[1].get("kind") == "op"
        and tokens[2].get("kind") == "int"
    ):
        op = tokens[1]["op"]
        val = int(tokens[2]["value"])
        if op == "+":
            return base_a + val
        if op == "*":
            return base_a * val
        if op == "-":
            return base_a - val
    raise ValueError(f"Unsupported timer expression tokens: {tokens}")


def _parse_spawns_from_actions(actions: list[Any], tick: int) -> list[dict[str, Any]]:
    """Extract spawned ring/bomb entries from an event's action list."""
    created: list[str] = []
    lane_by_obj: dict[str, int] = {}
    top_objs: set[str] = set()

    for act in actions:
        if act.object_type == -5 and act.code == 0 and act.params:
            p0 = act.params[0]
            if p0.kind == "create":
                created.append(str(p0.value["create_object_name"]))
        elif act.object_type == 2 and act.code == 31 and len(act.params) >= 2:
            p_var, p_val = act.params[0], act.params[1]
            if p_var.kind == "alterable_value" and p_val.kind == "expression":
                idx = int(p_var.value["index"])
                cval = p_val.value.get("constant_value")
                if idx == 0 and cval is not None:
                    lane_by_obj[str(act.object_name)] = int(cval)
                elif idx == 25 and cval == 1:
                    top_objs.add(str(act.object_name))

    spawns: list[dict[str, Any]] = []
    for obj_name in created:
        if obj_name == "Object_Ring Fake":
            kind = "ring"
            lane_code = lane_by_obj.get(obj_name, 0)
            lane = RING_OR_SINGLE_BOMB_LANES[lane_code]
        elif obj_name == "Active 3":
            kind = "bomb"
            lane_code = lane_by_obj.get(obj_name, 0)
            lane = RING_OR_SINGLE_BOMB_LANES[lane_code]
        elif obj_name in BOMB_ROW_LANES:
            kind = "bomb"
            lane = BOMB_ROW_LANES[obj_name]
        else:
            continue
        spawns.append(
            {
                "tick": int(tick),
                "kind": kind,
                "object": obj_name,
                "lane": lane,
                "track": "top" if obj_name in top_objs else "bottom",
            }
        )
    return spawns


def parse_marker_catalog(
    frame6: mfa_reader.FrameData,
    ev6: mfa_reader.FrameEventsData,
) -> tuple[dict[str, Any], list[str]]:
    """Parse every Active object 41 overlap marker rule from frame 6 events."""
    obj_by_name = {o.name: o for o in frame6.objects.values()}
    sv_obj = obj_by_name["SpecialValues"]
    sv_base_a = int(sv_obj.extra["alterable_values"][0]["value"])

    # Index spawn events triggered by (timer_obj_name, altval_index) == value
    # in events #103..#320.
    timer_spawn_events: dict[tuple[str, int], list[tuple[int, int, list[dict[str, Any]]]]] = {}
    for ev_num in range(103, min(321, len(ev6.events) + 1)):
        ev = ev6.events[ev_num - 1]
        has_create = any(a.object_type == -5 and a.code == 0 for a in ev.actions)
        if not has_create:
            continue
        for c in ev.conditions:
            if c.object_name in ("SpecialValues", "SpecialValues 2") and c.code == -27:
                if len(c.params) >= 2 and c.params[0].kind == "alterable_value":
                    slot = int(c.params[0].value["index"])
                    cmp_info = c.params[1].value
                    if cmp_info.get("comparison_op") == "==" and cmp_info.get("constant_value") is not None:
                        val = int(cmp_info["constant_value"])
                        timer_spawn_events.setdefault((str(c.object_name), slot), []).append(
                            (ev_num, val, _parse_spawns_from_actions(ev.actions, tick=0))
                        )

    catalog: dict[str, Any] = {}
    notes: list[str] = []

    for ev_num, ev in enumerate(ev6.events, 1):
        overlap_markers: list[tuple[str, int]] = []
        for c in ev.conditions:
            if c.object_name == "Active object 41" and c.code == -14:
                for p in c.params:
                    if p.kind == "object":
                        mname = str(p.value["object_name"])
                        mhandle = int(obj_by_name[mname].handle)
                        overlap_markers.append((mname, mhandle))
        if not overlap_markers:
            continue

        for mname, mhandle in overlap_markers:
            if mname in ROAD_AND_CONTROL_ACTIONS:
                cat, action = ROAD_AND_CONTROL_ACTIONS[mname]
                catalog[mname] = {
                    "object_handle": mhandle,
                    "category": cat,
                    "action": action,
                    "events": [ev_num],
                }
                continue

            # Ring goal changes (#71-#76)
            goal_val = None
            notice_anim = None
            for a in ev.actions:
                if a.object_name == "finalmaskbonustime 2" and a.code == 80 and a.params:
                    goal_val = int(a.params[0].value["constant_value"])
                elif a.object_name == "Active 2" and a.code == 17 and a.params:
                    notice_anim = int(a.params[0].value)
            if goal_val is not None:
                catalog[mname] = {
                    "object_handle": mhandle,
                    "category": "ring_goal",
                    "goal": goal_val,
                    "notice_anim": notice_anim,
                    "events": [ev_num],
                }
                continue

            # Timer-based spawner (#103-#317)
            timer_key: tuple[str, int] | None = None
            timer_label: str | None = None
            initial_timer: int | None = None
            for a in ev.actions:
                if a.object_name in ("SpecialValues", "SpecialValues 2") and a.code == 31 and len(a.params) >= 2:
                    slot = int(a.params[0].value["index"])
                    label = str(a.params[0].value["label"])
                    tokens = a.params[1].value["tokens"]
                    initial_timer = _eval_simple_timer_expr(tokens, sv_base_a)
                    timer_key = (str(a.object_name), slot)
                    timer_label = f"{a.object_name}.{label}"
                    break

            if timer_key is not None and initial_timer is not None:
                raw_entries = timer_spawn_events.get(timer_key, [])
                spawns: list[dict[str, Any]] = []
                ev_nums = [ev_num]
                for spawn_ev_num, trigger_val, parsed_spawns in raw_entries:
                    ev_nums.append(spawn_ev_num)
                    tick = initial_timer - trigger_val
                    for sp in parsed_spawns:
                        sp_copy = dict(sp)
                        sp_copy["tick"] = int(tick)
                        spawns.append(sp_copy)
                spawns.sort(key=lambda s: (s["tick"], s["lane"], s["object"]))
                tracks = sorted({s["track"] for s in spawns})
                kinds = sorted({s["kind"] for s in spawns})
                entry: dict[str, Any] = {
                    "object_handle": mhandle,
                    "category": "rings" if kinds == ["ring"] else "bombs",
                    "track": tracks[0] if len(tracks) == 1 else "both",
                    "timer_var": timer_label,
                    "initial_timer": int(initial_timer),
                    "spawns": spawns,
                    "events": sorted(set(ev_nums)),
                }
                if mname in ("3RBR 2", "3RBR 3", "3RBR 4") and len(spawns) == 5:
                    entry["note"] = (
                        f"Nombre engañoso en el original: {mname!r} inicializa el temporizador en "
                        f"{initial_timer} y crea 5 anillos (ticks {[s['tick'] for s in spawns]})."
                    )
                catalog[mname] = entry
                continue

            # Direct spawner without timer (#236, #237)
            direct_spawns = _parse_spawns_from_actions(ev.actions, tick=0)
            if direct_spawns:
                tracks = sorted({s["track"] for s in direct_spawns})
                note = (
                    f"Defecto original en #{ev_num}: {mname!r} crea bombas directamente al solapar "
                    "Active object 41 sin guardia de temporizador ni 'Only one action when event loops'."
                )
                notes.append(note)
                catalog[mname] = {
                    "object_handle": mhandle,
                    "category": "bombs",
                    "track": tracks[0] if len(tracks) == 1 else "both",
                    "timer_var": None,
                    "initial_timer": 0,
                    "spawns": direct_spawns,
                    "events": [ev_num],
                    "note": note,
                }
                continue

            raise ValueError(f"Unclassified Active object 41 overlap marker {mname!r} at event #{ev_num}")

    return dict(sorted(catalog.items())), notes


def decode_mode7_objects(
    mfa: mfa_reader.MFAReader,
    frame6: mfa_reader.FrameData,
) -> list[dict[str, Any]]:
    """Decode Mode 7 ex and Mode 7 ex 2 extension payloads from frame 6."""
    out: list[dict[str, Any]] = []
    for name in ("Mode 7 ex", "Mode 7 ex 2"):
        obj = next(o for o in frame6.objects.values() if o.name == name)
        raw: bytes = obj.extra["extension_data_raw"]
        inst = next(i for i in frame6.instances if i.handle == obj.handle)
        width, height = struct.unpack_from("<HH", raw, 0)
        i32_params = list(struct.unpack_from("<17i", raw, 4))
        tail_flags = list(raw[72:76])
        image_handle = struct.unpack_from("<H", raw, 76)[0]
        image_name = raw[78:].split(b"\x00", 1)[0].decode("latin1")
        img_info = mfa.get_image_info(image_handle)
        out.append(
            {
                "name": name,
                "object_handle": int(obj.handle),
                "instance_pos": [int(inst.x), int(inst.y)],
                "layer": int(inst.layer),
                "viewport": [int(width), int(height)],
                "image_handle": int(image_handle),
                "image_name": image_name,
                "image_size": [int(img_info.width), int(img_info.height)],
                "raw_size": len(raw),
                "raw_i32_params_offset_4_to_72": i32_params,
                "raw_bytes_offset_72_to_76": tail_flags,
                "param_offset_56_value": int(i32_params[13]),
                "raw_hex": raw.hex(),
            }
        )
    return out


def build_stages_data(
    mfa: mfa_reader.MFAReader,
    frame6: mfa_reader.FrameData,
    ev6: mfa_reader.FrameEventsData,
    marker_catalog: dict[str, Any],
) -> tuple[list[dict[str, Any]], dict[str, Any], dict[str, Any], list[str]]:
    """Extract the 7 stage columns by real bounding-box overlap with Active object 41."""
    obj_by_name = {o.name: o for o in frame6.objects.values()}
    a41 = obj_by_name["Active object 41"]
    a41_img = mfa.get_image_info(a41.images[0])
    scanner_info = {
        "object_name": a41.name,
        "object_handle": int(a41.handle),
        "image_handle": int(a41.images[0]),
        "width": int(a41_img.width),
        "height": int(a41_img.height),
        "hotspot": [int(a41_img.hotspot_x), int(a41_img.hotspot_y)],
        "step_y_per_tick": -0.1,
    }

    # Parse initial ring_goal and top_road_initial from events #16..#22.
    stage_init: dict[int, dict[str, Any]] = {}
    for ev_num in range(16, 23):
        ev = ev6.events[ev_num - 1]
        gv = None
        for c in ev.conditions:
            if c.object_type == -1 and c.code == -8 and len(c.params) >= 2:
                if c.params[0].kind == "global_value" and c.params[0].value["index"] == 7:
                    gv = int(c.params[1].value["constant_value"])
        if gv is None:
            continue
        ring_goal = 30
        top_road_init = False
        for a in ev.actions:
            if a.object_name == "finalmaskbonustime 2" and a.code == 80 and a.params:
                ring_goal = int(a.params[0].value["constant_value"])
            elif a.object_name == "SpecialControl 2" and a.code == 31 and len(a.params) >= 2:
                if a.params[0].value["index"] == 11:
                    top_road_init = bool(int(a.params[1].value["constant_value"]))
        stage_init[gv + 1] = {
            "global_value_h": gv,
            "initial_ring_goal": ring_goal,
            "top_road_initial": top_road_init,
        }

    # Precompute bounding boxes for all marker instances.
    box_cache: dict[int, tuple[int, int, int, int]] = {}

    def _inst_box(obj_handle: int, x: int, y: int) -> tuple[int, int, int, int]:
        if obj_handle not in box_cache:
            obj = frame6.objects[obj_handle]
            im = mfa.get_image_info(obj.images[0])
            box_cache[obj_handle] = (im.hotspot_x, im.hotspot_y, im.width, im.height)
        hx, hy, w, h = box_cache[obj_handle]
        x0 = x - hx
        y0 = y - hy
        return (x0, y0, x0 + w, y0 + h)

    marker_names = set(marker_catalog.keys())
    all_marker_insts: list[dict[str, Any]] = []
    dead_column_insts: list[dict[str, Any]] = []

    for i_idx, inst in enumerate(frame6.instances):
        obj = frame6.objects.get(inst.handle)
        if obj is None:
            continue
        if obj.name in marker_names:
            x0, y0, x1, y1 = _inst_box(inst.handle, inst.x, inst.y)
            all_marker_insts.append(
                {
                    "instance_index": i_idx,
                    "type": obj.name,
                    "object_handle": int(inst.handle),
                    "x": int(inst.x),
                    "y": int(inst.y),
                    "box": [int(x0), int(y0), int(x1), int(y1)],
                }
            )
        elif obj.name in DEAD_COLUMN_OBJECT_NAMES and inst.x >= 0:
            x0, y0, x1, y1 = _inst_box(inst.handle, inst.x, inst.y)
            dead_column_insts.append(
                {
                    "instance_index": i_idx,
                    "type": obj.name,
                    "object_handle": int(inst.handle),
                    "x": int(inst.x),
                    "y": int(inst.y),
                    "box": [int(x0), int(y0), int(x1), int(y1)],
                    "reason": "Objeto sin ningún evento en frame 6 (código muerto del original).",
                }
            )

    stages: list[dict[str, Any]] = []
    assigned_indices: set[int] = set()
    notes: list[str] = []

    for stage_num in range(1, 8):
        start_name = f"Start {stage_num}"
        start_obj = obj_by_name[start_name]
        start_inst = next(i for i in frame6.instances if i.handle == start_obj.handle)
        sx, sy = int(start_inst.x), int(start_inst.y)
        ax0 = sx - int(a41_img.hotspot_x)
        ax1 = ax0 + int(a41_img.width)
        ay_start_bottom = sy - int(a41_img.hotspot_y) + int(a41_img.height)

        col_markers: list[dict[str, Any]] = []
        for item in all_marker_insts:
            bx0, by0, bx1, by1 = item["box"]
            # Real axis-aligned box overlap along the vertical upward sweep from Start.
            if ax0 < bx1 and bx0 < ax1 and by0 < ay_start_bottom:
                assigned_indices.add(item["instance_index"])
                y_first_contact = min(sy, (by1 - 1) + int(a41_img.hotspot_y))
                col_markers.append(
                    {
                        "type": item["type"],
                        "object_handle": item["object_handle"],
                        "distance": int(sy - item["y"]),
                        "first_overlap_distance": int(sy - y_first_contact),
                        "x": item["x"],
                        "y": item["y"],
                        "box": item["box"],
                    }
                )

        col_markers.sort(key=lambda m: (m["distance"], m["x"], m["y"], m["type"]))
        finishes = [m for m in col_markers if m["type"] == "emeraldfinish"]
        finish_distance = finishes[0]["distance"] if finishes else None

        init_info = stage_init[stage_num]
        stages.append(
            {
                "stage": stage_num,
                "global_value_h": init_info["global_value_h"],
                "emerald": EMERALD_NAMES[stage_num - 1],
                "start_object": start_name,
                "start_pos": [sx, sy],
                "scanner_x_range": [ax0, ax1],
                "initial_ring_goal": init_info["initial_ring_goal"],
                "top_road_initial": init_info["top_road_initial"],
                "finish_distance": finish_distance,
                "marker_count": len(col_markers),
                "markers": col_markers,
            }
        )

    palette_samples = [
        {"type": m["type"], "object_handle": m["object_handle"], "x": m["x"], "y": m["y"]}
        for m in all_marker_insts
        if m["instance_index"] not in assigned_indices and m["x"] < 0
    ]
    defects_pos = [
        {
            "type": m["type"],
            "object_handle": m["object_handle"],
            "x": m["x"],
            "y": m["y"],
            "box": m["box"],
            "reason": (
                "No solapa la caja de Active object 41 en ninguna columna "
                "(queda a 1 px a la izquierda de la columna 3: bx1=473 vs ax0=473)."
            ),
        }
        for m in all_marker_insts
        if m["instance_index"] not in assigned_indices and m["x"] >= 0
    ]

    if defects_pos:
        for d in defects_pos:
            notes.append(
                f"Marcador fuera de solape en el original: {d['type']!r} en ({d['x']}, {d['y']}), "
                f"caja {d['box']}: {d['reason']}"
            )
    if dead_column_insts:
        by_name: dict[str, int] = {}
        for d in dead_column_insts:
            by_name[d["type"]] = by_name.get(d["type"], 0) + 1
        summary = ", ".join(f"{k} x{v}" for k, v in sorted(by_name.items()))
        notes.append(
            f"Objetos sin eventos en la zona de columnas del original (código muerto, excluidos): {summary}."
        )

    unassigned = {
        "palette_samples_x_negative_count": len(palette_samples),
        "palette_samples_x_negative": sorted(palette_samples, key=lambda m: (m["type"], m["x"], m["y"])),
        "defects_x_non_negative": defects_pos,
        "dead_objects_in_columns": sorted(dead_column_insts, key=lambda m: (m["x"], m["y"], m["type"])),
    }
    return stages, scanner_info, unassigned, notes


def collect_frame6_sounds(
    ev6: mfa_reader.FrameEventsData,
    audio_json_path: Path,
    sounds_dump_dir: Path | None = None,
) -> dict[str, Any]:
    """Compare all sounds used by frame 6 against port/assets/audio/audio.json."""
    used: set[str] = set()
    for ev in ev6.events:
        for cl in (*ev.conditions, *ev.actions):
            for p in cl.params:
                if p.kind == "sample":
                    used.add(str(p.value["name"]))

    audio_data = json.loads(audio_json_path.read_text(encoding="utf-8"))
    by_name = {a["nombre"]: a for a in audio_data["audios"]}

    dump_files: dict[str, str] = {}
    if sounds_dump_dir and sounds_dump_dir.is_dir():
        dump_files = {p.stem.lower(): p.name for p in sounds_dump_dir.iterdir() if p.is_file()}

    present: list[dict[str, Any]] = []
    missing: list[dict[str, Any]] = []
    for name in sorted(used):
        if name in by_name:
            entry = by_name[name]
            present.append(
                {
                    "name": name,
                    "id": entry["id"],
                    "path": f"port/assets/audio/{entry['archivo']}",
                    "category": entry["categoria"],
                }
            )
        else:
            missing.append(
                {
                    "name": name,
                    "dump_file": dump_files.get(name.lower()),
                }
            )

    return {
        "total": len(used),
        "present_count": len(present),
        "missing_count": len(missing),
        "present_in_port": present,
        "missing_from_port": missing,
    }


def export_visual_assets(
    mfa: mfa_reader.MFAReader,
    mfa_sha256: str,
    frame6: mfa_reader.FrameData,
    frame51: mfa_reader.FrameData,
    mode7_list: list[dict[str, Any]],
    out_dir: Path,
) -> tuple[dict[str, Any], dict[str, Any]]:
    """Export animations.json, images/manifest.json, and deduplicated new PNGs."""
    f6_active_set = set(FRAME6_ACTIVE_VISUAL_NAMES)
    f6_non_active_set = set(FRAME6_NON_ACTIVE_VISUAL_NAMES)
    f51_emerald_set = set(FRAME51_EMERALD_NAMES)

    f6_active_objs = {
        h: o for h, o in frame6.objects.items() if o.type_id == 2 and o.name in f6_active_set
    }
    f51_active_objs = {
        h: o for h, o in frame51.objects.items() if o.type_id == 2 and o.name in f51_emerald_set
    }

    missing_f6_names = sorted(f6_active_set - {o.name for o in f6_active_objs.values()})
    missing_f51_names = sorted(f51_emerald_set - {o.name for o in f51_active_objs.values()})
    if missing_f6_names or missing_f51_names:
        raise ValueError(
            f"Missing expected visual objects: frame6={missing_f6_names}, frame51={missing_f51_names}"
        )

    # Collect all image handles and their owning objects.
    handle_owners: dict[int, list[dict[str, Any]]] = {}

    def _register_obj(fi: int, fname: str, obj: mfa_reader.ObjectItem) -> None:
        for ih in obj.images:
            handle_owners.setdefault(int(ih), []).append(
                {
                    "frame_index": fi,
                    "frame_name": fname,
                    "object_handle": int(obj.handle),
                    "object_name": obj.name,
                    "object_type": obj.type_name,
                }
            )

    for o in sorted(f6_active_objs.values(), key=lambda x: x.handle):
        _register_obj(frame6.index, frame6.name, o)

    non_active_out: list[dict[str, Any]] = []
    for o in sorted(frame6.objects.values(), key=lambda x: x.handle):
        if o.name in f6_non_active_set:
            _register_obj(frame6.index, frame6.name, o)
            non_active_out.append(
                {
                    "object_handle": int(o.handle),
                    "object_name": o.name,
                    "object_type": o.type_name,
                    "frame": frame6.index,
                    "images": [int(h) for h in o.images],
                }
            )

    for o in sorted(f51_active_objs.values(), key=lambda x: x.handle):
        _register_obj(frame51.index, frame51.name, o)

    for m7 in mode7_list:
        ih = int(m7["image_handle"])
        handle_owners.setdefault(ih, []).append(
            {
                "frame_index": frame6.index,
                "frame_name": frame6.name,
                "object_handle": int(m7["object_handle"]),
                "object_name": m7["name"],
                "object_type": "Extension:mode7ex",
            }
        )

    # Deduplicate against existing PNGs in port/assets/ (excluding out_dir).
    assets_root = REPO_ROOT / "port" / "assets"
    existing_index = _index_existing_port_images(assets_root, out_dir)

    images_dir = out_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)

    images_meta: dict[str, Any] = {}
    written_pngs: set[str] = set()
    reused_count = 0
    new_count = 0

    for ih in sorted(handle_owners.keys()):
        info = mfa.get_image_info(ih)
        decoded = mfa.decode_image(ih).convert("RGBA")
        key = _rgba_key(decoded)
        reused_path = existing_index.get(key)
        if reused_path is not None:
            rel_path = reused_path
            reused = True
            reused_count += 1
        else:
            out_png = images_dir / f"{ih}.png"
            save_deterministic_png(decoded, out_png)
            written_pngs.add(out_png.name)
            rel_path = out_png.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
            reused = False
            new_count += 1

        images_meta[str(ih)] = {
            "path": rel_path,
            "reused": reused,
            "width": int(info.width),
            "height": int(info.height),
            "hotspot": [int(info.hotspot_x), int(info.hotspot_y)],
            "action_point": [int(info.action_x), int(info.action_y)],
            "objects": handle_owners[ih],
        }

    # Remove stale PNGs in images_dir from prior runs.
    for p in sorted(images_dir.iterdir()):
        if not p.is_file():
            continue
        if p.name.endswith(".png") and p.name not in written_pngs:
            p.unlink()
        elif p.name.endswith(".png.import") and p.name[: -len(".import")] not in written_pngs:
            p.unlink()

    all_handles = set(handle_owners.keys())
    animations_doc = export_animations.build_animations_manifest(
        frames_objects=[
            (frame6.index, frame6.name, f6_active_objs),
            (frame51.index, frame51.name, f51_active_objs),
        ],
        source_mfa_sha256=mfa_sha256,
        image_manifest_handles=all_handles,
        image_png_handles=all_handles,
        extra_notes=[
            f"Deduplicación de imágenes: {reused_count} reutilizadas desde port/assets/, "
            f"{new_count} nuevas exportadas en port/assets/special_stages/images/."
        ],
    )
    # Fix generic final_fall note emitted by build_animations_manifest when all handles exist.
    animations_doc["notes"] = [
        n.replace("port/assets/final_fall/images/", "port/assets/special_stages/images/manifest.json")
        for n in animations_doc["notes"]
    ]

    manifest_doc = {
        "schema_version": SCHEMA_VERSION,
        "source": {
            "mfa": mfa.path.name,
            "frames": [
                {"index": frame6.index, "name": frame6.name},
                {"index": frame51.index, "name": frame51.name},
            ],
            "exporter": "tools/fusion/export_special_stages.py",
        },
        "image_count": len(images_meta),
        "new_image_count": new_count,
        "reused_image_count": reused_count,
        "non_active_objects": non_active_out,
        "images": images_meta,
    }

    return animations_doc, manifest_doc


def build_contact_sheet(
    animations_doc: dict[str, Any],
    manifest_doc: dict[str, Any],
    stages_doc: dict[str, Any],
    sheet_path: Path,
) -> None:
    """Render a visual verification sheet (.scratch/especiales/hoja.png)."""
    images_meta = manifest_doc["images"]

    # Gather representative thumbnails by section.
    sections: list[tuple[str, list[tuple[str, str]]]] = []

    def _first_frames(obj_names: list[str], max_per_obj: int = 3) -> list[tuple[str, str]]:
        by_name = {o["object_name"]: o for o in animations_doc["objects"]}
        items: list[tuple[str, str]] = []
        for name in obj_names:
            o = by_name.get(name)
            if not o:
                continue
            seen: list[int] = []
            for anim in o["animations"]:
                for d in anim["directions"]:
                    for fh in d["frames"]:
                        if fh not in seen:
                            seen.append(fh)
                        if len(seen) >= max_per_obj:
                            break
                    if len(seen) >= max_per_obj:
                        break
                if len(seen) >= max_per_obj:
                    break
            for idx, fh in enumerate(seen):
                meta = images_meta[str(fh)]
                tag = "*" if meta["reused"] else ""
                items.append((f"{name}[{idx}]{tag}", meta["path"]))
        return items

    sections.append(("PERSONAJES (Sonic / Tails / Knuckles)", _first_frames(["Special Sonic", "Special Tails", "Special Knuckles"], 4)))
    sections.append(("PISTAS Y MODE 7", _first_frames(["RoadBottom", "RoadTop"], 2) + [("Mode7 6855", images_meta["6855"]["path"])]))
    sections.append(("ANILLOS, BOMBAS, SOMBRAS, EXPLOSION", _first_frames(["Object_Ring Fake", "Active 24", "Active 3", "BombRowLeft1", "BombRowCentre", "SonicShadowBottom", "RingShadow", "BombShadow", "Boss Explosion"], 2)))
    sections.append(("ESTRELLAS, TARJETA Y AVISOS", _first_frames(["FarStars", "MediumStars", "BigStars", "Card", "Active 50", "Active 51", "Active 6", "Active 2", "Active 7", "Active 11", "Active 12"], 1)))
    sections.append(("HUD Y RESULTADOS", _first_frames(["GUI_ScoreTimeRings ", "Active 60", "GetEmeraldText", "RingBonusText", "PerfectText", "TotalText", "Active 17"], 1)))
    sections.append(("ESMERALDAS FINALES (Active 10 + resultados F6)", _first_frames(["Active 10"], 7) + _first_frames(["1green", "2lightblue", "3pink", "4orange", "5blue", "6silver", "7red"], 1)))
    sections.append(("ESMERALDAS MEDIANAS (Frame 51)", _first_frames(list(FRAME51_EMERALD_NAMES), 2)))

    cell_w, cell_h = 132, 92
    cols = 10
    pad = 12
    title_h = 22
    sheet_w = pad * 2 + cols * cell_w

    total_h = pad + 36  # Header banner
    for _, items in sections:
        rows = max(1, (len(items) + cols - 1) // cols)
        total_h += title_h + rows * cell_h + pad

    canvas = Image.new("RGBA", (sheet_w, total_h), (24, 24, 34, 255))
    draw = ImageDraw.Draw(canvas)

    header = (
        f"SPECIAL STAGES HOJA | stages={len(stages_doc['stages'])} | "
        f"catalog={len(stages_doc['marker_catalog'])} | "
        f"imgs={manifest_doc['image_count']} (new={manifest_doc['new_image_count']}, reused*={manifest_doc['reused_image_count']}) | "
        f"sounds={stages_doc['sounds']['present_count']}/{stages_doc['sounds']['total']}"
    )
    draw.text((pad, pad), header, fill=(255, 235, 120, 255))
    y = pad + 30

    for sec_title, items in sections:
        draw.rectangle([pad, y, sheet_w - pad, y + title_h - 4], fill=(44, 48, 68, 255))
        draw.text((pad + 6, y + 3), sec_title, fill=(220, 235, 255, 255))
        y += title_h

        for idx, (label, rel_path) in enumerate(items):
            r = idx // cols
            c = idx % cols
            cx = pad + c * cell_w
            cy = y + r * cell_h
            draw.rectangle([cx + 2, cy + 2, cx + cell_w - 4, cy + cell_h - 4], fill=(38, 38, 52, 255), outline=(70, 76, 98, 255))
            img_path = REPO_ROOT / rel_path
            with Image.open(img_path) as raw_im:
                im = raw_im.convert("RGBA")
                max_w, max_h = cell_w - 14, cell_h - 28
                scale = min(1.0, max_w / max(1, im.width), max_h / max(1, im.height))
                nw = max(1, int(round(im.width * scale)))
                nh = max(1, int(round(im.height * scale)))
                thumb = im.resize((nw, nh), Image.Resampling.NEAREST) if scale < 1.0 else im
                px = cx + (cell_w - nw) // 2
                py = cy + 6 + (max_h - nh) // 2
                canvas.alpha_composite(thumb, (px, py))
            short_label = label[:19]
            draw.text((cx + 6, cy + cell_h - 18), short_label, fill=(210, 215, 225, 255))

        rows = max(1, (len(items) + cols - 1) // cols)
        y += rows * cell_h + pad

    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    save_deterministic_png(canvas, sheet_path)


def export_special_stages(
    mfa_path: Path,
    out_dir: Path,
    sheet_path: Path | None = None,
) -> dict[str, Any]:
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    mfa_sha256 = _sha256_file(mfa_path)

    with mfa_reader.MFAReader(mfa_path) as mfa:
        frame6 = mfa.read_frame(SPECIAL_FRAME_INDEX)
        frame51 = mfa.read_frame(EMERALDS_FRAME_INDEX)
        ev6 = mfa.read_frame_events(SPECIAL_FRAME_INDEX)

        marker_catalog, cat_notes = parse_marker_catalog(frame6, ev6)
        stages, scanner_info, unassigned, stage_notes = build_stages_data(
            mfa, frame6, ev6, marker_catalog
        )
        mode7_list = decode_mode7_objects(mfa, frame6)
        sounds = collect_frame6_sounds(
            ev6,
            REPO_ROOT / "port" / "assets" / "audio" / "audio.json",
            mfa_path.parent / "Sounds",
        )
        animations_doc, manifest_doc = export_visual_assets(
            mfa, mfa_sha256, frame6, frame51, mode7_list, out_dir
        )

    # Attach resolved image path to mode7 entries
    for m7 in mode7_list:
        m7["image_path"] = manifest_doc["images"][str(m7["image_handle"])]["path"]

    all_notes = stage_notes + cat_notes + [
        "Mode 7 ex y Mode 7 ex 2 usan la misma textura embebida (handle 6855, 'Image 1', 320x200) "
        "y difieren solo en el parámetro int32 en offset 56 (500 en Mode 7 ex vs 1000 en Mode 7 ex 2)."
    ]

    stages_doc = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "source_frame": {
            "index": int(frame6.index),
            "name": frame6.name,
            "width": int(frame6.width),
            "height": int(frame6.height),
            "background_color": [int(c) for c in frame6.background_color[:3]],
        },
        "scanner": scanner_info,
        "stages": stages,
        "marker_catalog": marker_catalog,
        "mode7": mode7_list,
        "sounds": sounds,
        "unassigned_markers": unassigned,
        "notes": all_notes,
    }

    (out_dir / "stages.json").write_bytes(
        (json.dumps(stages_doc, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    )
    (out_dir / "animations.json").write_bytes(
        (json.dumps(animations_doc, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    )
    (out_dir / "images" / "manifest.json").write_bytes(
        (json.dumps(manifest_doc, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    )

    if sheet_path is not None:
        build_contact_sheet(animations_doc, manifest_doc, stages_doc, sheet_path)

    return {
        "stages": len(stages),
        "markers_total": sum(s["marker_count"] for s in stages),
        "catalog_count": len(marker_catalog),
        "objects": animations_doc["summary"]["object_count"],
        "images_total": manifest_doc["image_count"],
        "images_new": manifest_doc["new_image_count"],
        "images_reused": manifest_doc["reused_image_count"],
        "sounds_present": sounds["present_count"],
        "sounds_missing": sounds["missing_count"],
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export Special Stages (frame 6) and medium emeralds (frame 51)."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (port/assets/special_stages)")
    parser.add_argument("--sheet", type=Path, default=None, help="Optional contact sheet PNG path")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    stats = export_special_stages(args.mfa, args.out_dir, args.sheet)
    print(
        f"Exported Special Stages | stages={stats['stages']}, markers={stats['markers_total']}, "
        f"catalog={stats['catalog_count']}, objects={stats['objects']}, "
        f"images={stats['images_total']} (new={stats['images_new']}, reused={stats['images_reused']}), "
        f"sounds={stats['sounds_present']}/{stats['sounds_present'] + stats['sounds_missing']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
