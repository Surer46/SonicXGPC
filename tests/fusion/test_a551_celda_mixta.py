"""A551: mixed solidity (full + top_only) cells that form a continuous floor."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "tools" / "fusion"))

import build_collision  # noqa: E402


def _empty_grid() -> list[list[int]]:
    return [[0] * 16 for _ in range(16)]


def _fill_cols(grid: list[list[int]], col_start: int, col_end: int, row_start: int, row_end: int = 16) -> None:
    for r in range(row_start, row_end):
        for c in range(col_start, col_end):
            grid[r][c] = 1


class MixedSolidityContinuousFloorTest(unittest.TestCase):
    def test_mixed_continuous_flat_floor_becomes_top_only(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        # Left side is top_only platform at y=2 (height 14), right side is full solid at y=2 (height 14).
        _fill_cols(top, 0, 7, 2, 16)
        _fill_cols(full, 7, 16, 2, 16)
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNotNone(tile)
        self.assertIsNone(reason)
        assert tile is not None
        self.assertEqual(tile["solidity"], "top_only")
        self.assertEqual(tile["heights"], [14] * 16)
        self.assertEqual(tile["angle"], 0)
        self.assertTrue(tile["widths_exact"])

    def test_mixed_floor_with_2px_step_is_accepted(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        _fill_cols(full, 0, 2, 0, 16)   # height 16
        _fill_cols(top, 2, 16, 2, 16)   # height 14 (step = 2)
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNotNone(tile)
        self.assertIsNone(reason)
        assert tile is not None
        self.assertEqual(tile["solidity"], "top_only")
        self.assertEqual(tile["heights"], [16, 16] + [14] * 14)

    def test_mixed_floor_with_horizontal_strip_is_accepted(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        _fill_cols(top, 0, 8, 2, 5)     # floating 3px plank at y=2
        _fill_cols(full, 8, 16, 2, 5)   # floating 3px solid strip at y=2
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNotNone(tile)
        self.assertIsNone(reason)
        assert tile is not None
        self.assertEqual(tile["solidity"], "top_only")
        self.assertEqual(tile["heights"], [14] * 16)

    def test_mixed_floor_with_step_over_2px_stays_empty(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        _fill_cols(top, 0, 8, 3, 16)    # height 13
        _fill_cols(full, 8, 16, 0, 16)  # height 16 (step = 3 > 2)
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNone(tile)
        self.assertEqual(reason, "solidez_mixta_full_y_top_only")

    def test_mixed_cell_with_empty_column_stays_empty(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        _fill_cols(full, 0, 4, 0, 16)
        _fill_cols(top, 6, 16, 0, 16)   # columns 4 and 5 are empty
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNone(tile)
        self.assertEqual(reason, "solidez_mixta_full_y_top_only")

    def test_mixed_cell_with_ceiling_only_column_stays_empty(self) -> None:
        full = _empty_grid()
        top = _empty_grid()
        _fill_cols(full, 0, 8, 0, 4)    # ceiling touching top edge
        _fill_cols(top, 8, 16, 0, 4)
        tile, reason = build_collision.analyze_cell_16x16(full, top)
        self.assertIsNone(tile)
        self.assertEqual(reason, "solidez_mixta_full_y_top_only")

    def test_unmixed_full_and_top_only_keep_their_solidity(self) -> None:
        empty = _empty_grid()
        grid = _empty_grid()
        _fill_cols(grid, 0, 16, 4, 16)

        tile_full, reason_full = build_collision.analyze_cell_16x16(grid, empty)
        self.assertIsNotNone(tile_full)
        self.assertIsNone(reason_full)
        assert tile_full is not None
        self.assertEqual(tile_full["solidity"], "full")
        self.assertEqual(tile_full["heights"], [12] * 16)

        tile_top, reason_top = build_collision.analyze_cell_16x16(empty, grid)
        self.assertIsNotNone(tile_top)
        self.assertIsNone(reason_top)
        assert tile_top is not None
        self.assertEqual(tile_top["solidity"], "top_only")
        self.assertEqual(tile_top["heights"], [12] * 16)


if __name__ == "__main__":
    unittest.main()
