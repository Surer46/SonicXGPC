#!/usr/bin/env python3
"""Genera las capas pixel art de la caverna submarina de Peak Panic Acto 2 (A383).

Produce ocho capas PNG en pixel art 1:1 sin costura horizontal bajo
``port/assets/peak_panic/parallax/`` y, opcionalmente, una hoja de comparación
con las capas compuestas a 427x240 y 576x240 (sin escalar).

Uso:
  python -I -B tools/pixel_art/peak_panic_act2_cave.py
  python -I -B tools/pixel_art/peak_panic_act2_cave.py --hoja .scratch/peak_panic_act2_cave.png
"""

from __future__ import annotations

import argparse
import math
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
TRANSPARENT: RGBA = act1.TRANSPARENT
DEFAULT_OUT_DIR = act1.DEFAULT_OUT_DIR

# Orden de composición de atrás a delante (y en pantalla de 240 px, desfase x de muestra).
LAYER_LAYOUT: Tuple[Tuple[str, int, int], ...] = (
    ("act2_cave_back.png", 0, 0),
    ("act2_cave_far.png", 78, 0),
    ("act2_cave_rocks_far.png", 116, 0),
    ("act2_cave_rocks_mid.png", 150, 56),
    ("act2_cave_ceiling_far.png", 45, 0),
    ("act2_cave_columns.png", 0, 0),
    ("act2_cave_ceiling.png", 0, 0),
    ("act2_cave_floor.png", 192, 0),
)


def build_cave_back() -> Image.Image:
    """Capa 1 (512x240, opaca): agua verde azulada arriba con vetas horizontales
    suaves, azul noche al centro y resplandor rosa y morado hacia y = 150..190."""
    width, height = 512, 240

    # 13 colores opacos: 4 agua verde-azulada, 3 azul noche, 6 morado/rosa.
    water_streak_hi: RGBA = (36, 98, 128, 255)
    water_streak: RGBA = (28, 84, 120, 255)
    water_top: RGBA = (22, 68, 112, 255)
    water_mid: RGBA = (20, 54, 104, 255)
    night_hi: RGBA = (22, 42, 96, 255)
    night_mid: RGBA = (24, 34, 90, 255)
    night_deep: RGBA = (32, 28, 92, 255)
    purple_dark: RGBA = (48, 30, 106, 255)
    purple_mid: RGBA = (74, 34, 120, 255)
    purple_glow: RGBA = (106, 40, 134, 255)
    magenta_glow: RGBA = (138, 52, 144, 255)
    pink_glow: RGBA = (166, 74, 156, 255)
    pink_peak: RGBA = (188, 108, 176, 255)

    upper_grad = (
        water_top,
        water_mid,
        night_hi,
        night_mid,
        night_deep,
    )
    glow_grad = (
        night_deep,
        purple_dark,
        purple_mid,
        purple_glow,
        magenta_glow,
        pink_glow,
        pink_peak,
    )

    img = Image.new("RGBA", (width, height), water_top)
    px = img.load()

    # Vetas horizontales suaves en el agua superior (bandas largas y sutiles).
    # (y_center, half_thickness, freq1, phase1, freq2, phase2, intensity)
    veins = (
        (10.0, 5.0, 2, 0.3, 5, 1.7, 0.90),
        (23.0, 6.0, 1, 1.8, 4, 3.2, 0.82),
        (37.0, 6.0, 3, 0.9, 6, 4.4, 0.72),
        (51.0, 6.5, 2, 2.7, 5, 0.6, 0.56),
        (65.0, 6.0, 1, 4.1, 4, 2.0, 0.42),
    )

    for y in range(height):
        for x in range(width):
            wave_top = act1._periodic_sum(
                x, width, ((2, 1.6, 0.4), (5, 0.9, 2.1), (11, 0.5, 4.3))
            )
            wave_glow = act1._periodic_sum(
                x, width, ((1, 2.6, 0.9), (3, 1.5, 2.7), (7, 0.8, 5.0))
            )

            if y < 104:
                t = max(0.0, min(1.0, (y + wave_top * 0.55) / 102.0))
                col = act1._dither_band(x, y, t, upper_grad)

                if y < 74:
                    best_vein = 0.0
                    for yc, half_t, f1, p1, f2, p2, inten in veins:
                        dy_w = act1._periodic_sum(
                            x, width, ((f1, 1.8, p1), (f2, 0.9, p2))
                        )
                        dist = abs(y - (yc + dy_w))
                        if dist < half_t:
                            along = 0.60 + 0.40 * act1._periodic_sum(
                                x, width, ((f1, 0.65, p2), (f2 + 1, 0.35, p1 + 1.5))
                            )
                            val = ((1.0 - dist / half_t) ** 0.85) * along * inten
                            if val > best_vein:
                                best_vein = val
                    if best_vein > 0.58 and y < 48:
                        if (best_vein - 0.50) * 2.3 > act1._bayer_threshold(x, y):
                            col = water_streak_hi
                    elif best_vein > 0.30:
                        if (best_vein - 0.24) * 2.0 > act1._bayer_threshold(x, y):
                            col = water_streak
                px[x, y] = col
            else:
                yg = y + wave_glow * 0.7
                if yg <= 160.0:
                    u = max(0.0, (yg - 104.0) / 56.0)
                    t = u ** 1.18
                elif yg <= 194.0:
                    u = (yg - 160.0) / 34.0
                    t = 1.0 - 0.46 * (u ** 1.1)
                else:
                    u = min(1.0, (yg - 194.0) / 46.0)
                    t = max(0.08, 0.54 - 0.46 * u)
                px[x, y] = act1._dither_band(x, y, t, glow_grad)

    return img


