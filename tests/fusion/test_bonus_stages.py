"""Tests for tools/fusion/export_bonus_stages.py with small hand-made data.

Run from the worktree root:
    python -I -B -m unittest tests/fusion/test_bonus_stages.py -v
"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_bonus_stages  # noqa: E402
import export_special_stages  # noqa: E402
import mfa_reader  # noqa: E402

VISIBLE = 0x08


def _object(handle: int, name: str, type_id: int = 2, flags: int = VISIBLE, **extra) -> mfa_reader.ObjectItem:
    animations = None
    if type_id == 2:
        direction = {
            "direction": 0,
            "min_speed": 10,
            "max_speed": 10,
            "repeat": 0,
            "repeat_frame": 0,
            "frames": [handle],
        }
        animations = {0: {"name": "", "directions": [direction]}}
    return mfa_reader.ObjectItem(
        handle=handle,
        name=name,
        type_id=type_id,
        type_name="Counter" if type_id == 7 else "Active",
        images=[handle],
        animations=animations,
        new_object_flags=flags,
        extra=extra,
    )


def _frame(index: int) -> mfa_reader.FrameData:
    values = [{"name": "", "value": v} for v in (0, 90, 0, 0, 180)]
    specs: list[tuple[mfa_reader.ObjectItem, list[tuple[int, int]]]] = [
        (_object(1, "LeftBoundary"), [(1000, 800)]),
        (_object(2, "RightBoundary"), [(3000, 800)]),
        (_object(3, "TopBoundary"), [(2000, 500)]),
        (_object(4, "BottomBoundary"), [(2000, 1500)]),
        (_object(5, "Player_StartingPointSonic"), [(168, 894)]),
        (_object(6, "Player_StartingPointKnuckles"), [(199, 896)]),
        (_object(7, "SpecialValues", alterable_values=values), []),
        (_object(8, "finalmaskbonustime 2", type_id=7, value=40), []),
        # One inside, one within the margin, one just past it.
        (_object(9, "BlueOrb"), [(1500, 900), (901, 900), (899, 900)]),
        (
            _object(10, "CircleGet", flags=0, alterable_values=[{"name": "", "value": 7}]),
            [(1600, 900)],
        ),
        (_object(11, "Hoop 1", flags=0), []),
        (_object(12, "Level_Parallax_Piece0"), [(0, 0)]),
        (_object(13, "Lamp Post"), [(1700, 900)]),
        (_object(14, "finalmaskmilli 2", type_id=7, value=0), [(168, 24)]),
        (_object(15, "finalmaskseconds 2", type_id=7, value=0), [(159, 24)]),
        (_object(16, "Active 76"), [(286, 23)]),
        (_object(17, "Active 137"), [(168, 142)]),
        (_object(18, "Active 137"), [(168, 101)]),
    ]
    objects = {obj.handle: obj for obj, _ in specs}
    instances = [
        mfa_reader.InstanceInfo(x=x, y=y, handle=obj.handle, layer=0)
        for obj, positions in specs
        for x, y in positions
    ]
    # An event-create reference is not a placed orb.
    instances.append(mfa_reader.InstanceInfo(x=1500, y=950, handle=9, layer=0, flags=8))
    return mfa_reader.FrameData(
        index=index,
        handle=index,
        name=f"Bonus {index}",
        width=30000,
        height=2600,
        background_color=[181, 140, 45],
        flags=0,
        layers=[mfa_reader.LayerInfo(index=0, name="Layer 1", flags=0, scroll_x=1.0, scroll_y=1.0)],
        objects=objects,
        instances=instances,
    )


class _FakeMFA:
    def read_frame(self, index: int) -> mfa_reader.FrameData:
        return _frame(index)

    def get_image_info(self, handle: int) -> SimpleNamespace:
        return SimpleNamespace(width=2, height=2, hotspot_x=1, hotspot_y=1, action_x=0, action_y=0)

    def decode_image(self, handle: int) -> Image.Image:
        return Image.new("RGBA", (2, 2), (handle, 0, 0, 255))


class TestBonusStagesExporter(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls._tmp = tempfile.TemporaryDirectory()
        cls.root = Path(cls._tmp.name).resolve()
        cls.out_dir = cls.root / "port" / "assets" / "bonus_stages"
        # BlueOrb's pixels already exist in another asset folder.
        other = cls.root / "port" / "assets" / "other"
        other.mkdir(parents=True)
        _FakeMFA().decode_image(9).save(other / "orb.png")
        with mock.patch.object(export_special_stages, "REPO_ROOT", cls.root):
            export_bonus_stages.export_from_reader(_FakeMFA(), "abc", cls.out_dir)
        cls.doc = json.loads((cls.out_dir / "stages.json").read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        cls._tmp.cleanup()

    def test_seven_phases_with_initial_values(self) -> None:
        self.assertEqual(self.doc["schema_version"], 1)
        phases = self.doc["phases"]
        self.assertEqual([p["frame_index"] for p in phases], list(range(44, 51)))
        first = phases[0]
        self.assertEqual(first["area"], {"left": 1000, "right": 3000, "top": 500, "bottom": 1500})
        self.assertEqual(first["start"]["sonic"], {"x": 184, "y": 910})
        self.assertEqual(first["start"]["tails"], first["start"]["sonic"])
        self.assertEqual(first["start"]["knuckles"], {"x": 215, "y": 912})
        self.assertEqual((first["quota"], first["time_seconds"], first["combo_ticks"]), (40, 90, 180))
        self.assertEqual(self.doc["notes"], [])

    def test_only_placed_items_inside_the_area_are_exported(self) -> None:
        first = self.doc["phases"][0]
        self.assertEqual(first["counts"], {"BlueOrb": 2, "CircleGet": 1})
        self.assertEqual(sorted(o["x"] for o in first["objects"] if o["kind"] == "blue_orb"), [901, 1500])
        self.assertEqual(first["unlisted"], {"Lamp Post": 1})
        self.assertEqual([layer["object"] for layer in first["background"]["layers"]], ["Level_Parallax_Piece0"])

    def test_hidden_marks_objects_without_the_visible_flag(self) -> None:
        first = self.doc["phases"][0]
        by_kind = {o["kind"]: o for o in first["objects"]}
        self.assertIs(by_kind["hoop"]["hidden"], True)
        self.assertEqual(by_kind["hoop"]["params"], {"A": 7})
        self.assertNotIn("hidden", by_kind["blue_orb"])
        self.assertIs(first["object_types"]["Hoop 1"]["hidden"], True)
        self.assertNotIn("hidden", first["object_types"]["BlueOrb"])

    def test_images_are_deduplicated_and_animations_written(self) -> None:
        manifest = json.loads((self.out_dir / "images" / "manifest.json").read_text(encoding="utf-8"))
        images = manifest["images"]
        self.assertEqual(images["9"]["path"], "port/assets/other/orb.png")
        self.assertFalse((self.out_dir / "images" / "9.png").exists())
        for handle in ("8", "10", "11", "12"):
            self.assertTrue((self.root / images[handle]["path"]).is_file())
        animations = json.loads((self.out_dir / "animations.json").read_text(encoding="utf-8"))
        names = {o["object_name"] for o in animations["objects"]}
        self.assertTrue({"BlueOrb", "Hoop 1", "Level_Parallax_Piece0"} <= names)

    def test_hud_section_and_duplicate_names(self) -> None:
        hud = self.doc["hud"]
        self.assertEqual(hud["finalmaskmilli 2"]["position"], {"x": 168, "y": 24})
        self.assertEqual(hud["finalmaskmilli 2"]["wide_position"], {"x": 223, "y": 24})
        self.assertEqual(hud["finalmaskseconds 2"]["position"], {"x": 159, "y": 24})
        self.assertEqual(hud["finalmaskseconds 2"]["wide_position"], {"x": 214, "y": 24})
        self.assertEqual(hud["Active 76"]["position"], {"x": 286, "y": 23})
        self.assertEqual(hud["Active 76"]["wide_position"], {"x": 396, "y": 23})
        self.assertEqual(hud["Active 137"]["object_handle"], 17)
        self.assertEqual(hud["Active 137#18"]["object_handle"], 18)
        self.assertEqual(hud["Active 137#18"]["position"], {"x": 168, "y": 101})
        first = self.doc["phases"][0]
        self.assertIn("Active 137", first["object_types"])
        self.assertIn("Active 137#18", first["object_types"])


if __name__ == "__main__":
    unittest.main()
