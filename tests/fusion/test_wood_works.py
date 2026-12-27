"""Tests for the Wood Works classification and exports (tools/fusion/zones.py)."""

from __future__ import annotations

import json
import sys
import unittest
from collections import Counter
from pathlib import Path
from types import SimpleNamespace

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
import zones  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

LAYOUT_DIR = zones.WOOD_WORKS.assets_dir / "layout"
HAS_LAYOUTS = (LAYOUT_DIR / "act1.json").exists()

# Instances inside the frame (Act 1, Act 2), from docs/eventos/wood-works.md (section 4).
GUIDE_COUNTS: dict[tuple[str, ...], tuple[int, int]] = {
    ("ConveyerRight",): (17, 11),
    ("ConveyerLeft",): (7, 10),
    ("ConveyerRight 2",): (0, 1),
    ("spinwheelright", "spinwheelright 2"): (11, 8),
    ("spinwheelleft", "spinwheelrleft 2"): (1, 0),
    ("anglethroughground",): (5, 4),
    ("Active 69",): (1, 2),
    ("door",): (10, 3),
    ("arrowrightspawn",): (3, 2),
    ("movingdown",): (14, 10),
    ("movingup",): (10, 5),
    ("movingsawdown",): (5, 3),
    ("movingsawup",): (4, 2),
    ("razor1",): (5, 7),
    ("razor 2",): (4, 1),
    ("razorleft",): (0, 4),
    ("razorright",): (0, 3),
    ("Rushing water",): (9, 18),
    ("Rushing water 2",): (4, 9),
    ("WaterslideLeftEnd",): (2, 4),
    ("WaterSlideRightEnd",): (4, 8),
    ("Active 55",): (9, 3),
    ("Waterfall",): (57, 94),
    ("Waterfall 3",): (36, 51),
    ("Splashback",): (13, 10),
    ("specialplatform",): (0, 18),
    ("liftchamber",): (0, 2),
    ("sawfly",): (4, 6),
    ("tinysaw",): (1, 1),
    ("flybot",): (7, 8),
    ("wheelbotR 2",): (7, 6),
    ("wheelbotR 3",): (7, 6),
    ("worm",): (7, 6),
    ("monkeypos",): (9, 6),
    ("Active object 29",): (5, 0),
    ("Lamp Post",): (3, 3),
    ("Object_Ring",): (209, 178),
}


class TestWoodWorksClassification(unittest.TestCase):
    def test_zone_configuration(self) -> None:
        self.assertIs(zones.get_zone("wood_works"), zones.WOOD_WORKS)
        self.assertEqual(zones.WOOD_WORKS.frame_indices, [13, 14])

    def test_kinds_only_add_or_change(self) -> None:
        raw = json.loads(zones.WOOD_WORKS.kinds_path.read_text(encoding="utf-8"))
        base = export_layout.load_object_kinds(zones.FINAL_FALL.kinds_path)["objects"]
        export_layout.load_object_kinds(zones.WOOD_WORKS.kinds_path)

        def meaning(entry: dict) -> tuple:
            reason = entry["reason"] if entry["target"] == "skipped" else None
            return entry["target"], entry.get("kind"), entry.get("params"), reason

        frame_specific = {name for ov in raw["frame_overrides"].values() for name in ov}
        copies = [
            name
            for name, entry in raw["objects"].items()
            if name in base and name not in frame_specific and meaning(entry) == meaning(base[name])
        ]
        self.assertEqual(copies, [])


