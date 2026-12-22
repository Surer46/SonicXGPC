"""Generador determinista de miniaturas de zona nítidas a 1:1 (A98).

Lee el .mfa de solo lectura vía tools/fusion/mfa_reader.py (sin exportar escenas
completas a port/assets) y, para cada zona del catálogo port/menus/act_catalog.gd
(o la lista completa de zonas del frame 3 si el catálogo no existe o está vacío):

  1. Compone el frame a 1:1 con todas las capas visibles (Quick Backdrop,
     Backdrop y Active de escenario) y la tira de paralaje exterior (KcBoxB).
  2. Busca la posición, alineación de paralaje y escala (entre 0,4 y 0,8) que
     mejor coincide con la miniatura original de 112x112 del objeto "levelselect"
     (frame 3). Para miniaturas divididas en dos mitades (montajes), busca cada
     mitad de 56x112 en sus actos candidatos.
  3. Recorta 112x112 a 1:1 centrado en ese punto sin filtrar ni reescalar.
  4. Para zonas con compuesto manual (p. ej. The Doomsday) o posición fija
     comprobada en tabla, usa esa composición o recorte 1:1.
  5. Si alguna zona supera el umbral de diferencia sin tener posición fija ni
     compuesto manual, falla con ValueError nombrando la zona (nunca en silencio).
  6. Guarda los PNG (112x112 RGBA opacos, deterministas), actualiza imagenes.json
     añadiendo el campo "origen" con posición, escala y diferencia, y genera
     opcionalmente una hoja de comparación original contra nueva (--hoja).

Uso (desde la raíz del worktree):
    python -I -B tools/pixel_art/zone_thumbnails.py <mfa> port/assets/ui/zonas --hoja .scratch/miniaturas.png
"""

from __future__ import annotations

import argparse
import functools
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable

from PIL import Image, ImageChops, ImageDraw, ImageStat

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
from export_logo import save_deterministic_png  # noqa: E402

THUMB_SIZE = 112
HALF_THUMB = THUMB_SIZE // 2
DATA_SELECT_FRAME_INDEX = 3
LEVEL_SELECT_OBJECT_NAME = "levelselect"
FIRST_ZONE_FRAME_INDEX = 7
ZONE_FRAME_STRIDE = 2
MAX_PLAYABLE_ZONES = 14

DEFAULT_CATALOG_PATH = REPO_ROOT / "port" / "menus" / "act_catalog.gd"
SEARCH_SCALES: tuple[float, ...] = (0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.80)
DEFAULT_DIFF_THRESHOLD = 55.0
MIN_FOREGROUND_COVERAGE = 0.15
MIN_STATIC_CROP_COLORS = 16
MAX_PARALLAX_STRIP_WIDTH = 1200
PARALLAX_STRIP_HEIGHT = 240
# Filas de la zona 1:1 que se premultiplican a la vez al reducirla (acota la memoria).
RESIZE_STRIP_HEIGHT = 128
NON_DECOR_LAYER_NAMES: frozenset[str] = frozenset({"GUI", "Level Card", "Object Composition Layer"})

# Prefijos y nombres exactos de objetos Active de jugabilidad/HUD/enemigos que se
# excluyen al componer el escenario quieto.
SKIP_ACTIVE_PREFIXES: tuple[str, ...] = (
    "player_",
    "playerskin_",
    "master_",
    "gui_",
    "hud_",
    "super sonic",
    "metalsonic",
    "object_ring",
    "object_movingring",
    "object_lightningring",
    "monitor_",
    "monitoricon_",
    "lamp post",
    "lamppost",
    "invinciblemask",
    "ring ",
    "effects_",
    "tailsbird",
    "butterfly",
    "mantis",
    "shooter bot",
    "shooterbullet",
    "robo-wasp",
    "wheelbot",
    "fly bot",
    "crabice",
    "crabfire",
    "badnik_",
    "hazard_enemy",
    "hazardenemy",
    "groundtype",
    "flyingtype",
    "layerchange_",
    "shield_",
    "shield ",
    "fade in",
    "levelcard",
)
SKIP_ACTIVE_EXACT: frozenset[str] = frozenset({"ring", "ringbox", "speedbox", "card", "player"})

# Zonas cuya miniatura original es un montaje vertical de dos mitades (56x112 izq. + der.).
# Mapea zone_id -> (frames_izq, min_cov_izq, frames_der, min_cov_der).
SPLIT_ZONE_CANDIDATE_FRAMES: dict[
    str, tuple[tuple[int, ...], float, tuple[int, ...], float]
] = {
    "sunken_star": ((31,), 0.15, (32,), 0.45),
    "furious_finale": ((33,), 0.10, (34, 35), 0.10),
}

# Piezas de The Doomsday (frame 7, mismas que port/assets/doomsday y the_doomsday.gd).
DOOMSDAY_SKY_HANDLE = 3619
DOOMSDAY_SKY_CROP_Y = 80
DOOMSDAY_STAR_HANDLES: tuple[int, int, int] = (3620, 3621, 3622)
DOOMSDAY_STAR_POSITIONS: tuple[tuple[int, int, int], ...] = (
    (0, 12, 10),
    (1, 34, 6),
    (2, 52, 18),
    (0, 22, 28),
    (1, 44, 34),
    (2, 8, 24),
    (0, 62, 64),
    (1, 98, 26),
    (2, 104, 58),
    (0, 56, 48),
    (1, 18, 16),
    (2, 38, 72),
    (0, 82, 70),
    (1, 4, 56),
)
# Franjas del mar tomadas de the_doomsday.gd (src_x, src_y, height, dest_y).
DOOMSDAY_SEA_STRIPS: tuple[tuple[int, int, int, int, int], ...] = (
    (3614, 0, 0, 18, 84),
    (3615, 3, 22, 5, 102),
    (3616, 3, 27, 5, 107),
)
# Tres asteroides reales a 1:1 (grande parcialmente arriba-derecha, mediano izq., chico der.).
DOOMSDAY_ASTEROIDS: tuple[tuple[int, int, int], ...] = (
    (3647, 62, -26),
    (3648, 6, 38),
    (3649, 72, 34),
)

_FRAME_SUFFIX_RE = re.compile(r"\s+(?:Act\s+\d+|Zone)$", re.IGNORECASE)
_FIELD_RE = re.compile(r'"(?P<key>id|nombre|miniatura)"\s*:\s*"(?P<val>[^"]*)"')


