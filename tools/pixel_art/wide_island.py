#!/usr/bin/env python3
"""Genera la textura ancha de la isla derecha de Final Fall 2 (A186).

Extiende la imagen 8890 (428x240, pieza "hp1. 7") a 600x240 completando la isla
de la derecha en línea recta con la misma inclinación de su superficie y su
propio extremo, sin reflejar el borde de x = 428.

Uso:
  python -I -B tools/pixel_art/wide_island.py
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
from typing import Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = REPO_ROOT / "port" / "assets" / "final_fall" / "images" / "8890.png"
DEFAULT_OUTPUT = REPO_ROOT / "port" / "assets" / "final_fall" / "parallax" / "ff2_islands_wide.png"

SOURCE_WIDTH = 428
SOURCE_HEIGHT = 240
OUTPUT_WIDTH = 600
OUTPUT_HEIGHT = 240

# Rango horizontal en la imagen original que pertenece a la isla derecha.
ISLAND_START_X = 262
# Dos puntos sobre la superficie superior de la isla derecha (punta y borde derecho).
SURFACE_TIP = (274, 138)
SURFACE_EDGE = (427, 75)
# Longitud total de la isla sobre su superficie y corte donde se une el extremo.
ISLAND_LENGTH = 250
ISLAND_SEAM_S = 125
# Límite perpendicular hacia arriba (coordenada normal n) para evitar muestras fuera.
MIN_NORMAL_N = -60


def build_wide_island(source: Image.Image) -> Image.Image:
    """Devuelve una imagen RGBA 600x240 con la isla derecha terminada."""
    src = source.convert("RGBA")
    if src.size != (SOURCE_WIDTH, SOURCE_HEIGHT):
        raise ValueError(
            f"Tamaño inesperado en imagen origen: {src.size}, esperado ({SOURCE_WIDTH}, {SOURCE_HEIGHT})"
        )

    out = Image.new("RGBA", (OUTPUT_WIDTH, OUTPUT_HEIGHT), TRANSPARENT)
    out.paste(src, (0, 0))

    sp = src.load()
    op = out.load()

    angle = math.atan2(SURFACE_EDGE[1] - SURFACE_TIP[1], SURFACE_EDGE[0] - SURFACE_TIP[0])
    ux = math.cos(angle)
    uy = math.sin(angle)
    nx = -uy
    ny = ux

    tip_x, tip_y = SURFACE_TIP
    for y in range(OUTPUT_HEIGHT):
        dy = y - tip_y
        for x in range(ISLAND_START_X, OUTPUT_WIDTH):
            dx = x - tip_x
            s = dx * ux + dy * uy
            n = dx * nx + dy * ny
            if s <= ISLAND_SEAM_S:
                if x < SOURCE_WIDTH:
                    continue
                op[x, y] = TRANSPARENT
                continue
            t = ISLAND_LENGTH - s
            sample_x = round(tip_x + t * ux + n * nx)
            sample_y = round(tip_y + t * uy + n * ny)
            if (
                ISLAND_START_X <= sample_x < SOURCE_WIDTH
                and 0 <= sample_y < SOURCE_HEIGHT
                and n > MIN_NORMAL_N
            ):
                op[x, y] = sp[sample_x, sample_y]
            else:
                op[x, y] = TRANSPARENT
    return out


def generate_wide_island(source_path: Path = DEFAULT_SOURCE, output_path: Path = DEFAULT_OUTPUT) -> Path:
    """Lee la imagen origen y guarda el PNG resultante en output_path."""
    with Image.open(source_path) as img:
        out = build_wide_island(img)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(output_path, format="PNG")
    return output_path


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Genera ff2_islands_wide.png desde 8890.png.")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE, help="Ruta a 8890.png.")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="Ruta de salida PNG.")
    args = parser.parse_args(argv)
    generate_wide_island(args.source, args.output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
