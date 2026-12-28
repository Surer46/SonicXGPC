"""Unit and integration tests for tools/fusion/build_collision.py.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py" -v
"""

from __future__ import annotations

import json
import math
import re
import sys
import tempfile
import unittest
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import mfa_reader  # noqa: E402
from tests.procesos import run_tool  # noqa: E402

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


LOOP_CENTERS_X_PX = (3512, 5268, 8998)
LOOP_WINDOW_CELLS = 40
MAX_CONTOUR_ANGLE_DEVIATION = 16


def _circular_mean(a: int, b: int) -> float:
    """Mean of two Mega Drive angles, wrapping at 256."""
    delta = ((b - a + 128) % 256) - 128
    return (a + delta / 2.0) % 256.0


def _circular_diff(angle: int, reference: float) -> float:
    """Signed distance from angle to reference in -128..127 (angles wrap at 256)."""
    return ((angle - reference + 128.0) % 256.0) - 128.0


def _enclosed_empty_holes(
    solid: list[list[bool]], x_lo: int, x_hi: int
) -> list[list[tuple[int, int]]]:
    """Flood-fill empty cells inside the x window and keep components that do not
    touch the window border (the loop holes)."""
    hc = len(solid)
    wc = len(solid[0])
    seen = [[False] * wc for _ in range(hc)]
    holes: list[list[tuple[int, int]]] = []
    for start_y in range(hc):
        for start_x in range(x_lo, x_hi):
            if solid[start_y][start_x] or seen[start_y][start_x]:
                continue
            comp: list[tuple[int, int]] = []
            queue = deque([(start_x, start_y)])
            seen[start_y][start_x] = True
            touches_border = False
            while queue:
                x, y = queue.popleft()
                comp.append((x, y))
                if x == x_lo or x == x_hi - 1 or y == 0 or y == hc - 1:
                    touches_border = True
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if x_lo <= nx < x_hi and 0 <= ny < hc:
                        if not solid[ny][nx] and not seen[ny][nx]:
                            seen[ny][nx] = True
                            queue.append((nx, ny))
            if not touches_border:
                holes.append(comp)
    return holes


