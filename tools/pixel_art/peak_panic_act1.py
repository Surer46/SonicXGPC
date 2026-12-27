#!/usr/bin/env python3
"""Genera la muestra del fondo nuevo de Peak Panic Acto 1 por capas (A371).

Produce siete capas PNG en pixel art 1:1 sin costura horizontal bajo
``port/assets/peak_panic/parallax/`` y, opcionalmente, una hoja de comparación
con las capas compuestas a 427x240 y 576x240 (sin escalar).

Uso:
  python -I -B tools/pixel_art/peak_panic_act1.py
  python -I -B tools/pixel_art/peak_panic_act1.py --hoja .scratch/peak_panic_act1.png
"""

from __future__ import annotations

import argparse
import math
import random
from pathlib import Path
from typing import Sequence, Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT_DIR = REPO_ROOT / "port" / "assets" / "peak_panic" / "parallax"

# Matriz Bayer 4x4 normalizada a 0..15 para tramado ordenado sin alfa parcial.
BAYER4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)

# Posiciones verticales (en píxeles de juego, pantalla de 240 px de alto) y
# desfases horizontales de muestra para la hoja de composición.
# Cada fila de rocas solapa 10 px con el degradado magenta de la anterior para
# que el brillo magenta asome justo en los valles entre peñascos, sin huecos.
LAYER_LAYOUT = (
    ("act1_sky.png", 0, 0),
    ("act1_aurora.png", 0, 0),
    ("act1_mountains.png", 62, 0),
    ("act1_rocks_far.png", 124, 0),
    ("act1_rocks_mid.png", 154, 52),
    ("act1_pines.png", 164, 0),
    ("act1_rocks_near.png", 192, 106),
)


def _bayer_threshold(x: int, y: int) -> float:
    return (BAYER4[y & 3][x & 3] + 0.5) / 16.0


def _dither_band(
    x: int,
    y: int,
    t: float,
    palette: Sequence[RGBA],
) -> RGBA:
    """Elige un color de ``palette`` según ``t`` en [0, 1] usando Bayer 4x4."""
    if t <= 0.0:
        return palette[0]
    if t >= 1.0:
        return palette[-1]
    scaled = t * (len(palette) - 1)
    idx = int(scaled)
    frac = scaled - idx
    if idx >= len(palette) - 1:
        return palette[-1]
    return palette[idx + 1] if frac > _bayer_threshold(x, y) else palette[idx]


def _periodic_sum(
    x: int,
    width: int,
    harmonics: Sequence[Tuple[int, float, float]],
) -> float:
    """Suma de senoides con periodo exacto ``width``."""
    theta = 2.0 * math.pi * (x % width) / width
    total = 0.0
    for freq, amp, phase in harmonics:
        total += amp * math.sin(freq * theta + phase)
    return total


def _wrap_dist(x: int, center: float, width: int) -> float:
    """Distancia con signo en un dominio periódico [0, width)."""
    d = (x - center) % width
    if d > width * 0.5:
        d -= width
    return d


