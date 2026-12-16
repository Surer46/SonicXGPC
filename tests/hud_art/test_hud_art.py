"""Pruebas de validación y determinismo para el arte nuevo del HUD (B9).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_*.py"
"""

from __future__ import annotations

import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Dict, Tuple

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
HUD_TOOLS_DIR = REPO_ROOT / "tools" / "hud_art"
if str(HUD_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(HUD_TOOLS_DIR))

import make_hud_art  # noqa: E402

HUD_ART_DIR = REPO_ROOT / "port" / "assets" / "ui" / "hud"
HUD_LAYOUTS_PATH = REPO_ROOT / "port" / "engine" / "presentation" / "hud" / "hud_layouts.json"

EXPECTED_SIZES: Dict[str, Tuple[int, int]] = {
    "pause.png": (14, 14),
    "glyph_apostrophe.png": (5, 6),
    "efecto_super.png": (16, 14),
    "caja_super.png": (32, 32),
}


def _sha256_dir(directory: Path) -> Dict[str, str]:
    hashes: Dict[str, str] = {}
    for path in sorted(directory.glob("*.png")):
        hashes[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    return hashes


class TestHudArt(unittest.TestCase):
    """Valida los PNG generados en port/assets/ui/hud/ y el script generador."""

    def test_png_exist_size_and_rgba(self) -> None:
        for filename, expected_size in EXPECTED_SIZES.items():
            path = HUD_ART_DIR / filename
            self.assertTrue(path.is_file(), f"Falta el archivo {path}")
            with Image.open(path) as img:
                self.assertEqual(img.mode, "RGBA", f"{filename}: modo {img.mode}, esperado RGBA")
                self.assertEqual(img.size, expected_size, f"{filename}: tamaño {img.size}, esperado {expected_size}")

    def test_no_semitransparent_pixels(self) -> None:
        for filename in EXPECTED_SIZES:
            path = HUD_ART_DIR / filename
            with Image.open(path) as img:
                alpha_values = set(img.getchannel("A").tobytes())
                invalid = alpha_values - {0, 255}
                self.assertFalse(invalid, f"{filename}: píxeles semitransparentes con alfa {sorted(invalid)}")

    def test_generator_is_deterministic_and_matches_committed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp1, tempfile.TemporaryDirectory() as tmp2:
            dir1 = Path(tmp1)
            dir2 = Path(tmp2)
            make_hud_art.generate_all(dir1)
            make_hud_art.generate_all(dir2)
            hashes1 = _sha256_dir(dir1)
            hashes2 = _sha256_dir(dir2)
            self.assertEqual(hashes1, hashes2, "Dos corridas del generador produjeron hashes distintos")
            committed = _sha256_dir(HUD_ART_DIR)
            self.assertEqual(committed, hashes1, "Los PNG en port/assets/ui/hud/ no coinciden con make_hud_art.py")

    def test_hud_layouts_references_exist(self) -> None:
        data = json.loads(HUD_LAYOUTS_PATH.read_text(encoding="utf-8"))
        paths = [
            data["estilos"]["pausa"]["textura"],
            data["glifos"]["apostrofo"],
        ]
        for item in data["efectos"]["iconos"]:
            self.assertNotIn("off", item, f"Clave 'off' sobrante en {item}")
            paths.append(item["textura"])
        for res_path in paths:
            self.assertTrue(res_path.startswith("res://"), f"Ruta inválida: {res_path}")
            disk_path = REPO_ROOT / "port" / res_path.removeprefix("res://")
            self.assertTrue(disk_path.is_file(), f"Ruta en hud_layouts.json no existe: {disk_path}")

    def test_caja_super_composes_emerald_into_monitor_712(self) -> None:
        base_path = REPO_ROOT / "port" / "assets" / "final_fall" / "images" / "712.png"
        with (
            Image.open(base_path).convert("RGBA") as base,
            Image.open(HUD_ART_DIR / "efecto_super.png").convert("RGBA") as icon,
            Image.open(HUD_ART_DIR / "caja_super.png").convert("RGBA") as box,
        ):
            ox, oy = make_hud_art.SUPER_BOX_ICON_AT
            bpx = base.load()
            ipx = icon.load()
            cpx = box.load()
            for y in range(box.height):
                for x in range(box.width):
                    if ox <= x < ox + icon.width and oy <= y < oy + icon.height:
                        ip = ipx[x - ox, y - oy]
                        expected = ip if ip[3] == 255 else make_hud_art.MONITOR_SCREEN_BG
                        self.assertEqual(cpx[x, y], expected, f"Píxel interior ({x}, {y}) no coincide")
                    else:
                        self.assertEqual(cpx[x, y], bpx[x, y], f"Píxel exterior ({x}, {y}) alterado")


if __name__ == "__main__":
    unittest.main()
