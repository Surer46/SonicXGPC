"""Export per-act water level data (water.json) and 1/8 visual review PNGs from an .mfa.

Reuses tools/fusion/mfa_reader.py for frame/event decoding and
tools/fusion/export_final_fall.py for 1/8 scaled visual rendering.

Usage:
    python -I tools/fusion/export_water.py "<path-to-mfa>" port/assets/water/water.json
    python -I tools/fusion/export_water.py "<path-to-mfa>" port/assets/water/water.json ^
        --visual-dir "C:\\ProyectosNE\\SXGPC\\decompiled\\water" ^
        --images "C:\\...\\Images"
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Any

from PIL import ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import export_final_fall  # noqa: E402
import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1

# All playable level frames defined by the B4 contract, in ascending index order:
# 9..33 (Final Fall Act 1 .. Furious Finale Act 1), 34, 37, and 44..50 (Bonus Stages 1..7).
CONTRACT_FRAME_INDICES: list[int] = list(range(9, 34)) + [34, 37] + list(range(44, 51))

CYAN_LINE = (0, 255, 255)
ORANGE_LINE = (255, 140, 0)


def compute_sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fp:
        while True:
            chunk = fp.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def _slugify(name: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")
    return slug or "frame"


def _is_start_of_frame(ev: mfa_reader.EventEntry) -> bool:
    return (
        len(ev.conditions) == 1
        and ev.conditions[0].object_type == -3
        and ev.conditions[0].code == -1
    )


def _is_always_zero_eq_zero(ev: mfa_reader.EventEntry) -> bool:
    if len(ev.conditions) != 1:
        return False
    c = ev.conditions[0]
    if c.object_type == -1 and c.code == -1:
        return True
    if c.object_type == -1 and c.code == -3 and len(c.params) == 2:
        p0, p1 = c.params
        return (
            p0.kind == "expression"
            and p0.value.get("constant_value") == 0
            and p1.kind == "comparison"
            and p1.value.get("comparison") == 0
            and p1.value.get("constant_value") == 0
        )
    return False


def _is_initial_flags_off_default(ev: mfa_reader.EventEntry) -> bool:
    """Detect initial default water level guarded by trigger objects' flags being OFF (code -24)."""
    has_flag_off = False
    for c in ev.conditions:
        if c.code == -24 and c.object_name.lower() in ("waterlower", "waterrise"):
            has_flag_off = True
        elif c.code == -25:
            return False
        elif c.object_name == "Player" and c.code == -17:
            # e.g. Player X < 10800 (true at start of act)
            if c.params and c.params[0].kind == "comparison" and c.params[0].value.get("comparison_op") in ("<", "<="):
                continue
            return False
        else:
            return False
    return has_flag_off