def build_sky() -> Image.Image:
    """Capa 1: cielo nocturno 512x240 opaco con degradado, horizonte (y~96) y estrellas."""
    width, height = 512, 240
    # 9 tonos de degradado + 2 de estrellas = 11 colores opacos.
    sky_grad: Tuple[RGBA, ...] = (
        (2, 2, 68, 255),
        (8, 4, 84, 255),
        (20, 4, 102, 255),
        (38, 4, 116, 255),
        (60, 4, 128, 255),
        (84, 4, 136, 255),
        (108, 6, 140, 255),
        (134, 10, 144, 255),
        (164, 18, 148, 255),
    )
    star_dim: RGBA = (164, 174, 236, 255)
    star_bright: RGBA = (246, 248, 255, 255)

    img = Image.new("RGBA", (width, height), sky_grad[0])
    px = img.load()

    # Degradado vertical: azul noche profundo arriba, morado al centro,
    # magenta con tramado en el horizonte (y ~ 96).
    for y in range(height):
        if y <= 14:
            t = 0.04 * (y / 14.0)
        elif y <= 96:
            t = 0.04 + 0.96 * (((y - 14) / 82.0) ** 1.12)
        elif y <= 130:
            t = 1.0 - 0.55 * ((y - 96) / 34.0)
        else:
            t = 0.45 - 0.25 * ((y - 130) / float(height - 130))
        for x in range(width):
            px[x, y] = _dither_band(x, y, t, sky_grad)

    rng = random.Random(37101)

    # Estrellas de 1 px (más densas arriba, decrecen hacia el horizonte).
    for _ in range(230):
        sx = rng.randrange(width)
        sy = int((rng.random() ** 1.22) * 92) + 1
        px[sx, sy] = star_bright if rng.random() < 0.42 else star_dim

    # Estrellas de cruz 3x3.
    cross_positions: list[Tuple[int, int]] = []
    for _ in range(54):
        sx = rng.randrange(width)
        sy = int((rng.random() ** 1.12) * 86) + 3
        if any(
            abs(_wrap_dist(sx, cx, width)) < 11 and abs(sy - cy) < 8
            for cx, cy in cross_positions
        ):
            continue
        cross_positions.append((sx, sy))
        px[sx, sy] = star_bright
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny = sy + dy
            if 0 <= ny < 95:
                px[(sx + dx) % width, ny] = star_dim

    # Estrellas de cruz destacada 5x5.
    for _ in range(14):
        sx = rng.randrange(width)
        sy = rng.randrange(5, 64)
        if any(
            abs(_wrap_dist(sx, cx, width)) < 22 and abs(sy - cy) < 11
            for cx, cy in cross_positions
        ):
            continue
        cross_positions.append((sx, sy))
        px[sx, sy] = star_bright
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny = sy + dy
            if 0 <= ny < 92:
                px[(sx + dx) % width, ny] = star_bright
        for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
            ny = sy + dy
            if 0 <= ny < 92:
                px[(sx + dx) % width, ny] = star_dim

    return img


