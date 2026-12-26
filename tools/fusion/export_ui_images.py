"""Deterministic exporter for UI image groups from the .mfa.

Reads images from the read-only Clickteam Fusion 2.5 .mfa via
tools/fusion/mfa_reader.py and saves them unchanged as PNG:

  - <out_dir>/efectos/<name>.png   (monitor icons, 16x14)
  - <out_dir>/tarjeta/<name>.png   (act title-card pieces)
  - <out_dir>/titulo/<name>.png    (title screen pieces)
  - <out_dir>/menu/<name>.png      (menu background pieces)
  - <out_dir>/personajes/<name>.png (character select portraits)
  - <out_dir>/data_select/<name>.png (Data Select pieces)
  - imagenes.json in each group directory

Usage (from worktree root):
    python -I -B tools/fusion/export_ui_images.py "<path-to-mfa>" port/assets/ui
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import mfa_reader  # noqa: E402
from export_logo import save_deterministic_png  # noqa: E402

TITLE_CARD_FRAME_INDEX = 7
TITLE_CARD_CHECKERS_OBJECT = 755
TITLE_CARD_CHECKERS_NAME = "titlecardcheckers2"
CHECKER_PIECE_COUNT = 8

EFECTOS: dict[str, int] = {
    "escudo": 5721,
    "escudo_fuego": 7804,
    "escudo_agua": 83,
    "escudo_rayo": 7817,
    "invencible": 8564,
    "zapatillas": 1337,
    "super": 107,
    "anillo": 1311,
    "resorte": 9676,
    "pluma": 1772,
}

TARJETA: dict[str, int] = {
    "fondo": 3609,
    "fondo_ancho": 8640,
    "barra_horizontal": 3610,
    "barra_vertical": 3611,
    "tira_0": 0,
    "tira_1": 12,
    "tira_2": 166,
    "tira_3": 171,
    "tira_4": 259,
    "tira_5": 267,
    "tira_6": 268,
    "tira_7": 270,
    "zona_1": 271,
    "zona_2": 10,
    "titulo/final_fall_1": 1717,
    "titulo/final_fall_2": 1731,
    "titulo/the_doomsday_1": 5043,
    "titulo/the_doomsday_2": 5156,
}

TITULO: dict[str, int] = {
    "cielo": 3983,
    "nubes_grandes": 3987,
    "nubes_medianas": 3988,
    "nubes_chicas": 3989,
    "mar_1": 3994,
    "mar_2": 3993,
    "mar_3": 3992,
    "mar_4": 3991,
    "mar_5": 3990,
    "emblema": 358,
    "destello_0": 3995,
    "destello_1": 3996,
    "sonic_0": 7819,
    "sonic_1": 7820,
    "sonic_2": 7821,
    "tails_0": 57,
    "tails_1": 2144,
    "tails_2": 65,
    "tails_3": 71,
    "knuckles_0": 1669,
    "knuckles_1": 761,
    "knuckles_2": 2155,
    "knuckles_3": 2156,
    "knuckles_4": 2206,
    "knuckles_5": 2229,
    "knuckles_6": 2589,
    "knuckles_7": 2262,
}

MENU: dict[str, int] = {
    "fondo": 8664,
    "encabezado_main_menu": 3655,
    "marco_zona": 4011,
    "cuadros_0": 1690,
    "cuadros_1": 1691,
    "cuadros_2": 1692,
    "cuadros_3": 1693,
    "cuadros_4": 1694,
    "cuadros_5": 1695,
    "cuadros_6": 1696,
    "cuadros_7": 1697,
}

# Miniaturas de 112x112 del objeto "levelselect" (frame 3), animaciones 0..13
# en orden de juego (ver eventos #12, #211 y #212 del frame 3; 14 = 4010 "NEW").
# No se exportan aquí: se conservan como referencia de qué imagen original del
# .mfa corresponde a cada zona (las genera tools/pixel_art/zone_thumbnails.py).
ZONAS: dict[str, int] = {
    "the_doomsday": 4026,
    "final_fall": 7662,
    "peak_panic": 4121,
    "wood_works": 4119,
    "desert_dash": 4120,
    "palm_paradiso": 5001,
    "cosmic_chasm": 453,
    "golden_gate": 1286,
    "hydro_haven": 1320,
    "cyber_city": 1029,
    "robotic_resort": 4124,
    "chaos_central": 5689,
    "sunken_star": 9576,
    "furious_finale": 903,
}

# Retratos del objeto "charselect 1" (frame 3), animaciones 0..2.
PERSONAJES: dict[str, int] = {
    "sonic": 3657,
    "tails": 2340,
    "knuckles": 5753,
}

# Columnas vacías a la derecha: los menús centran el retrato por su caja, y las
# púas de Sonic dejan el cuerpo corrido. La imagen original no se toca.
PERSONAJES_MARGEN_DERECHO: dict[str, int] = {"sonic": 5}

# Pantalla de Data Select: piezas del frame 3 del .mfa, verificadas contra el
# original (tamaño y mascara de opacidad). 4012 y 4019 son flechas de 8x5 que
# apuntan arriba/abajo; 4089 (5x8) apunta a la derecha y 4093 (5x8) a la izquierda.
DATA_SELECT: dict[str, int] = {
    "encabezado": 9254,
    "marco_ranura": 4114,
    "marco_no_save": 4105,
    "nuevo": 4010,
    "robotnik_del": 9385,
    "etiqueta_no_save": 9701,
    "etiqueta_delete": 9608,
    "flecha_arriba": 4012,
    "flecha_abajo": 4019,
    "flecha_izquierda": 4093,
    "flecha_derecha": 4089,
}


def read_checker_frames(mfa: mfa_reader.MFAReader) -> list[int]:
    """Return the 8 image handles of titlecardcheckers2's animation in frame 7."""
    frame = mfa.read_frame(TITLE_CARD_FRAME_INDEX)
    obj = frame.objects.get(TITLE_CARD_CHECKERS_OBJECT)
    if obj is None:
        raise ValueError(
            f"Object {TITLE_CARD_CHECKERS_OBJECT} not found in frame {TITLE_CARD_FRAME_INDEX}"
        )
    if obj.name != TITLE_CARD_CHECKERS_NAME:
        raise ValueError(
            f"Object {TITLE_CARD_CHECKERS_OBJECT} in frame {TITLE_CARD_FRAME_INDEX} is "
            f"{obj.name!r}, expected {TITLE_CARD_CHECKERS_NAME!r}"
        )
    candidates: list[tuple[int, int, list[int]]] = []
    for anim_idx in sorted((obj.animations or {}).keys()):
        directions = obj.animations[anim_idx].get("directions", [])
        for direction in sorted(directions, key=lambda d: int(d["direction"])):
            frames = [int(h) for h in direction.get("frames", [])]
            if frames:
                candidates.append((int(anim_idx), int(direction["direction"]), frames))
    exact = [frames for _, _, frames in candidates if len(frames) == CHECKER_PIECE_COUNT]
    if len(exact) != 1:
        raise ValueError(
            f"Expected one {CHECKER_PIECE_COUNT}-frame animation for "
            f"{TITLE_CARD_CHECKERS_NAME}, found {len(exact)}; "
            f"candidates={[(a, d, len(f)) for a, d, f in candidates]}"
        )
    return exact[0]


