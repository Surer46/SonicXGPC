#!/usr/bin/env python3
"""Genera el arte pixel-art nuevo del HUD de Sonic XG+ Classic.

Produce PNG RGBA deterministas (solo alfa 0 o 255, sin antialiasing) en
port/assets/ui/hud/:
  - pause.png (14x14)
  - glyph_apostrophe.png (5x6)
  - efecto_super.png (16x14)
  - caja_super.png (32x32)

Uso:
  python tools/hud_art/make_hud_art.py [--out DIR] [--contact PATH]
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Dict, Iterable, List, Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)
MONITOR_SCREEN_BG: RGBA = (8, 8, 8, 255)
SUPER_BOX_ICON_AT: Tuple[int, int] = (8, 5)
DEFAULT_SUPER_BOX_BASE: Path = (
    Path(__file__).resolve().parents[2]
    / "port"
    / "assets"
    / "final_fall"
    / "images"
    / "712.png"
)

# Esmeralda dorada 16x14 para el efecto "super" (decisión de Zuy, A69).
SUPER_EFFECT_ROWS: Tuple[str, ...] = (
    "...... ...... f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 ...... ......",
    "...... f0c820 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 f0c820 ......",
    "f0c820 000008 000008 e0a800 e8b808 f8d828 f8f098 f8f0c8 f8f0c8 f8f098 f8d828 e8b808 e0a800 000008 000008 f0c820",
    "f0c820 000008 e0a800 c07800 d09000 c88800 f0b808 f8e860 f8e860 f0b808 c88800 d09000 c07800 e0a800 000008 f0c820",
    "f0c820 000008 c88000 885000 c88800 b06800 e0a800 f8e878 f8e878 e0a800 b06800 c88800 885000 c88000 000008 f0c820",
    "f0c820 000008 000008 a86800 e0a000 d89800 f0d020 f8f8c8 f8f8c8 f0d020 d89800 e0a000 a86800 000008 000008 f0c820",
    "f0c820 000008 000008 000008 c88000 e0a000 f8d028 f8d830 f8d830 f8d028 e0a000 c88000 000008 000008 000008 f0c820",
    "f0c820 000008 000008 000008 000008 c88000 e0a000 d8a000 d8a000 e0a000 c88000 000008 000008 000008 000008 f0c820",
    "f0c820 000008 000008 000008 000008 000008 d89800 d89800 d89800 d89800 000008 000008 000008 000008 000008 f0c820",
    "f0c820 000008 f8f8f8 000008 000008 000008 d89800 d8a000 d8a000 d89800 000008 000008 000008 f8f8f8 000008 f0c820",
    "f0c820 000008 000008 000008 000008 000008 000008 e8b008 e8b008 000008 000008 000008 000008 000008 000008 f0c820",
    "f0c820 000008 000008 000008 f8f8f8 000008 000008 000008 000008 000008 000008 f8f8f8 000008 000008 000008 f0c820",
    "...... f0c820 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 000008 f0c820 ......",
    "...... ...... f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 f0c820 ...... ......",
)


def _hex(code: str) -> RGBA:
    code = code.lstrip("#")
    return (int(code[0:2], 16), int(code[2:4], 16), int(code[4:6], 16), 255)


def _render_grid(rows: List[str], palette: Dict[str, RGBA]) -> Image.Image:
    height = len(rows)
    width = len(rows[0])
    img = Image.new("RGBA", (width, height), TRANSPARENT)
    pixels = img.load()
    for y, row in enumerate(rows):
        if len(row) != width:
            raise ValueError(f"Fila {y} tiene ancho {len(row)}, esperado {width}")
        for x, ch in enumerate(row):
            pixels[x, y] = palette[ch]
    return img


def _render_hex_rows(rows: Tuple[str, ...]) -> Image.Image:
    parsed = [row.split() for row in rows]
    height = len(parsed)
    width = len(parsed[0])
    img = Image.new("RGBA", (width, height), TRANSPARENT)
    pixels = img.load()
    for y, tokens in enumerate(parsed):
        if len(tokens) != width:
            raise ValueError(f"Fila {y} tiene ancho {len(tokens)}, esperado {width}")
        for x, token in enumerate(tokens):
            pixels[x, y] = TRANSPARENT if token == "......" else _hex(token)
    return img


def make_pause() -> Image.Image:
    """Botón de pausa 14x14: borde gris oscuro, fondo negro, dos barras doradas con sombra."""
    palette = {
        "B": _hex("373635"),  # borde exterior
        "K": _hex("000008"),  # fondo interior
        "Y": _hex("d4c810"),  # barras doradas
        "S": _hex("885234"),  # sombra inferior/derecha de barras
    }
    rows = [
        "BBBBBBBBBBBBBB",
        "BKKKKKKKKKKKKB",
        "BKKKKKKKKKKKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKYYSKKYYSKKB",
        "BKKSSSKKSSSKKB",
        "BKKKKKKKKKKKKB",
        "BKKKKKKKKKKKKB",
        "BBBBBBBBBBBBBB",
    ]
    return _render_grid(rows, palette)


def make_apostrophe() -> Image.Image:
    """Glifo apóstrofo 5x6 con el estilo y paleta de los dígitos del HUD."""
    palette = {
        ".": TRANSPARENT,
        "O": _hex("000008"),  # contorno
        "S": _hex("8080c0"),  # sombreado azulado
        "L": _hex("c0c0e0"),  # transición clara
        "W": _hex("f8f8f8"),  # núcleo blanco
    }
    rows = [
        ".OOOO",
        ".OSSO",
        ".OWWO",
        "OOWOO",
        "OSOO.",
        "OOO..",
    ]
    return _render_grid(rows, palette)


def make_super_effect() -> Image.Image:
    """Icono 16x14 del efecto 'super': esmeralda dorada con destellos."""
    return _render_hex_rows(SUPER_EFFECT_ROWS)


def make_caja_super(base_path: Path = DEFAULT_SUPER_BOX_BASE) -> Image.Image:
    """Caja Super 32x32: imagen 712 con efecto_super.png compuesto en (8, 5)."""
    with Image.open(base_path) as base_img:
        box = base_img.convert("RGBA")
    icon = make_super_effect()
    ox, oy = SUPER_BOX_ICON_AT
    pixels = box.load()
    for y in range(oy, oy + icon.height):
        for x in range(ox, ox + icon.width):
            pixels[x, y] = MONITOR_SCREEN_BG
    box.alpha_composite(icon, SUPER_BOX_ICON_AT)
    return box


def build_all() -> Dict[str, Image.Image]:
    """Construye en memoria todos los sprites propios del HUD."""
    return {
        "pause.png": make_pause(),
        "glyph_apostrophe.png": make_apostrophe(),
        "efecto_super.png": make_super_effect(),
        "caja_super.png": make_caja_super(),
    }


def save_deterministic_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, format="PNG", optimize=False, compress_level=9)


def generate_all(out_dir: Path) -> List[Path]:
    written: List[Path] = []
    for filename, img in build_all().items():
        target = out_dir / filename
        save_deterministic_png(img, target)
        written.append(target)
    return written


def make_contact_sheet(
    art_dir: Path,
    ref_dir: Path,
    out_path: Path,
    scale: int = 8,
) -> None:
    """Genera hoja de contacto a x8 con el arte propio del HUD."""
    ref_crops: Dict[str, Image.Image] = {}
    ref13 = ref_dir / "13-n7rxjjqm.png"
    if ref13.exists():
        im13 = Image.open(ref13).convert("RGBA")
        ref_crops["pause"] = im13.crop((437, 22, 453, 38))
    div_path = art_dir.parent.parent / "final_fall" / "images" / "55.png"
    if div_path.exists():
        ref_crops["apostrophe"] = Image.open(div_path).convert("RGBA")

    rows_data: List[Tuple[str, List[Image.Image]]] = [
        ("pause (nuevo 14x14 | ref 16x16)", [
            Image.open(art_dir / "pause.png").convert("RGBA"),
        ] + ([ref_crops["pause"]] if "pause" in ref_crops else [])),
        ("apostrofo (nuevo 5x6 | orig 55.png 8x6)", [
            Image.open(art_dir / "glyph_apostrophe.png").convert("RGBA"),
        ] + ([ref_crops["apostrophe"]] if "apostrophe" in ref_crops else [])),
        ("super (16x14)", [
            Image.open(art_dir / "efecto_super.png").convert("RGBA"),
        ]),
    ]

    cell_w = 16 * scale
    cell_h = 16 * scale
    pad = 12
    cols = max(len(items) for _, items in rows_data)
    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = pad + len(rows_data) * (cell_h + pad)

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 24, 32, 255))
    spx = sheet.load()
    for y in range(sheet_h):
        for x in range(sheet_w):
            if ((x // scale) + (y // scale)) % 2 == 0:
                spx[x, y] = (48, 48, 56, 255)

    for r_idx, (_, imgs) in enumerate(rows_data):
        ry = pad + r_idx * (cell_h + pad)
        for c_idx, im in enumerate(imgs):
            rx = pad + c_idx * (cell_w + pad)
            scaled = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            ox = rx + (cell_w - scaled.width) // 2
            oy = ry + (cell_h - scaled.height) // 2
            sheet.alpha_composite(scaled, (ox, oy))

    save_deterministic_png(sheet, out_path)


def main(argv: Iterable[str] | None = None) -> int:
    repo_root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description="Genera arte del HUD en port/assets/ui/hud/.")
    parser.add_argument(
        "--out",
        type=Path,
        default=repo_root / "port" / "assets" / "ui" / "hud",
        help="Directorio de salida para los PNG del HUD.",
    )
    parser.add_argument(
        "--contact",
        type=Path,
        default=None,
        help="Si se indica, guarda una hoja de contacto a x8 en esa ruta.",
    )
    args = parser.parse_args(list(argv) if argv is not None else None)
    generate_all(args.out)
    if args.contact is not None:
        make_contact_sheet(args.out, repo_root / ".scratch" / "ref_ui", args.contact, scale=8)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
