"""Unit and integration tests for tools/fusion/export_logo.py and port/assets/ui/logo/.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
FUSION_TESTS_DIR = REPO_ROOT / "tests" / "fusion"
for _p in (FUSION_TOOLS_DIR, FUSION_TESTS_DIR):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import export_logo  # noqa: E402
import mfa_reader  # noqa: E402
from test_mfa_reader import MFA_PATH  # noqa: E402

LOGO_OUT_DIR = REPO_ROOT / "port" / "assets" / "ui" / "logo"


class TestLogoAssets(unittest.TestCase):
    """Integration tests verifying exported 'SONIC XG+ CLASSIC' logo assets."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f"MFA not found at {MFA_PATH}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.orig_3350 = cls.mfa.decode_image(3350).convert("RGBA")
        cls.orig_568 = cls.mfa.decode_image(568).convert("RGBA")
        cls.orig_2223 = cls.mfa.decode_image(2223).convert("RGBA")
        cls.logo_json = json.loads((LOGO_OUT_DIR / "logo.json").read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_exported_dimensions_match_declared_literals(self) -> None:
        expected = {
            "logo_full.png": (151, 96),
            "logo_xg.png": (151, 70),
            "logo_parts.png": (376, 172),
        }
        for filename, size in expected.items():
            with self.subTest(file=filename):
                path = LOGO_OUT_DIR / filename
                self.assertTrue(path.exists(), f"Missing {path}")
                with Image.open(path) as im:
                    self.assertEqual(im.size, size)

    def test_strict_original_palette_and_binary_alpha(self) -> None:
        # Union of opaque RGB colors across original logo handles 3350, 568, 2223
        orig_palette: set[tuple[int, int, int]] = set()
        for orig in (self.orig_3350, self.orig_568, self.orig_2223):
            for r, g, b, a in orig.get_flattened_data():
                if a > 0:
                    orig_palette.add((r, g, b))

        for filename in ("logo_full.png", "logo_xg.png", "logo_parts.png"):
            with self.subTest(file=filename):
                with Image.open(LOGO_OUT_DIR / filename) as im:
                    rgba = im.convert("RGBA")
                    for r, g, b, a in rgba.get_flattened_data():
                        self.assertIn(a, (0, 255), f"Non-binary alpha {a} in {filename}")
                        if a == 255:
                            self.assertIn(
                                (r, g, b),
                                orig_palette,
                                f"New color {(r, g, b)} not in original logo palette in {filename}",
                            )

    def test_polish_counts_match_literals_and_stay_within_three_percent(self) -> None:
        expected = {
            "logo_full": (24, 10930),
            "logo_xg": (2, 8761),
            "logo_parts": (11, 15797),
        }
        for key, (exact_polish, exact_opaque_orig) in expected.items():
            with self.subTest(image=key):
                entry = self.logo_json["images"][key]
                self.assertEqual(entry["polish_pixels_changed"], exact_polish)
                self.assertEqual(len(entry["polish_edits"]), exact_polish)
                self.assertEqual(entry["opaque_pixels_original"], exact_opaque_orig)
                self.assertLessEqual(exact_polish / exact_opaque_orig, 0.03)

    def test_plus_three_concrete_pixels_match_original_x_relative_rows(self) -> None:
        # Three concrete pixels in the '+' of logo_full.png:
        #   - top fill highlight: (138, 52) -> #F87878 (relative row 0/13 = 0.0 of '+' face y=52..65 -> X row y=49)
        #   - lower fill body:    (132, 64) -> #C80000 (relative row 12/13 of '+' face y=52..65 -> X row y=67)
        #   - mid gold border:    (144, 58) -> #F8D800 (relative row 8/16 = 0.5 of '+' fg y=50..66 -> X row y=58)
        samples = [
            ("top_fill", (138, 52), (248, 120, 120, 255), 49),
            ("bottom_fill", (132, 64), (200, 0, 0, 255), 67),
            ("border_mid", (144, 58), (248, 216, 0, 255), 58),
        ]
        with Image.open(LOGO_OUT_DIR / "logo_full.png") as im:
            full = im.convert("RGBA")
            for label, (px, py), expected_rgba, orig_x_row in samples:
                with self.subTest(sample=label):
                    self.assertEqual(full.getpixel((px, py)), expected_rgba)
                    # Original X spans x=10..75 in handle 3350
                    orig_x_row_colors = {
                        self.orig_3350.getpixel((x, orig_x_row)) for x in range(10, 76)
                    }
                    self.assertIn(
                        expected_rgba,
                        orig_x_row_colors,
                        f"Color {expected_rgba} missing from original X at relative row y={orig_x_row}",
                    )

    def test_sonic_and_classic_unchanged_except_listed_polish_edits(self) -> None:
        with (
            Image.open(LOGO_OUT_DIR / "logo_full.png") as im_full,
            Image.open(LOGO_OUT_DIR / "logo_xg.png") as im_xg,
            Image.open(LOGO_OUT_DIR / "logo_parts.png") as im_parts,
        ):
            full = im_full.convert("RGBA")
            xg = im_xg.convert("RGBA")
            parts = im_parts.convert("RGBA")

            # 1) SONIC region (y=0..36) across all three images using sonic_offset from logo.json
            for key, img, orig in (
                ("logo_full", full, self.orig_3350),
                ("logo_xg", xg, self.orig_568),
                ("logo_parts", parts, self.orig_2223),
            ):
                entry = self.logo_json["images"][key]
                sx, sy = entry["sonic_offset"]
                listed_in_region = {
                    (e["x"], e["y"])
                    for e in entry["polish_edits"]
                    if 0 <= e["x"] < 151 and 0 <= e["y"] < 37
                }
                diffs = {
                    (x + sx, y + sy)
                    for y in range(0, 37)
                    for x in range(0, 151)
                    if img.getpixel((x + sx, y + sy)) != orig.getpixel((x, y))
                }
                self.assertEqual(diffs, listed_in_region, f"Unexpected SONIC diffs in {key}")
                self.assertEqual(diffs, {(33, 13)})

            # 2) CLASSIC region in logo_full.png (x=26..122, y=70..95)
            entry_full = self.logo_json["images"]["logo_full"]
            cx, cy = entry_full["classic_offset"]
            listed_classic_full = {
                (e["x"], e["y"])
                for e in entry_full["polish_edits"]
                if 70 <= e["y"] < 96
            }
            diffs_classic_full = {
                (x + cx, y + cy)
                for y in range(70, 96)
                for x in range(0, 151)
                if full.getpixel((x + cx, y + cy)) != self.orig_3350.getpixel((x, y))
            }
            self.assertEqual(diffs_classic_full, listed_classic_full)
            self.assertEqual(len(diffs_classic_full), 22)

            # 3) CLASSIC region in logo_parts.png (x=98..287, y=86..130)
            entry_parts = self.logo_json["images"]["logo_parts"]
            pcx, pcy = entry_parts["classic_offset"]
            listed_classic_parts = {
                (e["x"], e["y"])
                for e in entry_parts["polish_edits"]
                if 80 <= e["y"] < 140
            }
            diffs_classic_parts = {
                (x + pcx, y + pcy)
                for y in range(80, 140)
                for x in range(90, 295)
                if parts.getpixel((x + pcx, y + pcy)) != self.orig_2223.getpixel((x, y))
            }
            self.assertEqual(diffs_classic_parts, listed_classic_parts)
            self.assertEqual(len(diffs_classic_parts), 9)

    def test_logo_json_schema_and_regeneration_byte_determinism(self) -> None:
        self.assertEqual(self.logo_json["schema_version"], 1)
        self.assertEqual(self.logo_json["source_frame_index"], 1)
        self.assertEqual(self.logo_json["source_object_handle"], 30)
        self.assertEqual(self.logo_json["plus_glyph"]["height_without_extrusion"], 17)
        self.assertEqual(self.logo_json["plus_glyph"]["face_height"], 14)
        self.assertEqual(self.logo_json["plus_glyph"]["pixel_count"], 458)

        expected_handles = {"logo_full": 3350, "logo_xg": 568, "logo_parts": 2223}
        expected_hotspots = {"logo_full": [75, 35], "logo_xg": [75, 35], "logo_parts": [75, 35]}
        expected_actions = {"logo_full": [-13, 11], "logo_xg": [103, 45], "logo_parts": [103, 45]}

        for key, handle in expected_handles.items():
            entry = self.logo_json["images"][key]
            self.assertEqual(entry["source_handle"], handle)
            self.assertEqual(entry["original_hotspot"], expected_hotspots[key])
            self.assertEqual(entry["hotspot"], expected_hotspots[key])
            self.assertEqual(entry["original_action_point"], expected_actions[key])
            self.assertEqual(entry["action_point"], expected_actions[key])
            self.assertEqual(entry["xg_offset"], [-6, 0])
            self.assertEqual(entry["plus_pixels_changed"], 458)

        # Regenerate twice in temp directories and compare byte-for-byte with committed outputs
        with tempfile.TemporaryDirectory() as tmpdir:
            dir_a = Path(tmpdir) / "run_a"
            dir_b = Path(tmpdir) / "run_b"
            for out_d in (dir_a, dir_b):
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc = export_logo.main([str(MFA_PATH), str(out_d)])
                self.assertEqual(rc, 0)

            for fname in ("logo_full.png", "logo_xg.png", "logo_parts.png", "logo.json"):
                bytes_a = (dir_a / fname).read_bytes()
                bytes_b = (dir_b / fname).read_bytes()
                bytes_committed = (LOGO_OUT_DIR / fname).read_bytes()
                self.assertEqual(bytes_a, bytes_b, f"Non-deterministic bytes across runs for {fname}")
                self.assertEqual(bytes_a, bytes_committed, f"Committed {fname} out of sync with export_logo.py")


if __name__ == "__main__":
    unittest.main()
