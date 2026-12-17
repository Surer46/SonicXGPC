#!/usr/bin/env python3
"""Genera el atlas de la fuente de interfaz y las piezas comunes (A75).

Lee tools/pixel_art/fuente.json y tools/pixel_art/piezas.json y produce de forma
determinista en el directorio de salida (por defecto port/assets/ui/fuente):
  - atlas.png               (glifos en blanco puro RGBA, alfa 0 o 255)
  - fuente.json             (métricas, colores y coordenadas de glifos para el motor)
  - cursor.png
  - linea_elegida.png
  - linea.png
  - encabezado_options.png
  - encabezado_act_select.png
  - encabezado_sound_test.png

Uso:
  python -I -B tools/pixel_art/ui_font.py port/assets/ui/fuente
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)
WHITE: RGBA = (255, 255, 255, 255)

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_FONT_JSON = SCRIPT_DIR / "fuente.json"
DEFAULT_PIECES_JSON = SCRIPT_DIR / "piezas.json"
PIECE_NAMES: Tuple[str, ...] = (
    "cursor",
    "linea_elegida",
    "linea",
    "encabezado_options",
    "encabezado_act_select",
    "encabezado_sound_test",
)


def parse_hex_rgb(hex_color: str) -> RGBA:
    """Convierte un color hexadecimal RRGGBB en tupla RGBA opaca."""
    text = hex_color.strip().lstrip("#")
    if len(text) != 6:
        raise ValueError(f"Color hexadecimal inválido: {hex_color!r}")
    r = int(text[0:2], 16)
    g = int(text[2:4], 16)
    b = int(text[4:6], 16)
    return (r, g, b, 255)


def save_deterministic_png(img: Image.Image, path: Path) -> None:
    """Guarda un PNG RGBA sin metadatos variables y compresión fija."""
    path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGBA").save(path, format="PNG", optimize=False, compress_level=9)


def build_font_atlas(font_data: Dict[str, Any]) -> Tuple[Image.Image, Dict[str, Any]]:
    """Construye el atlas blanco de glifos y el JSON de metadatos para el motor."""
    width = int(font_data["ancho"])
    height = int(font_data["alto"])
    advance = int(font_data["avance"])
    space = int(font_data["espacio"])
    glyphs_raw: Dict[str, List[str]] = font_data["glifos"]

    # Validar colores antes de generar.
    parse_hex_rgb(font_data["fondo"])
    parse_hex_rgb(font_data["vacio_barra"])
    for key in ("elegido", "normal"):
        rows_colors = font_data[key]
        if len(rows_colors) != height:
            raise ValueError(
                f"Degradado {key!r} tiene {len(rows_colors)} filas, esperado {height}"
            )
        for c in rows_colors:
            parse_hex_rgb(c)

    glyph_keys = sorted(glyphs_raw.keys())
    if not glyph_keys:
        raise ValueError("fuente.json no contiene glifos")

    atlas = Image.new("RGBA", (len(glyph_keys) * width, height), TRANSPARENT)
    pixels = atlas.load()
    glyph_rects: Dict[str, Dict[str, int]] = {}

    for idx, ch in enumerate(glyph_keys):
        rows = glyphs_raw[ch]
        if len(rows) != height:
            raise ValueError(f"Glifo {ch!r} tiene {len(rows)} filas, esperado {height}")
        x0 = idx * width
        for y, row in enumerate(rows):
            if len(row) != width:
                raise ValueError(
                    f"Glifo {ch!r} fila {y} tiene ancho {len(row)}, esperado {width}"
                )
            for x, px in enumerate(row):
                if px == "#":
                    pixels[x0 + x, y] = WHITE
                elif px == ".":
                    pixels[x0 + x, y] = TRANSPARENT
                else:
                    raise ValueError(f"Carácter inválido {px!r} en glifo {ch!r}")
        glyph_rects[ch] = {"x": x0, "y": 0, "w": width, "h": height}

    engine_json: Dict[str, Any] = {
        "schema_version": 1,
        "atlas": "atlas.png",
        "ancho": width,
        "alto": height,
        "avance": advance,
        "espacio": space,
        "fondo": font_data["fondo"],
        "elegido": list(font_data["elegido"]),
        "normal": list(font_data["normal"]),
        "vacio_barra": font_data["vacio_barra"],
        "orden": "".join(glyph_keys),
        "glifos": glyph_rects,
    }
    return atlas, engine_json


def render_piece(name: str, piece_data: Dict[str, Any]) -> Image.Image:
    """Renderiza una pieza pixel-art desde su paleta y matriz de filas."""
    palette_raw: Dict[str, str] = piece_data["paleta"]
    rows: List[str] = piece_data["filas"]
    if not rows:
        raise ValueError(f"Pieza {name!r} no tiene filas")
    width = len(rows[0])
    height = len(rows)
    if width == 0:
        raise ValueError(f"Pieza {name!r} tiene ancho 0")

    palette: Dict[str, RGBA] = {k: parse_hex_rgb(v) for k, v in palette_raw.items()}
    img = Image.new("RGBA", (width, height), TRANSPARENT)
    pixels = img.load()
    for y, row in enumerate(rows):
        if len(row) != width:
            raise ValueError(
                f"Pieza {name!r} fila {y} tiene ancho {len(row)}, esperado {width}"
            )
        for x, ch in enumerate(row):
            if ch == ".":
                pixels[x, y] = TRANSPARENT
            elif ch in palette:
                pixels[x, y] = palette[ch]
            else:
                raise ValueError(
                    f"Pieza {name!r} usa clave {ch!r} ausente en su paleta"
                )
    return img


def generate_all(
    out_dir: Path,
    font_json_path: Path = DEFAULT_FONT_JSON,
    pieces_json_path: Path = DEFAULT_PIECES_JSON,
) -> Dict[str, Tuple[int, int]]:
    """Genera el atlas, fuente.json y las piezas en out_dir. Devuelve tamaños."""
    font_data = json.loads(font_json_path.read_text(encoding="utf-8"))
    pieces_data = json.loads(pieces_json_path.read_text(encoding="utf-8"))

    out_dir.mkdir(parents=True, exist_ok=True)
    sizes: Dict[str, Tuple[int, int]] = {}

    atlas, engine_json = build_font_atlas(font_data)
    save_deterministic_png(atlas, out_dir / "atlas.png")
    sizes["atlas"] = atlas.size

    json_bytes = (json.dumps(engine_json, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    (out_dir / "fuente.json").write_bytes(json_bytes)

    for name in PIECE_NAMES:
        if name not in pieces_data:
            raise ValueError(f"Falta la pieza {name!r} en {pieces_json_path}")
        img = render_piece(name, pieces_data[name])
        save_deterministic_png(img, out_dir / f"{name}.png")
        sizes[name] = img.size

    return sizes


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(
        description="Genera el atlas de la fuente de interfaz y las piezas comunes (A75)."
    )
    parser.add_argument("out_dir", type=Path, help="Directorio de salida (ej. port/assets/ui/fuente).")
    parser.add_argument("--fuente", type=Path, default=DEFAULT_FONT_JSON, help="Ruta a fuente.json.")
    parser.add_argument("--piezas", type=Path, default=DEFAULT_PIECES_JSON, help="Ruta a piezas.json.")
    args = parser.parse_args(argv)

    sizes = generate_all(args.out_dir, font_json_path=args.fuente, pieces_json_path=args.piezas)
    for name, (w, h) in sizes.items():
        print(f"{name}: {w}x{h}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
