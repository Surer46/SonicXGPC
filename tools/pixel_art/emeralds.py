#!/usr/bin/env python3
"""Genera las ocho esmeraldas pixel-art (A72) para Sonic XG+ Classic.

Produce PNG RGBA deterministas (19x14, alfa 0 o 255, <= 7 colores por gema) en
el directorio indicado:
  verde.png, azul_claro.png, morada.png, naranja.png,
  azul.png, gris.png, roja.png, dorada.png

Uso:
  python -I -B tools/pixel_art/emeralds.py port/assets/ui/esmeraldas --hoja .scratch/esmeraldas_hoja.png
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
RGB = Tuple[int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)

WIDTH = 19
HEIGHT = 14

REPO_ROOT = Path(__file__).resolve().parents[2]
ORIGINALS_DIR = REPO_ROOT / "port" / "assets" / "final_fall" / "images"

# Correspondencia entre nombre de salida e imagen original del .mfa.
ORIGINAL_EMERALDS: Tuple[Tuple[str, int], ...] = (
    ("verde", 1427),
    ("azul_claro", 4113),
    ("morada", 4165),
    ("naranja", 4213),
    ("azul", 4345),
    ("gris", 4364),
    ("roja", 4490),
)

ALL_EMERALD_NAMES: Tuple[str, ...] = tuple(name for name, _ in ORIGINAL_EMERALDS) + ("dorada",)

# Paletas fijas de las siete esmeraldas: mediana de los colores de cada original por
# tono, redondeada a múltiplos de 8 (1 = más oscuro, 7 = más claro).
PALETTES: Dict[str, Dict[int, RGB]] = {
    "verde": {
        1: (0x00, 0x40, 0x30),
        2: (0x28, 0x80, 0x60),
        3: (0x38, 0xC0, 0x90),
        4: (0x58, 0xE0, 0xB0),
        5: (0x98, 0xF0, 0xD0),
        6: (0xD0, 0xF0, 0xE8),
        7: (0xF0, 0xF8, 0xF0),
    },
    "azul_claro": {
        1: (0x28, 0x20, 0xC0),
        2: (0x58, 0x50, 0xD8),
        3: (0x70, 0x78, 0xE8),
        4: (0x88, 0xA0, 0xF0),
        5: (0xB0, 0xC8, 0xF8),
        6: (0xD8, 0xE8, 0xF8),
        7: (0xF0, 0xF0, 0xF8),
    },
    "morada": {
        1: (0x48, 0x20, 0x70),
        2: (0x78, 0x40, 0xA0),
        3: (0xA0, 0x60, 0xC8),
        4: (0xB8, 0x78, 0xD8),
        5: (0xD0, 0xA8, 0xE8),
        6: (0xE0, 0xE0, 0xF0),
        7: (0xF0, 0xF0, 0xF8),
    },
    "naranja": {
        1: (0xB8, 0x00, 0x00),
        2: (0xD8, 0x20, 0x00),
        3: (0xF0, 0x30, 0x00),
        4: (0xF8, 0x50, 0x10),
        5: (0xF8, 0x90, 0x58),
        6: (0xF8, 0xC8, 0x88),
        7: (0xF8, 0xE8, 0xD8),
    },
    "azul": {
        1: (0x10, 0x10, 0x50),
        2: (0x10, 0x20, 0xA0),
        3: (0x18, 0x28, 0xC8),
        4: (0x20, 0x38, 0xD8),
        5: (0x58, 0x68, 0xE8),
        6: (0xA8, 0xB0, 0xF0),
        7: (0xE8, 0xE8, 0xF0),
    },
    "gris": {
        1: (0x48, 0x50, 0x60),
        2: (0x78, 0x80, 0x90),
        3: (0xA0, 0xA0, 0xC0),
        4: (0xB8, 0xB8, 0xE0),
        5: (0xD0, 0xD0, 0xE8),
        6: (0xE8, 0xE8, 0xF0),
        7: (0xF0, 0xF0, 0xF8),
    },
    "roja": {
        1: (0x50, 0x10, 0x10),
        2: (0x88, 0x08, 0x20),
        3: (0xB8, 0x08, 0x30),
        4: (0xD8, 0x28, 0x48),
        5: (0xE8, 0x68, 0x80),
        6: (0xF0, 0xB0, 0xC8),
        7: (0xF8, 0xF0, 0xE0),
    },
    # Dorada: de 0x583800 a 0xF8F8F8.
    "dorada": {
        1: (0x58, 0x38, 0x00),
        2: (0x88, 0x58, 0x00),
        3: (0xB8, 0x80, 0x08),
        4: (0xD8, 0xA8, 0x18),
        5: (0xF0, 0xC8, 0x40),
        6: (0xF8, 0xE8, 0x90),
        7: (0xF8, 0xF8, 0xF8),
    },
}

# Mapa único de facetas 19x14 (0 = transparente, 1..7 de oscuro a claro).
# Espejo exacto de izquierda a derecha (Zuy, 2026-12-15): la silueta original era
# asimétrica y se completa con 7 píxeles en la mitad izquierda, sin quitar ninguno.
FACET_MAP: Tuple[str, ...] = (
    "0000000000000000000",
    "0055566677766655500",
    "0444555677765554440",
    "5323422567652243235",
    "4113533577753353114",
    "4223544677764453224",
    "0444555677765554440",
    "0044322677762234400",
    "0004322677762234000",
    "0000432167612340000",
    "0000043167613400000",
    "0000004267624000000",
    "0000000427240000000",
    "0000000057500000000",
)


def parse_facet_map(rows: Sequence[str] = FACET_MAP) -> List[List[int]]:
    """Valida y convierte el mapa de facetas en una matriz [y][x] de enteros 0..7."""
    if len(rows) != HEIGHT:
        raise ValueError(f"El mapa tiene {len(rows)} filas, esperado {HEIGHT}")
    grid: List[List[int]] = []
    for y, row in enumerate(rows):
        if len(row) != WIDTH:
            raise ValueError(f"Fila {y} tiene ancho {len(row)}, esperado {WIDTH}")
        parsed_row: List[int] = []
        for ch in row:
            if ch < "0" or ch > "7":
                raise ValueError(f"Carácter inválido '{ch}' en fila {y}")
            parsed_row.append(int(ch))
        grid.append(parsed_row)
    return grid


def render_emerald(grid: Sequence[Sequence[int]], palette: Dict[int, RGB]) -> Image.Image:
    """Renderiza una esmeralda 19x14 RGBA con alfa estrictamente 0 o 255."""
    img = Image.new("RGBA", (WIDTH, HEIGHT), TRANSPARENT)
    pixels = img.load()
    for y in range(HEIGHT):
        for x in range(WIDTH):
            tone = grid[y][x]
            if tone == 0:
                pixels[x, y] = TRANSPARENT
            else:
                r, g, b = palette[tone]
                pixels[x, y] = (r, g, b, 255)
    return img


def mean_channel_diff(original_path: Path, rendered: Image.Image) -> float:
    """Calcula la diferencia absoluta media por canal RGB sobre los píxeles opacos."""
    with Image.open(original_path) as raw:
        orig = raw.convert("RGBA")
        opx = orig.load()
        rpx = rendered.load()
        total = 0
        count = 0
        for y in range(HEIGHT):
            for x in range(WIDTH):
                or_, og, ob, oa = opx[x, y]
                rr, rg, rb, ra = rpx[x, y]
                if oa == 0 and ra == 0:
                    continue
                total += abs(or_ - rr) + abs(og - rg) + abs(ob - rb)
                count += 3
    return total / count if count else 0.0


def build_contact_sheet(
    originals_dir: Path,
    rendered_map: Dict[str, Image.Image],
    scale: int = 10,
) -> Image.Image:
    """Construye una hoja comparativa: original vs nueva a 10x y 1x, sobre azul y negro."""
    bg_blue: RGBA = (32, 64, 144, 255)
    bg_black: RGBA = (0, 0, 0, 255)

    sw = WIDTH * scale
    sh = HEIGHT * scale
    pad = 12
    gap = 10
    # Bloque por fondo: [orig 10x] [new 10x] [orig 1x] [new 1x]
    half_w = pad + sw + gap + sw + gap + WIDTH + gap + WIDTH + pad
    row_h = sh + pad
    total_w = half_w * 2
    total_h = pad + len(ALL_EMERALD_NAMES) * row_h

    sheet = Image.new("RGBA", (total_w, total_h), bg_black)
    blue_panel = Image.new("RGBA", (half_w, total_h), bg_blue)
    sheet.paste(blue_panel, (0, 0))

    orig_lookup = dict(ORIGINAL_EMERALDS)
    for idx, name in enumerate(ALL_EMERALD_NAMES):
        y0 = pad + idx * row_h
        new_img = rendered_map[name]
        new_big = new_img.resize((sw, sh), resample=Image.Resampling.NEAREST)

        orig_img: Optional[Image.Image] = None
        orig_big: Optional[Image.Image] = None
        if name in orig_lookup:
            orig_path = originals_dir / f"{orig_lookup[name]}.png"
            with Image.open(orig_path) as raw:
                orig_img = raw.convert("RGBA")
            orig_big = orig_img.resize((sw, sh), resample=Image.Resampling.NEAREST)

        for panel_x in (0, half_w):
            x_orig_big = panel_x + pad
            x_new_big = x_orig_big + sw + gap
            x_orig_1x = x_new_big + sw + gap
            x_new_1x = x_orig_1x + WIDTH + gap
            y_1x = y0 + (sh - HEIGHT) // 2

            if orig_big is not None and orig_img is not None:
                sheet.alpha_composite(orig_big, (x_orig_big, y0))
                sheet.alpha_composite(orig_img, (x_orig_1x, y_1x))
            sheet.alpha_composite(new_big, (x_new_big, y0))
            sheet.alpha_composite(new_img, (x_new_1x, y_1x))

    return sheet


def generate_all(
    out_dir: Path,
    hoja_path: Optional[Path] = None,
    originals_dir: Path = ORIGINALS_DIR,
) -> Dict[str, float]:
    """Genera las 8 esmeraldas y opcionalmente la hoja comparativa. Devuelve diffs medios."""
    grid = parse_facet_map(FACET_MAP)
    out_dir.mkdir(parents=True, exist_ok=True)

    rendered_map: Dict[str, Image.Image] = {}
    diffs: Dict[str, float] = {}

    originals = dict(ORIGINAL_EMERALDS)
    for name in ALL_EMERALD_NAMES:
        img = render_emerald(grid, PALETTES[name])
        img.save(out_dir / f"{name}.png", format="PNG", optimize=False, compress_level=9)
        rendered_map[name] = img
        if name in originals:
            diffs[name] = mean_channel_diff(originals_dir / f"{originals[name]}.png", img)

    if hoja_path is not None:
        hoja_path.parent.mkdir(parents=True, exist_ok=True)
        sheet = build_contact_sheet(originals_dir, rendered_map)
        sheet.save(hoja_path, format="PNG", optimize=False, compress_level=9)

    return diffs


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Genera las ocho esmeraldas pixel-art (A72).")
    parser.add_argument("out_dir", type=Path, help="Directorio de salida para los PNG.")
    parser.add_argument("--hoja", type=Path, default=None, help="Ruta opcional para la hoja comparativa.")
    args = parser.parse_args(argv)

    diffs = generate_all(args.out_dir, hoja_path=args.hoja)
    for name, diff in diffs.items():
        print(f"{name:10s}: diff_media={diff:.2f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
