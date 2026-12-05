"""Unit and integration tests for tools/fusion/export_animations.py and animations.json.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_*.py" -v
"""

from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_animations  # noqa: E402
import mfa_reader  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

ANIMATIONS_JSON = REPO_ROOT / "port" / "assets" / "final_fall" / "animations.json"
IMAGES_DIR = REPO_ROOT / "port" / "assets" / "final_fall" / "images"
IMAGES_MANIFEST = IMAGES_DIR / "manifest.json"
EXPECTED_MFA_SHA256 = "2e10d2734a307a23cd886255f975af43e08f791ba6004cd74f7e8a23da66269c"


def _read_raw_active_animations_second_way(
    mfa_path: Path, frame_start: int, frame_end: int, obj_handle: int, obj_name: str
) -> dict[int, dict[str, object]]:
    """Independent raw-byte scanner for an Active object's animations inside a frame range.

    Does NOT call export_animations or MFAReader._read_active_animations. Locates the
    Active object header signature `<iiI` (type=2, handle=obj_handle, unicode_len|0x80000000)
    followed by UTF-16LE obj_name inside the raw frame bytes, walks the MFA object chunks,
    common loader header, and animation table directly with struct.unpack_from.
    """
    raw_name = obj_name.encode("utf-16le")
    sig = struct.pack("<iiI", 2, obj_handle, 0x80000000 | len(obj_name)) + raw_name

    with mfa_path.open("rb") as fp:
        fp.seek(frame_start)
        buf = fp.read(frame_end - frame_start)

    hit = buf.find(sig)
    if hit < 0:
        raise AssertionError(f"Raw signature for {obj_name!r} (handle={obj_handle}) not found in frame slice")
    # Confirm unique match inside the frame
    if buf.find(sig, hit + 1) >= 0:
        raise AssertionError(f"Ambiguous raw signature for {obj_name!r} (handle={obj_handle})")

    pos = hit + len(sig)

    def read_auto_str() -> str:
        nonlocal pos
        raw_len = struct.unpack_from("<I", buf, pos)[0]
        pos += 4
        is_u = bool(raw_len & 0x80000000)
        n = raw_len & 0x7FFFFFFF
        if n == 0:
            return ""
        if is_u:
            s = buf[pos : pos + n * 2].decode("utf-16le")
            pos += n * 2
            return s
        s = buf[pos : pos + n].decode("cp1252")
        pos += n
        return s

    def skip_transition() -> None:
        nonlocal pos
        read_auto_str()  # filename
        read_auto_str()  # module_name
        pos += 4 + 4 + 4 + 4 + 4  # module, trans_id, duration, use_color, color
        plen = struct.unpack_from("<i", buf, pos)[0]
        pos += 4 + plen

    # Skip transparent, ink_effect, ink_effect_param, antialiasing, oi_flags, icon_type, icon_handle (7 * 4 B)
    pos += 28

    # Object chunks until cid == 0
    while True:
        cid = buf[pos]
        pos += 1
        if cid == 0:
            break
        csz = struct.unpack_from("<i", buf, pos)[0]
        pos += 4 + csz

    # Common loader header: obj_flags(4) + new_obj_flags(4) + bg_color(4) + 8*i16 qualifiers(16) + end_qual(2) = 30 B
    pos += 30
    alt_val_cnt = struct.unpack_from("<i", buf, pos)[0]
    pos += 4
    for _ in range(alt_val_cnt):
        read_auto_str()
        pos += 8  # type + value
    alt_str_cnt = struct.unpack_from("<i", buf, pos)[0]
    pos += 4
    for _ in range(alt_str_cnt):
        read_auto_str()
        pos += 4  # type
        read_auto_str()
    mov_cnt = struct.unpack_from("<i", buf, pos)[0]
    pos += 4
    for _ in range(mov_cnt):
        read_auto_str()  # name
        read_auto_str()  # ext
        _mid, msz = struct.unpack_from("<ii", buf, pos)
        pos += 8 + msz
    beh_cnt = struct.unpack_from("<i", buf, pos)[0]
    pos += 4
    for _ in range(beh_cnt):
        read_auto_str()
        bsz = struct.unpack_from("<i", buf, pos)[0]
        pos += 4 + bsz
    for _ in range(2):  # fade in / fade out transitions
        has_t = buf[pos]
        pos += 1
        if has_t == 1:
            skip_transition()

    # Active animations block
    has_anims = buf[pos]
    pos += 1
    if has_anims == 0:
        return {}
    anim_cnt = struct.unpack_from("<I", buf, pos)[0]
    pos += 4
    parsed: dict[int, dict[str, object]] = {}
    for ai in range(anim_cnt):
        aname = read_auto_str()
        dir_cnt = struct.unpack_from("<i", buf, pos)[0]
        pos += 4
        dirs = []
        for _ in range(dir_cnt):
            d_idx, mn, mx, rep, rep_f, fcnt = struct.unpack_from("<iiiiii", buf, pos)
            pos += 24
            frames = list(struct.unpack_from(f"<{fcnt}I", buf, pos)) if fcnt else []
            pos += fcnt * 4
            dirs.append(
                {
                    "direction": d_idx,
                    "min_speed": mn,
                    "max_speed": mx,
                    "repeat": rep,
                    "repeat_frame": rep_f,
                    "frames": frames,
                }
            )
        if dirs or aname:
            parsed[ai] = {"name": aname, "directions": dirs}
    return parsed


