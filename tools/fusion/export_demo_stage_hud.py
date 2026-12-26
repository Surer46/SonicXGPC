#!/usr/bin/env python3
"""Exporta el marcador y la presentacion de las fases especiales de la demo de 2007 (frame 8).

Discos RINGS («Active object 10») y TIME («Active object 6»), barra («Active
13») y cifras grandes de «SSTIME». Las cifras pequenas son las mismas que ya
usa el port. La presentacion son los 8 cuadros de «sstitle» y el titulo («Active
object 7»). La demo se abre solo para leer.

Uso:
  python -I tools/fusion/export_demo_stage_hud.py "<Sonic XG DEMO 1.exe>"
"""

from __future__ import annotations

import sys
import warnings
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import demo_reader  # noqa: E402

OUT_DIR = Path(__file__).resolve().parents[2] / "port" / "assets" / "special_stages" / "demo_hud"
IMAGES = {"rings": 786, "time": 787, "slash": 846}
BIG_DIGIT_0 = 788
CARD_DIR = OUT_DIR.parent / "demo_card"
CARD_IMAGES = {f"franja_{n}": 765 + n for n in range(8)} | {"titulo": 773}


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    warnings.simplefilter("ignore")
    images = dict(IMAGES) | {f"big_{n}": BIG_DIGIT_0 + n for n in range(10)}
    with demo_reader.DemoReader(sys.argv[1]) as demo:
        for folder, group in ((OUT_DIR, images), (CARD_DIR, CARD_IMAGES)):
            folder.mkdir(parents=True, exist_ok=True)
            for name, handle in group.items():
                demo.decode_image(handle).convert("RGBA").save(folder / f"{name}.png")
            print(f"{len(group)} imagenes en {folder}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
