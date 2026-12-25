"""Tests for tools/fusion/export_special_stages.py and port/assets/special_stages/.

Run from the worktree root:
    python -I -B -m unittest tests/fusion/test_special_stages.py -v
"""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_special_stages  # noqa: E402
import mfa_reader  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

ASSETS_DIR = REPO_ROOT / "port" / "assets" / "special_stages"
STAGES_JSON = ASSETS_DIR / "stages.json"
ANIMATIONS_JSON = ASSETS_DIR / "animations.json"
IMAGES_MANIFEST = ASSETS_DIR / "images" / "manifest.json"
IMAGES_DIR = ASSETS_DIR / "images"

EXPECTED_START_XS = (353, 413, 479, 543, 606, 669, 733)
EXPECTED_EMERALDS = ("green", "light_blue", "pink", "orange", "blue", "silver", "red")
VALID_LANES = frozenset({"left", "center", "right", "far_left", "mid_left", "mid_right", "far_right"})
VALID_TRACKS = frozenset({"bottom", "top", "both"})


class TestSpecialStagesAssets(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.stages_doc = json.loads(STAGES_JSON.read_text(encoding="utf-8"))
        cls.anim_doc = json.loads(ANIMATIONS_JSON.read_text(encoding="utf-8"))
        cls.manifest_doc = json.loads(IMAGES_MANIFEST.read_text(encoding="utf-8"))

    def test_seven_stages_end_in_emerald(self) -> None:
        stages = self.stages_doc["stages"]
        self.assertEqual(len(stages), 7)

        for idx, stage in enumerate(stages, 1):
            self.assertEqual(stage["stage"], idx)
            self.assertEqual(stage["emerald"], EXPECTED_EMERALDS[idx - 1])
            sx, sy = stage["start_pos"]
            self.assertEqual(sx, EXPECTED_START_XS[idx - 1])
            self.assertIn(sy, range(766, 770))

            ax0, ax1 = stage["scanner_x_range"]
            markers = stage["markers"]
            self.assertGreater(len(markers), 0)
            self.assertEqual(stage["marker_count"], len(markers))

            # Distances must be non-decreasing and end at emeraldfinish.
            distances = [m["distance"] for m in markers]
            self.assertEqual(distances, sorted(distances))

            finishes = [m for m in markers if m["type"] == "emeraldfinish"]
            self.assertEqual(len(finishes), 1, f"Stage {idx} must have exactly 1 emeraldfinish")
            self.assertEqual(markers[-1]["type"], "emeraldfinish", f"Stage {idx} must end at emeraldfinish")
            self.assertEqual(stage["finish_distance"], finishes[0]["distance"])

            # Every marker must truly overlap Active object 41's X range.
            for m in markers:
                bx0, _by0, bx1, _by1 = m["box"]
                self.assertGreater(bx1, ax0, f"Stage {idx} marker {m} does not overlap scanner X")
                self.assertLess(bx0, ax1, f"Stage {idx} marker {m} does not overlap scanner X")
                self.assertGreaterEqual(m["x"], 0)

        # Known original defect: 5RBC at (465, 227) misses Stage 3 by 1 px.
        defects = self.stages_doc["unassigned_markers"]["defects_x_non_negative"]
        self.assertTrue(
            any(d["type"] == "5RBC" and d["x"] == 465 and d["y"] == 227 for d in defects),
            "Expected non-overlapping 5RBC at (465, 227) to be logged in defects_x_non_negative",
        )

    def test_all_markers_have_catalog_rule(self) -> None:
        catalog = self.stages_doc["marker_catalog"]
        self.assertGreaterEqual(len(catalog), 43)

        for stage in self.stages_doc["stages"]:
            for m in stage["markers"]:
                self.assertIn(
                    m["type"],
                    catalog,
                    f"Marker {m['type']!r} in stage {stage['stage']} missing from marker_catalog",
                )

        for mtype, rule in catalog.items():
            self.assertIn("object_handle", rule)
            self.assertIn("category", rule)
            self.assertTrue(rule["events"], f"Catalog entry {mtype!r} must list source events")
            cat = rule["category"]
            if cat in ("rings", "bombs"):
                self.assertIn(rule["track"], VALID_TRACKS)
                self.assertGreater(len(rule["spawns"]), 0, f"{mtype!r} must spawn at least one object")
                for sp in rule["spawns"]:
                    self.assertGreaterEqual(sp["tick"], 0)
                    self.assertIn(sp["kind"], ("ring", "bomb"))
                    self.assertIn(sp["lane"], VALID_LANES)
                    self.assertIn(sp["track"], ("bottom", "top"))
            elif cat == "ring_goal":
                self.assertIn(rule["goal"], (30, 50, 75, 100, 150, 200))
            elif cat in ("ring_check", "road", "finish"):
                self.assertTrue(rule.get("action"))
            else:
                self.fail(f"Unexpected catalog category {cat!r} for {mtype!r}")

        # Spot-check representative spawner rules from events #103-#320.
        self.assertEqual([s["tick"] for s in catalog["5RBC"]["spawns"]], [0, 10, 20, 30, 40])
        self.assertEqual(catalog["5RBC"]["track"], "bottom")
        self.assertEqual([s["tick"] for s in catalog["3RBC"]["spawns"]], [0, 10, 20])
        self.assertEqual(len(catalog["3RBR 2"]["spawns"]), 5)
        self.assertEqual(len(catalog["BRowBottomAll"]["spawns"]), 5)
        self.assertEqual([s["tick"] for s in catalog["BRowBottomRight 2"]["spawns"]], [0, 10, 20, 30, 39])
        self.assertEqual(len(catalog["SBendBottom"]["spawns"]), 10)
        self.assertEqual(catalog["sbendtop"]["track"], "top")

    def test_animations_schema_and_all_images_exist(self) -> None:
        # Exact top-level schema matching port/assets/final_fall/animations.json.
        self.assertEqual(
            set(self.anim_doc.keys()),
            {"schema_version", "source_mfa_sha256", "source_frames", "summary", "objects", "notes"},
        )
        self.assertEqual(self.anim_doc["schema_version"], 1)
        self.assertEqual(self.anim_doc["summary"]["missing_image_handles"], [])

        obj_names = {o["object_name"] for o in self.anim_doc["objects"]}
        required_names = {
            "Special Sonic",
            "Special Tails",
            "Special Knuckles",
            "RoadBottom",
            "RoadTop",
            "Active 10",
            "Object_Ring Fake",
            "Active 3",
            "BombRowLeft1",
            "SonicShadowBottom",
            "RingShadow",
            "Boss Explosion",
            "FarStars",
            "MediumStars",
            "BigStars",
            "Card",
            "Active 6",
            "Active 2",
            "GUI_ScoreTimeRings ",
            "1green",
            "7red",
            "Green Emerald",
            "Red Emerald",
            "Grey / Silver Emerald",
        }
        self.assertTrue(required_names.issubset(obj_names), f"Missing objects: {required_names - obj_names}")

        images_meta = self.manifest_doc["images"]
        referenced_handles: set[int] = set()
        for o in self.anim_doc["objects"]:
            for anim in o["animations"]:
                for d in anim["directions"]:
                    for fh in d["frames"]:
                        referenced_handles.add(int(fh))
        for non_active in self.manifest_doc["non_active_objects"]:
            for fh in non_active["images"]:
                referenced_handles.add(int(fh))
        for m7 in self.stages_doc["mode7"]:
            referenced_handles.add(int(m7["image_handle"]))

        self.assertEqual(referenced_handles, {int(k) for k in images_meta.keys()})

        for h in sorted(referenced_handles):
            meta = images_meta[str(h)]
            p = REPO_ROOT / meta["path"]
            self.assertTrue(p.is_file(), f"Image handle {h} path does not exist: {meta['path']}")
            with Image.open(p) as im:
                self.assertEqual(list(im.size), [meta["width"], meta["height"]], f"Size mismatch for {h}")
            if meta["reused"]:
                self.assertFalse(
                    meta["path"].startswith("port/assets/special_stages/"),
                    f"Reused image {h} should point outside special_stages/",
                )
            else:
                self.assertEqual(meta["path"], f"port/assets/special_stages/images/{h}.png")

        # Verify no extra untracked PNGs in port/assets/special_stages/images/.
        expected_new_pngs = {
            f"{h}.png" for h, meta in images_meta.items() if not meta["reused"]
        }
        actual_pngs = {p.name for p in IMAGES_DIR.glob("*.png")}
        self.assertEqual(actual_pngs, expected_new_pngs)
        self.assertGreater(self.manifest_doc["reused_image_count"], 0)

    def test_mode7_and_sounds(self) -> None:
        mode7 = {m["name"]: m for m in self.stages_doc["mode7"]}
        self.assertEqual(set(mode7.keys()), {"Mode 7 ex", "Mode 7 ex 2"})
        for name, expected_p56 in (("Mode 7 ex", 500), ("Mode 7 ex 2", 1000)):
            m = mode7[name]
            self.assertEqual(m["viewport"], [320, 112])
            self.assertEqual(m["image_handle"], 6855)
            self.assertEqual(m["image_name"], "Image 1")
            self.assertEqual(m["param_offset_56_value"], expected_p56)
            self.assertTrue((REPO_ROOT / m["image_path"]).is_file())

        sounds = self.stages_doc["sounds"]
        self.assertEqual(sounds["total"], 17)
        self.assertEqual(sounds["present_count"] + sounds["missing_count"], sounds["total"])
        for entry in sounds["present_in_port"]:
            self.assertTrue((REPO_ROOT / entry["path"]).is_file(), f"Missing sound file {entry['path']}")

    @unittest.skipUnless(MFA_PATH.is_file(), "Read-only .mfa not available")
    def test_live_mfa_matches_exported_stages(self) -> None:
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            f6 = mfa.read_frame(6)
            ev6 = mfa.read_frame_events(6)
            catalog, _ = export_special_stages.parse_marker_catalog(f6, ev6)
            stages, _, _, _ = export_special_stages.build_stages_data(mfa, f6, ev6, catalog)
            mode7 = export_special_stages.decode_mode7_objects(mfa, f6)

        self.assertEqual(catalog, self.stages_doc["marker_catalog"])
        self.assertEqual(stages, self.stages_doc["stages"])
        for live, saved in zip(mode7, self.stages_doc["mode7"]):
            saved_no_path = {k: v for k, v in saved.items() if k != "image_path"}
            self.assertEqual(live, saved_no_path)


if __name__ == "__main__":
    unittest.main()