def _parse_review_md_sections(
    md_path: Path,
) -> tuple[
    dict[tuple[str, str], dict[tuple[int, int], str]],
    dict[tuple[str, str], dict[tuple[int, int], str]],
]:
    """Parse empty and approx-width cell maps (cx, cy) -> reason from docs/colision_revisar.md."""
    text = md_path.read_text(encoding="utf-8")
    empty_out: dict[tuple[str, str], dict[tuple[int, int], str]] = {}
    approx_out: dict[tuple[str, str], dict[tuple[int, int], str]] = {}
    row_re = re.compile(
        r"^\|\s*(Final Fall Act [12])\s*\|\s*([AB])\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*`([^`]+)`\s*\|$"
    )
    section: str | None = None
    for line in text.splitlines():
        stripped = line.strip()
        if stripped == "## Celdas vacías (no representables)":
            section = "empty"
            continue
        if stripped == "## Celdas con anchos aproximados":
            section = "approx"
            continue
        m = row_re.match(stripped)
        if m and section is not None:
            act, layer, cx, cy, reason = (
                m.group(1),
                m.group(2),
                int(m.group(3)),
                int(m.group(4)),
                m.group(7),
            )
            target = empty_out if section == "empty" else approx_out
            target.setdefault((act, layer), {})[(cx, cy)] = reason
    return empty_out, approx_out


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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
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
                "widths_exact": True,
            },
        )

    def test_approx_widths_both_edges_right_longer(self) -> None:
        # (a) Ceiling overhang: exact heights, row 3 has left 3 px and right 5 px -> w = 5
        grid = _empty_grid()
        for y in range(3):
            for x in range(16):
                grid[y][x] = 1
        for x in range(3):
            grid[3][x] = 1
        for x in range(11, 16):
            grid[3][x] = 1

        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertEqual(reason, "fila_izquierda_y_derecha")
        self.assertEqual(
            tile,
            {
                "heights": [-4, -4, -4, -3, -3, -3, -3, -3, -3, -3, -3, -4, -4, -4, -4, -4],
                "widths": [16, 16, 16, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "angle": 128,
                "solidity": "full",
                "widths_exact": False,
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)

    def test_approx_widths_both_edges_left_longer(self) -> None:
        # (b) Ceiling overhang: exact heights, row 3 has left 7 px and right 4 px -> w = -7
        grid = _empty_grid()
        for y in range(3):
            for x in range(16):
                grid[y][x] = 1
        for x in range(7):
            grid[3][x] = 1
        for x in range(12, 16):
            grid[3][x] = 1

        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertEqual(reason, "fila_izquierda_y_derecha")
        self.assertEqual(
            tile,
            {
                "heights": [-4, -4, -4, -4, -4, -4, -4, -3, -3, -3, -3, -3, -4, -4, -4, -4],
                "widths": [16, 16, 16, -7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "angle": 128,
                "solidity": "full",
                "widths_exact": False,
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)

    def test_approx_widths_both_edges_tie_positive(self) -> None:
        # (c) Ceiling overhang: exact heights, row 3 has left 4 px and right 4 px -> tie -> w = 4
        grid = _empty_grid()
        for y in range(3):
            for x in range(16):
                grid[y][x] = 1
        for x in range(4):
            grid[3][x] = 1
        for x in range(12, 16):
            grid[3][x] = 1

        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertEqual(reason, "fila_izquierda_y_derecha")
        self.assertEqual(
            tile,
            {
                "heights": [-4, -4, -4, -4, -3, -3, -3, -3, -3, -3, -3, -3, -4, -4, -4, -4],
                "widths": [16, 16, 16, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "angle": 128,
                "solidity": "full",
                "widths_exact": False,
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)

    def test_approx_widths_floating_row_becomes_zero(self) -> None:
        # (d) Ceiling overhang: exact heights, row 3 has floating solid pixels (x=5..10) -> w = 0
        grid = _empty_grid()
        for y in range(3):
            for x in range(16):
                grid[y][x] = 1
        for x in range(5, 11):
            grid[3][x] = 1

        tile, reason = build_collision.analyze_cell_16x16(grid)
        self.assertEqual(reason, "fila_flotante")
        self.assertEqual(
            tile,
            {
                "heights": [-3, -3, -3, -3, -3, -4, -4, -4, -4, -4, -4, -3, -3, -3, -3, -3],
                "widths": [16, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                "angle": 128,
                "solidity": "full",
                "widths_exact": False,
            },
        )
        self.assertEqual(build_collision.reconstruct_from_heights(tile["heights"]), grid)

    def test_column_top_and_bottom_remains_empty_in_map_and_review(self) -> None:
        # (e) Cell with columna_arriba_y_abajo stays empty (-1) and goes to empty review
        a_full = Image.new("1", (16, 16), 0)
        b_full = Image.new("1", (16, 16), 0)
        a_top = Image.new("1", (16, 16), 0)
        b_top = Image.new("1", (16, 16), 0)
        draw = ImageDraw.Draw(a_full)
        draw.rectangle([0, 0, 15, 2], fill=1)
        draw.rectangle([0, 13, 15, 15], fill=1)

        doc, reviews = build_collision.build_collision_from_bitmaps(
            16, 16, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthColGap"},
        )
        self.assertEqual(doc["layers"]["A"], [[-1]])
        self.assertEqual(doc["layers"]["B"], [[-1]])
        self.assertEqual(doc["tiles"], [])
        self.assertEqual(len(reviews), 1)
        self.assertEqual(reviews[0]["kind"], "empty")
        self.assertEqual(reviews[0]["reason"], "columna_arriba_y_abajo")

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
        self.assertTrue(doc["tiles"][0]["widths_exact"])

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
        for t in doc["tiles"]:
            self.assertTrue(t["widths_exact"])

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

    def test_flat_platform_edges_and_wall_base_get_floor_angle(self) -> None:
        # 5x4 cells (80x64 px):
        # - Flat platform top at y=18..47 spanning x=12..43:
        #     (0,1) left edge: 4 cols x 14 rows (raw 0xC0 -> must become 0x00)
        #     (1,1) interior: 16 cols x 14 rows (0x00)
        #     (2,1) right edge: 12 cols x 14 rows (raw 0x40 -> must become 0x00)
        #     (0,2) and (2,2): vertical sides below (must stay 0xC0 and 0x40)
        # - Flat floor at y=56..63 (h=8) from x=0..79, meeting the right side of the
        #   platform at (2,3): L-shaped inside corner (raw 0x40 -> must become 0x00).
        # - Isolated vertical wall at x=64..67, y=16..47 (cell (4,1) has no interior floor
        #   neighbor -> must stay 0x40).
        a_full = Image.new("1", (80, 64), 0)
        b_full = Image.new("1", (80, 64), 0)
        a_top = Image.new("1", (80, 64), 0)
        b_top = Image.new("1", (80, 64), 0)
        draw = ImageDraw.Draw(a_full)
        draw.rectangle([12, 18, 43, 63], fill=1)
        draw.rectangle([0, 56, 79, 63], fill=1)
        draw.rectangle([64, 16, 67, 47], fill=1)

        doc, reviews = build_collision.build_collision_from_bitmaps(
            80, 64, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthPlatformEdge"},
        )
        self.assertEqual(reviews, [])
        tiles = doc["tiles"]
        la = doc["layers"]["A"]

        # Platform top corners become flat floor (0x00).
        self.assertEqual(tiles[la[1][0]]["angle"], 0)
        self.assertEqual(tiles[la[1][1]]["angle"], 0)
        self.assertEqual(tiles[la[1][2]]["angle"], 0)
        # Vertical platform sides below stay wall angles (0xC0 / 0x40).
        self.assertEqual(tiles[la[2][0]]["angle"], 192)
        self.assertEqual(tiles[la[2][2]]["angle"], 64)
        # L-shaped wall-floor bases at (0,3) and (2,3) become flat floor (0x00).
        self.assertEqual(tiles[la[3][0]]["angle"], 0)
        self.assertEqual(tiles[la[3][2]]["angle"], 0)
        # Isolated vertical wall at (4,1) keeps wall angle (0x40).
        self.assertEqual(tiles[la[1][4]]["angle"], 64)

    def test_hanging_wall_base_floor_angle(self) -> None:
        def _build_hanging_0x40(nb_floor_h: int = 7) -> int:
            a_full = Image.new("1", (32, 16), 0)
            b_full = Image.new("1", (32, 16), 0)
            a_top = Image.new("1", (32, 16), 0)
            b_top = Image.new("1", (32, 16), 0)
            draw = ImageDraw.Draw(a_full)
            # Cell (0,0): hanging ceiling [-9]*8, full wall [16, 16], floor shelf [7]*6.
            draw.rectangle([0, 0, 7, 8], fill=1)
            draw.rectangle([8, 0, 9, 15], fill=1)
            draw.rectangle([10, 9, 15, 15], fill=1)
            # Cell (1,0): flat floor neighbor with height nb_floor_h.
            draw.rectangle([16, 16 - nb_floor_h, 31, 15], fill=1)
            doc, reviews = build_collision.build_collision_from_bitmaps(
                32, 16, a_full, b_full, a_top, b_top,
                {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthHang0x40"},
            )
            self.assertEqual(reviews, [])
            return doc["tiles"][doc["layers"]["A"][0][0]]["angle"]

        # Exact Act 1 (213, 70) hanging wall base: raw 0x40 -> 0x00.
        self.assertEqual(_build_hanging_0x40(nb_floor_h=7), 0)
        # Neighbor with different floor height -> keeps 0x40.
        self.assertEqual(_build_hanging_0x40(nb_floor_h=8), 64)

        def _apply_single_cell(heights: list[int], angle: int) -> int:
            doc = {
                "width_cells": 2,
                "height_cells": 1,
                "tiles": [
                    {
                        "heights": heights,
                        "widths": [-10] * 9 + [8] * 7,
                        "angle": angle,
                        "solidity": "full",
                        "widths_exact": True,
                    },
                    {
                        "heights": [7] * 16,
                        "widths": [0] * 9 + [16] * 7,
                        "angle": 0,
                        "solidity": "full",
                        "widths_exact": True,
                    },
                ],
                "layers": {"A": [[0, 1]], "B": [[-1, -1]]},
            }
            build_collision.apply_flat_floor_wall_base_to_doc(doc)
            return doc["tiles"][doc["layers"]["A"][0][0]]["angle"]

        # Any 0-height column -> keeps 0x40.
        self.assertEqual(_apply_single_cell([0] + [-9] * 7 + [16, 16] + [7] * 6, 64), 64)
        # No full column (h == 16) on wall side -> keeps 0x40.
        self.assertEqual(_apply_single_cell([-9] * 10 + [7] * 6, 64), 64)

        # Mirror with 0xC0: floor shelf [7]*6 on left, full wall [16, 16], hanging ceiling [-9]*8.
        a_full = Image.new("1", (32, 16), 0)
        b_full = Image.new("1", (32, 16), 0)
        a_top = Image.new("1", (32, 16), 0)
        b_top = Image.new("1", (32, 16), 0)
        draw = ImageDraw.Draw(a_full)
        draw.rectangle([0, 9, 15, 15], fill=1)
        draw.rectangle([16, 9, 21, 15], fill=1)
        draw.rectangle([22, 0, 23, 15], fill=1)
        draw.rectangle([24, 0, 31, 8], fill=1)
        doc_m, reviews_m = build_collision.build_collision_from_bitmaps(
            32, 16, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthHang0xC0"},
        )
        self.assertEqual(reviews_m, [])
        self.assertEqual(doc_m["tiles"][doc_m["layers"]["A"][0][1]]["angle"], 0)


def _build_shapes(
    size: tuple[int, int], *rects: tuple[int, int, int, int]
) -> tuple[dict, bytes]:
    """Build a collision doc from full-solid rectangles; also return the filled bitmap."""
    a_full, b_full, a_top, b_top = (Image.new("1", size, 0) for _ in range(4))
    for rect in rects:
        ImageDraw.Draw(a_full).rectangle(rect, fill=1)
    doc, _ = build_collision.build_collision_from_bitmaps(
        *size, a_full, b_full, a_top, b_top,
        {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthA256"},
    )
    filled, _ = build_collision.fill_edge_notches(
        a_full.convert("L").tobytes(), a_top.convert("L").tobytes(), *size
    )
    return doc, filled


def _angle_at(doc: dict, cx: int, cy: int, layer: str = "A") -> int:
    return doc["tiles"][doc["layers"][layer][cy][cx]]["angle"]


class TestExtendNearEdge(unittest.TestCase):
    """A497: opt-in rule extend_near_edge extends floating runs within 2 px of an edge."""

    def test_floating_rows_extend_to_closer_edge(self) -> None:
        cases = [
            # (start_col, end_col_excl, expected_width, expected_exact)
            (2, 15, 14, True),    # gap_lo=2, gap_hi=1 -> extends right (+14)
            (1, 14, -14, True),   # gap_lo=1, gap_hi=2 -> extends left (-14)
            (1, 15, 15, True),    # gap_lo=1, gap_hi=1 -> tie goes right (+15)
            (3, 13, 0, False),    # gap_lo=3, gap_hi=3 -> untouched (0, approx)
        ]
        for start, end, expected_w, expected_exact in cases:
            with self.subTest(start=start, end=end):
                grid = _empty_grid()
                for c in range(start, end):
                    grid[0][c] = 1
                for r in range(1, 16):
                    for c in range(16):
                        grid[r][c] = 1

                tile_off, _ = build_collision.analyze_cell_16x16(grid)
                self.assertIsNotNone(tile_off)
                self.assertFalse(tile_off["widths_exact"])
                self.assertEqual(tile_off["widths"][0], 0)

                tile_on, reason_on = build_collision.analyze_cell_16x16(grid, extend_near_edge=True)
                self.assertIsNotNone(tile_on)
                self.assertEqual(tile_on["widths_exact"], expected_exact)
                self.assertEqual(tile_on["widths"][0], expected_w)
                if expected_exact:
                    self.assertIsNone(reason_on)
                else:
                    self.assertEqual(reason_on, "fila_flotante")

    def test_floating_column_extends_within_2px_only(self) -> None:
        # Column 0..15 have a band from row 1 to row 14 (gap_lo=1, gap_hi=1).
        grid = _empty_grid()
        for r in range(1, 15):
            for c in range(16):
                grid[r][c] = 1

        tile_off, reason_off = build_collision.analyze_cell_16x16(grid)
        self.assertIsNone(tile_off)
        self.assertEqual(reason_off, "columna_flotante")

        tile_on, reason_on = build_collision.analyze_cell_16x16(grid, extend_near_edge=True)
        self.assertIsNotNone(tile_on)
        self.assertIsNone(reason_on)
        self.assertTrue(tile_on["widths_exact"])
        self.assertEqual(tile_on["heights"], [15] * 16)

    def test_edge_anchored_height_is_not_extended(self) -> None:
        # Floor anchored to bottom edge (h=14, gap_lo=2) must NOT grow to 16.
        grid = _empty_grid()
        for r in range(2, 16):
            for c in range(16):
                grid[r][c] = 1
        tile, reason = build_collision.analyze_cell_16x16(grid, extend_near_edge=True)
        self.assertIsNone(reason)
        self.assertEqual(tile["heights"], [14] * 16)
        self.assertEqual(tile["widths"], [0, 0] + [16] * 14)

    def test_rule_enabled_only_in_peak_panic(self) -> None:
        self.assertIn(
            build_collision.RULE_EXTEND_NEAR_EDGE,
            build_collision.load_rules(FUSION_TOOLS_DIR / "peak_panic_collision_objects.json"),
        )
        self.assertNotIn(
            build_collision.RULE_EXTEND_NEAR_EDGE,
            build_collision.load_rules(CLASSIFICATION_PATH),
        )
        self.assertNotIn(
            build_collision.RULE_EXTEND_NEAR_EDGE,
            build_collision.load_rules(FUSION_TOOLS_DIR / "wood_works_collision_objects.json"),
        )

    def test_build_from_bitmaps_keeps_fill_under_thin_before_extend_near_edge(self) -> None:
        # Thin floor at rows 2..14 (row 15 empty, 1 px gap at bottom) in cols 8..15.
        a_full, b_full, a_top, b_top = (Image.new("1", (16, 16), 0) for _ in range(4))
        ImageDraw.Draw(a_full).rectangle((8, 2, 15, 14), fill=1)
        rules = frozenset({build_collision.RULE_FILL_UNDER_THIN, build_collision.RULE_EXTEND_NEAR_EDGE})
        doc, _ = build_collision.build_collision_from_bitmaps(
            16, 16, a_full, b_full, a_top, b_top,
            {"mfa": "synthetic.mfa", "frame_index": 0, "frame_name": "SynthA497"},
            rules=rules,
        )
        tile = doc["tiles"][doc["layers"]["A"][0][0]]
        self.assertEqual(tile["widths"][15], 8)
        self.assertEqual(tile["heights"][8:], [14] * 8)


class TestPlatformTipRules(unittest.TestCase):
    """A256: edge notches, wall-angled ledges and ceiling fringes."""

    def test_shallow_notch_is_filled_flush_with_shorter_lip(self) -> None:
        body = (0, 16, 39, 79)
        upper = (40, 16, 55, 31)
        lower = (40, 48, 45, 63)
        doc, filled = _build_shapes((96, 96), body, upper, lower)
        for y in range(32, 48):
            self.assertTrue(filled[y * 96 + 40] and filled[y * 96 + 45], f"row {y} not filled")
            self.assertFalse(filled[y * 96 + 46], f"row {y} filled past the shorter lip")
        self.assertEqual(_angle_at(doc, 2, 2), 64)

    def test_tall_gap_and_deep_passage_are_not_filled(self) -> None:
        # 32 px tall: Sonic fits. 64 px deep: a passage.
        for rects in (
            ((0, 16, 39, 95), (40, 16, 55, 31), (40, 64, 47, 79)),
            ((0, 16, 15, 79), (16, 16, 79, 31), (16, 48, 79, 63)),
        ):
            with self.subTest(rects=rects):
                _, filled = _build_shapes((96, 96), *rects)
                self.assertFalse(filled[40 * 96 + 44])

    def test_step_on_a_wall_gets_floor_angle_but_thin_post_keeps_wall(self) -> None:
        # Upper wall 5 px wide, lower one 12 px: a 7 px ledge at y=32.
        doc, _ = _build_shapes((48, 64), (0, 0, 20, 31), (0, 32, 27, 63))
        self.assertEqual(_angle_at(doc, 1, 2), 0)
        # A 4 px post has no walkable top.
        doc, _ = _build_shapes((48, 64), (16, 16, 19, 47))
        self.assertEqual(_angle_at(doc, 1, 1), 64)

    def test_jagged_ceiling_is_flat_but_smooth_slope_is_not(self) -> None:
        teeth = [7, 14, 10, 7, 14, 11, 7, 4, 11, 8, 4, 1, 8, 5, 1, 1]
        jagged = [(x, 0, x, 15 + d) for x, d in enumerate(teeth)]
        doc, _ = _build_shapes((16, 48), *jagged)
        self.assertEqual(_angle_at(doc, 0, 1), 128)
        slope = [(x, 0, x, 16 + x // 2) for x in range(16)]
        doc, _ = _build_shapes((16, 48), *slope)
        self.assertNotEqual(_angle_at(doc, 0, 1), 128)


class TestRampTip(unittest.TestCase):
    """A485: the tip of a ramp that ends in the air keeps the angle of the climb."""

    @staticmethod
    def _cell(heights: list[int], angle: int) -> dict:
        return {"heights": heights, "angle": angle, "solidity": "full"}

    def test_tip_takes_the_angle_of_the_climb_both_ways(self) -> None:
        slope = [0] * 7 + list(range(1, 10))
        tip = [9, 11, 12, 13, 14, 14, 13, 12, 11, 11, 10, 9, 0, 0, 0, 0]
        cells = [[None, None, None], [self._cell(slope, 224), self._cell(tip, 0), None]]
        self.assertEqual(build_collision._ramp_tip_angle(cells, 1, 1), 224)
        cells = [[None, None, None], [None, self._cell(tip[::-1], 0), self._cell(slope[::-1], 32)]]
        self.assertEqual(build_collision._ramp_tip_angle(cells, 1, 1), 32)

    def test_floor_that_goes_on_is_not_a_tip(self) -> None:
        slope = [0] * 7 + list(range(1, 10))
        tip = [9, 11, 12, 13, 14, 14, 13, 12, 11, 11, 10, 9, 0, 0, 0, 0]
        ahead = self._cell([8] * 16, 0)
        cells = [[None, None, None], [self._cell(slope, 224), self._cell(tip, 0), ahead]]
        self.assertIsNone(build_collision._ramp_tip_angle(cells, 1, 1))


class TestRealFinalFallCollision(unittest.TestCase):
    """Integration tests on real Final Fall Act 1 & Act 2 from the extracted .mfa."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists() or not IMAGES_DIR.exists():
            raise unittest.SkipTest(f"DUMP not found at {DUMP_DIR}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.empty_review_cells, cls.approx_review_cells = _parse_review_md_sections(REVIEW_MD_PATH)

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

                # Validate tile palette entries, key order, and deduplication
                seen_keys = set()
                recon_h_cache = []
                recon_w_cache = []
                for t in tiles:
                    self.assertEqual(
                        list(t.keys()),
                        ["heights", "widths", "angle", "solidity", "widths_exact"],
                        "Tile keys must follow contract order with widths_exact after solidity",
                    )
                    self.assertIsInstance(t["widths_exact"], bool)
                    self.assertEqual(len(t["heights"]), 16)
                    self.assertEqual(len(t["widths"]), 16)
                    self.assertIn(t["solidity"], ("full", "top_only"))
                    self.assertGreaterEqual(t["angle"], 0)
                    self.assertLessEqual(t["angle"], 255)
                    key = (
                        tuple(t["heights"]),
                        tuple(t["widths"]),
                        t["angle"],
                        t["solidity"],
                        t["widths_exact"],
                    )
                    self.assertNotIn(key, seen_keys, "Duplicate tile in palette")
                    seen_keys.add(key)
                    gh = build_collision.reconstruct_from_heights(t["heights"])
                    gw = build_collision.reconstruct_from_widths(t["widths"])
                    if t["widths_exact"]:
                        self.assertEqual(gh, gw, "heights and widths disagree on widths_exact=true tile")
                    else:
                        self.assertNotEqual(gh, gw, "widths_exact=false tile unexpectedly exact on widths")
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
                    # A256 rule 1 fills edge notches before slicing.
                    filled, _ = build_collision.fill_edge_notches(
                        orig_full.convert("L").tobytes(), orig_top.convert("L").tobytes(), *orig_full.size
                    )
                    orig_full = Image.frombytes("L", orig_full.size, filled)
                    empty_rev_map = self.empty_review_cells.get((fr.name, lname), {})
                    approx_rev_map = self.approx_review_cells.get((fr.name, lname), {})
                    for coord, rsn in empty_rev_map.items():
                        parts = [p.strip() for p in rsn.split("+")]
                        self.assertTrue(
                            any(p.startswith("columna_") for p in parts),
                            f"Empty review cell {coord} in {fr.name} {lname} lacks columna_* reason: {rsn}",
                        )
                    for coord, rsn in approx_rev_map.items():
                        parts = [p.strip() for p in rsn.split("+")]
                        self.assertTrue(
                            all(p.startswith("fila_") for p in parts) and len(parts) > 0,
                            f"Approx review cell {coord} in {fr.name} {lname} has non-fila_* reason: {rsn}",
                        )
                    rows = doc["layers"][lname]
                    mismatches_heights = 0
                    mismatches_widths_exact = 0
                    seen_approx_coords: set[tuple[int, int]] = set()
                    for cy in range(hc):
                        y0 = cy * 16
                        f_strip = orig_full.crop((0, y0, bw, y0 + 16)).convert("L").tobytes()
                        t_strip = orig_top.crop((0, y0, bw, y0 + 16)).convert("L").tobytes()
                        row = rows[cy]
                        for cx in range(wc):
                            idx = row[cx]
                            if (cx, cy) in empty_rev_map:
                                self.assertEqual(idx, -1, f"Empty review cell {(cx, cy)} must be empty (-1)")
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
                                    mismatches_heights += 1
                            else:
                                expected_grid = orig_t_grid if tiles[idx]["solidity"] == "top_only" else orig_f_grid
                                other_grid = orig_f_grid if tiles[idx]["solidity"] == "top_only" else orig_t_grid
                                if any(any(r) for r in other_grid):
                                    mismatches_heights += 1
                                elif recon_h_cache[idx] != expected_grid:
                                    mismatches_heights += 1
                                if tiles[idx]["widths_exact"]:
                                    if recon_w_cache[idx] != expected_grid:
                                        mismatches_widths_exact += 1
                                else:
                                    seen_approx_coords.add((cx, cy))
                    self.assertEqual(
                        mismatches_heights,
                        0,
                        f"Found {mismatches_heights} height-mismatched cells outside empty review in {fr.name} layer {lname}",
                    )
                    self.assertEqual(
                        mismatches_widths_exact,
                        0,
                        f"Found {mismatches_widths_exact} width-mismatched widths_exact=true cells in {fr.name} layer {lname}",
                    )
                    self.assertEqual(
                        seen_approx_coords,
                        set(approx_rev_map.keys()),
                        f"Approx widths cells in map do not match colision_revisar.md in {fr.name} layer {lname}",
                    )

    def test_platform_tip_rules_on_real_acts(self) -> None:
        # A256: the spots reported by the probes, built in memory from the .mfa.
        notches = {9: [(5605, 1208), (9336, 735)], 10: [(4343, 1508), (3266, 1394)]}
        angles = {
            9: [((390, 120), 128), ((391, 120), 128), ((396, 120), 128), ((397, 120), 128)],
            10: [((127, 22), 0), ((594, 77), 0)],
        }
        for fi in (9, 10):
            with self.subTest(frame_index=fi):
                fr = self.mfa.read_frame(fi)
                cls_map = build_collision.load_classification(CLASSIFICATION_PATH, fi)
                a_full, b_full, a_top, b_top, _ = build_collision.rasterize_frame_collision(
                    self.mfa, fr, cls_map, images_dir=IMAGES_DIR
                )
                log: list[tuple[str, str, int, int]] = []
                doc, reviews = build_collision.build_collision_from_bitmaps(
                    fr.width, fr.height, a_full, b_full, a_top, b_top,
                    {"mfa": MFA_PATH.name, "frame_index": fi, "frame_name": fr.name},
                    act_label=fr.name,
                    rule_log=log,
                )
                for rule in ("notch", "ledge", "fringe"):
                    hits = [e for e in log if e[0] == rule]
                    step = max(1, len(hits) // 5)
                    examples = [f"{l}({x * 16},{y * 16})" for _, l, x, y in hits[::step][:5]]
                    print(f"A256 frame {fi} {rule}: {len(hits)} cells, e.g. {' '.join(examples)}")

                # No filled notch may cover a layout object (32x32 px around its hotspot).
                layout = json.loads(
                    (REPO_ROOT / "port" / "assets" / "final_fall" / "layout" / f"act{fi - 8}.json").read_text(
                        encoding="utf-8"
                    )
                )
                # Negative coordinates are objects parked outside the level.
                objects = [
                    o for o in layout["objects"] if o["kind"] != "scenery" and o["x"] >= 0 and o["y"] >= 0
                ]
                covered: set[str] = set()
                for original, top in ((a_full, a_top), (b_full, b_top)):
                    before = original.convert("L").tobytes()
                    after, _ = build_collision.fill_edge_notches(before, top.convert("L").tobytes(), *original.size)
                    w, h = original.size
                    for o in objects:
                        for y in range(max(0, o["y"] - 16), min(h, o["y"] + 16)):
                            lo = y * w + max(0, o["x"] - 16)
                            hi = y * w + min(w, o["x"] + 16)
                            if before[lo:hi] != after[lo:hi]:
                                covered.add(f"{o['object']} ({o['x']}, {o['y']})")
                                break
                print(f"A256 frame {fi} objects checked: {len(objects)}, covered by a notch: {sorted(covered)}")
                self.assertEqual(covered, set())

                notched = [(x, y) for rule, _, x, y in log if rule == "notch"]
                for px, py in notches[fi]:
                    self.assertTrue(
                        any(abs(x * 16 + 8 - px) <= 48 and abs(y * 16 + 8 - py) <= 40 for x, y in notched),
                        f"No notch filled near ({px}, {py})",
                    )
                for (cx, cy), expected in angles[fi]:
                    self.assertEqual(_angle_at(doc, cx, cy), expected, f"Cell ({cx}, {cy})")
                for kind, committed in (("empty", self.empty_review_cells), ("approx_widths", self.approx_review_cells)):
                    for lname in ("A", "B"):
                        got = {(e["cx"], e["cy"]) for e in reviews if e["kind"] == kind and e["layer"] == lname}
                        want = set(committed.get((fr.name, lname), {}))
                        self.assertEqual(got, want, f"{kind} review cells changed: {got ^ want}")

    def test_act1_loop1_regression_b3_review_cells_now_solid(self) -> None:
        # Act 1 Loop 1 crop: x 3350..4150, y 1920..2620.
        # B3 review cells with only fila_* reasons MUST now be non-empty (widths_exact=False).
        doc = json.loads(ACT1_JSON_PATH.read_text(encoding="utf-8"))
        tiles = doc["tiles"]
        layer_a = doc["layers"]["A"]
        layer_b = doc["layers"]["B"]

        expected_non_empty_a = [
            (233, 140),
            (234, 140),
            (235, 140),
            (239, 145),
            (219, 150),
            (225, 150),
            (229, 150),
            (219, 151),
            (225, 151),
            (227, 151),
            (229, 151),
        ]
        expected_non_empty_b = [
            (224, 140),
            (227, 145),
            (239, 145),
            (227, 146),
            (229, 157),
            (231, 157),
            (232, 157),
            (233, 157),
            (239, 157),
        ]
        # Edge notches of the platform tips: empty until A256, now filled.
        filled_notches_a = [(220, 130), (239, 130), (239, 133), (233, 141)]
        filled_notches_b = [(220, 130), (239, 130), (220, 133), (221, 133)]
        # A256 also completes this approximate cell, so its widths are exact now.
        completed_by_notch_a = {(233, 140)}

        for cx, cy in expected_non_empty_a:
            idx = layer_a[cy][cx]
            self.assertNotEqual(idx, -1, f"Act 1 Loop 1 Layer A ({cx}, {cy}) must not be empty")
            self.assertEqual(tiles[idx]["widths_exact"], (cx, cy) in completed_by_notch_a)

        for cx, cy in expected_non_empty_b:
            idx = layer_b[cy][cx]
            self.assertNotEqual(idx, -1, f"Act 1 Loop 1 Layer B ({cx}, {cy}) must not be empty")
            self.assertFalse(tiles[idx]["widths_exact"])

        for cx, cy in filled_notches_a:
            self.assertNotEqual(layer_a[cy][cx], -1, f"Act 1 Loop 1 Layer A ({cx}, {cy}) is a filled notch")
        for cx, cy in filled_notches_b:
            self.assertNotEqual(layer_b[cy][cx], -1, f"Act 1 Loop 1 Layer B ({cx}, {cy}) is a filled notch")

    def test_regeneration_determinism_and_matches_committed_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            acts = [(9, ACT1_JSON_PATH), (10, ACT2_JSON_PATH)]
            run_tool(
                FUSION_TOOLS_DIR / "build_collision.py",
                [
                    [
                        "build",
                        "--mfa", str(MFA_PATH),
                        "--images", str(IMAGES_DIR),
                        "--frame-index", str(fi),
                        "--classification", str(CLASSIFICATION_PATH),
                        "--out", str(tmp / f"act_{fi}_{run}.json"),
                    ]
                    for fi, _ in acts
                    for run in (1, 2)
                ],
            )
            for fi, committed in acts:
                with self.subTest(frame_index=fi):
                    out_1 = tmp / f"act_{fi}_1.json"
                    out_2 = tmp / f"act_{fi}_2.json"
                    b1 = out_1.read_bytes()
                    b2 = out_2.read_bytes()
                    self.assertEqual(b1, b2, "Two runs did not produce identical bytes")
                    self.assertEqual(b1, committed.read_bytes(), f"Regenerated output differs from {committed}")


class TestFinalFallLoopContourAngles(unittest.TestCase):
    """B10 regression: surface angles must be smooth along the Act 1 loop arcs.

    The contour is located from the JSON alone (no .mfa): for each loop centre
    given in the B10 prompt (x in pixels) a +/-40 cell window is flood-filled on
    the union of layers A and B, and the largest empty component that does not
    touch the window border is taken as the loop hole (areas are 94-95 cells).
    Per layer, the contour is the set of non-empty cells 8-adjacent to that hole
    whose angle is not the 255 "full cell" flag (a full cell exposes no surface),
    sorted by their angle around the hole centroid. Consecutive cells that are
    not 8-adjacent are flat cut ends (layer switch between A and B, or a blunt
    cap). Those ends and the cells next to them are exempt: the 8 px
    neighbourhood tangent of a cell still includes the neighbouring cap.
    """

    def test_act1_loop_contour_angles(self) -> None:
        self.assertTrue(ACT1_JSON_PATH.exists(), f"Missing {ACT1_JSON_PATH}")
        doc = json.loads(ACT1_JSON_PATH.read_text(encoding="utf-8"))
        wc = doc["width_cells"]
        hc = doc["height_cells"]
        tiles = doc["tiles"]
        flagged = doc["flagged_angle"]

        # B10: this cell was at 192, between neighbours of 165 and 155.
        idx = doc["layers"]["A"][1184 // 16][5504 // 16]
        self.assertNotEqual(idx, -1, "Act 1 layer A cell (5504, 1184) is empty")
        angle = tiles[idx]["angle"]
        self.assertGreaterEqual(angle, 155, f"Cell (5504, 1184) angle {angle} < 155")
        self.assertLessEqual(angle, 165, f"Cell (5504, 1184) angle {angle} > 165")

        solid = [
            [doc["layers"]["A"][y][x] != -1 or doc["layers"]["B"][y][x] != -1 for x in range(wc)]
            for y in range(hc)
        ]

        for center_px in LOOP_CENTERS_X_PX:
            with self.subTest(loop_x=center_px):
                center_cell = center_px // 16
                x_lo = max(0, center_cell - LOOP_WINDOW_CELLS)
                x_hi = min(wc, center_cell + LOOP_WINDOW_CELLS)
                holes = _enclosed_empty_holes(solid, x_lo, x_hi)
                self.assertTrue(holes, f"No enclosed loop hole found near x={center_px}")
                hole = min(
                    holes,
                    key=lambda comp: (
                        -len(comp),
                        min(p[0] for p in comp),
                        min(p[1] for p in comp),
                    ),
                )
                hole_set = set(hole)
                hole_cx = sum(p[0] for p in hole) / len(hole)
                hole_cy = sum(p[1] for p in hole) / len(hole)

                for layer_name in ("A", "B"):
                    layer = doc["layers"][layer_name]
                    contour: set[tuple[int, int]] = set()
                    for hx, hy in hole_set:
                        for dx in (-1, 0, 1):
                            for dy in (-1, 0, 1):
                                x, y = hx + dx, hy + dy
                                if not (0 <= x < wc and 0 <= y < hc):
                                    continue
                                cell_idx = layer[y][x]
                                if cell_idx != -1 and tiles[cell_idx]["angle"] != flagged:
                                    contour.add((x, y))
                    self.assertGreater(len(contour), 3, f"Loop {center_px} layer {layer_name} contour too small")
                    ordered = sorted(
                        contour,
                        key=lambda p: (math.atan2(p[1] - hole_cy, p[0] - hole_cx), p[1], p[0]),
                    )

                    def adjacent(a: tuple[int, int], b: tuple[int, int]) -> bool:
                        return max(abs(a[0] - b[0]), abs(a[1] - b[1])) <= 1

                    n = len(ordered)
                    adj_prev = [adjacent(ordered[i], ordered[i - 1]) for i in range(n)]
                    adj_next = [adjacent(ordered[i], ordered[(i + 1) % n]) for i in range(n)]
                    endpoint = [not (adj_prev[i] and adj_next[i]) for i in range(n)]
                    checked = 0
                    for i in range(n):
                        prev_i = (i - 1) % n
                        next_i = (i + 1) % n
                        if endpoint[i] or endpoint[prev_i] or endpoint[next_i]:
                            continue
                        prev_angle = tiles[layer[ordered[prev_i][1]][ordered[prev_i][0]]]["angle"]
                        next_angle = tiles[layer[ordered[next_i][1]][ordered[next_i][0]]]["angle"]
                        cell_angle = tiles[layer[ordered[i][1]][ordered[i][0]]]["angle"]
                        expected = _circular_mean(prev_angle, next_angle)
                        deviation = _circular_diff(cell_angle, expected)
                        self.assertLessEqual(
                            abs(deviation),
                            MAX_CONTOUR_ANGLE_DEVIATION,
                            (
                                f"Loop x={center_px} layer {layer_name} cell "
                                f"{tuple(c * 16 for c in ordered[i])} angle {cell_angle} "
                                f"deviates {deviation:+.1f} from neighbours "
                                f"{prev_angle}/{next_angle} (mean {expected:.1f})"
                            ),
                        )
                        checked += 1
                    self.assertGreater(checked, 0, f"Loop {center_px} layer {layer_name} checked no contour cells")


if __name__ == "__main__":
    unittest.main()
