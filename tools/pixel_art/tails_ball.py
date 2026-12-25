#!/usr/bin/env python3
"""Boton tactil de cambio con Tails en bola (A302, A318), a 1x y en alta definicion.

El dibujo es el del juego sin retocar, en miniatura: la bola (PlayerSkin_Tails,
objeto 385, animacion 7) sobre sus colas (objeto 325, animacion 7), alineadas por
su hotspot como en PlayerTail. El boton es el vacio de siempre: a 1x,
vacio[_pulsado].png de port/assets/ui/tactil; en HD, el de touch_hd.

Escribe cambio_bola_tails[_pulsado].png en port/assets/ui/tactil y en
port/assets/ui/tactil_hd, y en esta ultima piezas_personajes.json.

Uso:
  python -I -B tools/pixel_art/tails_ball.py
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.append(str(Path(__file__).resolve().parent))

import touch_hd  # noqa: E402

ASSETS_DIR = touch_hd.REPO_ROOT / "port" / "assets"
PIXEL_DIR = ASSETS_DIR / "ui" / "tactil"
HD_DIR = touch_hd.SALIDA_POR_DEFECTO
IMAGES_DIR = ASSETS_DIR / "final_fall" / "images"
NOMBRE = "cambio_bola_tails"
LADO = 32

# Imagen del juego, de atras hacia delante.
COLAS = 4111
BOLA = 1013

# Ancho de la miniatura a 1x y aumento entero en HD, segun pulsado.
ANCHO_1X = {False: 25, True: 21}
AUMENTO_HD = {False: 4, True: 3}
# Bajada del dibujo con el boton pulsado, en px logicos.
BAJADA_PULSADO = 1
ALFA_MINIMO = 110


def _sufijo(pulsado: bool) -> str:
    return "_pulsado" if pulsado else ""


def tails_en_bola() -> Image.Image:
    """Las dos imagenes alineadas por su hotspot, recortadas a lo que ocupan."""
    datos = json.loads((IMAGES_DIR / "manifest.json").read_text(encoding="utf-8"))["images"]
    lienzo = Image.new("RGBA", (128, 128))
    for numero in (COLAS, BOLA):
        hx, hy = datos[str(numero)]["hotspot"]
        with Image.open(IMAGES_DIR / f"{numero}.png") as raw:
            lienzo.alpha_composite(raw.convert("RGBA"), (64 - hx, 64 - hy))
    return lienzo.crop(lienzo.getbbox())


def _centrar(boton: Image.Image, dibujo: Image.Image, baja: int) -> Image.Image:
    x = (boton.width - dibujo.width) // 2
    y = (boton.height - dibujo.height) // 2 + baja
    boton.alpha_composite(dibujo, (x, y))
    return boton


def pixel(pulsado: bool) -> Image.Image:
    with Image.open(PIXEL_DIR / f"vacio{_sufijo(pulsado)}.png") as raw:
        boton = raw.convert("RGBA")
    tails = tails_en_bola()
    ancho = ANCHO_1X[pulsado]
    mini = tails.resize((ancho, round(tails.height * ancho / tails.width)), Image.Resampling.BOX)
    # Bordes duros, como el resto del pixel art.
    mini.putalpha(mini.getchannel("A").point(lambda a: 255 if a >= ALFA_MINIMO else 0))
    return _centrar(boton, mini, BAJADA_PULSADO if pulsado else 0)


def hd(pulsado: bool) -> Image.Image:
    k = touch_hd.SUPERMUESTREO
    boton = touch_hd._escalar(touch_hd._boton(k, LADO // 2, None, pulsado), touch_hd.ESCALA // k)
    tails = tails_en_bola()
    n = AUMENTO_HD[pulsado]
    grande = tails.resize((tails.width * n, tails.height * n), Image.Resampling.NEAREST)
    return _centrar(boton, grande, BAJADA_PULSADO * touch_hd.ESCALA if pulsado else 0)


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
