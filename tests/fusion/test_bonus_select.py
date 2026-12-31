"""Tests for tools/fusion/export_bonus_select.py.

Run from the worktree root:
    python -I -B -m unittest tests/fusion/test_bonus_select.py -v
"""

from __future__ import annotations

import json
import struct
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

import export_bonus_select  # noqa: E402
import export_special_stages  # noqa: E402
import mfa_reader  # noqa: E402

VISIBLE = 0x08
DEFAULT_SELECT_DIR = REPO_ROOT / "port" / "assets" / "bonus_stages" / "select"


def _parallaxer_raw(width: int, height: int, handles: list[int]) -> bytes:
    header = struct.pack("<IHHIIIIIII", 0, width, height, 0, 350, len(handles), 0, 1, 1, 0)
    header += b"\x00" * (40 - len(header))
    return header + struct.pack(f"<{len(handles)}H", *handles) + b"\x00\x00\x00\x00"


def _active(handle: int, name: str, frames_by_anim: dict[int, list[int]], flags: int = VISIBLE) -> mfa_reader.ObjectItem:
    animations = {
        aid: {
            "name": "",
            "directions": [
                {"direction": 0, "min_speed": 20, "max_speed": 20, "repeat": 0, "repeat_frame": 0, "frames": frames}
            ],
        }
        for aid, frames in frames_by_anim.items()
    }
    all_imgs = [h for frames in frames_by_anim.values() for h in frames]
    return mfa_reader.ObjectItem(
        handle=handle,
        name=name,
        type_id=2,
        type_name="Active",
        images=all_imgs,
        animations=animations,
        new_object_flags=flags,
        extra={},
    )


def _parallaxer(handle: int, name: str, w: int, h: int, imgs: list[int]) -> mfa_reader.ObjectItem:
    return mfa_reader.ObjectItem(
        handle=handle,
        name=name,
        type_id=37,
        type_name="Extension:Parallaxer",
        images=[],
        animations=None,
        new_object_flags=VISIBLE,
        extra={"extension_name": "Parallaxer", "extension_data_raw": _parallaxer_raw(w, h, imgs)},
    )


def _counter(handle: int, name: str, imgs: list[int]) -> mfa_reader.ObjectItem:
    return mfa_reader.ObjectItem(
        handle=handle,
        name=name,
        type_id=7,
        type_name="Counter",
        images=imgs,
        animations=None,
        new_object_flags=VISIBLE,
        extra={},
    )


def _speed_event(speeds: list[tuple[str, str, float]]) -> mfa_reader.EventEntry:
    actions = [
        mfa_reader.EventClause(
            is_condition=False,
            object_type=37,
            code=80,
            object_info=0,
            object_info_list=0,
            object_name=name,
            flags=0,
            other_flags=0,
            def_type=0,
            identifier=None,
            params=[
                mfa_reader.EventParameter(
                    code=22,
                    kind="expression",
                    value={
                        "tokens": [
                            {"kind": "obj_expr", "object_name": name, "code": 80},
                            {"kind": "op", "op": op},
                            {"kind": "double", "value": val},
                        ]
                    },
                )
            ],
        )
        for name, op, val in speeds
    ]
    return mfa_reader.EventEntry(
        index=5, flags=0, group_id=0, group_name="", conditions=[], actions=actions
    )


def _cursor_event(slot: int, parent_handle: int, ox: int, oy: int) -> mfa_reader.EventEntry:
    cond = mfa_reader.EventClause(
        is_condition=True,
        object_type=2,
        code=-27,
        object_info=0,
        object_info_list=0,
        object_name="Active",
        flags=0,
        other_flags=0,
        def_type=0,
        identifier=None,
        params=[
            mfa_reader.EventParameter(code=50, kind="alterable_value", value={"index": 0}),
            mfa_reader.EventParameter(code=23, kind="comparison", value={"comparison_op": "==", "constant_value": slot}),
        ],
    )
    act = mfa_reader.EventClause(
        is_condition=False,
        object_type=2,
        code=1,
        object_info=0,
        object_info_list=0,
        object_name="Active",
        flags=0,
        other_flags=0,
        def_type=0,
        identifier=None,
        params=[
            mfa_reader.EventParameter(
                code=16,
                kind="position",
                value={"object_info_parent": parent_handle, "x": ox, "y": oy},
            )
        ],
    )
    return mfa_reader.EventEntry(
        index=26 + slot, flags=0, group_id=2, group_name="Group 2", conditions=[cond], actions=[act]
    )


