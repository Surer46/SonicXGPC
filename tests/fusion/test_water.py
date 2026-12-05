"""Unit and integration tests for MFA event decoding and water.json export (B4).

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py" -v
"""

from __future__ import annotations

import contextlib
import io
import json
import re
import struct
import sys
import tempfile
import unittest
import warnings
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

import export_water  # noqa: E402
import mfa_reader  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

WATER_JSON_PATH = REPO_ROOT / "port" / "assets" / "water" / "water.json"


def _pack_param(pcode: int, payload: bytes) -> bytes:
    return struct.pack("<Hh", 4 + len(payload), pcode) + payload


def _pack_expr_int(value: int, comparison: int = 0) -> bytes:
    # i16 comparison + token(ot=-1, code=0, size=10, i32 value) + terminator(0, 0)
    tok = struct.pack("<hhHi", -1, 0, 10, value)
    term = struct.pack("<hh", 0, 0)
    return struct.pack("<h", comparison) + tok + term


def _pack_condition(
    object_type: int,
    code: int,
    object_info: int,
    params: list[bytes],
    flags: int = 0,
    ident: int = 0x8000,
) -> bytes:
    body = b"".join(params)
    size = 16 + len(body)
    hdr = struct.pack(
        "<HhhHHBBBBH",
        size,
        object_type,
        code,
        object_info,
        0,
        flags,
        0,
        len(params),
        0,
        ident,
    )
    return hdr + body


def _pack_action(
    object_type: int,
    code: int,
    object_info: int,
    params: list[bytes],
    flags: int = 0,
) -> bytes:
    body = b"".join(params)
    size = 14 + len(body)
    hdr = struct.pack(
        "<HhhHHBBBB",
        size,
        object_type,
        code,
        object_info,
        0,
        flags,
        0,
        len(params),
        0,
    )
    return hdr + body


def _pack_event_group(conds: list[bytes], acts: list[bytes], flags: int = 0) -> bytes:
    body = b"".join(conds) + b"".join(acts)
    total_size = 14 + len(body)
    hdr = struct.pack("<hBBH8s", -total_size, len(conds), len(acts), flags, b"\x00" * 8)
    return hdr + body


