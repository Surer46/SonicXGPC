"""Export the Active object animations of a zone's two acts to animations.json.

The zone comes from --zone (tools/fusion/zones.py); the default is Final Fall.
Reuses tools/fusion/mfa_reader.py and tools/fusion/export_layout.py without
duplicating MFA binary parsing logic.

Usage:
    python -I tools/fusion/export_animations.py "<path-to-mfa>" ^
        port/assets/final_fall/animations.json ^
        --images port/assets/final_fall/images
    python -I tools/fusion/export_animations.py "<path-to-mfa>" ^
        port/assets/final_fall/animations.json ^
        --images port/assets/final_fall/images ^
        --sheets-dir "C:\\ProyectosNE\\SXGPC\\decompiled\\animaciones"
"""

from __future__ import annotations

import argparse
import functools
import json
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
import zones  # noqa: E402

SCHEMA_VERSION = 1

PLAYER_SHEET_OBJECTS: tuple[str, ...] = (
    "PlayerSkin_Sonic",
    "PlayerSkin_Tails",
    "Knuckles",
)

BASIC_SHEET_KINDS: tuple[str, ...] = ("ring", "monitor", "spring", "spikes")


def _normalize_animations(raw_animations: dict[int, dict[str, Any]]) -> list[dict[str, Any]]:
    """Convert MFAReader ObjectItem.animations dict into sorted, deterministic list."""
    out: list[dict[str, Any]] = []
    for anim_idx in sorted(raw_animations.keys()):
        ad = raw_animations[anim_idx]
        dirs_sorted = sorted(ad.get("directions", []), key=lambda d: int(d["direction"]))
        dirs_out: list[dict[str, Any]] = []
        for d in dirs_sorted:
            dirs_out.append(
                {
                    "direction": int(d["direction"]),
                    "min_speed": int(d["min_speed"]),
                    "max_speed": int(d["max_speed"]),
                    "repeat": int(d["repeat"]),
                    "repeat_frame": int(d["repeat_frame"]),
                    "frames": [int(h) for h in d.get("frames", [])],
                }
            )
        out.append(
            {
                "index": int(anim_idx),
                "name": str(ad.get("name", "")),
                "directions": dirs_out,
            }
        )
    return out


