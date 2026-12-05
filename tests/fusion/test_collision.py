"""Unit and integration tests for tools/fusion/build_collision.py.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py" -v
"""

from __future__ import annotations

import contextlib
import io
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import mfa_reader  # noqa: E402

DUMP_DIR = Path(
    r"C:\ProyectosNE\SXGPC\decompiled\_nebula\Dumps\Sonic XG Classic Community's Cut"
)
MFA_PATH = DUMP_DIR / "SonicXGClassic-compressed 16by9ONLY.mfa"
IMAGES_DIR = DUMP_DIR / "Images"
CLASSIFICATION_PATH = FUSION_TOOLS_DIR / "final_fall_collision_objects.json"
ACT1_JSON_PATH = REPO_ROOT / "port" / "assets" / "final_fall" / "collision" / "act1.json"
ACT2_JSON_PATH = REPO_ROOT / "port" / "assets" / "final_fall" / "collision" / "act2.json"
REVIEW_MD_PATH = REPO_ROOT / "docs" / "colision_revisar.md"


def _empty_grid() -> list[list[int]]:
    return [[0] * 16 for _ in range(16)]


def _parse_review_md_cells(md_path: Path) -> dict[tuple[str, str], set[tuple[int, int]]]:
    """Parse cell coordinates (cx, cy) per (act, layer) from docs/colision_revisar.md."""
    text = md_path.read_text(encoding="utf-8")
    out: dict[tuple[str, str], set[tuple[int, int]]] = {}
    row_re = re.compile(
        r"^\|\s*(Final Fall Act [12])\s*\|\s*([AB])\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*`([^`]+)`\s*\|$"
    )
    for line in text.splitlines():
        m = row_re.match(line.strip())
        if m:
            act, layer, cx, cy = m.group(1), m.group(2), int(m.group(3)), int(m.group(4))
            out.setdefault((act, layer), set()).add((cx, cy))
    return out


