"""A420: a notch behind a thin wall must not replace the angle of its face."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "tools" / "fusion"))

import build_collision  # noqa: E402
import zones  # noqa: E402

SIZE = 64


def _wall_angle(rules: frozenset[str], mirrored: bool) -> int:
    """Angle of a thin wall cell that has a notch cut into its back."""
    full = Image.new("1", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(full)
    draw.rectangle([24, 0, 27, SIZE - 1], fill=1)  # the wall, face on its left
    draw.rectangle([28, 0, 35, 17], fill=1)  # upper lip of the notch
    draw.rectangle([28, 28, 35, SIZE - 1], fill=1)  # lower lip
    if mirrored:
        full = full.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    empty = Image.new("1", (SIZE, SIZE), 0)
    doc, _ = build_collision.build_collision_from_bitmaps(
        SIZE, SIZE, full, full, empty, empty,
        {"mfa": "synthetic", "frame_index": 0, "frame_name": "synthetic"},
        rules=rules,
    )
    cx = 2 if mirrored else 1
    return doc["tiles"][doc["layers"]["A"][1][cx]]["angle"]


class NotchKeepsFaceTest(unittest.TestCase):
    RULES = frozenset({build_collision.RULE_NOTCH_KEEPS_FACE})

    def test_face_on_the_left_keeps_its_angle(self) -> None:
        self.assertEqual(_wall_angle(frozenset(), False), 64)
        self.assertEqual(_wall_angle(self.RULES, False), 192)

    def test_face_on_the_right_keeps_its_angle(self) -> None:
        self.assertEqual(_wall_angle(frozenset(), True), 192)
        self.assertEqual(_wall_angle(self.RULES, True), 64)

    def test_only_peak_panic_enables_the_rules(self) -> None:
        self.assertEqual(
            build_collision.load_rules(zones.PEAK_PANIC.collision_cls_path),
            self.RULES
            | {
                build_collision.RULE_FILL_POCKETS,
                build_collision.RULE_FILL_UNDER_THIN,
                build_collision.RULE_EXTEND_NEAR_EDGE,
            },
        )
        self.assertEqual(build_collision.load_rules(zones.FINAL_FALL.collision_cls_path), frozenset())


def _with_hole(hole: tuple[int, int, int, int], top_pixel: bool = False) -> tuple[bytes, bytes]:
    """A solid 80x80 block inside a 96x96 map, with one hole (x0, y0, x1, y1)."""
    full = Image.new("L", (96, 96), 0)
    draw = ImageDraw.Draw(full)
    draw.rectangle([8, 8, 87, 87], fill=255)
    draw.rectangle([hole[0], hole[1], hole[2] - 1, hole[3] - 1], fill=0)
    top = Image.new("L", (96, 96), 0)
    if top_pixel:
        top.putpixel((hole[0], hole[1]), 255)
    return full.tobytes(), top.tobytes()


class FillEnclosedPocketsTest(unittest.TestCase):
    def _filled(self, full: bytes, top: bytes) -> bytes:
        return build_collision.fill_enclosed_pockets(full, top, 96, 96)

    def test_small_sealed_pocket_becomes_solid(self) -> None:
        full, top = _with_hole((20, 12, 39, 70))  # one pixel too narrow for the player
        # Only the air around the block is left.
        self.assertEqual(self._filled(full, top).count(0), 96 * 96 - 80 * 80)

    def test_pocket_where_the_player_fits_is_kept(self) -> None:
        full, top = _with_hole((20, 12, 40, 52))  # exactly 20x40
        self.assertEqual(self._filled(full, top), full)

    def test_open_pocket_is_kept(self) -> None:
        full, top = _with_hole((20, 0, 30, 30))  # reaches the map border
        self.assertEqual(self._filled(full, top), full)

    def test_pocket_with_a_platform_is_kept(self) -> None:
        full, top = _with_hole((20, 12, 30, 30), top_pixel=True)
        self.assertEqual(self._filled(full, top), full)

    def test_rule_is_off_unless_the_zone_asks_for_it(self) -> None:
        full = Image.new("1", (SIZE, SIZE), 0)
        draw = ImageDraw.Draw(full)
        draw.rectangle([0, 16, SIZE - 1, SIZE - 1], fill=1)
        draw.rectangle([18, 20, 25, 27], fill=0)  # a hole under the surface
        empty = Image.new("1", (SIZE, SIZE), 0)
        cells = []
        for rules in (frozenset(), frozenset({build_collision.RULE_FILL_POCKETS})):
            doc, _ = build_collision.build_collision_from_bitmaps(
                SIZE, SIZE, full, full, empty, empty,
                {"mfa": "synthetic", "frame_index": 0, "frame_name": "synthetic"},
                rules=rules,
            )
            cells.append(doc["layers"]["A"][1][1])
        self.assertEqual(cells[0], build_collision.EMPTY_INDEX)
        self.assertNotEqual(cells[1], build_collision.EMPTY_INDEX)

    def test_thin_floor_open_below_keeps_its_surface(self) -> None:
        plank = Image.new("1", (SIZE, SIZE), 0)
        ImageDraw.Draw(plank).rectangle([0, 20, SIZE - 1, 25], fill=1)
        empty = Image.new("1", (SIZE, SIZE), 0)
        rule = frozenset({build_collision.RULE_FILL_UNDER_THIN})
        for full, top in ((plank, empty), (empty, plank)):
            for rules in (frozenset(), rule):
                doc, _ = build_collision.build_collision_from_bitmaps(
                    SIZE, SIZE, full, full, top, top,
                    {"mfa": "synthetic", "frame_index": 0, "frame_name": "synthetic"},
                    rules=rules,
                )
                cell = doc["layers"]["A"][1][1]
                if rules:
                    self.assertEqual(doc["tiles"][cell]["heights"], [12] * 16)
                else:
                    self.assertEqual(cell, build_collision.EMPTY_INDEX)


if __name__ == "__main__":
    unittest.main()
