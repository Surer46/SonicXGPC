"""Tests for the per-zone configuration (tools/fusion/zones.py) and the Peak Panic exports.

Final Fall byte identity of the layouts, collision and animations is covered by
test_layout.py, test_collision.py and test_animations.py; here are the images and
the Peak Panic data.
"""

from __future__ import annotations

import contextlib
import io
import json
import sys
import tempfile
import unittest
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import export_final_fall  # noqa: E402
import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
import zones  # noqa: E402
from tests.fusion.test_mfa_reader import IMAGES_DIR, MFA_PATH  # noqa: E402

LAYOUT_DIR = zones.PEAK_PANIC.assets_dir / "layout"

# Instances placed inside the frame (Act 1, Act 2), from docs/eventos/peak-panic*.md.
GUIDE_COUNTS: dict[str, tuple[int, int]] = {
    "bounceyrabbit": (8, 6),
    "bounceyrabbitbaby": (9, 7),
    "spikerA": (6, 6),
    "spikerB": (5, 7),
    "Spike": (10, 15),
    "collapsebridge": (15, 18),
    "Lamp Post": (6, 5),
    "Fluffy cloud": (0, 7),
    "floatingblock": (6, 0),
}


def load_layout(tag: str) -> dict:
    return json.loads((LAYOUT_DIR / f"{tag}.json").read_text(encoding="utf-8"))


class TestZoneConfiguration(unittest.TestCase):
    def test_final_fall_is_the_default_and_keeps_its_file_names(self) -> None:
        zone = zones.get_zone(zones.DEFAULT_ZONE_ID)
        self.assertIs(zone, zones.FINAL_FALL)
        self.assertEqual(zone.frame_indices, [9, 10])
        self.assertEqual(zone.kinds_path, FUSION_TOOLS_DIR / "final_fall_object_kinds.json")
        self.assertEqual(zone.collision_cls_path, FUSION_TOOLS_DIR / "final_fall_collision_objects.json")
        self.assertEqual(zone.assets_dir, REPO_ROOT / "port" / "assets" / "final_fall")
        self.assertEqual(zones.PEAK_PANIC.frame_indices, [11, 12])
        with self.assertRaises(ValueError):
            zones.get_zone("unknown_zone")

    def test_peak_panic_kinds_inherit_and_only_add_or_change(self) -> None:
        raw = json.loads(zones.PEAK_PANIC.kinds_path.read_text(encoding="utf-8"))
        base = export_layout.load_object_kinds(zones.FINAL_FALL.kinds_path)["objects"]
        merged = export_layout.load_object_kinds(zones.PEAK_PANIC.kinds_path)["objects"]
        # Inherited untouched.
        self.assertNotIn("Object_Ring", raw["objects"])
        self.assertEqual(merged["Object_Ring"], base["Object_Ring"])
        # Overridden: the same generic name is something else here.
        self.assertEqual(merged["Active 25"]["params"]["enemy_type"], "fang_on_foot")
        self.assertEqual(base["Active 25"]["target"], "decor")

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


class TestPeakPanicData(unittest.TestCase):
    """Checks on the committed layouts; no .mfa needed."""

    def test_schema_and_frames(self) -> None:
        for tag, fi, width, height in (("act1", 11, 15000, 2000), ("act2", 12, 30000, 6000)):
            with self.subTest(tag=tag):
                doc = load_layout(tag)
                self.assertEqual(doc["schema_version"], 1)
                self.assertEqual(doc["frame_index"], fi)
                self.assertEqual((doc["width_px"], doc["height_px"]), (width, height))
                self.assertEqual([o["id"] for o in doc["objects"]], list(range(len(doc["objects"]))))
                for o in doc["objects"]:
                    self.assertIn(o["kind"], export_layout.VALID_KINDS)

    def test_object_counts_match_the_guide(self) -> None:
        for act_index, tag in enumerate(("act1", "act2")):
            doc = load_layout(tag)
            counts = Counter(
                o["object"]
                for o in doc["objects"]
                if 0 <= o["x"] < doc["width_px"] and 0 <= o["y"] < doc["height_px"]
            )
            for name, expected in GUIDE_COUNTS.items():
                with self.subTest(tag=tag, object=name):
                    self.assertEqual(counts[name], expected[act_index])

    def test_every_layout_image_is_in_the_manifest(self) -> None:
        images_dir = zones.PEAK_PANIC.assets_dir / "images"
        manifest = json.loads((images_dir / "manifest.json").read_text(encoding="utf-8"))["images"]
        for tag in ("act1", "act2"):
            doc = load_layout(tag)
            used = {e["image"] for key in ("decor", "objects", "parallax") for e in doc[key] if e["image"] is not None}
            self.assertEqual(sorted(h for h in used if str(h) not in manifest), [])
        self.assertEqual([h for h in manifest if not (images_dir / f"{h}.png").exists()], [])


@unittest.skipUnless(MFA_PATH.exists(), f".mfa not found at {MFA_PATH}")
class TestZoneExportsFromMfa(unittest.TestCase):
    def test_final_fall_images_match_committed_bytes(self) -> None:
        committed = zones.FINAL_FALL.assets_dir / "images"
        with tempfile.TemporaryDirectory() as tmpdir:
            out = Path(tmpdir)
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(
                    export_final_fall.main(
                        ["--mfa", str(MFA_PATH), "--images", str(IMAGES_DIR), "--assets-out", str(out)]
                    ),
                    0,
                )
            self.assertEqual((out / "manifest.json").read_bytes(), (committed / "manifest.json").read_bytes())
            different = [p.name for p in out.glob("*.png") if p.read_bytes() != (committed / p.name).read_bytes()]
            self.assertEqual(different, [])

    def test_peak_panic_layouts_regenerate_byte_identical(self) -> None:
        # Fails on any unclassified object name.
        with tempfile.TemporaryDirectory() as tmpdir:
            out = Path(tmpdir)
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(export_layout.main([str(MFA_PATH), str(out), "--zone", "peak_panic"]), 0)
            for name in ("act1.json", "act2.json"):
                with self.subTest(file=name):
                    self.assertEqual((out / name).read_bytes(), (LAYOUT_DIR / name).read_bytes())
            self.assertFalse((out / "gui.json").exists())

    def test_peak_panic_collision_classification_is_complete(self) -> None:
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            for fi in zones.PEAK_PANIC.frame_indices:
                with self.subTest(frame=fi):
                    frame = mfa.read_frame(fi)
                    cls_map = build_collision.load_classification(zones.PEAK_PANIC.collision_cls_path, fi)
                    build_collision.validate_frame_classification(frame, cls_map)
                    for handle, entry in cls_map.items():
                        self.assertEqual(entry["qualifiers"], list(frame.objects[handle].qualifiers), entry["name"])


if __name__ == "__main__":
    unittest.main()