def build_cave_far() -> Image.Image:
    """Capa 2 (320x64, y=78): roca lejana del techo, oscura, con puntas cortas
    colgando por encima de las filas de rocas."""
    width, height = 320, 64

    # 7 colores opacos (+ transparente = 8): azul noche en lo alto + roca oscura.
    rock_veil: RGBA = (22, 34, 86, 255)
    rock_shadow: RGBA = (18, 22, 70, 255)
    rock_deep: RGBA = (24, 28, 80, 255)
    rock_base: RGBA = (30, 32, 90, 255)
    rock_mid: RGBA = (40, 38, 102, 255)
    rock_lit: RGBA = (52, 44, 114, 255)
    rock_rim: RGBA = (66, 52, 128, 255)

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # Puntas cortas colgantes (visibles en y pantalla = 96..128, justo sobre rocks_far).
    # (cx, semiancho, caida_punta)
    tips = (
        (12.0, 9.0, 11.0),
        (32.0, 13.5, 21.0),
        (54.0, 8.5, 9.0),
        (76.0, 12.0, 16.0),
        (102.0, 15.0, 24.0),
        (126.0, 9.0, 12.0),
        (148.0, 12.5, 19.0),
        (172.0, 8.0, 10.0),
        (194.0, 14.0, 22.0),
        (220.0, 10.0, 14.0),
        (244.0, 12.0, 18.0),
        (268.0, 9.0, 11.0),
        (290.0, 14.5, 21.0),
        (310.0, 8.5, 10.0),
    )

    for x in range(width):
        # Borde superior: bóveda lejana ondulada con fundido largo (10 px) en tono de agua.
        arch_top = act1._periodic_sum(
            x, width, ((2, 5.2, 0.7), (5, 2.2, 2.5), (9, 1.0, 4.1))
        )
        top_y = max(0, min(16, int(round(7.5 + arch_top))))

        # Masa de roca lejana del techo con puntas cortas colgando hacia y = 24..50.
        base_bot = 25.0 + act1._periodic_sum(
            x, width, ((3, 3.4, 1.3), (7, 1.7, 3.6))
        )
        bot_y_f = base_bot
        tip_rel = 0.0
        tip_strength = 0.0
        for cx, hw, drop in tips:
            dx = act1._wrap_dist(x, cx, width)
            if abs(dx) < hw:
                u = dx / hw
                profile = (1.0 - abs(u)) ** 1.28
                cand = base_bot + drop * profile
                if cand > bot_y_f:
                    bot_y_f = cand
                    tip_rel = u
                    tip_strength = profile

        crag = act1._periodic_sum(x, width, ((17, 0.8, 0.5), (29, 0.5, 2.0)))
        bot_y = max(top_y + 10, min(height - 7, int(round(bot_y_f + crag))))

        for y in range(top_y, bot_y + 1):
            depth_top = y - top_y
            dist_bot = bot_y - y

            # Fundido tramado en el borde superior (10 px) para entrar suave desde el agua.
            if depth_top < 10:
                fade = (depth_top + 1) / 11.0
                if fade < act1._bayer_threshold(x, y):
                    continue
                if depth_top < 5:
                    px[x, y] = rock_veil
                    continue

            facet = act1._periodic_sum(
                x + int(y * 0.4), width, ((7, 0.55, 0.9), (15, 0.45, 2.7))
            )

            if dist_bot == 0 and tip_strength > 0.25:
                px[x, y] = rock_rim if tip_rel < 0.2 else rock_lit
            elif dist_bot <= 2:
                px[x, y] = rock_lit if (tip_rel < 0.0 or facet > 0.15) else rock_mid
            elif tip_strength > 0.15 and dist_bot < 14:
                if tip_rel < -0.15:
                    px[x, y] = rock_mid if facet > -0.15 else rock_base
                elif tip_rel < 0.22:
                    px[x, y] = rock_base if facet > -0.1 else rock_deep
                else:
                    px[x, y] = rock_shadow if facet < 0.1 else rock_deep
            else:
                if depth_top <= 8:
                    px[x, y] = rock_deep if facet > -0.1 else rock_shadow
                elif facet > 0.35:
                    px[x, y] = rock_mid
                elif facet > -0.15:
                    px[x, y] = rock_base
                elif facet > -0.55:
                    px[x, y] = rock_deep
                else:
                    px[x, y] = rock_shadow

    return img


def _build_cave_rock_row(
    height: int,
    rock_palette: Sequence[RGBA],
    rim_palette: Sequence[RGBA],
    mist_palette: Sequence[RGBA],
    mist_start_y: int,
) -> Image.Image:
    """Construye una fila de rocas de caverna (160x``height``) a contraluz
    reutilizando la geometría periódica de rocas del Acto 1."""
    width = 160
    top_y, rel_pos, shape_id = act1._rock_row_geometry()
    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    base_col = rock_palette[0]

    for x in range(width):
        ty = top_y[x]
        u = rel_pos[x]
        sid = shape_id[x]
        for y in range(ty, height):
            depth = y - ty

            if y >= mist_start_y:
                if len(mist_palette) == 1:
                    px[x, y] = mist_palette[0]
                else:
                    t = (y - mist_start_y) / max(1.0, float(height - 1 - mist_start_y))
                    px[x, y] = act1._dither_band(x, y, t, mist_palette)
                continue

            # Contraluz del resplandor rosa/morado en el filo superior de cada peñasco.
            if depth == 0:
                px[x, y] = rim_palette[1] if (sid >= 0 and abs(u) < 0.65) else rim_palette[0]
                continue
            if depth == 1 and sid >= 0:
                px[x, y] = rim_palette[0] if abs(u) < 0.72 else rock_palette[3]
                continue

            if sid < 0 or depth >= 18:
                px[x, y] = base_col
                continue

            groove = math.sin(u * math.pi * 2.4 + sid * 1.5 + depth * 0.22)
            edge_rim = (abs(u) ** 1.3) * 0.42
            top_falloff = max(0.0, 1.0 - depth / 17.0)
            light = (0.32 - u * 0.36 + edge_rim) * top_falloff + 0.14 * groove
            if depth >= 12:
                light -= 0.18 * act1._bayer_threshold(x, y)

            if light > 0.66:
                px[x, y] = rock_palette[3]
            elif light > 0.40:
                px[x, y] = rock_palette[2]
            elif light > 0.16:
                px[x, y] = rock_palette[1]
            else:
                px[x, y] = base_col

    return img


def build_cave_rocks_far() -> Image.Image:
    """Capa 3a (160x40, y=116): fila lejana de rocas moradas a contraluz,
    fundida abajo con el resplandor rosa/morado."""
    # 10 colores opacos (+ transparente = 11).
    rock_palette: Tuple[RGBA, ...] = (
        (36, 26, 92, 255),
        (48, 34, 106, 255),
        (64, 42, 122, 255),
        (84, 52, 138, 255),
    )
    rim_palette: Tuple[RGBA, ...] = (
        (106, 62, 152, 255),
        (134, 78, 168, 255),
    )
    mist_palette: Tuple[RGBA, ...] = (
        (36, 26, 92, 255),
        (68, 32, 114, 255),
        (108, 42, 132, 255),
        (146, 58, 146, 255),
        (178, 92, 168, 255),
    )
    return _build_cave_rock_row(40, rock_palette, rim_palette, mist_palette, mist_start_y=21)