def build_animations_manifest(
    frames_objects: list[tuple[int, str, dict[int, mfa_reader.ObjectItem]]],
    source_mfa_sha256: str,
    image_manifest_handles: set[int] | None = None,
    image_png_handles: set[int] | None = None,
    extra_notes: list[str] | None = None,
    zone_id: str = zones.DEFAULT_ZONE_ID,
) -> dict[str, Any]:
    """Build deterministic schema_version=1 animations manifest from frame object dicts.

    Deduplicates Active objects sharing the same object_handle across frames. If two
    frames share an object_handle with differing animations, keeps separate entries
    keyed by frame and records a note. If the same object_name appears under multiple
    handles with different animations, keeps each handle separate and records it in notes.
    """
    source_frames = [
        {"index": int(fi), "name": str(fname)}
        for fi, fname, _ in sorted(frames_objects, key=lambda item: int(item[0]))
    ]

    by_handle: dict[int, dict[str, Any]] = {}
    split_same_handle: list[dict[str, Any]] = []
    notes: list[str] = []

    for fi, _fname, obj_map in sorted(frames_objects, key=lambda item: int(item[0])):
        for oh in sorted(obj_map.keys()):
            obj = obj_map[oh]
            if obj.type_id != 2 or not obj.animations:
                continue
            norm_anims = _normalize_animations(obj.animations)
            if oh not in by_handle:
                by_handle[oh] = {
                    "object_handle": int(oh),
                    "object_name": str(obj.name),
                    "frames": [int(fi)],
                    "animations": norm_anims,
                }
            else:
                existing = by_handle[oh]
                if existing["animations"] == norm_anims and existing["object_name"] == str(obj.name):
                    if int(fi) not in existing["frames"]:
                        existing["frames"].append(int(fi))
                        existing["frames"].sort()
                else:
                    split_same_handle.append(
                        {
                            "object_handle": int(oh),
                            "object_name": str(obj.name),
                            "frames": [int(fi)],
                            "animations": norm_anims,
                        }
                    )
                    notes.append(
                        f"Handle compartido con diferencias entre actos: handle={oh} "
                        f"({existing['object_name']!r} en frames {existing['frames']} vs "
                        f"{obj.name!r} en frame {fi}); mantenido separado."
                    )

    objects_list = [by_handle[h] for h in sorted(by_handle.keys())]
    if split_same_handle:
        objects_list.extend(sorted(split_same_handle, key=lambda e: (e["object_handle"], e["frames"])))
        objects_list.sort(key=lambda e: (e["object_handle"], e["frames"]))

    # Track same object_name across distinct handles
    by_name: dict[str, list[dict[str, Any]]] = {}
    for entry in objects_list:
        by_name.setdefault(entry["object_name"], []).append(entry)

    same_name_diff_anims: list[str] = []
    same_name_same_anims: list[str] = []
    for name in sorted(by_name.keys()):
        entries = by_name[name]
        if len(entries) <= 1:
            continue
        first_anims = entries[0]["animations"]
        desc = ", ".join(f"h={e['object_handle']}(F{','.join(str(x) for x in e['frames'])})" for e in entries)
        if any(e["animations"] != first_anims for e in entries[1:]):
            same_name_diff_anims.append(f"{name} [{desc}]")
        else:
            same_name_same_anims.append(f"{name} [{desc}]")

    # Gather image handle statistics and check against images/ manifest + PNGs
    unique_images: set[int] = set()
    missing_manifest: set[int] = set()
    missing_png: set[int] = set()
    anim_total = 0
    dir_total = 0
    any_non_empty_name = False

    for entry in objects_list:
        for anim in entry["animations"]:
            anim_total += 1
            if anim["name"]:
                any_non_empty_name = True
            for d in anim["directions"]:
                dir_total += 1
                for ih in d["frames"]:
                    unique_images.add(ih)
                    if image_manifest_handles is not None and ih not in image_manifest_handles:
                        missing_manifest.add(ih)
                    if image_png_handles is not None and ih not in image_png_handles:
                        missing_png.add(ih)

    missing_all = sorted(missing_manifest | missing_png)

    if not any_non_empty_name and anim_total > 0:
        notes.append(
            "Todos los nombres de animación están vacíos (\"\") en el .mfa reconstruido desde el .exe "
            "por NebulaFD (Clickteam Fusion descarta los nombres de animación del editor al compilar)."
        )

    if same_name_diff_anims:
        notes.append(
            f"Objetos con mismo nombre y animaciones distintas entre actos ({len(same_name_diff_anims)}, "
            f"separados por object_handle): " + "; ".join(same_name_diff_anims) + "."
        )
    if same_name_same_anims:
        notes.append(
            f"Objetos con mismo nombre y distinto object_handle pero animaciones idénticas entre actos "
            f"({len(same_name_same_anims)}, separados por object_handle): " + "; ".join(same_name_same_anims) + "."
        )

    if missing_all:
        notes.append(
            f"Handles de imagen faltantes en port/assets/{zone_id}/images/ ({len(missing_all)}): "
            f"{missing_all} (manifest={sorted(missing_manifest)}, png={sorted(missing_png)})."
        )
    elif image_manifest_handles is not None or image_png_handles is not None:
        notes.append(
            f"Verificación de imágenes: {len(unique_images)}/{len(unique_images)} handles únicos "
            f"existen en port/assets/{zone_id}/images/ (PNG y manifest.json); 0 faltantes."
        )

    if extra_notes:
        notes.extend(extra_notes)

    return {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": str(source_mfa_sha256),
        "source_frames": source_frames,
        "summary": {
            "object_count": len(objects_list),
            "animation_count": anim_total,
            "direction_count": dir_total,
            "unique_image_handles": len(unique_images),
            "missing_image_handles": missing_all,
        },
        "objects": objects_list,
        "notes": notes,
    }


