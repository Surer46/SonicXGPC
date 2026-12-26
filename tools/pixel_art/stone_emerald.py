#!/usr/bin/env python3
"""Super Emerald de piedra (54x38) para los pedestales de Hidden Palace.

Dibujo de 48x32 en cinco tonos con grano punteado, según la referencia elegida
por Zuy (la piedra del principio de Sonic 3 & Knuckles). Ocupa el mismo sitio
que la Super Emerald apagada (imagen 368), así que comparte su hotspot. Escribe
port/assets/hidden_palace/piedra.png.

Uso:
  python -I -B tools/pixel_art/stone_emerald.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

OUTPUT = Path(__file__).resolve().parents[2] / "port" / "assets" / "hidden_palace" / "piedra.png"
CANVAS = (54, 38)
ORIGIN = (3, 5)
# De sombra a luz.
TONES = {"0": (62, 66, 10), "1": (96, 96, 128), "2": (160, 160, 190), "3": (192, 192, 224), "4": (224, 224, 240)}
# Mitad izquierda; la derecha es su reflejo.
HALF = (
    "........1111112121212222",
    "......111212121222222222",
    "....11012121212222222222",
    "...100101112121222222222",
    "...101010101112122332222",
    "..1000101111101020223434",
    "..1001011121211112123333",
    ".01000111212101121233333",
    ".10001012122010112222232",
    ".10010121213001121222322",
    "110101212131010212223232",
    "201011121221001121222322",
    ".21211112231010212223232",
    "..1121212121111121222322",
    "....11011212222222223232",
    "......110111121223232323",
    "......101010011111111111",
    ".......11101001011121212",
    "........0110100101112122",
    ".........001010010111212",
    "...........1101001012122",
    "............010100111212",
    ".............11010011122",
    "..............0101011112",
    "...............110101122",
    ".................1010112",
    "..................101112",
    "...................10111",
    "....................1011",
    ".....................111",
    ".....................011",
    ".......................1",
)


def main() -> int:
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    for y, half in enumerate(HALF):
        for x, key in enumerate(half + half[::-1]):
            if key != ".":
                out.putpixel((ORIGIN[0] + x, ORIGIN[1] + y), TONES[key] + (255,))
    out.save(OUTPUT, format="PNG", optimize=False, compress_level=9)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
