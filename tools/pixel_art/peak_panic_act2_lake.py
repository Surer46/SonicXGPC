#!/usr/bin/env python3
"""Genera las capas pixel art del lago exterior de Peak Panic Acto 2 (A382).

Produce cuatro capas PNG en pixel art 1:1 sin costura horizontal bajo
``port/assets/peak_panic/parallax/`` y, opcionalmente, una hoja de comparación
que las compone bajo las capas reutilizadas del Acto 1 a 427x240 y 576x240.

Uso:
  python -I -B tools/pixel_art/peak_panic_act2_lake.py
  python -I -B tools/pixel_art/peak_panic_act2_lake.py --hoja .scratch/peak_panic_act2_lake.png
"""

from __future__ import annotations

import argparse
import random
import sys
from pathlib import Path
from typing import Sequence, Tuple

from PIL import Image

_SCRIPT_DIR = str(Path(__file__).resolve().parent)
if _SCRIPT_DIR not in sys.path:
    sys.path.insert(0, _SCRIPT_DIR)

import peak_panic_act1 as act1

RGBA = act1.RGBA
DEFAULT_OUT_DIR = act1.DEFAULT_OUT_DIR

# Capas reutilizadas del Acto 1 (solo lectura, no se regeneran ni copian).
ACT1_REUSED_LAYOUT: Tuple[Tuple[str, int, int], ...] = (
    ("act1_sky.png", 0, 0),
    ("act1_aurora.png", 0, 0),
    ("act1_mountains.png", 62, 0),
    ("act1_rocks_far.png", 124, 0),
)

# Cuatro franjas nuevas del lago del Acto 2, una debajo de otra desde y = 137.
ACT2_LAKE_LAYOUT: Tuple[Tuple[str, int, int], ...] = (
    ("act2_lake_shore.png", 137, 0),
    ("act2_lake_far.png", 149, 37),
    ("act2_lake_mid.png", 173, 113),
    ("act2_lake_near.png", 209, 211),
)


def _paint_wrapped_segment(
    px,
    width: int,
    x_start: int,
    y: int,
    length: int,
    edge_col: RGBA,
    core_col: RGBA | None = None,
) -> None:
    """Dibuja un trazo horizontal de ``length`` px envolviendo modulo ``width``."""
    for i in range(length):
        x = (x_start + i) % width
        if core_col is not None and length >= 3 and 0 < i < length - 1:
            px[x, y] = core_col
        else:
            px[x, y] = edge_col


def _fill_dithered_gradient(
    px,
    width: int,
    height: int,
    palette: Sequence[RGBA],
    y_start: int = 0,
    y_end: int | None = None,
    power: float = 1.0,
) -> None:
    """Rellena un degradado vertical liso con Bayer 4x4 sin costura horizontal."""
    end_y = height if y_end is None else min(height, y_end)
    span = max(1.0, float(end_y - 1 - y_start))
    for y in range(y_start, end_y):
        t = ((y - y_start) / span) ** power
        for x in range(width):
            px[x, y] = act1._dither_band(x, y, t, palette)