@dataclass(frozen=True)
class ZoneSource:
    zone_id: str
    nombre: str
    archivo: str
    original_handle: int
    frame_index: int
    frame_name: str


@dataclass(frozen=True)
class MatchResult:
    center_x: int
    center_y: int
    scale: float
    diff: float
    coverage: float
    bg_x: int = 0
    bg_y: int = 0


@dataclass(frozen=True)
class FixedCropSpec:
    """Posición fija comprobada visualmente para zonas donde la búsqueda no acierta."""

    frame_index: int
    center_x: int
    center_y: int
    bg_x: int = 0
    bg_y: int = 0
    scale: float = 0.70


# Tabla fija por zona (frame y centro de recorte 1:1 comprobados contra la original).
FIXED_CROPS: dict[str, FixedCropSpec] = {
    "final_fall": FixedCropSpec(
        frame_index=9,
        center_x=1812,
        center_y=2346,
        bg_x=308,
        bg_y=60,
        scale=1.0,
    ),
    "golden_gate": FixedCropSpec(
        frame_index=21,
        center_x=22288,
        center_y=2492,
        bg_x=210,
        bg_y=78,
        scale=0.80,
    ),
    "cyber_city": FixedCropSpec(
        frame_index=25,
        center_x=5494,
        center_y=2565,
        bg_x=236,
        bg_y=100,
        scale=1.0,
    ),
}


def normalize_zone_id(frame_name: str) -> str:
    """Convierte 'Final Fall Act 1' -> 'final_fall', 'The Doomsday' -> 'the_doomsday'."""
    base = _FRAME_SUFFIX_RE.sub("", frame_name.strip())
    slug = re.sub(r"[^a-z0-9]+", "_", base.lower()).strip("_")
    return slug


def parse_act_catalog(catalog_path: Path) -> list[dict[str, str]]:
    """Lee las zonas (id, nombre, archivo de miniatura) desde port/menus/act_catalog.gd."""
    text = catalog_path.read_text(encoding="utf-8")
    start = text.find("const ZONES")
    if start < 0:
        return []
    eq_pos = text.find("=", start)
    if eq_pos < 0:
        return []
    bracket_start = text.find("[", eq_pos)
    if bracket_start < 0:
        return []
    depth = 0
    end = -1
    for idx in range(bracket_start, len(text)):
        ch = text[idx]
        if ch == "[":
            depth += 1
        elif ch == "]":
            depth -= 1
            if depth == 0:
                end = idx
                break
    if end < 0:
        return []
    block = text[bracket_start : end + 1]

    zones: list[dict[str, str]] = []
    brace_depth = 0
    obj_start = -1
    for idx, ch in enumerate(block):
        if ch == "{":
            if brace_depth == 0:
                obj_start = idx
            brace_depth += 1
        elif ch == "}":
            brace_depth -= 1
            if brace_depth == 0 and obj_start >= 0:
                chunk = block[obj_start : idx + 1]
                fields: dict[str, str] = {}
                for m in _FIELD_RE.finditer(chunk):
                    fields.setdefault(m.group("key"), m.group("val"))
                if "id" in fields:
                    mini_path = fields.get("miniatura", "")
                    archivo = Path(mini_path).name if mini_path else f"{fields['id']}.png"
                    zones.append(
                        {
                            "id": fields["id"],
                            "nombre": fields.get("nombre", fields["id"].replace("_", " ").upper()),
                            "archivo": archivo,
                        }
                    )
                obj_start = -1
    return zones


def read_frame3_zones(mfa: mfa_reader.MFAReader) -> list[ZoneSource]:
    """Lee la lista ordenada de zonas jugables desde el objeto 'levelselect' del frame 3."""
    frame3 = mfa.read_frame(DATA_SELECT_FRAME_INDEX)
    ls_obj = None
    for handle in sorted(frame3.objects.keys()):
        obj = frame3.objects[handle]
        if obj.name == LEVEL_SELECT_OBJECT_NAME and obj.animations:
            ls_obj = obj
            break
    if ls_obj is None:
        raise ValueError(
            f"No se encontró el objeto {LEVEL_SELECT_OBJECT_NAME!r} en el frame {DATA_SELECT_FRAME_INDEX}"
        )

    frame_summaries = {int(info["index"]): str(info["name"]) for info in mfa.get_frame_summaries()}
    zones: list[ZoneSource] = []
    for anim_idx in sorted(ls_obj.animations.keys()):
        if anim_idx < 0 or anim_idx >= MAX_PLAYABLE_ZONES:
            continue
        frame_index = FIRST_ZONE_FRAME_INDEX + anim_idx * ZONE_FRAME_STRIDE
        if frame_index not in frame_summaries:
            continue
        directions = ls_obj.animations[anim_idx].get("directions", [])
        dir0 = next((d for d in directions if int(d["direction"]) == 0 and d.get("frames")), None)
        if dir0 is None:
            dir0 = next((d for d in directions if d.get("frames")), None)
        if dir0 is None:
            continue
        orig_handle = int(dir0["frames"][0])
        frame_name = frame_summaries[frame_index]
        zone_id = normalize_zone_id(frame_name)
        nombre = _FRAME_SUFFIX_RE.sub("", frame_name.strip()).upper()
        zones.append(
            ZoneSource(
                zone_id=zone_id,
                nombre=nombre,
                archivo=f"{zone_id}.png",
                original_handle=orig_handle,
                frame_index=frame_index,
                frame_name=frame_name,
            )
        )
    return zones


def resolve_target_zones(
    mfa: mfa_reader.MFAReader,
    catalog_path: Path | None = DEFAULT_CATALOG_PATH,
    include_all: bool = False,
) -> list[ZoneSource]:
    """Combina el catálogo de actos con las referencias de frame 3."""
    frame3_zones = read_frame3_zones(mfa)
    by_id = {z.zone_id: z for z in frame3_zones}

    if include_all or catalog_path is None or not catalog_path.is_file():
        return frame3_zones

    catalog_entries = parse_act_catalog(catalog_path)
    if not catalog_entries:
        return frame3_zones

    selected: list[ZoneSource] = []
    for entry in catalog_entries:
        zid = entry["id"]
        if zid not in by_id:
            raise ValueError(
                f"La zona {zid!r} del catálogo {catalog_path} no existe en el frame 3 del .mfa"
            )
        ref = by_id[zid]
        selected.append(
            ZoneSource(
                zone_id=zid,
                nombre=entry["nombre"],
                archivo=entry["archivo"],
                original_handle=ref.original_handle,
                frame_index=ref.frame_index,
                frame_name=ref.frame_name,
            )
        )
    return selected