def _find_flag_setters(
    fe: mfa_reader.FrameEventsData,
    frame: mfa_reader.FrameData,
) -> dict[tuple[str, int], dict[str, Any]]:
    """Map (object_name, flag_index) -> info about the event that sets that flag ON (code 35)."""
    inst_coords: dict[str, list[tuple[int, int]]] = {}
    for inst in frame.instances:
        obj = frame.objects.get(inst.handle)
        if obj is not None:
            inst_coords.setdefault(obj.name, []).append((inst.x, inst.y))

    setters: dict[tuple[str, int], dict[str, Any]] = {}
    for ev in fe.events:
        for a in ev.actions:
            if a.code == 35 and a.params:  # Set Flag ON
                flag_idx = a.params[0].value.get("constant_value") if a.params[0].kind == "expression" else a.params[0].value
                if not isinstance(flag_idx, int):
                    continue
                key = (a.object_name, flag_idx)
                if key in setters:
                    continue
                coords = inst_coords.get(a.object_name, [])
                info: dict[str, Any] = {
                    "event": ev.index,
                    "group": ev.group_id,
                    "coords": coords,
                    "player_x_threshold": None,
                    "overlap_with_player": False,
                    "summary": "",
                }
                for c in ev.conditions:
                    # Pattern: obj.x < Player.x - 50 (code -17 on obj)
                    if c.object_name == a.object_name and c.code == -17 and c.params and c.params[0].kind == "comparison":
                        expr_txt = c.params[0].value.get("text", "")
                        if "Player_MovementValues" in expr_txt and coords:
                            # Extract subtraction offset if present (e.g. - 50)
                            toks = c.params[0].value.get("tokens", [])
                            offset = 0
                            if len(toks) >= 3 and toks[-2].get("kind") == "op" and toks[-2].get("op") == "-" and toks[-1].get("kind") == "int":
                                offset = toks[-1]["value"]
                            ox = coords[0][0]
                            info["player_x_threshold"] = ox + offset + 1
                            info["summary"] = (
                                f"{a.object_name}.x < Player.x - {offset} "
                                f"({a.object_name} at x={ox}, Player.x >= {ox + offset + 1}) "
                                f"[E#{ev.index} G{ev.group_id}]"
                            )
                    # Pattern: Player overlaps obj (code -4)
                    if c.code == -4 and c.params and c.params[0].kind == "object":
                        if c.params[0].value.get("object_name") == a.object_name and "player" in c.object_name.lower():
                            info["overlap_with_player"] = True
                            pt_s = f" at ({coords[0][0]}, {coords[0][1]})" if coords else ""
                            info["summary"] = f"Player overlaps {a.object_name}{pt_s} [E#{ev.index} G{ev.group_id} sets flag {flag_idx}]"
                if not info["summary"]:
                    pt_s = f" at ({coords[0][0]}, {coords[0][1]})" if coords else ""
                    info["summary"] = f"{a.object_name} flag {flag_idx} ON{pt_s} [E#{ev.index} G{ev.group_id}]"
                setters[key] = info
    return setters


def _find_group_activations(fe: mfa_reader.FrameEventsData) -> dict[int, list[tuple[int, int | None]]]:
    activations: dict[int, list[tuple[int, int | None]]] = {}
    for ev in fe.events:
        for a in ev.actions:
            if a.object_type == -1 and a.code == 6:  # Activate Group
                for p in a.params:
                    if p.kind == "group_pointer":
                        activations.setdefault(p.value["id"], []).append((ev.index, ev.group_id))
    return activations