def detect_animation_defects(
    frames_data: list[mfa_reader.FrameData],
    frames_events: list[mfa_reader.FrameEventsData],
) -> list[str]:
    """Scan a zone's frames and events to collect factual Regla 11b defect notes.

    The checks that name Final Fall frames (9, 10) only apply to that zone.
    """
    notes: list[str] = []
    frames_by_idx = {f.index: f for f in frames_data}
    events_by_idx = {fe.frame_index: fe for fe in frames_events}

    # 1. Events referencing an animation index that does not exist on the target Active object
    missing_refs: list[str] = []
    # 2. Condition c=-2 ("has animation finished") targeting an animation with repeat == 0 (loops forever)
    infinite_finish_refs: list[str] = []
    # 3. Objects whose animation frame is driven by action a=40 (Force animation frame)
    forced_frame_objs: set[tuple[int, str]] = set()

    for fi in sorted(events_by_idx.keys()):
        fr = frames_by_idx[fi]
        fe = events_by_idx[fi]
        for ev in fe.events:
            for a in ev.actions:
                if a.object_type == 2 and a.code == 40:
                    forced_frame_objs.add((fi, a.object_name))
            for clause in (*ev.conditions, *ev.actions):
                if clause.object_type != 2 or not clause.params:
                    continue
                is_change = (not clause.is_condition) and clause.code == 17
                is_cond_anim = clause.is_condition and clause.code in (-2, -3)
                if not (is_change or is_cond_anim):
                    continue
                p0 = clause.params[0]
                if p0.kind != "animation":
                    continue
                aidx = int(p0.value)
                evob = fe.evob.get(clause.object_info)
                obj = fr.objects.get(evob.item_handle) if (evob and evob.item_handle is not None) else None
                if obj is None:
                    cands = [o for o in fr.objects.values() if o.type_id == 2 and o.name == clause.object_name]
                    if len(cands) == 1:
                        obj = cands[0]
                if obj is None:
                    continue
                anims = obj.animations or {}
                if aidx not in anims:
                    tag = "C" if clause.is_condition else "A"
                    missing_refs.append(
                        f"F{fi} E#{ev.index}[G{ev.group_id}] {tag}(code={clause.code}) "
                        f"{obj.name}(h={obj.handle})->anim {aidx} (inexistente; disponibles={sorted(anims.keys())})"
                    )
                elif clause.is_condition and clause.code == -2:
                    dirs = anims[aidx].get("directions", [])
                    if dirs and all(int(d["repeat"]) == 0 for d in dirs):
                        infinite_finish_refs.append(
                            f"F{fi} E#{ev.index}[G{ev.group_id}] C(code=-2) "
                            f"{obj.name}(h={obj.handle}) anim {aidx} tiene repeat=0 (bucle infinito; condición nunca se cumple)"
                        )

    if missing_refs:
        notes.append(
            f"Defecto 11b — Animación inexistente/vacía usada por evento ({len(missing_refs)}): "
            + "; ".join(missing_refs)
            + "."
        )
    if infinite_finish_refs:
        notes.append(
            f"Defecto 11b — Condición 'animación terminada' sobre animación infinita repeat=0 ({len(infinite_finish_refs)}): "
            + "; ".join(infinite_finish_refs)
            + "."
        )

    # 4. Multi-frame animations with min_speed == 0 and max_speed == 0 without a=40 frame forcing
    zero_spd_unforced: list[str] = []
    seen_handles: set[int] = set()
    for fi in sorted(frames_by_idx.keys()):
        fr = frames_by_idx[fi]
        for oh in sorted(fr.objects.keys()):
            obj = fr.objects[oh]
            if obj.type_id != 2 or not obj.animations or oh in seen_handles:
                continue
            seen_handles.add(oh)
            for ai, ad in sorted(obj.animations.items()):
                for d in sorted(ad["directions"], key=lambda x: x["direction"]):
                    if len(d["frames"]) > 1 and d["min_speed"] == 0 and d["max_speed"] == 0:
                        if (fi, obj.name) not in forced_frame_objs:
                            zero_spd_unforced.append(
                                f"F{fi} {obj.name}(h={oh}) anim {ai} dir {d['direction']}: "
                                f"{len(d['frames'])} imágenes con speed=0 sin acción Force Frame (a=40)"
                            )
    if zero_spd_unforced:
        notes.append(
            f"Defecto 11b — Animación multi-imagen con velocidad 0 sin control manual de frame ({len(zero_spd_unforced)}): "
            + "; ".join(zero_spd_unforced)
            + "."
        )

    # 5. Direction 0 vs 16 asymmetries (speed, repeat, repeat_frame, or frame count)
    asymmetries: list[str] = []
    seen_handles.clear()
    for fi in sorted(frames_by_idx.keys()):
        fr = frames_by_idx[fi]
        for oh in sorted(fr.objects.keys()):
            obj = fr.objects[oh]
            if obj.type_id != 2 or not obj.animations or oh in seen_handles:
                continue
            seen_handles.add(oh)
            for ai, ad in sorted(obj.animations.items()):
                dmap = {int(d["direction"]): d for d in ad["directions"]}
                if 0 in dmap and 16 in dmap:
                    d0, d16 = dmap[0], dmap[16]
                    diffs: list[str] = []
                    if (d0["min_speed"], d0["max_speed"]) != (d16["min_speed"], d16["max_speed"]):
                        diffs.append(f"speed d0={d0['min_speed']}..{d0['max_speed']} vs d16={d16['min_speed']}..{d16['max_speed']}")
                    if d0["repeat"] != d16["repeat"]:
                        diffs.append(f"repeat d0={d0['repeat']} vs d16={d16['repeat']}")
                    if d0["repeat_frame"] != d16["repeat_frame"]:
                        diffs.append(f"repeat_frame d0={d0['repeat_frame']} vs d16={d16['repeat_frame']}")
                    if len(d0["frames"]) != len(d16["frames"]):
                        diffs.append(f"frames d0={len(d0['frames'])} vs d16={len(d16['frames'])}")
                    if diffs:
                        asymmetries.append(f"{obj.name}(h={oh}) anim {ai}: {', '.join(diffs)}")
    if asymmetries:
        notes.append(
            f"Defecto 11b — Asimetrías entre dir 0 (der) y dir 16 (izq) ({len(asymmetries)}): "
            + "; ".join(asymmetries)
            + "."
        )

    # 6. Act 1 vs Act 2 Tails balance event inconsistency (Player_Others.Y==0 & T==±1)
    if 9 in events_by_idx and 10 in events_by_idx:
        tails_edge: dict[tuple[int, int], tuple[int, int]] = {}
        for fi in (9, 10):
            for ev in events_by_idx[fi].events:
                t_val: int | None = None
                y_zero = False
                for c in ev.conditions:
                    if c.object_name == "Player_Others" and c.code == -27 and len(c.params) == 2:
                        if c.params[0].kind == "alterable_value" and c.params[1].kind == "comparison":
                            idx = c.params[0].value["index"]
                            cmp_op = c.params[1].value["comparison_op"]
                            cval = c.params[1].value["constant_value"]
                            if idx == 24 and cmp_op == "==" and cval == 0:
                                y_zero = True
                            elif idx == 19 and cmp_op == "==" and cval in (1, -1):
                                t_val = int(cval)
                if y_zero and t_val is not None:
                    for a in ev.actions:
                        if a.object_name == "PlayerSkin_Tails" and a.code == 17 and a.params and a.params[0].kind == "animation":
                            tails_edge[(fi, t_val)] = (ev.index, int(a.params[0].value))
        diffs_t: list[str] = []
        for tv in (1, -1):
            if (9, tv) in tails_edge and (10, tv) in tails_edge:
                e9, a9 = tails_edge[(9, tv)]
                e10, a10 = tails_edge[(10, tv)]
                if a9 != a10:
                    diffs_t.append(f"T=={tv}: F9 E#{e9}->anim {a9} vs F10 E#{e10}->anim {a10}")
        if diffs_t:
            notes.append(
                "Defecto 11b — Incoherencia entre actos en PlayerSkin_Tails (equilibrio en borde): "
                + "; ".join(diffs_t)
                + " (anim 28/29 existen en h=385 de Acto 2 pero no se seleccionan)."
            )

    # 7. Super Knuckles anim 16 repeated frame [5745, 5745, 7754] vs Knuckles anim 16 (3 distinct frames)
    if 9 in frames_by_idx:
        sk = next((o for o in frames_by_idx[9].objects.values() if o.type_id == 2 and o.name == "Super Knuckles"), None)
        kn = next((o for o in frames_by_idx[9].objects.values() if o.type_id == 2 and o.name == "Knuckles"), None)
        sn = next((o for o in frames_by_idx[9].objects.values() if o.type_id == 2 and o.name == "PlayerSkin_Sonic"), None)
        if sk and kn and sk.animations and kn.animations and 16 in sk.animations and 16 in kn.animations:
            sk_d0 = next((d for d in sk.animations[16]["directions"] if d["direction"] == 0), None)
            kn_d0 = next((d for d in kn.animations[16]["directions"] if d["direction"] == 0), None)
            if sk_d0 and kn_d0 and len(sk_d0["frames"]) >= 2 and sk_d0["frames"][0] == sk_d0["frames"][1] and kn_d0["frames"][0] != kn_d0["frames"][1]:
                notes.append(
                    f"Defecto 11b — Imagen repetida por error en Super Knuckles(h={sk.handle}) anim 16: "
                    f"dir 0={sk_d0['frames']} repite el primer frame (Knuckles h={kn.handle} anim 16 tiene 3 imágenes distintas {kn_d0['frames']})."
                )
        # 8. Knuckles anim 19 (used by F9 E#911 / F10 E#837) reuses 11/12 Sonic frames (and anim 18 reuses 5/5)
        if kn and sn and kn.animations and sn.animations and 19 in kn.animations and 19 in sn.animations:
            kn19 = kn.animations[19]["directions"][0]["frames"]
            sn19 = sn.animations[19]["directions"][0]["frames"]
            shared_count = sum(1 for a, b in zip(kn19, sn19) if a == b)
            if shared_count > 0:
                notes.append(
                    f"Defecto 11b — Sprites residuales de Sonic en Knuckles(h={kn.handle}): "
                    f"anim 19 (usada en F9 E#911 / F10 E#837, Y==43) comparte {shared_count}/{len(kn19)} "
                    f"imágenes con PlayerSkin_Sonic(h={sn.handle}) anim 19 (solo frame 9={kn19[9]} es Knuckles); "
                    "anim 17 y 18 (sin uso en eventos) también contienen sprites de Sonic."
                )
        # 9. Monitor_1up 2 redundant animations [1, 5, 6] duplicating [0]
        m1up = next((o for o in frames_by_idx[9].objects.values() if o.type_id == 2 and o.name == "Monitor_1up 2"), None)
        if m1up and m1up.animations and len(m1up.animations) > 1:
            base_frames = m1up.animations[0]["directions"][0]["frames"]
            extra_dups = [
                ai for ai, ad in sorted(m1up.animations.items())
                if ai != 0 and ad["directions"] and ad["directions"][0]["frames"] == base_frames
            ]
            if extra_dups:
                notes.append(
                    f"Defecto 11b — Animaciones duplicadas en Monitor_1up 2(h={m1up.handle}): "
                    f"índices {extra_dups} repiten exactamente los frames de anim 0 ({base_frames}; anim 5 con speed=14 vs 15)."
                )

    return notes


