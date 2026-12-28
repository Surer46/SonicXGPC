"""Unit and integration tests for tools/fusion/export_layout.py and Final Fall layout JSONs.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py" -v
"""

from __future__ import annotations

import contextlib
import io
import json
import struct
import sys
import tempfile
import unittest
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

KINDS_PATH = FUSION_TOOLS_DIR / "final_fall_object_kinds.json"
LAYOUT_DIR = REPO_ROOT / "port" / "assets" / "final_fall" / "layout"
ACT1_PATH = LAYOUT_DIR / "act1.json"
ACT2_PATH = LAYOUT_DIR / "act2.json"
GUI_PATH = LAYOUT_DIR / "gui.json"

EXPECTED_TOP_KEYS = [
    "schema_version",
    "source_mfa_sha256",
    "frame_index",
    "frame_name",
    "width_px",
    "height_px",
    "background_color",
    "layers",
    "player_start",
    "decor",
    "objects",
    "skipped",
    "notes",
    "parallax",
]
EXPECTED_PARALLAX_KEYS = [
    "object",
    "handle",
    "x",
    "y",
    "layer",
    "width",
    "height",
    "image",
    "flags_raw",
    "colors_raw",
    "alterable_values",
    "D",
    "E",
    "F",
    "G",
]
IMAGES_ASSET_DIR = REPO_ROOT / "port" / "assets" / "final_fall" / "images"
EXPECTED_LAYER_KEYS = ["index", "name", "scroll_x", "scroll_y", "exported"]
EXPECTED_START_KEYS = ["x", "y", "facing_left", "marker_object", "offset", "event_refs"]
EXPECTED_DECOR_KEYS = [
    "object",
    "object_handle",
    "type",
    "image",
    "x",
    "y",
    "layer",
    "draw_order",
    "in_collision",
    "quick",
]
EXPECTED_QUICK_KEYS = ["width", "height", "shape", "fill"]
EXPECTED_OBJECT_KEYS = [
    "id",
    "object",
    "object_handle",
    "kind",
    "image",
    "x",
    "y",
    "layer",
    "params",
]
EXPECTED_SKIPPED_KEYS = ["object", "type", "count", "reason"]

VALID_KINDS = {
    "ring",
    "monitor",
    "spring",
    "spikes",
    "enemy",
    "checkpoint",
    "goal",
    "platform",
    "layer_switcher",
    "hazard",
    "start_marker",
    "water",
    "scenery",
    "trigger",
    "unknown",
}


