#!/usr/bin/env python3
"""Exporta el arte de los controles táctiles y los iconos de mando (A81).

Produce PNG RGBA deterministas (alfa 0 o 255) en el directorio indicado:

  - palanca_base.png, palanca_perilla.png y las cuatro flechas de la palanca;
  - botones táctiles (salto, super, cambio, vacío y pausa), con sus pulsados;
  - iconos de mando en la subcarpeta mando/;
  - imagenes.json con archivo, ancho, alto, origen y recorte de cada pieza.

Uso:
  python -I -B tools/pixel_art/touch_art.py <carpeta-controls> <carpeta-salida>
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Dict, Optional, Sequence, Tuple

from PIL import Image

RGBA = Tuple[int, int, int, int]
TRANSPARENT: RGBA = (0, 0, 0, 0)
MAGENTA: Tuple[int, int, int] = (255, 0, 255)

PALANCA_SIZE = 512
PALANCA_REDUCIDA = 128
ALFA_UMBRAL = 128

ORIGEN_PALANCA = "better_touch_controls/Better Touch Controls/Data/Game/Menu/VirtualDpad.png"
ORIGEN_BOTONES = "refined_mtc_3f59c/Refined MTC/Data/Sprites/Global/TouchControls.gif"
ORIGEN_MANDO = "refined_mtc_3f59c/Refined MTC/Data/Sprites/Global/SuperButtons.gif"

# nombre, archivo de salida, origen lógico, recorte (x, y, ancho, alto), lado de flecha
PIEZAS: Tuple[Tuple[str, str, str, Tuple[int, int, int, int], Optional[str]], ...] = (
    # Palanca: los recortes van sobre la imagen ya reducida a 128x128.
    ("palanca_base", "palanca_base.png", "palanca", (0, 0, 64, 64), None),
    ("palanca_perilla", "palanca_perilla.png", "palanca", (5, 83, 40, 40), None),
    ("palanca_flecha_arriba", "palanca_flecha_arriba.png", "palanca", (64, 64, 64, 64), "arriba"),
    ("palanca_flecha_abajo", "palanca_flecha_abajo.png", "palanca", (64, 64, 64, 64), "abajo"),
    ("palanca_flecha_izquierda", "palanca_flecha_izquierda.png", "palanca", (64, 64, 64, 64), "izquierda"),
    ("palanca_flecha_derecha", "palanca_flecha_derecha.png", "palanca", (64, 64, 64, 64), "derecha"),
    # Botones de TouchControls.gif (magenta transparente).
    ("salto", "salto.png", "botones", (60, 1, 48, 48), None),
    ("salto_pulsado", "salto_pulsado.png", "botones", (60, 50, 48, 48), None),
    ("super", "super.png", "botones", (142, 34, 32, 32), None),
    ("super_pulsado", "super_pulsado.png", "botones", (109, 34, 32, 32), None),
    ("cambio", "cambio.png", "botones", (142, 67, 32, 32), None),
    ("cambio_pulsado", "cambio_pulsado.png", "botones", (109, 67, 32, 32), None),
    ("vacio", "vacio.png", "botones", (142, 1, 32, 32), None),
    ("vacio_pulsado", "vacio_pulsado.png", "botones", (109, 1, 32, 32), None),
    ("pausa", "pausa.png", "botones", (60, 99, 14, 15), None),
    # Iconos de mando de SuperButtons.gif (magenta transparente), 20x20.
    ("xbox_a", "mando/xbox_a.png", "mando", (1, 1, 20, 20), None),
    ("xbox_b", "mando/xbox_b.png", "mando", (22, 1, 20, 20), None),
    ("xbox_x", "mando/xbox_x.png", "mando", (43, 1, 20, 20), None),
    ("xbox_y", "mando/xbox_y.png", "mando", (64, 1, 20, 20), None),
    ("ps_cruz", "mando/ps_cruz.png", "mando", (1, 22, 20, 20), None),
    ("ps_circulo", "mando/ps_circulo.png", "mando", (22, 22, 20, 20), None),
    ("ps_cuadrado", "mando/ps_cuadrado.png", "mando", (43, 22, 20, 20), None),
    ("ps_triangulo", "mando/ps_triangulo.png", "mando", (64, 22, 20, 20), None),
    ("nintendo_a", "mando/nintendo_a.png", "mando", (1, 43, 20, 20), None),
    ("nintendo_b", "mando/nintendo_b.png", "mando", (22, 43, 20, 20), None),
    ("nintendo_x", "mando/nintendo_x.png", "mando", (43, 43, 20, 20), None),
    ("nintendo_y", "mando/nintendo_y.png", "mando", (64, 43, 20, 20), None),
    ("cruceta_arriba", "mando/cruceta_arriba.png", "mando", (113, 43, 20, 20), None),
    ("cruceta_derecha", "mando/cruceta_derecha.png", "mando", (134, 43, 20, 20), None),
    ("cruceta_abajo", "mando/cruceta_abajo.png", "mando", (155, 43, 20, 20), None),
    ("cruceta_izquierda", "mando/cruceta_izquierda.png", "mando", (176, 43, 20, 20), None),
)

ORIGENES: Dict[str, str] = {
    "palanca": ORIGEN_PALANCA,
    "botones": ORIGEN_BOTONES,
    "mando": ORIGEN_MANDO,
}


def preparar_palanca(path: Path) -> Image.Image:
    """Reduce la palanca a 128x128 con vecino más cercano y alfa binario."""
    with Image.open(path) as raw:
        reducida = raw.convert("RGBA").resize(
            (PALANCA_REDUCIDA, PALANCA_REDUCIDA), resample=Image.Resampling.NEAREST
        )
    px = reducida.load()
    for y in range(PALANCA_REDUCIDA):
        for x in range(PALANCA_REDUCIDA):
            r, g, b, a = px[x, y]
            if a < ALFA_UMBRAL:
                px[x, y] = TRANSPARENT
            else:
                px[x, y] = (r, g, b, 255)
    return reducida


def preparar_magenta(path: Path) -> Image.Image:
    """Abre un GIF y vuelve transparente el magenta (255, 0, 255)."""
    with Image.open(path) as raw:
        img = raw.convert("RGBA")
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, _ = px[x, y]
            if (r, g, b) == MAGENTA:
                px[x, y] = TRANSPARENT
            else:
                px[x, y] = (r, g, b, 255)
    return img


def recortar_flecha(region: Image.Image, lado: str) -> Image.Image:
    """Deja en la región (64x64) solo la flecha del lado indicado, en su sitio."""
    if lado not in ("arriba", "abajo", "izquierda", "derecha"):
        raise ValueError(f"Lado de flecha inválido: {lado!r}")
    w, h = region.size
    salida = Image.new("RGBA", (w, h), TRANSPARENT)
    src = region.load()
    dst = salida.load()
    for y in range(h):
        for x in range(w):
            pixel = src[x, y]
            if pixel[3] == 0:
                continue
            if y < h // 4:
                zona = "arriba"
            elif y >= h - h // 4:
                zona = "abajo"
            elif x < w // 2:
                zona = "izquierda"
            else:
                zona = "derecha"
            if zona == lado:
                dst[x, y] = pixel
    return salida


def generate_all(controls_dir: Path, out_dir: Path) -> Dict[str, Dict[str, object]]:
    """Exporta todas las piezas y imagenes.json; devuelve sus metadatos."""
    controls_dir = Path(controls_dir)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    fuentes: Dict[str, Image.Image] = {
        "palanca": preparar_palanca(controls_dir / ORIGEN_PALANCA),
        "botones": preparar_magenta(controls_dir / ORIGEN_BOTONES),
        "mando": preparar_magenta(controls_dir / ORIGEN_MANDO),
    }

    piezas: Dict[str, Dict[str, object]] = {}
    for nombre, archivo, fuente, (x, y, w, h), lado in PIEZAS:
        img = fuentes[fuente].crop((x, y, x + w, y + h))
        if lado is not None:
            img = recortar_flecha(img, lado)
        if img.width == 0 or img.height == 0:
            raise ValueError(f"Recorte vacío para {nombre}: {(x, y, w, h)}")
        destino = out_dir / archivo
        destino.parent.mkdir(parents=True, exist_ok=True)
        img.save(destino, format="PNG", optimize=False, compress_level=9)
        piezas[nombre] = {
            "archivo": archivo,
            "ancho": img.width,
            "alto": img.height,
            "origen": ORIGENES[fuente],
            "recorte": [x, y, w, h],
        }

    payload = {"schema_version": 1, "piezas": piezas}
    datos = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    (out_dir / "imagenes.json").write_bytes(datos)
    return piezas


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(
        description="Exporta el arte de los controles táctiles y los iconos de mando (A81)."
    )
    parser.add_argument("controls_dir", type=Path, help="Carpeta con Better Touch Controls y Refined MTC.")
    parser.add_argument("out_dir", type=Path, help="Directorio de salida (port/assets/ui/tactil).")
    args = parser.parse_args(argv)

    piezas = generate_all(args.controls_dir, args.out_dir)
    for nombre, datos in piezas.items():
        print(f"{nombre:24s} {datos['archivo']:32s} {datos['ancho']}x{datos['alto']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
