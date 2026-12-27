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

    def test_only_peak_panic_enables_the_rule(self) -> None:
        self.assertEqual(build_collision.load_rules(zones.PEAK_PANIC.collision_cls_path), self.RULES)
        self.assertEqual(build_collision.load_rules(zones.FINAL_FALL.collision_cls_path), frozenset())


if __name__ == "__main__":
    unittest.main()
