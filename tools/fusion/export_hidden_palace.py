"""Export Hidden Palace (frame 4) room data, collision, visuals, and missing audio.

Reuses tools/fusion/mfa_reader.py, build_collision.py, export_layout.py,
export_animations.py, export_scene.py, export_logo.py, and export_audio.py
without duplicating MFA parsing or collision table generation.

Usage (from worktree root):
    python -I -B tools/fusion/export_hidden_palace.py "<path-to-mfa>" ^
        port/assets/hidden_palace ^
        --sounds-dir "<path-to-Sounds>" ^
        --preview-dir .scratch/hidden_palace
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import build_collision  # noqa: E402
import export_animations  # noqa: E402
import export_audio  # noqa: E402
import export_layout  # noqa: E402
import export_scene  # noqa: E402
import mfa_reader  # noqa: E402
from export_logo import save_deterministic_png  # noqa: E402

SCHEMA_VERSION = 1
FRAME_INDEX = 4
PARALLAX_SETUP_EVENT_INDEX = 15
PARALLAX_COLOR_PULSE_EVENT_INDEX = 1338
CAMERA_ANCHOR_POS = (521, -61)

# Phase 1..7 mapping from events #1426-#1432 (blocks) and #1451-#1457 (sparkles/emeralds).
# Each tuple: (phase, color_id, block_mfa_name, emerald_mfa_name, block_event, sparkle_event)
PEDESTAL_PHASES: tuple[tuple[int, str, str, str, int, int], ...] = (
    (1, "green", "Green BLock", "Green Emerald", 1426, 1451),
    (2, "light_blue", "Orange Block", "L. Blue Emerald", 1427, 1452),
    (3, "purple", "Red Block", "Purple Emerald", 1428, 1453),
    (4, "orange", "Purple Block", "Orange Emerald", 1429, 1454),
    (5, "blue", "LBlue Block", "Blue Emerald", 1430, 1455),
    (6, "silver", "DBlue Block", "Grey / Silver Emerald", 1431, 1456),
    (7, "red", "SilverBlock", "Red Emerald", 1432, 1457),
)

BLOCK_NAMES: frozenset[str] = frozenset(row[2] for row in PEDESTAL_PHASES)
EMERALD_NAMES: frozenset[str] = frozenset(row[3] for row in PEDESTAL_PHASES)
EFFECT_TEMPLATE_NAMES: frozenset[str] = frozenset({"starl 4", "Green Emerald 2"})

# Room backdrops & quick backdrops that compose the visible/playable Hidden Palace room.
ROOM_DECOR_NAMES: frozenset[str] = frozenset(
    {
        "Quick Backdrop",
        "Emerald holders",
        "Backdrop 12",
        "Platform",
        "Pillar platform",
        "Lower platform",
        "Encased pillar 2",
        "Backdrop object 29",
        "Backdrop 87",
        "Backdrop 85",
        "Backdrop 88",
        "Backdrop 32",
    }
)

PARALLAX_NAMES: frozenset[str] = frozenset(
    {
        "Level_Parallax_Piece0",
        "Level_Parallax_Piece 1",
        "Level_Parallax_Piece 2",
        "Level_Parallax_Piece 4",
        "Level_Parallax_Piece 5",
    }
)

ROOM_SOUNDS: tuple[dict[str, Any], ...] = (
    {
        "id": "hidden_palace",
        "nombre": "Hidden Palace",
        "categoria": "musica",
        "eventos": [1308],
        "uso": "Música de fondo de la sala Hidden Palace en bucle.",
    },
    {
        "id": "enterss",
        "nombre": "EnterSS",
        "categoria": "efectos",
        "eventos": [1426, 1427, 1428, 1429, 1430, 1431, 1432],
        "uso": "Sonido al entrar a una fase especial desde un pedestal.",
    },
    {
        "id": "warpring",
        "nombre": "WarpRing",
        "categoria": "efectos",
        "eventos": [1460],
        "uso": "Sonido de salto a The Doomsday con las 7 esmeraldas.",
    },
)


def _classify_discard_reason(
    obj: mfa_reader.ObjectItem,
    inst: mfa_reader.InstanceInfo,
    layer_name: str,
) -> str:
    """Return a concise, explicit Spanish reason why a frame-4 instance is not exported."""
    if layer_name == "GUI":
        return "capa GUI (interfaz gestionada por el motor)"
    if layer_name == "Level Card":
        return "capa Level Card (tarjeta/transición gestionada por el motor)"
    if layer_name == "Object Composition Layer":
        return "capa Object Composition Layer (paleta fuera del mapa de Sonic Worlds)"
    if (inst.flags & 8) != 0 or inst.parent_type != 0:
        return "referencia de creación por evento (flags&8, no colocada en la sala)"
    name = obj.name
    if name == "Master Emerald":
        return "decisión de Zuy (2026-12-05): altar vacío, solo se conserva ancla de cámara (521, -61)"
    if name.startswith("Level_"):
        return "pieza de prueba/paleta de otra zona fuera del mapa (Level_*)"
    if name.startswith("Badnik_") or name == "HazardEnemy_Test":
        return "enemigo de prueba/paleta fuera del mapa (Badnik_*)"
    if name == "Boss_MechaSonic":
        return "jefe residual de otra zona fuera del mapa (Boss_MechaSonic)"
    if name.startswith("Monitor"):
        return "monitor de prueba/paleta fuera del mapa"
    if name.startswith("Gimmick_Screw") or name.startswith("Gimmick_"):
        return "gimmick de prueba/otra zona fuera del mapa (tornillos, teletransportadores, etc.)"
    if name.startswith("Hazard_Spikes"):
        return "pinchos de prueba/paleta fuera del mapa"
    if "Spring" in name:
        return "muelle de prueba/paleta fuera del mapa"
    if name.startswith("Player") or name in ("Knuckles", "Super Knuckles", "tailsbird") or name.startswith("Shield"):
        return "objeto del motor de jugador/escudo gestionado por Godot"
    if name in ("Active 2", "Active 3", "Active 4", "Active 6", "Active 7", "Active 8", "Active 24", "Active 66"):
        return "objeto auxiliar/interfaz/efecto ajeno a la sala"
    if name.startswith("Active object"):
        return "partícula auxiliar fuera del mapa"
    if name in ("PlatformFall", "Platform End", "Rotate Block", "Rotate Hang Position", "EnemyHang", "HandleEnemyDestination"):
        return "pieza de prueba de otra zona fuera del mapa"
    if name in ("EvenMoreValues!", "Window Control"):
        return "objeto de control/valores interno de Fusion"
    if name in ("Backdrop", "Backdrop 2", "Backdrop 4", "Backdrop 6", "Backdrop 7", "Backdrop 9", "Backdrop 11", "Backdrop 14", "Backdrop 15", "Backdrop 33"):
        return "decorado/terreno residual fuera del mapa de la sala"
    if name in EFFECT_TEMPLATE_NAMES:
        return "plantilla de efecto exportada en animations.json (se instancia por evento)"
    return "objeto residual fuera de la sala visible"


def _extract_parallax_setup_frame4(
    fe: mfa_reader.FrameEventsData,
    piece_names: set[str],
) -> dict[str, dict[str, int | float]]:
    """Read D/E/F/G constants from frame 4 event #15 (same pattern as export_layout)."""
    event = next(ev for ev in fe.events if ev.index == PARALLAX_SETUP_EVENT_INDEX)
    values: dict[str, dict[str, int | float]] = {}
    for action in event.actions:
        if action.object_name not in piece_names or action.code != 31 or len(action.params) < 2:
            continue
        if action.params[0].kind != "alterable_value" or action.params[1].kind != "expression":
            continue
        key = export_layout.PARALLAX_VALUE_KEYS.get(action.params[0].value.get("index"))
        if key is None:
            continue
        constant = action.params[1].value.get("constant_value")
        if not isinstance(constant, (int, float)):
            raise ValueError(
                f"Frame 4: valor de paralaje no constante {key} para {action.object_name!r}"
            )
        values.setdefault(action.object_name, {})[key] = constant

    missing = sorted(piece_names - values.keys())
    if missing:
        raise ValueError(f"Frame 4: evento #{event.index} sin valores para {missing}")
    return values