def _load_image_set(images_dir: Path) -> tuple[set[int], set[int]]:
    manifest_path = images_dir / "manifest.json"
    if not manifest_path.exists():
        raise FileNotFoundError(f"Missing images manifest: {manifest_path}")
    raw = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest_handles = {int(k) for k in raw.get("images", {}).keys()}
    png_handles = {int(p.stem) for p in images_dir.glob("*.png") if p.stem.isdigit()}
    return manifest_handles, png_handles


def render_animation_sheet(
    mfa: mfa_reader.MFAReader,
    rows: list[dict[str, Any]],
    images_dir: Path | None,
    out_path: Path,
    title: str,
    scale: int = 2,
) -> dict[str, Any]:
    """Render a 2x animation review sheet with label on the left and hotspot dots on each frame."""

    @functools.lru_cache(maxsize=512)
    def get_img(handle: int) -> Image.Image:
        if images_dir is not None:
            p = images_dir / f"{handle}.png"
            if p.exists():
                with Image.open(p) as im:
                    return im.convert("RGBA")
        return mfa.decode_image(handle)

    pad = 8
    header_h = 28
    label_w = 240
    cell_gap = 6
    row_pad_y = 6
    min_row_h = 34

    # Measure each row
    measured_rows: list[dict[str, Any]] = []
    max_row_w = label_w + pad * 2
    total_h = header_h + pad

    for row in rows:
        frames: list[int] = row["frames"]
        cell_infos: list[dict[str, Any]] = []
        row_h = min_row_h
        row_w = label_w + pad
        for ih in frames:
            ie = mfa.get_image_info(ih)
            sw = ie.width * scale
            sh = ie.height * scale
            # Allow space for hotspot if outside sprite bounds (clamped margin)
            hx_s = ie.hotspot_x * scale
            hy_s = ie.hotspot_y * scale
            extra_l = max(0, -hx_s + 4)
            extra_t = max(0, -hy_s + 4)
            extra_r = max(0, hx_s - sw + 5)
            extra_b = max(0, hy_s - sh + 5)
            cw = sw + extra_l + extra_r
            ch = sh + extra_t + extra_b
            cell_infos.append(
                {
                    "handle": ih,
                    "ie": ie,
                    "sw": sw,
                    "sh": sh,
                    "off_x": extra_l,
                    "off_y": extra_t,
                    "cw": cw,
                    "ch": ch,
                    "hx_s": hx_s,
                    "hy_s": hy_s,
                    "hs_outside": (ie.hotspot_x < 0 or ie.hotspot_x >= ie.width or ie.hotspot_y < 0 or ie.hotspot_y >= ie.height),
                }
            )
            row_h = max(row_h, ch + row_pad_y * 2)
            row_w += cw + cell_gap
        row_w += pad
        max_row_w = max(max_row_w, row_w)
        measured_rows.append({"row": row, "cells": cell_infos, "height": row_h})
        total_h += row_h

    total_h += pad
    canvas = Image.new("RGB", (max_row_w, total_h), (26, 30, 38))
    draw = ImageDraw.Draw(canvas)

    # Header bar
    draw.rectangle([0, 0, max_row_w - 1, header_h - 1], fill=(18, 21, 28))
    draw.text(
        (pad, 8),
        f"{title} | scale={scale}x | rows={len(rows)} | red+white dot = hotspot (yellow border if hotspot outside sprite)",
        fill=(235, 240, 250),
    )

    y_cur = header_h + pad
    hs_outside_list: list[tuple[str, int, int, int, int, int]] = []

    for ridx, mr in enumerate(measured_rows):
        row = mr["row"]
        rh = mr["height"]
        bg = (34, 39, 50) if (ridx % 2 == 0) else (28, 33, 42)
        draw.rectangle([0, y_cur, max_row_w - 1, y_cur + rh - 1], fill=bg)
        draw.line([(0, y_cur), (max_row_w - 1, y_cur)], fill=(52, 58, 72))

        # Left label
        draw.text((pad, y_cur + 5), row["label_top"], fill=(245, 245, 245))
        if row.get("label_bot"):
            draw.text((pad, y_cur + 19), row["label_bot"], fill=(175, 195, 220))

        x_cur = label_w + pad
        for ci in mr["cells"]:
            ih = ci["handle"]
            ie = ci["ie"]
            cell_y = y_cur + (rh - ci["ch"]) // 2
            # Subtle box around sprite area
            sx = x_cur + ci["off_x"]
            sy = cell_y + ci["off_y"]
            border_col = (240, 200, 40) if ci["hs_outside"] else (68, 76, 94)
            draw.rectangle([sx - 1, sy - 1, sx + ci["sw"], sy + ci["sh"]], outline=border_col)

            sprite = get_img(ih)
            if scale != 1:
                sprite = sprite.resize((ci["sw"], ci["sh"]), Image.Resampling.NEAREST)
            canvas.paste(sprite, (sx, sy), sprite)

            # Mark hotspot with a crisp red dot + white center
            px = sx + ci["hx_s"]
            py = sy + ci["hy_s"]
            draw.rectangle([px - 2, py - 2, px + 2, py + 2], fill=(255, 30, 60))
            draw.point((px, py), fill=(255, 255, 255))

            if ci["hs_outside"]:
                hs_outside_list.append((row["label_top"], ih, ie.hotspot_x, ie.hotspot_y, ie.width, ie.height))

            x_cur += ci["cw"] + cell_gap

        y_cur += rh

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    get_img.cache_clear()
    return {
        "path": str(out_path),
        "size": canvas.size,
        "bytes": out_path.stat().st_size,
        "rows": len(rows),
        "hotspots_outside": hs_outside_list,
    }


