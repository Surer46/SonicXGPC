#!/usr/bin/env python3
"""Boton tactil de cambio con la bola de Tails (A302), a 1x y en alta definicion.

La bola es la de la animacion 7 de PlayerSkin_Tails (objeto 385), reducida y
redibujada a mano para que se lea dentro de un boton de 32x32, con sus mismos
colores. El boton es el vacio de siempre: a 1x, vacio[_pulsado].png de
port/assets/ui/tactil; en HD, el de touch_hd.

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
from typing import Sequence

from PIL import Image

sys.path.append(str(Path(__file__).resolve().parent))

import touch_hd  # noqa: E402

PIXEL_DIR = touch_hd.REPO_ROOT / "port" / "assets" / "ui" / "tactil"
HD_DIR = touch_hd.SALIDA_POR_DEFECTO
NOMBRE = "cambio_bola_tails"
LADO = 32
RADIO_HD = 7.0

# Contorno, sombra, estela, tonos del pelaje (de oscuro a claro) y destello.
COLORES = {
    "K": "4a2206",
    "d": "804800",
    "r": "c8784c",
    "s": "b86800",
    "m": "e08000",
    "l": "e8a808",
    "w": "f8f8f0",
}

BOLA = (
    "......rrrrrr......",
    "....rr......rr....",
    "...r..KKKKKK......",
    "..r.KKmmllllKK..r.",
    ".r..KmmmllllllK..r",
    "...KmmmmllwwllmK.r",
    "r..KmmmmlwwwwlmK..",
    "r.KsmmmmlwwwwlmmK.",
    "r.KsmmmmmllwwlmmK.",
    "r.KssmmmmmllllmmK.",
    "r.KssmmmmmmmmmmmK.",
    "...KssmmmmmmmmmK..",
    ".r.KdsssmmmmmssK.r",
    ".r..KddsssssssK..r",
    "..r..KKddddddKK.r.",
    "...r...KKKKKK..r..",
    "....rr......rr....",
    "......rrrrrr......",
)

BOLA_PULSADA = (
    "....rrrrrr....",
    "..r..KKKK..r..",
    ".r.KKmllKK..r.",
    "..KmmmllllK...",
    "r.KmmmlwwlmK.r",
    "r.KsmmlwwlmK.r",
    "r.KsmmmllmmK.r",
    "r.KssmmmmmmK.r",
    "r.KdssmmmmsK.r",
    "..KddssssssK..",
    ".r.KKddddKK.r.",
    "..r..KKKK..r..",
    "...rr....rr...",
    ".....rrrr.....",
)


def _sufijo(pulsado: bool) -> str:
    return "_pulsado" if pulsado else ""


def pixel(pulsado: bool) -> Image.Image:
    with Image.open(PIXEL_DIR / f"vacio{_sufijo(pulsado)}.png") as raw:
        boton = raw.convert("RGBA")
    filas: Sequence[str] = BOLA_PULSADA if pulsado else BOLA
    x0 = (LADO - len(filas[0])) // 2
    y0 = (LADO - len(filas)) // 2 + (1 if pulsado else 0)
    for y, fila in enumerate(filas):
        for x, clave in enumerate(fila):
            if clave != ".":
                boton.putpixel((x0 + x, y0 + y), (*touch_hd._rgb(COLORES[clave]), 255))
    return boton


def hd(pulsado: bool) -> Image.Image:
    k = touch_hd.SUPERMUESTREO
    boton = touch_hd._boton(k, LADO // 2, None, pulsado)
    bola = touch_hd._Lienzo(LADO, LADO, k)
    esc = 0.76 if pulsado else 1.0
    baja = 0.75 if pulsado else 0.0
    radio = RADIO_HD * esc
    xs = bola.X
    ys = [y - baja for y in bola.Y]
    d = [math.hypot(x, y) for x, y in zip(xs, ys)]
    tono = {clave: touch_hd._rgb(valor) for clave, valor in COLORES.items()}

    # Estela del giro: dos arcos, uno a cada lado.
    estela = []
    for x, y, dd in zip(xs, ys, d):
        borde = touch_hd._cob(abs(dd - radio * 1.28) - 0.4 * esc, k)
        estela.append(borde * touch_hd._suave(0.15, 0.55, abs(x) / max(dd, 0.01)))
    bola.pon(tono["r"], estela)
    bola.pon(tono["K"], [touch_hd._cob(dd - radio - 0.6 * esc, k) for dd in d])

    # Pelaje: la luz entra por arriba a la derecha, como en el sprite.
    paradas = (
        (0.0, tono["l"]), (0.45, tono["l"]), (0.75, tono["m"]),
        (1.25, tono["m"]), (1.55, tono["s"]), (1.95, tono["d"]),
    )
    luz = [math.hypot(x - 0.35 * radio, y + 0.35 * radio) / radio for x, y in zip(xs, ys)]
    bola.pon([touch_hd._lumb(v, paradas) for v in luz], [touch_hd._cob(dd - radio, k) for dd in d])
    brillo = [math.hypot(x - 0.36 * radio, y + 0.36 * radio) for x, y in zip(xs, ys)]
    bola.pon(tono["w"], [1.0 - touch_hd._suave(0.16 * radio, 0.34 * radio, v) for v in brillo])

    boton.alpha_composite(bola.imagen())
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