def _build_change_trigger(
    ev: mfa_reader.EventEntry,
    flag_setters: dict[tuple[str, int], dict[str, Any]],
    group_acts: dict[int, list[tuple[int, int | None]]],
    frame: mfa_reader.FrameData,
) -> dict[str, Any]:
    """Translate conditions of a water-level-changing event into the contract trigger dict."""
    # Check direct Player X / Player Y comparison conditions (ignore Master_Level bound and Special(-7))
    meaningful_conds = []
    for c in ev.conditions:
        if c.object_type == -1 and c.code == -7:  # Run this event once
            continue
        if c.object_name == "Master_Level" and c.code == -27:
            # Bound check on AltVal(1:B) for gradual move, not the trigger itself
            if c.params and isinstance(c.params[0].value, dict) and c.params[0].value.get("index") == 1:
                continue
        meaningful_conds.append(c)

    # Case 1: Single direct player X comparison (Player_MovementValues AltVal 23:X or Player code -17)
    if len(meaningful_conds) == 1:
        c = meaningful_conds[0]
        if c.object_name == "Player_MovementValues" and c.code == -27 and len(c.params) >= 2:
            av = c.params[0].value.get("index") if isinstance(c.params[0].value, dict) else None
            cv = c.params[1].value.get("constant_value") if c.params[1].kind == "comparison" else None
            op = c.params[1].value.get("comparison_op") if c.params[1].kind == "comparison" else None
            if av == 23 and isinstance(cv, (int, float)):
                if op == ">=":
                    return {"kind": "player_x_ge", "value": cv, "detail": ""}
                if op == ">":
                    return {"kind": "player_x_ge", "value": cv + 1, "detail": ""}
                if op == "<=":
                    return {"kind": "player_x_le", "value": cv, "detail": ""}
                if op == "<":
                    return {"kind": "player_x_le", "value": cv - 1, "detail": ""}
            if av == 24 and isinstance(cv, (int, float)):
                if op == ">=":
                    return {"kind": "player_y_ge", "value": cv, "detail": ""}
                if op == ">":
                    return {"kind": "player_y_ge", "value": cv + 1, "detail": ""}
                if op == "<=":
                    return {"kind": "player_y_le", "value": cv, "detail": ""}
                if op == "<":
                    return {"kind": "player_y_le", "value": cv - 1, "detail": ""}

    # Case 2: Group inactive + Player X > N (Wood Works Act 2 E#4)
    if (
        len(meaningful_conds) == 2
        and meaningful_conds[0].object_type == -1
        and meaningful_conds[0].code == -12
        and meaningful_conds[1].object_name == "Player"
        and meaningful_conds[1].code == -17
    ):
        p0 = meaningful_conds[1].params[0]
        cv = p0.value.get("constant_value") if p0.kind == "comparison" else None
        op = p0.value.get("comparison_op") if p0.kind == "comparison" else None
        if isinstance(cv, (int, float)):
            if op == ">":
                return {"kind": "player_x_ge", "value": cv + 1, "detail": ""}
            if op == ">=":
                return {"kind": "player_x_ge", "value": cv, "detail": ""}

    # Case 3: Flag ON on trigger object (waterlower, waterrise, switch 2, switch 3)
    flag_on_conds = [c for c in meaningful_conds if c.code == -25 and c.params]
    if len(flag_on_conds) == 1:
        fc = flag_on_conds[0]
        fidx = fc.params[0].value.get("constant_value") if fc.params[0].kind == "expression" else fc.params[0].value
        setter = flag_setters.get((fc.object_name, fidx)) if isinstance(fidx, int) else None
        if setter is not None:
            # If setter is a pure Player.x > threshold with no extra boss/x-upper conflict
            has_extra_boss_cond = any(c.object_name == "Active 64" for c in meaningful_conds)
            if setter["player_x_threshold"] is not None and not has_extra_boss_cond:
                return {"kind": "player_x_ge", "value": setter["player_x_threshold"], "detail": ""}
            detail = setter["summary"]
            if setter["coords"]:
                cx, cy = setter["coords"][0]
                if cx < 0 or cx >= frame.width or cy < 0 or cy >= frame.height:
                    detail += f" (instance offscreen at ({cx}, {cy}))"
            if has_extra_boss_cond:
                detail += " while Player.x < 10800 and boss Active 64 flag 0 OFF"
            return {"kind": "other", "value": setter["player_x_threshold"], "detail": detail}

    # Case 4: Boss group start / active (unconditional or run-once inside an activated group)
    if ev.group_id is not None and ev.group_id in group_acts and (not meaningful_conds or _is_always_zero_eq_zero(ev)):
        act_refs = ", ".join(f"E#{ei} G{gi}" for ei, gi in group_acts[ev.group_id][:3])
        return {
            "kind": "other",
            "value": None,
            "detail": f"Group {ev.group_id} activated ({act_refs})",
        }

    # Case 5: Generic structured description from conditions
    parts: list[str] = []
    for c in meaningful_conds:
        pstr = ", ".join(mfa_reader._format_event_param(p) for p in c.params)
        parts.append(f"{c.object_name}(code={c.code})[{pstr}]")
    return {
        "kind": "other",
        "value": None,
        "detail": " & ".join(parts) if parts else f"Group {ev.group_id} event #{ev.index}",
    }