def _build_rows_for_object(obj_entry: dict[str, Any], include_obj_name: bool = False) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for anim in obj_entry["animations"]:
        ai = anim["index"]
        aname = anim["name"]
        for d in anim["directions"]:
            if include_obj_name:
                top = f"{obj_entry['object_name']} (h={obj_entry['object_handle']}) [{ai}]"
            else:
                top = f"[{ai:02d}] {aname}" if aname else f"[{ai:02d}]"
            spd = (
                f"{d['min_speed']}"
                if d["min_speed"] == d["max_speed"]
                else f"{d['min_speed']}..{d['max_speed']}"
            )
            rep = f"rep={d['repeat']}" + (f"@{d['repeat_frame']}" if d["repeat_frame"] else "")
            bot = f"dir={d['direction']} n={len(d['frames'])} spd={spd} {rep}"
            rows.append({"label_top": top, "label_bot": bot, "frames": d["frames"]})
    return rows


def render_review_sheets(
    mfa: mfa_reader.MFAReader,
    manifest: dict[str, Any],
    images_dir: Path | None,
    sheets_dir: Path,
    zone: zones.Zone = zones.FINAL_FALL,
) -> list[dict[str, Any]]:
    """Generate the 3 player animation sheets and the basic objects sheet (monitors/ring/springs/spikes)."""
    results: list[dict[str, Any]] = []
    objects_by_name: dict[str, list[dict[str, Any]]] = {}
    for entry in manifest["objects"]:
        objects_by_name.setdefault(entry["object_name"], []).append(entry)

    for pname in PLAYER_SHEET_OBJECTS:
        entries = objects_by_name.get(pname, [])
        if not entries:
            raise RuntimeError(f"Player object {pname!r} not found in manifest")
        # If multiple handles share identical animations (e.g. PlayerSkin_Tails h=1039 F9 and h=385 F10),
        # pick the first (Act 1) or render all distinct animation sets.
        primary = entries[0]
        rows = _build_rows_for_object(primary, include_obj_name=False)
        handles_tag = "/".join(str(e["object_handle"]) for e in entries)
        res = render_animation_sheet(
            mfa=mfa,
            rows=rows,
            images_dir=images_dir,
            out_path=sheets_dir / f"{pname}.png",
            title=f"{pname} (handle={handles_tag}, anims={len(primary['animations'])})",
            scale=2,
        )
        results.append(res)

    # Sheet 4: rings, monitors, springs, spikes
    kinds_data = export_layout.load_object_kinds(zone.kinds_path)
    kinds_objects = kinds_data["objects"]
    kind_buckets: dict[str, list[dict[str, Any]]] = {k: [] for k in BASIC_SHEET_KINDS}
    for entry in manifest["objects"]:
        kinfo = kinds_objects.get(entry["object_name"])
        if kinfo and kinfo.get("kind") in kind_buckets:
            kind_buckets[kinfo["kind"]].append(entry)

    basic_rows: list[dict[str, Any]] = []
    for k in BASIC_SHEET_KINDS:
        for entry in sorted(kind_buckets[k], key=lambda e: (e["object_name"], e["object_handle"])):
            basic_rows.extend(_build_rows_for_object(entry, include_obj_name=True))

    res_basic = render_animation_sheet(
        mfa=mfa,
        rows=basic_rows,
        images_dir=images_dir,
        out_path=sheets_dir / "objetos_basicos.png",
        title=f"{zone.title} — anillo, monitores, resortes y pinchos",
        scale=2,
    )
    results.append(res_basic)
    return results