def _is_scenery_active(name: str) -> bool:
    low = name.strip().lower()
    if low in SKIP_ACTIVE_EXACT:
        return False
    return not low.startswith(SKIP_ACTIVE_PREFIXES)


def _first_active_handle(obj: mfa_reader.ObjectItem) -> int | None:
    if obj.animations:
        anim = obj.animations.get(0)
        if anim is None:
            anim = obj.animations[min(obj.animations.keys())]
        dirs = anim.get("directions") or []
        d0 = next((d for d in dirs if int(d.get("direction", -1)) == 0 and d.get("frames")), None)
        if d0 is None:
            d0 = next((d for d in dirs if d.get("frames")), None)
        if d0:
            return int(d0["frames"][0])
    if obj.images:
        return int(obj.images[0])
    return None


def _paste_clipped(canvas: Image.Image, sprite: Image.Image, x: int, y: int) -> None:
    cw, ch = canvas.size
    sw, sh = sprite.size
    if x >= cw or y >= ch or x + sw <= 0 or y + sh <= 0:
        return
    sx0 = max(0, -x)
    sy0 = max(0, -y)
    sx1 = min(sw, cw - x)
    sy1 = min(sh, ch - y)
    sub = sprite.crop((sx0, sy0, sx1, sy1))
    canvas.paste(sub, (x + sx0, y + sy0), sub)


def _draw_quick_backdrop(
    canvas: Image.Image,
    qx: int,
    qy: int,
    obj: mfa_reader.ObjectItem,
    get_img: Callable[[int], Image.Image],
) -> None:
    raw_w = int(obj.extra.get("width", 0))
    raw_h = int(obj.extra.get("height", 0))
    if raw_w < 0:
        qx += raw_w
        raw_w = -raw_w
    if raw_h < 0:
        qy += raw_h
        raw_h = -raw_h
    if raw_w <= 0 or raw_h <= 0:
        return
    cw, ch = canvas.size
    rx0 = max(0, qx)
    ry0 = max(0, qy)
    rx1 = min(cw, qx + raw_w)
    ry1 = min(ch, qy + raw_h)
    if rx0 >= rx1 or ry0 >= ry1:
        return

    fill_type = int(obj.extra.get("fill_type", 0))
    if fill_type == 3 and obj.images:
        tile = get_img(obj.images[0])
        tw, th = tile.size
        if tw <= 0 or th <= 0:
            return
        for ty in range(qy, qy + raw_h, th):
            if ty >= ry1 or ty + th <= ry0:
                continue
            for tx in range(qx, qx + raw_w, tw):
                if tx >= rx1 or tx + tw <= rx0:
                    continue
                cx0 = max(rx0, tx)
                cy0 = max(ry0, ty)
                cx1 = min(rx1, tx + tw)
                cy1 = min(ry1, ty + th)
                sub = tile.crop((cx0 - tx, cy0 - ty, cx1 - tx, cy1 - ty))
                canvas.paste(sub, (cx0, cy0), sub)
    elif fill_type in (1, 2):
        c1 = obj.extra.get("color1", [128, 128, 128, 255])
        color = (int(c1[0]), int(c1[1]), int(c1[2]), 255)
        ImageDraw.Draw(canvas).rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=color)


def _build_parallax_tile(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    frame_index: int,
    layer0_instances: list[mfa_reader.InstanceInfo],
    get_img: Callable[[int], Image.Image],
) -> Image.Image:
    """Compone la tira de paralaje exterior (KcBoxB) respetando visibilidad de eventos."""
    bg_color = (
        int(frame.background_color[0]),
        int(frame.background_color[1]),
        int(frame.background_color[2]),
        255,
    )
    kcs: list[tuple[mfa_reader.InstanceInfo, mfa_reader.ObjectItem, dict[str, Any]]] = []
    kc_names: set[str] = set()
    for inst in layer0_instances:
        obj = frame.objects.get(inst.handle)
        if obj is None or obj.extra.get("extension_name") != "KcBoxB":
            continue
        raw = obj.extra.get("extension_data_raw")
        if not raw:
            continue
        box = export_layout.decode_kcboxb(raw)
        kcs.append((inst, obj, box))
        kc_names.add(obj.name)

    hidden: set[str] = set()
    shown: set[str] = set()
    if kc_names:
        try:
            fe = mfa.read_frame_events(frame_index)
            for ev in fe.events:
                cond_sigs = [(c.object_name, c.code) for c in ev.conditions]
                is_start = any(
                    sig in (("Storyboard", -1), ("Special", -3)) for sig in cond_sigs
                ) and not any(c.object_name == "background" for c in ev.conditions)
                if is_start:
                    for a in ev.actions:
                        if a.object_name in kc_names:
                            if a.code == 143:
                                hidden.add(a.object_name)
                            elif a.code == 142:
                                hidden.discard(a.object_name)
                if not shown and any(
                    c.object_name == "background" and c.code == -81 for c in ev.conditions
                ):
                    bg_cond = next(
                        c for c in ev.conditions if c.object_name == "background" and c.code == -81
                    )
                    val = None
                    for p in bg_cond.params:
                        if p.kind == "expression" and isinstance(p.value, dict):
                            val = p.value.get("constant_value")
                    if val == 0 or val is None:
                        for a in ev.actions:
                            if a.object_name in kc_names:
                                if a.code == 142:
                                    shown.add(a.object_name)
                                    hidden.discard(a.object_name)
                                elif a.code == 143:
                                    hidden.add(a.object_name)
        except Exception:  # noqa: BLE001
            pass

    active_kcs = [
        (inst, obj, box)
        for inst, obj, box in kcs
        if obj.name not in hidden and not obj.name.lower().startswith("hp1") and inst.y >= -50
    ]
    if not active_kcs:
        return Image.new("RGB", (427, PARALLAX_STRIP_HEIGHT), bg_color[:3])

    spr_widths: list[int] = []
    spr_heights: list[int] = []
    for _, _, box in active_kcs:
        try:
            spr = get_img(int(box["image"]))
            spr_widths.append(spr.width)
            spr_heights.append(spr.height)
        except KeyError:
            continue
    tile_w = max(427, min(MAX_PARALLAX_STRIP_WIDTH, max(spr_widths) if spr_widths else 427))
    tile_h = max(PARALLAX_STRIP_HEIGHT, min(320, max(spr_heights) if spr_heights else PARALLAX_STRIP_HEIGHT))
    strip = Image.new("RGBA", (tile_w, tile_h), bg_color)
    for inst, _, box in active_kcs:
        try:
            sprite = get_img(int(box["image"]))
        except KeyError:
            continue
        if sprite.width <= 0 or sprite.height <= 0:
            continue
        for tx in range(0, tile_w, sprite.width):
            _paste_clipped(strip, sprite, tx, inst.y)
    return strip.convert("RGB")


