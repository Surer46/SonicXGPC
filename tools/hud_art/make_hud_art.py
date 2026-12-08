#!/usr/bin/env python3
"""Genera el arte pixel-art nuevo del HUD de Sonic XG+ Classic.

Produce PNG RGBA deterministas (solo alfa 0 o 255, sin antialiasing) en
port/assets/ui/hud/:
  - pause.png (14x14)
  - glyph_apostrophe.png (5x6)
  - efecto_<id>_on.png y efecto_<id>_off.png (16x14) para los 7 efectos.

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

EFFECT_IDS: Tuple[str, ...] = (
    "escudo",
    "escudo_fuego",
    "escudo_agua",
    "escudo_rayo",
    "invencible",
    "zapatillas",
    "super",
)

# Esquinas transparentes de los iconos 16x14 (redondeo medido en referencia).
_ICON_CORNERS = frozenset(
    {
        (0, 0), (1, 0), (14, 0), (15, 0),
        (0, 1), (15, 1),
        (0, 12), (15, 12),
        (0, 13), (1, 13), (14, 13), (15, 13),
    }
)


def _hex(code: str) -> RGBA:
    code = code.lstrip("#")
    return (int(code[0:2], 16), int(code[2:4], 16), int(code[4:6], 16), 255)


def _dim(color: RGBA, factor: float = 0.42, desat: float = 0.55) -> RGBA:
    """Deriva un tono apagado opaco (alfa 255) para el estado off."""
    r, g, b, a = color
    if a == 0:
        return TRANSPARENT
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    nr = r * (1.0 - desat) + lum * desat
    ng = g * (1.0 - desat) + lum * desat
    nb = b * (1.0 - desat) + lum * desat
    return (
        max(24, min(255, int(round(nr * factor)))),
        max(24, min(255, int(round(ng * factor)))),
        max(28, min(255, int(round(nb * factor)))),
        255,
    )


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


def _compose_effect_icon(
    inner_rows: List[str],
    border_hex: str,
    symbol_palette: Dict[str, str],
    lit: bool,
) -> Image.Image:
    """Construye un icono de efecto 16x14 a partir de su interior 14x12.

    En estado encendido (lit=True) el fondo interior es #000008 opaco.
    En estado apagado (lit=False) el fondo interior es transparente (alfa 0)
    para dejar ver el damero de la barra, y el marco + símbolo usan tonos
    apagados opacos (alfa 255).
    """
    if len(inner_rows) != 12 or any(len(r) != 14 for r in inner_rows):
        raise ValueError("El interior de cada icono debe medir 14x12")

    border_col = _hex(border_hex) if lit else _dim(_hex(border_hex), factor=0.45, desat=0.50)
    bg_col = _hex("000008") if lit else TRANSPARENT

    pal: Dict[str, RGBA] = {".": bg_col}
    for key, code in symbol_palette.items():
        base = _hex(code)
        pal[key] = base if lit else _dim(base, factor=0.42, desat=0.58)

    img = Image.new("RGBA", (16, 14), TRANSPARENT)
    px = img.load()

    # Rellenar interior 14x12 desplazado en (+1, +1)
    for iy, row in enumerate(inner_rows):
        for ix, ch in enumerate(row):
            px[ix + 1, iy + 1] = pal[ch]

    # Marco redondeado de 1 px (sobrescribe borde exterior y limpia esquinas)
    for y in range(14):
        for x in range(16):
            if (x, y) in _ICON_CORNERS:
                px[x, y] = TRANSPARENT
            elif y in (0, 13) or x in (0, 15) or (x, y) in ((1, 1), (14, 1), (1, 12), (14, 12)):
                px[x, y] = border_col

    return img


def _effect_specs() -> Dict[str, Tuple[str, Dict[str, str], List[str]]]:
    """Especificaciones pixel-art (borde, paleta, interior 14x12) de los 7 efectos."""
    return {
        # Escudo normal: esfera azul con halo y núcleo blanco
        "escudo": (
            "6060e0",
            {
                "D": "2020a0",
                "M": "2848c8",
                "L": "70a0f0",
                "C": "a8d0f8",
                "W": "f8f8f8",
            },
            [
                "..............",
                "....DDMMMD....",
                "...DMLLLLMD...",
                "..DMLCCCCLMD..",
                "..MLCWWWWCLM..",
                "..MLCWWWWCLM..",
                "..MLCWWWWCLM..",
                "..MLCWWWWCLM..",
                "..DMLCCCCLMD..",
                "...DMLLLLMD...",
                "....DDMMMD....",
                "..............",
            ],
        ),
        # Escudo de fuego: orbe/llama roja-naranja-amarilla
        "escudo_fuego": (
            "e05818",
            {
                "R": "b81808",
                "O": "e85808",
                "A": "f8a818",
                "Y": "f8e848",
                "W": "f8f8d8",
            },
            [
                "......R.......",
                ".....RO.......",
                "....ROAO..R...",
                "...ROAYO.RO...",
                "..ROAYYOROAO..",
                "..OAYWWYAYAO..",
                "..OAYWWYYAAO..",
                "..ROAYYYYARO..",
                "...ROAAAAOR...",
                "....RROORR....",
                ".....RRRR.....",
                "..............",
            ],
        ),
        # Escudo de agua: burbuja cian con reflejo blanco especular
        "escudo_agua": (
            "38b8e8",
            {
                "D": "1858a8",
                "M": "2890d8",
                "C": "58d0f8",
                "L": "a8e8f8",
                "W": "f8f8f8",
            },
            [
                "..............",
                "....DDCCDD....",
                "...DCWWLLCD...",
                "..DCWWLMMCCD..",
                "..DCLMMMMMCD..",
                "..DMMMMMMMCD..",
                "..DMMMMMMCCD..",
                "..DMMMDMMCCD..",
                "..DDMMMDCCDD..",
                "...DDCCCCDD...",
                "....DDDDDD....",
                "..............",
            ],
        ),
        # Escudo de rayo: relámpago amarillo en zigzag con núcleo blanco
        "escudo_rayo": (
            "e8c820",
            {
                "B": "3870c8",
                "O": "d88808",
                "Y": "f8d820",
                "W": "f8f8d8",
            },
            [
                ".......OYY....",
                "......OYWY....",
                ".....OYWY.....",
                "....OYWY......",
                "...OYWYYYYO...",
                "...OYWWYYO....",
                "......OYWY....",
                ".....OYWY.....",
                "....OYWY......",
                "...OYWY.......",
                "...OYY........",
                "..............",
            ],
        ),
        # Invencibilidad: tres destellos/estrellas de 4 puntas
        "invencible": (
            "a0a8c8",
            {
                "D": "586098",
                "M": "98a8e0",
                "W": "f8f8f8",
            },
            [
                ".........M....",
                "....M...MWM...",
                "....M....M....",
                "...DMD........",
                "..DMWMD.......",
                ".MMWWWMM......",
                "..DMWMD...M...",
                "...DMD...MWM..",
                "....M.....M...",
                "....M.........",
                "..............",
                "..............",
            ],
        ),
        # Zapatillas: zapatilla roja en diagonal con franja blanca y suela gris
        "zapatillas": (
            "b81818",
            {
                "D": "700808",
                "R": "d81008",
                "H": "f84830",
                "G": "808088",
                "S": "b8b8c0",
                "W": "f8f8f8",
            },
            [
                "..W..W........",
                "..WSSW........",
                "..GSSW........",
                "...GSRRD......",
                "...DWWWRD.....",
                "....DWWWRD....",
                ".....DRRRHD...",
                ".....DRRRRHD..",
                "......DRRRRHD.",
                ".......DRRRRD.",
                "........DDDDD.",
                "..............",
            ],
        ),
        # Super: esmeralda dorada radiante con destellos
        "super": (
            "f0c820",
            {
                "D": "a86808",
                "G": "e8a810",
                "Y": "f8e030",
                "W": "f8f8c8",
            },
            [
                "......W.......",
                "....DYYYYD....",
                "...DYWWWWYD...",
                "..DYYWYYWYYD..",
                ".W.DYYYYYYD.W.",
                "...DGGGGGGD...",
                "....DGYYGD....",
                ".....DGGD.....",
                "......DD......",
                "..W........W..",
                "..............",
                "..............",
            ],
        ),
    }


def build_all() -> Dict[str, Image.Image]:
    """Construye en memoria todos los sprites del HUD."""
    images: Dict[str, Image.Image] = {
        "pause.png": make_pause(),
        "glyph_apostrophe.png": make_apostrophe(),
    }
    specs = _effect_specs()
    for effect_id in EFFECT_IDS:
        border_hex, sym_pal, rows = specs[effect_id]
        images[f"efecto_{effect_id}_on.png"] = _compose_effect_icon(rows, border_hex, sym_pal, lit=True)
        images[f"efecto_{effect_id}_off.png"] = _compose_effect_icon(rows, border_hex, sym_pal, lit=False)
    return images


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
    """Genera hoja de contacto a x8 con el arte nuevo junto a recortes de referencia."""
    # Cargar recortes de referencia (512x288): pausa (13), escudo/zapatillas (17), invencible (15)
    im13 = Image.open(ref_dir / "13-n7rxjjqm.png").convert("RGBA")
    im15 = Image.open(ref_dir / "15-e8q23rsc.png").convert("RGBA")
    im17 = Image.open(ref_dir / "17-uzqnn2t7.png").convert("RGBA")
    ref_crops: Dict[str, Image.Image] = {
        "pause": im13.crop((437, 22, 453, 38)),          # 16x16
        "escudo_on": im17.crop((487, 96, 503, 110)),     # 16x14
        "escudo_off": im15.crop((487, 96, 503, 110)),    # 16x14
        "zapatillas_on": im17.crop((487, 114, 503, 128)),
        "zapatillas_off": im15.crop((487, 114, 503, 128)),
        "invencible_off": im15.crop((487, 132, 503, 146)),
    }
    # Divisor original 55.png como referencia del apóstrofo
    div_path = art_dir.parent.parent / "final_fall" / "images" / "55.png"
    if div_path.exists():
        ref_crops["apostrophe"] = Image.open(div_path).convert("RGBA")

    # Filas: (etiqueta, [imágenes a mostrar])
    rows_data: List[Tuple[str, List[Image.Image]]] = [
        ("pause (nuevo 14x14 | ref 16x16)", [
            Image.open(art_dir / "pause.png").convert("RGBA"),
            ref_crops["pause"],
        ]),
        ("apostrofo (nuevo 5x6 | orig 55.png 8x6)", [
            Image.open(art_dir / "glyph_apostrophe.png").convert("RGBA"),
        ] + ([ref_crops["apostrophe"]] if "apostrophe" in ref_crops else [])),
    ]
    for eid in EFFECT_IDS:
        imgs = [
            Image.open(art_dir / f"efecto_{eid}_on.png").convert("RGBA"),
            Image.open(art_dir / f"efecto_{eid}_off.png").convert("RGBA"),
        ]
        if f"{eid}_on" in ref_crops:
            imgs.append(ref_crops[f"{eid}_on"])
        if f"{eid}_off" in ref_crops:
            imgs.append(ref_crops[f"{eid}_off"])
        rows_data.append((eid, imgs))

    cell_w = 16 * scale
    cell_h = 16 * scale
    pad = 12
    cols = max(len(items) for _, items in rows_data)
    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = pad + len(rows_data) * (cell_h + pad)

    # Fondo damero tipo barra (gris #404040 y #181820) para apreciar transparencia en _off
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