def build_aurora() -> Image.Image:
    """Capa 2: 4 cintas de aurora magenta y turquesa (1024x80), rayos finos y tramado."""
    width, height = 1024, 80
    # 8 colores opacos (+ transparente = 9).
    teal_dark: RGBA = (40, 102, 160, 255)
    teal_mid: RGBA = (52, 162, 184, 255)
    teal_bright: RGBA = (92, 224, 214, 255)
    violet_mid: RGBA = (86, 34, 152, 255)
    mag_dark: RGBA = (130, 24, 150, 255)
    mag_mid: RGBA = (176, 34, 160, 255)
    mag_bright: RGBA = (218, 68, 188, 255)
    mag_peak: RGBA = (244, 146, 226, 255)

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # 4 cintas asimétricas que cubren los 1024 px sin costura y se mantienen
    # limpias sobre la cordillera.
    # (cx, half_w, y_base, slope, arch, ray_h, teal_bias, phase)
    ribbons = (
        (134.0, 72.0, 48.0, 0.12, -9.0, 23.0, 0.14, 0.4),
        (344.0, 112.0, 39.0, -0.18, 15.0, 36.0, 0.72, 1.8),
        (652.0, 130.0, 42.0, 0.11, -14.0, 34.0, 0.58, 3.5),
        (916.0, 118.0, 40.0, -0.10, 13.0, 30.0, 0.64, 4.9),
    )

    best_alpha = [[0.0] * width for _ in range(height)]
    best_teal = [[0.0] * width for _ in range(height)]
    best_edge = [[0.0] * width for _ in range(height)]

    for cx, half_w, y_base, slope, arch, ray_h, teal_bias, phase in ribbons:
        for x in range(width):
            dx = _wrap_dist(x, cx, width)
            if abs(dx) > half_w:
                continue
            u = dx / half_w
            env = math.cos(u * math.pi * 0.5)
            env = env * env

            spine_y = (
                y_base
                + slope * dx
                + arch * math.sin(u * math.pi * 1.15 + phase * 0.35)
                + 2.5 * math.sin(u * math.pi * 3.0 + phase)
            )
            spine_y = min(64.0, spine_y)

            # Rayos verticales finos (estriación de 1-2 px propia de cortina polar).
            streak = (
                0.45
                + 0.30 * math.sin(x * 1.57 + phase)
                + 0.25 * math.sin(x * 2.71 + phase * 1.9)
            )
            local_h = ray_h * (0.42 + 0.58 * env) * (0.65 + 0.50 * streak)

            teal_along = max(
                0.0,
                min(1.0, teal_bias + 0.38 * math.sin(u * math.pi * 1.4 - 0.6)),
            )

            y_top = max(0, int(math.floor(spine_y - local_h)))
            y_bot = min(height - 1, int(math.ceil(spine_y + 3.0)))
            for y in range(y_top, y_bot + 1):
                dy = spine_y - y
                if dy < -2.6 or dy > local_h:
                    continue
                if dy < 0.0:
                    vert = max(0.0, 1.0 + dy / 2.6)
                    edge = vert
                else:
                    v = dy / max(1.0, local_h)
                    vert = (1.0 - v) ** 1.30
                    edge = max(0.0, 1.0 - dy / 6.5)

                strength = env * vert * (0.58 + 0.55 * streak)
                if strength > best_alpha[y][x]:
                    best_alpha[y][x] = strength
                    best_teal[y][x] = teal_along * (0.30 + 0.70 * edge)
                    best_edge[y][x] = edge * env

    for y in range(height):
        for x in range(width):
            a = best_alpha[y][x]
            if a <= 0.10:
                continue
            if a < _bayer_threshold(x, y) * 0.94:
                continue
            teal_w = best_teal[y][x]
            edge_w = best_edge[y][x]
            if teal_w > 0.44 + 0.14 * (_bayer_threshold(x, y) - 0.5):
                if edge_w > 0.60:
                    px[x, y] = teal_bright
                elif edge_w > 0.32:
                    px[x, y] = teal_mid
                else:
                    px[x, y] = teal_dark
            else:
                if edge_w > 0.74 and a > 0.78:
                    px[x, y] = mag_peak
                elif a > 0.60:
                    px[x, y] = mag_bright
                elif a > 0.38:
                    px[x, y] = mag_mid
                elif a > 0.22:
                    px[x, y] = mag_dark
                else:
                    px[x, y] = violet_mid

    return img


