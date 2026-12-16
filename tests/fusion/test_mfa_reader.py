"""Unit and integration tests for tools/fusion/mfa_reader.py.

Run from the worktree root:
    python -I -m unittest discover -s tests\\fusion -t . -p "test_*.py"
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
import zlib
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import mfa_reader  # noqa: E402

DUMP_DIR = Path(
    r"C:\ProyectosNE\SXGPC\decompiled\_nebula\Dumps\Sonic XG Classic Community's Cut"
)
MFA_PATH = DUMP_DIR / "SonicXGClassic-compressed 16by9ONLY.mfa"
IMAGES_DIR = DUMP_DIR / "Images"
LATEST_LOG_PATH = Path(r"C:\ProyectosNE\SXGPC\decompiled\_nebula\Logs\latest.log")

FIXED_TEST_HANDLES = [
    0,      # First handle in ImageBank
    10,     # Odd width (77x28)
    11,     # Odd width (11x11)
    84,     # Final Fall LayerChange_To0
    87,     # Final Fall LayerChange_To1
    89,     # Final Fall LayerChange_Switch
    120,    # Final Fall Quick Backdrop motif
    125,    # Final Fall Act 2 solid Quick Backdrop motif
    578,    # Odd width with explicit alpha plane (flags=0x18)
    839,    # Final Fall Backdrop (Encased pillar 2)
    1187,   # Final Fall Backdrop 83 (non-zero hotspot in bank)
    1450,   # Explicit alpha plane (flags=0x18)
    1675,   # Final Fall Hazard_Spikes_Up 3 (odd width 31x30)
    2121,   # Final Fall Act 2 Backdrop 75
    2253,   # Final Fall Active 75 (Loop Layer 1 / Plane B)
    2285,   # Final Fall Active 72 (Loop Layer 0 / Plane A)
    2552,   # Final Fall Backdrop 69
    6874,   # Final Fall Quick Backdrop
    8239,   # Final Fall PlatformFall
    15505,  # Last handle in ImageBank
]


def _pack_auto_unicode(text: str) -> bytes:
    raw = text.encode("utf-16le")
    return struct.pack("<I", 0x80000000 | len(text)) + raw


def _pack_auto_ascii(text: str) -> bytes:
    raw = text.encode("cp1252")
    return struct.pack("<I", len(raw)) + raw


class TestSyntheticBinaryPrimitives(unittest.TestCase):
    """Tests on synthetic in-memory binary streams (no .mfa required)."""

    def test_integer_and_color_readers(self) -> None:
        buf = (
            struct.pack("<B", 0xAB)
            + struct.pack("<h", -1234)
            + struct.pack("<H", 54321)
            + struct.pack("<i", -987654)
            + struct.pack("<I", 0xDEADBEEF)
            + struct.pack("<f", 1.5)
            + struct.pack("<BBBB", 10, 20, 30, 255)
        )
        r = mfa_reader.BinaryStreamReader(io.BytesIO(buf))
        self.assertEqual(r.size(), len(buf))
        self.assertEqual(r.read_u8(), 0xAB)
        self.assertEqual(r.read_i16(), -1234)
        self.assertEqual(r.read_u16(), 54321)
        self.assertEqual(r.peek_i32(), -987654)
        self.assertEqual(r.read_i32(), -987654)
        self.assertEqual(r.read_u32(), 0xDEADBEEF)
        self.assertAlmostEqual(r.read_f32(), 1.5, places=5)
        self.assertEqual(r.read_color(), [10, 20, 30, 255])
        self.assertEqual(r.remaining(), 0)
        with self.assertRaises(EOFError):
            r.read_u8()

    def test_auto_string_readers(self) -> None:
        buf = (
            _pack_auto_unicode("Sonic XG+")
            + _pack_auto_unicode("")
            + _pack_auto_ascii("Classic")
        )
        r = mfa_reader.BinaryStreamReader(io.BytesIO(buf), unicode_default=True)
        self.assertEqual(r.read_auto_string(), "Sonic XG+")
        self.assertEqual(r.read_auto_string(), "")
        self.assertEqual(r.read_auto_string(), "Classic")
        self.assertEqual(r.remaining(), 0)

    def test_chunk_loop_skips_unknown_chunk_with_warning(self) -> None:
        # Chunk 0x3C (known, 4 bytes), Chunk 0xEE (unknown, 3 bytes), Terminator 0x00
        buf = (
            struct.pack("<Bi", 0x3C, 4) + b"\x01\x02\x03\x04"
            + struct.pack("<Bi", 0xEE, 3) + b"XYZ"
            + struct.pack("<B", 0x00)
        )
        r = mfa_reader.BinaryStreamReader(io.BytesIO(buf))
        warn_list: list[dict] = []
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            chunks = mfa_reader._read_chunk_loop(
                r, mfa_reader.KNOWN_MFA_APP_CHUNKS, "SyntheticApp", warn_list
            )
        self.assertEqual(chunks[0x3C], b"\x01\x02\x03\x04")
        self.assertEqual(chunks[0xEE], b"XYZ")
        self.assertEqual(len(warn_list), 1)
        self.assertEqual(warn_list[0]["id"], "0xEE")
        self.assertEqual(warn_list[0]["offset"], 9)
        self.assertTrue(any("0xEE" in str(w.message) and "0x9" in str(w.message) for w in caught))

    def test_decode_image_payload_colorkey_and_alpha(self) -> None:
        # 1) 3x2 odd-width BGR with color-key transparency (black = transparent), zlib compressed
        # Row 0: (R=255,G=0,B=0), (R=0,G=0,B=0 -> trans), (R=0,G=255,B=0)
        # Row 1: (R=0,G=0,B=255), (R=10,G=20,B=30), (R=0,G=0,B=0 -> trans)
        bgr_raw = bytes(
            [
                0, 0, 255,  0, 0, 0,  0, 255, 0,
                255, 0, 0,  30, 20, 10,  0, 0, 0,
            ]
        )
        payload = struct.pack("<I", len(bgr_raw)) + zlib.compress(bgr_raw)
        entry = mfa_reader.ImageEntry(
            handle=7,
            checksum=0,
            references=1,
            width=3,
            height=2,
            graphic_mode=4,
            flags=mfa_reader.IMG_FLAG_LZX,
            hotspot_x=1,
            hotspot_y=1,
            action_x=0,
            action_y=0,
            transparent_color=[0, 0, 0, 0],
            payload_offset=0,
            payload_size=len(payload),
        )
        img = mfa_reader.decode_image_payload(entry, payload)
        self.assertEqual(img.size, (3, 2))
        self.assertEqual(img.getpixel((0, 0)), (255, 0, 0, 255))
        self.assertEqual(img.getpixel((1, 0)), (0, 0, 0, 0))
        self.assertEqual(img.getpixel((2, 0)), (0, 255, 0, 255))
        self.assertEqual(img.getpixel((0, 1)), (0, 0, 255, 255))
        self.assertEqual(img.getpixel((1, 1)), (10, 20, 30, 255))
        self.assertEqual(img.getpixel((2, 1)), (0, 0, 0, 0))

        # 2) Same 3x2 with explicit alpha plane (4-byte row padding: 3 pixels + 1 pad byte per row)
        alpha_raw = bytes([255, 128, 0, 0,  64, 192, 255, 0])
        raw_with_alpha = bgr_raw + alpha_raw
        payload_a = struct.pack("<I", len(raw_with_alpha)) + zlib.compress(raw_with_alpha)
        entry_a = mfa_reader.ImageEntry(
            handle=8,
            checksum=0,
            references=1,
            width=3,
            height=2,
            graphic_mode=4,
            flags=mfa_reader.IMG_FLAG_LZX | mfa_reader.IMG_FLAG_ALPHA,
            hotspot_x=0,
            hotspot_y=0,
            action_x=0,
            action_y=0,
            transparent_color=[0, 0, 0, 0],
            payload_offset=0,
            payload_size=len(payload_a),
        )
        img_a = mfa_reader.decode_image_payload(entry_a, payload_a)
        self.assertEqual(img_a.getpixel((0, 0)), (255, 0, 0, 255))
        self.assertEqual(img_a.getpixel((1, 0)), (0, 0, 0, 128))
        self.assertEqual(img_a.getpixel((2, 0)), (0, 255, 0, 0))
        self.assertEqual(img_a.getpixel((0, 1)), (0, 0, 255, 64))
        self.assertEqual(img_a.getpixel((1, 1)), (10, 20, 30, 192))
        self.assertEqual(img_a.getpixel((2, 1)), (0, 0, 0, 255))


class TestRealMFA(unittest.TestCase):
    """Integration tests on the extracted NebulaFD .mfa and DUMP/Images."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists() or not IMAGES_DIR.exists():
            raise unittest.SkipTest(f"DUMP not found at {DUMP_DIR}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_app_header_matches_game(self) -> None:
        h = self.mfa.header
        self.assertEqual(h["name"], "Sonic XG Classic: Community's Cut")
        self.assertEqual(h["window_width"], 427)
        self.assertEqual(h["window_height"], 224)
        self.assertEqual(h["framerate"], 60)
        self.assertEqual(h["frame_count"], 56)
        self.assertEqual(len(h["extensions"]), 15)

    def test_frames_match_latest_log_one_to_one(self) -> None:
        if not LATEST_LOG_PATH.exists():
            self.skipTest(f"latest.log not found at {LATEST_LOG_PATH}")
        log_text = LATEST_LOG_PATH.read_text(encoding="utf-8", errors="replace")
        log_frames = [
            (int(m.group(1)), m.group(2))
            for m in re.finditer(r"Frame \[(\d+)\] '(.*)' found\.", log_text)
        ]
        mfa_frames = [(f["handle"], f["name"]) for f in self.mfa.get_frame_summaries()]
        self.assertEqual(len(mfa_frames), len(log_frames))
        self.assertEqual(mfa_frames, log_frames)

    def test_final_fall_no_orphan_handles_and_no_missing_images(self) -> None:
        summaries = self.mfa.get_frame_summaries()
        ff_indices = [
            s["index"]
            for s in summaries
            if s["name"] in ("Final Fall Act 1", "Final Fall Act 2")
        ]
        self.assertEqual(ff_indices, [9, 10])

        for fi in ff_indices:
            layout = self.mfa.build_frame_layout(fi)
            objects = layout["objects"]
            instances = layout["instances"]
            self.assertGreater(len(objects), 0)
            self.assertGreater(len(instances), 0)
            for inst in instances:
                self.assertIn(
                    str(inst["handle"]),
                    objects,
                    f"Orphan instance handle {inst['handle']} in frame {fi}",
                )
            for obj_handle, obj in objects.items():
                for img_handle in obj["images"]:
                    png_path = IMAGES_DIR / f"{img_handle}.png"
                    self.assertTrue(
                        png_path.exists(),
                        f"Missing DUMP/Images/{img_handle}.png referenced by object {obj_handle} in frame {fi}",
                    )

    def test_twenty_fixed_handles_decode_identical_to_dump_images(self) -> None:
        self.assertEqual(len(FIXED_TEST_HANDLES), 20)
        for handle in FIXED_TEST_HANDLES:
            with self.subTest(handle=handle):
                decoded = self.mfa.decode_image(handle).convert("RGBA")
                ref_path = IMAGES_DIR / f"{handle}.png"
                self.assertTrue(ref_path.exists(), f"Missing {ref_path}")
                with Image.open(ref_path) as ref_im:
                    ref = ref_im.convert("RGBA")
                    self.assertEqual(decoded.size, ref.size)
                    self.assertEqual(decoded.tobytes(), ref.tobytes())

    def test_final_fall_layout_json_determinism_and_cli_export(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            for fi in (9, 10):
                out_a = tmp / f"frame_{fi}_a.json"
                out_b = tmp / f"frame_{fi}_b.json"
                rc_a = mfa_reader.main(["frame", str(MFA_PATH), str(fi), "--out", str(out_a)])
                rc_b = mfa_reader.main(["frame", str(MFA_PATH), str(fi), "--out", str(out_b)])
                self.assertEqual(rc_a, 0)
                self.assertEqual(rc_b, 0)
                bytes_a = out_a.read_bytes()
                bytes_b = out_b.read_bytes()
                self.assertEqual(bytes_a, bytes_b)
                parsed = json.loads(bytes_a.decode("utf-8"))
                self.assertEqual(parsed["source"]["frame_index"], fi)

            # Test CLI `imagen` subcommand writes valid PNG inside temp dir
            out_png = tmp / "handle_2285.png"
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_img = mfa_reader.main(["imagen", str(MFA_PATH), "2285", str(out_png)])
            self.assertEqual(rc_img, 0)
            self.assertIn("Exported handle=2285", buf.getvalue())
            self.assertTrue(out_png.exists())
            with Image.open(out_png) as exported, Image.open(IMAGES_DIR / "2285.png") as ref:
                self.assertEqual(exported.convert("RGBA").tobytes(), ref.convert("RGBA").tobytes())

    def test_final_fall_negated_conditions_other_flags(self) -> None:
        neg_flag = 0x01
        fe9 = self.mfa.read_frame_events(9)
        fe10 = self.mfa.read_frame_events(10)

        neg_f9 = [
            (ev.index, c)
            for ev in fe9.events
            for c in ev.conditions
            if c.other_flags & neg_flag
        ]
        neg_f10 = [
            (ev.index, c)
            for ev in fe10.events
            for c in ev.conditions
            if c.other_flags & neg_flag
        ]
        self.assertEqual(len(neg_f9), 72)
        self.assertEqual(len(neg_f10), 80)

        by_idx_f9 = {ev.index: ev for ev in fe9.events}
        ev_595 = by_idx_f9[595]
        ev_596 = by_idx_f9[596]
        self.assertTrue(
            any(c.object_name == "Player_SensorLeftBig" and (c.other_flags & neg_flag) for c in ev_595.conditions),
            "Expected negated Player_SensorLeftBig condition in F9 #595",
        )
        self.assertTrue(
            any(c.object_name == "Player_SensorRightBig" and (c.other_flags & neg_flag) for c in ev_596.conditions),
            "Expected negated Player_SensorRightBig condition in F9 #596",
        )

        # Known non-negated condition from docs/eventos/final-fall-a16.txt (F9 Event #2212)
        ev_2212 = by_idx_f9[2212]
        self.assertEqual(len(ev_2212.conditions), 1)
        c_2212 = ev_2212.conditions[0]
        self.assertEqual(c_2212.object_name, "Player")
        self.assertEqual(c_2212.code, -4)
        self.assertEqual(c_2212.other_flags & neg_flag, 0)

    def test_object_transitions_preserved(self) -> None:
        frame9 = self.mfa.read_frame(9)

        boss_destroy = frame9.objects[900]
        self.assertEqual(boss_destroy.name, "Boss Destroy")
        self.assertIsNotNone(boss_destroy.fade_in)
        self.assertIsNotNone(boss_destroy.fade_out)
        self.assertEqual(boss_destroy.fade_in["duration"], 250)
        self.assertEqual(boss_destroy.fade_out["duration"], 1000)
        layout_bd = boss_destroy.to_layout_dict()
        self.assertNotIn("fade_in", layout_bd)
        self.assertNotIn("fade_out", layout_bd)

        boss_platform = frame9.objects[977]
        self.assertEqual(boss_platform.name, "bossplatform")
        self.assertIsNone(boss_platform.fade_in)
        self.assertIsNone(boss_platform.fade_out)
        layout_bp = boss_platform.to_layout_dict()
        self.assertNotIn("fade_in", layout_bp)
        self.assertNotIn("fade_out", layout_bp)


if __name__ == "__main__":
    unittest.main()