def export_group(
    mfa: mfa_reader.MFAReader,
    out_dir: Path,
    pieces: dict[str, int],
    right_margin: dict[str, int] | None = None,
) -> dict[str, dict[str, Any]]:
    """Export each piece as PNG and write imagenes.json in out_dir.

    right_margin adds empty columns on the right of the named pieces.
    """
    out_dir.mkdir(parents=True, exist_ok=True)
    metadata: dict[str, dict[str, Any]] = {}
    for name, handle in pieces.items():
        img = mfa.decode_image(handle).convert("RGBA")
        if img.width == 0 or img.height == 0:
            raise ValueError(f"Empty image for {name} (handle {handle})")
        margin = (right_margin or {}).get(name, 0)
        if margin:
            padded = Image.new("RGBA", (img.width + margin, img.height), (0, 0, 0, 0))
            padded.paste(img, (0, 0))
            img = padded
        info = mfa.get_image_info(handle)
        filename = f"{name}.png"
        save_deterministic_png(img, out_dir / filename)
        metadata[name] = {
            "archivo": filename,
            "imagen": handle,
            "ancho": img.width,
            "alto": img.height,
            "hotspot": [info.hotspot_x, info.hotspot_y],
        }
    payload = {"schema_version": 1, "piezas": metadata}
    json_bytes = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    (out_dir / "imagenes.json").write_bytes(json_bytes)
    return metadata


def export_ui_images(mfa_path: Path, out_dir: Path) -> dict[str, dict[str, dict[str, Any]]]:
    """Export efectos/, tarjeta/, titulo/, menu/, personajes/ and data_select/ under out_dir."""
    with mfa_reader.MFAReader(mfa_path) as mfa:
        efectos_meta = export_group(mfa, out_dir / "efectos", dict(EFECTOS))
        tarjeta_meta = export_group(mfa, out_dir / "tarjeta", dict(TARJETA))
        titulo_meta = export_group(mfa, out_dir / "titulo", dict(TITULO))
        menu_meta = export_group(mfa, out_dir / "menu", dict(MENU))
        personajes_meta = export_group(
            mfa, out_dir / "personajes", dict(PERSONAJES), PERSONAJES_MARGEN_DERECHO
        )
        data_select_meta = export_group(mfa, out_dir / "data_select", dict(DATA_SELECT))
    return {
        "efectos": efectos_meta,
        "tarjeta": tarjeta_meta,
        "titulo": titulo_meta,
        "menu": menu_meta,
        "personajes": personajes_meta,
        "data_select": data_select_meta,
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export effect icons and act title-card pieces from .mfa."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("out_dir", type=Path, help="Output directory (e.g. port/assets/ui)")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    meta = export_ui_images(args.mfa, args.out_dir)
    for group, pieces in meta.items():
        print(f"{group}: {len(pieces)} images")
        for name, entry in pieces.items():
            print(
                f"  {name}: handle={entry['imagen']} "
                f"{entry['ancho']}x{entry['alto']} hotspot={entry['hotspot']}"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
