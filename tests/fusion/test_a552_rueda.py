"""A552: per-instance collision overrides in build_collision.py."""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "tools" / "fusion"))

import build_collision  # noqa: E402


class _FakeMFA:
    def __init__(self, images: dict[int, Image.Image]) -> None:
        self._images = images
        self.images = {
            h: SimpleNamespace(width=im.width, height=im.height, hotspot_x=0, hotspot_y=0)
            for h, im in images.items()
        }

    def decode_image(self, handle: int) -> Image.Image:
        return self._images[handle]


class InstanceOverrideTest(unittest.TestCase):
    def test_only_matching_instance_is_rasterized_to_target_layer(self) -> None:
        sprite = Image.new("RGBA", (16, 16), (255, 255, 255, 255))
        mfa = _FakeMFA({10: sprite})
        obj = SimpleNamespace(
            handle=999,
            name="DecorPiece",
            type_id=2,
            qualifiers=[],
            images=[10],
        )
        frame = SimpleNamespace(
            index=1,
            name="Test Frame",
            width=64,
            height=32,
            objects={999: obj},
            instances=[
                # Matches override: must go to layer B only.
                SimpleNamespace(handle=999, x=16, y=0, layer=1),
                # Same handle and position, different frame layer: must stay ignored.
                SimpleNamespace(handle=999, x=16, y=0, layer=3),
                # Same handle and frame layer, different position: must stay ignored.
                SimpleNamespace(handle=999, x=32, y=0, layer=1),
            ],
        )
        overrides = {
            (999, 16, 0, 1): {
                "handle": 999,
                "name": "DecorPiece",
                "x": 16,
                "y": 0,
                "frame_layer": 1,
                "classification": "static_solid",
                "collision_layer": "B",
                "reason": "test",
            }
        }
        a_full, b_full, a_top, b_top, _ = build_collision.rasterize_frame_collision(
            mfa, frame, {}, instance_overrides=overrides
        )
        self.assertIsNone(a_full.getbbox())
        self.assertIsNone(a_top.getbbox())
        self.assertIsNone(b_top.getbbox())
        self.assertEqual(b_full.getbbox(), (16, 0, 32, 16))

    def test_build_collision_has_no_zone_or_object_name(self) -> None:
        src = (REPO_ROOT / "tools" / "fusion" / "build_collision.py").read_text(encoding="utf-8")
        for forbidden in ("peak_panic", "Peak Panic", "Active 67", "Active 12"):
            self.assertNotIn(forbidden, src)

    def test_peak_panic_cls_declares_single_layer_b_override(self) -> None:
        cls_path = REPO_ROOT / "tools" / "fusion" / "peak_panic_collision_objects.json"
        overrides = build_collision.load_instance_overrides(cls_path, 12)
        self.assertEqual(list(overrides.keys()), [(1661, 21080, 4003, 1)])
        ov = overrides[(1661, 21080, 4003, 1)]
        self.assertEqual(ov["name"], "Active 67")
        self.assertEqual(ov["classification"], "static_solid")
        self.assertEqual(ov["collision_layer"], "B")
        self.assertTrue(ov.get("reason"))

    def test_act2_layer_b_has_wheel_track(self) -> None:
        doc = json.loads(
            (REPO_ROOT / "port" / "assets" / "peak_panic" / "collision" / "act2.json").read_text(
                encoding="utf-8"
            )
        )
        lb = doc["layers"]["B"]
        non_empty = 0
        for cy in range(3990 // 16, 4170 // 16 + 1):
            for cx in range(21072 // 16, 21360 // 16 + 1):
                if lb[cy][cx] != -1:
                    non_empty += 1
        self.assertGreater(non_empty, 40)


if __name__ == "__main__":
    unittest.main()