class TestSyntheticCollision(unittest.TestCase):
    """Synthetic collision tests with hand-written literal expected values (no .mfa required)."""

    def test_full_cell_has_flagged_angle_255(self) -> None:
        grid = [[1] * 16 for _ in range(16)]
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16],
                "widths": [16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16],
                "angle": 255,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_empty_cell_returns_none(self) -> None:
        grid = _empty_grid()
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(tile)
        self.assertIsNone(reason)

    def test_flat_half_height_floor(self) -> None:
        grid = _empty_grid()
        for y in range(8, 16):
            for x in range(16):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8],
                "widths": [0, 0, 0, 0, 0, 0, 0, 0, 16, 16, 16, 16, 16, 16, 16, 16],
                "angle": 0,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_ramp_slash_45_rising_right_angle_224(self) -> None:
        # "/" ramp: heights = 1..16 (rising to the right at 45 degrees -> angle 224 / 0xE0)
        grid = _empty_grid()
        for x in range(16):
            h = x + 1
            for y in range(16 - h, 16):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
                "widths": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
                "angle": 224,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_ramp_backslash_45_descending_right_angle_32(self) -> None:
        # "\" ramp: heights = 16..1 (descending to the right at 45 degrees -> angle 32 / 0x20)
        grid = _empty_grid()
        for x in range(16):
            h = 16 - x
            for y in range(16 - h, 16):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [16, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
                "widths": [-1, -2, -3, -4, -5, -6, -7, -8, -9, -10, -11, -12, -13, -14, -15, 16],
                "angle": 32,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_hanging_ceiling_4px_negative_heights_angle_128(self) -> None:
        grid = _empty_grid()
        for y in range(4):
            for x in range(16):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [-4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4],
                "widths": [16, 16, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "angle": 128,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_left_wall_4px_negative_widths_angle_64(self) -> None:
        grid = _empty_grid()
        for y in range(16):
            for x in range(4):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [16, 16, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "widths": [-4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4],
                "angle": 64,
                "solidity": "full",
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)
        self.assertEqual(build_collision.reconstruct_from_widths(tile["widths"]), grid)

    def test_right_wall_4px_positive_widths_angle_192(self) -> None:
        grid = _empty_grid()
        for y in range(16):
            for x in range(12, 16):
                grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 16, 16, 16],
                "widths": [4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
                "angle": 192,
                "solidity": "full",
            },
        )

    def test_cell_with_internal_gap_goes_to_review(self) -> None:
        # Solid block with a 4x4 internal hole in the middle
        grid = [[1] * 16 for _ in range(16)]
        for y in range(6, 10):
            for x in range(6, 10):
                grid[y][x] = 0
        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(tile)
        self.assertEqual(reason, "columna_arriba_y_abajo + fila_izquierda_y_derecha")

        # Floating island inside cell (touches no edge)
        grid_float = _empty_grid()
        for y in range(4, 12):
            for x in range(4, 12):
                grid_float[y][x] = 1
        tile_f, reason_f = build_collision.analyze_cell_16x16(grid_float)
        self.assertIsNone(tile_f)
        self.assertEqual(reason_f, "columna_flotante + fila_flotante")

    def test_top_only_platform(self) -> None:
        empty = _empty_grid()
        top_grid = _empty_grid()
        for y in range(12, 16):
            for x in range(16):
                top_grid[y][x] = 1
        tile, reason = build_collision.analyze_cell_16x16(empty, top_grid)
        self.assertIsNone(reason)
        self.assertEqual(
            tile,
            {
                "heights": [4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
                "widths": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 16, 16, 16],
                "angle": 0,
                "solidity": "top_only",
            },
        )

    def test_two_overlapping_pieces_combine_cleanly(self) -> None:
        # Piece 1: bottom 8 rows of cell (0,0); Piece 2: right 8 columns of cell (0,0)
        # Combined: L-shape with heights [8]*8 + [16]*8 and widths [8]*8 + [16]*8
        a_full = Image.new("1", (16, 16), 0)
        b_full = Image.new("1", (16, 16), 0)
        a_top = Image.new("1", (16, 16), 0)
        b_top = Image.new("1", (16, 16), 0)
        draw = ImageDraw.Draw(a_full)
        draw.rectangle([0, 8, 15, 15], fill=1)
        draw.rectangle([8, 0, 15, 15], fill=1)

        doc, reviews = build_collision.build_collision_from_bitmaps(
            16, 16, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthOverlap"},
        )
        self.assertEqual(reviews, [])
        self.assertEqual(doc["layers"]["A"], [[0]])
        self.assertEqual(doc["layers"]["B"], [[-1]])
        self.assertEqual(len(doc["tiles"]), 1)
        self.assertEqual(
            doc["tiles"][0]["heights"],
            [8, 8, 8, 8, 8, 8, 8, 8, 16, 16, 16, 16, 16, 16, 16, 16],
        )
        self.assertEqual(
            doc["tiles"][0]["widths"],
            [8, 8, 8, 8, 8, 8, 8, 8, 16, 16, 16, 16, 16, 16, 16, 16],
        )

    def test_unaligned_piece_crossing_four_cells(self) -> None:
        # 16x16 solid square placed at (6, 10) -> spans x=[6..21], y=[10..25]
        # Crosses 4 cells in a 32x32 map:
        #   (0,0): x=6..15 (10px right), y=10..15 (6px bottom)
        #   (1,0): x=0..5  (6px left),   y=10..15 (6px bottom)
        #   (0,1): x=6..15 (10px right), y=0..9   (10px top)
        #   (1,1): x=0..5  (6px left),   y=0..9   (10px top)
        a_full = Image.new("1", (32, 32), 0)
        b_full = Image.new("1", (32, 32), 0)
        a_top = Image.new("1", (32, 32), 0)
        b_top = Image.new("1", (32, 32), 0)
        ImageDraw.Draw(a_full).rectangle([6, 10, 21, 25], fill=1)

        doc, reviews = build_collision.build_collision_from_bitmaps(
            32, 32, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthUnaligned"},
        )
        self.assertEqual(reviews, [])
        self.assertEqual(doc["layers"]["A"], [[0, 1], [2, 3]])
        self.assertEqual(len(doc["tiles"]), 4)
        # Cell (0,0)
        self.assertEqual(doc["tiles"][0]["heights"], [0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6])
        self.assertEqual(doc["tiles"][0]["widths"], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 10, 10, 10, 10, 10, 10])
        self.assertEqual(doc["tiles"][0]["angle"], 0)
        # Cell (1,0)
        self.assertEqual(doc["tiles"][1]["heights"], [6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        self.assertEqual(doc["tiles"][1]["widths"], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -6, -6, -6, -6, -6, -6])
        self.assertEqual(doc["tiles"][1]["angle"], 0)
        # Cell (0,1)
        self.assertEqual(doc["tiles"][2]["heights"], [0, 0, 0, 0, 0, 0, -10, -10, -10, -10, -10, -10, -10, -10, -10, -10])
        self.assertEqual(doc["tiles"][2]["widths"], [10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0])
        self.assertEqual(doc["tiles"][2]["angle"], 128)
        # Cell (1,1): 6 px wide x 10 px tall -> longer exposed edge is the 10 px left wall (angle 64)
        self.assertEqual(doc["tiles"][3]["heights"], [-10, -10, -10, -10, -10, -10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        self.assertEqual(doc["tiles"][3]["widths"], [-6, -6, -6, -6, -6, -6, -6, -6, -6, -6, 0, 0, 0, 0, 0, 0])
        self.assertEqual(doc["tiles"][3]["angle"], 64)

    def test_unclassified_qualified_object_raises(self) -> None:
        fake_obj = mfa_reader.ObjectItem(
            handle=999, name="MysteryBlock", type_id=2, type_name="Active", qualifiers=[14]
        )
        fake_frame = mfa_reader.FrameData(
            index=9, handle=3, name="Fake", width=64, height=64,
            background_color=[0, 0, 0], flags=0, layers=[],
            objects={999: fake_obj}, instances=[],
        )
        with self.assertRaises(ValueError):
            build_collision.validate_frame_classification(fake_frame, {})


class TestRealFinalFallCollision(unittest.TestCase):
    """Integration tests on real Final Fall Act 1 & Act 2 from the extracted .mfa."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists() or not IMAGES_DIR.exists():
            raise unittest.SkipTest(f"DUMP not found at {DUMP_DIR}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.review_cells = _parse_review_md_cells(REVIEW_MD_PATH)

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_all_qualified_objects_in_classification_file(self) -> None:
        for fi in (9, 10):
            with self.subTest(frame_index=fi):
                fr = self.mfa.read_frame(fi)
                cls_map = build_collision.load_classification(CLASSIFICATION_PATH, fi)
                build_collision.validate_frame_classification(fr, cls_map)
                # Ensure no spring, monitor, spikes, moving block, or falling platform is static
                for h, entry in cls_map.items():
                    lname = entry["name"].lower()
                    if any(
                        kw in lname
                        for kw in ("monitor_", "spring", "spikes", "movingblock", "platformfall", "knux rocks")
                    ):
                        self.assertNotIn(
                            entry["classification"],
                            ("static_solid", "static_platform"),
                            f"Dynamic object {entry['name']} (h={h}) marked static in frame {fi}",
                        )

    def test_pixel_exact_reconstruction_and_contract_for_both_acts(self) -> None:
        expected_switchers = {
            9: {"to_a": 14, "to_b": 16, "toggle": 3},
            10: {"to_a": 6, "to_b": 10, "toggle": 2},
        }
        committed_paths = {9: ACT1_JSON_PATH, 10: ACT2_JSON_PATH}

        for fi in (9, 10):
            with self.subTest(frame_index=fi):
                committed_path = committed_paths[fi]
                self.assertTrue(committed_path.exists(), f"Missing {committed_path}")
                doc = json.loads(committed_path.read_text(encoding="utf-8"))

                # Contract keys & schema checks
                self.assertEqual(doc["schema_version"], 1)
                self.assertEqual(doc["tile_size"], 16)
                self.assertEqual(doc["empty_index"], -1)
                self.assertEqual(doc["flagged_angle"], 255)
                self.assertEqual(doc["source"]["frame_index"], fi)

                tiles = doc["tiles"]
                wc = doc["width_cells"]
                hc = doc["height_cells"]
                self.assertEqual(wc, (doc["width_px"] + 15) // 16)
                self.assertEqual(hc, (doc["height_px"] + 15) // 16)

                # Validate tile palette entries and deduplication
                seen_keys = set()
                recon_h_cache = []
                recon_w_cache = []
                for t in tiles:
                    self.assertEqual(len(t["heights"]), 16)
                    self.assertEqual(len(t["widths"]), 16)
                    self.assertIn(t["solidity"], ("full", "top_only"))
                    self.assertGreaterEqual(t["angle"], 0)
                    self.assertLessEqual(t["angle"], 255)
                    key = (tuple(t["heights"]), tuple(t["widths"]), t["angle"], t["solidity"])
                    self.assertNotIn(key, seen_keys, "Duplicate tile in palette")
                    seen_keys.add(key)
                    gh = build_collision.reconstruct_from_heights(t["heights"])
                    gw = build_collision.reconstruct_from_widths(t["widths"])
                    self.assertEqual(gh, gw, "heights and widths disagree on tile pixels")
                    recon_h_cache.append(gh)
                    recon_w_cache.append(gw)

                # Validate layer indices and first-appearance palette order (A then B, row-major)
                next_new_idx = 0
                for lname in ("A", "B"):
                    rows = doc["layers"][lname]
                    self.assertEqual(len(rows), hc)
                    for row in rows:
                        self.assertEqual(len(row), wc)
                        for idx in row:
                            self.assertGreaterEqual(idx, -1)
                            self.assertLess(idx, len(tiles))
                            if idx >= next_new_idx:
                                self.assertEqual(idx, next_new_idx, "Palette not ordered by first appearance")
                                next_new_idx += 1
                self.assertEqual(next_new_idx, len(tiles))

                # Validate layer_switchers counts and (y, x) ordering
                switchers = doc["layer_switchers"]
                sw_counts = {"to_a": 0, "to_b": 0, "toggle": 0}
                prev_yx = (-10**9, -10**9)
                for sw in switchers:
                    sw_counts[sw["kind"]] += 1
                    cur_yx = (sw["y"], sw["x"])
                    self.assertGreaterEqual(cur_yx, prev_yx, "layer_switchers not sorted by (y, x)")
                    prev_yx = cur_yx
                self.assertEqual(sw_counts, expected_switchers[fi])

                # Pixel-by-pixel verification against rasterization (docs/PLAN.md 3.1 acceptance)
                fr = self.mfa.read_frame(fi)
                cls_map = build_collision.load_classification(CLASSIFICATION_PATH, fi)
                a_full, b_full, a_top, b_top, _ = build_collision.rasterize_frame_collision(
                    self.mfa, fr, cls_map, images_dir=IMAGES_DIR
                )
                bw = wc * 16
                for lname, orig_full, orig_top in [("A", a_full, a_top), ("B", b_full, b_top)]:
                    rev_set = self.review_cells.get((fr.name, lname), set())
                    rows = doc["layers"][lname]
                    mismatches_outside_review = 0
                    for cy in range(hc):
                        y0 = cy * 16
                        f_strip = orig_full.crop((0, y0, bw, y0 + 16)).convert("L").tobytes()
                        t_strip = orig_top.crop((0, y0, bw, y0 + 16)).convert("L").tobytes()
                        row = rows[cy]
                        for cx in range(wc):
                            idx = row[cx]
                            if (cx, cy) in rev_set:
                                self.assertEqual(idx, -1, f"Review cell {(cx, cy)} must be empty (-1)")
                                continue
                            x0 = cx * 16
                            orig_f_grid = [
                                [1 if f_strip[r * bw + x0 + c] else 0 for c in range(16)]
                                for r in range(16)
                            ]
                            orig_t_grid = [
                                [1 if t_strip[r * bw + x0 + c] else 0 for c in range(16)]
                                for r in range(16)
                            ]
                            if idx == -1:
                                if any(any(r) for r in orig_f_grid) or any(any(r) for r in orig_t_grid):
                                    mismatches_outside_review += 1
                            else:
                                expected_grid = orig_t_grid if tiles[idx]["solidity"] == "top_only" else orig_f_grid
                                other_grid = orig_f_grid if tiles[idx]["solidity"] == "top_only" else orig_t_grid
                                if any(any(r) for r in other_grid):
                                    mismatches_outside_review += 1
                                elif recon_h_cache[idx] != expected_grid or recon_w_cache[idx] != expected_grid:
                                    mismatches_outside_review += 1
                    self.assertEqual(
                        mismatches_outside_review,
                        0,
                        f"Found {mismatches_outside_review} mismatched cells outside colision_revisar.md in {fr.name} layer {lname}",
                    )

    def test_regeneration_determinism_and_matches_committed_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            for fi, committed in [(9, ACT1_JSON_PATH), (10, ACT2_JSON_PATH)]:
                with self.subTest(frame_index=fi):
                    out_1 = tmp / f"act_{fi}_1.json"
                    out_2 = tmp / f"act_{fi}_2.json"
                    with contextlib.redirect_stdout(io.StringIO()):
                        rc1 = build_collision.main([
                            "build",
                            "--mfa", str(MFA_PATH),
                            "--images", str(IMAGES_DIR),
                            "--frame-index", str(fi),
                            "--classification", str(CLASSIFICATION_PATH),
                            "--out", str(out_1),
                        ])
                        rc2 = build_collision.main([
                            "build",
                            "--mfa", str(MFA_PATH),
                            "--images", str(IMAGES_DIR),
                            "--frame-index", str(fi),
                            "--classification", str(CLASSIFICATION_PATH),
                            "--out", str(out_2),
                        ])
                    self.assertEqual(rc1, 0)
                    self.assertEqual(rc2, 0)
                    b1 = out_1.read_bytes()
                    b2 = out_2.read_bytes()
                    self.assertEqual(b1, b2, "Two runs did not produce identical bytes")
                    self.assertEqual(b1, committed.read_bytes(), f"Regenerated output differs from {committed}")


if __name__ == "__main__":
    unittest.main()
