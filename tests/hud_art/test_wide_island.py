"""Pruebas de la textura ancha de la isla derecha de Final Fall 2 (A186).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_wide_island.py"
"""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
if str(PIXEL_ART_DIR) not in sys.path:
    sys.path.insert(0, str(PIXEL_ART_DIR))

import wide_island  # noqa: E402


class TestWideIsland(unittest.TestCase):
    """Comprueba que tools/pixel_art/wide_island.py reproduce el PNG del repositorio."""

    def test_output_matches_repository_png(self) -> None:
        self.assertTrue(wide_island.DEFAULT_SOURCE.is_file(), f"Falta {wide_island.DEFAULT_SOURCE}")
        self.assertTrue(wide_island.DEFAULT_OUTPUT.is_file(), f"Falta {wide_island.DEFAULT_OUTPUT}")

        with Image.open(wide_island.DEFAULT_SOURCE) as src:
            generated = wide_island.build_wide_island(src)

        with Image.open(wide_island.DEFAULT_OUTPUT) as stored_raw:
            stored = stored_raw.convert("RGBA")

        self.assertEqual(generated.size, (wide_island.OUTPUT_WIDTH, wide_island.OUTPUT_HEIGHT))
        self.assertEqual(stored.size, (wide_island.OUTPUT_WIDTH, wide_island.OUTPUT_HEIGHT))
        self.assertEqual(generated.tobytes(), stored.tobytes(), "La salida no coincide píxel a píxel")