def build_cave_rocks_mid() -> Image.Image:
    """Capa 3b (160x48, y=150): fila media de rocas moradas a contraluz del
    resplandor rosa, con halo morado suave abajo hacia el suelo."""
    # 9 colores opacos (+ transparente = 10).
    rock_palette: Tuple[RGBA, ...] = (
        (44, 28, 104, 255),
        (60, 36, 118, 255),
        (80, 46, 134, 255),
        (104, 58, 150, 255),
    )
    rim_palette: Tuple[RGBA, ...] = (
        (150, 78, 162, 255),
        (192, 118, 190, 255),
    )
    mist_palette: Tuple[RGBA, ...] = (
        (44, 28, 104, 255),
        (58, 34, 114, 255),
        (76, 42, 126, 255),
        (92, 54, 140, 255),
    )
    return _build_cave_rock_row(48, rock_palette, rim_palette, mist_palette, mist_start_y=29)


def build_cave_ceiling_far() -> Image.Image:
    """Capa 3c (320x52, y=45): segundo techo de roca morada detrás de las
    columnas, con borde claro arriba, sombra abajo y estalactitas de roca
    medianas entre y=45 y y=95."""
    width, height = 320, 52

    # 8 colores opacos (+ transparente = 9): roca morada con borde claro arriba y sombra abajo.
    outline_dark: RGBA = (20, 16, 62, 255)
    rock_shadow: RGBA = (32, 24, 80, 255)
    rock_deep: RGBA = (46, 34, 98, 255)
    rock_base: RGBA = (64, 46, 118, 255)
    rock_mid: RGBA = (86, 62, 140, 255)
    rock_lit: RGBA = (114, 86, 166, 255)
    rock_rim: RGBA = (146, 114, 192, 255)
    rock_rim_hi: RGBA = (174, 144, 214, 255)

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # Estalactitas de roca medianas asimétricas (no hielo, sin reflejar mitades).
    # (cx, wl, wr, caida, exp_l, exp_r)
    stalactites = (
        (14.0, 8.5, 10.5, 20.0, 1.30, 1.48),
        (42.0, 10.0, 8.0, 14.0, 1.42, 1.25),
        (66.0, 11.5, 9.5, 26.0, 1.32, 1.52),
        (96.0, 8.0, 9.0, 16.0, 1.46, 1.30),
        (122.0, 10.5, 12.5, 23.0, 1.28, 1.45),
        (150.0, 9.0, 7.5, 17.0, 1.38, 1.34),
        (174.0, 12.5, 10.0, 27.0, 1.30, 1.50),
        (202.0, 8.5, 10.0, 15.0, 1.44, 1.28),
        (228.0, 11.0, 9.0, 24.0, 1.30, 1.42),
        (256.0, 8.5, 10.5, 18.0, 1.40, 1.32),
        (282.0, 12.0, 9.5, 25.0, 1.34, 1.50),
        (306.0, 8.0, 7.5, 13.0, 1.36, 1.38),
    )

    for x in range(width):
        # Borde superior ondulado de roca morada (y pantalla = 46..58).
        ridge = act1._periodic_sum(
            x, width, ((2, 4.2, 0.5), (5, 2.3, 2.1), (11, 1.1, 4.4))
        )
        crag_top = act1._periodic_sum(x, width, ((19, 0.8, 0.8), (31, 0.5, 2.9)))
        top_y = max(1, min(14, int(round(6.5 + ridge + crag_top))))

        # Masa de techo + estalactitas de roca medianas colgando hacia y pantalla = 72..95.
        base_bot = float(top_y) + 13.5 + act1._periodic_sum(
            x, width, ((3, 3.0, 1.1), (7, 1.7, 3.5))
        )
        bot_y_f = base_bot
        tip_rel = 0.0
        tip_strength = 0.0
        for cx, wl, wr, drop, exp_l, exp_r in stalactites:
            dx = act1._wrap_dist(x, cx, width)
            span = wl if dx < 0 else wr
            exp = exp_l if dx < 0 else exp_r
            dist = abs(dx) / span
            if dist < 1.0:
                profile = (1.0 - dist) ** exp
                # Escalones angulosos de roca en el perfil de la estalactita.
                step_crag = 0.10 * math.sin(dist * math.pi * 3.5 + cx * 0.2)
                cand = base_bot + drop * max(0.0, profile + step_crag)
                if cand > bot_y_f:
                    bot_y_f = cand
                    tip_rel = dx / span
                    tip_strength = profile

        crag_bot = act1._periodic_sum(x, width, ((17, 1.1, 1.4), (29, 0.7, 3.9)))
        bot_y = max(top_y + 9, min(height - 2, int(round(bot_y_f + crag_bot))))

        for y in range(top_y, bot_y + 1):
            depth_top = y - top_y
            dist_bot = bot_y - y

            facet = (
                act1._periodic_sum(
                    x + int(y * 0.45), width, ((7, 0.55, 0.6), (17, 0.45, 2.5))
                )
                + 0.25 * act1._periodic_sum(x, width, ((11, 1.0, y * 0.34),))
            )

            # Borde claro arriba (luz superior del agua sobre la roca morada).
            if depth_top == 0:
                px[x, y] = rock_rim_hi if (ridge < 1.5 or facet > 0.15) else rock_rim
                continue
            if depth_top == 1:
                px[x, y] = rock_rim if facet > -0.20 else rock_lit
                continue
            if depth_top == 2:
                px[x, y] = rock_lit if facet > -0.10 else rock_mid
                continue

            # Sombra oscura abajo y en el filo inferior de las estalactitas.
            if dist_bot == 0:
                px[x, y] = outline_dark
                continue
            if dist_bot == 1:
                px[x, y] = rock_shadow if (tip_rel < -0.25 and facet > 0.2) else outline_dark
                continue
            if dist_bot <= 4:
                if tip_strength > 0.20 and tip_rel < -0.20 and facet > 0.05:
                    px[x, y] = rock_deep
                else:
                    px[x, y] = rock_shadow
                continue

            # Cuerpo facetado de roca morada: más claro arriba y a la izquierda, sombra abajo.
            vertical = depth_top / max(1.0, float(bot_y - top_y))
            shade = (1.0 - vertical) * 0.72 - tip_rel * 0.32 + 0.30 * facet
            if shade > 0.74:
                px[x, y] = rock_lit
            elif shade > 0.48:
                px[x, y] = rock_mid
            elif shade > 0.22:
                px[x, y] = rock_base
            elif shade > -0.04:
                px[x, y] = rock_deep
            else:
                px[x, y] = rock_shadow

    return img