def build_lake_shore() -> Image.Image:
    """Capa 1 (512x12, y=137): orilla clara rosa y lila con destellos sueltos."""
    width, height = 512, 12

    # 8 colores opacos: blanco-rosa en la línea de contacto hasta lila (134, 54, 196).
    glint_peak: RGBA = (255, 232, 255, 255)
    shore_bright: RGBA = (246, 184, 250, 255)
    shore_pink: RGBA = (228, 138, 242, 255)
    shore_orchid: RGBA = (204, 104, 230, 255)
    shore_lilac: RGBA = (182, 82, 218, 255)
    water_top: RGBA = (164, 68, 208, 255)
    water_mid: RGBA = (148, 60, 202, 255)
    water_bot: RGBA = (134, 54, 196, 255)

    img = Image.new("RGBA", (width, height), water_bot)
    px = img.load()

    # Degradado liso bajo la línea de orilla (filas 2..11).
    grad_palette = (
        shore_orchid,
        shore_lilac,
        water_top,
        water_mid,
        water_bot,
    )
    _fill_dithered_gradient(
        px,
        width,
        height,
        grad_palette,
        y_start=2,
        y_end=height,
        power=0.82,
    )

    # Línea luminosa superior donde el lago toca la base de las rocas (filas 0..2).
    for x in range(width):
        shimmer = act1._periodic_sum(
            x, width, ((5, 0.42, 0.2), (11, 0.34, 1.8), (23, 0.24, 3.9))
        )
        # Fila 0: borde fino continuo rosa-lila con destellos blanco-rosa puntuales.
        if shimmer > 0.72:
            px[x, 0] = glint_peak
        elif shimmer > 0.05:
            px[x, 0] = shore_bright
        else:
            px[x, 0] = shore_pink

        # Fila 1: halo rosa-lila pegado a la orilla.
        t1 = max(0.0, min(1.0, 0.42 - 0.24 * shimmer))
        px[x, 1] = act1._dither_band(
            x, 1, t1, (shore_bright, shore_pink, shore_orchid, shore_lilac)
        )

        # Fila 2: transición suave hacia la alfombra de destellos.
        t2 = max(0.0, min(1.0, 0.54 - 0.18 * shimmer))
        px[x, 2] = act1._dither_band(
            x, 2, t2, (shore_pink, shore_orchid, shore_lilac, water_top)
        )

    rng = random.Random(38221)

    # Destellos finos (1..3 px) densos arriba y suaves al bajar para empatar
    # sin corte con act2_lake_far en y = 149.
    for y in range(2, height):
        v = (y - 2) / float(height - 3)
        count = int(round(42 - 6 * v))
        used_x: list[int] = []
        for _ in range(count):
            x0 = rng.randrange(width)
            if any(abs(act1._wrap_dist(x0, ux, width)) < 4 for ux in used_x):
                continue
            used_x.append(x0)
            glow = 0.5 + 0.5 * act1._periodic_sum(
                x0, width, ((2, 0.50, 0.7), (5, 0.32, 2.6), (9, 0.18, 5.1))
            )
            length = rng.choices((1, 2, 3), weights=(42, 42, 16), k=1)[0]
            roll = rng.random() + 0.22 * glow - 0.44 * v
            if roll > 0.96 and y <= 4:
                edge, core = shore_bright, glint_peak
            elif roll > 0.62:
                edge, core = shore_pink, shore_bright
            elif roll > 0.28:
                edge, core = shore_orchid, shore_pink
            else:
                edge, core = shore_lilac, shore_orchid
            _paint_wrapped_segment(px, width, x0, y, length, edge, core)

    return img


def build_lake_far() -> Image.Image:
    """Capa 2 (512x24, y=149): agua lila cercana a la orilla, reflejos cortos 1..4 px."""
    width, height = 512, 24

    # 11 colores opacos: empieza en (134, 54, 196) y baja a (72, 28, 164).
    base_grad: Tuple[RGBA, ...] = (
        (134, 54, 196, 255),
        (120, 46, 189, 255),
        (106, 40, 182, 255),
        (94, 35, 176, 255),
        (82, 31, 170, 255),
        (72, 28, 164, 255),
    )
    glint_bright: RGBA = (238, 166, 246, 255)
    glint_pink: RGBA = (212, 122, 234, 255)
    glint_orchid: RGBA = (182, 88, 220, 255)
    glint_lilac: RGBA = (148, 66, 204, 255)
    glint_violet: RGBA = (116, 50, 188, 255)

    img = Image.new("RGBA", (width, height), base_grad[0])
    px = img.load()

    _fill_dithered_gradient(
        px,
        width,
        height,
        base_grad,
        power=0.86,
    )

    rng = random.Random(38222)

    # Muchos reflejos cortos de 1 a 4 px que se aclaran hacia arriba y
    # enlazan sin salto con shore (arriba) y mid (abajo).
    for y in range(height):
        v = y / float(height - 1)
        count = int(round(38 - 22 * v))
        min_gap = 4 if v < 0.40 else 8
        used_x: list[int] = []
        for _ in range(count):
            x0 = rng.randrange(width)
            if any(abs(act1._wrap_dist(x0, ux, width)) < min_gap for ux in used_x):
                continue
            used_x.append(x0)
            glow = 0.5 + 0.5 * act1._periodic_sum(
                x0, width, ((1, 0.45, 0.9), (3, 0.35, 2.4), (7, 0.20, 4.8))
            )
            if v < 0.36:
                length = rng.choices((1, 2, 3), weights=(36, 44, 20), k=1)[0]
                roll = rng.random() + 0.22 * glow - 0.32 * v
                if roll > 0.90 and y <= 5:
                    edge, core = glint_pink, glint_bright
                elif roll > 0.58:
                    edge, core = glint_orchid, glint_pink
                elif roll > 0.26:
                    edge, core = glint_lilac, glint_orchid
                else:
                    edge, core = glint_violet, glint_lilac
            elif v < 0.72:
                length = rng.choices((1, 2, 3, 4), weights=(14, 34, 32, 20), k=1)[0]
                roll = rng.random() + 0.20 * glow - 0.28 * v
                if roll > 0.70:
                    edge, core = glint_lilac, glint_orchid
                elif roll > 0.34:
                    edge, core = glint_violet, glint_lilac
                else:
                    edge, core = base_grad[2], glint_violet
            else:
                length = rng.choices((2, 3, 4), weights=(18, 40, 42), k=1)[0]
                roll = rng.random() + 0.20 * glow - 0.24 * v
                if roll > 0.68:
                    edge, core = glint_violet, glint_lilac
                elif roll > 0.32:
                    edge, core = base_grad[2], glint_violet
                else:
                    edge, core = base_grad[3], base_grad[2]
            _paint_wrapped_segment(px, width, x0, y, length, edge, core)

    return img