def _paint_mountain_peak(
    px,
    width: int,
    height: int,
    cx: float,
    peak_h: float,
    wl: float,
    wr: float,
    skew: float,
    seed: int,
    palette: Tuple[RGBA, ...],
) -> None:
    """Pinta un pico alpino completo en orden de pintor (sin cortes entre picos)."""
    (
        rock_deep,
        rock_base,
        rock_dark,
        rock_mid,
        slope_violet,
        slope_lit,
        snow_shade,
        snow_mid,
        snow_bright,
        snow_peak,
    ) = palette

    base_y = height - 8
    top_peak_y = max(2, int(round(height - peak_h)))
    peak_span_y = max(1, base_y - top_peak_y)

    x_min = int(math.floor(cx - wl))
    x_max = int(math.ceil(cx + wr))

    for raw_x in range(x_min, x_max + 1):
        x = raw_x % width
        dx = raw_x - cx
        span = wl if dx < 0 else wr
        dist = abs(dx) / span
        if dist >= 1.0:
            continue

        crag = (
            1.6 * math.sin(dx * 0.27 + seed * 1.3)
            + 0.9 * math.sin(dx * 0.61 + seed * 2.7)
        )
        profile = (1.0 - dist) ** 1.24
        y_top = int(round(base_y - (base_y - top_peak_y) * profile + crag * (1.0 - dist * 0.4)))
        y_top = max(2, min(base_y, y_top))

        for y in range(y_top, height):
            if y >= base_y:
                px[x, y] = rock_base
                continue

            depth_from_peak = y - top_peak_y
            depth_from_edge = y - y_top
            v_frac = depth_from_peak / float(peak_span_y)

            ridge_x = (
                skew * depth_from_peak * 0.42
                + 4.0 * math.sin(depth_from_peak * 0.14 + seed * 1.1)
                + 1.8 * math.sin(depth_from_peak * 0.35 + seed * 2.3)
            )
            rel_x = dx - ridge_x

            gully_l = (
                math.sin((dx + depth_from_peak * 0.72) * 0.24 + seed * 0.9)
                + 0.5 * math.sin((dx + depth_from_peak * 1.15) * 0.47 + seed * 2.1)
            )
            gully_r = (
                math.sin((dx - depth_from_peak * 0.78) * 0.28 + seed * 1.7)
                + 0.5 * math.sin((dx - depth_from_peak * 1.10) * 0.53 + seed * 0.5)
            )

            # Transición suave hacia rock_base en los últimos 6 px sobre base_y.
            if y >= base_y - 6:
                base_fade = (y - (base_y - 6)) / 6.0
                if base_fade > _bayer_threshold(x, y):
                    px[x, y] = rock_base
                    continue

            if rel_x <= 0.0:
                snow_reach = 0.76 - 0.14 * dist + 0.10 * gully_l
                if v_frac < snow_reach:
                    lit = 1.0 - (v_frac / max(0.18, snow_reach)) * 0.78
                    if depth_from_edge <= 3 or abs(rel_x) <= 3.5:
                        lit += 0.24
                    if gully_l < -0.78 and depth_from_edge > 4:
                        px[x, y] = rock_mid if v_frac > 0.35 else slope_violet
                        continue
                    lit += 0.18 * gully_l
                    if lit > 0.84:
                        px[x, y] = snow_peak
                    elif lit > 0.62:
                        px[x, y] = snow_bright
                    elif lit > 0.40:
                        px[x, y] = snow_mid
                    elif lit > 0.20:
                        px[x, y] = snow_shade
                    else:
                        px[x, y] = slope_lit
                else:
                    fade = (v_frac - snow_reach) / max(0.14, 1.0 - snow_reach)
                    t = max(0.0, min(1.0, fade + 0.16 * gully_l))
                    px[x, y] = _dither_band(
                        x, y, t, (slope_lit, slope_violet, rock_mid, rock_dark, rock_base)
                    )
            else:
                if rel_x <= 2.4 and v_frac < 0.50:
                    px[x, y] = snow_shade if v_frac < 0.26 else slope_lit
                elif gully_r > 0.68 and v_frac < 0.62:
                    px[x, y] = snow_shade if v_frac < 0.30 else slope_violet
                elif gully_r > 0.22 and v_frac < 0.78:
                    px[x, y] = rock_mid if gully_r > 0.46 else rock_dark
                elif depth_from_edge <= 2 and v_frac < 0.40:
                    px[x, y] = slope_violet
                else:
                    px[x, y] = rock_deep if (gully_r < -0.35 and v_frac < 0.75) else rock_base