class TestSyntheticAnimations(unittest.TestCase):
    def test_synthetic_two_animations_two_directions_exact_json(self) -> None:
        """A hand-written Active object with 2 animations and 2 directions gives the expected JSON."""
        obj = mfa_reader.ObjectItem(
            handle=42,
            name="SyntheticHero",
            type_id=2,
            type_name="Active",
            images=[101, 102, 103, 201, 202, 203],
            animations={
                # Intentionally unsorted animation indices and direction numbers
                5: {
                    "name": "Run",
                    "directions": [
                        {
                            "direction": 16,
                            "min_speed": 20,
                            "max_speed": 40,
                            "repeat": 0,
                            "repeat_frame": 1,
                            "frames": [203, 202],
                        },
                        {
                            "direction": 0,
                            "min_speed": 20,
                            "max_speed": 40,
                            "repeat": 0,
                            "repeat_frame": 1,
                            "frames": [201, 202],
                        },
                    ],
                },
                0: {
                    "name": "",
                    "directions": [
                        {
                            "direction": 16,
                            "min_speed": 10,
                            "max_speed": 10,
                            "repeat": 1,
                            "repeat_frame": 0,
                            "frames": [103],
                        },
                        {
                            "direction": 0,
                            "min_speed": 10,
                            "max_speed": 10,
                            "repeat": 0,
                            "repeat_frame": 0,
                            "frames": [101, 102],
                        },
                    ],
                },
            },
        )
        # Non-Active object (Backdrop) must be ignored
        bkd = mfa_reader.ObjectItem(
            handle=7,
            name="WallTile",
            type_id=1,
            type_name="Backdrop",
            images=[999],
        )

        manifest = export_animations.build_animations_manifest(
            frames_objects=[
                (10, "Synthetic Act 2", {42: obj, 7: bkd}),
                (9, "Synthetic Act 1", {42: obj}),
            ],
            source_mfa_sha256="deadbeef",
            image_manifest_handles={101, 102, 103, 201, 202, 203},
            image_png_handles={101, 102, 103, 201, 202, 203},
        )

        expected = {
            "schema_version": 1,
            "source_mfa_sha256": "deadbeef",
            "source_frames": [
                {"index": 9, "name": "Synthetic Act 1"},
                {"index": 10, "name": "Synthetic Act 2"},
            ],
            "summary": {
                "object_count": 1,
                "animation_count": 2,
                "direction_count": 4,
                "unique_image_handles": 6,
                "missing_image_handles": [],
            },
            "objects": [
                {
                    "object_handle": 42,
                    "object_name": "SyntheticHero",
                    "frames": [9, 10],
                    "animations": [
                        {
                            "index": 0,
                            "name": "",
                            "directions": [
                                {
                                    "direction": 0,
                                    "min_speed": 10,
                                    "max_speed": 10,
                                    "repeat": 0,
                                    "repeat_frame": 0,
                                    "frames": [101, 102],
                                },
                                {
                                    "direction": 16,
                                    "min_speed": 10,
                                    "max_speed": 10,
                                    "repeat": 1,
                                    "repeat_frame": 0,
                                    "frames": [103],
                                },
                            ],
                        },
                        {
                            "index": 5,
                            "name": "Run",
                            "directions": [
                                {
                                    "direction": 0,
                                    "min_speed": 20,
                                    "max_speed": 40,
                                    "repeat": 0,
                                    "repeat_frame": 1,
                                    "frames": [201, 202],
                                },
                                {
                                    "direction": 16,
                                    "min_speed": 20,
                                    "max_speed": 40,
                                    "repeat": 0,
                                    "repeat_frame": 1,
                                    "frames": [203, 202],
                                },
                            ],
                        },
                    ],
                }
            ],
            "notes": [
                "Verificación de imágenes: 6/6 handles únicos existen en port/assets/final_fall/images/ (PNG y manifest.json); 0 faltantes."
            ],
        }
        self.assertEqual(manifest, expected)

    def test_synthetic_same_name_different_animations_separated_and_noted(self) -> None:
        a1 = mfa_reader.ObjectItem(
            handle=100,
            name="SharedName",
            type_id=2,
            type_name="Active",
            animations={0: {"name": "", "directions": [{"direction": 0, "min_speed": 10, "max_speed": 10, "repeat": 0, "repeat_frame": 0, "frames": [1]}]}},
        )
        a2 = mfa_reader.ObjectItem(
            handle=200,
            name="SharedName",
            type_id=2,
            type_name="Active",
            animations={0: {"name": "", "directions": [{"direction": 0, "min_speed": 30, "max_speed": 30, "repeat": 1, "repeat_frame": 0, "frames": [2, 3]}]}},
        )
        manifest = export_animations.build_animations_manifest(
            frames_objects=[(9, "Act 1", {100: a1}), (10, "Act 2", {200: a2})],
            source_mfa_sha256="cafe",
            image_manifest_handles={1, 2},
            image_png_handles={1, 2},
        )
        self.assertEqual([o["object_handle"] for o in manifest["objects"]], [100, 200])
        self.assertEqual(manifest["summary"]["missing_image_handles"], [3])
        notes_joined = "\n".join(manifest["notes"])
        self.assertIn("SharedName [h=100(F9), h=200(F10)]", notes_joined)
        self.assertIn("[3]", notes_joined)


