#!/usr/bin/env python3
"""Teletransportador del anillo (48x9) para Hidden Palace.

La cúpula roja sobre la que aparece el jugador, bajo el altar, según la
referencia elegida por Zuy (Sonic 3 & Knuckles). Escribe
port/assets/hidden_palace/teletransportador.png.

Uso:
  python -I -B tools/pixel_art/teleporter.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

OUTPUT = Path(__file__).resolve().parents[2] / "port" / "assets" / "hidden_palace" / "teletransportador.png"
# Cúpula: rojo, sombra y brillo. Base: de violeta oscuro a blanco.
TONES = {
    "r": (176, 0, 64), "d": (124, 0, 60), "w": (240, 220, 232),
    "k": (56, 32, 92), "m": (92, 64, 128), "p": (152, 100, 184), "l": (188, 160, 212), "e": (224, 220, 224),
}
ROWS = (
    "....................rwwwwrrr....................",
    "..................rwrrrrrrrrrr..................",
    "................rwrrdddddddddrrr................",
    "...............rwrrdddddddddddrrr...............",
    "..............dwrddddddddrddddddwr..............",
    "..............wrddddddddddddrrddrw..............",
    ".............rrrdddddddddddrrwrddrr.............",
    ".............rrdddddddddddddrwwdddw.............",
    "mkkkkmmpppppppppllllleeeeeelllllpppppppppmmkkkkm",
)


def main() -> int:
    out = Image.new("RGBA", (len(ROWS[0]), len(ROWS)), (0, 0, 0, 0))
    for y, row in enumerate(ROWS):
        for x, key in enumerate(row):
            if key != ".":
                out.putpixel((x, y), TONES[key] + (255,))
    out.save(OUTPUT, format="PNG", optimize=False, compress_level=9)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
