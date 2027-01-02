"""Tests for the Desert Dash classification and exports (tools/fusion/zones.py)."""

from __future__ import annotations

import json
import sys
import unittest
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
import zones  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

LAYOUT_DIR = zones.DESERT_DASH.assets_dir / "layout"
HAS_LAYOUTS = (LAYOUT_DIR / "act1.json").exists()

# Instances inside the frame (Act 1, Act 2), from docs/eventos/desert-dash.md and desert-dash-objetos.md.
GUIDE_COUNTS: dict[tuple[str, ...], tuple[int, int]] = {
    ("Quicksand",): (42, 6),
    ("Oil Ocean",): (25, 21),
    ("oiltube",): (3, 3),
    ("tubeleft",): (4, 4),
    ("tubeleft 2",): (3, 3),
    ("tubeleft 3",): (4, 5),
    ("tubeleft 4",): (3, 6),
    ("tubeout",): (3, 3),
    ("tubedown",): (0, 3),
    ("tubeupbegin",): (6, 5),
    ("tubeupbegin 2",): (6, 5),
    ("tubedownbegin",): (5, 3),
    ("tubedownbegin 2",): (5, 3),
    ("uppipecover",): (10, 8),
    ("downpipecover",): (10, 12),
    ("moskito",): (21, 25),
    ("Robo-wasp",): (5, 5),
    ("Waspbullet",): (0, 0),
    ("crocodile",): (2, 0),
    ("switch 2",): (1, 14),
    ("switchdoor 2",): (1, 0),
    ("switchdoor 3",): (0, 1),
    ("Lamp Post",): (3, 4),
    ("Object_Ring",): (145, 222),
    ("Monitor_10Rings 2",): (23, 19),
    ("Active 28",): (3, 2),
    ("Active 13",): (1, 7),
    ("Active 14",): (14, 35),
    ("Active 15",): (1, 8),
    ("Active 17",): (0, 1),
    ("Active 63",): (4, 4),
    ("Active 64",): (1, 1),
    ("Active 68",): (0, 1),
    ("Active 80",): (1, 0),
    ("Trigger",): (0, 1),
}


class TestDesertDashClassification(unittest.TestCase):
    def test_zone_configuration(self) -> None:
        self.assertIs(zones.get_zone("desert_dash"), zones.DESERT_DASH)
        self.assertEqual(zones.DESERT_DASH.frame_indices, [15, 16])

    def test_kinds_only_add_or_change(self) -> None:
        raw = json.loads(zones.DESERT_DASH.kinds_path.read_text(encoding="utf-8"))
        base = export_layout.load_object_kinds(zones.FINAL_FALL.kinds_path)["objects"]
        export_layout.load_object_kinds(zones.DESERT_DASH.kinds_path)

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


@unittest.skipUnless(MFA_PATH.exists(), f".mfa not found at {MFA_PATH}")
class TestDesertDashAgainstMfa(unittest.TestCase):
    def test_every_solid_qualifier_object_has_a_collision_class(self) -> None:
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            for fi in zones.DESERT_DASH.frame_indices:
                with self.subTest(frame=fi):
                    classes = build_collision.load_classification(zones.DESERT_DASH.collision_cls_path, fi)
                    build_collision.validate_frame_classification(mfa.read_frame(fi), classes)

    def test_every_object_is_classified(self) -> None:
        kinds = export_layout.load_object_kinds(zones.DESERT_DASH.kinds_path)
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            for fi in zones.DESERT_DASH.frame_indices:
                with self.subTest(frame=fi):
                    export_layout.validate_all_frame_objects_classified(mfa.read_frame(fi), kinds)


@unittest.skipUnless(HAS_LAYOUTS, "Desert Dash layouts not generated yet (export_layout.py --zone desert_dash)")
class TestDesertDashLayouts(unittest.TestCase):
    def test_object_counts_match_the_guide(self) -> None:
        for act_index, tag in enumerate(("act1", "act2")):
            doc = json.loads((LAYOUT_DIR / f"{tag}.json").read_text(encoding="utf-8"))
            self.assertEqual((doc["width_px"], doc["height_px"]), (15000, 4000))
            counts = Counter(
                o["object"]
                for o in doc["objects"]
                if 0 <= o["x"] < doc["width_px"] and 0 <= o["y"] < doc["height_px"]
            )
            for names, expected in GUIDE_COUNTS.items():
                with self.subTest(tag=tag, objects=names):
                    self.assertEqual(sum(counts[n] for n in names), expected[act_index])

    def test_every_layout_image_is_in_the_manifest(self) -> None:
        images_dir = zones.DESERT_DASH.assets_dir / "images"
        manifest = json.loads((images_dir / "manifest.json").read_text(encoding="utf-8"))["images"]
        for tag in ("act1", "act2"):
            doc = json.loads((LAYOUT_DIR / f"{tag}.json").read_text(encoding="utf-8"))
            used = {e["image"] for key in ("decor", "objects", "parallax") for e in doc[key] if e["image"] is not None}
            self.assertEqual(sorted(h for h in used if str(h) not in manifest), [])
        self.assertEqual([h for h in manifest if not (images_dir / f"{h}.png").exists()], [])

    def test_collision_and_animations_exist_with_wood_works_rules(self) -> None:
        dd_rules = build_collision.load_rules(zones.DESERT_DASH.collision_cls_path)
        ww_rules = build_collision.load_rules(zones.WOOD_WORKS.collision_cls_path)
        self.assertEqual(dd_rules, ww_rules)
        col_dir = zones.DESERT_DASH.assets_dir / "collision"
        for tag in ("act1", "act2"):
            col_path = col_dir / f"{tag}.json"
            self.assertTrue(col_path.exists(), f"Missing {col_path}")
            doc = json.loads(col_path.read_text(encoding="utf-8"))
            self.assertEqual((doc["width_px"], doc["height_px"]), (15000, 4000))
            self.assertGreater(len(doc["tiles"]), 0)
        anim_path = zones.DESERT_DASH.assets_dir / "animations.json"
        self.assertTrue(anim_path.exists(), f"Missing {anim_path}")
        anim_doc = json.loads(anim_path.read_text(encoding="utf-8"))
        self.assertGreater(len(anim_doc["objects"]), 0)


if __name__ == "__main__":
    unittest.main()