def _draw_jagged_crack(
    px,
    width: int,
    height: int,
    left_edges: Sequence[int],
    right_edges: Sequence[int],
    centers: Sequence[float],
    rel_x_start: float,
    y_start: int,
    y_end: int,
    rng: random.Random,
    crack_cols: Tuple[RGBA, RGBA, RGBA],
    outline_col: RGBA,
    branch_chance: float = 0.08,
) -> None:
    """Dibuja una grieta rocosa angular y segmentada de 1 px de ancho en turquesa,
    acotada estrictamente al rango [y_start, y_end]."""
    crack_dark, crack_mid, crack_bright = crack_cols
    y_min = max(4, y_start)
    y_max = min(height - 4, y_end)
    span0 = max(1.0, float(right_edges[y_min] - left_edges[y_min]))
    cur_x = centers[y_min] + rel_x_start * (span0 * 0.38)
    drift = rng.uniform(-0.45, 0.45)
    seg_left = rng.randint(4, 9)
    bright_phase = rng.uniform(0.0, 6.28)

    branches: list[Tuple[float, int, int, float]] = []

    for y in range(y_min, y_max + 1):
        seg_left -= 1
        if seg_left <= 0:
            # Quiebre angular propio de fractura en roca.
            drift = rng.choice((-0.85, -0.55, -0.25, 0.25, 0.55, 0.85))
            seg_left = rng.randint(4, 9)
            if rng.random() < branch_chance * 4.5 and y < y_max - 8:
                b_dir = -1.0 if drift > 0 else 1.0
                branches.append(
                    (cur_x, y, min(y_max, y + rng.randint(6, 14)), b_dir * rng.uniform(0.35, 0.75))
                )

        prev_ix = int(round(cur_x))
        cur_x += drift

        # Mantener dentro de la columna con margen de 3 px al borde.
        lo = left_edges[y] + 4
        hi = right_edges[y] - 4
        if lo >= hi:
            continue
        if cur_x < lo:
            cur_x = float(lo + 1)
            drift = abs(drift)
        elif cur_x > hi:
            cur_x = float(hi - 1)
            drift = -abs(drift)

        ix = int(round(cur_x))
        xs = (
            [ix]
            if abs(ix - prev_ix) <= 1
            else list(range(prev_ix, ix + (1 if ix > prev_ix else -1), 1 if ix > prev_ix else -1))
        )

        for cx_px in xs:
            if cx_px <= left_edges[y] + 2 or cx_px >= right_edges[y] - 2:
                continue
            x = cx_px % width
            pulse = math.sin(y * 0.24 + bright_phase)
            if pulse > 0.25:
                px[x, y] = crack_bright
            elif pulse > -0.35:
                px[x, y] = crack_mid
            else:
                px[x, y] = crack_dark
            # Sombra fina de 1 px junto a la fractura.
            sx = (cx_px + 1) % width
            if cx_px + 1 < right_edges[y] - 2 and px[sx, y] not in crack_cols:
                px[sx, y] = outline_col

    # Ramificaciones cortas (grietas secundarias) estrictamente dentro de [y_min, y_max].
    for bx0, by0, by1, bdrift in branches:
        bx = bx0
        for y in range(by0, min(y_max, by1) + 1):
            bx += bdrift + rng.uniform(-0.2, 0.2)
            ix = int(round(bx))
            if ix <= left_edges[y] + 3 or ix >= right_edges[y] - 3:
                break
            x = ix % width
            frac = (y - by0) / max(1.0, float(by1 - by0))
            px[x, y] = crack_mid if frac < 0.55 else crack_dark


def _paint_cave_column(
    px,
    width: int,
    height: int,
    cx: float,
    shaft_half_w_l: float,
    shaft_half_w_r: float,
    top_flare_l: float,
    top_flare_r: float,
    top_exp_l: float,
    top_exp_r: float,
    bot_flare_l: float,
    bot_flare_r: float,
    bot_exp_l: float,
    bot_exp_r: float,
    sway_amp: float,
    seed: int,
    palette: Tuple[RGBA, ...],
    crack_specs: Sequence[Tuple[float, int, int]],
) -> None:
    """Pinta una columna de roca con arco cóncavo superior asimétrico, base
    ancha entre y=175..215 y grietas turquesa en el tramo central."""
    (
        col_outline,
        col_deep,
        col_base,
        col_mid,
        col_lit,
        col_rim,
        col_rim_pink,
        crack_dark,
        crack_mid,
        crack_bright,
    ) = palette

    left_edges = [0] * height
    right_edges = [0] * height
    centers = [0.0] * height

    for y in range(height):
        # Arco superior cóncavo: entre y=90 y y=20 ensancha de ~36 px a ~110 px,
        # y por encima de y=20 se une con el techo formando arcos entre columnas.
        if y < 90:
            u_top = (90.0 - y) / 70.0
            arch_l = top_flare_l * (u_top ** top_exp_l)
            arch_r = top_flare_r * (u_top ** top_exp_r)
            if y < 20:
                u_cap = (20.0 - y) / 20.0
                arch_l += 18.0 * (u_cap ** 1.15)
                arch_r += 16.0 * (u_cap ** 1.25)
        else:
            arch_l = 0.0
            arch_r = 0.0

        # Base inferior cóncava: se abre entre y=175 y y=215 hacia el suelo.
        if y > 175:
            u_bot = (y - 175.0) / 40.0
            if u_bot <= 1.0:
                base_l = bot_flare_l * (u_bot ** bot_exp_l)
                base_r = bot_flare_r * (u_bot ** bot_exp_r)
            else:
                extra = (y - 215.0) / 24.0
                base_l = bot_flare_l * (1.0 + 0.34 * extra)
                base_r = bot_flare_r * (1.0 + 0.30 * extra)
        else:
            base_l = 0.0
            base_r = 0.0

        sway = (
            sway_amp * math.sin(y * 0.028 + seed * 1.4)
            + 1.6 * math.sin(y * 0.074 + seed * 2.9)
        )
        crag_l = (
            2.6 * math.sin(y * 0.13 + seed * 0.8)
            + 1.3 * math.sin(y * 0.29 + seed * 2.1)
        )
        crag_r = (
            2.4 * math.sin(y * 0.16 + seed * 3.7)
            + 1.4 * math.sin(y * 0.31 + seed * 1.3)
        )

        # Ligera cintura orgánica en el fuste (y=95..170) para acentuar el perfil de tronco.
        if 90 <= y <= 175:
            waist = 2.8 * math.sin(((y - 90.0) / 85.0) * math.pi)
        else:
            waist = 0.0

        hw_l = shaft_half_w_l - waist * 0.95 + arch_l + base_l + crag_l
        hw_r = shaft_half_w_r - waist * 1.05 + arch_r + base_r + crag_r
        cy_x = cx + sway
        centers[y] = cy_x
        left_edges[y] = int(round(cy_x - hw_l))
        right_edges[y] = int(round(cy_x + hw_r))

        for raw_x in range(left_edges[y], right_edges[y] + 1):
            x = raw_x % width
            dist_l = raw_x - left_edges[y]
            dist_r = right_edges[y] - raw_x
            span = max(1.0, float(right_edges[y] - left_edges[y]))
            u = (raw_x - cy_x) / (span * 0.5)

            # Nervios de roca que acompañan la bifurcación del arco y la base.
            rib_coord = u * 18.0
            facet = (
                math.sin(rib_coord * 0.34 + y * 0.085 + seed * 1.7)
                + 0.58 * math.sin(rib_coord * 0.60 - y * 0.13 + seed * 0.5)
                + 0.32 * math.sin(y * 0.21 + seed * 2.3)
            )

            in_glow = 132 <= y <= 198
            if dist_l == 0 or dist_r == 0:
                if in_glow and dist_l == 0 and facet > -0.25:
                    px[x, y] = col_rim_pink
                elif dist_l == 0 and y < 140 and facet > -0.10:
                    px[x, y] = col_rim
                elif dist_r == 0 and y < 90 and facet > 0.10:
                    px[x, y] = col_rim if y < 65 else col_lit
                else:
                    px[x, y] = col_outline
                continue

            if dist_l <= 2:
                if in_glow:
                    px[x, y] = col_rim_pink if dist_l == 1 else col_lit
                else:
                    px[x, y] = col_rim if (y < 90 or facet > -0.15) else col_lit
                continue

            if dist_r <= 2:
                if in_glow and dist_r == 1 and facet > 0.05:
                    px[x, y] = col_lit
                elif y < 88 and dist_r == 1:
                    px[x, y] = col_lit if facet > 0.0 else col_mid
                elif y < 88 and dist_r == 2:
                    px[x, y] = col_mid if facet > -0.15 else col_base
                else:
                    px[x, y] = col_deep if dist_r == 1 else col_base
                continue

            # En los arcos superiores, las ramas exteriores captan luz y relieve de bóveda.
            arch_rib = 0.0
            if y < 88:
                arch_t = (88.0 - y) / 88.0
                arch_rib = (
                    0.32 * math.cos(u * math.pi * 1.8 + seed * 0.4)
                    + 0.24 * (abs(u) ** 1.4)
                ) * arch_t

            shade = -u * 0.44 + 0.36 * facet + arch_rib
            if y > 204:
                shade -= 0.48 * ((y - 204) / 35.0)
            if shade > 0.50:
                px[x, y] = col_lit
            elif shade > 0.14:
                px[x, y] = col_mid
            elif shade > -0.22:
                px[x, y] = col_base
            elif shade > -0.56:
                px[x, y] = col_deep
            else:
                px[x, y] = col_outline

    rng = random.Random(seed * 101 + 7)
    for rel_x, y0, y1 in crack_specs:
        _draw_jagged_crack(
            px,
            width,
            height,
            left_edges,
            right_edges,
            centers,
            rel_x,
            y0,
            y1,
            rng,
            (crack_dark, crack_mid, crack_bright),
            col_outline,
        )