class _FakeSelectMFA:
    def __init__(self) -> None:
        self.objs: dict[int, mfa_reader.ObjectItem] = {}
        self.insts: list[mfa_reader.InstanceInfo] = []
        self.events: list[mfa_reader.EventEntry] = []

        self.objs[10] = _parallaxer(10, "Parallaxer", 512, 240, [100, 101])
        self.objs[11] = _parallaxer(11, "Parallaxer 2", 320, 240, [102])
        self.insts.append(mfa_reader.InstanceInfo(x=0, y=0, handle=10, layer=0))
        self.insts.append(mfa_reader.InstanceInfo(x=0, y=0, handle=11, layer=0))

        slot_events: list[mfa_reader.EventEntry] = []
        for i, (name, _) in enumerate(export_bonus_select.EMERALD_SLOTS):
            h = 20 + i
            self.objs[h] = _active(h, name, {0: [200 + i]})
            self.insts.append(mfa_reader.InstanceInfo(x=72 + i * 30, y=74, handle=h, layer=1))
            slot_events.append(_cursor_event(i, h, 0, 20))

        self.objs[30] = _active(30, "Active", {0: [300]})
        self.objs[31] = _active(31, "Emerald", {i: [400 + i] for i in range(7)})
        self.objs[32] = _active(32, "Active 9", {0: [500], 1: [501], 2: [502]})
        self.objs[33] = _counter(33, "bestlink", [600])
        self.objs[34] = _active(34, "Active 4", {0: [700]})  # destroyed at start
        self.objs[35] = _active(35, "Active 136", {0: [800]}, flags=0)  # hidden at start
        self.insts.extend([
            mfa_reader.InstanceInfo(x=71, y=95, handle=30, layer=1),
            mfa_reader.InstanceInfo(x=87, y=154, handle=31, layer=1),
            mfa_reader.InstanceInfo(x=48, y=37, handle=32, layer=1),
            mfa_reader.InstanceInfo(x=303, y=154, handle=33, layer=1),
            mfa_reader.InstanceInfo(x=0, y=0, handle=34, layer=2),
            mfa_reader.InstanceInfo(x=165, y=33, handle=35, layer=1),
        ])
        self.events = [_speed_event([("Parallaxer", "+", 1.0), ("Parallaxer 2", "-", 0.5)])] + slot_events

    def read_frame(self, index: int) -> mfa_reader.FrameData:
        self.last_frame = index
        return mfa_reader.FrameData(
            index=index,
            handle=index,
            name="Bonus Stage Controller",
            width=427,
            height=224,
            background_color=[255, 255, 255],
            flags=0,
            layers=[mfa_reader.LayerInfo(index=i, name=f"Layer {i + 1}", flags=1, scroll_x=1.0, scroll_y=1.0) for i in range(3)],
            objects=self.objs,
            instances=self.insts,
        )

    def read_frame_events(self, index: int) -> SimpleNamespace:
        return SimpleNamespace(events=self.events)

    def get_image_info(self, handle: int) -> SimpleNamespace:
        return SimpleNamespace(width=4, height=4, hotspot_x=2, hotspot_y=1, action_x=0, action_y=0)

    def decode_image(self, handle: int) -> Image.Image:
        return Image.new("RGBA", (4, 4), (handle % 256, (handle // 256) % 256, 0, 255))


class TestBonusSelectExporter(unittest.TestCase):
    def test_synthetic_export_determinism_and_filtering(self) -> None:
        with tempfile.TemporaryDirectory() as tmp1, tempfile.TemporaryDirectory() as tmp2:
            root1 = Path(tmp1).resolve()
            root2 = Path(tmp2).resolve()
            out1 = root1 / "port" / "assets" / "bonus_stages" / "select"
            out2 = root2 / "port" / "assets" / "bonus_stages" / "select"
            # Pre-seed an existing image to verify reuse.
            existing_dir = root1 / "port" / "assets" / "other"
            existing_dir.mkdir(parents=True)
            _FakeSelectMFA().decode_image(200).save(existing_dir / "green.png")
            existing_dir2 = root2 / "port" / "assets" / "other"
            existing_dir2.mkdir(parents=True)
            _FakeSelectMFA().decode_image(200).save(existing_dir2 / "green.png")

            with mock.patch.object(export_special_stages, "REPO_ROOT", root1):
                export_bonus_select.export_from_reader(_FakeSelectMFA(), "sha", out1)
            with mock.patch.object(export_special_stages, "REPO_ROOT", root2):
                export_bonus_select.export_from_reader(_FakeSelectMFA(), "sha", out2)

            b1 = (out1 / "select.json").read_bytes()
            b2 = (out2 / "select.json").read_bytes()
            self.assertEqual(b1, b2)

            doc = json.loads(b1.decode("utf-8"))
            self.assertEqual(len(doc["cursor_slots"]), 7)
            self.assertEqual((doc["cursor_slots"][0]["x"], doc["cursor_slots"][0]["y"]), (72, 94))
            self.assertEqual([b["speed_x"] for b in doc["backgrounds"]], [1.0, -0.5])
            names = {o["object"] for o in doc["objects"]}
            self.assertNotIn("Active 4", names)
            self.assertNotIn("Active 136", names)
            self.assertTrue(doc["images"]["200"]["reused"])
            self.assertEqual(doc["images"]["200"]["path"], "port/assets/other/green.png")

    def test_exported_assets_present_and_complete(self) -> None:
        select_path = DEFAULT_SELECT_DIR / "select.json"
        if not select_path.is_file():
            self.skipTest("port/assets/bonus_stages/select/select.json not generated yet")
        doc = json.loads(select_path.read_text(encoding="utf-8"))
        self.assertEqual(doc["schema_version"], 1)
        self.assertEqual(doc["frame"]["index"], 5)

        # Seven emerald slot objects exist.
        slot_objs = {o["object"] for o in doc["objects"] if o["kind"] == "emerald_slot"}
        expected_slots = {name for name, _ in export_bonus_select.EMERALD_SLOTS}
        self.assertEqual(slot_objs, expected_slots)

        # All five Parallaxer backgrounds exist with non-zero speeds.
        bg_names = {b["object"] for b in doc["backgrounds"]}
        self.assertEqual(
            bg_names,
            {"Parallaxer", "Parallaxer 2", "Parallaxer 3", "Parallaxer 4", "Parallaxer 5"},
        )
        for bg in doc["backgrounds"]:
            self.assertNotEqual(bg["speed_x"], 0.0)

        # Seven cursor slot positions extracted.
        self.assertEqual([c["slot"] for c in doc["cursor_slots"]], list(range(7)))
        self.assertEqual([c["phase"] for c in doc["cursor_slots"]], list(range(1, 8)))

        # Always-destroyed / off-screen objects excluded.
        obj_names = {o["object"] for o in doc["objects"]}
        self.assertNotIn("Active 4", obj_names)
        self.assertNotIn("bonusstages", obj_names)

        # Every referenced image path exists on disk.
        self.assertGreater(len(doc["images"]), 0)
        for handle, meta in doc["images"].items():
            full = REPO_ROOT / meta["path"]
            self.assertTrue(full.is_file(), f"Missing image {handle}: {meta['path']}")


if __name__ == "__main__":
    unittest.main()