def _build_collision_classification_map(frame: mfa_reader.FrameData) -> dict[int, dict[str, Any]]:
    """Classify every Active with collision qualifiers: only the 7 pedestal blocks are static_platform."""
    cmap: dict[int, dict[str, Any]] = {}
    for handle, obj in sorted(frame.objects.items()):
        if obj.type_id != 2:
            continue
        if not (set(obj.qualifiers) & build_collision.COLLISION_QUALIFIERS):
            continue
        if obj.name in BLOCK_NAMES:
            cmap[handle] = {
                "handle": handle,
                "name": obj.name,
                "classification": "static_platform",
                "reason": "Pedestal de fase especial (qualifier 15, plataforma top_only).",
            }
        else:
            cmap[handle] = {
                "handle": handle,
                "name": obj.name,
                "classification": "ignore",
                "reason": "Objeto fuera de la sala o de prueba/otra zona.",
            }
    return cmap


def _build_pedestales_doc(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
) -> dict[str, Any]:
    """Build pedestales.json verifying geometry between each phase's block and emerald."""
    placed_by_name: dict[str, tuple[mfa_reader.ObjectItem, mfa_reader.InstanceInfo]] = {}
    for inst in frame.instances:
        if (inst.flags & 8) != 0 or inst.parent_type != 0 or inst.layer >= 4:
            continue
        obj = frame.objects[inst.handle]
        if obj.name in BLOCK_NAMES or obj.name in EMERALD_NAMES:
            placed_by_name[obj.name] = (obj, inst)

    pedestales: list[dict[str, Any]] = []
    name_mismatches: list[str] = []

    for fase, color, block_name, emerald_name, ev_bloque, ev_brillo in PEDESTAL_PHASES:
        block_obj, block_inst = placed_by_name[block_name]
        em_obj, em_inst = placed_by_name[emerald_name]

        block_img = mfa.get_image_info(block_obj.images[0])
        em_img = mfa.get_image_info(em_obj.images[0])

        bx0 = block_inst.x - block_img.hotspot_x
        by0 = block_inst.y - block_img.hotspot_y
        block_center_x = bx0 + block_img.width // 2
        block_bottom_y = by0 + block_img.height

        dx = em_inst.x - block_center_x
        dy = em_inst.y - block_bottom_y
        coincide = abs(dx) <= 2 and dy == 0

        # Check whether the MFA block name matches the emerald's color.
        expected_block_prefix = {
            "green": "Green",
            "light_blue": "LBlue",
            "purple": "Purple",
            "orange": "Orange",
            "blue": "DBlue",
            "silver": "Silver",
            "red": "Red",
        }[color]
        nombre_bloque_equivocado = not block_name.startswith(expected_block_prefix)
        if nombre_bloque_equivocado:
            name_mismatches.append(
                f"Fase {fase} ({color}): bloque MFA {block_name!r} está físicamente bajo {emerald_name!r} "
                f"(bloque x={bx0}..{bx0 + block_img.width}, centro={block_center_x}, base_y={block_bottom_y}; "
                f"esmeralda en ({em_inst.x}, {em_inst.y}))."
            )

        pedestales.append(
            {
                "fase": fase,
                "global_val_h": fase - 1,
                "global_val_l": fase - 1,
                "color": color,
                "evento_bloque": ev_bloque,
                "evento_brillo": ev_brillo,
                "bloque": {
                    "nombre_mfa": block_name,
                    "object_handle": block_obj.handle,
                    "x": bx0,
                    "y": by0,
                    "ancho": block_img.width,
                    "alto": block_img.height,
                    "centro_x": block_center_x,
                    "base_y": block_bottom_y,
                    "imagen": block_obj.images[0],
                    "visible_al_inicio": export_layout.is_visible_at_start(block_obj),
                    "solidity": "top_only",
                },
                "esmeralda": {
                    "nombre_mfa": emerald_name,
                    "object_handle": em_obj.handle,
                    "x": em_inst.x,
                    "y": em_inst.y,
                    "ancho": em_img.width,
                    "alto": em_img.height,
                    "hotspot": [em_img.hotspot_x, em_img.hotspot_y],
                    "anim_gris": 0,
                    "anim_color": 1,
                },
                "desfase_x": dx,
                "desfase_y": dy,
                "coincide_geometria": coincide,
                "nombre_bloque_equivocado": nombre_bloque_equivocado,
            }
        )

    starl_obj = next(o for o in frame.objects.values() if o.name == "starl 4")
    glow_obj = next(o for o in frame.objects.values() if o.name == "Green Emerald 2")

    return {
        "schema_version": SCHEMA_VERSION,
        "frame_index": FRAME_INDEX,
        "frame_name": frame.name,
        "pedestales": pedestales,
        "brillos": {
            "object_name": starl_obj.name,
            "object_handle": starl_obj.handle,
            "evento_creacion": 1450,
            "eventos_posicion": [1451, 1452, 1453, 1454, 1455, 1456, 1457],
            "evento_destruccion": 1458,
            "cada_cs": 50,
            "offset_x": [-35, 34],
            "offset_y": [-20, 19],
            "tinta": int(starl_obj.ink_effect),
            "tinta_nombre": "OR",
        },
        "resplandor_activo": {
            "object_name": glow_obj.name,
            "object_handle": glow_obj.handle,
            "eventos": [1451, 1452, 1453, 1454, 1455, 1456, 1457],
            "tinta": int(glow_obj.ink_effect),
            "tinta_param": int(glow_obj.ink_effect_param),
            "opacidad": export_scene._opacity(int(glow_obj.ink_effect), int(glow_obj.ink_effect_param)),
        },
        "notas": [
            "En el .mfa, los nombres de los 6 bloques de las fases 2 a 7 no coinciden con el color de la esmeralda "
            "que brilla en esa fase, pero su geometría SÍ coincide exactamente con la misma esmeralda (todos los bloques "
            "usan el mismo sensor invisible imagen 376 de 36x14 y están colocados con base_y == esmeralda.y y "
            "|esmeralda.x - centro_x| <= 1). El original no manda al jugador a un pedestal distinto del que brilla; "
            "solo los nombres de los objetos bloque en el .mfa están desordenados.",
            "Decisión de Zuy (2026-12-05, docs/DECISIONES.md): en el port, las piedras Super Emerald siguen el modo "
            "de forma elegido (en Chaos, la piedra queda gris y aparece la Chaos Emerald sobre el pedestal). "
            "Se exportan ambas animaciones (gris anim 0 y color anim 1) para soportar ambos modos.",
            *name_mismatches,
        ],
    }