def build_cave_columns() -> Image.Image:
    """Capa 4 (320x240): dos columnas de roca separadas 160 px (NO idénticas),
    con arcos cóncavos asimétricos arriba, base ancha entre y=175..215 y
    grietas turquesa solo en el tramo central (y=100..160)."""
    width, height = 320, 240

    # 10 colores opacos (+ transparente = 11): 7 roca oscura morada + 3 turquesa grietas.
    palette: Tuple[RGBA, ...] = (
        (16, 16, 54, 255),    # col_outline
        (24, 22, 70, 255),    # col_deep
        (34, 28, 84, 255),    # col_base
        (48, 38, 102, 255),   # col_mid
        (68, 52, 124, 255),   # col_lit
        (94, 72, 148, 255),   # col_rim
        (124, 72, 152, 255),  # col_rim_pink
        (28, 92, 118, 255),   # crack_dark
        (38, 140, 156, 255),  # crack_mid
        (66, 190, 194, 255),  # crack_bright
    )

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # Columna A (centro x = 76): arco izquierdo más abierto, derecho más empinado; 3 trazos cortos en y=100..160.
    cracks_a = (
        (-0.24, 102, 138),
        (0.20, 116, 158),
        (-0.06, 134, 156),
    )
    _paint_cave_column(
        px,
        width,
        height,
        cx=76.0,
        shaft_half_w_l=16.5,
        shaft_half_w_r=18.0,
        top_flare_l=41.0,
        top_flare_r=34.0,
        top_exp_l=1.68,
        top_exp_r=1.92,
        bot_flare_l=34.0,
        bot_flare_r=27.0,
        bot_exp_l=1.52,
        bot_exp_r=1.72,
        sway_amp=2.6,
        seed=3831,
        palette=palette,
        crack_specs=cracks_a,
    )

    # Columna B (centro x = 236 = 76 + 160): arco derecho más amplio, 2 trazos fracturados en y=100..160.
    cracks_b = (
        (0.22, 104, 146),
        (-0.22, 118, 158),
    )
    _paint_cave_column(
        px,
        width,
        height,
        cx=236.0,
        shaft_half_w_l=18.5,
        shaft_half_w_r=17.5,
        top_flare_l=35.0,
        top_flare_r=42.0,
        top_exp_l=1.88,
        top_exp_r=1.64,
        bot_flare_l=29.0,
        bot_flare_r=36.0,
        bot_exp_l=1.68,
        bot_exp_r=1.48,
        sway_amp=-2.4,
        seed=3832,
        palette=palette,
        crack_specs=cracks_b,
    )

    return img


