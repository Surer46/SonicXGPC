"""Deterministic exporter for the retouched "SONIC XG+ CLASSIC" logo assets.

Reads the original logo sprites (handles 3350, 568, 2223) directly from the
read-only Clickteam Fusion 2.5 .mfa file via tools/fusion/mfa_reader.py,
applies pixel-art polish and adds the "+" glyph in the exact style and palette
of the original "XG" lettering, and writes:

  - <out_dir>/logo_full.png   (from handle 3350, 171x96)
  - <out_dir>/logo_xg.png     (from handle 568,  171x70)
  - <out_dir>/logo_parts.png  (from handle 2223, 376x172)
  - <out_dir>/logo.json       (metadata, offsets, polish/plus pixel counts)

Optionally generates visual review sheets (4x before/after, 4x polish/plus
highlights, and 1x+3x Title Screen composite) when --review-dir is supplied.

Usage (from worktree root):
    python -I tools/fusion/export_logo.py "<path-to-mfa>" port/assets/ui/logo
    python -I tools/fusion/export_logo.py "<path-to-mfa>" port/assets/ui/logo --review-dir "C:\\ProyectosNE\\SXGPC\\decompiled\\logo"
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import mfa_reader  # noqa: E402

RGBA = tuple[int, int, int, int]

# Source handles in Frame 1 ('Title Screen'), object 30 ('Active') and 21 ('Active object 21')
HANDLE_FULL = 3350
HANDLE_XG = 568
HANDLE_PARTS = 2223
HANDLE_EMBLEM = 4307
TITLE_FRAME_INDEX = 1

# Horizontal margin added around the original logo content. SONIC, XG and
# CLASSIC keep their relative positions and the canvas widens by the margin on
# both sides (base 151 px + 2 * LOGO_MARGIN_X = 171 px).
LOGO_MARGIN_X = 10

# In handle 2223 only the old SONIC XG sits above y=80; CLASSIC starts at y>=80.
PARTS_OLD_LOGO_CLEAR_HEIGHT = 80

# Palette for the "+" glyph masks: every color exists in the original {3350, 568, 2223}.
PLUS_PALETTE: dict[str, RGBA] = {
    "R": (200, 0, 0, 255),      # #C80000 main red fill (XG)
    "P": (248, 120, 120, 255),  # #F87878 pink top/inner bevel (XG)
    "L": (248, 184, 184, 255),  # #F8B8B8 light pink top bevel transition (XG)
    "W": (248, 248, 248, 255),  # #F8F8F8 white bevel & top-lip specular glint (XG)
    "H": (248, 248, 0, 255),    # #F8F800 bright yellow top-lip glint (XG)
    "G": (248, 216, 0, 255),    # #F8D800 bright gold mid border (XG y=56..65)
    "Y": (248, 208, 0, 255),    # #F8D000 gold top arm lip / bright extrusion (XG y=55)
    "g": (248, 192, 16, 255),   # #F8C010 warm gold border (XG y=53, 66)
    "o": (248, 176, 16, 255),   # #F8B010 warm orange-gold border (XG y=52, 67)
    "O": (248, 168, 16, 255),   # #F8A810 orange border (XG y=51)
    "a": (232, 152, 16, 255),   # #E89810 upper orange border (XG y=50)
    "b": (224, 144, 8, 255),    # #E09008 upper dark orange border (XG y=49)
    "d": (216, 136, 8, 255),    # #D88808 top bevel orange border (XG y=48)
    "B": (192, 112, 0, 255),    # #C07000 dark gold bottom border (XG y=69)
    # Upward 3D metallic bronze/maroon extrusion strip colors (XG y=44..46)
    "1": (216, 176, 8, 255),    # #D8B008
    "2": (192, 144, 16, 255),   # #C09010
    "3": (176, 112, 24, 255),   # #B07018
    "4": (152, 88, 32, 255),    # #985820
    "5": (136, 56, 40, 255),    # #883828
    "6": (112, 24, 48, 255),    # #701830
    "7": (80, 0, 0, 255),       # #500000
}

# Origin (top-left pixel) of the 27x22 "+" glyph masks in the original (unshifted)
# SONIC XG coordinate space.
# Foreground (without 5-px upward 3D extrusion) spans y=50..66 (height 17 px = 73.9% of G's 23 px;
# red face spans y=52..65, height 14 px = 70.0% of G's 20 px face; centered at y=58.0 / 58.5).
# With XG in its original position and PLUS_ORIGIN = (134, 45), XG+ keeps >= 1 px
# transparent separation from G on every row. On the shifted canvas the glyph is
# painted at PLUS_CANVAS_ORIGIN, ending at the last column (width - 1).
PLUS_ORIGIN = (134, 45)
PLUS_CANVAS_ORIGIN = (PLUS_ORIGIN[0] + LOGO_MARGIN_X, PLUS_ORIGIN[1])

# Upward 5-px 3D metallic extrusion layer for "+" (drawn behind XG and SONIC).
PLUS_EXTRUSION_MASK: tuple[str, ...] = (
    "..........77654321YY1234...",  # y=45
    "..........77654321YY1234...",  # y=46
    "..........77654321YY1234...",  # y=47
    "..........77654321YY1234...",  # y=48
    "..YY12345677654321YY1234567",  # y=49
    "..YY123456..............567",  # y=50
    "..YY123456.............4567",  # y=51
    "..YY123456.............4567",  # y=52
    "..YY123456.............4567",  # y=53
    "...........................",  # y=54
    "...........................",  # y=55
    "...........................",  # y=56
    "...........................",  # y=57
    "...........................",  # y=58
    "...........................",  # y=59
    "...........................",  # y=60
    "...........................",  # y=61
    "...........................",  # y=62
    "...........................",  # y=63
    "...........................",  # y=64
    "...........................",  # y=65
    "...........................",  # y=66
)

# Foreground (gold/orange border + red/pink/white beveled face) layer for "+".
PLUS_FOREGROUND_MASK: tuple[str, ...] = (
    "...........................",  # y=45
    "...........................",  # y=46
    "...........................",  # y=47
    "...........................",  # y=48
    "...........................",  # y=49
    "..........HHWWHGGGGGGGHW...",  # y=50
    "..........ddddddddddddd....",  # y=51
    "..........bbbWWLLPPPbbb....",  # y=52
    "..........aaaWPPPPPPaaa....",  # y=53
    "..HYYYYYYOOOWPRRRRROOOYYYYH",  # y=54
    "..OOOOOOOgggWPRRRRRgggOOOOO",  # y=55
    "..GGGWWLLPPPRRRRRRRWWPPPGGG",  # y=56
    "..GGGWPPPPPPRRRRRRRWPPPPGGG",  # y=57
    ".GGGWRRRRRRRRRRRRRRRRRRGGG.",  # y=58
    ".GGGWRRRRRRRRRRRRRRRRRRGGG.",  # y=59
    "GGGWRRRRRRRRRRRRRRRRRRGGG..",  # y=60
    "GGGWRRRRRRRRRRRRRRRRRRGGG..",  # y=61
    "BBBBBGGGWRRRRRRGGGBBBBBBB..",  # y=62
    ".....GGGWRRRRRRGGG.........",  # y=63
    "....gggWRRRRRRggg..........",  # y=64
    "....oooWRRRRRRooo..........",  # y=65
    "....BBBBBBBBBBBBB..........",  # y=66
)

# Polish edits stored explicitly as data:
#   (x, y, before_hex_or_None, after_hex_or_None, letter, reason)
# Coordinates are in the original image's coordinate space; POLISH_SONIC,
# POLISH_XG_ORIG and POLISH_CLASSIC_3350 are applied with dx = LOGO_MARGIN_X,
# while POLISH_CLASSIC_2223 stays unshifted in logo_parts.png.
PolishEdit = tuple[int, int, str | None, str | None, str, str]

POLISH_SONIC: tuple[PolishEdit, ...] = (
    (
        33, 13, "#F0A010", "#E89810", "O (SONIC)",
        "Unico pixel con color #F0A010 fuera de patron en las tres imagenes; se iguala al borde naranja #E89810 de su fila.",
    ),
)

POLISH_XG_ORIG: tuple[PolishEdit, ...] = (
    (
        70, 61, "#F8F8F8", "#F8D800", "X (XG)",
        "Pixel blanco suelto en el borde de la muesca interior derecha de la X; se integra al borde dorado #F8D800.",
    ),
)

POLISH_CLASSIC_3350: tuple[PolishEdit, ...] = (
    # 9 artefactos #F8FCF8 (restos del recorte sobre fondo blanco)
    (
        83, 71, "#F8FCF8", "#D8B008", "S1-S2 (CLASSIC)",
        "Resto blanco #F8FCF8 en la extrusion entre las dos S; se restaura la columna dorada #D8B008.",
    ),
    (
        83, 72, "#F8FCF8", "#D8B008", "S1-S2 (CLASSIC)",
        "Resto blanco #F8FCF8 en la extrusion entre las dos S; continuacion de la columna #D8B008.",
    ),
    (
        70, 88, "#F8FCF8", "#F8D800", "A-S1 (CLASSIC)",
        "Trazo blanco #F8FCF8 suelto dentro del borde dorado solido entre A y S1.",
    ),
    (
        70, 89, "#F8FCF8", "#F8D800", "A-S1 (CLASSIC)",
        "Continuacion del trazo blanco #F8FCF8 suelto dentro del borde dorado entre A y S1.",
    ),
    (
        70, 90, "#F8FCF8", "#F8D800", "A-S1 (CLASSIC)",
        "Continuacion del trazo blanco #F8FCF8 suelto dentro del borde dorado entre A y S1.",
    ),
    (
        98, 73, "#F8FCF8", "#D8B008", "S2-I (CLASSIC)",
        "Resto blanco #F8FCF8 en la extrusion entre S2 e I; se iguala a #D8B008.",
    ),
    (
        98, 75, "#F8FCF8", "#D88808", "I (CLASSIC)",
        "Resto blanco #F8FCF8 en la fila de borde superior naranja #D88808 de la I.",
    ),
    (
        97, 76, "#F8FCF8", "#E89010", "S2-I (CLASSIC)",
        "Resto blanco #F8FCF8 en la fila de borde naranja #E89010 entre S2 e I.",
    ),
    (
        97, 77, "#F8FCF8", "#F8A810", "S2-I (CLASSIC)",
        "Resto blanco #F8FCF8 en la fila de borde naranja #F8A810 entre S2 e I.",
    ),
    # 6 huecos de borde / muesca en curva
    (
        26, 78, None, "#F8A818", "C1 (CLASSIC)",
        "Hueco de 1 px en el borde exterior curvo izquierdo de C1; se rellena con #F8A818 de esa fila.",
    ),
    (
        44, 95, None, "#C07000", "L (CLASSIC)",
        "Hueco de 1 px en el borde inferior #C07000 bajo el bisel izquierdo de la L.",
    ),
    (
        95, 92, None, "#F8D008", "I (CLASSIC)",
        "Falta el borde dorado izquierdo junto al bisel blanco inferior de la I (fila y=92).",
    ),
    (
        95, 93, None, "#F8B010", "I (CLASSIC)",
        "Continuacion del borde izquierdo faltante en la base de la I (fila y=93).",
    ),
    (
        95, 94, None, "#F8A018", "I (CLASSIC)",
        "Continuacion del borde izquierdo faltante en la base de la I (fila y=94).",
    ),
    (
        95, 95, None, "#C07000", "I (CLASSIC)",
        "Cierre inferior #C07000 del borde izquierdo restaurado en la base de la I.",
    ),
    # 5 colores de borde fuera de patron de fila / asimetria S1 vs S2
    (
        64, 94, "#C09010", "#F8A018", "A (CLASSIC)",
        "Pixel oscuro #C09010 aislado en la fila de borde inferior naranja #F8A018.",
    ),
    (
        94, 82, "#D8B008", "#F8D800", "S2 (CLASSIC)",
        "Mancha oscura #D8B008 en la muesca amarilla #F8D800 de S2 (asimetria frente a S1).",
    ),
    (
        95, 82, "#D8B008", "#F8D800", "S2 (CLASSIC)",
        "Continuacion de la mancha oscura #D8B008 en la muesca amarilla de S2 (asimetria frente a S1).",
    ),
    (
        96, 77, "#D8B008", "#F8A818", "S2 (CLASSIC)",
        "Color oscuro #D8B008 fuera de patron en el borde derecho de S2 (fila #F8A818).",
    ),
    (
        96, 78, "#D8B008", "#F8B010", "S2 (CLASSIC)",
        "Color oscuro #D8B008 fuera de patron en el borde derecho de S2 (fila #F8B010).",
    ),
    # 2 pixeles de simetria superior entre C1 y C2
    (
        36, 75, "#20B000", "#20C800", "C1 (CLASSIC)",
        "Brillo verde claro superior #20C800 incompleto en C1 comparado con C2 (x=113..116).",
    ),
    (
        37, 75, "#20B000", "#20C800", "C1 (CLASSIC)",
        "Continuacion del brillo verde claro superior #20C800 en C1 para igualar a C2.",
    ),
)

POLISH_CLASSIC_2223: tuple[PolishEdit, ...] = (
    (
        127, 88, "#701830", None, "L (CLASSIC 2223)",
        "Pixel suelto #701830 sobresaliendo fuera de la esquina superior izquierda de la extrusion de L.",
    ),
    (
        127, 92, "#F8FCF8", "#701830", "C1-L (CLASSIC 2223)",
        "Resto blanco #F8FCF8 dentro de la extrusion oscura entre C1 y L.",
    ),
    (
        210, 91, "#F8FCF8", "#D8B008", "S1-S2 (CLASSIC 2223)",
        "Resto blanco #F8FCF8 en la extrusion dorada entre las dos S.",
    ),
    (
        210, 92, "#F8FCF8", "#D8B008", "S1-S2 (CLASSIC 2223)",
        "Continuacion del resto blanco #F8FCF8 en la extrusion entre las dos S.",
    ),
    (
        210, 93, "#F8FCF8", "#D8B008", "S1-S2 (CLASSIC 2223)",
        "Continuacion del resto blanco #F8FCF8 en la extrusion entre las dos S.",
    ),
    (
        240, 91, "#F8FCF8", "#D8B008", "S2-I (CLASSIC 2223)",
        "Resto blanco #F8FCF8 en la extrusion entre S2 e I.",
    ),
    (
        239, 94, "#F8FCF8", "#F8D000", "S2-I (CLASSIC 2223)",
        "Resto blanco #F8FCF8 bajo la columna dorada #F8D000 entre S2 e I.",
    ),
    (
        239, 97, "#F8FCF8", "#D88808", "S2-I (CLASSIC 2223)",
        "Resto blanco #F8FCF8 en la fila de borde naranja #D88808 entre S2 e I.",
    ),
    (
        211, 118, "#F8FCF8", "#F8D800", "S2 (CLASSIC 2223)",
        "Pixel blanco #F8FCF8 aislado rodeado completamente por el borde dorado #F8D800 de S2.",
    ),
)

SONIC_BORDER_RGB: frozenset[tuple[int, int, int]] = frozenset(
    {
        (0, 0, 200), (120, 120, 248), (192, 192, 224), (248, 248, 248),
        (248, 216, 0), (248, 208, 0), (248, 208, 8), (248, 200, 8),
        (248, 192, 8), (248, 192, 16), (248, 184, 16), (248, 176, 16),
        (248, 168, 16), (248, 168, 24), (248, 160, 24), (248, 160, 16),
        (232, 152, 16), (232, 144, 16), (224, 144, 8), (216, 136, 8),
        (216, 128, 8), (208, 128, 0), (200, 120, 0), (192, 112, 0),
        (248, 248, 0),
    }
)


def hex_to_rgba(color_hex: str | None) -> RGBA:
    if color_hex is None:
        return (0, 0, 0, 0)
    s = color_hex.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


def rgba_to_hex(rgba: RGBA) -> str | None:
    if rgba[3] == 0:
        return None
    return f"#{rgba[0]:02X}{rgba[1]:02X}{rgba[2]:02X}"


def decode_mask(
    mask: tuple[str, ...], origin: tuple[int, int]
) -> dict[tuple[int, int], RGBA]:
    ox, oy = origin
    out: dict[tuple[int, int], RGBA] = {}
    for dy, row in enumerate(mask):
        for dx, ch in enumerate(row):
            if ch != ".":
                out[(ox + dx, oy + dy)] = PLUS_PALETTE[ch]
    return out


def build_sonic_mask(im568: Image.Image) -> set[tuple[int, int]]:
    """Return exact pixel coordinates belonging to the 'SONIC' word (y=0..43)."""
    w, _ = im568.size
    sonic: set[tuple[int, int]] = set()
    for y in range(0, 37):
        for x in range(w):
            if im568.getpixel((x, y))[3] > 0:
                sonic.add((x, y))
    for x in range(w):
        if (x, 36) not in sonic:
            continue
        for y in range(37, 44):
            p = im568.getpixel((x, y))
            if p[3] == 0:
                break
            c = p[:3]
            if c == (192, 112, 0):
                sonic.add((x, y))
                if y + 1 <= 43 and im568.getpixel((x, y + 1))[:3] == (192, 112, 0):
                    sonic.add((x, y + 1))
                break
            if c in SONIC_BORDER_RGB:
                sonic.add((x, y))
            else:
                break
    return sonic


def apply_polish_edits(
    img: Image.Image,
    edits: tuple[PolishEdit, ...],
    dx: int = 0,
) -> list[dict[str, Any]]:
    """Apply explicit polish edits, verifying expected original colors."""
    applied: list[dict[str, Any]] = []
    for ox, oy, expected_before, after_hex, letter, reason in edits:
        tx = ox + dx
        ty = oy
        current = img.getpixel((tx, ty))
        actual_before = rgba_to_hex(current)
        if actual_before != expected_before:
            raise ValueError(
                f"Polish precondition failed at ({tx},{ty}) [orig ({ox},{oy})]: "
                f"expected {expected_before}, found {actual_before}"
            )
        img.putpixel((tx, ty), hex_to_rgba(after_hex))
        applied.append(
            {
                "x": tx,
                "y": ty,
                "letter": letter,
                "before": expected_before,
                "after": after_hex,
                "reason": reason,
            }
        )
    return applied


def build_sonic_xg_plus(
    orig_568: Image.Image,
) -> tuple[Image.Image, list[dict[str, Any]], set[tuple[int, int]]]:
    """Build the 171x70 'SONIC XG+' image from handle 568.

    The original content is shifted right by LOGO_MARGIN_X and the canvas is
    widened by LOGO_MARGIN_X on both sides.

    Returns (result_image, applied_polish_edits, plus_painted_coords).
    """
    w, h = orig_568.size
    out_w = w + 2 * LOGO_MARGIN_X
    sonic_mask = build_sonic_mask(orig_568)
    plus_ext = decode_mask(PLUS_EXTRUSION_MASK, PLUS_CANVAS_ORIGIN)
    plus_fg = decode_mask(PLUS_FOREGROUND_MASK, PLUS_CANVAS_ORIGIN)

    out = Image.new("RGBA", (out_w, h), (0, 0, 0, 0))
    plus_coords: set[tuple[int, int]] = set()

    # 1. Shifted XG upward 3D extrusion (y=42..46, from pure extrusion row y=44)
    for x in range(w):
        nx = x + LOGO_MARGIN_X
        if 0 <= nx < out_w:
            c_ext = orig_568.getpixel((x, 44))
            if c_ext[3] > 0:
                for y in range(42, 47):
                    out.putpixel((nx, y), c_ext)

    # 2. Shifted original XG main lettering (y=47..69) verbatim
    for x in range(w):
        nx = x + LOGO_MARGIN_X
        if 0 <= nx < out_w:
            for y in range(47, h):
                p = orig_568.getpixel((x, y))
                if p[3] > 0:
                    out.putpixel((nx, y), p)

    # 3. Shifted original SONIC word on top (pixel-accurate)
    for x, y in sonic_mask:
        nx = x + LOGO_MARGIN_X
        if 0 <= nx < out_w:
            out.putpixel((nx, y), orig_568.getpixel((x, y)))

    # 4. '+' foreground (border + beveled red face); only paint transparent canvas pixels
    # so the "+" can never overwrite any opaque pixel of XG or SONIC.
    for (px, py), col in plus_fg.items():
        if 0 <= px < out_w and 0 <= py < h and out.getpixel((px, py))[3] == 0:
            out.putpixel((px, py), col)
            plus_coords.add((px, py))

    # 5. '+' upward 3D extrusion (only where canvas is still transparent, behind XG/SONIC/foreground)
    for (px, py), col in plus_ext.items():
        if 0 <= px < out_w and 0 <= py < h and out.getpixel((px, py))[3] == 0:
            out.putpixel((px, py), col)
            plus_coords.add((px, py))

    # 6. Apply explicit polish edits for SONIC and XG
    applied_polish: list[dict[str, Any]] = []
    applied_polish.extend(apply_polish_edits(out, POLISH_SONIC, dx=LOGO_MARGIN_X))
    applied_polish.extend(apply_polish_edits(out, POLISH_XG_ORIG, dx=LOGO_MARGIN_X))

    return out, applied_polish, plus_coords


def count_opaque(img: Image.Image) -> int:
    return sum(1 for px in img.get_flattened_data() if px[3] > 0)


def save_deterministic_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, format="PNG", compress_level=9, optimize=False)


def render_before_after_4x(orig: Image.Image, retouched: Image.Image, out_path: Path) -> None:
    scale = 4
    gap = 16
    pad = 12
    ow, oh = orig.width * scale, orig.height * scale
    rw, rh = retouched.width * scale, retouched.height * scale
    canvas = Image.new("RGBA", (pad * 2 + ow + gap + rw, pad * 2 + max(oh, rh)), (128, 128, 128, 255))
    canvas.alpha_composite(orig.resize((ow, oh), Image.Resampling.NEAREST), (pad, pad))
    canvas.alpha_composite(retouched.resize((rw, rh), Image.Resampling.NEAREST), (pad + ow + gap, pad))
    save_deterministic_png(canvas, out_path)


def render_polish_overlay_4x(
    retouched: Image.Image,
    polish_coords: set[tuple[int, int]],
    plus_coords: set[tuple[int, int]],
    out_path: Path,
) -> None:
    scale = 4
    w, h = retouched.width * scale, retouched.height * scale
    canvas = Image.new("RGBA", (w, h), (128, 128, 128, 255))
    canvas.alpha_composite(retouched.resize((w, h), Image.Resampling.NEAREST))
    draw = ImageDraw.Draw(canvas)
    # Mark "+" pixels with 1-px cyan outline
    for x, y in sorted(plus_coords):
        x0, y0 = x * scale, y * scale
        draw.rectangle([x0, y0, x0 + scale - 1, y0 + scale - 1], outline=(0, 255, 255, 255))
    # Mark polished pixels with 1-px magenta outline (drawn after cyan so magenta always shows)
    for x, y in sorted(polish_coords):
        x0, y0 = x * scale, y * scale
        draw.rectangle([x0, y0, x0 + scale - 1, y0 + scale - 1], outline=(255, 0, 255, 255))
    save_deterministic_png(canvas, out_path)


def render_solape_10x(orig_568: Image.Image, logo_xg: Image.Image, out_path: Path) -> None:
    """Render 10x zoom around the G-'+' boundary comparing shifted original XG vs new logo_xg."""
    scale = 10
    gap = 10
    x0 = PLUS_CANVAS_ORIGIN[0] - 24
    y0, y1 = 40, 70
    w, h = logo_xg.size

    shifted_orig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(orig_568.width):
            nx = x + LOGO_MARGIN_X
            if 0 <= nx < w:
                p = orig_568.getpixel((x, y))
                if p[3] > 0:
                    shifted_orig.putpixel((nx, y), p)

    crop_orig = shifted_orig.crop((x0, y0, w, y1))
    crop_new = logo_xg.crop((x0, y0, w, y1))
    cw, ch = crop_new.width * scale, crop_new.height * scale
    canvas = Image.new("RGBA", (cw * 2 + gap, ch), (40, 40, 60, 255))
    canvas.alpha_composite(crop_orig.resize((cw, ch), Image.Resampling.NEAREST), (0, 0))
    canvas.alpha_composite(crop_new.resize((cw, ch), Image.Resampling.NEAREST), (cw + gap, 0))
    save_deterministic_png(canvas, out_path)


def render_title_composite(
    mfa: mfa_reader.MFAReader,
    logo_full: Image.Image,
    logo_hotspot: list[int],
    review_dir: Path,
) -> dict[str, Any]:
    """Composite Frame 1 Title Screen background + emblem 4307 + logo_full at 1x and 3x."""
    frame = mfa.read_frame(TITLE_FRAME_INDEX)
    w, h = frame.width, frame.height
    bg_rgb = frame.background_color
    canvas = Image.new("RGBA", (w, h), (bg_rgb[0], bg_rgb[1], bg_rgb[2], 255))

    # Draw Layer 0 scenery (excluding LevelCard_Fade 3 handle 29 which is a transition fade)
    bg_cache: dict[int, tuple[Image.Image, mfa_reader.ImageEntry]] = {}
    for inst in frame.instances:
        if inst.layer != 0 or inst.handle == 29:
            continue
        obj = frame.objects.get(inst.handle)
        if obj is None or not obj.images:
            continue
        ih = obj.images[0]
        if ih not in bg_cache:
            bg_cache[ih] = (mfa.decode_image(ih).convert("RGBA"), mfa.get_image_info(ih))
        spr, info = bg_cache[ih]
        dx = inst.x - info.hotspot_x
        dy = inst.y - info.hotspot_y
        canvas.alpha_composite(spr, (dx, dy))

    # Runtime 16:9 positions from Frame 1 Event #41 (GlobalVal AD == 0 for 427x224 window;
    # same relative offset as 4:3 base instances +53 px in X).
    emblem_pos = (69, -7)
    logo_pos = (213, 149)

    emblem_img = mfa.decode_image(HANDLE_EMBLEM).convert("RGBA")
    emblem_info = mfa.get_image_info(HANDLE_EMBLEM)
    emblem_tl = (emblem_pos[0] - emblem_info.hotspot_x, emblem_pos[1] - emblem_info.hotspot_y)
    logo_tl = (logo_pos[0] - logo_hotspot[0], logo_pos[1] - logo_hotspot[1])

    canvas.alpha_composite(emblem_img, emblem_tl)
    canvas.alpha_composite(logo_full, logo_tl)

    # Save 1x and 3x standalone + combined titulo_compuesto.png (1x on top, 3x below)
    comp_3x = canvas.resize((w * 3, h * 3), Image.Resampling.NEAREST)
    pad = 12
    combined = Image.new(
        "RGBA",
        (w * 3 + pad * 2, h + h * 3 + pad * 3),
        (128, 128, 128, 255),
    )
    combined.alpha_composite(canvas, (pad + (w * 3 - w) // 2, pad))
    combined.alpha_composite(comp_3x, (pad, pad * 2 + h))

    save_deterministic_png(combined, review_dir / "titulo_compuesto.png")
    save_deterministic_png(canvas, review_dir / "titulo_compuesto_1x.png")
    save_deterministic_png(comp_3x, review_dir / "titulo_compuesto_3x.png")

    return {
        "frame_index": TITLE_FRAME_INDEX,
        "frame_size": [w, h],
        "emblem_handle": HANDLE_EMBLEM,
        "emblem_instance_pos_16x9": list(emblem_pos),
        "emblem_hotspot": [emblem_info.hotspot_x, emblem_info.hotspot_y],
        "emblem_top_left": list(emblem_tl),
        "logo_instance_pos_16x9": list(logo_pos),
        "logo_hotspot": list(logo_hotspot),
        "logo_top_left": list(logo_tl),
    }


def export_logo_assets(
    mfa_path: Path,
    out_dir: Path,
    review_dir: Path | None = None,
) -> dict[str, Any]:
    """Export retouched logo PNGs and logo.json deterministically."""
    with mfa_reader.MFAReader(mfa_path) as mfa:
        orig_full = mfa.decode_image(HANDLE_FULL).convert("RGBA")
        orig_xg = mfa.decode_image(HANDLE_XG).convert("RGBA")
        orig_parts = mfa.decode_image(HANDLE_PARTS).convert("RGBA")

        info_full = mfa.get_image_info(HANDLE_FULL)
        info_xg = mfa.get_image_info(HANDLE_XG)
        info_parts = mfa.get_image_info(HANDLE_PARTS)

        # Build shared 171x70 "SONIC XG+"
        logo_xg, polish_xg, plus_coords = build_sonic_xg_plus(orig_xg)

        # Build 171x96 "SONIC XG+ CLASSIC" (logo_full.png): old SONIC XG is
        # discarded, CLASSIC keeps its rows shifted by LOGO_MARGIN_X.
        classic_top = orig_xg.height
        logo_full = Image.new("RGBA", (logo_xg.width, orig_full.height), (0, 0, 0, 0))
        logo_full.paste(
            orig_full.crop((0, classic_top, orig_full.width, orig_full.height)),
            (LOGO_MARGIN_X, classic_top),
        )
        logo_full.paste(logo_xg, (0, 0))
        polish_full = list(polish_xg)
        polish_full.extend(apply_polish_edits(logo_full, POLISH_CLASSIC_3350, dx=LOGO_MARGIN_X))

        # Build 376x172 parts sheet (logo_parts.png): clear old SONIC XG above
        # CLASSIC, leave CLASSIC unshifted and paste the new logo at (0, 0).
        logo_parts = orig_parts.copy()
        logo_parts.paste(
            Image.new("RGBA", (logo_parts.width, PARTS_OLD_LOGO_CLEAR_HEIGHT), (0, 0, 0, 0)),
            (0, 0),
        )
        logo_parts.paste(logo_xg, (0, 0))
        polish_parts = list(polish_xg)
        polish_parts.extend(apply_polish_edits(logo_parts, POLISH_CLASSIC_2223, dx=0))

        # Save outputs deterministically
        out_dir.mkdir(parents=True, exist_ok=True)
        save_deterministic_png(logo_full, out_dir / "logo_full.png")
        save_deterministic_png(logo_xg, out_dir / "logo_xg.png")
        save_deterministic_png(logo_parts, out_dir / "logo_parts.png")

        def build_entry(
            filename: str,
            info: mfa_reader.ImageEntry,
            orig_img: Image.Image,
            final_img: Image.Image,
            polish_list: list[dict[str, Any]],
            classic_offset: list[int] | None,
        ) -> dict[str, Any]:
            opaque_orig = count_opaque(orig_img)
            opaque_final = count_opaque(final_img)
            polish_count = len(polish_list)
            return {
                "file": filename,
                "source_handle": info.handle,
                "original_width": info.width,
                "original_height": info.height,
                "width": final_img.width,
                "height": final_img.height,
                "original_hotspot": [info.hotspot_x, info.hotspot_y],
                "hotspot": [info.hotspot_x + LOGO_MARGIN_X, info.hotspot_y],
                "hotspot_delta": [LOGO_MARGIN_X, 0],
                "original_action_point": [info.action_x, info.action_y],
                "action_point": [info.action_x + LOGO_MARGIN_X, info.action_y],
                "action_point_delta": [LOGO_MARGIN_X, 0],
                "sonic_offset": [LOGO_MARGIN_X, 0],
                "xg_offset": [LOGO_MARGIN_X, 0],
                "classic_offset": classic_offset,
                "opaque_pixels_original": opaque_orig,
                "opaque_pixels_final": opaque_final,
                "polish_pixels_changed": polish_count,
                "polish_percent": round(100.0 * polish_count / opaque_orig, 4),
                "plus_pixels_changed": len(plus_coords),
                "polish_edits": polish_list,
            }

        metadata: dict[str, Any] = {
            "schema_version": 1,
            "source_frame_index": TITLE_FRAME_INDEX,
            "source_object_handle": 30,
            "plus_glyph": {
                "origin": list(PLUS_CANVAS_ORIGIN),
                "mask_width": len(PLUS_FOREGROUND_MASK[0]),
                "mask_height": len(PLUS_FOREGROUND_MASK),
                "foreground_y_range": [50, 66],
                "face_y_range": [52, 65],
                "height_without_extrusion": 17,
                "face_height": 14,
                "extrusion_direction": [0, -5],
                "pixel_count": len(plus_coords),
            },
            "images": {
                "logo_full": build_entry(
                    "logo_full.png",
                    info_full,
                    orig_full,
                    logo_full,
                    polish_full,
                    [LOGO_MARGIN_X, 0],
                ),
                "logo_xg": build_entry(
                    "logo_xg.png", info_xg, orig_xg, logo_xg, polish_xg, None
                ),
                "logo_parts": build_entry(
                    "logo_parts.png", info_parts, orig_parts, logo_parts, polish_parts, [0, 0]
                ),
            },
        }

        json_bytes = (json.dumps(metadata, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
        (out_dir / "logo.json").write_bytes(json_bytes)

        if review_dir is not None:
            review_dir.mkdir(parents=True, exist_ok=True)
            render_before_after_4x(orig_full, logo_full, review_dir / "antes_despues_logo_full.png")
            render_before_after_4x(orig_xg, logo_xg, review_dir / "antes_despues_logo_xg.png")
            render_before_after_4x(orig_parts, logo_parts, review_dir / "antes_despues_logo_parts.png")

            render_polish_overlay_4x(
                logo_full,
                {(e["x"], e["y"]) for e in polish_full},
                plus_coords,
                review_dir / "pulido_logo_full.png",
            )
            render_polish_overlay_4x(
                logo_xg,
                {(e["x"], e["y"]) for e in polish_xg},
                plus_coords,
                review_dir / "pulido_logo_xg.png",
            )
            render_polish_overlay_4x(
                logo_parts,
                {(e["x"], e["y"]) for e in polish_parts},
                plus_coords,
                review_dir / "pulido_logo_parts.png",
            )

            render_solape_10x(orig_xg, logo_xg, review_dir / "solape_mas_G_10x_corregido.png")

            render_title_composite(
                mfa,
                logo_full,
                metadata["images"]["logo_full"]["hotspot"],
                review_dir,
            )

    return metadata


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export retouched 'SONIC XG+ CLASSIC' logo assets from .mfa."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (e.g. port/assets/ui/logo)")
    parser.add_argument(
        "--review-dir",
        type=Path,
        default=None,
        help="Optional directory outside git for 4x review sheets and Title Screen composite",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    meta = export_logo_assets(args.mfa, args.out_dir, args.review_dir)
    for key, entry in meta["images"].items():
        print(
            f"{key}: handle={entry['source_handle']} {entry['width']}x{entry['height']} "
            f"polish={entry['polish_pixels_changed']} ({entry['polish_percent']:.3f}%) "
            f"plus={entry['plus_pixels_changed']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