def build_lake_mid() -> Image.Image:
    """Capa 3 (512x36, y=173): agua morada, reflejos más largos y separados."""
    width, height = 512, 36

    # 9 colores opacos: empieza en (72, 28, 164) y baja a (46, 20, 138).
    base_grad: Tuple[RGBA, ...] = (
        (72, 28, 164, 255),
        (66, 26, 158, 255),
        (60, 24, 152, 255),
        (54, 22, 146, 255),
        (46, 20, 138, 255),
    )
    hl_bright: RGBA = (146, 78, 208, 255)
    hl_mid: RGBA = (118, 58, 192, 255)
    hl_soft: RGBA = (94, 42, 176, 255)
    hl_low: RGBA = (78, 34, 166, 255)

    img = Image.new("RGBA", (width, height), base_grad[0])
    px = img.load()

    _fill_dithered_gradient(
        px,
        width,
        height,
        base_grad,
        power=0.96,
    )

    rng = random.Random(38223)

    # Reflejos horizontales finos (1 px de alto, 4..10 px de largo), cada vez más
    # largos y espaciados hacia abajo para un lago liso y calmado.
    for y in range(height):
        v = y / float(height - 1)
        if y < 4:
            count = int(round(15 - 1.2 * y))
            min_gap = 12
        elif y % 3 == 2 and rng.random() < 0.40:
            count = rng.randint(4, 6)
            min_gap = 22
        else:
            count = int(round(13 - 6.0 * v))
            min_gap = int(round(15 + 11 * v))
        used_x: list[int] = []
        for _ in range(count):
            x0 = rng.randrange(width)
            if any(abs(act1._wrap_dist(x0, ux, width)) < min_gap for ux in used_x):
                continue
            used_x.append(x0)

            glow = 0.5 + 0.5 * act1._periodic_sum(
                x0, width, ((1, 0.50, 1.5), (3, 0.30, 3.8), (6, 0.20, 0.4))
            )
            if y < 4:
                length = rng.randint(3, 6)
            elif v < 0.45:
                length = rng.randint(5, 8)
            else:
                length = rng.randint(6, 10)

            roll = rng.random() + 0.22 * glow - 0.36 * v
            if roll > 0.84 and v < 0.58:
                edge, core = hl_mid, hl_bright
            elif roll > 0.48:
                edge, core = hl_soft, hl_mid
            else:
                edge, core = hl_low, hl_soft
            _paint_wrapped_segment(px, width, x0, y, length, edge, core)

    return img


