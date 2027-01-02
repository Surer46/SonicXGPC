"""Validaciones del archivo tools/fusion/cosmic_chasm_collision_objects.json."""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_DIR))

import build_collision  # noqa: E402

CLASSIFICATION_PATH = FUSION_DIR / "cosmic_chasm_collision_objects.json"
EXPECTED_FRAME_COUNTS = {"19": 142, "20": 175}
EXPECTED_Q56_COUNT = 26


class CosmicChasmCollisionObjectsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.data = json.loads(CLASSIFICATION_PATH.read_text(encoding="utf-8"))

    def test_top_level_format_and_rules(self) -> None:
        self.assertEqual(self.data.get("schema_version"), 1)
        self.assertIsInstance(self.data.get("source_mfa"), str)
        self.assertTrue(self.data["source_mfa"].strip())
        self.assertIsInstance(self.data.get("notes"), str)
        self.assertTrue(self.data["notes"].strip())

        rules = self.data.get("rules")
        self.assertIsInstance(rules, list)
        self.assertTrue(len(rules) > 0)
        for rule in rules:
            self.assertIn(rule, build_collision.VALID_RULES)

        frames = self.data.get("frames")
        self.assertIsInstance(frames, dict)
        self.assertEqual(set(frames.keys()), set(EXPECTED_FRAME_COUNTS.keys()))

    def test_frame_counts_and_unique_handles(self) -> None:
        for fk, expected_count in EXPECTED_FRAME_COUNTS.items():
            frame = self.data["frames"][fk]
            self.assertEqual(frame.get("frame_index"), int(fk))
            self.assertIsInstance(frame.get("frame_name"), str)
            self.assertTrue(frame["frame_name"].strip())

            objects = frame.get("objects")
            self.assertIsInstance(objects, list)
            self.assertEqual(
                len(objects),
                expected_count,
                f"Frame {fk}: se esperaban {expected_count} objetos, hay {len(objects)}",
            )

            handles = [obj["handle"] for obj in objects]
            self.assertEqual(
                len(handles),
                len(set(handles)),
                f"Frame {fk}: hay handles repetidos",
            )

    def test_valid_entries_and_non_empty_reasons(self) -> None:
        required_keys = {
            "handle",
            "name",
            "type",
            "qualifiers",
            "classification",
            "doubtful",
            "reason",
        }
        for fk, frame in self.data["frames"].items():
            for obj in frame["objects"]:
                self.assertTrue(required_keys.issubset(obj.keys()), f"f{fk} {obj}")
                self.assertIsInstance(obj["handle"], int)
                self.assertIsInstance(obj["name"], str)
                self.assertTrue(obj["name"].strip())
                self.assertIsInstance(obj["qualifiers"], list)
                self.assertIn(
                    obj["classification"],
                    build_collision.VALID_CLASSIFICATIONS,
                    f"f{fk} h={obj['handle']} {obj['name']}",
                )
                self.assertIsInstance(obj["doubtful"], bool)
                self.assertFalse(
                    obj["doubtful"],
                    f"f{fk} h={obj['handle']} {obj['name']} sigue dudoso",
                )
                self.assertIsInstance(obj["reason"], str)
                self.assertTrue(
                    obj["reason"].strip(),
                    f"f{fk} h={obj['handle']} {obj['name']} sin razón",
                )

    def test_qualifier_56_pieces_are_dynamic(self) -> None:
        q56_objects = [
            (fk, obj)
            for fk, frame in self.data["frames"].items()
            for obj in frame["objects"]
            if 56 in obj["qualifiers"]
        ]
        self.assertEqual(len(q56_objects), EXPECTED_Q56_COUNT)
        for fk, obj in q56_objects:
            self.assertEqual(
                obj["classification"],
                "dynamic",
                f"f{fk} h={obj['handle']} {obj['name']} (calificador 56) debe ser dynamic",
            )
            self.assertFalse(obj["doubtful"])


if __name__ == "__main__":
    unittest.main()