class TestRealFinalFallAnimations(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.data = json.loads(ANIMATIONS_JSON.read_text(encoding="utf-8"))
        cls.images_manifest = json.loads(IMAGES_MANIFEST.read_text(encoding="utf-8"))

    def test_schema_ordering_and_literal_counts(self) -> None:
        d = self.data
        self.assertEqual(d["schema_version"], 1)
        self.assertEqual(d["source_mfa_sha256"], EXPECTED_MFA_SHA256)
        self.assertEqual(
            d["source_frames"],
            [
                {"index": 9, "name": "Final Fall Act 1"},
                {"index": 10, "name": "Final Fall Act 2"},
            ],
        )

        # Hand-written literals verified against the real .mfa
        self.assertEqual(len(d["objects"]), 505)
        self.assertEqual(d["summary"]["object_count"], 505)
        self.assertEqual(d["summary"]["animation_count"], 911)
        self.assertEqual(d["summary"]["direction_count"], 1244)
        self.assertEqual(d["summary"]["unique_image_handles"], 2690)
        self.assertEqual(d["summary"]["missing_image_handles"], [])

        # Under 1 MB text budget
        self.assertLess(ANIMATIONS_JSON.stat().st_size, 1024 * 1024)

        # Stable ascending order: objects by handle, animations by index, directions by direction
        handles = [o["object_handle"] for o in d["objects"]]
        self.assertEqual(handles, sorted(handles))
        self.assertEqual(len(handles), len(set(handles)))

        for o in d["objects"]:
            self.assertEqual(o["frames"], sorted(set(o["frames"])))
            anim_indices = [a["index"] for a in o["animations"]]
            self.assertEqual(anim_indices, sorted(anim_indices))
            self.assertEqual(len(anim_indices), len(set(anim_indices)))
            for a in o["animations"]:
                dir_nums = [dr["direction"] for dr in a["directions"]]
                self.assertEqual(dir_nums, sorted(dir_nums))
                self.assertEqual(len(dir_nums), len(set(dir_nums)))

    def test_player_skin_sonic_literals_and_second_way_raw_bytes(self) -> None:
        sonic = next(o for o in self.data["objects"] if o["object_name"] == "PlayerSkin_Sonic")
        self.assertEqual(sonic["object_handle"], 372)
        self.assertEqual(sonic["frames"], [9, 10])
        self.assertEqual(len(sonic["animations"]), 39)

        by_idx = {a["index"]: a for a in sonic["animations"]}

        # Chosen animation 1: index 0 (idle)
        a0 = by_idx[0]
        self.assertEqual(a0["name"], "")
        self.assertEqual([d["direction"] for d in a0["directions"]], [0, 16])
        self.assertEqual(len(a0["directions"][0]["frames"]), 31)
        self.assertEqual(a0["directions"][0]["min_speed"], 10)
        self.assertEqual(a0["directions"][0]["max_speed"], 10)
        self.assertEqual(a0["directions"][0]["repeat"], 0)
        self.assertEqual(a0["directions"][0]["repeat_frame"], 22)
        self.assertEqual(a0["directions"][0]["frames"][:4], [10326, 10326, 10326, 10326])
        self.assertEqual(len(a0["directions"][1]["frames"]), 31)
        self.assertEqual(a0["directions"][1]["min_speed"], 10)
        self.assertEqual(a0["directions"][1]["max_speed"], 10)

        # Chosen animation 2: index 7 (jump / roll)
        a7 = by_idx[7]
        self.assertEqual(a7["name"], "")
        self.assertEqual([d["direction"] for d in a7["directions"]], [0, 16])
        self.assertEqual(len(a7["directions"][0]["frames"]), 8)
        self.assertEqual(a7["directions"][0]["min_speed"], 17)
        self.assertEqual(a7["directions"][0]["max_speed"], 17)
        self.assertEqual(a7["directions"][0]["repeat"], 0)
        self.assertEqual(a7["directions"][0]["repeat_frame"], 0)
        self.assertEqual(
            a7["directions"][0]["frames"],
            [9030, 1715, 9056, 1745, 9210, 1757, 9212, 1758],
        )
        self.assertEqual(
            a7["directions"][1]["frames"],
            [9388, 1727, 9394, 1769, 9457, 1776, 9636, 1781],
        )

        # Chosen animation 3: index 25 (Super Sonic transformation)
        a25 = by_idx[25]
        self.assertEqual(a25["name"], "")
        self.assertEqual([d["direction"] for d in a25["directions"]], [0, 16])
        self.assertEqual(len(a25["directions"][0]["frames"]), 6)
        self.assertEqual(a25["directions"][0]["min_speed"], 24)
        self.assertEqual(a25["directions"][0]["max_speed"], 24)
        self.assertEqual(a25["directions"][0]["repeat"], 2)
        self.assertEqual(a25["directions"][0]["repeat_frame"], 4)
        self.assertEqual(a25["directions"][0]["frames"], [3670, 6765, 5770, 2992, 9565, 9564])
        self.assertEqual(a25["directions"][1]["frames"], [2135, 2269, 5741, 2276, 9566, 9567])

        # Second independent verification path: parse raw bytes of PlayerSkin_Sonic (h=372)
        # directly from Frame 9's byte range without calling export_animations or _read_active_animations.
        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            f9_start = mfa.frame_offsets[9]
            f9_end = mfa.frame_offsets[10]

        raw_anims = _read_raw_active_animations_second_way(MFA_PATH, f9_start, f9_end, 372, "PlayerSkin_Sonic")
        self.assertEqual(len(raw_anims), 39)
        self.assertEqual(sorted(raw_anims.keys()), [a["index"] for a in sonic["animations"]])
        for ai in (0, 7, 25):
            raw_entry = raw_anims[ai]
            json_entry = by_idx[ai]
            self.assertEqual(raw_entry["name"], json_entry["name"])
            raw_dirs = sorted(raw_entry["directions"], key=lambda x: x["direction"])
            self.assertEqual(raw_dirs, json_entry["directions"])

    def test_all_frame_handles_exist_in_images_manifest_and_pngs(self) -> None:
        manifest_handles = {int(k) for k in self.images_manifest["images"].keys()}
        png_handles = {int(p.stem) for p in IMAGES_DIR.glob("*.png") if p.stem.isdigit()}

        checked_handles: set[int] = set()
        missing_in_manifest: set[int] = set()
        missing_png: set[int] = set()

        for obj in self.data["objects"]:
            for anim in obj["animations"]:
                for d in anim["directions"]:
                    for ih in d["frames"]:
                        checked_handles.add(ih)
                        if ih not in manifest_handles:
                            missing_in_manifest.add(ih)
                        if ih not in png_handles:
                            missing_png.add(ih)

        self.assertEqual(len(checked_handles), 2690)
        self.assertEqual(missing_in_manifest, set())
        self.assertEqual(missing_png, set())

    def test_two_runs_produce_identical_bytes_matching_committed(self) -> None:
        committed_bytes = ANIMATIONS_JSON.read_bytes()
        with tempfile.TemporaryDirectory() as td:
            out1 = Path(td) / "run1.json"
            out2 = Path(td) / "run2.json"
            export_animations.export_final_fall_animations(MFA_PATH, out1, images_dir=IMAGES_DIR)
            export_animations.export_final_fall_animations(MFA_PATH, out2, images_dir=IMAGES_DIR)
            b1 = out1.read_bytes()
            b2 = out2.read_bytes()
            self.assertEqual(b1, b2)
            self.assertEqual(b1, committed_bytes)


if __name__ == "__main__":
    unittest.main()
