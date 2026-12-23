"""Pruebas de las piezas de los menús táctiles (A205).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_touch_menu.py"
"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Dict

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
if str(PIXEL_ART_DIR) not in sys.path:
    sys.path.insert(0, str(PIXEL_ART_DIR))

import touch_menu  # noqa: E402

OUT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "menu_tactil"
SEAM_WIDTHS = (104, 288, 360)


def _files(directory: Path) -> Dict[str, bytes]:
    return {
        p.name: p.read_bytes()
        for p in sorted(directory.glob("*"))
        if p.suffix in (".png", ".json")
    }


def _soft_color_allowed(name: str, r: int, g: int, b: int) -> bool:
    """Colores que pueden ser semitransparentes: halos, sombras y brillos."""
    if name.startswith("medallon_halo_"):
        return (r, g, b) == touch_menu.HALO_COLOR
    if name.startswith("medallon_sombra_"):
        return r == g == b  # sombra negra, brillo blanco o su mezcla
    if name.startswith("placa_reflejo_"):
        return r == g == b == 255
    if name.startswith("placa_"):
        return r >= g >= b and b <= touch_menu.HALO_COLOR[2]  # sombra y resplandor
    return False


class TestTouchMenu(unittest.TestCase):
    """Valida tools/pixel_art/touch_menu.py y port/assets/ui/menu_tactil/."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.images, cls.meta = touch_menu.build_pieces()

    def test_saved_files_match_generator(self) -> None:
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            touch_menu.generate_all(Path(first))
            touch_menu.generate_all(Path(second))
            generated = _files(Path(first))
            self.assertTrue(generated == _files(Path(second)), "El generador no es determinista")
        saved = _files(OUT_DIR)
        self.assertEqual(sorted(saved), sorted(generated), "Faltan o sobran archivos en menu_tactil/")
        different = [name for name in generated if generated[name] != saved[name]]
        self.assertFalse(different, f"Difieren del generador: {different}")

    def test_saved_json_pieces_exist_with_their_size(self) -> None:
        path = OUT_DIR / "piezas.json"
        self.assertTrue(path.is_file(), f"Falta {path}")
        pieces = json.loads(path.read_text(encoding="utf-8"))["piezas"]
        self.assertEqual(len(pieces), len(self.images))
        for piece in pieces:
            file = OUT_DIR / piece["archivo"]
            self.assertTrue(file.is_file(), f"Falta {file}")
            with Image.open(file) as image:
                self.assertEqual(image.mode, "RGBA", piece["nombre"])
                self.assertEqual(image.size, (piece["ancho"], piece["alto"]), piece["nombre"])

    def test_catalog_has_the_mockup_pieces(self) -> None:
        names = set(self.images)
        expected = []
        for r in (64, 56, 54, 48, 38, 34, 25):
            expected += [f"medallon_aro_{r}_normal", f"medallon_aro_{r}_elegido",
                         f"medallon_sombra_{r}", f"medallon_halo_{r}"]
        for h in (26, 28, 30, 31, 34, 37, 46):
            expected.append(f"placa_reflejo_{h}")
            for state in ("normal", "elegida", "roja", "pulsada"):
                expected += [f"placa_{h}_{state}_{part}" for part in ("izq", "centro", "der")]
        for r in (8, 10, 12, 19):
            expected += [f"boton_{r}_normal", f"boton_{r}_pulsado"]
        expected += [f"icono_{n}" for n in
                     ("volver", "flecha_izquierda", "flecha_derecha", "pausa", "reproducir", "engrane")]
        expected += ["interruptor_apagado", "interruptor_encendido", "cinta", "punto",
                     "punto_activo", "letras_oro", "letras_plata"]
        self.assertFalse([n for n in expected if n not in names])

    def test_medal_rings_have_a_transparent_center(self) -> None:
        for r in touch_menu.MEDAL_RADII:
            for suffix in ("normal", "elegido"):
                alpha = self.images[f"medallon_aro_{r}_{suffix}"].getchannel("A")
                half = r // 2
                center = alpha.crop((r + 1 - half, r - half, r + 2 + half, r + 1 + half))
                self.assertEqual(center.getextrema(), (0, 0), f"radio {r} {suffix}")

    def test_plates_have_no_seams(self) -> None:
        for h in touch_menu.PLATE_HEIGHTS:
            for state in touch_menu.PLATE_STATES:
                for width in SEAM_WIDTHS:
                    assembled = touch_menu.assemble_plate(self.images, width, h, state)
                    whole = touch_menu.plate(width, h, state)
                    self.assertEqual(assembled.size, whole.size)
                    self.assertTrue(
                        assembled.tobytes() == whole.tobytes(),
                        f"Costura en placa {h} {state} a {width} px",
                    )

    def test_ribbon_repeats_without_seam(self) -> None:
        self.assertEqual(self.images["cinta"].width % touch_menu.RIBBON_PERIOD, 0)
        self.assertEqual(touch_menu.RIBBON_PERIOD % 12, 0, "Los cuadros miden 6 px: periodo de 12")

    def test_only_halos_shadows_and_glints_are_translucent(self) -> None:
        for name, image in self.images.items():
            colors = image.getcolors(image.width * image.height)
            bad = [c for _, c in colors if 0 < c[3] < 255 and not _soft_color_allowed(name, *c[:3])]
            self.assertFalse(bad, f"{name}: píxeles semitransparentes {bad[:3]}")

    def test_big_letters_cover_the_base_font(self) -> None:
        font = json.loads((touch_menu.FONT_DIR / "fuente.json").read_text(encoding="utf-8"))
        glyphs = self.meta["letra_grande"]["glifos"]
        self.assertEqual("".join(glyphs), font["orden"])
        for name in ("letras_oro", "letras_plata"):
            for char, (x, y, w, h) in glyphs.items():
                self.assertIsNotNone(self.images[name].crop((x, y, x + w, y + h)).getbbox(), f"{name} {char}")


if __name__ == "__main__":
    unittest.main()