def build_lake_near() -> Image.Image:
    """Capa 4 (512x60, y=209): agua azul morado oscuro, pocos reflejos largos.

    Las últimas filas quedan en el último color sólido para poder continuar
    hacia abajo sin costura.
    """
    width, height = 512, 60

    # 9 colores opacos: empieza en (46, 20, 138) y acaba en (24, 14, 96).
    base_grad: Tuple[RGBA, ...] = (
        (46, 20, 138, 255),
        (41, 18, 129, 255),
        (36, 17, 120, 255),
        (32, 16, 112, 255),
        (28, 15, 104, 255),
        (24, 14, 96, 255),
    )
    hl_mid: RGBA = (104, 54, 186, 255)
    hl_soft: RGBA = (74, 38, 162, 255)
    hl_low: RGBA = (54, 26, 144, 255)

    img = Image.new("RGBA", (width, height), base_grad[-1])
    px = img.load()

    # Degradado liso hasta y=50; filas 50..59 quedan en el último color sólido.
    _fill_dithered_gradient(
        px,
        width,
        height,
        base_grad,
        y_start=0,
        y_end=50,
        power=0.95,
    )

    rng = random.Random(38224)

    # Pocos reflejos largos (8..18 px), muy separados, enlazando arriba con mid
    # y desapareciendo suavemente antes de la zona sólida inferior.
    for y in range(0, 47):
        v = y / 47.0
        if y >= 4 and y % 3 != 0 and rng.random() < 0.48:
            continue
        if y < 4:
            count = int(round(6.5 - 0.5 * y))
            min_gap = 28
        else:
            count = max(2, int(round(6.0 - 3.6 * v)))
            min_gap = int(round(36 + 14 * v))
        used_x: list[int] = []
        for _ in range(count):
            x0 = rng.randrange(width)
            if any(abs(act1._wrap_dist(x0, ux, width)) < min_gap for ux in used_x):
                continue
            used_x.append(x0)

            glow = 0.5 + 0.5 * act1._periodic_sum(
                x0, width, ((1, 0.55, 2.0), (3, 0.45, 4.4))
            )
            length = rng.randint(7, 12) if y < 4 else rng.randint(9, 18)
            roll = rng.random() + 0.24 * glow - 0.40 * v
            if roll > 0.70 and v < 0.65:
                edge, core = hl_soft, hl_mid
            elif roll > 0.34:
                edge, core = hl_low, hl_soft
            else:
                edge, core = base_grad[1], hl_low
            _paint_wrapped_segment(px, width, x0, y, length, edge, core)

    # Últimas filas sólidas en el último color para continuar hacia abajo sin costura.
    for x in range(width):
        for y in range(50, height):
            px[x, y] = base_grad[-1]

    return img


def generate_layers(out_dir: Path = DEFAULT_OUT_DIR) -> dict[str, Image.Image]:
    """Genera las cuatro capas del lago del Acto 2 y las guarda en ``out_dir``."""
    layers = {
        "act2_lake_shore.png": build_lake_shore(),
        "act2_lake_far.png": build_lake_far(),
        "act2_lake_mid.png": build_lake_mid(),
        "act2_lake_near.png": build_lake_near(),
    }
    out_dir.mkdir(parents=True, exist_ok=True)
    for filename, img in layers.items():
        img.save(out_dir / filename, format="PNG")
    return layers


def _load_reused_act1_layers(out_dir: Path) -> dict[str, Image.Image]:
    """Carga en solo lectura las capas del Acto 1 necesarias para la hoja."""
    loaded: dict[str, Image.Image] = {}
    for filename, _, _ in ACT1_REUSED_LAYOUT:
        path = out_dir / filename
        loaded[filename] = Image.open(path).convert("RGBA")
    return loaded


def compose_view(
    layers: dict[str, Image.Image], view_w: int, view_h: int = 240
) -> Image.Image:
    """Compone las capas reutilizadas del Acto 1 y el lago del Acto 2 a 1:1."""
    canvas = Image.new("RGBA", (view_w, view_h), (0, 0, 0, 255))
    for filename, y_pos, x_offset in ACT1_REUSED_LAYOUT + ACT2_LAKE_LAYOUT:
        layer = layers[filename]
        lw = layer.width
        x = -(x_offset % lw)
        while x < view_w:
            canvas.alpha_composite(layer, dest=(x, y_pos))
            x += lw
    return canvas


def build_comparison_sheet(layers: dict[str, Image.Image]) -> Image.Image:
    """Hoja de comparación 1:1 con las vistas de 427x240 (arriba) y 576x240 (abajo)."""
    margin = 8
    view_427 = compose_view(layers, 427, 240)
    view_576 = compose_view(layers, 576, 240)
    sheet_w = 576 + margin * 2
    sheet_h = 240 * 2 + margin * 3
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (16, 12, 24, 255))
    sheet.paste(view_427, (margin, margin))
    sheet.paste(view_576, (margin, margin * 2 + 240))
    return sheet


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Genera las capas pixel art del lago exterior de Peak Panic Acto 2."
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=DEFAULT_OUT_DIR,
        help="Carpeta destino para las capas PNG.",
    )
    parser.add_argument(
        "--hoja",
        type=Path,
        default=None,
        help="Ruta opcional para guardar la hoja compuesta (427x240 y 576x240).",
    )
    args = parser.parse_args(argv)
    lake_layers = generate_layers(args.out_dir)
    if args.hoja is not None:
        all_layers = _load_reused_act1_layers(args.out_dir)
        all_layers.update(lake_layers)
        args.hoja.parent.mkdir(parents=True, exist_ok=True)
        sheet = build_comparison_sheet(all_layers)
        sheet.save(args.hoja, format="PNG")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
