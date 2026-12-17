"""Pruebas de validación y determinismo para la fuente y piezas de interfaz (A75).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_ui_font.py"
"""

from __future__ import annotations

import hashlib
import json
import string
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

import ui_font  # noqa: E402

FUENTE_OUT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "fuente"
REQUIRED_GLYPHS = set(string.ascii_uppercase + string.digits + ":<>")


def _sha256_tree(directory: Path) -> Dict[str, str]:
    hashes: Dict[str, str] = {}
    for path in sorted(directory.iterdir()):
        if path.is_file() and path.suffix in (".png", ".json"):
            hashes[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    return hashes


class TestUiFont(unittest.TestCase):
    """Valida port/assets/ui/fuente/ y el generador tools/pixel_art/ui_font.py."""

    def test_required_glyphs_exist_and_match_atlas_pixels(self) -> None:
        source = json.loads(ui_font.DEFAULT_FONT_JSON.read_text(encoding="utf-8"))
        out_json_path = FUENTE_OUT_DIR / "fuente.json"
        atlas_path = FUENTE_OUT_DIR / "atlas.png"
        self.assertTrue(out_json_path.is_file(), f"Falta {out_json_path}")
        self.assertTrue(atlas_path.is_file(), f"Falta {atlas_path}")

        engine_data = json.loads(out_json_path.read_text(encoding="utf-8"))
        glyphs = engine_data["glifos"]
        self.assertTrue(
            REQUIRED_GLYPHS.issubset(glyphs.keys()),
            f"Faltan glifos: {sorted(REQUIRED_GLYPHS - set(glyphs.keys()))}",
        )

        with Image.open(atlas_path) as im:
            self.assertEqual(im.mode, "RGBA")
            px = im.load()
            for ch in sorted(REQUIRED_GLYPHS):
                rect = glyphs[ch]
                rows = source["glifos"][ch]
                self.assertEqual(rect["w"], source["ancho"])
                self.assertEqual(rect["h"], source["alto"])
                for y, row in enumerate(rows):
                    for x, cell in enumerate(row):
                        actual = px[rect["x"] + x, rect["y"] + y]
                        expected = ui_font.WHITE if cell == "#" else ui_font.TRANSPARENT
                        self.assertEqual(
                            actual,
                            expected,
                            f"Glifo {ch!r} píxel ({x},{y}) distinto en atlas.png",
                        )

    def test_piece_pngs_exist_and_match_source_json(self) -> None:
        pieces = json.loads(ui_font.DEFAULT_PIECES_JSON.read_text(encoding="utf-8"))
        for name in ui_font.PIECE_NAMES:
            path = FUENTE_OUT_DIR / f"{name}.png"
            self.assertTrue(path.is_file(), f"Falta {path}")
            spec = pieces[name]
            palette = {k: ui_font.parse_hex_rgb(v) for k, v in spec["paleta"].items()}
            rows = spec["filas"]
            with Image.open(path) as im:
                self.assertEqual(im.mode, "RGBA")
                self.assertEqual(im.size, (len(rows[0]), len(rows)))
                px = im.load()
                for y, row in enumerate(rows):
                    for x, ch in enumerate(row):
                        expected = ui_font.TRANSPARENT if ch == "." else palette[ch]
                        self.assertEqual(
                            px[x, y],
                            expected,
                            f"Pieza {name}.png píxel ({x},{y}) distinto",
                        )

    def test_regeneration_produces_identical_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp1, tempfile.TemporaryDirectory() as tmp2:
            dir1 = Path(tmp1)
            dir2 = Path(tmp2)
            ui_font.generate_all(dir1)
            ui_font.generate_all(dir2)
            hashes1 = _sha256_tree(dir1)
            hashes2 = _sha256_tree(dir2)
            self.assertEqual(hashes1, hashes2, "Dos corridas de ui_font.py dieron bytes distintos")
            saved = _sha256_tree(FUENTE_OUT_DIR)
            self.assertEqual(
                saved,
                hashes1,
                "port/assets/ui/fuente/ no coincide byte a byte con ui_font.py",
            )


if __name__ == "__main__":
    unittest.main()