def analyze_frame_water(mfa: mfa_reader.MFAReader, frame_index: int) -> dict[str, Any]:
    """Analyze a single frame's objects and events to produce its water.json entry."""
    frame = mfa.read_frame(frame_index)
    fe = mfa.read_frame_events(frame_index)
    window_w = int(mfa.header.get("window_width", 427))

    def empty_entry(notes: str = "") -> dict[str, Any]:
        return {
            "frame_index": frame.index,
            "frame_name": frame.name,
            "has_water": False,
            "initial_level_y": None,
            "surface_object": None,
            "level_source": None,
            "changes": [],
            "unparsed_events": [],
            "notes": notes,
        }

    ml_obj = next((o for o in frame.objects.values() if o.name == "Master_Level"), None)
    gwh_obj = next((o for o in frame.objects.values() if o.name == "General_Water_Horizon"), None)
    gw_obj = next((o for o in frame.objects.values() if o.name == "General_Water"), None)

    if ml_obj is None or (gwh_obj is None and gw_obj is None):
        return empty_entry()

    # Check whether General_Water was widened for 16:9 (real water acts have width >= 427;
    # untouched Sonic Worlds 4:3 template frames keep the 320px sprite 1811/5847).
    gw_width = 0
    gw_handle = None
    if gw_obj is not None and gw_obj.images:
        gw_handle = gw_obj.images[0]
        if gw_handle in mfa.images:
            gw_width = mfa.images[gw_handle].width

    gwh_hotspot_y = None
    gwh_height = None
    if gwh_obj is not None and gwh_obj.images and gwh_obj.images[0] in mfa.images:
        ie = mfa.images[gwh_obj.images[0]]
        gwh_hotspot_y = ie.hotspot_y
        gwh_height = ie.height

    # Initial Master_Level AltVal(0:A) (WaterEnabled) and AltVal(1:B) (WaterLevel)
    ml_avs = ml_obj.extra.get("alterable_values", [])
    water_enabled = ml_avs[0]["value"] == 1 if len(ml_avs) > 0 else False

    # Collect all events mutating Master_Level AltVal(1:B)
    ml1_mutations: list[tuple[mfa_reader.EventEntry, mfa_reader.EventClause]] = []
    for ev in fe.events:
        for a in ev.actions:
            if a.object_name == "Master_Level" and a.code in (31, 32, 33) and len(a.params) >= 2:
                av_idx = a.params[0].value.get("index") if isinstance(a.params[0].value, dict) else None
                if av_idx == 0 and a.code == 31 and (_is_start_of_frame(ev) or _is_always_zero_eq_zero(ev)):
                    cv0 = a.params[1].value.get("constant_value") if a.params[1].kind == "expression" else None
                    if cv0 in (0, 1):
                        water_enabled = cv0 == 1
                elif av_idx == 1:
                    ml1_mutations.append((ev, a))

    if not water_enabled or not ml1_mutations:
        return empty_entry()

    flag_setters = _find_flag_setters(fe, frame)
    group_acts = _find_group_activations(fe)

    initial_level_y: int | None = None
    initial_event_idx: int | None = None
    changes: list[dict[str, Any]] = []
    unparsed: list[dict[str, Any]] = []
    has_frame_height_expr = False

    # First pass: locate the initial water level assignment
    for ev, a in ml1_mutations:
        if a.code != 31:
            continue
        p1 = a.params[1]
        cv = p1.value.get("constant_value") if p1.kind == "expression" else None
        txt = p1.value.get("text", "") if p1.kind == "expression" else ""
        if _is_start_of_frame(ev) or (ev.group_id is None and _is_always_zero_eq_zero(ev)):
            if isinstance(cv, (int, float)):
                initial_level_y = int(cv)
                initial_event_idx = ev.index
                break
            elif "Storyboard.expr_7" in txt:
                has_frame_height_expr = True
                initial_event_idx = ev.index
                break
        elif ev.group_id is None and _is_initial_flags_off_default(ev):
            if isinstance(cv, (int, float)):
                initial_level_y = int(cv)
                initial_event_idx = ev.index
                break

    if has_frame_height_expr and initial_level_y is None:
        return empty_entry()

    # Second pass: parse remaining mutations into changes (or unparsed_events)
    for ev, a in ml1_mutations:
        if ev.index == initial_event_idx:
            continue
        p1 = a.params[1]
        cv = p1.value.get("constant_value") if p1.kind == "expression" else None
        if a.code == 31:  # Set AltVal(1:B) = target_y (instant jump)
            if not isinstance(cv, (int, float)):
                unparsed.append({"event": ev.index, "reason": f"Non-constant Set Master_Level.B expression: {p1.value.get('text', '')}"})
                continue
            trig = _build_change_trigger(ev, flag_setters, group_acts, frame)
            changes.append(
                {
                    "trigger": trig,
                    "target_y": int(cv),
                    "speed_px_per_frame": None,
                    "event_ref": {"group": ev.group_id, "event": ev.index},
                }
            )
        elif a.code in (32, 33):  # Add (32) / Sub (33) AltVal(1:B) (gradual movement)
            if not isinstance(cv, (int, float)):
                unparsed.append({"event": ev.index, "reason": f"Non-constant delta on Master_Level.B: {p1.value.get('text', '')}"})
                continue
            speed = abs(float(cv))
            # Find bound condition on Master_Level AltVal(1:B) (e.g. > 1200, < 1876)
            bound_y: int | None = None
            for c in ev.conditions:
                if c.object_name == "Master_Level" and c.code == -27 and len(c.params) >= 2:
                    av = c.params[0].value.get("index") if isinstance(c.params[0].value, dict) else None
                    bval = c.params[1].value.get("constant_value") if c.params[1].kind == "comparison" else None
                    if av == 1 and isinstance(bval, (int, float)):
                        bound_y = int(bval)
                        break
            if bound_y is None:
                unparsed.append({"event": ev.index, "reason": f"Gradual water change without Master_Level.B bound condition"})
                continue
            trig = _build_change_trigger(ev, flag_setters, group_acts, frame)
            changes.append(
                {
                    "trigger": trig,
                    "target_y": bound_y,
                    "speed_px_per_frame": speed,
                    "event_ref": {"group": ev.group_id, "event": ev.index},
                }
            )

    # Determine if this frame actually has playable/visible water:
    # 1) General_Water must be maintained for the 16:9 viewport (width >= window_width = 427).
    #    Untouched 4:3 template frames (e.g. Desert Dash 1/2 with y=3500 in empty void,
    #    Golden Gate 1/2 with y=5050/11100 and dead offscreen switches) have width=320.
    # 2) At least one water level (initial or a change target_y) must be < frame.height.
    any_in_frame = (initial_level_y is not None and initial_level_y < frame.height) or any(
        ch["target_y"] < frame.height for ch in changes
    )
    if gw_width < window_w or not any_in_frame or initial_level_y is None:
        return empty_entry()

    # Build informative notes (surface hotspot vs physics Y, special act quirks)
    notes_parts: list[str] = []
    if gwh_hotspot_y is not None and gwh_height is not None:
        notes_parts.append(
            f"Master_Level.AltVal(1:B) sets both underwater physics threshold (Player.Y >= level) "
            f"and General_Water top edge (hotspot_y=0); General_Water_Horizon ({gwh_height}px tall, "
            f"hotspot_y={gwh_hotspot_y}) is centered at level Y (visible top edge at Y-{gwh_hotspot_y})."
        )
    if initial_level_y < 0:
        notes_parts.append("Entire act starts underwater (initial_level_y < 0, horizon above frame top).")
    if frame.index == 12:
        notes_parts.append(
            "Horizontal split: E#4 sets 5797 unconditionally each tick, immediately overridden by G9: "
            "Player.X < 14600 -> 7000 (below frame H=6000, dry snowboard slope; Sonic starts at x=13) "
            "and Player.X > 14600 -> 5285 (flooded ice cavern; Knuckles starts at x=14878)."
        )
    if frame.index in (29, 30):
        notes_parts.append("General_Water uses green-subtractive tint (32,232,24 -> purple/magenta chemical liquid) with standard underwater physics and drowning timer.")

    surface_name = "General_Water_Horizon" if gwh_obj is not None else "General_Water"
    return {
        "frame_index": frame.index,
        "frame_name": frame.name,
        "has_water": True,
        "initial_level_y": initial_level_y,
        "surface_object": surface_name,
        "level_source": "event_set",
        "changes": changes,
        "unparsed_events": unparsed,
        "notes": " ".join(notes_parts),
    }