def _paint_ice_stalactite(
    px,
    width: int,
    height: int,
    slab_bot: Sequence[int],
    cx: float,
    length: int,
    half_w: float,
    skew: float,
    seed: int,
    palette: Tuple[RGBA, ...],
    is_back: bool = False,
) -> None:
    """Pinta una estalactita de hielo unida a la placa superior con base ancha,
    lado claro a la izquierda, lado oscuro a la derecha y punta blanca."""
    (
        ice_outline,
        ice_deep,
        ice_shadow,
        ice_mid,
        ice_light,
        ice_bright,
        ice_pale,
        ice_white,
    ) = palette

    base_y = slab_bot[int(round(cx)) % width]
    root_overlap = 5 if not is_back else 4
    y_top = max(5, base_y - root_overlap)
    y_end = min(height - 1, base_y + length)
    drop_span = max(1, y_end - base_y)

    for y in range(y_top, y_end + 1):
        if y <= base_y:
            # Raíz integrada dentro de la placa: ensancha hacia arriba sin corte.
            u_root = (base_y - y) / float(max(1, root_overlap))
            hw = half_w * (1.0 + 0.58 * (u_root ** 1.35))
            v = 0.0
        else:
            v = (y - base_y) / float(drop_span)
            # Base ancha que se estrecha con faceta cristalina hacia la punta.
            flare = 0.28 * ((1.0 - min(1.0, v / 0.24)) ** 1.8)
            if v < 0.38:
                taper = 1.0 - 0.24 * (v / 0.38)
            else:
                taper = 0.76 * ((1.0 - (v - 0.38) / 0.62) ** 0.92)
            # Pequeños escalones de hielo en la silueta.
            step = 0.05 * math.sin(v * math.pi * 4.5 + seed * 1.3)
            hw = half_w * max(0.0, taper + flare + step)
            if hw < 0.42 and y < y_end:
                hw = 0.45

        tip_x = cx + skew * v * length * 0.14
        x0 = int(math.floor(tip_x - hw))
        x1 = int(math.ceil(tip_x + hw))
        ridge_x = tip_x - hw * 0.18 + 0.55 * math.sin(y * 0.26 + seed)
        dist_tip = y_end - y

        for raw_x in range(x0, x1 + 1):
            x = raw_x % width
            if y == y_end and raw_x != int(round(tip_x)):
                continue

            # Dentro de la placa, fundir suavemente sin cortar la textura del hielo.
            if y < slab_bot[x]:
                if is_back:
                    continue
                edge_dist = min(raw_x - x0, x1 - raw_x)
                if edge_dist <= 0:
                    continue
                rel_r = (raw_x - ridge_x) / max(1.0, hw)
                depth_in = slab_bot[x] - y
                if depth_in >= 3 and edge_dist < 2:
                    continue
                if rel_r < -0.15:
                    px[x, y] = ice_bright if depth_in <= 2 else ice_light
                elif rel_r < 0.20:
                    px[x, y] = ice_light if depth_in <= 1 else ice_mid
                else:
                    px[x, y] = ice_mid if depth_in <= 2 else ice_shadow
                continue

            # En el filo justo donde se une a la placa, enlazar el brillo del borde.
            if y == slab_bot[x] and not is_back:
                if raw_x == x0 or raw_x == x0 + 1:
                    px[x, y] = ice_white
                    continue
                if raw_x == x1:
                    px[x, y] = ice_shadow
                    continue

            # Punta blanca (últimos 2..3 px).
            if dist_tip == 0:
                px[x, y] = ice_white if not is_back else ice_pale
                continue
            if dist_tip == 1:
                px[x, y] = ice_white if raw_x <= int(round(tip_x)) else ice_pale
                continue
            if dist_tip == 2 and not is_back and abs(raw_x - tip_x) <= 1.2:
                px[x, y] = ice_pale if raw_x <= int(round(tip_x)) else ice_bright
                continue

            rel = raw_x - ridge_x
            if is_back:
                if raw_x == x0:
                    px[x, y] = ice_light if v < 0.72 else ice_bright
                elif raw_x == x1:
                    px[x, y] = ice_outline if v < 0.78 else ice_deep
                elif rel <= 0.0:
                    px[x, y] = ice_mid if v < 0.50 else ice_light
                else:
                    px[x, y] = ice_shadow if v < 0.65 else ice_deep
                continue

            if raw_x == x0:
                px[x, y] = ice_pale if v < 0.65 else ice_white
            elif raw_x == x1:
                px[x, y] = ice_deep if v < 0.68 else ice_shadow
            elif rel <= 0.0:
                if abs(rel) <= 1.05 and 0.10 < v < 0.80:
                    px[x, y] = ice_white
                elif v < 0.25:
                    px[x, y] = ice_light if raw_x > x0 + 2 else ice_bright
                elif v < 0.68:
                    px[x, y] = ice_bright
                else:
                    px[x, y] = ice_pale
            else:
                if rel <= 1.25 and v < 0.60:
                    px[x, y] = ice_mid
                elif raw_x == x1 - 1 and v < 0.55:
                    px[x, y] = ice_shadow
                elif v < 0.72:
                    px[x, y] = ice_shadow if rel > hw * 0.45 else ice_mid
                else:
                    px[x, y] = ice_light