def _export_audio(
    sounds_dir: Path | None,
    out_dir: Path,
    main_audio_json: Path,
) -> dict[str, Any]:
    """Check port/assets/audio for Hidden Palace sounds and export missing ones locally."""
    main_doc = json.loads(main_audio_json.read_text(encoding="utf-8"))
    existing_by_name = {a["nombre"].lower(): a for a in main_doc["audios"]}

    audio_dir = out_dir / "audio"
    entries: list[dict[str, Any]] = []

    for spec in ROOM_SOUNDS:
        key = spec["nombre"].lower()
        if key in existing_by_name:
            ex = existing_by_name[key]
            entries.append(
                {
                    "id": spec["id"],
                    "nombre": spec["nombre"],
                    "categoria": spec["categoria"],
                    "origen": "port/assets/audio",
                    "archivo": f"port/assets/audio/{ex['archivo']}",
                    "duracion_ms": ex["duracion_ms"],
                    "frecuencia": ex["frecuencia"],
                    "canales": ex["canales"],
                    "eventos": spec["eventos"],
                    "uso": spec["uso"],
                }
            )
            continue

        if sounds_dir is None:
            raise FileNotFoundError(
                f"Falta audio {spec['nombre']!r} en port/assets/audio y no se indicó --sounds-dir"
            )
        matches = [p for p in sorted(sounds_dir.iterdir()) if p.is_file() and p.stem.lower() == key]
        if len(matches) != 1:
            raise FileNotFoundError(
                f"Se esperaba 1 archivo para {spec['nombre']!r} en {sounds_dir}, hallados: {matches}"
            )
        src = matches[0]
        ext = src.suffix.lower()
        audio_dir.mkdir(parents=True, exist_ok=True)
        dst = audio_dir / f"{spec['id']}{ext}"
        shutil.copyfile(src, dst)

        if ext == ".ogg":
            dur_ms, freq, chans = export_audio._measure_ogg(dst)
        elif ext == ".wav":
            dur_ms, freq, chans = export_audio._measure_wav(dst)
        else:
            raise ValueError(f"Extensión de audio no soportada: {ext}")

        entries.append(
            {
                "id": spec["id"],
                "nombre": spec["nombre"],
                "categoria": spec["categoria"],
                "origen": "port/assets/hidden_palace",
                "archivo": f"audio/{dst.name}",
                "duracion_ms": dur_ms,
                "frecuencia": freq,
                "canales": chans,
                "tamano_bytes": dst.stat().st_size,
                "eventos": spec["eventos"],
                "uso": spec["uso"],
            }
        )

    return {
        "schema_version": SCHEMA_VERSION,
        "frame_index": FRAME_INDEX,
        "notas": [
            "EnterSS y WarpRing ya existen en port/assets/audio/efectos/; se referencian sin duplicar.",
            "Hidden Palace (Hidden Palace.ogg) faltaba en port/assets/audio y se exporta byte a byte en audio/hidden_palace.ogg.",
            "Las muestras genéricas Music_SuperSonic y sk_robotnik1 aparecen en eventos heredados del motor (#1309, #1310) "
            "pero no pertenecen a la sala Hidden Palace y no se exportan aquí.",
        ],
        "audios": entries,
    }