class TestParallaxSetupEvents(unittest.TestCase):
    @staticmethod
    def _events(*assignments: tuple[int, str, int]) -> SimpleNamespace:
        """Fake frame events: (event index, piece name, value written to AltVal D)."""
        def action(name: str, value: int) -> SimpleNamespace:
            params = [
                SimpleNamespace(kind="alterable_value", value={"index": 3}),
                SimpleNamespace(kind="expression", value={"constant_value": value}),
            ]
            return SimpleNamespace(object_name=name, code=31, params=params)

        events = [SimpleNamespace(index=i, actions=[action(n, v)]) for i, n, v in assignments]
        return SimpleNamespace(frame_index=14, events=events)

    def test_constants_are_merged_from_every_listed_event(self) -> None:
        fe = self._events((402, "a", 1), (403, "b", 2))
        setup = export_layout.extract_parallax_setup(fe, {"a", "b"}, (402, 403))
        self.assertEqual(setup, {"a": {"D": 1}, "b": {"D": 2}})

    def test_piece_missing_from_the_listed_events_fails(self) -> None:
        fe = self._events((402, "a", 1), (403, "b", 2))
        with self.assertRaisesRegex(ValueError, "'a'"):
            export_layout.extract_parallax_setup(fe, {"a", "b"}, 403)


@unittest.skipUnless(MFA_PATH.exists(), f".mfa not found at {MFA_PATH}")
class TestWoodWorksAgainstMfa(unittest.TestCase):
    def test_every_solid_qualifier_object_has_a_collision_class(self) -> None:
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            for fi in zones.WOOD_WORKS.frame_indices:
                with self.subTest(frame=fi):
                    classes = build_collision.load_classification(zones.WOOD_WORKS.collision_cls_path, fi)
                    build_collision.validate_frame_classification(mfa.read_frame(fi), classes)

    def test_every_act2_parallax_piece_but_hp13_gets_constants(self) -> None:
        act = zones.WOOD_WORKS.act_for_frame(14)
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            frame = mfa.read_frame(14)
            pieces = {
                o.name for o in frame.objects.values() if o.extra.get("extension_name") == "KcBoxB"
            }
            pieces = {n for n in pieces if n.startswith("Level_Parallax")} - set(act.parallax_unassigned)
            setup = export_layout.extract_parallax_setup(
                mfa.read_frame_events(14), pieces, act.parallax_setup_event
            )
        self.assertIn("Level_Parallax_Piece 4", setup)
        self.assertIn("Level_Parallax_Piece 5", setup)

    def test_every_object_is_classified(self) -> None:
        kinds = export_layout.load_object_kinds(zones.WOOD_WORKS.kinds_path)
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            for fi in zones.WOOD_WORKS.frame_indices:
                with self.subTest(frame=fi):
                    export_layout.validate_all_frame_objects_classified(mfa.read_frame(fi), kinds)


@unittest.skipUnless(HAS_LAYOUTS, "Wood Works layouts not generated yet (export_layout.py --zone wood_works)")
class TestWoodWorksLayouts(unittest.TestCase):
    def test_object_counts_match_the_guide(self) -> None:
        for act_index, tag in enumerate(("act1", "act2")):
            doc = json.loads((LAYOUT_DIR / f"{tag}.json").read_text(encoding="utf-8"))
            self.assertEqual((doc["width_px"], doc["height_px"]), (15000, 2500))
            counts = Counter(
                o["object"]
                for o in doc["objects"]
                if 0 <= o["x"] < doc["width_px"] and 0 <= o["y"] < doc["height_px"]
            )
            for names, expected in GUIDE_COUNTS.items():
                with self.subTest(tag=tag, objects=names):
                    self.assertEqual(sum(counts[n] for n in names), expected[act_index])

    def test_every_layout_image_is_in_the_manifest(self) -> None:
        images_dir = zones.WOOD_WORKS.assets_dir / "images"
        manifest = json.loads((images_dir / "manifest.json").read_text(encoding="utf-8"))["images"]
        for tag in ("act1", "act2"):
            doc = json.loads((LAYOUT_DIR / f"{tag}.json").read_text(encoding="utf-8"))
            used = {e["image"] for key in ("decor", "objects", "parallax") for e in doc[key] if e["image"] is not None}
            self.assertEqual(sorted(h for h in used if str(h) not in manifest), [])
        self.assertEqual([h for h in manifest if not (images_dir / f"{h}.png").exists()], [])


if __name__ == "__main__":
    unittest.main()