def build_cave_ceiling() -> Image.Image:
    """Capa 5 (320x72, y=0): capa continua de hielo del lago congelado vista
    desde abajo (18..26 px) con brillo arriba, vetas diagonales, filo inferior
    claro y estalactitas de hielo colgando de base ancha."""
    width, height = 320, 72

    # 8 colores opacos (+ transparente = 9): hielo azulado, celeste y blanco (sin lila).
    ice_outline: RGBA = (22, 60, 116, 255)
    ice_deep: RGBA = (36, 86, 152, 255)
    ice_shadow: RGBA = (54, 114, 180, 255)
    ice_mid: RGBA = (78, 146, 210, 255)
    ice_light: RGBA = (114, 182, 234, 255)
    ice_bright: RGBA = (156, 214, 248, 255)
    ice_pale: RGBA = (198, 236, 255, 255)
    ice_white: RGBA = (236, 250, 255, 255)

    palette = (
        ice_outline,
        ice_deep,
        ice_shadow,
        ice_mid,
        ice_light,
        ice_bright,
        ice_pale,
        ice_white,
    )

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # 1. Borde inferior irregular de la placa de hielo (18..26 px, continuo y sin reflejar mitades).
    # Salientes y hendiduras asimétricas de hielo fracturado para evitar una onda regular.
    bulges = (
        (24.0, 15.0, 20.0, 3.4),
        (68.0, 14.0, 18.0, -2.6),
        (124.0, 22.0, 17.0, 3.8),
        (174.0, 16.0, 22.0, -2.8),
        (218.0, 14.0, 24.0, 2.5),
        (264.0, 18.0, 14.0, -2.4),
        (300.0, 16.0, 18.0, 3.5),
    )
    slab_bot: list[int] = [21] * width
    for x in range(width):
        wave = act1._periodic_sum(
            x,
            width,
            (
                (1, 1.1, 0.4),
                (2, 1.5, 2.3),
                (3, 1.3, 4.7),
                (5, 1.0, 1.1),
                (11, 0.8, 3.2),
            ),
        )
        bump = 0.0
        for cx, wl, wr, amp in bulges:
            dx = act1._wrap_dist(x, cx, width)
            span = wl if dx < 0 else wr
            dist = abs(dx) / span
            if dist < 1.0:
                bump += amp * ((1.0 - dist) ** 1.35)
        crag = act1._periodic_sum(x, width, ((19, 0.75, 0.9), (31, 0.45, 2.6)))
        slab_bot[x] = max(18, min(26, int(round(21.2 + wave + bump + crag))))

    # 2. Cuerpo de la placa de hielo: brillo claro arriba, planos translúcidos y filo claro abajo.
    for x in range(width):
        bot = slab_bot[x]
        for y in range(bot + 1):
            v = y / float(bot)
            # Facetas cristalinas en diagonal a través del espesor del hielo.
            diag_a = act1._periodic_sum(
                x - int(round(y * 1.15)),
                width,
                ((4, 0.55, 0.7), (9, 0.35, 2.8), (17, 0.20, 4.9)),
            )
            diag_b = act1._periodic_sum(
                x + int(round(y * 0.70)),
                width,
                ((6, 0.45, 1.9), (13, 0.25, 3.4)),
            )
            facet = 0.65 * diag_a + 0.35 * diag_b

            # Filo claro de 1 px en el borde inferior de la placa.
            if y == bot:
                px[x, y] = ice_white if (facet > 0.15 or bot >= 23) else ice_pale
                continue

            # Banda de brillo superior (luz desde la superficie del lago congelado).
            if y == 0:
                px[x, y] = ice_white if facet > -0.25 else ice_pale
                continue
            if y == 1:
                px[x, y] = ice_white if facet > 0.20 else ice_pale
                continue
            if y <= 4:
                t_top = (y - 1) / 3.5 + 0.25 * (0.4 - facet)
                if t_top < act1._bayer_threshold(x, y):
                    px[x, y] = ice_pale
                else:
                    px[x, y] = ice_bright
                continue

            # Justo encima del filo inferior (2..3 px), sombra azulada para dar grosor al hielo.
            dist_bot = bot - y
            if dist_bot == 1:
                px[x, y] = ice_mid if facet > 0.22 else ice_shadow
                continue
            if dist_bot == 2:
                if facet > 0.35:
                    px[x, y] = ice_light
                elif facet > -0.15:
                    px[x, y] = ice_mid
                else:
                    px[x, y] = ice_shadow
                continue

            # Cuerpo interior con gradiente suave de celeste claro a azul medio.
            shade = (1.0 - v) * 0.82 + 0.34 * facet
            bayer = (act1._bayer_threshold(x, y) - 0.5) * 0.14
            s = shade + bayer
            if s > 0.78:
                px[x, y] = ice_pale
            elif s > 0.56:
                px[x, y] = ice_bright
            elif s > 0.34:
                px[x, y] = ice_light
            elif s > 0.12:
                px[x, y] = ice_mid
            else:
                px[x, y] = ice_shadow

    # 3. Vetas y grietas finas blancas en diagonal dentro de la placa (sin costura en 320 px).
    # Espaciado y largo irregulares (cortas, medianas y largas con leve quiebre).
    # (x0, y0, length_y, slope_dx_per_dy, bend_dx, bright_strength)
    veins = (
        (11.0, 2, 15, -1.15, 0.25, 1.0),
        (29.0, 6, 7, -0.80, -0.15, 0.75),
        (46.0, 3, 11, 0.90, 0.15, 0.8),
        (72.0, 2, 13, -1.05, -0.25, 0.95),
        (88.0, 8, 6, -0.75, 0.10, 0.7),
        (115.0, 2, 16, -1.20, 0.30, 1.0),
        (134.0, 5, 9, -0.85, -0.20, 0.85),
        (162.0, 3, 12, 0.85, -0.15, 0.8),
        (181.0, 7, 7, -0.95, 0.20, 0.75),
        (206.0, 2, 15, -1.00, -0.25, 0.95),
        (225.0, 5, 10, -1.15, 0.20, 0.85),
        (248.0, 3, 8, 0.95, 0.10, 0.7),
        (274.0, 2, 16, -1.15, -0.25, 1.0),
        (296.0, 6, 9, -0.85, 0.15, 0.85),
        (312.0, 3, 11, -1.05, -0.15, 0.9),
    )
    for x0, y0, span_y, slope, bend, strength in veins:
        prev_ix = int(round(x0))
        half_span = span_y * 0.5
        for step in range(span_y):
            y = y0 + step
            # Quiebre suave a mitad del trazo para aspecto de grieta en hielo.
            extra_bend = bend * max(0.0, step - half_span)
            fx = x0 + slope * step + extra_bend
            ix = int(round(fx))
            xs = (
                [ix]
                if abs(ix - prev_ix) <= 1
                else list(
                    range(
                        prev_ix,
                        ix + (1 if ix > prev_ix else -1),
                        1 if ix > prev_ix else -1,
                    )
                )
            )
            prev_ix = ix
            frac = step / float(max(1, span_y - 1))
            is_core = 0.15 <= frac <= 0.82 and strength >= 0.85
            for cx_px in xs:
                x = cx_px % width
                if y <= 1 or y >= slab_bot[x] - 1:
                    continue
                px[x, y] = ice_white if is_core else ice_pale
                # Sombra sutil de 1 px al lado de la grieta para dar profundidad.
                sx = (cx_px + 1) % width
                if y < slab_bot[sx] - 1 and px[sx, y] not in (ice_white, ice_pale):
                    px[sx, y] = ice_mid if px[sx, y] in (ice_bright, ice_light) else ice_shadow

    # 4. Estalactitas traseras en segundo plano (más cortas y sombreadas) dentro de los racimos.
    # (cx, length_desde_placa, half_w, skew, seed)
    back_stalactites = (
        (19.0, 22, 6.2, -0.14, 101),
        (40.0, 15, 4.8, 0.14, 102),
        (114.0, 27, 7.0, -0.12, 103),
        (140.0, 20, 5.6, 0.16, 104),
        (214.0, 21, 5.8, -0.15, 105),
        (292.0, 26, 6.8, -0.12, 106),
    )
    for cx, length, hw, skew, seed in back_stalactites:
        _paint_ice_stalactite(
            px, width, height, slab_bot, cx, length, hw, skew, seed, palette, is_back=True
        )

    # 5. Estalactitas principales en grupos asimétricos (largos 10..45 px) con tramos despejados.
    # Tramos sin estalactita grande: ~x 52..100 (sobre arco columna A), ~x 156..202, ~x 238..278.
    front_stalactites = (
        # Grupo 1 (mediano-grande)
        (11.0, 19, 5.2, -0.10, 201),
        (28.0, 39, 7.4, 0.08, 202),
        (44.0, 12, 3.8, 0.16, 203),
        # Corta aislada en tramo despejado
        (79.0, 10, 3.6, -0.10, 204),
        # Grupo 2 (el más cargado y largo)
        (106.0, 16, 4.6, -0.12, 205),
        (124.0, 45, 8.2, 0.07, 206),
        (142.0, 28, 6.2, 0.12, 207),
        (154.0, 13, 3.8, 0.15, 208),
        # Grupo 3 (más ligero, estalactitas medianas)
        (206.0, 24, 5.6, -0.11, 209),
        (222.0, 33, 6.6, 0.09, 210),
        (235.0, 13, 4.0, 0.14, 211),
        # Corta aislada en tramo despejado
        (260.0, 11, 3.6, -0.08, 212),
        # Grupo 4 (grande hacia el cierre del tile)
        (284.0, 17, 4.8, -0.10, 213),
        (300.0, 43, 7.8, 0.08, 214),
    )
    for cx, length, hw, skew, seed in front_stalactites:
        _paint_ice_stalactite(
            px, width, height, slab_bot, cx, length, hw, skew, seed, palette, is_back=False
        )

    return img


