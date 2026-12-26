#!/usr/bin/env python3
"""Super Emerald gris de 36x24 para los resultados de las fases (HYPER).

Reduce la Super Emerald apagada de Hidden Palace (imagen del juego), que con sus
48 px no cabe siete veces en una fila de 320. Escribe
port/assets/special_stages/super_piedra.png.

Uso:
  python -I -B tools/pixel_art/super_stone.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ASSETS = Path(__file__).resolve().parents[2] / "port" / "assets"
SOURCE = ASSETS / "hidden_palace" / "images" / "368.png"
OUTPUT = ASSETS / "special_stages" / "super_piedra.png"
SIZE = (36, 24)
ALPHA_MIN = 128


def main() -> int:
    with Image.open(SOURCE) as raw:
        stone = raw.convert("RGBA")
    # La imagen trae un borde casi transparente: cuenta solo la gema.
    alpha = stone.getchannel("A").point(lambda a: 255 if a >= ALPHA_MIN else 0)
    small = stone.crop(alpha.getbbox()).resize(SIZE, Image.Resampling.BOX)
    small.putalpha(small.getchannel("A").point(lambda a: 255 if a >= ALPHA_MIN else 0))
    small.save(OUTPUT, format="PNG", optimize=False, compress_level=9)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