def build_mountains() -> Image.Image:
    """Capa 3: cordillera 1024x72 con pico alto protagonista y varios menores."""
    width, height = 1024, 72
    palette: Tuple[RGBA, ...] = (
        (24, 8, 72, 255),     # rock_deep
        (34, 12, 86, 255),    # rock_base
        (48, 18, 104, 255),   # rock_dark
        (66, 28, 122, 255),   # rock_mid
        (90, 44, 144, 255),   # slope_violet
        (120, 68, 168, 255),  # slope_lit
        (152, 100, 194, 255), # snow_shade
        (186, 138, 218, 255), # snow_mid
        (218, 178, 236, 255), # snow_bright
        (240, 218, 248, 255), # snow_peak
    )
    rock_base = palette[1]

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()

    # Base continua ondulada para que los valles nunca queden abiertos.
    for x in range(width):
        valley_top = height - 18 + int(
            round(3.0 * _periodic_sum(x, width, ((7, 0.7, 0.3), (17, 0.3, 1.9))))
        )
        for y in range(valley_top, height):
            px[x, y] = rock_base

    # Picos traseros primero.
    back_peaks = (
        (118.0, 40.0, 54.0, 58.0, -0.06, 1),
        (264.0, 45.0, 50.0, 64.0, 0.08, 2),
        (446.0, 39.0, 54.0, 58.0, -0.05, 3),
        (642.0, 43.0, 56.0, 60.0, 0.07, 4),
        (826.0, 42.0, 54.0, 62.0, -0.06, 5),
        (972.0, 38.0, 52.0, 56.0, 0.05, 6),
    )
    for cx, ph, wl, wr, skew, seed in back_peaks:
        _paint_mountain_peak(px, width, height, cx, ph, wl, wr, skew, seed, palette)

    # Picos principales encima (sin costuras verticales).
    front_peaks = (
        (34.0, 49.0, 58.0, 66.0, 0.08, 11),
        (346.0, 50.0, 66.0, 74.0, 0.10, 12),
        (548.0, 53.0, 68.0, 74.0, 0.09, 13),
        (736.0, 55.0, 70.0, 76.0, 0.11, 14),
        (912.0, 48.0, 62.0, 68.0, 0.07, 15),
        # Pico alto protagonista centrado en la vista 427 del boceto.
        (202.0, 69.0, 82.0, 88.0, 0.14, 16),
    )
    for cx, ph, wl, wr, skew, seed in front_peaks:
        _paint_mountain_peak(px, width, height, cx, ph, wl, wr, skew, seed, palette)

    return img


def _rock_row_geometry() -> Tuple[list[int], list[float], list[int]]:
    """Silueta y relieve compartidos (160 px) para las tres filas de rocas.

    Cimas en y=1..5 y valles en y=9..10 para que el solape de 10 px entre filas
    cubra todos los valles con el degradado magenta de la fila anterior.
    """
    width = 160
    # 3 grupos de peñascos redondeados con valles claros entre ellos.
    # (cx, semiancho, y_cima, altura_domo)
    shapes = (
        # Grupo A (x ~ 0..48)
        (10.0, 11.0, 6.0, 8.0),
        (24.0, 13.5, 2.0, 12.0),
        (39.0, 10.5, 5.0, 9.0),
        # Grupo B (x ~ 58..98)
        (68.0, 13.0, 2.0, 12.0),
        (85.0, 11.5, 5.0, 9.0),
        # Grupo C (x ~ 108..154)
        (117.0, 11.0, 5.0, 9.0),
        (132.0, 14.0, 1.0, 13.0),
        (147.0, 10.5, 6.0, 8.0),
    )

    top_y = [10] * width
    rel_pos = [0.0] * width
    shape_id = [0] * width

    for x in range(width):
        # Valles en y = 9..10 (garantiza que los 10 px de solape cubren el 100%).
        best_y = 9.8 + 0.5 * _periodic_sum(x, width, ((3, 0.6, 0.5), (9, 0.4, 1.4)))
        best_rel = 0.25
        best_id = -1
        for idx, (cx, rw, y_peak, h_dome) in enumerate(shapes):
            dx = _wrap_dist(x, cx, width)
            u = dx / rw
            if abs(u) < 1.0:
                curve = (1.0 - abs(u) ** 2.2) ** 0.56
                y_val = (y_peak + h_dome) - h_dome * curve
                if y_val < best_y:
                    best_y = y_val
                    best_rel = u
                    best_id = idx
        crag = round(0.6 * _periodic_sum(x, width, ((11, 0.7, 0.3), (23, 0.3, 1.9))))
        top_y[x] = max(1, min(10, int(round(best_y)) + crag))
        rel_pos[x] = best_rel
        shape_id[x] = best_id

    return top_y, rel_pos, shape_id