def build_cave_floor() -> Image.Image:
    """Capa 6 (320x48, y=192): suelo oscuro con puntas de roca de formas
    variadas, que continúa hacia abajo con su color sólido."""
    width, height = 320, 48

    # 7 colores opacos (+ transparente = 8): base índigo-morado muy oscura + aristas lila.
    floor_solid: RGBA = (24, 20, 68, 255)
    rock_deep: RGBA = (30, 24, 78, 255)
    rock_mid: RGBA = (42, 32, 94, 255)
    rock_lit: RGBA = (58, 44, 114, 255)
    rock_hi: RGBA = (82, 62, 138, 255)
    rock_rim: RGBA = (112, 86, 162, 255)
    rock_outline: RGBA = (16, 14, 52, 255)

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # Mezcla de promontorios rocosos anchos y puntas más agudas (sin diente de sierra).
    # (cx, wl, wr, y_cima, exponente)
    peaks = (
        (16.0, 22.0, 18.0, 9.0, 1.35),
        (48.0, 14.0, 18.0, 15.0, 0.95),
        (78.0, 24.0, 20.0, 3.0, 1.20),
        (114.0, 18.0, 22.0, 12.0, 0.90),
        (146.0, 16.0, 14.0, 6.0, 1.35),
        (176.0, 22.0, 20.0, 14.0, 0.85),
        (210.0, 18.0, 22.0, 5.0, 1.25),
        (246.0, 24.0, 18.0, 2.0, 1.15),
        (282.0, 16.0, 20.0, 13.0, 0.95),
        (308.0, 16.0, 15.0, 8.0, 1.30),
    )

    solid_start_y = 35

    for x in range(width):
        best_y = 22.0 + act1._periodic_sum(
            x, width, ((3, 2.0, 0.6), (8, 1.1, 2.5))
        )
        best_rel = 0.0
        best_peak_h = 0.0

        for cx, wl, wr, y_peak, exp in peaks:
            dx = act1._wrap_dist(x, cx, width)
            span = wl if dx < 0 else wr
            dist = abs(dx) / span
            if dist < 1.0:
                profile = (1.0 - dist) ** exp
                cand = 23.0 - (23.0 - y_peak) * profile
                if cand < best_y:
                    best_y = cand
                    best_rel = dx / span
                    best_peak_h = 23.0 - y_peak

        crag = act1._periodic_sum(x, width, ((17, 0.9, 1.2), (29, 0.6, 3.8)))
        top_y = max(2, min(24, int(round(best_y + crag))))

        for y in range(top_y, height):
            if y >= solid_start_y:
                px[x, y] = floor_solid
                continue

            depth = y - top_y
            if y >= 27:
                fade = (y - 27) / float(solid_start_y - 27)
                if fade > act1._bayer_threshold(x, y):
                    px[x, y] = floor_solid
                    continue

            facet = act1._periodic_sum(
                x - int(y * 0.55), width, ((11, 0.6, 0.7), (23, 0.4, 2.4))
            )

            if depth == 0:
                if best_peak_h > 11.0 and best_rel < 0.15:
                    px[x, y] = rock_rim
                elif best_rel < 0.25:
                    px[x, y] = rock_hi
                else:
                    px[x, y] = rock_lit
            elif depth <= 2:
                if best_rel < -0.05:
                    px[x, y] = rock_hi if facet > -0.15 else rock_lit
                elif best_rel < 0.25:
                    px[x, y] = rock_lit if facet > 0.1 else rock_mid
                else:
                    px[x, y] = rock_deep
            else:
                if best_rel < -0.10 and depth < 12:
                    px[x, y] = rock_lit if facet > 0.15 else rock_mid
                elif best_rel < 0.15 and depth < 10:
                    px[x, y] = rock_mid if facet > 0.0 else rock_deep
                elif facet < -0.45 and depth < 14:
                    px[x, y] = rock_outline
                else:
                    px[x, y] = rock_deep if depth < 14 else floor_solid

    return img


def generate_layers(out_dir: Path = DEFAULT_OUT_DIR) -> dict[str, Image.Image]:
    """Genera las ocho capas de la caverna del Acto 2 y las guarda en ``out_dir``."""
    layers = {
        "act2_cave_back.png": build_cave_back(),
        "act2_cave_far.png": build_cave_far(),
        "act2_cave_rocks_far.png": build_cave_rocks_far(),
        "act2_cave_rocks_mid.png": build_cave_rocks_mid(),
        "act2_cave_ceiling_far.png": build_cave_ceiling_far(),
        "act2_cave_columns.png": build_cave_columns(),
        "act2_cave_ceiling.png": build_cave_ceiling(),
        "act2_cave_floor.png": build_cave_floor(),
    }
    out_dir.mkdir(parents=True, exist_ok=True)
    for filename, img in layers.items():
        img.save(out_dir / filename, format="PNG")
    return layers


def compose_view(
    layers: dict[str, Image.Image], view_w: int, view_h: int = 240
) -> Image.Image:
    """Compone las ocho capas 1:1 repitiéndolas en horizontal a ``view_w`` x ``view_h``."""
    canvas = Image.new("RGBA", (view_w, view_h), (0, 0, 0, 255))
    for filename, y_pos, x_offset in LAYER_LAYOUT:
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
        description="Genera las capas pixel art de la caverna submarina de Peak Panic Acto 2."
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
    layers = generate_layers(args.out_dir)
    if args.hoja is not None:
        args.hoja.parent.mkdir(parents=True, exist_ok=True)
        sheet = build_comparison_sheet(layers)
        sheet.save(args.hoja, format="PNG")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
