#!/usr/bin/env python3
"""Boton tactil de cambio con Tails hecho bola (A302, A316), a 1x y en alta definicion.

La bola es la de la animacion 7 de PlayerSkin_Tails (objeto 385) y las dos colas,
las de la animacion 7 de PlayerSkin_Tails'Tails (objeto 325): naranjas junto a la
bola y con la punta blanca. Van redibujadas para que se lean dentro de un boton
de 32x32, con sus mismos colores. El boton es el vacio de siempre: a 1x,
vacio[_pulsado].png de port/assets/ui/tactil; en HD, el de touch_hd.

Escribe cambio_bola_tails[_pulsado].png en port/assets/ui/tactil y en
port/assets/ui/tactil_hd, y en esta ultima piezas_personajes.json.

Uso:
  python -I -B tools/pixel_art/tails_ball.py
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import List, Sequence, Tuple

from PIL import Image

sys.path.append(str(Path(__file__).resolve().parent))

import touch_hd  # noqa: E402

PIXEL_DIR = touch_hd.REPO_ROOT / "port" / "assets" / "ui" / "tactil"
HD_DIR = touch_hd.SALIDA_POR_DEFECTO
NOMBRE = "cambio_bola_tails"
LADO = 32

# Pelaje de la bola (de oscuro a claro, con su destello) y colores de las colas:
# borde y naranjas junto a la bola, borde y blancos en la punta.
COLORES = {
    "K": "4a2206",
    "d": "804800",
    "s": "b86800",
    "m": "e08000",
    "l": "e8a808",
    "w": "f8f8f0",
    "e": "804010",
    "g": "e08000",
    "h": "e0a000",
    "j": "e8c870",
    "b": "606080",
    "a": "a0a0c0",
    "c": "e0e0e0",
    "i": "f8f8f8",
}

# Cola de arriba y bola; la cola de abajo es el espejo de la de arriba. La bola
# se pinta encima de las colas.
COLA = (
    ".bbbbb.........",
    ".biiiicbb......",
    "..biiiiicjj....",
    "..baiiicjhhe...",
    "...baicjhhhhe..",
    "....baejhhhhge.",
    ".....beghhhggge",
    ".......eegggge.",
    ".........eeee..",
)

BOLA = (
    "....KKKKK....",
    "..KKmllllKK..",
    ".KmmlllwwlmK.",
    ".KmmllwwwwlK.",
    "KmmmmllwwllmK",
    "KsmmmmllllmmK",
    "KsmmmmmmmmmmK",
    "KssmmmmmmmmmK",
    "KdssmmmmmmmsK",
    ".KdsssmmmmsK.",
    ".KddsssssssK.",
    "..KKddddsKK..",
    "....KKKKK....",
)

COLA_PULSADA = (
    ".bbbb.......",
    ".biiicb.....",
    "..biiicjj...",
    "..baicjhhe..",
    "...bajhhhhe.",
    "....beghhgge",
    "......eeggge",
    "........eee.",
)

BOLA_PULSADA = (
    "...KKKKK...",
    ".KKmllllKK.",
    ".KmmllwwlK.",
    "KmmmlwwwwmK",
    "KsmmmlwwlmK",
    "KsmmmmllmmK",
    "KssmmmmmmmK",
    "KdssmmmmmsK",
    ".KdssssssK.",
    ".KKddddsKK.",
    "...KKKKK...",
)

# Posiciones dentro del boton a 1x: (cola de arriba, bola, fila de la cola de abajo).
SITIOS = {
    False: ((5, 5), (15, 9), 18),
    True: ((6, 7), (15, 11), 19),
}

# En HD, en coordenadas logicas desde el centro del boton.
CENTRO_BOLA_HD = (4.5, -0.5)
RADIO_HD = 6.4
# Cola de arriba: curva de Bezier desde la bola hasta la punta.
CURVA_HD = ((3.0, -2.5), (-2.0, -8.5), (-9.0, -9.5))
GROSOR_HD = ((0.0, 1.8), (0.45, 3.2), (0.75, 2.5), (1.0, 0.3))
BLANCO_DESDE = 0.62
MUESTRAS = 40


def _sufijo(pulsado: bool) -> str:
    return "_pulsado" if pulsado else ""


def _pintar(boton: Image.Image, filas: Sequence[str], x0: int, y0: int) -> None:
    for y, fila in enumerate(filas):
        for x, clave in enumerate(fila):
            if clave != ".":
                boton.putpixel((x0 + x, y0 + y), (*touch_hd._rgb(COLORES[clave]), 255))


def pixel(pulsado: bool) -> Image.Image:
    with Image.open(PIXEL_DIR / f"vacio{_sufijo(pulsado)}.png") as raw:
        boton = raw.convert("RGBA")
    cola: Sequence[str] = COLA_PULSADA if pulsado else COLA
    arriba, bola, fila_abajo = SITIOS[pulsado]
    _pintar(boton, cola, *arriba)
    _pintar(boton, cola[::-1], arriba[0], fila_abajo)
    _pintar(boton, BOLA_PULSADA if pulsado else BOLA, *bola)
    return boton


def _grosor(t: float) -> float:
    for (a, ra), (b, rb) in zip(GROSOR_HD, GROSOR_HD[1:]):
        if t <= b:
            return ra + (rb - ra) * (t - a) / (b - a)
    return GROSOR_HD[-1][1]


def _cola_hd(lienzo, xs: List[float], ys: List[float], espejo: float, esc: float) -> None:
    """Una cola: union de circulos a lo largo de la curva. ``espejo`` -1 la baja."""
    k = lienzo.k
    (ax, ay), (bx, by), (cx, cy) = CURVA_HD
    circulos: List[Tuple[float, float, float, float]] = []
    for n in range(MUESTRAS + 1):
        t = n / MUESTRAS
        u = 1.0 - t
        px = u * u * ax + 2.0 * u * t * bx + t * t * cx
        py = u * u * ay + 2.0 * u * t * by + t * t * cy
        py = CENTRO_BOLA_HD[1] + espejo * (py - CENTRO_BOLA_HD[1])
        circulos.append((px * esc, py * esc, _grosor(t) * esc, t))
    distancia = []
    largo = []
    for x, y in zip(xs, ys):
        mejor, donde = min((math.hypot(x - px, y - py) - r, t) for px, py, r, t in circulos)
        distancia.append(mejor)
        largo.append(donde)
    tono = {clave: touch_hd._rgb(valor) for clave, valor in COLORES.items()}
    borde = [tono["b"] if t > BLANCO_DESDE else tono["e"] for t in largo]
    lienzo.pon(borde, [touch_hd._cob(v - 0.55 * esc, k) for v in distancia])
    paradas = (
        (0.0, tono["g"]), (0.3, tono["h"]), (0.5, tono["j"]),
        (BLANCO_DESDE, tono["i"]), (0.85, tono["i"]), (1.0, tono["c"]),
    )
    lienzo.pon([touch_hd._lumb(t, paradas) for t in largo], [touch_hd._cob(v, k) for v in distancia])


def hd(pulsado: bool) -> Image.Image:
    k = touch_hd.SUPERMUESTREO
    boton = touch_hd._boton(k, LADO // 2, None, pulsado)
    dibujo = touch_hd._Lienzo(LADO, LADO, k)
    esc = 0.82 if pulsado else 1.0
    baja = 0.75 if pulsado else 0.0
    xs = dibujo.X
    ys = [y - baja for y in dibujo.Y]
    _cola_hd(dibujo, xs, ys, 1.0, esc)
    _cola_hd(dibujo, xs, ys, -1.0, esc)

    radio = RADIO_HD * esc
    x0, y0 = CENTRO_BOLA_HD[0] * esc, CENTRO_BOLA_HD[1] * esc
    bx = [x - x0 for x in xs]
    by = [y - y0 for y in ys]
    d = [math.hypot(x, y) for x, y in zip(bx, by)]
    tono = {clave: touch_hd._rgb(valor) for clave, valor in COLORES.items()}
    dibujo.pon(tono["K"], [touch_hd._cob(dd - radio - 0.6 * esc, k) for dd in d])

    # Pelaje: la luz entra por arriba a la derecha, como en el sprite.
    paradas = (
        (0.0, tono["l"]), (0.45, tono["l"]), (0.75, tono["m"]),
        (1.25, tono["m"]), (1.55, tono["s"]), (1.95, tono["d"]),
    )
    luz = [math.hypot(x - 0.35 * radio, y + 0.35 * radio) / radio for x, y in zip(bx, by)]
    dibujo.pon([touch_hd._lumb(v, paradas) for v in luz], [touch_hd._cob(dd - radio, k) for dd in d])
    brillo = [math.hypot(x - 0.36 * radio, y + 0.36 * radio) for x, y in zip(bx, by)]
    dibujo.pon(tono["w"], [1.0 - touch_hd._suave(0.16 * radio, 0.34 * radio, v) for v in brillo])

    boton.alpha_composite(dibujo.imagen())
    return touch_hd._escalar(boton, touch_hd.ESCALA // k)


def main() -> int:
    piezas = {}
    for pulsado in (False, True):
        nombre = NOMBRE + _sufijo(pulsado)
        pixel(pulsado).save(PIXEL_DIR / f"{nombre}.png", format="PNG", optimize=False, compress_level=9)
        hd(pulsado).save(HD_DIR / f"{nombre}.png", format="PNG", optimize=False, compress_level=9)
        piezas[nombre] = {
            "nombre": nombre,
            "archivo": f"{nombre}.png",
            "medida": [LADO, LADO],
            "escala": touch_hd.ESCALA,
            "margen": touch_hd.MARGEN,
        }
    datos = {"schema_version": 1, "piezas": piezas}
    (HD_DIR / "piezas_personajes.json").write_bytes(
        (json.dumps(datos, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