def compose_frame_1to1(
    mfa: mfa_reader.MFAReader,
    frame_index: int,
) -> tuple[Image.Image, Image.Image, mfa_reader.FrameData]:
    """Compone el escenario visible del frame a 1:1 (capas, decorados y objetos quietos).

    Devuelve (fg_rgba, bg_tile_rgb, frame): fg_rgba tiene alfa 0 donde se ve el
    paralaje de fondo y bg_tile_rgb provee la tira de paralaje exterior a 1:1.
    """
    frame = mfa.read_frame(frame_index)
    skip_layers = {layer.index for layer in frame.layers if layer.name in NON_DECOR_LAYER_NAMES}

    @functools.lru_cache(maxsize=1024)
    def get_img(handle: int) -> Image.Image:
        return mfa.decode_image(handle).convert("RGBA")

    @functools.lru_cache(maxsize=1024)
    def get_info(handle: int) -> mfa_reader.ImageInfo:
        return mfa.get_image_info(handle)

    by_layer: dict[int, list[mfa_reader.InstanceInfo]] = {}
    for inst in frame.instances:
        if inst.layer in skip_layers:
            continue
        if (inst.flags & 8) != 0 or inst.parent_type != 0:
            continue
        by_layer.setdefault(inst.layer, []).append(inst)

    bg_tile = _build_parallax_tile(mfa, frame, frame_index, by_layer.get(0, []), get_img)
    fg = Image.new("RGBA", (frame.width, frame.height), (0, 0, 0, 0))

    for layer_idx in sorted(by_layer.keys()):
        for inst in by_layer[layer_idx]:
            obj = frame.objects.get(inst.handle)
            if obj is None:
                continue
            if obj.type_id == 0:
                _draw_quick_backdrop(fg, inst.x, inst.y, obj, get_img)
            elif obj.type_id == 1 and obj.images:
                _paste_clipped(fg, get_img(obj.images[0]), inst.x, inst.y)
            elif obj.type_id == 2:
                if (obj.new_object_flags & 0x0008) == 0:
                    continue
                if not _is_scenery_active(obj.name):
                    continue
                handle = _first_active_handle(obj)
                if handle is None:
                    continue
                try:
                    info = get_info(handle)
                    img = get_img(handle)
                except KeyError:
                    continue
                _paste_clipped(fg, img, inst.x - info.hotspot_x, inst.y - info.hotspot_y)

    get_img.cache_clear()
    get_info.cache_clear()
    return fg, bg_tile, frame