def _build_rock_layer(
    height: int,
    rock_palette: Sequence[RGBA],
    mist_palette: Sequence[RGBA],
    mist_start_y: int,
) -> Image.Image:
    """Construye una fila de rocas de 160x``height`` con la silueta común."""
    width = 160
    top_y, rel_pos, shape_id = _rock_row_geometry()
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
                    px[x, y] = _dither_band(x, y, t, mist_palette)
                continue

            if sid < 0 or depth >= 17:
                px[x, y] = base_col
                continue

            # Relieve redondeado con luz por la izquierda y caída suave a base_col.
            groove = math.sin(u * math.pi * 2.2 + sid * 1.3 + depth * 0.18)
            light = (-u * 0.68 + 0.30) * max(0.0, 1.0 - depth / 17.5)
            if depth <= 2 and u < 0.22:
                light += 0.34
            light += 0.12 * groove
            # Pequeño tramado al pie del peñasco para fundir con base_col.
            if depth >= 12:
                light -= 0.16 * _bayer_threshold(x, y)

            if light > 0.72:
                px[x, y] = rock_palette[4]
            elif light > 0.45:
                px[x, y] = rock_palette[3]
            elif light > 0.22:
                px[x, y] = rock_palette[2]
            elif light > 0.03:
                px[x, y] = rock_palette[1]
            else:
                px[x, y] = base_col

    return img


def build_rocks_far() -> Image.Image:
    """Capa 4a: fila lejana de rocas 160x40, oscura con degradado magenta abajo."""
    rock_palette: Tuple[RGBA, ...] = (
        (34, 12, 86, 255),
        (54, 24, 108, 255),
        (80, 44, 132, 255),
        (114, 72, 160, 255),
        (148, 104, 188, 255),
    )
    mist_palette: Tuple[RGBA, ...] = (
        (34, 12, 86, 255),
        (66, 12, 110, 255),
        (114, 14, 128, 255),
        (168, 22, 140, 255),
        (220, 42, 152, 255),
    )
    return _build_rock_layer(40, rock_palette, mist_palette, mist_start_y=21)


def build_rocks_mid() -> Image.Image:
    """Capa 4b: fila media de rocas 160x48, morado-magenta con degradado rosa abajo."""
    rock_palette: Tuple[RGBA, ...] = (
        (72, 12, 102, 255),
        (104, 28, 128, 255),
        (146, 56, 158, 255),
        (196, 104, 188, 255),
        (240, 160, 216, 255),
    )
    mist_palette: Tuple[RGBA, ...] = (
        (72, 12, 102, 255),
        (114, 24, 124, 255),
        (168, 38, 144, 255),
        (220, 52, 156, 255),
        (244, 84, 178, 255),
    )
    return _build_rock_layer(48, rock_palette, mist_palette, mist_start_y=29)


def build_rocks_near() -> Image.Image:
    """Capa 4c: fila cercana de rocas 160x48, más clara hacia el primer plano."""
    rock_palette: Tuple[RGBA, ...] = (
        (128, 36, 130, 255),
        (156, 56, 150, 255),
        (188, 86, 174, 255),
        (220, 132, 202, 255),
        (248, 188, 228, 255),
    )
    base_palette: Tuple[RGBA, ...] = (
        (128, 36, 130, 255),
        (116, 30, 122, 255),
    )
    return _build_rock_layer(48, rock_palette, base_palette, mist_start_y=32)