class TestSyntheticEvtsDecoding(unittest.TestCase):
    """Synthetic binary Evts tests without touching any real .mfa."""

    def test_single_event_constant_640_decodes_object_codes_and_value(self) -> None:
        evob = {
            42: mfa_reader.EventObject(
                handle=42,
                event_type=1,
                object_type=2,
                name="Water_Surface",
                type_name="Sprite",
                item_handle=42,
            )
        }
        cond = _pack_condition(object_type=2, code=-27, object_info=42, params=[])
        act_param = _pack_param(22, _pack_expr_int(640))
        act = _pack_action(object_type=2, code=31, object_info=42, params=[act_param])
        evts_raw = _pack_event_group([cond], [act]) + struct.pack("<h", 0)

        warn_list: list[dict] = []
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            events = mfa_reader.decode_evts_block(evts_raw, evob_map=evob, warn_list=warn_list)

        self.assertEqual(len(caught), 0)
        self.assertEqual(len(warn_list), 0)
        self.assertEqual(len(events), 1)
        ev = events[0]
        self.assertEqual(len(ev.conditions), 1)
        self.assertEqual(len(ev.actions), 1)

        c0 = ev.conditions[0]
        self.assertEqual(c0.object_name, "Water_Surface")
        self.assertEqual(c0.object_type, 2)
        self.assertEqual(c0.code, -27)

        a0 = ev.actions[0]
        self.assertEqual(a0.object_name, "Water_Surface")
        self.assertEqual(a0.object_type, 2)
        self.assertEqual(a0.code, 31)
        self.assertEqual(len(a0.params), 1)
        self.assertEqual(a0.params[0].kind, "expression")
        self.assertEqual(a0.params[0].value["constant_value"], 640)

    def test_unknown_parameter_skips_with_warning_and_next_event_reads_cleanly(self) -> None:
        evob = {
            7: mfa_reader.EventObject(
                handle=7,
                event_type=1,
                object_type=2,
                name="Master_Level",
                type_name="Sprite",
                item_handle=7,
            )
        }
        # Event 1: action with unknown param code 999 (payload 6 bytes)
        cond1 = _pack_condition(object_type=-3, code=-1, object_info=0, params=[])
        unk_param = _pack_param(999, b"\x11\x22\x33\x44\x55\x66")
        act1 = _pack_action(object_type=2, code=31, object_info=7, params=[unk_param])
        grp1 = _pack_event_group([cond1], [act1])

        # Event 2: valid action with expression constant 1234
        cond2 = _pack_condition(object_type=-3, code=-1, object_info=0, params=[])
        ok_param = _pack_param(22, _pack_expr_int(1234))
        act2 = _pack_action(object_type=2, code=31, object_info=7, params=[ok_param])
        grp2 = _pack_event_group([cond2], [act2])

        evts_raw = grp1 + grp2 + struct.pack("<h", 0)
        warn_list: list[dict] = []
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            events = mfa_reader.decode_evts_block(evts_raw, evob_map=evob, warn_list=warn_list)

        self.assertEqual(len(caught), 1)
        self.assertIn("999", str(caught[0].message))
        self.assertEqual(len(warn_list), 1)
        self.assertEqual(warn_list[0]["code"], 999)

        self.assertEqual(len(events), 2)
        self.assertEqual(events[0].actions[0].params[0].kind, "unknown")
        self.assertEqual(events[0].actions[0].params[0].value["raw_size"], 6)
        self.assertEqual(events[1].actions[0].object_name, "Master_Level")
        self.assertEqual(events[1].actions[0].params[0].value["constant_value"], 1234)

    def test_expression_decodes_double_global_value_and_alterable_value(self) -> None:
        evob = {
            10: mfa_reader.EventObject(
                handle=10,
                event_type=1,
                object_type=2,
                name="Player_MovementValues",
                type_name="Sprite",
                item_handle=10,
            )
        }
        # Double 0.0625
        tok_dbl = struct.pack("<hhHdf", -1, 23, 18, 0.0625, 0.0625)
        expr_dbl = mfa_reader.decode_expression_payload(
            struct.pack("<h", 0) + tok_dbl + struct.pack("<hh", 0, 0),
            evob_map=evob,
        )
        self.assertAlmostEqual(expr_dbl["constant_value"], 0.0625, places=6)

        # GlobalValue(index=5) + AltVal("Player_MovementValues", index=1)
        tok_gv = struct.pack("<hhHIHh", -1, 24, 14, 0, 5, -1)
        tok_plus = struct.pack("<hhH", 0, 2, 6)
        tok_av = struct.pack("<hhHHHh", 2, 16, 12, 10, 0, 1)
        expr_mix = mfa_reader.decode_expression_payload(
            struct.pack("<h", 0) + tok_gv + tok_plus + tok_av + struct.pack("<hh", 0, 0),
            evob_map=evob,
            global_values=[{"name": f"GV{i}", "value": 0} for i in range(10)],
        )
        self.assertIsNone(expr_mix["constant_value"])
        self.assertEqual(expr_mix["tokens"][0]["kind"], "global_value")
        self.assertEqual(expr_mix["tokens"][0]["index"], 5)
        self.assertEqual(expr_mix["tokens"][2]["kind"], "alterable_value")
        self.assertEqual(expr_mix["tokens"][2]["object_name"], "Player_MovementValues")
        self.assertEqual(expr_mix["tokens"][2]["index"], 1)


