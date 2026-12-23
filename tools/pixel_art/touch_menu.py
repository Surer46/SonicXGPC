#!/usr/bin/env python3
"""Genera las piezas gráficas de los menús táctiles (A205).

Produce en el directorio indicado PNG RGBA deterministas y un piezas.json con el
nombre, tamaño, ancla y márgenes de cada uno (solo Pillow):
  - medallones: aro normal y elegido (centro transparente), sombra interior con
    brillo del cristal, halo dorado y fondo liso;
  - placas inclinadas en tres trozos (izq, centro, der) y su reflejo suelto;
  - botones abombados, iconos, engrane, interruptor, cinta a cuadros y puntos;
  - atlas de letra grande en oro y en plata.

Convenciones de piezas.json:
  - ancla: píxel del PNG que se coloca en la posición pedida (centro en piezas
    redondas e iconos; esquina superior izquierda lógica en las rectangulares);
  - margenes: [izquierda, arriba, derecha, abajo] que sobran alrededor de la
    pieza lógica (sombra, contorno o resplandor).

Placa de ancho lógico w (múltiplo de 4, mínimo 32) en (x, y): "izq" en (x, y),
"centro" repetido desde x + 20 cada 4 px, (w - 32) / 4 veces, y "der" en
(x + w - 12, y); cada trozo se coloca por su ancla.

Uso:
  python -I -B tools/pixel_art/touch_menu.py port/assets/ui/menu_tactil --hoja .scratch/menu_tactil_hoja.png
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

from PIL import Image, ImageDraw

RGB = Tuple[int, int, int]
RGBA = Tuple[int, int, int, int]
Point = Tuple[float, float]

REPO_ROOT = Path(__file__).resolve().parents[2]
FONT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "fuente"

TRANSPARENT: RGBA = (0, 0, 0, 0)
BLACK: RGBA = (0, 0, 0, 255)
INK: RGBA = (8, 8, 16, 255)

# Paletas de oscuro a claro (maqueta v2).
STEEL: Tuple[RGB, ...] = ((8, 8, 16), (24, 24, 40), (40, 40, 64), (64, 64, 96), (96, 104, 144), (144, 160, 200), (208, 220, 244))
GOLD: Tuple[RGB, ...] = ((56, 24, 0), (120, 56, 0), (184, 104, 8), (232, 160, 16), (248, 208, 48), (248, 244, 168))
RED: Tuple[RGB, ...] = ((40, 0, 8), (96, 8, 16), (160, 24, 24), (216, 48, 32))
PLATE: Tuple[RGB, ...] = ((8, 8, 18), (16, 16, 32), (28, 28, 50), (42, 42, 70), (64, 66, 102))
SILVER: Tuple[RGB, ...] = ((64, 64, 96), (112, 120, 160), (160, 168, 200), (208, 212, 232), (248, 248, 252))
HALO_COLOR: RGB = (248, 176, 16)

BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))

MEDAL_RADII = (64, 56, 54, 48, 38, 34, 25)
MEDAL_FILL_RADII = (25,)
HALO_WIDTH = 12

PLATE_HEIGHTS = (26, 28, 30, 31, 34, 37, 46)
PLATE_STATES = ("normal", "elegida", "roja", "pulsada")
PLATE_CUT = 8
PLATE_LEFT = 20
PLATE_CENTER = 4
PLATE_RIGHT = 12
PLATE_MARGINS = (2, 2, 2, 3)  # resplandor alrededor y sombra debajo
PLATE_SHADOW: RGBA = (0, 0, 0, 150)
PLATE_GLOW: RGBA = HALO_COLOR + (60,)
GLINT_ALPHA = 30
GLINT_SPAN = 17

BUTTON_RADII = (8, 10, 12, 19)

SWITCH_SIZE = (56, 20)
RIBBON_PERIOD = 12
RIBBON_HALF = 5

GLYPH_CELL = (17, 15)
GLYPH_ORIGIN = (1, 1)
BIG_ADVANCE = 16
BIG_SPACE = 12
GLYPH_GRADIENT = (0.75, 0.9, 1.0, 1.0, 0.85, 0.7, 0.45, 0.4, 0.5, 0.55, 0.6, 0.65)


def ramp(value: float, palette: Sequence[RGB], x: int, y: int) -> RGBA:
    """Color opaco de la rampa para value en 0..1, con tramado Bayer 4x4."""
    last = len(palette) - 1
    dither = (BAYER[y % 4][x % 4] + 0.5) / 16.0 - 0.5
    index = math.floor(value * last + 0.5 + dither * 0.9)
    return palette[min(max(index, 0), last)] + (255,)


def paint(size: Tuple[int, int], pixel: Callable[[int, int], Optional[RGBA]]) -> Image.Image:
    """Imagen RGBA cuyo píxel (x, y) es pixel(x, y); None queda transparente."""
    image = Image.new("RGBA", size, TRANSPARENT)
    data = image.load()
    for y in range(size[1]):
        for x in range(size[0]):
            color = pixel(x, y)
            if color is not None:
                data[x, y] = color
    return image


def ellipse_mask(size: Tuple[int, int], box: Tuple[int, int, int, int]) -> Any:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).ellipse(box, fill=255)
    return mask.load()


# --- Medallones -------------------------------------------------------------

def rim_width(radius: int) -> int:
    return max(4, radius // 8)


def medal_ring(radius: int, selected: bool) -> Image.Image:
    rim = rim_width(radius)
    inner = radius - rim
    size = (2 * radius + 3, 2 * radius + 5)
    shadow = ellipse_mask(size, (0, 2, 2 * radius + 2, radius + radius + 4))
    line = 1.1 if selected else 0.6

    def pixel(px: int, py: int) -> Optional[RGBA]:
        dx, dy = px - radius - 1, py - radius
        d = math.hypot(dx, dy)
        if d <= radius + 0.3:
            angle = (-dx * 0.5 - dy * 0.86) / max(d, 1.0)
            if abs(d - inner) <= line:
                return ramp(0.62 + 0.36 * angle, GOLD, dx + radius, dy + radius) if selected else INK
            if d > inner:
                t = (radius - d) / rim
                value = 0.5 + 0.45 * angle if t < 0.5 else 0.45 - 0.42 * angle
                if t < 0.45 and math.degrees(math.atan2(dy, dx)) % 15 < 3:
                    value *= 0.45  # muescas del borde, como la palanca del juego
                return ramp(value, STEEL, dx + radius, dy + radius)
            return None
        return BLACK if shadow[px, py] else None

    return paint(size, pixel)


def medal_shade(radius: int) -> Image.Image:
    """Sombra interior del hueco con el brillo del cristal encima."""
    inner = radius - rim_width(radius)
    size = (2 * radius + 1, 2 * radius + 1)

    def shade(px: int, py: int) -> Optional[RGBA]:
        dx, dy = px - radius, py - radius
        d = math.hypot(dx, dy)
        if d > inner:
            return None
        depth = inner - d
        light = 0.45 if depth < 3 else (0.75 if depth < 6 else 1.0)
        if dy < 0 and depth < 8:
            light *= 0.85
        return (0, 0, 0, round((1.0 - light) * 255)) if light < 1.0 else None

    def glint(px: int, py: int) -> Optional[RGBA]:
        dx, dy = px - radius, py - radius
        depth = inner - math.hypot(dx, dy)
        if (depth > 4
                and math.hypot(dx + radius * 0.05, dy + radius * 0.95) < radius * 0.95
                and math.hypot(dx, dy + radius * 0.35) > radius * 0.78):
            return (255, 255, 255, 70)
        return None

    return Image.alpha_composite(paint(size, shade), paint(size, glint))


def medal_halo(radius: int) -> Image.Image:
    start = radius + 1
    half = start + HALO_WIDTH

    def pixel(px: int, py: int) -> Optional[RGBA]:
        d = math.hypot(px - half, py - half)
        if d < start:
            return None
        value = min(max(1.0 - (d - start) / HALO_WIDTH, 0.0), 1.0) ** 2 * 0.55
        dither = (BAYER[py % 4][px % 4] + 0.5) / 16.0 - 0.5
        value = math.floor(value * 6 + dither + 0.5) / 6
        alpha = int(min(max(value * 255, 0), 255))
        return HALO_COLOR + (alpha,) if alpha else None

    return paint((2 * half + 1, 2 * half + 1), pixel)


def medal_fill(radius: int) -> Image.Image:
    """Fondo liso para un medallón sin imagen (personajes)."""
    inner = radius - rim_width(radius)

    def pixel(px: int, py: int) -> Optional[RGBA]:
        dx, dy = px - radius, py - radius
        if math.hypot(dx, dy) > inner:
            return None
        return ramp(0.35 - 0.28 * dy / radius, PLATE, px, py)

    return paint((2 * radius + 1, 2 * radius + 1), pixel)


# --- Placas -----------------------------------------------------------------

def plate_offset(y: int, height: int) -> float:
    return (height - 1 - y) * PLATE_CUT / height


def plate(width: int, height: int, state: str) -> Image.Image:
    """Placa completa de ancho lógico width, sin el reflejo."""
    left, top, right, bottom = PLATE_MARGINS
    size = (width + left + right, height + top + bottom)

    def inside(x: int, y: int) -> bool:
        if not 0 <= y < height:
            return False
        off = plate_offset(y, height)
        return off <= x < width - PLATE_CUT + off

    def body(px: int, py: int) -> Optional[RGBA]:
        x, y = px - left, py - top
        if not inside(x, y):
            return None
        upper = y < height / 2
        border = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
        if border:
            if state == "elegida":
                return ramp(0.85 if upper else 0.5, GOLD, x, y)
            return ramp((0.8 if upper else 0.35) * 0.75, RED if state == "roja" else STEEL, x, y)
        u = x - plate_offset(y, height)
        if state == "elegida" and 3 <= u < 11 and 1 < y < height - 2:
            checker = (math.floor((u - 3) / 4) + (y - 2) // 4) % 2 == 0
            return (216, 32, 16, 255) if checker else (24, 8, 16, 255)
        value = 0.62 - 0.5 * y / height - (0.10 if y % 2 else 0.0)
        if state == "roja":
            return ramp(value * 0.8, RED, x, y)
        if state == "elegida":
            value += 0.12
        elif state == "pulsada":
            value *= 0.55
        return ramp(value, PLATE, x, y)

    image = Image.new("RGBA", size, TRANSPARENT)
    if state == "elegida":
        glow = Image.new("RGBA", size, TRANSPARENT)
        ImageDraw.Draw(glow).polygon(
            [(left + PLATE_CUT, top - 2), (left + width + 1, top - 2),
             (left + width + 1 - PLATE_CUT, top + height + 1), (left - 2, top + height + 1)],
            fill=PLATE_GLOW,
        )
        image.alpha_composite(glow)
    image.alpha_composite(paint(size, lambda px, py: PLATE_SHADOW if inside(px - left - 2, py - top - 3) else None))
    image.alpha_composite(paint(size, body))
    return image


def plate_parts(height: int, state: str) -> Dict[str, Image.Image]:
    """Trozos izq, centro y der recortados de una placa de referencia."""
    width = PLATE_LEFT + PLATE_CENTER + PLATE_RIGHT
    full = plate(width, height, state)
    a = PLATE_MARGINS[0] + PLATE_LEFT
    b = a + PLATE_CENTER
    return {
        "izq": full.crop((0, 0, a, full.height)),
        "centro": full.crop((a, 0, b, full.height)),
        "der": full.crop((b, 0, full.width, full.height)),
    }


def plate_glint(height: int) -> Image.Image:
    """Reflejo suelto de la placa elegida: dos franjas inclinadas."""
    def pixel(x: int, y: int) -> Optional[RGBA]:
        if not 0 < y < height - 1:
            return None
        u = x - plate_offset(y, height)
        if 0 < u < 10 or 14 < u < GLINT_SPAN:
            return (255, 255, 255, GLINT_ALPHA)
        return None

    return paint((GLINT_SPAN + PLATE_CUT, height), pixel)


# --- Botones e iconos -------------------------------------------------------

def button(radius: int, pressed: bool = False) -> Image.Image:
    """Botón abombado; pulsado se hunde 2 px y se oscurece."""
    size = (2 * radius + 3, 2 * radius + 4)
    sink = 2 if pressed else 0
    shadow = ellipse_mask(size, (0, 1, 2 * radius + 2, 2 * radius + 3))

    def pixel(px: int, py: int) -> Optional[RGBA]:
        dx, dy = px - radius - 1, py - radius - sink
        d = math.hypot(dx, dy)
        if d <= radius + 0.3:
            light = (-dx * 0.4 - dy * 0.9) / radius
            if d > radius - 2.2:
                value = 0.55 + 0.45 * light
            else:
                value = 0.30 + 0.30 * light
            if pressed:
                value = value * 0.65
            return ramp(value, STEEL, dx + radius, dy + radius)
        return BLACK if shadow[px, py] else None

    return paint(size, pixel)


def polygons_icon(polygons: Sequence[Sequence[Point]], palette: Sequence[RGB] = GOLD) -> Tuple[Image.Image, Tuple[int, int]]:
    """Polígonos con degradado y contorno negro; devuelve imagen y ancla (origen)."""
    xs = [p[0] for poly in polygons for p in poly]
    ys = [p[1] for poly in polygons for p in poly]
    x0, y0 = math.floor(min(xs)) - 1, math.floor(min(ys)) - 1
    w, h = int(max(xs) - x0) + 3, int(max(ys) - y0) + 3
    mask = Image.new("L", (w + 2, h + 2), 0)
    draw = ImageDraw.Draw(mask)
    for poly in polygons:
        draw.polygon([(a - x0 + 1, b - y0 + 1) for a, b in poly], fill=255)
    data = mask.load()

    def solid(x: int, y: int) -> bool:
        return 0 <= x < w + 2 and 0 <= y < h + 2 and data[x, y] != 0

    def pixel(x: int, y: int) -> Optional[RGBA]:
        if solid(x, y):
            return ramp(0.95 - 0.6 * (y - 1) / h, palette, x - 1, y - 1)
        if solid(x - 1, y) or solid(x + 1, y) or solid(x, y - 1) or solid(x, y + 1):
            return BLACK
        return None

    image = paint((w + 2, h + 2), pixel)
    box = image.getbbox()
    return image.crop(box), (1 - x0 - box[0], 1 - y0 - box[1])


ICONS: Dict[str, Tuple[Tuple[Point, ...], ...]] = {
    "volver": (((-10, 0), (-2, -8), (-2, -3), (9, -3), (9, 7), (4, 7), (4, 2), (-2, 2), (-2, 7)),),
    "flecha_izquierda": (((-5, 0), (3, -6), (3, 6)),),
    "flecha_derecha": (((5, 0), (-3, -6), (-3, 6)),),
    "pausa": (
        ((-16, -18), (-5, -18), (-5, 18), (-16, 18)),
        ((4, -18), (15, -18), (15, 18), (4, 18)),
    ),
    "reproducir": (((-11, -18), (16, 0), (-11, 18)),),
}


def gear(radius: int = 20) -> Tuple[Image.Image, Tuple[int, int]]:
    """Engrane de metal con su botón central."""
    points: List[Point] = []
    for k in range(8):
        a = k * math.pi / 4
        for u, q in ((-0.30, 0.76), (-0.20, 1.08), (0.20, 1.08), (0.30, 0.76)):
            points.append((math.cos(a + u) * radius * q, math.sin(a + u) * radius * q))
    image, anchor = polygons_icon([points], STEEL[2:])
    hub = int(radius * 0.36)
    image.alpha_composite(button(hub), (anchor[0] - hub - 1, anchor[1] - hub))
    return image, anchor


# --- Interruptor, cinta y puntos --------------------------------------------

def switch_track(on: bool) -> Image.Image:
    width, height = SWITCH_SIZE
    cap = height // 2

    def pixel(x: int, y: int) -> Optional[RGBA]:
        u = min(max(x, cap), width - cap - 1)
        d = math.hypot(x - u, y - (height - 1) / 2)
        if d > cap - 0.2:
            return None
        if d > cap - 1.6:
            return INK
        return ramp(0.2 + 0.5 * y / height, GOLD[:4] if on else PLATE, x, y)

    return paint(SWITCH_SIZE, pixel)


def ribbon() -> Image.Image:
    """Tramo de cinta a cuadros que se repite cada RIBBON_PERIOD px."""
    def pixel(x: int, y: int) -> RGBA:
        j = y - RIBBON_HALF
        if abs(j) > 3:
            return (8, 0, 8, 255)
        if (x // 6 + (0 if j < 0 else 1)) % 2:
            return (224, 40, 24, 255) if j < 0 else (168, 16, 16, 255)
        return (40, 8, 16, 255)

    return paint((RIBBON_PERIOD, 2 * RIBBON_HALF + 1), pixel)


def dot(active: bool) -> Image.Image:
    image = Image.new("RGBA", (7, 7), TRANSPARENT)
    draw = ImageDraw.Draw(image)
    draw.ellipse((0, 0, 6, 6), fill=BLACK)
    draw.ellipse((1, 1, 5, 5), fill=(248, 208, 48, 255) if active else (64, 64, 96, 255))
    return image


# --- Letra grande -----------------------------------------------------------

def epx(mask: List[List[bool]]) -> List[List[bool]]:
    """Ampliación x2 con suavizado EPX de una máscara."""
    height, width = len(mask), len(mask[0])

    def at(x: int, y: int) -> bool:
        return 0 <= x < width and 0 <= y < height and mask[y][x]

    out = [[False] * (width * 2) for _ in range(height * 2)]
    for y in range(height):
        for x in range(width):
            p, up, down = at(x, y), at(x, y - 1), at(x, y + 1)
            left, right = at(x - 1, y), at(x + 1, y)
            out[2 * y][2 * x] = left if left == up and left != down and up != right else p
            out[2 * y][2 * x + 1] = up if up == right and up != left and right != down else p
            out[2 * y + 1][2 * x] = down if down == left and down != right and left != up else p
            out[2 * y + 1][2 * x + 1] = right if right == down and right != up and down != left else p
    return out


def big_glyph(mask: List[List[bool]], palette: Sequence[RGB]) -> Image.Image:
    big = epx(mask)
    height, width = len(big), len(big[0])
    ox, oy = GLYPH_ORIGIN

    def fill(x: int, y: int) -> bool:
        return 0 <= x < width and 0 <= y < height and big[y][x]

    def outline(x: int, y: int) -> bool:
        return any(fill(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1))

    def pixel(px: int, py: int) -> Optional[RGBA]:
        x, y = px - ox, py - oy
        if fill(x, y):
            return ramp(GLYPH_GRADIENT[y], palette, x, y)
        if outline(x, y) or outline(x - 1, y - 1):
            return BLACK
        return None

    return paint(GLYPH_CELL, pixel)


def big_font(palette: Sequence[RGB], font_dir: Path = FONT_DIR) -> Tuple[Image.Image, Dict[str, List[int]]]:
    """Atlas en una fila, con los mismos caracteres y orden que la fuente base."""
    meta = json.loads((font_dir / "fuente.json").read_text(encoding="utf-8"))
    with Image.open(font_dir / "atlas.png") as raw:
        alpha = raw.convert("RGBA").getchannel("A").load()
    cell_w, cell_h = GLYPH_CELL
    atlas = Image.new("RGBA", (cell_w * len(meta["orden"]), cell_h), TRANSPARENT)
    glyphs: Dict[str, List[int]] = {}
    for index, char in enumerate(meta["orden"]):
        g = meta["glifos"][char]
        mask = [[alpha[g["x"] + i, g["y"] + j] > 0 for i in range(g["w"])] for j in range(g["h"])]
        atlas.paste(big_glyph(mask, palette), (index * cell_w, 0))
        glyphs[char] = [index * cell_w, 0, cell_w, cell_h]
    return atlas, glyphs


# --- Catálogo y salida ------------------------------------------------------

def build_pieces() -> Tuple[Dict[str, Image.Image], Dict[str, Any]]:
    images: Dict[str, Image.Image] = {}
    entries: List[Dict[str, Any]] = []

    def add(name: str, image: Image.Image, anchor: Sequence[int], margins: Sequence[int] = (0, 0, 0, 0)) -> None:
        images[name] = image
        entries.append({
            "nombre": name, "archivo": f"{name}.png", "ancho": image.width, "alto": image.height,
            "ancla": list(anchor), "margenes": list(margins),
        })

    for r in MEDAL_RADII:
        for selected, suffix in ((False, "normal"), (True, "elegido")):
            add(f"medallon_aro_{r}_{suffix}", medal_ring(r, selected), (r + 1, r), (1, 0, 1, 4))
        add(f"medallon_sombra_{r}", medal_shade(r), (r, r))
        half = r + 1 + HALO_WIDTH
        add(f"medallon_halo_{r}", medal_halo(r), (half, half), (half - r,) * 4)
    for r in MEDAL_FILL_RADII:
        add(f"medallon_fondo_{r}", medal_fill(r), (r, r))

    left, top, right, bottom = PLATE_MARGINS
    for h in PLATE_HEIGHTS:
        for state in PLATE_STATES:
            parts = plate_parts(h, state)
            add(f"placa_{h}_{state}_izq", parts["izq"], (left, top), (left, top, 0, bottom))
            add(f"placa_{h}_{state}_centro", parts["centro"], (0, top), (0, top, 0, bottom))
            add(f"placa_{h}_{state}_der", parts["der"], (0, top), (0, top, right, bottom))
        add(f"placa_reflejo_{h}", plate_glint(h), (0, 0))

    for r in BUTTON_RADII:
        add(f"boton_{r}_normal", button(r), (r + 1, r), (1, 0, 1, 3))
        add(f"boton_{r}_pulsado", button(r, True), (r + 1, r), (1, 0, 1, 3))

    for name, polygons in ICONS.items():
        image, anchor = polygons_icon(polygons)
        add(f"icono_{name}", image, anchor)
    image, anchor = gear()
    add("icono_engrane", image, anchor)

    add("interruptor_apagado", switch_track(False), (0, 0))
    add("interruptor_encendido", switch_track(True), (0, 0))
    add("cinta", ribbon(), (0, RIBBON_HALF))
    add("punto", dot(False), (3, 3))
    add("punto_activo", dot(True), (3, 3))

    glyphs: Dict[str, List[int]] = {}
    for name, palette in (("letras_oro", GOLD), ("letras_plata", SILVER)):
        atlas, glyphs = big_font(palette)
        add(name, atlas, GLYPH_ORIGIN)

    meta = {
        "schema_version": 1,
        "piezas": entries,
        "letra_grande": {
            "atlases": ["letras_oro", "letras_plata"],
            "avance": BIG_ADVANCE,
            "espacio": BIG_SPACE,
            "ancla": list(GLYPH_ORIGIN),
            "glifos": glyphs,
        },
        "placa": {"izq": PLATE_LEFT, "centro": PLATE_CENTER, "der": PLATE_RIGHT},
        "cinta": {"periodo": RIBBON_PERIOD},
    }
    return images, meta


def assemble_plate(images: Dict[str, Image.Image], width: int, height: int, state: str) -> Image.Image:
    """Monta una placa con sus tres trozos (referencia para quien los dibuje)."""
    spare = width - PLATE_LEFT - PLATE_RIGHT
    if spare < 0 or spare % PLATE_CENTER:
        raise ValueError(f"Ancho de placa no válido: {width}")
    left, top, right, bottom = PLATE_MARGINS
    out = Image.new("RGBA", (width + left + right, height + top + bottom), TRANSPARENT)
    base = f"placa_{height}_{state}_"
    out.paste(images[base + "izq"], (0, 0))
    x = left + PLATE_LEFT
    for _ in range(spare // PLATE_CENTER):
        out.paste(images[base + "centro"], (x, 0))
        x += PLATE_CENTER
    out.paste(images[base + "der"], (x, 0))
    return out


def build_contact_sheet(images: Dict[str, Image.Image], scale: int = 3) -> Image.Image:
    """Hoja ampliada con todas las piezas y placas montadas, sobre azul noche."""
    shown = [image for name, image in images.items() if not name.startswith("placa_")]
    shown += [assemble_plate(images, 104, h, state) for h in PLATE_HEIGHTS for state in PLATE_STATES]
    for h in (34,):
        plated = assemble_plate(images, 288, h, "elegida")
        plated.alpha_composite(images[f"placa_reflejo_{h}"], (PLATE_MARGINS[0] + 178, PLATE_MARGINS[1]))
        shown.append(plated)
    width, pad = 700, 4
    x = y = pad
    row = 0
    places = []
    for image in shown:
        if x + image.width + pad > width:
            x, y, row = pad, y + row + pad, 0
        places.append((image, (x, y)))
        x += image.width + pad
        row = max(row, image.height)
    sheet = Image.new("RGBA", (width, y + row + pad), (8, 8, 24, 255))
    for image, position in places:
        sheet.alpha_composite(image, position)
    return sheet.resize((sheet.width * scale, sheet.height * scale), Image.Resampling.NEAREST)


def generate_all(out_dir: Path, hoja_path: Optional[Path] = None) -> int:
    """Escribe todas las piezas y piezas.json; devuelve cuántos PNG generó."""
    images, meta = build_pieces()
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, image in images.items():
        image.save(out_dir / f"{name}.png", format="PNG", optimize=False, compress_level=9)
    text = json.dumps(meta, indent=1, ensure_ascii=False) + "\n"
    (out_dir / "piezas.json").write_bytes(text.encode("utf-8"))
    if hoja_path is not None:
        hoja_path.parent.mkdir(parents=True, exist_ok=True)
        build_contact_sheet(images).save(hoja_path, format="PNG")
    return len(images)


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Genera las piezas de los menús táctiles (A205).")
    parser.add_argument("out_dir", type=Path, help="Directorio de salida de los PNG y piezas.json.")
    parser.add_argument("--hoja", type=Path, default=None, help="Ruta opcional para la hoja de revisión.")
    args = parser.parse_args(argv)
    print(f"{generate_all(args.out_dir, hoja_path=args.hoja)} piezas")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
