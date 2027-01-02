"""Tests for the Cosmic Chasm object classification (tools/fusion/cosmic_chasm_object_kinds.json)."""

from __future__ import annotations

import json
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
KINDS_PATH = REPO_ROOT / "tools" / "fusion" / "cosmic_chasm_object_kinds.json"
BASE_PATH = REPO_ROOT / "tools" / "fusion" / "final_fall_object_kinds.json"

EXPECTED_NAMES = [
    "Active 100", "Active 101", "Active 102", "Active 103", "Active 104",
    "Active 105", "Active 106", "Active 107", "Active 108", "Active 109",
    "Active 110", "Active 111", "Active 112", "Active 113", "Active 114",
    "Active 115", "Active 116", "Active 117", "Active 118", "Active 119",
    "Active 120", "Active 121", "Active 122", "Active 123", "Active 124",
    "Active 125", "Active 126", "Active 127", "Active 128", "Active 129",
    "Active 130", "Active 131",
    "Active 84", "Active 85", "Active 86", "Active 87", "Active 88", "Active 89",
    "Active 90", "Active 91", "Active 92", "Active 93", "Active 94", "Active 95",
    "Active 96", "Active 97", "Active 98", "Active 99",
    "Active object 19", "Active object 25", "Active object 27", "Active object 4",
    "AssArray Object",
    "Backdrop object 10", "Backdrop object 18", "Backdrop object 2",
    "Backdrop object 3", "Backdrop object 4", "Backdrop object 6",
    "Backdrop object 9",
    "Butterfly 2", "CosmicValues", "Fly bot", "Future!",
    "Gimmick_HangingIdle_Sensor 2", "GoodEndingStart", "KnucklesTT",
    "Level_Parallax_Piece 10", "Level_Parallax_Piece 11",
    "Level_Parallax_Piece 12", "Level_Parallax_Piece 6",
    "Level_Parallax_Piece 7", "Level_Parallax_Piece 8",
    "Level_Parallax_Piece 9",
    "M. Beryl Shard 1.", "M. Beryl Shard 2", "M. Beryl Shard 3",
    "Mirage Beryl", "Mirage Beryl 2", "Mirage Values",
    "Monitor_Broken 2", "Monitor_SuperForm 2", "PD",
    "PP Boss Boulder Mask 2", "PP Boss Boulder Mask 3", "PUp",
    "Platform1", "Platform2", "PlayerSkin_SonicTT", "RedSpring_Up 3",
    "SKTT", "SSTT", "Spike", "Super Character",
    "SwitchCrystalA", "SwitchCrystalA 10", "SwitchCrystalA 2",
    "SwitchCrystalA 3", "SwitchCrystalA 4", "SwitchCrystalA 5",
    "SwitchCrystalA 6", "SwitchCrystalA 7", "SwitchCrystalA 8",
    "SwitchCrystalA 9", "SwitchCrystalA bossr",
    "TTFlash", "Valtron Flash", "YellowSpring_Up 2",
    "bgeggman", "bgfun", "bgtime", "bosschain 2", "bosschain1",
    "bosschainLT 3", "bosstimerroutines", "clone", "clonet", "clonetails",
    "clonetime", "collapsebridge", "crabfire", "crabice",
    "cutscebe goodending", "cutscebe goodending 2",
    "cutscene trigger", "cutscene trigger 2", "cutscene trigger 3",
    "cutscene trigger 4", "cutscene trigger 5", "cutscene trigger 6",
    "d1", "d2", "emerald sparkle", "fangvehicle", "fangvehicle 2", "ffboss",
    "floatlaserH", "floatlaserV", "fly laser", "flyfire", "glowthing",
    "gravitymod", "laser", "laser 2", "laser 3", "laserleft", "laserright",
    "loopbr",
    "nebulus spikeball", "nebulus spikeball 2", "nebulus spikeball 3",
    "nebulus spikeball 4",
    "ssclonet", "ssclonetails", "standard time", "switchA", "switchAlaser",
    "switchAlaser 2", "switchB", "switchBlaser", "switchBlaser 2",
    "switchBlaser 3", "switchBlaser 4", "switchBlaser 5",
    "switchBlaser bossr", "trex laser", "upcrystal", "wormexplode 2",
    "wormexplode1",
]