def _render_previews(
    mfa: mfa_reader.MFAReader,
    layout_doc: dict[str, Any],
    collision_doc: dict[str, Any],
    pedestales_doc: dict[str, Any],
    images_dir: Path,
    preview_dir: Path,
) -> tuple[Path, Path]:
    """Render sala.png (assembled room) and sala_colision.png (with collision overlay)."""
    preview_dir.mkdir(parents=True, exist_ok=True)
    w = int(layout_doc["width_px"])
    h = int(layout_doc["height_px"])
    bg = tuple(layout_doc["background_color"][:3])

    def load_img(handle: int) -> Image.Image:
        p = images_dir / f"{handle}.png"
        with Image.open(p) as im:
            return im.convert("RGBA")

    # Assemble room on RGBA canvas.
    canvas = Image.new("RGBA", (w, h), (*bg, 255))

    # 1. Layer 0 parallax pieces (tiled horizontally across room width at their initial y).
    for p_entry in layout_doc["parallax"]:
        tile = load_img(int(p_entry["image"]))
        tw, th = tile.size
        py = int(p_entry["y"])
        ph = int(p_entry["height"])
        # Draw across full room width, clipped vertically to piece height.
        for tx in range(0, w, max(1, tw)):
            crop_h = min(th, ph)
            sub = tile.crop((0, 0, min(tw, w - tx), crop_h))
            canvas.alpha_composite(sub, (tx, py))

    # 2. Decor sorted by (layer, draw_order).
    decor_sorted = sorted(layout_doc["decor"], key=lambda d: (d["layer"], d["draw_order"]))
    for d in decor_sorted:
        img_h = d["image"]
        if img_h is None:
            continue
        tile = load_img(int(img_h))
        dx, dy = int(d["x"]), int(d["y"])
        if d["type"] == "Quick Backdrop" and d["quick"] is not None:
            qw = int(d["quick"]["width"])
            qh = int(d["quick"]["height"])
            tw, th = tile.size
            for ty in range(0, qh, max(1, th)):
                for tx in range(0, qw, max(1, tw)):
                    sub = tile.crop((0, 0, min(tw, qw - tx), min(th, qh - ty)))
                    px, py = dx + tx, dy + ty
                    if px + sub.width <= 0 or py + sub.height <= 0 or px >= w or py >= h:
                        continue
                    sx0 = max(0, -px)
                    sy0 = max(0, -py)
                    sx1 = min(sub.width, w - px)
                    sy1 = min(sub.height, h - py)
                    if sx1 > sx0 and sy1 > sy0:
                        canvas.alpha_composite(sub.crop((sx0, sy0, sx1, sy1)), (max(0, px), max(0, py)))
        else:
            px, py = dx, dy
            sx0 = max(0, -px)
            sy0 = max(0, -py)
            sx1 = min(tile.width, w - px)
            sy1 = min(tile.height, h - py)
            if sx1 > sx0 and sy1 > sy0:
                canvas.alpha_composite(tile.crop((sx0, sy0, sx1, sy1)), (max(0, px), max(0, py)))

    # 3. Super Emeralds (gray state = anim 0 first image, which is handle 368).
    for ped in pedestales_doc["pedestales"]:
        em = ped["esmeralda"]
        # Use first frame of anim 1 (colored) or anim 0 (gray)? Show gray + small colored badge?
        # Show the actual gray emerald sprite (368) at its exact hotspot position.
        em_obj = next(o for o in layout_doc["objects"] if o["object_handle"] == em["object_handle"])
        sprite = load_img(int(em_obj["image"]))
        hsx, hsy = em["hotspot"]
        px, py = int(em["x"]) - hsx, int(em["y"]) - hsy
        canvas.alpha_composite(sprite, (px, py))

    # Crop vertical view to the visible room band [0..860] or full 1000x1280?
    # Keep full 1000x880? Better: full 1000x1280 is small (1000x1280) and exact 1:1!
    sala_path = preview_dir / "sala.png"
    save_deterministic_png(canvas.convert("RGB"), sala_path)

    # 4. Collision overlay image.
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ov_draw = ImageDraw.Draw(overlay)
    tiles = collision_doc["tiles"]
    grid_a = collision_doc["layers"]["A"]
    ts = int(collision_doc["tile_size"])
    empty_idx = int(collision_doc["empty_index"])

    for cy, row in enumerate(grid_a):
        for cx, tidx in enumerate(row):
            if tidx == empty_idx:
                continue
            tile = tiles[tidx]
            grid = build_collision.reconstruct_from_heights(tile["heights"])
            color = (0, 230, 120, 150) if tile["solidity"] == "top_only" else (255, 60, 60, 130)
            x0, y0 = cx * ts, cy * ts
            for r in range(ts):
                for c in range(ts):
                    if grid[r][c]:
                        px, py = x0 + c, y0 + r
                        if 0 <= px < w and 0 <= py < h:
                            overlay.putpixel((px, py), color)

    # Mark pedestal blocks, emerald centers, and player start/spawn.
    for ped in pedestales_doc["pedestales"]:
        b = ped["bloque"]
        e = ped["esmeralda"]
        ov_draw.rectangle(
            [b["x"], b["y"], b["x"] + b["ancho"] - 1, b["y"] + b["alto"] - 1],
            outline=(255, 255, 0, 255),
        )
        ov_draw.ellipse([e["x"] - 3, e["y"] - 3, e["x"] + 3, e["y"] + 3], fill=(0, 255, 255, 255))

    ps = layout_doc["player_start"]
    sx, sy = ps["spawn_x"], ps["spawn_y"]
    ov_draw.rectangle([sx - 9, sy - 19, sx + 9, sy + 19], outline=(255, 255, 255, 255), width=2)
    ov_draw.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(255, 255, 255, 255))

    col_canvas = Image.alpha_composite(canvas, overlay).convert("RGB")
    col_path = preview_dir / "sala_colision.png"
    save_deterministic_png(col_canvas, col_path)
    return sala_path, col_path