class TestSyntheticLayoutValidation(unittest.TestCase):
    """Synthetic tests that require no .mfa file."""

    def test_unclassified_object_name_raises_error(self) -> None:
        kinds_doc = export_layout.load_object_kinds(KINDS_PATH)
        synth_frame = mfa_reader.FrameData(
            index=9,
            handle=3,
            name="Synthetic Frame",
            width=640,
            height=480,
            background_color=[0, 0, 0],
            flags=0,
            layers=[mfa_reader.LayerInfo(index=0, name="Level (Low) Layer", flags=1, scroll_x=1.0, scroll_y=1.0)],
            objects={
                9999: mfa_reader.ObjectItem(
                    handle=9999,
                    name="Unlisted_Mystery_Object_XYZ",
                    type_id=2,
                    type_name="Active",
                )
            },
            instances=[mfa_reader.InstanceInfo(x=100, y=100, handle=9999, layer=0)],
        )
        with self.assertRaises(ValueError) as ctx1:
            export_layout.validate_all_frame_objects_classified(synth_frame, kinds_doc)
        self.assertIn("Unlisted_Mystery_Object_XYZ", str(ctx1.exception))

        with self.assertRaises(ValueError) as ctx2:
            export_layout.resolve_object_classification("Unlisted_Mystery_Object_XYZ", 9, kinds_doc)
        self.assertIn("Unlisted_Mystery_Object_XYZ", str(ctx2.exception))

    def test_invalid_kind_in_classification_file_raises(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            bad_path = Path(tmpdir) / "bad_kinds.json"
            bad_doc = {
                "schema_version": 1,
                "objects": {
                    "BadObj": {"target": "objects", "kind": "not_a_real_kind", "reason": "test"}
                },
            }
            bad_path.write_text(json.dumps(bad_doc), encoding="utf-8")
            with self.assertRaises(ValueError):
                export_layout.load_object_kinds(bad_path)


    def test_decode_kcboxb_offsets(self) -> None:
        data = struct.pack("<HHIIIII", 320, 240, 0x00040622, 1, 2, 3, 792) + bytes(196)
        self.assertEqual(
            export_layout.decode_kcboxb(data),
            {"width": 320, "height": 240, "image": 792, "flags_raw": 0x00040622, "colors_raw": [1, 2, 3]},
        )
        with self.assertRaises(ValueError):
            export_layout.decode_kcboxb(data[:23])

    def test_is_visible_at_start(self) -> None:
        visible = mfa_reader.ObjectItem(
            handle=1162,
            name="Active 55",
            type_id=2,
            type_name="Active",
            new_object_flags=0x08,
        )
        invisible = mfa_reader.ObjectItem(
            handle=1280,
            name="Active 18",
            type_id=2,
            type_name="Active",
            new_object_flags=0x00,
        )
        self.assertTrue(export_layout.is_visible_at_start(visible))
        self.assertFalse(export_layout.is_visible_at_start(invisible))

    def test_active_48_is_air_bubbler_only_in_peak_panic_2(self) -> None:
        kinds_doc = export_layout.load_object_kinds(KINDS_PATH)
        pp2 = export_layout.resolve_object_classification("Active 48", 12, kinds_doc)
        self.assertEqual(pp2["target"], "objects")
        self.assertEqual(pp2["kind"], "scenery")
        self.assertEqual(pp2["params"], {"behavior": "air_bubbler"})
        for fi in (9, 10, 11):
            other = export_layout.resolve_object_classification("Active 48", fi, kinds_doc)
            self.assertEqual(other["target"], "skipped")


class TestRealFinalFallLayout(unittest.TestCase):
    """Integration tests on committed act1.json / act2.json and the real .mfa."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f".mfa not found at {MFA_PATH}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.kinds_doc = export_layout.load_object_kinds(KINDS_PATH)
        cls.act1 = json.loads(ACT1_PATH.read_text(encoding="utf-8"))
        cls.act2 = json.loads(ACT2_PATH.read_text(encoding="utf-8"))
        cls.gui = json.loads(GUI_PATH.read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_contract_schema_key_order_types_sorting_and_ids(self) -> None:
        expected_sha = "2e10d2734a307a23cd886255f975af43e08f791ba6004cd74f7e8a23da66269c"
        for doc, fi, fname, w, h in (
            (self.act1, 9, "Final Fall Act 1", 12000, 4000),
            (self.act2, 10, "Final Fall Act 2", 15000, 2000),
        ):
            with self.subTest(frame=fi):
                self.assertEqual(list(doc.keys()), EXPECTED_TOP_KEYS)
                self.assertEqual(doc["schema_version"], 1)
                self.assertEqual(doc["source_mfa_sha256"], expected_sha)
                self.assertEqual(doc["frame_index"], fi)
                self.assertEqual(doc["frame_name"], fname)
                self.assertEqual(doc["width_px"], w)
                self.assertEqual(doc["height_px"], h)
                self.assertEqual(doc["background_color"], [181, 140, 45])
                self.assertIsInstance(doc["notes"], str)
                self.assertGreater(len(doc["notes"]), 20)

                # Layers contract & exported flag
                self.assertEqual(len(doc["layers"]), 7)
                for idx, layer in enumerate(doc["layers"]):
                    self.assertEqual(list(layer.keys()), EXPECTED_LAYER_KEYS)
                    self.assertEqual(layer["index"], idx)
                    self.assertIsInstance(layer["name"], str)
                    self.assertIsInstance(layer["scroll_x"], (int, float))
                    self.assertIsInstance(layer["scroll_y"], (int, float))
                    expected_exp = layer["name"] not in ("GUI", "Level Card")
                    self.assertIs(layer["exported"], expected_exp)

                # player_start contract
                self.assertEqual(list(doc["player_start"].keys()), ["sonic", "tails", "knuckles"])
                for char_key, ps in doc["player_start"].items():
                    self.assertIsNotNone(ps, f"{char_key} start should not be None in frame {fi}")
                    self.assertEqual(list(ps.keys()), EXPECTED_START_KEYS)
                    self.assertIsInstance(ps["x"], int)
                    self.assertIsInstance(ps["y"], int)
                    self.assertIsInstance(ps["facing_left"], bool)
                    self.assertIsInstance(ps["marker_object"], str)
                    self.assertEqual(len(ps["offset"]), 2)
                    self.assertGreaterEqual(len(ps["event_refs"]), 1)

                # decor contract & ordering
                decor_sort_keys = []
                draw_orders_by_layer: dict[int, set[int]] = {}
                for d in doc["decor"]:
                    extra = [k for k in ("visible_at_start", "roll_tunnel") if k in d]
                    self.assertEqual(list(d.keys()), EXPECTED_DECOR_KEYS + extra)
                    if "visible_at_start" in d:
                        self.assertEqual(d["type"], "Active")
                        self.assertIs(d["visible_at_start"], False)
                    if "roll_tunnel" in d:
                        self.assertIs(d["roll_tunnel"], True)
                    self.assertIn(d["type"], ("Backdrop", "Quick Backdrop", "Active"))
                    self.assertIsInstance(d["object"], str)
                    self.assertIsInstance(d["object_handle"], int)
                    self.assertTrue(d["image"] is None or isinstance(d["image"], int))
                    self.assertIsInstance(d["x"], int)
                    self.assertIsInstance(d["y"], int)
                    self.assertIsInstance(d["layer"], int)
                    self.assertIsInstance(d["draw_order"], int)
                    self.assertGreaterEqual(d["draw_order"], 0)
                    layer_orders = draw_orders_by_layer.setdefault(d["layer"], set())
                    self.assertNotIn(
                        d["draw_order"],
                        layer_orders,
                        f"Duplicate draw_order {d['draw_order']} in layer {d['layer']} (frame {fi})",
                    )
                    layer_orders.add(d["draw_order"])
                    self.assertIsInstance(d["in_collision"], bool)
                    if d["type"] == "Quick Backdrop":
                        self.assertIsInstance(d["quick"], dict)
                        self.assertEqual(list(d["quick"].keys()), EXPECTED_QUICK_KEYS)
                        self.assertEqual(d["quick"]["shape"], "rectangle")
                        self.assertEqual(d["quick"]["fill"], "motif")
                    else:
                        self.assertIsNone(d["quick"])
                    decor_sort_keys.append((d["layer"], d["y"], d["x"], d["object_handle"]))
                self.assertEqual(decor_sort_keys, sorted(decor_sort_keys))

                # objects contract, kind enum, ordering, consecutive ids
                obj_sort_keys = []
                for expected_id, o in enumerate(doc["objects"]):
                    self.assertEqual(list(o.keys()), EXPECTED_OBJECT_KEYS)
                    self.assertEqual(o["id"], expected_id)
                    self.assertIn(o["kind"], VALID_KINDS)
                    self.assertIsInstance(o["object"], str)
                    self.assertIsInstance(o["object_handle"], int)
                    self.assertTrue(o["image"] is None or isinstance(o["image"], int))
                    self.assertIsInstance(o["x"], int)
                    self.assertIsInstance(o["y"], int)
                    self.assertIsInstance(o["layer"], int)
                    self.assertIsInstance(o["params"], dict)
                    obj_sort_keys.append((o["layer"], o["y"], o["x"], o["object_handle"]))
                self.assertEqual(obj_sort_keys, sorted(obj_sort_keys))

                # skipped contract
                for s in doc["skipped"]:
                    self.assertEqual(list(s.keys()), EXPECTED_SKIPPED_KEYS)
                    self.assertIsInstance(s["object"], str)
                    self.assertIsInstance(s["type"], str)
                    self.assertIsInstance(s["count"], int)
                    self.assertGreater(s["count"], 0)
                    self.assertIsInstance(s["reason"], str)

    def test_regeneration_determinism_matches_committed_bytes(self) -> None:
        committed_a1 = ACT1_PATH.read_bytes()
        committed_a2 = ACT2_PATH.read_bytes()
        committed_gui = GUI_PATH.read_bytes()
        with tempfile.TemporaryDirectory() as tmpdir:
            out_a = Path(tmpdir) / "run_a"
            out_b = Path(tmpdir) / "run_b"
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(export_layout.main([str(MFA_PATH), str(out_a)]), 0)
                self.assertEqual(export_layout.main([str(MFA_PATH), str(out_b)]), 0)
            self.assertEqual((out_a / "act1.json").read_bytes(), (out_b / "act1.json").read_bytes())
            self.assertEqual((out_a / "act2.json").read_bytes(), (out_b / "act2.json").read_bytes())
            self.assertEqual((out_a / "gui.json").read_bytes(), (out_b / "gui.json").read_bytes())
            self.assertEqual((out_a / "act1.json").read_bytes(), committed_a1)
            self.assertEqual((out_a / "act2.json").read_bytes(), committed_a2)
            self.assertEqual((out_a / "gui.json").read_bytes(), committed_gui)

    def test_literal_counts_and_second_way_frame_json_verification(self) -> None:
        # Hand-written literals confirmed independently against `mfa_reader.py frame` JSON
        expected = {
            9: {
                "doc": self.act1,
                "frame_instances": 2241,
                "decor": 1312,
                "objects": 432,
                "skipped_instances": 485,
                "parallax": 12,
                "kinds": {
                    "ring": 150,
                    "monitor": 41,
                    "spring": 26,
                    "spikes": 20,
                    "enemy": 41,
                    "checkpoint": 5,
                    "goal": 16,
                    "platform": 37,
                    "layer_switcher": 36,
                    "hazard": 16,
                    "start_marker": 3,
                    "water": 2,
                    "scenery": 5,
                    "trigger": 34,
                },
            },
            10: {
                "doc": self.act2,
                "frame_instances": 1954,
                "decor": 1090,
                "objects": 407,
                "skipped_instances": 438,
                "parallax": 19,
                "kinds": {
                    "ring": 119,
                    "monitor": 32,
                    "spring": 23,
                    "spikes": 16,
                    "enemy": 37,
                    "checkpoint": 6,
                    "goal": 16,
                    "platform": 44,
                    "layer_switcher": 24,
                    "hazard": 24,
                    "start_marker": 3,
                    "water": 2,
                    "scenery": 23,
                    "trigger": 38,
                },
            },
        }
        for fi, exp in expected.items():
            with self.subTest(frame=fi):
                doc = exp["doc"]
                self.assertEqual(len(doc["decor"]), exp["decor"])
                self.assertEqual(len(doc["objects"]), exp["objects"])
                skipped_sum = sum(s["count"] for s in doc["skipped"])
                self.assertEqual(skipped_sum, exp["skipped_instances"])
                self.assertEqual(len(doc["parallax"]), exp["parallax"])
                self.assertNotIn("parallax", {s["reason"] for s in doc["skipped"]})
                self.assertEqual(
                    len(doc["decor"]) + len(doc["objects"]) + len(doc["parallax"]) + skipped_sum,
                    exp["frame_instances"],
                )

                actual_kinds = dict(Counter(o["kind"] for o in doc["objects"]))
                self.assertEqual(actual_kinds, exp["kinds"])
                self.assertEqual(actual_kinds.get("unknown", 0), 0)

                # Independent second-way verification from mfa_reader build_frame_layout (subcommand `frame`)
                raw_layout = self.mfa.build_frame_layout(fi)
                self.assertEqual(len(raw_layout["instances"]), exp["frame_instances"])
                non_exp = {l["index"] for l in raw_layout["layers"] if l["name"] in ("GUI", "Level Card")}
                second_way_kinds: Counter[str] = Counter()
                for inst in raw_layout["instances"]:
                    if inst["layer"] in non_exp:
                        continue
                    obj_name = raw_layout["objects"][str(inst["handle"])]["name"]
                    cls = export_layout.resolve_object_classification(obj_name, fi, self.kinds_doc)
                    if cls["target"] == "objects":
                        # Exclude Fusion Create-Object ref placeholders at L0 (0,0) or (-4,-5)
                        if inst["layer"] == 0 and (inst["x"], inst["y"]) in ((0, 0), (-4, -5)):
                            continue
                        second_way_kinds[cls["kind"]] += 1
                self.assertEqual(dict(second_way_kinds), exp["kinds"])

    def test_player_start_literals_and_event_refs(self) -> None:
        self.assertEqual(
            self.act1["player_start"]["sonic"],
            {
                "x": 381,
                "y": -915,
                "facing_left": False,
                "marker_object": "Player_StartingPointSonic",
                "offset": [16, 16],
                "event_refs": [{"group": 35, "event": 318}],
            },
        )
        self.assertEqual(
            self.act1["player_start"]["tails"],
            {
                "x": 381,
                "y": -915,
                "facing_left": False,
                "marker_object": "Player_StartingPointSonic",
                "offset": [16, 16],
                "event_refs": [{"group": 35, "event": 319}],
            },
        )
        self.assertEqual(
            self.act1["player_start"]["knuckles"],
            {
                "x": 1451,
                "y": 3059,
                "facing_left": True,
                "marker_object": "Player_StartingPointKnuckles",
                "offset": [16, 16],
                "event_refs": [{"group": 35, "event": 320}, {"group": None, "event": 2329}],
            },
        )

        self.assertEqual(
            self.act2["player_start"]["sonic"],
            {
                "x": 587,
                "y": 838,
                "facing_left": True,
                "marker_object": "Player_StartingPointSonic",
                "offset": [16, 16],
                "event_refs": [{"group": 32, "event": 244}, {"group": None, "event": 2284}],
            },
        )
        self.assertEqual(
            self.act2["player_start"]["tails"],
            {
                "x": 587,
                "y": 838,
                "facing_left": True,
                "marker_object": "Player_StartingPointSonic",
                "offset": [16, 16],
                "event_refs": [{"group": 32, "event": 245}, {"group": None, "event": 2284}],
            },
        )
        self.assertEqual(
            self.act2["player_start"]["knuckles"],
            {
                "x": 609,
                "y": 837,
                "facing_left": True,
                "marker_object": "Player_StartingPointKnuckles",
                "offset": [16, 16],
                "event_refs": [{"group": 32, "event": 246}, {"group": None, "event": 2284}],
            },
        )

    def test_three_concrete_objects_per_act_literals(self) -> None:
        def find_exact(doc: dict, name: str, x: int, y: int) -> dict:
            matches = [o for o in doc["objects"] if o["object"] == name and o["x"] == x and o["y"] == y]
            self.assertEqual(len(matches), 1, f"Expected 1 match for {name} at ({x},{y}), got {len(matches)}")
            return matches[0]

        # Act 1: 1 ring, 1 monitor, 1 spring
        a1_ring = find_exact(self.act1, "Object_Ring", 9607, 601)
        self.assertEqual(a1_ring["kind"], "ring")
        self.assertEqual(a1_ring["params"], {})
        self.assertEqual(a1_ring["image"], 2305)

        a1_mon = find_exact(self.act1, "Monitor_10Rings 2", 3854, 1200)
        self.assertEqual(a1_mon["kind"], "monitor")
        self.assertEqual(a1_mon["params"], {"content": "10rings"})
        self.assertEqual(a1_mon["image"], 1322)

        a1_spr = find_exact(self.act1, "RedSpring_Up 2", 8685, 1348)
        self.assertEqual(a1_spr["kind"], "spring")
        self.assertEqual(a1_spr["params"], {"color": "red", "direction": "up"})
        self.assertEqual(a1_spr["image"], 334)

        # Act 2: 1 ring, 1 monitor, 1 spring
        a2_ring = find_exact(self.act2, "Object_Ring", 3800, 126)
        self.assertEqual(a2_ring["kind"], "ring")
        self.assertEqual(a2_ring["params"], {})
        self.assertEqual(a2_ring["image"], 2305)

        a2_mon = find_exact(self.act2, "Monitor_10Rings 2", 8330, 248)
        self.assertEqual(a2_mon["kind"], "monitor")
        self.assertEqual(a2_mon["params"], {"content": "10rings"})
        self.assertEqual(a2_mon["image"], 1322)

        a2_spr = find_exact(self.act2, "YellowSpring_Up", 5690, 408)
        self.assertEqual(a2_spr["kind"], "spring")
        self.assertEqual(a2_spr["params"], {"color": "yellow", "direction": "up"})
        self.assertEqual(a2_spr["image"], 1057)

    def test_parallax_contract_and_instance_order(self) -> None:
        for doc, fi in ((self.act1, 9), (self.act2, 10)):
            with self.subTest(frame=fi):
                frame = self.mfa.read_frame(fi)
                for p in doc["parallax"]:
                    self.assertEqual(list(p.keys()), EXPECTED_PARALLAX_KEYS)
                    self.assertEqual(len(p["colors_raw"]), 3)
                    self.assertIsInstance(p["flags_raw"], int)
                    self.assertIsInstance(p["alterable_values"], list)
                    self.assertGreater(p["width"], 0)
                    self.assertGreater(p["height"], 0)
                names = {p["object"] for p in doc["parallax"]}
                in_frame_order = [
                    (frame.objects[i.handle].name, i.handle, i.x, i.y, i.layer)
                    for i in frame.instances
                    if frame.objects[i.handle].name in names
                ]
                self.assertEqual(
                    [(p["object"], p["handle"], p["x"], p["y"], p["layer"]) for p in doc["parallax"]],
                    in_frame_order,
                )

    def test_parallax_setup_value_literals(self) -> None:
        def piece(doc: dict, name: str) -> dict:
            matches = [p for p in doc["parallax"] if p["object"] == name]
            self.assertEqual(len(matches), 1, f"Expected 1 parallax piece named {name}")
            return matches[0]

        a1_lpp2 = piece(self.act1, "Level_Parallax_Piece 2")
        self.assertEqual((a1_lpp2["D"], a1_lpp2["G"]), (0.88, -0.1))
        self.assertIsNone(a1_lpp2["F"])
        a1_hp14 = piece(self.act1, "hp1.4")
        self.assertEqual((a1_hp14["D"], a1_hp14["F"], a1_hp14["G"]), (0.95, 0, 0))
        self.assertEqual(piece(self.act2, "hp1. 3")["D"], 0.9)
        self.assertIsNone(piece(self.act1, "Level_Parallax_Piece 4")["G"])

    def test_parallax_images_exist_in_bank_and_assets(self) -> None:
        for doc in (self.act1, self.act2):
            for p in doc["parallax"]:
                with self.subTest(frame=doc["frame_index"], piece=p["object"]):
                    self.assertIn(p["image"], self.mfa.images)
                    info = self.mfa.images[p["image"]]
                    self.assertGreater(info.width, 0)
                    self.assertGreater(info.height, 0)
                    self.assertTrue((IMAGES_ASSET_DIR / f"{p['image']}.png").is_file())

    def test_all_object_names_in_both_frames_exist_in_kinds_file(self) -> None:
        all_names: set[str] = set()
        for fi in (9, 10):
            frame = self.mfa.read_frame(fi)
            export_layout.validate_all_frame_objects_classified(frame, self.kinds_doc)
            all_names.update(obj.name for obj in frame.objects.values())
        self.assertEqual(len(all_names), 731)
        self.assertEqual(set(self.kinds_doc["objects"].keys()), all_names)

    def test_act1_grass_draws_in_front_of_overlapping_foliage_backdrop_28(self) -> None:
        """Verify draw_order places Act 1 valley grass (Backdrop 57) ahead of bush (Backdrop object 28)."""
        bush_matches = [
            d for d in self.act1["decor"]
            if d["object"] == "Backdrop object 28" and d["image"] == 2372 and d["x"] == 872 and d["y"] == 2034
        ]
        grass_matches = [
            d for d in self.act1["decor"]
            if d["object"] == "Backdrop 57" and d["image"] == 2480 and d["x"] == 880 and d["y"] == 2020
        ]
        self.assertEqual(len(bush_matches), 1)
        self.assertEqual(len(grass_matches), 1)
        bush = bush_matches[0]
        grass = grass_matches[0]
        self.assertEqual(bush["layer"], 1)
        self.assertEqual(grass["layer"], 1)
        self.assertEqual(bush["draw_order"], 416)
        self.assertEqual(grass["draw_order"], 487)
        self.assertGreater(grass["draw_order"], bush["draw_order"])

    def test_gui_json_contract_hud_objects_and_counter_digits(self) -> None:
        """Verify gui.json schema, HUD instances in frames 9/10, visibility, and Counter 0..9 digits."""
        self.assertTrue(GUI_PATH.is_file())
        self.assertEqual(self.gui["schema_version"], self.act1["schema_version"])
        self.assertEqual(self.gui["source_mfa_sha256"], self.act1["source_mfa_sha256"])
        self.assertEqual(list(self.gui["frames"].keys()), ["9", "10"])

        expected_finalmask_digits = [53, 121, 2347, 2363, 2364, 2365, 2366, 2367, 2368, 2369]
        required_hud_names = {
            "GUI_ScoreTimeRings",
            "finalmaskscore",
            "finalmaskminutes",
            "finalmaskseconds",
            "finalmaskmilli",
            "finalmaskrings",
            "livesmaskfinal",
            "timerdivider",
            "GUI_Icon",
        }
        expected_base_keys = [
            "object",
            "object_handle",
            "type",
            "image",
            "x",
            "y",
            "layer",
            "layer_name",
            "draw_order",
            "visible_at_start",
        ]

        for fi_s, expected_gui_layer, expected_count in (("9", 5, 44), ("10", 4, 36)):
            fdoc = self.gui["frames"][fi_s]
            self.assertEqual(fdoc["frame_index"], int(fi_s))
            self.assertEqual(fdoc["gui_layer"], expected_gui_layer)
            insts = fdoc["instances"]
            self.assertEqual(len(insts), expected_count)

            names = {item["object"] for item in insts}
            self.assertTrue(required_hud_names.issubset(names))

            by_name = {item["object"]: item for item in insts}
            self.assertTrue(by_name["GUI_ScoreTimeRings"]["visible_at_start"])
            self.assertFalse(by_name["GUI_ScoreTimeRings 2"]["visible_at_start"])
            self.assertFalse(by_name["GUI_Pause"]["visible_at_start"])

            for item in insts:
                if item["type"] == "Counter":
                    self.assertEqual(list(item.keys()), expected_base_keys + ["digits"])
                    self.assertEqual(len(item["digits"]), 10)
                    self.assertTrue(all(isinstance(h, int) for h in item["digits"]))
                    if item["object"].startswith("finalmask") or item["object"].startswith("livesmask"):
                        self.assertEqual(item["digits"], expected_finalmask_digits)
                else:
                    self.assertEqual(list(item.keys()), expected_base_keys)
                self.assertIsInstance(item["visible_at_start"], bool)


if __name__ == "__main__":
    unittest.main()