def _draw_pine_tree(
    px,
    width: int,
    height: int,
    cx: int,
    top_y: int,
    tree_h: int,
    base_half_w: int,
    colors: Tuple[RGBA, RGBA, RGBA, RGBA],
) -> None:
    """Dibuja un pino pixel-art por pisos serrados con envolvimiento modulo ``width``."""
    dark, mid, lit, tip = colors
    tiers = max(4, tree_h // 5)
    for dy in range(tree_h):
        y = top_y + dy
        if y < 0 or y >= height:
            continue
        frac = dy / max(1.0, float(tree_h - 1))
        tier_pos = (frac * tiers) % 1.0
        saw = 0.52 + 0.58 * tier_pos
        half_w = max(0, int(round(base_half_w * (0.10 + 0.90 * frac) * saw)))
        if dy == 0:
            px[cx % width, y] = tip
            continue
        if dy == 1:
            px[cx % width, y] = lit
            px[(cx - 1) % width, y] = mid
            continue
        for dx in range(-half_w, half_w + 1):
            x = (cx + dx) % width
            if abs(dx) == half_w and tier_pos < 0.30 and half_w > 2:
                continue
            if dx < 0 and (dx <= -half_w + 1 or tier_pos > 0.72):
                col = tip if (dx == -half_w and frac < 0.70) else lit
            elif dx <= 0:
                col = mid
            elif dx == half_w and tier_pos > 0.76:
                col = mid
            else:
                col = dark
            px[x, y] = col


def build_pines() -> Image.Image:
    """Capa 5: bosque de pinos 512x40 entre la fila media y la cercana."""
    width, height = 512, 40
    # 7 colores opacos (+ transparente = 8), tonos morado-ciruela acordes al boceto.
    back_dark: RGBA = (54, 10, 86, 255)
    back_mid: RGBA = (78, 18, 106, 255)
    back_lit: RGBA = (104, 30, 126, 255)
    front_dark: RGBA = (86, 20, 110, 255)
    front_mid: RGBA = (122, 38, 138, 255)
    front_lit: RGBA = (158, 62, 160, 255)
    front_tip: RGBA = (192, 96, 184, 255)

    img = Image.new("RGBA", (width, height), TRANSPARENT)
    px = img.load()
    rng = random.Random(37105)

    # Hilera trasera (más alta y oscura, deja ver la neblina magenta por debajo).
    x_cursor = 5
    while x_cursor < width:
        tree_h = rng.randint(19, 30)
        half_w = rng.randint(5, 8)
        top_y = (height - 5) - tree_h
        _draw_pine_tree(
            px, width, height, x_cursor, top_y, tree_h, half_w,
            (back_dark, back_mid, back_lit, back_lit),
        )
        x_cursor += rng.randint(10, 16)

    # Hilera delantera (ramas más definidas con toques lavanda-magenta).
    x_cursor = 12
    while x_cursor < width:
        tree_h = rng.randint(16, 26)
        half_w = rng.randint(6, 9)
        top_y = (height - 3) - tree_h
        _draw_pine_tree(
            px, width, height, x_cursor, top_y, tree_h, half_w,
            (front_dark, front_mid, front_lit, front_tip),
        )
        x_cursor += rng.randint(13, 21)

    return img


def generate_layers(out_dir: Path = DEFAULT_OUT_DIR) -> dict[str, Image.Image]:
    """Genera todas las capas y las guarda en ``out_dir``."""
    layers = {
        "act1_sky.png": build_sky(),
        "act1_aurora.png": build_aurora(),
        "act1_mountains.png": build_mountains(),
        "act1_rocks_far.png": build_rocks_far(),
        "act1_rocks_mid.png": build_rocks_mid(),
        "act1_pines.png": build_pines(),
        "act1_rocks_near.png": build_rocks_near(),
    }
    out_dir.mkdir(parents=True, exist_ok=True)
    for filename, img in layers.items():
        img.save(out_dir / filename, format="PNG")
    return layers


def compose_view(layers: dict[str, Image.Image], view_w: int, view_h: int = 240) -> Image.Image:
    """Compone las capas 1:1 repitiéndolas en horizontal a ``view_w`` x ``view_h``."""
    canvas = Image.new("RGBA", (view_w, view_h), (0, 0, 0, 255))
    for filename, y_pos, x_offset in LAYER_LAYOUT:
        layer = layers[filename]
        lw = layer.width
        start_x = -(x_offset % lw)
        x = start_x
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
        description="Genera las capas pixel art del fondo nuevo de Peak Panic Acto 1."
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