def export_hidden_palace(
    mfa_path: Path,
    out_dir: Path,
    sounds_dir: Path | None = None,
    preview_dir: Path | None = None,
    main_audio_json: Path = REPO_ROOT / "port" / "assets" / "audio" / "audio.json",
) -> dict[str, Any]:
    """Run full deterministic export of Hidden Palace (frame 4) into out_dir."""
    mfa_path = Path(mfa_path)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    mfa_sha256 = export_layout.compute_sha256(mfa_path)
    mfa = mfa_reader.MFAReader(mfa_path)
    frame = mfa.read_frame(FRAME_INDEX)
    fe = mfa.read_frame_events(FRAME_INDEX)

    # 1. Collision tables (exact Final Fall schema via build_collision).
    cmap = _build_collision_classification_map(frame)
    a_full, b_full, a_top, b_top, layer_switchers = build_collision.rasterize_frame_collision(
        mfa, frame, cmap
    )
    collision_doc, review_entries = build_collision.build_collision_from_bitmaps(
        width_px=frame.width,
        height_px=frame.height,
        a_full=a_full,
        b_full=b_full,
        a_top=a_top,
        b_top=b_top,
        source_info={
            "mfa": mfa_path.name,
            "frame_index": frame.index,
            "frame_name": frame.name,
            "generator": "tools/fusion/export_hidden_palace.py (via build_collision.py)",
        },
        layer_switchers=layer_switchers,
        act_label="Hidden Palace",
    )

    # 2. Layout: parallax, room decor, room objects, and explicit skipped list.
    layers_out: list[dict[str, Any]] = []
    layer_name_by_idx: dict[int, str] = {}
    for layer in frame.layers:
        layer_name_by_idx[layer.index] = layer.name
        layers_out.append(
            {
                "index": layer.index,
                "name": layer.name,
                "scroll_x": float(layer.scroll_x),
                "scroll_y": float(layer.scroll_y),
                "exported": layer.index in (0, 1, 2, 3),
            }
        )

    parallax_raw: list[tuple[mfa_reader.ObjectItem, mfa_reader.InstanceInfo]] = []
    decor_raw: list[dict[str, Any]] = []
    objects_raw: list[dict[str, Any]] = []
    skipped_counts: dict[tuple[str, str], dict[str, Any]] = {}
    player_start_inst: mfa_reader.InstanceInfo | None = None

    def add_skipped(obj: mfa_reader.ObjectItem, reason: str) -> None:
        key = (obj.name, reason)
        rec = skipped_counts.get(key)
        if rec is None:
            skipped_counts[key] = {
                "object": obj.name,
                "object_handle": obj.handle,
                "type": obj.type_name,
                "count": 1,
                "reason": reason,
            }
        else:
            rec["count"] += 1

    for inst_idx, inst in enumerate(frame.instances):
        obj = frame.objects[inst.handle]
        lname = layer_name_by_idx.get(inst.layer, "")

        # Non-room layers or event-create template refs.
        if inst.layer >= 4 or (inst.flags & 8) != 0 or inst.parent_type != 0:
            add_skipped(obj, _classify_discard_reason(obj, inst, lname))
            continue

        if obj.name in PARALLAX_NAMES:
            parallax_raw.append((obj, inst))
            continue

        if obj.name in ROOM_DECOR_NAMES:
            first_image = obj.images[0] if obj.images else None
            if obj.type_id == 0:
                in_col = obj.obstacle_type in ("solid", "platform")
                quick_info: dict[str, Any] | None = {
                    "width": int(obj.extra.get("width", 0)),
                    "height": int(obj.extra.get("height", 0)),
                    "shape": export_layout.QUICK_SHAPE_NAMES.get(
                        int(obj.extra.get("shape", 0)), f"unknown_{obj.extra.get('shape')}"
                    ),
                    "fill": export_layout.QUICK_FILL_NAMES.get(
                        int(obj.extra.get("fill_type", 0)), f"unknown_{obj.extra.get('fill_type')}"
                    ),
                }
            else:
                in_col = obj.obstacle_type in ("solid", "platform")
                quick_info = None
            decor_raw.append(
                {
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
            )
            continue

        if obj.name == "Player_StartingPoint":
            player_start_inst = inst
            objects_raw.append(
                {
                    "id": 0,
                    "object": obj.name,
                    "object_handle": obj.handle,
                    "kind": "start_marker",
                    "image": None,
                    "x": inst.x,
                    "y": inst.y,
                    "layer": inst.layer,
                    "params": {"spawn_offset": [16, 16]},
                }
            )
            continue

        if obj.name in BLOCK_NAMES:
            objects_raw.append(
                {
                    "id": 0,
                    "object": obj.name,
                    "object_handle": obj.handle,
                    "kind": "pedestal_block",
                    "image": obj.images[0] if obj.images else None,
                    "x": inst.x,
                    "y": inst.y,
                    "layer": inst.layer,
                    "params": {
                        "visible_at_start": export_layout.is_visible_at_start(obj),
                        "solidity": "top_only",
                    },
                }
            )
            continue

        if obj.name in EMERALD_NAMES:
            objects_raw.append(
                {
                    "id": 0,
                    "object": obj.name,
                    "object_handle": obj.handle,
                    "kind": "super_emerald",
                    "image": obj.images[0] if obj.images else None,
                    "x": inst.x,
                    "y": inst.y,
                    "layer": inst.layer,
                    "params": {
                        "visible_at_start": export_layout.is_visible_at_start(obj),
                        "anim_gris": 0,
                        "anim_color": 1,
                    },
                }
            )
            continue

        add_skipped(obj, _classify_discard_reason(obj, inst, lname))

    if player_start_inst is None:
        raise RuntimeError("No se encontró Player_StartingPoint en frame 4")

    decor_raw.sort(key=lambda d: (d["layer"], d["draw_order"], d["y"], d["x"], d["object_handle"]))
    objects_raw.sort(key=lambda o: (o["layer"], o["y"], o["x"], o["object_handle"]))
    for idx, item in enumerate(objects_raw):
        item["id"] = idx

    setup = _extract_parallax_setup_frame4(fe, {obj.name for obj, _ in parallax_raw})
    parallax_list = [export_layout.build_parallax_entry(obj, inst, setup[obj.name]) for obj, inst in parallax_raw]
    for p_entry in parallax_list:
        if p_entry["object"] == "Level_Parallax_Piece0":
            p_entry["color_pulse"] = {
                "event": PARALLAX_COLOR_PULSE_EVENT_INDEX,
                "formula": "GetRGB(78 - 30 * Cos(Timer / 10), 0, 0)",
            }

    skipped_list = [skipped_counts[k] for k in sorted(skipped_counts.keys())]
    total_accounted = (
        len(decor_raw) + len(objects_raw) + len(parallax_list) + sum(s["count"] for s in skipped_list)
    )
    if total_accounted != len(frame.instances):
        raise AssertionError(
            f"Frame 4: instancias contabilizadas ({total_accounted}) != total ({len(frame.instances)})"
        )

    layout_doc: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "frame_index": frame.index,
        "frame_name": frame.name,
        "width_px": frame.width,
        "height_px": frame.height,
        "background_color": [int(c) for c in frame.background_color[:3]],
        "layers": layers_out,
        "camera_anchor": {
            "x": CAMERA_ANCHOR_POS[0],
            "y": CAMERA_ANCHOR_POS[1],
            "event": 1283,
            "formula_x": "(X(Player) + 521) / 2",
            "note": "Decisión de Zuy (2026-12-05): no se instancia Master Emerald; se conserva el punto fijo (521, -61).",
        },
        "player_start": {
            "marker_object": "Player_StartingPoint",
            "marker_x": player_start_inst.x,
            "marker_y": player_start_inst.y,
            "offset": [16, 16],
            "spawn_x": player_start_inst.x + 16,
            "spawn_y": player_start_inst.y + 16,
            "event": 97,
        },
        "parallax": parallax_list,
        "decor": decor_raw,
        "objects": objects_raw,
        "skipped": skipped_list,
        "notes": [
            "Solo se exporta la sala visible y pisable de Hidden Palace; todas las piezas de prueba/paleta "
            "de otras zonas (Level_*, Badnik_*, Boss_MechaSonic, monitores, tornillos, etc.) se descartan "
            "y quedan listadas en 'skipped'.",
            "Level_Parallax_Piece 1 tiene 2 instancias en el .mfa: (-2, 115) y (1, 117), ambas conservadas en 'parallax'.",
            f"Celdas de colisión en revisión: {len(review_entries)}.",
        ],
    }

    # 3. Pedestales document.
    pedestales_doc = _build_pedestales_doc(mfa, frame)

    # 4. Animations document (same schema as port/assets/final_fall/animations.json).
    anim_target_names = BLOCK_NAMES | EMERALD_NAMES | EFFECT_TEMPLATE_NAMES
    anim_objects: list[dict[str, Any]] = []
    anim_count = 0
    dir_count = 0
    anim_images: set[int] = set()
    for handle in sorted(frame.objects.keys()):
        obj = frame.objects[handle]
        if obj.name not in anim_target_names:
            continue
        anims = export_animations._normalize_animations(obj.animations)
        for a in anims:
            anim_count += 1
            for d in a["directions"]:
                dir_count += 1
                anim_images.update(int(ih) for ih in d["frames"])
        anim_objects.append(
            {
                "object_handle": handle,
                "object_name": obj.name,
                "frames": [FRAME_INDEX],
                "ink_effect": int(obj.ink_effect),
                "ink_effect_param": int(obj.ink_effect_param),
                "opacity": export_scene._opacity(int(obj.ink_effect), int(obj.ink_effect_param)),
                "animations": anims,
            }
        )

    animations_doc: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa_sha256": mfa_sha256,
        "source_frames": [{"index": frame.index, "name": frame.name}],
        "summary": {
            "object_count": len(anim_objects),
            "animation_count": anim_count,
            "direction_count": dir_count,
            "unique_image_handles": len(anim_images),
            "missing_image_handles": sorted(h for h in anim_images if h not in mfa.images),
        },
        "objects": anim_objects,
    }

    # 5. Collect and export all used images deterministically.
    used_images: set[int] = set(anim_images)
    for p_entry in parallax_list:
        used_images.add(int(p_entry["image"]))
    for d in decor_raw:
        if d["image"] is not None:
            used_images.add(int(d["image"]))
    for o in objects_raw:
        if o["image"] is not None:
            used_images.add(int(o["image"]))

    images_dir = out_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)
    expected_pngs = {f"{h}.png" for h in used_images}
    for path in sorted(images_dir.iterdir()):
        if path.is_file() and path.name.endswith(".png") and path.name not in expected_pngs:
            path.unlink()

    images_meta: dict[str, Any] = {}
    for handle in sorted(used_images):
        info = mfa.get_image_info(handle)
        img = mfa.decode_image(handle).convert("RGBA")
        save_deterministic_png(img, images_dir / f"{handle}.png")
        images_meta[str(handle)] = {
            "file": f"images/{handle}.png",
            "width": int(info.width),
            "height": int(info.height),
            "hotspot": [int(info.hotspot_x), int(info.hotspot_y)],
            "action_point": [int(info.action_x), int(info.action_y)],
        }

    manifest_doc: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source": {
            "mfa": mfa_path.name,
            "frame_index": frame.index,
            "frame_name": frame.name,
            "exporter": "tools/fusion/export_hidden_palace.py",
        },
        "image_count": len(images_meta),
        "images": images_meta,
    }

    # 6. Audio manifest + missing Hidden Palace.ogg export.
    audio_doc = _export_audio(sounds_dir, out_dir, main_audio_json)

    # 7. Write JSON outputs deterministically.
    def write_json(path: Path, doc: dict[str, Any]) -> None:
        path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    write_json(out_dir / "collision.json", collision_doc)
    write_json(out_dir / "layout.json", layout_doc)
    write_json(out_dir / "pedestales.json", pedestales_doc)
    write_json(out_dir / "animations.json", animations_doc)
    write_json(images_dir / "manifest.json", manifest_doc)
    write_json(out_dir / "audio.json", audio_doc)

    previews: tuple[Path, Path] | None = None
    if preview_dir is not None:
        previews = _render_previews(mfa, layout_doc, collision_doc, pedestales_doc, images_dir, preview_dir)

    return {
        "tiles": len(collision_doc["tiles"]),
        "review_entries": len(review_entries),
        "parallax": len(parallax_list),
        "decor": len(decor_raw),
        "objects": len(objects_raw),
        "skipped_groups": len(skipped_list),
        "skipped_instances": sum(s["count"] for s in skipped_list),
        "images": len(images_meta),
        "previews": [str(p) for p in previews] if previews else [],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export Hidden Palace (frame 4) assets from .mfa")
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (e.g. port/assets/hidden_palace)")
    parser.add_argument("--sounds-dir", type=Path, default=None, help="Path to extracted Sounds directory")
    parser.add_argument("--preview-dir", type=Path, default=None, help="Optional directory for sala.png previews")
    args = parser.parse_args(argv)

    summary = export_hidden_palace(
        mfa_path=args.mfa,
        out_dir=args.out_dir,
        sounds_dir=args.sounds_dir,
        preview_dir=args.preview_dir,
    )
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
