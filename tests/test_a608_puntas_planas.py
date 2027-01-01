"""A608: flat platform tips must carry angle 0 without touching slopes, arches, launch ramps or loops."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "tools" / "fusion"))

import build_collision  # noqa: E402


def _build(full: Image.Image) -> dict:
    empty = Image.new("1", full.size, 0)
    doc, _ = build_collision.build_collision_from_bitmaps(
        full.width,
        full.height,
        full,
        full,
        empty,
        empty,
        {"mfa": "synthetic", "frame_index": 0, "frame_name": "synthetic"},
    )
    return doc


def _cell(doc: dict, cx: int, cy: int) -> dict | None:
    idx = doc["layers"]["A"][cy][cx]
    return None if idx == build_collision.EMPTY_INDEX else doc["tiles"][idx]


class FlatPlatformTipTest(unittest.TestCase):
    def _make_tip_bitmap(self, mirrored: bool) -> Image.Image:
        # 64x64: flat platform top at y=31 (height=1 in row cy=1), 4px overhang on tip cell,
        # rounded/steep side below so compute_neighborhood_angle produces a steep angle (~30/224).
        full = Image.new("1", (64, 64), 0)
        draw = ImageDraw.Draw(full)
        draw.rectangle([0, 31, 35, 39], fill=1)
        draw.rectangle([0, 40, 33, 47], fill=1)
        draw.rectangle([0, 48, 31, 63], fill=1)
        if mirrored:
            full = full.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        return full

    def test_right_and_left_flat_tips_become_zero(self) -> None:
        for mirrored in (False, True):
            full = self._make_tip_bitmap(mirrored)
            doc = _build(full)
            cx = 1 if mirrored else 2
            tile = _cell(doc, cx, 1)
            self.assertIsNotNone(tile)
            self.assertEqual(tile["angle"], 0, f"mirrored={mirrored}, heights={tile['heights']}")
            # Verify raw neighborhood angle alone was indeed non-zero (steep).
            raw_ang = build_collision.compute_neighborhood_angle(
                full.convert("L").tobytes(), full.width, full.height, cx, 1
            )
            self.assertIsNotNone(raw_ang)
            self.assertNotIn(raw_ang, (0, 255))

    def test_slope_and_thin_step_unchanged(self) -> None:
        # 45-degree-ish rising slope across cells (0,2)->(1,1)->(2,0)
        w, h = 64, 64
        full = Image.new("1", (w, h), 0)
        for x in range(w):
            top_y = max(0, h - 1 - x)
            for y in range(top_y, h):
                full.putpixel((x, y), 1)
        doc = _build(full)
        # Slope cell (1, 2) has steep climbing angle (224), not 0.
        slope_tile = _cell(doc, 1, 2)
        self.assertIsNotNone(slope_tile)
        self.assertGreater(min(slope_tile["angle"], 256 - slope_tile["angle"]), 16)

    def test_curved_wall_arch_lip_unchanged(self) -> None:
        # Synthetic cell grid mimicking a tall flat top (h=16) right above a curved/overhang wall.
        def _tile(heights: list[int], angle: int) -> dict:
            return {
                "heights": heights,
                "widths": [16] * 16,
                "angle": angle,
                "solidity": "full",
                "widths_exact": True,
            }

        grid = [
            [None, None, None],
            [_tile([16] * 16, 255), _tile([16, 16, 16] + [0] * 13, 64), None],
            [_tile([16] * 16, 255), _tile([-8, -4] + [0] * 14, 70), None],
        ]
        raw = [[cell is not None for cell in row] for row in grid]
        self.assertFalse(build_collision._is_flat_platform_tip(grid, raw, 1, 1))

    def test_launch_ramp_tip_keeps_slope_angle(self) -> None:
        # Ramp rising from left (0,2) through (1,1) to a short tip peaking in (2,1) and falling to air.
        def _tile(heights: list[int], angle: int) -> dict:
            return {
                "heights": heights,
                "widths": [16] * 16,
                "angle": angle,
                "solidity": "full",
                "widths_exact": True,
            }

        behind = _tile([0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 224)
        # Tip rises from 10 to 14 then falls to 0 columns -> not flat, and _ramp_tip_angle gives 224.
        tip = _tile([10, 11, 12, 13, 14, 10, 6, 2, 0, 0, 0, 0, 0, 0, 0, 0], 0)
        grid = [
            [None, None, None],
            [behind, tip, None],
            [None, None, None],
        ]
        raw = [[cell is not None for cell in row] for row in grid]
        self.assertFalse(build_collision._is_flat_platform_tip(grid, raw, 1, 1))
        self.assertEqual(build_collision._ramp_tip_angle(grid, 1, 1), 224)

    def test_loop_curve_cell_unchanged(self) -> None:
        # Curved cell with negative/ceiling heights or non-flat columns must not be flattened.
        def _tile(heights: list[int], angle: int) -> dict:
            return {
                "heights": heights,
                "widths": [16] * 16,
                "angle": angle,
                "solidity": "full",
                "widths_exact": True,
            }

        # Ceiling overhang tip on a loop
        ceil_tip = _tile([0] * 12 + [-13, -14, -15, 16], 181)
        flat_nb = _tile([16] * 16, 255)
        grid = [
            [None, None, None],
            [None, ceil_tip, flat_nb],
            [None, None, None],
        ]
        raw = [[cell is not None for cell in row] for row in grid]
        self.assertFalse(build_collision._is_flat_platform_tip(grid, raw, 1, 1))

        # Curved ramp corner where solid columns vary in height
        curved = _tile([0] * 12 + [1, 2, 3, 4], 224)
        grid2 = [
            [None, None, None],
            [None, curved, _tile([4] * 16, 0)],
            [None, None, None],
        ]
        raw2 = [[cell is not None for cell in row] for row in grid2]
        self.assertFalse(build_collision._is_flat_platform_tip(grid2, raw2, 1, 1))


if __name__ == "__main__":
    unittest.main()