def build_water_json(mfa_path: Path) -> dict[str, Any]:
    sha256 = compute_sha256(mfa_path)
    frames_out: list[dict[str, Any]] = []
    with mfa_reader.MFAReader(mfa_path) as mfa:
        for fi in CONTRACT_FRAME_INDICES:
            frames_out.append(analyze_frame_water(mfa, fi))
    return {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": sha256,
        "frames": frames_out,
    }


def render_water_visuals(
    mfa_path: Path,
    water_data: dict[str, Any],
    visual_dir: Path,
    images_dir: Path | None = None,
    scale: int = 8,
) -> list[dict[str, Any]]:
    """Render 1/8 visual review PNGs with cyan initial_level_y and orange change target_y lines."""
    visual_dir.mkdir(parents=True, exist_ok=True)
    rendered: list[dict[str, Any]] = []
    with mfa_reader.MFAReader(mfa_path) as mfa:
        for entry in water_data["frames"]:
            if not entry["has_water"]:
                continue
            fi = entry["frame_index"]
            fr = mfa.read_frame(fi)
            img = export_final_fall.render_frame_visual_scaled(mfa, fr, images_dir, scale=scale)
            draw = ImageDraw.Draw(img)

            # Draw change target_y lines first in orange, then initial_level_y in cyan on top
            drawn_orange: list[int] = []
            for ch in entry["changes"]:
                ty = ch["target_y"]
                if ty in drawn_orange:
                    continue
                if 0 <= ty < fr.height:
                    yy = max(0, min(img.height - 1, ty // scale))
                    draw.line([(0, yy), (img.width - 1, yy)], fill=ORANGE_LINE, width=2)
                    drawn_orange.append(ty)

            iy = entry["initial_level_y"]
            if iy is not None and iy < fr.height:
                yy = max(0, min(img.height - 1, iy // scale))
                draw.line([(0, yy), (img.width - 1, yy)], fill=CYAN_LINE, width=2)

            out_name = f"frame_{fi:02d}_{_slugify(fr.name)}.png"
            out_path = visual_dir / out_name
            img.save(out_path, format="PNG", optimize=True)
            rendered.append(
                {
                    "frame_index": fi,
                    "frame_name": fr.name,
                    "file": str(out_path),
                    "size": list(img.size),
                    "initial_level_y": iy,
                    "orange_targets": drawn_orange,
                }
            )
    return rendered


def format_water_json(data: dict[str, Any]) -> str:
    return json.dumps(data, ensure_ascii=False, indent=2) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export Sonic XG water levels (water.json) from .mfa")
    parser.add_argument("mfa", type=Path, help="Path to extracted .mfa")
    parser.add_argument("output", type=Path, help="Output water.json path")
    parser.add_argument(
        "--visual-dir",
        type=Path,
        default=None,
        help="Optional output directory for 1/8 visual review PNGs (outside git)",
    )
    parser.add_argument(
        "--images",
        type=Path,
        default=None,
        help="Optional DUMP/Images directory for faster visual preview loading",
    )
    args = parser.parse_args(argv)

    data = build_water_json(args.mfa)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(format_water_json(data), encoding="utf-8", newline="\n")

    water_frames = [f for f in data["frames"] if f["has_water"]]
    print(
        f"Wrote {args.output} ({args.output.stat().st_size:,} B): "
        f"{len(water_frames)}/{len(data['frames'])} frames with water"
    )

    if args.visual_dir is not None:
        images_dir = args.images
        if images_dir is None:
            cand = args.mfa.parent / "Images"
            if cand.is_dir():
                images_dir = cand
        rendered = render_water_visuals(args.mfa, data, args.visual_dir, images_dir=images_dir, scale=8)
        for rinfo in rendered:
            print(
                f"  Rendered {Path(rinfo['file']).name} {rinfo['size']} "
                f"cyan={rinfo['initial_level_y']} orange={rinfo['orange_targets']}"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
