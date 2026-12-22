"""Unit and integration tests for tools/fusion/export_intro.py and presentacion assets.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_export_intro.py"
"""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PRESENTACION_DIR = REPO_ROOT / "port" / "assets" / "ui" / "presentacion"
LOGO_DIR = REPO_ROOT / "port" / "assets" / "ui" / "logo"
AUDIO_DIR = REPO_ROOT / "port" / "assets" / "audio"

FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))


class TestExportIntro(unittest.TestCase):
    """Integration tests over port/assets/ui/presentacion/ and intro audio."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.meta = json.loads(
            (PRESENTACION_DIR / "presentacion.json").read_text(encoding="utf-8")
        )
        cls.audio = json.loads(
            (AUDIO_DIR / "audio.json").read_text(encoding="utf-8")
        )

    def test_schema_and_required_static_pieces(self) -> None:
        self.assertEqual(self.meta["schema_version"], 1)
        self.assertEqual(self.meta["escena_origen"], 0)
        piezas = self.meta["piezas"]
        for key, expected_handle, expected_size in (
            ("fondo_sega_16x9", 7050, (427, 240)),
            ("fondo_sega_4x3", 1449, (320, 240)),
            ("logo_sega", 1450, (123, 38)),
        ):
            with self.subTest(pieza=key):
                self.assertIn(key, piezas)
                self.assertEqual(piezas[key]["imagen"], expected_handle)
                self.assertEqual(
                    (piezas[key]["ancho"], piezas[key]["alto"]), expected_size
                )

    def test_all_declared_files_exist_with_exact_size_and_no_extras(self) -> None:
        piezas = self.meta["piezas"]
        declared = {entry["archivo"] for entry in piezas.values()}
        actual = {
            p.relative_to(PRESENTACION_DIR).as_posix()
            for p in PRESENTACION_DIR.rglob("*.png")
            if p.is_file()
        }
        self.assertEqual(actual, declared)

        for key, entry in piezas.items():
            with self.subTest(pieza=key):
                path = PRESENTACION_DIR / entry["archivo"]
                self.assertTrue(path.is_file(), f"Falta {path}")
                with Image.open(path) as img:
                    self.assertEqual(
                        img.size, (entry["ancho"], entry["alto"])
                    )
                self.assertIsInstance(entry["hotspot"], list)
                self.assertEqual(len(entry["hotspot"]), 2)

    def test_runner_animations_reference_valid_pieces(self) -> None:
        piezas = self.meta["piezas"]
        animaciones = self.meta["animaciones"]
        self.assertEqual(set(animaciones.keys()), {"active", "active_2", "active_3"})
        for key_prefix, runner in animaciones.items():
            for anim_idx, rol in (("0", "heroes"), ("1", "villanos")):
                self.assertIn(anim_idx, runner["animaciones"])
                anim = runner["animaciones"][anim_idx]
                self.assertEqual(anim["rol"], rol)
                for dir_code in ("0", "16"):
                    with self.subTest(corredor=key_prefix, anim=anim_idx, dir=dir_code):
                        d = anim["direcciones"][dir_code]
                        self.assertTrue(d["orden_cuadros"])
                        self.assertEqual(len(d["orden_cuadros"]), len(d["cuadros"]))
                        self.assertGreater(d["velocidad_min"], 0)
                        for frame_key, handle in zip(
                            d["orden_cuadros"], d["cuadros"]
                        ):
                            self.assertIn(frame_key, piezas)
                            self.assertEqual(piezas[frame_key]["imagen"], handle)

    def test_title_letters_recompose_logo_xg_pixel_for_pixel(self) -> None:
        logo_xg = Image.open(LOGO_DIR / "logo_xg.png").convert("RGBA")
        logo_info = self.meta["logo_titulo"]
        self.assertEqual((logo_info["ancho"], logo_info["alto"]), logo_xg.size)

        piezas = self.meta["piezas"]
        sonic_entry = piezas["titulo_sonic"]
        xg_entry = piezas["titulo_xg"]

        sonic = Image.open(PRESENTACION_DIR / sonic_entry["archivo"]).convert("RGBA")
        xg = Image.open(PRESENTACION_DIR / xg_entry["archivo"]).convert("RGBA")

        # Verify recomposition by 'origen' and by hotspot anchor.
        rebuilt_origin = Image.new("RGBA", logo_xg.size, (0, 0, 0, 0))
        rebuilt_origin.alpha_composite(xg, tuple(xg_entry["origen"]))
        rebuilt_origin.alpha_composite(sonic, tuple(sonic_entry["origen"]))
        self.assertEqual(rebuilt_origin.tobytes(), logo_xg.tobytes())

        hx, hy = logo_info["hotspot"]
        rebuilt_hotspot = Image.new("RGBA", logo_xg.size, (0, 0, 0, 0))
        rebuilt_hotspot.alpha_composite(
            xg, (hx - xg_entry["hotspot"][0], hy - xg_entry["hotspot"][1])
        )
        rebuilt_hotspot.alpha_composite(
            sonic, (hx - sonic_entry["hotspot"][0], hy - sonic_entry["hotspot"][1])
        )
        self.assertEqual(rebuilt_hotspot.tobytes(), logo_xg.tobytes())

    def test_intro_audio_registered_and_titlescreen_not_duplicated(self) -> None:
        entries = self.audio["audios"]
        by_id: dict[str, list[dict]] = {}
        for e in entries:
            by_id.setdefault(e["id"], []).append(e)

        for sound_id, expected_rel in (
            ("sega", "efectos/sega.ogg"),
            ("sonic_3d_blast", "efectos/sonic_3d_blast.wav"),
        ):
            with self.subTest(audio=sound_id):
                self.assertEqual(len(by_id.get(sound_id, [])), 1)
                entry = by_id[sound_id][0]
                self.assertEqual(entry["archivo"], expected_rel)
                self.assertEqual(entry["categoria"], "efectos")
                self.assertIn(0, entry["escenas"])
                self.assertTrue((AUDIO_DIR / expected_rel).is_file())

        self.assertEqual(len(by_id.get("titlescreen", [])), 1)


if __name__ == "__main__":
    unittest.main()
