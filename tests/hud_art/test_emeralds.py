"""Pruebas de validación y determinismo para las esmeraldas pixel-art (A72).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_*.py"
"""

from __future__ import annotations

import hashlib
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Dict, Set, Tuple

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
if str(PIXEL_ART_DIR) not in sys.path:
    sys.path.insert(0, str(PIXEL_ART_DIR))

import emeralds  # noqa: E402

FUSION_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_DIR))

import mfa_reader  # noqa: E402

EMERALDS_OUT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "esmeraldas"
DATA_SELECT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "data_select" / "esmeraldas"
MAX_COLORS = 7
ADDED_PIXELS = 7


def _sha256_dir(directory: Path) -> Dict[str, str]:
    hashes: Dict[str, str] = {}
    for path in sorted(directory.glob("*.png")):
        hashes[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    return hashes


def _opaque_mask(img: Image.Image) -> Set[Tuple[int, int]]:
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    return {(x, y) for y in range(h) for x in range(w) if px[x, y][3] != 0}


class TestEmeralds(unittest.TestCase):
    """Valida los PNG generados en port/assets/ui/esmeraldas/ y tools/pixel_art/emeralds.py."""

    def test_png_exist_size_rgba_and_binary_alpha(self) -> None:
        for name in emeralds.ALL_EMERALD_NAMES:
            path = EMERALDS_OUT_DIR / f"{name}.png"
            self.assertTrue(path.is_file(), f"Falta el archivo {path}")
            with Image.open(path) as img:
                self.assertEqual(img.mode, "RGBA", f"{name}.png: modo {img.mode}, esperado RGBA")
                self.assertEqual(
                    img.size,
                    (emeralds.WIDTH, emeralds.HEIGHT),
                    f"{name}.png: tamaño {img.size}, esperado {(emeralds.WIDTH, emeralds.HEIGHT)}",
                )
                alpha_values = set(img.getchannel("A").tobytes())
                invalid = alpha_values - {0, 255}
                self.assertFalse(invalid, f"{name}.png: alfa no binario {sorted(invalid)}")

    def test_map_and_png_are_exact_mirrors(self) -> None:
        for y, row in enumerate(emeralds.FACET_MAP):
            self.assertEqual(row, row[::-1], f"Fila {y} del mapa no es simétrica")
        for name in emeralds.ALL_EMERALD_NAMES:
            with Image.open(EMERALDS_OUT_DIR / f"{name}.png") as img:
                rgba = img.convert("RGBA")
            mirrored = rgba.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            self.assertEqual(rgba.tobytes(), mirrored.tobytes(), f"{name}.png no es simétrica")

    def test_silhouette_only_adds_seven_pixels_on_the_left(self) -> None:
        for name, img_id in emeralds.ORIGINAL_EMERALDS:
            with Image.open(emeralds.ORIGINALS_DIR / f"{img_id}.png") as orig_img:
                orig_mask = _opaque_mask(orig_img)
            with Image.open(EMERALDS_OUT_DIR / f"{name}.png") as gen_img:
                gen_mask = _opaque_mask(gen_img)
            self.assertFalse(orig_mask - gen_mask, f"{name}.png: quita píxeles del original")
            added = gen_mask - orig_mask
            self.assertEqual(len(added), ADDED_PIXELS, f"{name}.png: agrega {sorted(added)}")
            self.assertTrue(
                all(x < emeralds.WIDTH // 2 for x, _ in added),
                f"{name}.png: agrega fuera de la mitad izquierda {sorted(added)}",
            )

    def test_at_most_seven_opaque_colors_and_md_multiples(self) -> None:
        for name in emeralds.ALL_EMERALD_NAMES:
            path = EMERALDS_OUT_DIR / f"{name}.png"
            with Image.open(path) as img:
                rgba = img.convert("RGBA")
                px = rgba.load()
                colors = {
                    (px[x, y][0], px[x, y][1], px[x, y][2])
                    for y in range(emeralds.HEIGHT)
                    for x in range(emeralds.WIDTH)
                    if px[x, y][3] == 255
                }
            self.assertGreater(len(colors), 0, f"{name}.png: sin píxeles opacos")
            self.assertLessEqual(
                len(colors),
                MAX_COLORS,
                f"{name}.png: tiene {len(colors)} colores, máximo {MAX_COLORS}",
            )
            for r, g, b in colors:
                self.assertEqual(r % 8, 0, f"{name}.png: canal R={r} no es múltiplo de 8")
                self.assertEqual(g % 8, 0, f"{name}.png: canal G={g} no es múltiplo de 8")
                self.assertEqual(b % 8, 0, f"{name}.png: canal B={b} no es múltiplo de 8")

    def test_data_select_esmeraldas_exist_12x8_rgba_binary_alpha(self) -> None:
        w, h = emeralds.DATA_SELECT_WIDTH, emeralds.DATA_SELECT_HEIGHT
        for name in emeralds.ALL_EMERALD_NAMES:
            path = DATA_SELECT_DIR / f"{name}.png"
            self.assertTrue(path.is_file(), f"Falta el archivo {path}")
            with Image.open(path) as img:
                self.assertEqual(img.mode, "RGBA", f"{name}.png: modo {img.mode}, esperado RGBA")
                self.assertEqual(
                    img.size,
                    (w, h),
                    f"{name}.png: tamaño {img.size}, esperado {(w, h)}",
                )
                alpha_values = set(img.getchannel("A").tobytes())
                invalid = alpha_values - {0, 255}
                self.assertFalse(invalid, f"{name}.png: alfa no binario {sorted(invalid)}")
                self.assertIn(255, alpha_values, f"{name}.png: PNG vacio")

    def test_data_select_esmeraldas_at_most_seven_colors_and_md_multiples(self) -> None:
        w, h = emeralds.DATA_SELECT_WIDTH, emeralds.DATA_SELECT_HEIGHT
        for name in emeralds.ALL_EMERALD_NAMES:
            path = DATA_SELECT_DIR / f"{name}.png"
            with Image.open(path) as img:
                rgba = img.convert("RGBA")
                px = rgba.load()
                colors = {
                    (px[x, y][0], px[x, y][1], px[x, y][2])
                    for y in range(h)
                    for x in range(w)
                    if px[x, y][3] == 255
                }
            self.assertGreater(len(colors), 0, f"{name}.png: sin pixeles opacos")
            self.assertLessEqual(
                len(colors),
                MAX_COLORS,
                f"{name}.png: tiene {len(colors)} colores, maximo {MAX_COLORS}",
            )
            for r, g, b in colors:
                self.assertEqual(r % 8, 0, f"{name}.png: canal R={r} no es multiplo de 8")
                self.assertEqual(g % 8, 0, f"{name}.png: canal G={g} no es multiplo de 8")
                self.assertEqual(b % 8, 0, f"{name}.png: canal B={b} no es multiplo de 8")

    def _data_select_original_mask(self) -> Set[Tuple[int, int]]:
        if not emeralds.MFA_PATH_DEFAULT.exists():
            raise unittest.SkipTest(f"MFA no encontrado en {emeralds.MFA_PATH_DEFAULT}")
        with mfa_reader.MFAReader(emeralds.MFA_PATH_DEFAULT) as mfa:
            img = mfa.decode_image(emeralds.DATA_SELECT_SOURCE_HANDLE).convert("RGBA")
        ox, oy = emeralds.DATA_SELECT_ORIGEN
        w, h = emeralds.DATA_SELECT_WIDTH, emeralds.DATA_SELECT_HEIGHT
        return {
            (x, y)
            for y in range(h)
            for x in range(w)
            if img.getpixel((ox + x, oy + y))[3] > 0
        }

    def test_data_select_silhouette_coincide_con_cluster_del_original(self) -> None:
        """La silueta de 12x8 coincide con el cluster centrado-superior del handle 7574 del .mfa."""
        expected = self._data_select_original_mask()
        self.assertTrue(expected, "El cluster 12x8 del original no tiene pixeles opacos")
        for name in emeralds.ALL_EMERALD_NAMES:
            with Image.open(DATA_SELECT_DIR / f"{name}.png") as gen_img:
                gen_mask = _opaque_mask(gen_img)
            self.assertEqual(gen_mask, expected, f"{name}.png: silueta distinta al cluster 12x8 del original")

    def test_data_select_regeneration_produces_identical_bytes(self) -> None:
        if not emeralds.MFA_PATH_DEFAULT.exists():
            raise unittest.SkipTest(f"MFA no encontrado en {emeralds.MFA_PATH_DEFAULT}")
        saved = _sha256_dir(DATA_SELECT_DIR)
        with tempfile.TemporaryDirectory() as tmpdir:
            emeralds.generate_all(Path(tmpdir))
        self.assertEqual(
            saved, _sha256_dir(DATA_SELECT_DIR), "Regeneracion cambio los PNG del Data Select"
        )

    def test_regeneration_produces_identical_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp1, tempfile.TemporaryDirectory() as tmp2:
            dir1 = Path(tmp1)
            dir2 = Path(tmp2)
            emeralds.generate_all(dir1)
            emeralds.generate_all(dir2)
            hashes1 = _sha256_dir(dir1)
            hashes2 = _sha256_dir(dir2)
            self.assertEqual(hashes1, hashes2, "Dos corridas del generador produjeron bytes distintos")
            saved = _sha256_dir(EMERALDS_OUT_DIR)
            self.assertEqual(saved, hashes1, "Los PNG en port/assets/ui/esmeraldas/ no coinciden con emeralds.py")


if __name__ == "__main__":
    unittest.main()
