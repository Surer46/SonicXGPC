"""Generador determinista de miniaturas de zona nítidas a 1:1 (A98).

Lee el .mfa de solo lectura vía tools/fusion/mfa_reader.py (sin exportar escenas
completas a port/assets) y, para cada zona del catálogo port/menus/act_catalog.gd
(o la lista completa de zonas del frame 3 si el catálogo no existe o está vacío):

  1. Compone el frame del primer acto a 1:1 (decorado y fondos quietos, en orden
     de capas).
  2. Busca la posición y escala (entre 0,4 y 0,8) que mejor coincide con la
     miniatura original de 112x112 del objeto "levelselect" (frame 3).
  3. Recorta 112x112 a 1:1 centrado en ese punto sin filtrar ni reescalar.
  4. Si la diferencia supera el umbral (p. ej. The Doomsday, cuyos fondos y
     asteroides se arman en tiempo de ejecución), compone la miniatura a mano
     a 1:1 con piezas reales del .mfa.
  5. Guarda los PNG (112x112 RGBA opacos, deterministas), actualiza imagenes.json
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

from PIL import Image, ImageDraw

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
MIN_FOREGROUND_COVERAGE = 0.45
MIN_STATIC_CROP_COLORS = 16
NON_DECOR_LAYER_NAMES: frozenset[str] = frozenset({"GUI", "Level Card"})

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
    # Busca el cierre del arreglo ZONES contando corchetes.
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

    # Extrae cada diccionario de primer nivel dentro de ZONES.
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
    frame: mfa_reader.FrameData,
    layer0_instances: list[mfa_reader.InstanceInfo],
    get_img: Callable[[int], Image.Image],
) -> Image.Image:
    """Compone un mosaico estático del fondo de paralaje (KcBoxB) o el color de fondo."""
    bg_color = (
        int(frame.background_color[0]),
        int(frame.background_color[1]),
        int(frame.background_color[2]),
        255,
    )
    kcboxes: list[tuple[mfa_reader.ObjectItem, dict[str, Any]]] = []
    for inst in layer0_instances:
        obj = frame.objects.get(inst.handle)
        if obj is None or obj.extra.get("extension_name") != "KcBoxB":
            continue
        raw = obj.extra.get("extension_data_raw")
        if not raw:
            continue
        box = export_layout.decode_kcboxb(raw)
        if int(box["height"]) >= 100:
            kcboxes.append((obj, box))

    if not kcboxes:
        return Image.new("RGB", (THUMB_SIZE, THUMB_SIZE), bg_color[:3])

    named_parallax = [(o, b) for o, b in kcboxes if "parallax" in o.name.lower()]
    chosen = named_parallax if named_parallax else kcboxes

    tile_w = max(THUMB_SIZE, min(640, max(int(b["width"]) for _, b in chosen)))
    tile_h = max(THUMB_SIZE, min(480, max(int(b["height"]) for _, b in chosen)))
    tile = Image.new("RGBA", (tile_w, tile_h), bg_color)
    for _, box in chosen:
        img_handle = int(box["image"])
        try:
            sprite = get_img(img_handle)
        except KeyError:
            continue
        if sprite.width <= 0 or sprite.height <= 0:
            continue
        for tx in range(0, tile_w, sprite.width):
            _paste_clipped(tile, sprite, tx, 0)
    return tile.convert("RGB")


def compose_frame_1to1(
    mfa: mfa_reader.MFAReader,
    frame_index: int,
) -> tuple[Image.Image, Image.Image, mfa_reader.FrameData]:
    """Compone el decorado quieto (Quick Backdrop y Backdrop) del frame a 1:1.

    Devuelve (fg_rgba, bg_tile_rgb, frame): fg_rgba tiene alfa 0 donde no hay
    decorado para poder buscar sin que el desplazamiento del paralaje distorsione
    la métrica, y bg_tile_rgb provee el fondo quieto al recortar a 1:1.
    """
    frame = mfa.read_frame(frame_index)
    skip_layers = {layer.index for layer in frame.layers if layer.name in NON_DECOR_LAYER_NAMES}

    @functools.lru_cache(maxsize=512)
    def get_img(handle: int) -> Image.Image:
        return mfa.decode_image(handle).convert("RGBA")

    by_layer: dict[int, list[mfa_reader.InstanceInfo]] = {}
    for inst in frame.instances:
        if inst.layer in skip_layers:
            continue
        if (inst.flags & 8) != 0 or inst.parent_type != 0:
            continue
        by_layer.setdefault(inst.layer, []).append(inst)

    bg_tile = _build_parallax_tile(frame, by_layer.get(0, []), get_img)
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

    get_img.cache_clear()
    return fg, bg_tile, frame


def _masked_l1_window(
    win_rgba_bytes: bytes,
    win_w: int,
    lx: int,
    ly: int,
    thumb_rgb_bytes: bytes,
    tw: int,
    th: int,
    min_opaque_pixels: int,
    step: int = 1,
) -> tuple[float, float]:
    """MAE enmascarado de un recorte (lx, ly, tw, th) dentro de una ventana RGBA."""
    diff = 0
    opaque = 0
    sampled = 0
    w_stride = win_w * 4
    t_stride = tw * 3
    for row in range(0, th, step):
        w_base = (ly + row) * w_stride + lx * 4
        t_base = row * t_stride
        for col in range(0, tw, step):
            w_off = w_base + col * 4
            if win_rgba_bytes[w_off + 3] >= 128:
                t_off = t_base + col * 3
                dr = win_rgba_bytes[w_off] - thumb_rgb_bytes[t_off]
                dg = win_rgba_bytes[w_off + 1] - thumb_rgb_bytes[t_off + 1]
                db = win_rgba_bytes[w_off + 2] - thumb_rgb_bytes[t_off + 2]
                diff += (dr if dr >= 0 else -dr) + (dg if dg >= 0 else -dg) + (db if db >= 0 else -db)
                opaque += 1
            sampled += 1
    cov = opaque / sampled if sampled > 0 else 0.0
    min_req = max(1, int(min_opaque_pixels / (step * step)))
    if opaque < min_req:
        return 255.0, cov
    return diff / (opaque * 3), cov


def find_thumbnail_match(
    fg_rgba: Image.Image,
    thumb_rgb: Image.Image,
    scales: tuple[float, ...] = SEARCH_SCALES,
    coarse_size: int = 8,
    top_k: int = 8,
) -> MatchResult:
    """Busca la posición (centro en 1:1) y escala de menor diferencia con thumb_rgb."""
    if fg_rgba.mode != "RGBA":
        fg_rgba = fg_rgba.convert("RGBA")
    if thumb_rgb.mode != "RGB":
        thumb_rgb = thumb_rgb.convert("RGB")

    fw, fh = fg_rgba.size
    tw, th = thumb_rgb.size
    thumb_bytes = thumb_rgb.tobytes()
    t_coarse = thumb_rgb.resize((coarse_size, coarse_size), Image.Resampling.BOX).tobytes()
    min_coarse_opaque = max(1, int(coarse_size * coarse_size * MIN_FOREGROUND_COVERAGE))
    min_full_opaque = max(1, int(tw * th * MIN_FOREGROUND_COVERAGE))

    best_key = (255.0, 1.0, fh // 2, fw // 2)
    best_cov = 0.0

    for s in scales:
        sw = int(round(fw * s))
        sh = int(round(fh * s))
        if sw < tw or sh < th:
            continue
        inv_s = 1.0 / s

        cw = max(coarse_size, int(round(sw * coarse_size / tw)))
        ch = max(coarse_size, int(round(sh * coarse_size / th)))
        c_bytes = fg_rgba.resize((cw, ch), Image.Resampling.BOX).tobytes()
        c_stride = cw * 4

        cands: list[tuple[float, int, int]] = []
        for cy in range(0, ch - coarse_size + 1):
            for cx in range(0, cw - coarse_size + 1):
                diff = 0
                opaque = 0
                base = cy * c_stride + cx * 4
                t_off = 0
                for _ in range(coarse_size):
                    for k in range(coarse_size):
                        off = base + k * 4
                        if c_bytes[off + 3] >= 128:
                            dr = c_bytes[off] - t_coarse[t_off + k * 3]
                            dg = c_bytes[off + 1] - t_coarse[t_off + k * 3 + 1]
                            db = c_bytes[off + 2] - t_coarse[t_off + k * 3 + 2]
                            diff += (
                                (dr if dr >= 0 else -dr)
                                + (dg if dg >= 0 else -dg)
                                + (db if db >= 0 else -db)
                            )
                            opaque += 1
                    base += c_stride
                    t_off += coarse_size * 3
                if opaque >= min_coarse_opaque:
                    cands.append((diff / (opaque * 3), cx, cy))

        if not cands:
            continue
        cands.sort(key=lambda item: (item[0], item[2], item[1]))

        for _, cx, cy in cands[:top_k]:
            sx_est = int(round(cx * sw / cw))
            sy_est = int(round(cy * sh / ch))
            pad = max(16, int(round(tw / coarse_size)) + 8)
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
            win_bytes = (
                fg_rgba.crop((orig_x0, orig_y0, orig_x1, orig_y1))
                .resize((win_w, win_h), Image.Resampling.BILINEAR)
                .tobytes()
            )

            # Búsqueda fina en tres pasos: paso 4 (submuestreo 4), paso 1 (submuestreo 2) y exacto ±1.
            local_best = (255.0, 0, 0)
            for ly in range(0, win_h - th + 1, 4):
                for lx in range(0, win_w - tw + 1, 4):
                    d, _ = _masked_l1_window(
                        win_bytes, win_w, lx, ly, thumb_bytes, tw, th, min_full_opaque, step=4
                    )
                    if d < local_best[0]:
                        local_best = (d, lx, ly)

            _, blx, bly = local_best
            mid_best = (255.0, blx, bly)
            for ly in range(max(0, bly - 3), min(win_h - th, bly + 3) + 1):
                for lx in range(max(0, blx - 3), min(win_w - tw, blx + 3) + 1):
                    d, _ = _masked_l1_window(
                        win_bytes, win_w, lx, ly, thumb_bytes, tw, th, min_full_opaque, step=2
                    )
                    if d < mid_best[0]:
                        mid_best = (d, lx, ly)

            _, mlx, mly = mid_best
            for ly in range(max(0, mly - 1), min(win_h - th, mly + 1) + 1):
                for lx in range(max(0, mlx - 1), min(win_w - tw, mlx + 1) + 1):
                    d, cov = _masked_l1_window(
                        win_bytes, win_w, lx, ly, thumb_bytes, tw, th, min_full_opaque, step=1
                    )
                    cx_1to1 = int(round((x0_s + lx + tw / 2.0) * inv_s))
                    cy_1to1 = int(round((y0_s + ly + th / 2.0) * inv_s))
                    key = (d, s, cy_1to1, cx_1to1)
                    if key < best_key:
                        best_key = key
                        best_cov = cov

    return MatchResult(
        center_x=best_key[3],
        center_y=best_key[2],
        scale=best_key[1],
        diff=round(best_key[0], 4),
        coverage=round(best_cov, 4),
    )


def crop_thumbnail_1to1(
    fg_rgba: Image.Image,
    bg_tile_rgb: Image.Image,
    center_x: int,
    center_y: int,
    size: int = THUMB_SIZE,
) -> tuple[Image.Image, tuple[int, int]]:
    """Recorta size x size a 1:1 centrado en (center_x, center_y) sobre el fondo quieto."""
    fw, fh = fg_rgba.size
    x0 = max(0, min(max(0, fw - size), center_x - size // 2))
    y0 = max(0, min(max(0, fh - size), center_y - size // 2))

    # Mosaico de fondo quieto alineado horizontalmente a x0 y verticalmente desde arriba.
    bg_rgba = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    bw, bh = bg_tile_rgb.size
    if bw > 0 and bh > 0:
        bx_start = -(x0 % bw)
        for ty in range(0, size, bh):
            for tx in range(bx_start, size, bw):
                bg_rgba.paste(bg_tile_rgb, (tx, ty))

    fg_crop = fg_rgba.crop((x0, y0, x0 + size, y0 + size))
    out = Image.alpha_composite(bg_rgba, fg_crop)
    # Garantiza RGBA 100 % opaco (sin semitransparencias).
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


def build_comparison_sheet(
    entries: list[tuple[str, Image.Image, Image.Image, dict[str, Any]]],
) -> Image.Image:
    """Arma una hoja de comparación (original izquierda, nueva 1:1 derecha) con etiqueta."""
    margin = 12
    gap = 12
    label_h = 26
    row_h = THUMB_SIZE + label_h + margin
    width = margin * 2 + THUMB_SIZE * 2 + gap
    height = margin + max(1, len(entries)) * row_h

    sheet = Image.new("RGBA", (width, height), (24, 24, 32, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (zone_id, orig_img, new_img, origen) in enumerate(entries):
        y = margin + idx * row_h
        x_orig = margin
        x_new = margin + THUMB_SIZE + gap
        sheet.paste(orig_img.convert("RGBA"), (x_orig, y))
        sheet.paste(new_img.convert("RGBA"), (x_new, y))
        draw.rectangle([x_orig - 1, y - 1, x_orig + THUMB_SIZE, y + THUMB_SIZE], outline=(160, 160, 180, 255))
        draw.rectangle([x_new - 1, y - 1, x_new + THUMB_SIZE, y + THUMB_SIZE], outline=(240, 210, 80, 255))
        modo = origen.get("modo", "?")
        escala = origen.get("escala", 0.0)
        dif = origen.get("diferencia", 0.0)
        label = f"{zone_id} | {modo} | s={escala:.2f} d={dif:.1f}"
        draw.text((margin, y + THUMB_SIZE + 5), label, fill=(235, 235, 240, 255))

    sheet.putalpha(255)
    return sheet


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

            fg_rgba, bg_tile_rgb, _frame = compose_frame_1to1(mfa, zone.frame_index)
            match = find_thumbnail_match(fg_rgba, orig_img)
            static_crop, (crop_x, crop_y) = crop_thumbnail_1to1(
                fg_rgba, bg_tile_rgb, match.center_x, match.center_y, THUMB_SIZE
            )
            static_colors = static_crop.getcolors(maxcolors=MIN_STATIC_CROP_COLORS)
            lacks_static_detail = static_colors is not None and len(static_colors) < MIN_STATIC_CROP_COLORS

            if (match.diff > diff_threshold or lacks_static_detail) and zone.zone_id in MANUAL_COMPOSERS:
                new_img, used_handles = MANUAL_COMPOSERS[zone.zone_id](mfa)
                origen: dict[str, Any] = {
                    "modo": "compuesto_manual",
                    "frame": zone.frame_index,
                    "frame_nombre": zone.frame_name,
                    "posicion": [match.center_x, match.center_y],
                    "escala": match.scale,
                    "diferencia": match.diff,
                    "umbral": diff_threshold,
                    "piezas_manual": used_handles,
                }
            else:
                new_img = static_crop
                origen = {
                    "modo": "recorte_1a1",
                    "frame": zone.frame_index,
                    "frame_nombre": zone.frame_name,
                    "posicion": [match.center_x, match.center_y],
                    "recorte": [crop_x, crop_y, THUMB_SIZE, THUMB_SIZE],
                    "escala": match.scale,
                    "diferencia": match.diff,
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
        help=f"Umbral de diferencia para pasar a compuesto manual (por defecto {DEFAULT_DIFF_THRESHOLD})",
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
            f"modo={org['modo']} pos={org['posicion']} s={org['escala']} diff={org['diferencia']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