class TestRealMFAWater(unittest.TestCase):
    """Integration tests on the real .mfa and committed port/assets/water/water.json."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f".mfa not found at {MFA_PATH}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.water_json_bytes = WATER_JSON_PATH.read_bytes()
        cls.water_data = json.loads(cls.water_json_bytes.decode("utf-8"))
        cls.frames_by_idx = {f["frame_index"]: f for f in cls.water_data["frames"]}

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_all_54_frames_with_events_decode_without_exceptions_or_warnings(self) -> None:
        nonempty = 0
        total_warnings = 0
        for fi in range(len(self.mfa.frame_offsets)):
            with warnings.catch_warnings(record=True) as caught:
                warnings.simplefilter("always")
                fe = self.mfa.read_frame_events(fi)
            if fe.events:
                nonempty += 1
            total_warnings += len(fe.warnings) + len(caught)
        self.assertEqual(nonempty, 54)
        self.assertEqual(total_warnings, 0)

    def test_cli_eventos_subcommand_filters_by_object(self) -> None:
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            rc = mfa_reader.main(["eventos", str(MFA_PATH), "23", "--objeto", "General_Water"])
        self.assertEqual(rc, 0)
        out = buf.getvalue()
        self.assertIn("Hydro Haven Act 1", out)
        self.assertIn("General_Water_Horizon", out)
        self.assertIn("AltVal('Master_Level', 2:C)", out)

    def test_exact_water_frame_indices_literal(self) -> None:
        actual_water_indices = [
            f["frame_index"] for f in self.water_data["frames"] if f["has_water"]
        ]
        # Exact 13 playable acts with active widescreen water in Sonic XG Classic: Community's Cut
        self.assertEqual(
            actual_water_indices,
            [9, 10, 11, 12, 13, 14, 23, 24, 29, 30, 31, 32, 33],
        )

    def test_final_fall_act1_and_act2_has_water_literals(self) -> None:
        ff1 = self.frames_by_idx[9]
        ff2 = self.frames_by_idx[10]
        self.assertEqual(ff1["frame_name"], "Final Fall Act 1")
        self.assertIs(ff1["has_water"], True)
        self.assertEqual(ff1["initial_level_y"], 3138)
        self.assertEqual(ff2["frame_name"], "Final Fall Act 2")
        self.assertIs(ff2["has_water"], True)
        self.assertEqual(ff2["initial_level_y"], 1960)

    def test_initial_level_y_confirmed_literals(self) -> None:
        # Hand-written literals independently confirmed via `mfa_reader.py eventos --objeto Master_Level`
        # and visual alignment against the 1/8 previews in decompiled/water/.
        expected = {
            11: 1648,  # Peak Panic Act 1
            23: 1100,  # Hydro Haven Act 1
            24: 2000,  # Hydro Haven Act 2
            31: 2640,  # Sunken Star Act 1
            32: -20,   # Sunken Star Act 2 (full act underwater)
            33: -20,   # Furious Finale Act 1 (full act underwater)
        }
        for fi, expected_y in expected.items():
            with self.subTest(frame_index=fi):
                self.assertTrue(self.frames_by_idx[fi]["has_water"])
                self.assertEqual(self.frames_by_idx[fi]["initial_level_y"], expected_y)

    def test_water_json_contract_schema_key_order_types_and_nulls(self) -> None:
        self.assertEqual(
            list(self.water_data.keys()),
            ["schema_version", "source_mfa_sha256", "frames"],
        )
        self.assertEqual(self.water_data["schema_version"], 1)
        self.assertRegex(self.water_data["source_mfa_sha256"], r"^[0-9a-f]{64}$")

        expected_indices = list(range(9, 34)) + [34, 37] + list(range(44, 51))
        actual_indices = [f["frame_index"] for f in self.water_data["frames"]]
        self.assertEqual(actual_indices, expected_indices)

        expected_frame_keys = [
            "frame_index",
            "frame_name",
            "has_water",
            "initial_level_y",
            "surface_object",
            "level_source",
            "changes",
            "unparsed_events",
            "notes",
        ]
        valid_sources = {"instance_y", "event_set", "global_value"}
        valid_trigger_kinds = {"player_x_ge", "player_x_le", "player_y_ge", "player_y_le", "other"}

        for entry in self.water_data["frames"]:
            self.assertEqual(list(entry.keys()), expected_frame_keys)
            self.assertIsInstance(entry["frame_index"], int)
            self.assertIsInstance(entry["frame_name"], str)
            self.assertIsInstance(entry["has_water"], bool)
            self.assertIsInstance(entry["changes"], list)
            self.assertIsInstance(entry["unparsed_events"], list)
            self.assertIsInstance(entry["notes"], str)

            if not entry["has_water"]:
                self.assertIsNone(entry["initial_level_y"])
                self.assertIsNone(entry["surface_object"])
                self.assertIsNone(entry["level_source"])
                self.assertEqual(entry["changes"], [])
                self.assertEqual(entry["unparsed_events"], [])
            else:
                self.assertIsInstance(entry["initial_level_y"], int)
                self.assertIsInstance(entry["surface_object"], str)
                self.assertIn(entry["level_source"], valid_sources)
                for ch in entry["changes"]:
                    self.assertEqual(
                        list(ch.keys()),
                        ["trigger", "target_y", "speed_px_per_frame", "event_ref"],
                    )
                    trig = ch["trigger"]
                    self.assertEqual(list(trig.keys()), ["kind", "value", "detail"])
                    self.assertIn(trig["kind"], valid_trigger_kinds)
                    if trig["kind"] != "other":
                        self.assertIsInstance(trig["value"], (int, float))
                    self.assertIsInstance(trig["detail"], str)
                    self.assertIsInstance(ch["target_y"], int)
                    self.assertTrue(
                        ch["speed_px_per_frame"] is None
                        or isinstance(ch["speed_px_per_frame"], (int, float))
                    )
                    self.assertEqual(list(ch["event_ref"].keys()), ["group", "event"])
                    self.assertIsInstance(ch["event_ref"]["event"], int)
                    self.assertTrue(
                        ch["event_ref"]["group"] is None
                        or isinstance(ch["event_ref"]["group"], int)
                    )

    def test_regeneration_determinism_and_matches_committed_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            out_a = tmp / "water_a.json"
            out_b = tmp / "water_b.json"
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_a = export_water.main([str(MFA_PATH), str(out_a)])
                rc_b = export_water.main([str(MFA_PATH), str(out_b)])
            self.assertEqual(rc_a, 0)
            self.assertEqual(rc_b, 0)
            bytes_a = out_a.read_bytes()
            bytes_b = out_b.read_bytes()
            self.assertEqual(bytes_a, bytes_b)
            self.assertEqual(bytes_a, self.water_json_bytes)


if __name__ == "__main__":
    unittest.main()