def _best_parallax_offset(
    bg_strip: Image.Image,
    thumb_rgb: Image.Image,
    scale: float,
) -> tuple[int, int, Image.Image]:
    """Encuentra (bg_x, bg_y) en bg_strip (a 1:1) que mejor encaja detrás de thumb_rgb."""
    bw, bh = bg_strip.size
    tw, th = thumb_rgb.size
    span_w = max(1, int(round(tw / scale)))
    span_h = max(1, int(round(th / scale)))

    # Repite horizontalmente para permitir envolver el paralaje.
    reps_x = max(2, (span_w // max(1, bw)) + 2)
    bg2 = Image.new("RGB", (bw * reps_x, max(bh, span_h)))
    for rx in range(reps_x):
        bg2.paste(bg_strip, (rx * bw, 0))
    if bh < span_h and bh > 0:
        bottom = bg2.crop((0, bh - 1, bg2.width, bh))
        for y in range(bh, span_h):
            bg2.paste(bottom, (0, y))

    cw_t = max(4, int(round(16 * tw / THUMB_SIZE)))
    ch_t = max(4, int(round(16 * th / THUMB_SIZE)))
    t_small = thumb_rgb.resize((cw_t, ch_t), Image.Resampling.BOX)
    denom = float(cw_t * ch_t * 3)

    best = (999.0, 0, 0)
    max_y = max(0, bg2.height - span_h)
    step_x = max(8, bw // 16)
    step_y = max(4, max_y // 12) if max_y > 0 else 1
    for by in range(0, max_y + 1, step_y):
        for bx in range(0, bw, step_x):
            sl = bg2.crop((bx, by, bx + span_w, by + span_h)).resize(
                (cw_t, ch_t), Image.Resampling.BOX
            )
            d = sum(ImageStat.Stat(ImageChops.difference(sl, t_small)).sum) / denom
            if d < best[0]:
                best = (d, bx, by)

    _, bbx, bby = best
    for by in range(max(0, bby - step_y), min(max_y, bby + step_y) + 1, 2):
        for bx in range(max(0, bbx - step_x), min(bw - 1, bbx + step_x) + 1, 4):
            sl = bg2.crop((bx, by, bx + span_w, by + span_h)).resize(
                (cw_t, ch_t), Image.Resampling.BOX
            )
            d = sum(ImageStat.Stat(ImageChops.difference(sl, t_small)).sum) / denom
            if d < best[0]:
                best = (d, bx, by)

    _, bx, by = best
    bg_slice_scaled = bg2.crop((bx, by, bx + span_w, by + span_h)).resize(
        (tw, th), Image.Resampling.BILINEAR
    )
    return bx, by, bg_slice_scaled


def _resize_box_in_strips(rgba: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Mismos bytes que rgba.resize(size, BOX), sin duplicar la imagen entera en RGBa.

    PIL premultiplica toda la imagen y luego hace la pasada horizontal y la
    vertical. Aquí las dos primeras van por franjas de filas y solo la vertical
    ve la columna completa, ya estrecha.
    """
    out_w, out_h = size
    width, height = rgba.size
    narrow = Image.new("RGBa", (out_w, height))
    for y0 in range(0, height, RESIZE_STRIP_HEIGHT):
        y1 = min(height, y0 + RESIZE_STRIP_HEIGHT)
        strip = rgba.crop((0, y0, width, y1)).convert("RGBa")
        narrow.paste(strip.resize((out_w, y1 - y0), Image.Resampling.BOX), (0, y0))
    return narrow.resize((out_w, out_h), Image.Resampling.BOX).convert("RGBA")


def find_thumbnail_match(
    fg_rgba: Image.Image,
    thumb_rgb: Image.Image,
    scales: tuple[float, ...] = SEARCH_SCALES,
    coarse_size: int = 8,
    top_k: int = 8,
    bg_strip_rgb: Image.Image | None = None,
    min_coverage: float = MIN_FOREGROUND_COVERAGE,
) -> MatchResult:
    """Busca la posición (centro en 1:1) y escala de menor diferencia con thumb_rgb.

    Si se provee bg_strip_rgb, compone fg_rgba sobre la porción de paralaje mejor
    alineada para cada escala; en caso contrario compara solo sobre los píxeles
    opacos de fg_rgba.
    """
    if fg_rgba.mode != "RGBA":
        fg_rgba = fg_rgba.convert("RGBA")
    if thumb_rgb.mode != "RGB":
        thumb_rgb = thumb_rgb.convert("RGB")

    fw, fh = fg_rgba.size
    tw, th = thumb_rgb.size
    coarse_w = max(4, int(round(coarse_size * tw / THUMB_SIZE)))
    coarse_h = max(4, int(round(coarse_size * th / THUMB_SIZE)))
    t_coarse = thumb_rgb.resize((coarse_w, coarse_h), Image.Resampling.BOX).tobytes()
    min_coarse_opaque = max(1, int(coarse_w * coarse_h * min_coverage))
    denom_full = float(tw * th * 3)

    best_key = (255.0, 1.0, fh // 2, fw // 2)
    best_cov = 0.0
    best_bg = (0, 0)

    for s in scales:
        sw = int(round(fw * s))
        sh = int(round(fh * s))
        if sw < tw or sh < th:
            continue
        inv_s = 1.0 / s

        if bg_strip_rgb is not None:
            bg_x, bg_y, bg_slice = _best_parallax_offset(bg_strip_rgb, thumb_rgb, s)
            bg_c = bg_slice.resize((coarse_w, coarse_h), Image.Resampling.BOX).tobytes()
            bg_slice_rgba = bg_slice.convert("RGBA")
        else:
            bg_x, bg_y = 0, 0
            bg_c = None
            bg_slice_rgba = None

        cw = max(coarse_w, int(round(sw * coarse_w / tw)))
        ch = max(coarse_h, int(round(sh * coarse_h / th)))
        c_bytes = _resize_box_in_strips(fg_rgba, (cw, ch)).tobytes()
        c_stride = cw * 4

        cands: list[tuple[float, int, int]] = []
        step_c = 2 if cw > 450 else 1
        for cy in range(0, ch - coarse_h + 1, step_c):
            for cx in range(0, cw - coarse_w + 1, step_c):
                diff = 0
                opaque = 0
                base = cy * c_stride + cx * 4
                t_off = 0
                for _ in range(coarse_h):
                    for k in range(coarse_w):
                        off = base + k * 4
                        t_idx = t_off + k * 3
                        if c_bytes[off + 3] >= 128:
                            r = c_bytes[off]
                            g = c_bytes[off + 1]
                            b = c_bytes[off + 2]
                            opaque += 1
                            dr = r - t_coarse[t_idx]
                            dg = g - t_coarse[t_idx + 1]
                            db = b - t_coarse[t_idx + 2]
                            diff += (
                                (dr if dr >= 0 else -dr)
                                + (dg if dg >= 0 else -dg)
                                + (db if db >= 0 else -db)
                            )
                        elif bg_c is not None:
                            dr = bg_c[t_idx] - t_coarse[t_idx]
                            dg = bg_c[t_idx + 1] - t_coarse[t_idx + 1]
                            db = bg_c[t_idx + 2] - t_coarse[t_idx + 2]
                            diff += (
                                (dr if dr >= 0 else -dr)
                                + (dg if dg >= 0 else -dg)
                                + (db if db >= 0 else -db)
                            )
                    base += c_stride
                    t_off += coarse_w * 3
                if opaque >= min_coarse_opaque:
                    norm = (coarse_w * coarse_h * 3) if bg_c is not None else (opaque * 3)
                    cands.append((diff / norm, cx, cy))

        if not cands:
            continue
        cands.sort(key=lambda item: (item[0], item[2], item[1]))

        for _, cx, cy in cands[:top_k]:
            sx_est = int(round(cx * sw / cw))
            sy_est = int(round(cy * sh / ch))
            pad = max(16, int(round(tw / coarse_w)) + 8)
            x0_s = max(0, sx_est - pad)
            y0_s = max(0, sy_est - pad)
            x1_s = min(sw, sx_est + tw + pad)
            y1_s = min(sh, sy_est + th + pad)
            if x1_s - x0_s < tw:
                x0_s = max(0, x1_s - tw)
                x1_s = min(sw, x0_s + tw)
            if y1_s - y0_s < th:
                y0_s = max(0, y1_s - th)
                y1_s = min(sh, y0_s + th)
            if x1_s - x0_s < tw or y1_s - y0_s < th:
                continue

            orig_x0 = max(0, int(round(x0_s * inv_s)))
            orig_y0 = max(0, int(round(y0_s * inv_s)))
            orig_x1 = min(fw, max(orig_x0 + 1, int(round(x1_s * inv_s))))
            orig_y1 = min(fh, max(orig_y0 + 1, int(round(y1_s * inv_s))))
            win_w = x1_s - x0_s
            win_h = y1_s - y0_s
            win = fg_rgba.crop((orig_x0, orig_y0, orig_x1, orig_y1)).resize(
                (win_w, win_h), Image.Resampling.BILINEAR
            )

            def score_at(lx: int, ly: int) -> tuple[float, float]:
                sub = win.crop((lx, ly, lx + tw, ly + th))
                cov = ImageStat.Stat(sub.getchannel("A")).mean[0] / 255.0
                if cov < min_coverage:
                    return 255.0, cov
                if bg_slice_rgba is not None:
                    comp = Image.alpha_composite(bg_slice_rgba, sub).convert("RGB")
                    d_val = sum(ImageStat.Stat(ImageChops.difference(comp, thumb_rgb)).sum) / denom_full
                    return d_val, cov
                # Sin fondo: compara solo donde el recorte es opaco.
                mask = sub.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
                diff_img = ImageChops.difference(sub.convert("RGB"), thumb_rgb)
                stat = ImageStat.Stat(diff_img, mask=mask)
                opaque_px = stat.count[0]
                if opaque_px <= 0:
                    return 255.0, cov
                return sum(stat.sum) / (opaque_px * 3.0), cov

            local_best = (255.0, 0, 0)
            for ly in range(0, win_h - th + 1, 4):
                for lx in range(0, win_w - tw + 1, 4):
                    d_val, _ = score_at(lx, ly)
                    if d_val < local_best[0]:
                        local_best = (d_val, lx, ly)

            _, blx, bly = local_best
            for ly in range(max(0, bly - 3), min(win_h - th, bly + 3) + 1):
                for lx in range(max(0, blx - 3), min(win_w - tw, blx + 3) + 1):
                    d_val, cov = score_at(lx, ly)
                    cx_1to1 = int(round((x0_s + lx + tw / 2.0) * inv_s))
                    cy_1to1 = int(round((y0_s + ly + th / 2.0) * inv_s))
                    key = (d_val, s, cy_1to1, cx_1to1)
                    if key < best_key:
                        best_key = key
                        best_cov = cov
                        best_bg = (bg_x, bg_y)

    return MatchResult(
        center_x=best_key[3],
        center_y=best_key[2],
        scale=best_key[1],
        diff=round(best_key[0], 4),
        coverage=round(best_cov, 4),
        bg_x=best_bg[0],
        bg_y=best_bg[1],
    )


def crop_thumbnail_1to1(
    fg_rgba: Image.Image,
    bg_tile_rgb: Image.Image,
    center_x: int,
    center_y: int,
    size: int | tuple[int, int] = THUMB_SIZE,
    bg_x: int | None = None,
    bg_y: int | None = None,
    scale: float = 1.0,
) -> tuple[Image.Image, tuple[int, int]]:
    """Recorta width x height a 1:1 centrado en (center_x, center_y) sobre el fondo quieto."""
    if isinstance(size, tuple):
        out_w, out_h = size
    else:
        out_w = out_h = size

    fw, fh = fg_rgba.size
    x0 = max(0, min(max(0, fw - out_w), center_x - out_w // 2))
    y0 = max(0, min(max(0, fh - out_h), center_y - out_h // 2))

    bg_rgba = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 255))
    bw, bh = bg_tile_rgb.size
    if bw > 0 and bh > 0:
        if bg_x is not None and bg_y is not None and scale > 0.0:
            span_w = int(round(out_w / scale))
            span_h = int(round(out_h / scale))
            bg_cx = bg_x + span_w // 2
            bg_cy = bg_y + span_h // 2
            bg_x0 = (bg_cx - out_w // 2) % bw
            bg_y0 = max(0, min(max(0, bh - out_h), bg_cy - out_h // 2))
            reps_x = max(2, (out_w // bw) + 2)
            bg_tiled = Image.new("RGB", (bw * reps_x, max(bh, out_h)))
            for rx in range(reps_x):
                bg_tiled.paste(bg_tile_rgb, (rx * bw, 0))
            if bh < out_h:
                bottom = bg_tiled.crop((0, bh - 1, bg_tiled.width, bh))
                for ty in range(bh, out_h):
                    bg_tiled.paste(bottom, (0, ty))
            bg_rgba.paste(bg_tiled.crop((bg_x0, bg_y0, bg_x0 + out_w, bg_y0 + out_h)), (0, 0))
        else:
            bx_start = -(x0 % bw)
            for ty in range(0, out_h, bh):
                for tx in range(bx_start, out_w, bw):
                    bg_rgba.paste(bg_tile_rgb, (tx, ty))

    fg_crop = fg_rgba.crop((x0, y0, x0 + out_w, y0 + out_h))
    out = Image.alpha_composite(bg_rgba, fg_crop)
    out.putalpha(255)
    return out, (x0, y0)


def compose_doomsday_manual(mfa: mfa_reader.MFAReader) -> tuple[Image.Image, list[int]]:
    """Compone a mano a 1:1 la miniatura de The Doomsday: cielo, estrellas, mar y tres asteroides."""
    canvas = Image.new("RGBA", (THUMB_SIZE, THUMB_SIZE), (0, 0, 32, 255))
    used_handles: list[int] = [DOOMSDAY_SKY_HANDLE]

    sky = mfa.decode_image(DOOMSDAY_SKY_HANDLE).convert("RGBA")
    sky_crop = sky.crop((0, DOOMSDAY_SKY_CROP_Y, THUMB_SIZE, DOOMSDAY_SKY_CROP_Y + THUMB_SIZE))
    canvas.paste(sky_crop, (0, 0))

    star_imgs = [mfa.decode_image(h).convert("RGBA") for h in DOOMSDAY_STAR_HANDLES]
    used_handles.extend(DOOMSDAY_STAR_HANDLES)
    for idx, sx, sy in DOOMSDAY_STAR_POSITIONS:
        _paste_clipped(canvas, star_imgs[idx], sx, sy)

    for handle, src_x, src_y, strip_h, dest_y in DOOMSDAY_SEA_STRIPS:
        used_handles.append(handle)
        sea = mfa.decode_image(handle).convert("RGBA")
        strip = sea.crop((src_x, src_y, src_x + THUMB_SIZE, src_y + strip_h))
        _paste_clipped(canvas, strip, 0, dest_y)

    for handle, ax, ay in DOOMSDAY_ASTEROIDS:
        used_handles.append(handle)
        asteroid = mfa.decode_image(handle).convert("RGBA")
        _paste_clipped(canvas, asteroid, ax, ay)

    canvas.putalpha(255)
    return canvas, used_handles


MANUAL_COMPOSERS: dict[str, Callable[[mfa_reader.MFAReader], tuple[Image.Image, list[int]]]] = {
    "the_doomsday": compose_doomsday_manual,
}


def _generate_split_thumbnail(
    mfa: mfa_reader.MFAReader,
    orig_img: Image.Image,
    left_frames: tuple[int, ...],
    left_min_cov: float,
    right_frames: tuple[int, ...],
    right_min_cov: float,
) -> tuple[Image.Image, dict[str, Any], float]:
    """Busca y recorta a 1:1 las dos mitades verticales (56x112) de un montaje."""
    left_orig = orig_img.crop((0, 0, HALF_THUMB, THUMB_SIZE))
    right_orig = orig_img.crop((HALF_THUMB, 0, THUMB_SIZE, THUMB_SIZE))

    def match_half(
        half_orig: Image.Image, candidate_frames: tuple[int, ...], min_cov: float
    ) -> tuple[int, str, MatchResult, Image.Image, tuple[int, int]]:
        best_pack: tuple[int, str, MatchResult, Image.Image, tuple[int, int]] | None = None
        for fi in candidate_frames:
            # Una sola zona 1:1 en memoria: se suelta antes de componer la siguiente.
            fg, bg, fr = compose_frame_1to1(mfa, fi)
            try:
                m = find_thumbnail_match(fg, half_orig, bg_strip_rgb=bg, min_coverage=min_cov)
                if best_pack is None or m.diff < best_pack[2].diff:
                    crop_img, crop_xy = crop_thumbnail_1to1(
                        fg,
                        bg,
                        m.center_x,
                        m.center_y,
                        (HALF_THUMB, THUMB_SIZE),
                        bg_x=m.bg_x,
                        bg_y=m.bg_y,
                        scale=m.scale,
                    )
                    best_pack = (fi, fr.name, m, crop_img, crop_xy)
            finally:
                fg.close()
        assert best_pack is not None
        return best_pack

    l_fi, l_name, l_match, l_crop, l_xy = match_half(left_orig, left_frames, left_min_cov)
    r_fi, r_name, r_match, r_crop, r_xy = match_half(right_orig, right_frames, right_min_cov)

    combined = Image.new("RGBA", (THUMB_SIZE, THUMB_SIZE), (0, 0, 0, 255))
    combined.paste(l_crop, (0, 0))
    combined.paste(r_crop, (HALF_THUMB, 0))
    combined.putalpha(255)

    avg_diff = round((l_match.diff + r_match.diff) / 2.0, 4)
    origen: dict[str, Any] = {
        "modo": "recorte_1a1_mitades",
        "frame": l_fi,
        "frame_nombre": l_name,
        "posicion": [l_match.center_x, l_match.center_y],
        "escala": l_match.scale,
        "diferencia": avg_diff,
        "mitad_izq": {
            "frame": l_fi,
            "frame_nombre": l_name,
            "posicion": [l_match.center_x, l_match.center_y],
            "recorte": [l_xy[0], l_xy[1], HALF_THUMB, THUMB_SIZE],
            "escala": l_match.scale,
            "diferencia": l_match.diff,
            "paralaje": [l_match.bg_x, l_match.bg_y],
        },
        "mitad_der": {
            "frame": r_fi,
            "frame_nombre": r_name,
            "posicion": [r_match.center_x, r_match.center_y],
            "recorte": [r_xy[0], r_xy[1], HALF_THUMB, THUMB_SIZE],
            "escala": r_match.scale,
            "diferencia": r_match.diff,
            "paralaje": [r_match.bg_x, r_match.bg_y],
        },
    }
    return combined, origen, max(l_match.diff, r_match.diff)


def build_comparison_sheet(
    entries: list[tuple[str, Image.Image, Image.Image, dict[str, Any]]],
    scale: int = 2,
) -> Image.Image:
    """Arma una hoja de comparación (original izquierda, nueva 1:1 derecha) con etiqueta."""
    tile = THUMB_SIZE * max(1, scale)
    margin = 12
    gap = 12
    label_h = 26
    row_h = tile + label_h + margin
    width = margin * 2 + tile * 2 + gap
    height = margin + max(1, len(entries)) * row_h

    sheet = Image.new("RGBA", (width, height), (24, 24, 32, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (zone_id, orig_img, new_img, origen) in enumerate(entries):
        y = margin + idx * row_h
        x_orig = margin
        x_new = margin + tile + gap
        orig_tile = orig_img.convert("RGBA")
        new_tile = new_img.convert("RGBA")
        if scale > 1:
            orig_tile = orig_tile.resize((tile, tile), Image.Resampling.NEAREST)
            new_tile = new_tile.resize((tile, tile), Image.Resampling.NEAREST)
        sheet.paste(orig_tile, (x_orig, y))
        sheet.paste(new_tile, (x_new, y))
        draw.rectangle([x_orig - 1, y - 1, x_orig + tile, y + tile], outline=(160, 160, 180, 255))
        draw.rectangle([x_new - 1, y - 1, x_new + tile, y + tile], outline=(240, 210, 80, 255))
        modo = origen.get("modo", "?")
        escala = origen.get("escala", 0.0)
        dif = origen.get("diferencia", 0.0)
        label = f"{zone_id} | {modo} | s={escala:.2f} d={dif:.1f}"
        draw.text((margin, y + tile + 5), label, fill=(235, 235, 240, 255))

    sheet.putalpha(255)
    return sheet


def _is_flat_image(img: Image.Image) -> bool:
    colors = img.getcolors(maxcolors=MIN_STATIC_CROP_COLORS)
    return colors is not None and len(colors) < MIN_STATIC_CROP_COLORS


def generate_zone_thumbnails(
    mfa_path: Path,
    out_dir: Path,
    sheet_path: Path | None = None,
    catalog_path: Path | None = DEFAULT_CATALOG_PATH,
    include_all: bool = False,
    diff_threshold: float = DEFAULT_DIFF_THRESHOLD,
) -> dict[str, Any]:
    """Genera las miniaturas 1:1 en out_dir, actualiza imagenes.json y guarda la hoja opcional."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    metadata: dict[str, dict[str, Any]] = {}
    sheet_entries: list[tuple[str, Image.Image, Image.Image, dict[str, Any]]] = []

    with mfa_reader.MFAReader(mfa_path) as mfa:
        zones = resolve_target_zones(mfa, catalog_path=catalog_path, include_all=include_all)
        for zone in zones:
            orig_img = mfa.decode_image(zone.original_handle).convert("RGB")
            orig_info = mfa.get_image_info(zone.original_handle)

            if zone.zone_id in MANUAL_COMPOSERS:
                new_img, used_handles = MANUAL_COMPOSERS[zone.zone_id](mfa)
                origen: dict[str, Any] = {
                    "modo": "compuesto_manual",
                    "frame": zone.frame_index,
                    "frame_nombre": zone.frame_name,
                    "posicion": [HALF_THUMB, HALF_THUMB],
                    "escala": 1.0,
                    "diferencia": 0.0,
                    "umbral": diff_threshold,
                    "piezas_manual": used_handles,
                }
            elif zone.zone_id in FIXED_CROPS:
                spec = FIXED_CROPS[zone.zone_id]
                fg_rgba, bg_tile_rgb, fixed_frame = compose_frame_1to1(mfa, spec.frame_index)
                try:
                    new_img, (crop_x, crop_y) = crop_thumbnail_1to1(
                        fg_rgba,
                        bg_tile_rgb,
                        spec.center_x,
                        spec.center_y,
                        THUMB_SIZE,
                        bg_x=spec.bg_x,
                        bg_y=spec.bg_y,
                        scale=spec.scale,
                    )
                finally:
                    fg_rgba.close()
                origen = {
                    "modo": "tabla_fija",
                    "frame": spec.frame_index,
                    "frame_nombre": fixed_frame.name,
                    "posicion": [spec.center_x, spec.center_y],
                    "recorte": [crop_x, crop_y, THUMB_SIZE, THUMB_SIZE],
                    "escala": spec.scale,
                    "diferencia": 0.0,
                    "paralaje": [spec.bg_x, spec.bg_y],
                }
            elif zone.zone_id in SPLIT_ZONE_CANDIDATE_FRAMES:
                left_frames, left_min_cov, right_frames, right_min_cov = (
                    SPLIT_ZONE_CANDIDATE_FRAMES[zone.zone_id]
                )
                new_img, origen, worst_diff = _generate_split_thumbnail(
                    mfa, orig_img, left_frames, left_min_cov, right_frames, right_min_cov
                )
                if worst_diff > diff_threshold or _is_flat_image(new_img):
                    raise ValueError(
                        f"Zona {zone.zone_id!r}: diferencia {worst_diff:.2f} supera el umbral "
                        f"{diff_threshold:.2f} (o recorte plano) y no tiene posición fija"
                    )
            else:
                fg_rgba, bg_tile_rgb, _frame = compose_frame_1to1(mfa, zone.frame_index)
                try:
                    match = find_thumbnail_match(fg_rgba, orig_img, bg_strip_rgb=bg_tile_rgb)
                    static_crop, (crop_x, crop_y) = crop_thumbnail_1to1(
                        fg_rgba,
                        bg_tile_rgb,
                        match.center_x,
                        match.center_y,
                        THUMB_SIZE,
                        bg_x=match.bg_x,
                        bg_y=match.bg_y,
                        scale=match.scale,
                    )
                finally:
                    fg_rgba.close()

                if match.diff > diff_threshold or _is_flat_image(static_crop):
                    raise ValueError(
                        f"Zona {zone.zone_id!r}: diferencia {match.diff:.2f} supera el umbral "
                        f"{diff_threshold:.2f} (o recorte plano) y no tiene posición fija"
                    )

                new_img = static_crop
                origen = {
                    "modo": "recorte_1a1",
                    "frame": zone.frame_index,
                    "frame_nombre": zone.frame_name,
                    "posicion": [match.center_x, match.center_y],
                    "recorte": [crop_x, crop_y, THUMB_SIZE, THUMB_SIZE],
                    "escala": match.scale,
                    "diferencia": match.diff,
                    "paralaje": [match.bg_x, match.bg_y],
                }

            save_deterministic_png(new_img, out_dir / zone.archivo)
            metadata[zone.zone_id] = {
                "archivo": zone.archivo,
                "imagen": zone.original_handle,
                "ancho": new_img.width,
                "alto": new_img.height,
                "hotspot": [int(orig_info.hotspot_x), int(orig_info.hotspot_y)],
                "origen": origen,
            }
            sheet_entries.append((zone.zone_id, orig_img, new_img, origen))

    payload = {"schema_version": 1, "piezas": metadata}
    json_bytes = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    (out_dir / "imagenes.json").write_bytes(json_bytes)

    if sheet_path is not None:
        sheet = build_comparison_sheet(sheet_entries)
        sheet_path.parent.mkdir(parents=True, exist_ok=True)
        save_deterministic_png(sheet, sheet_path)

    return payload


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Rehace a 1:1 las miniaturas de zona (112x112) leyendo el .mfa de solo lectura."
    )
    parser.add_argument("mfa", type=Path, help="Ruta al archivo .mfa de solo lectura")
    parser.add_argument("out_dir", type=Path, help="Carpeta de salida (p. ej. port/assets/ui/zonas)")
    parser.add_argument(
        "--hoja",
        type=Path,
        default=None,
        help="Ruta opcional para la hoja de comparación original vs nueva (p. ej. .scratch/miniaturas.png)",
    )
    parser.add_argument(
        "--catalogo",
        type=Path,
        default=DEFAULT_CATALOG_PATH,
        help="Ruta a act_catalog.gd (por defecto port/menus/act_catalog.gd)",
    )
    parser.add_argument(
        "--todas",
        action="store_true",
        help="Genera todas las zonas del frame 3 ignorando el filtro del catálogo",
    )
    parser.add_argument(
        "--umbral",
        type=float,
        default=DEFAULT_DIFF_THRESHOLD,
        help=f"Umbral de diferencia máximo aceptado (por defecto {DEFAULT_DIFF_THRESHOLD})",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    payload = generate_zone_thumbnails(
        mfa_path=args.mfa,
        out_dir=args.out_dir,
        sheet_path=args.hoja,
        catalog_path=args.catalogo,
        include_all=args.todas,
        diff_threshold=args.umbral,
    )
    for zid, entry in payload["piezas"].items():
        org = entry["origen"]
        print(
            f"{zid}: {entry['archivo']} ({entry['ancho']}x{entry['alto']}) "
            f"modo={org['modo']} pos={org['posicion']} s={org['escala']} d={org['diferencia']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