def export_zone_animations(
    mfa_path: Path,
    out_json: Path,
    images_dir: Path | None = None,
    sheets_dir: Path | None = None,
    zone: zones.Zone = zones.FINAL_FALL,
) -> dict[str, Any]:
    """Read both acts of a zone from .mfa, write animations.json, and optionally render sheets."""
    sha256 = export_layout.compute_sha256(mfa_path)
    manifest_handles: set[int] | None = None
    png_handles: set[int] | None = None
    if images_dir is not None:
        manifest_handles, png_handles = _load_image_set(images_dir)

    with mfa_reader.MFAReader(mfa_path) as mfa:
        frames_data = [mfa.read_frame(fi) for fi in zone.frame_indices]
        frames_events = [mfa.read_frame_events(fi) for fi in zone.frame_indices]

        defect_notes = detect_animation_defects(frames_data, frames_events)
        manifest = build_animations_manifest(
            frames_objects=[(f.index, f.name, f.objects) for f in frames_data],
            source_mfa_sha256=sha256,
            image_manifest_handles=manifest_handles,
            image_png_handles=png_handles,
            extra_notes=defect_notes,
            zone_id=zone.id,
        )

        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_text = json.dumps(manifest, ensure_ascii=False, indent=2) + "\n"
        out_json.write_text(out_text, encoding="utf-8", newline="\n")

        sheet_results: list[dict[str, Any]] = []
        if sheets_dir is not None:
            sheet_results = render_review_sheets(mfa, manifest, images_dir, sheets_dir, zone)

    return {
        "out_json": str(out_json),
        "bytes": out_json.stat().st_size,
        "summary": manifest["summary"],
        "notes_count": len(manifest["notes"]),
        "sheets": sheet_results,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export a zone's Active animations to JSON")
    zones.add_zone_argument(parser)
    parser.add_argument("mfa", type=Path, help="Path to extracted .mfa")
    parser.add_argument("output", type=Path, help="Output path for animations.json")
    parser.add_argument(
        "--images",
        type=Path,
        default=None,
        help="Path to port/assets/final_fall/images directory (verifies handles and speeds up sheets)",
    )
    parser.add_argument(
        "--sheets-dir",
        type=Path,
        default=None,
        help="Optional directory outside git for 2x animation review sheets",
    )
    args = parser.parse_args(argv)

    res = export_zone_animations(
        zone=zones.get_zone(args.zone),
        mfa_path=args.mfa,
        out_json=args.output,
        images_dir=args.images,
        sheets_dir=args.sheets_dir,
    )
    s = res["summary"]
    print(
        f"Wrote {res['out_json']} ({res['bytes']:,} B) | objects={s['object_count']}, "
        f"animations={s['animation_count']}, directions={s['direction_count']}, "
        f"unique_images={s['unique_image_handles']}, missing={len(s['missing_image_handles'])}"
    )
    for sh in res["sheets"]:
        print(
            f"Sheet {sh['path']}: {sh['size'][0]}x{sh['size'][1]} ({sh['bytes']:,} B), "
            f"rows={sh['rows']}, hotspots_outside={len(sh['hotspots_outside'])}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