# Piezas del suelo que se arma solo en A2 (A2 #2789 a #2804).
ASSEMBLING_FLOOR_EXTRA = [
    "Active 12", "Active 13", "Active 18", "Active 19", "Active 20",
    "Active 21", "Active 60", "Active 67", "Active 68", "Active 69",
    "Active 70", "Active 71", "Active 72", "Active 76", "Active 79",
    "Active 80", "Active 81", "Active 82", "Active 83",
]

ASSEMBLING_FLOOR = {
    "Active 12", "Active 13", "Active 18", "Active 19", "Active 20",
    "Active 21", "Active 60", "Active 67", "Active 68", "Active 69",
    "Active 70", "Active 71", "Active 72", "Active 76", "Active 79",
    "Active 80", "Active 81", "Active 82", "Active 83", "Active 84",
    "Active 85", "Active 86", "Active 87", "Active 88", "Active 89",
    "Active 91",
}


class TestCosmicChasmKinds(unittest.TestCase):
    def setUp(self) -> None:
        self.raw = json.loads(KINDS_PATH.read_text(encoding="utf-8"))
        self.base = json.loads(BASE_PATH.read_text(encoding="utf-8"))

    def test_header(self) -> None:
        self.assertEqual(self.raw["schema_version"], 1)
        self.assertEqual(self.raw["extends"], "final_fall_object_kinds.json")
        self.assertTrue(self.raw["notes"])
        self.assertIsInstance(self.raw["objects"], dict)
        self.assertIsInstance(self.raw["frame_overrides"], dict)

    def test_exact_names(self) -> None:
        names = set(self.raw["objects"])
        expected = set(EXPECTED_NAMES) | set(ASSEMBLING_FLOOR_EXTRA)
        self.assertEqual(sorted(names - expected), [], "sobran nombres")
        self.assertEqual(sorted(expected - names), [], "faltan nombres")

    def test_valid_kinds_and_reasons(self) -> None:
        valid = set(self.base["valid_kinds"])
        for label, entry in self.raw["objects"].items():
            with self.subTest(name=label):
                self.assertIn(entry["target"], ("objects", "decor", "skipped"))
                if entry["target"] == "objects":
                    self.assertIn(entry["kind"], valid)
                else:
                    self.assertNotIn("kind", entry)
                self.assertIsInstance(entry.get("reason"), str)
                self.assertTrue(entry["reason"].strip())

    def test_assembling_floor_entries(self) -> None:
        for name in sorted(ASSEMBLING_FLOOR):
            with self.subTest(name=name):
                entry = self.raw["objects"][name]
                self.assertEqual(entry["target"], "objects")
                self.assertEqual(entry["kind"], "platform")
                self.assertEqual(entry["params"], {"behavior": "assembling_floor"})
                self.assertIn("A2 #2789 a #2804", entry["reason"])

    def test_zero_inside_both_acts_skipped(self) -> None:
        both_zero = [
            "Active object 19", "Active object 4", "AssArray Object",
            "Backdrop object 10", "Backdrop object 18", "Backdrop object 9",
            "CosmicValues", "Fly bot", "KnucklesTT", "Monitor_SuperForm 2",
            "PlayerSkin_SonicTT", "SKTT", "SSTT", "Spike", "bgeggman",
            "clone", "clonet", "clonetails", "clonetime", "collapsebridge",
            "gravitymod", "ssclonet", "ssclonetails", "standard time",
            "switchA", "switchB",
        ]
        for name in both_zero:
            with self.subTest(name=name):
                self.assertEqual(self.raw["objects"][name]["target"], "skipped")

    def test_frame_overrides_reference_known_names(self) -> None:
        frames = self.raw["frame_overrides"]
        self.assertIn("20", frames)
        for fi, overrides in frames.items():
            for name, entry in overrides.items():
                with self.subTest(frame=fi, name=name):
                    self.assertIn(name, self.raw["objects"])
                    self.assertIn(entry["target"], ("objects", "decor", "skipped"))
                    if entry["target"] == "objects":
                        self.assertIn(entry["kind"], set(self.base["valid_kinds"]))
                    self.assertTrue(entry.get("reason", "").strip())


if __name__ == "__main__":
    unittest.main()
