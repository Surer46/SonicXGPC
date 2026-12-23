"""Tests for tools/fusion/demo_reader.py and tools/fusion/export_demo_scene.py.

The synthetic ``PAME`` stream exercises the runtime format without the demo
executable; the integration class reads the real demo .exe when it is present.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_demo_reader.py"
"""

from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import demo_reader  # noqa: E402
import export_demo_scene  # noqa: E402

DEMO_EXE = Path(
    r"C:/ProyectosNE/SXGPC/original_demo_2007/juego/Sonic XG (Demo 1)/Sonic XG DEMO 1.exe"
)


def _chunk(chunk_id: int, payload: bytes, mode: int = 0) -> bytes:
    if mode == 1:
        compressed = zlib.compress(payload)
        payload = struct.pack("<II", len(payload), len(compressed)) + compressed
    return struct.pack("<HHI", chunk_id, mode, len(payload)) + payload


def _event_group() -> bytes:
    condition = struct.pack("<HhhHHBBBBH", 16, -1, -1, 0, 0, 0, 0, 0, 0, 0x8000)
    action = struct.pack("<HhhHHBBBB", 14, -3, 0, 0, 0, 0, 0, 0, 0)
    body = struct.pack("<hBBH", 44, 1, 1, 0) + b"\x00" * 8 + condition + action
    return body


def _events_blob() -> bytes:
    group = _event_group()
    header = (
        b"ER>>"
        + struct.pack("<HH", 500, 1)
        + struct.pack("<19H", *([0] * 19))
        + b"ERes"
        + struct.pack("<I", len(group))
        + b"ERev"
        + struct.pack("<I", len(group))
    )
    return header + group + b"<<ER"


def _image_payload(
    pixels: bytes,
    width: int,
    height: int,
    transparent: tuple[int, int, int, int] = (0, 0, 0, 0),
) -> bytes:
    header = (
        struct.pack("<HHHH", 1, 0, 1, 0)
        + struct.pack("<I", len(pixels))
        + struct.pack("<hh", width, height)
        + struct.pack("<BB", demo_reader.GRAPHIC_MODE_16BIT, 0)
        + struct.pack("<h", 0)
        + struct.pack("<hhhh", 1, 0, 1, 0)
        + bytes(transparent)
    )
    assert len(header) == demo_reader.IMAGE_HEADER_SIZE
    return header + pixels


def _runtime_exe_bytes() -> bytes:
    items = struct.pack("<I", 2)
    for index, (name, type_id) in enumerate(((b"Active object 1", 2), (b"Death egg", 2))):
        items += _chunk(0x4444, struct.pack("<HH", index, type_id))
        items += _chunk(0x4445, name)
        items += _chunk(0x4446, b"\x00" * 8)
        items += _chunk(0x7F7F, b"")

    pixels = struct.pack("<HH", 0xF800, 0x07E0)  # red, green
    image = zlib.compress(_image_payload(pixels, 2, 1))
    image_bank = struct.pack("<I", 1) + struct.pack("<III", 5, 0, len(image)) + image

    instances = struct.pack("<I", 2)
    instances += struct.pack("<HHiiHHHH", 0, 0, 10, 20, 0, 0, 0, 0)
    instances += struct.pack("<HHiiHHHH", 1, 1, -5, 7, 0, 0, 0, 0)

    frame = (
        _chunk(0x3334, struct.pack("<IIII", 320, 240, 0xFFFFFF, 0))
        + _chunk(0x3335, b"Escena Demo")
        + _chunk(0x3338, instances)
        + _chunk(0x333D, _events_blob())
        + _chunk(0x7F7F, b"")
    )

    body = (
        _chunk(0x2223, struct.pack("<HH", 512, 7))
        + _chunk(0x2229, items)
        + _chunk(0x3333, frame)
        + _chunk(0x6666, image_bank)
        + _chunk(0x7F7F, b"")
    )
    header = b"PAME" + struct.pack("<HHii", 512, 7, 256, 1)
    return header + body


class TestSyntheticRuntime(unittest.TestCase):
    """Format tests on a hand-built PAME stream (no demo executable needed)."""

    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.exe_path = Path(self.tmp.name) / "demo_sintetica.exe"
        self.exe_path.write_bytes(_runtime_exe_bytes())

    def test_header_chunks_and_objects(self) -> None:
        with demo_reader.DemoReader(self.exe_path) as reader:
            self.assertEqual(reader.header["magic"], "PAME")
            self.assertEqual(reader.header["runtime_version"], 512)
            self.assertEqual(reader.header["product_build"], 1)
            self.assertEqual(
                [c.chunk_id for c in reader.chunks],
                [0x2223, 0x2229, 0x3333, 0x6666, 0x7F7F],
            )
            self.assertEqual(len(reader.objects), 2)
            self.assertEqual(reader.objects[0].name, "Active object 1")
            self.assertEqual(reader.objects[1].name, "Death egg")
            self.assertEqual(reader.objects[1].type_name, "Active")
            self.assertEqual(reader.sound_count, 0)

    def test_frame_metadata_and_instances(self) -> None:
        with demo_reader.DemoReader(self.exe_path) as reader:
            frame = reader.get_frame(0)
            self.assertEqual(frame.name, "Escena Demo")
            self.assertEqual((frame.width, frame.height), (320, 240))
            self.assertEqual(frame.background_color, [255, 255, 255])
            self.assertEqual(len(frame.instances), 2)
            first, second = frame.instances
            self.assertEqual((first.x, first.y, first.object_index), (10, 20, 0))
            self.assertEqual((second.x, second.y, second.object_index), (-5, 7, 1))
            self.assertEqual(frame.object_indices(), {0, 1})

    def test_events_reuse_mfa_decoder(self) -> None:
        with demo_reader.DemoReader(self.exe_path) as reader:
            frame = reader.get_frame(0)
            self.assertEqual(len(frame.events), 1)
            event = frame.events[0]
            self.assertEqual(len(event.conditions), 1)
            self.assertEqual(event.conditions[0].object_type, -1)
            self.assertEqual(len(event.actions), 1)
            self.assertEqual(event.actions[0].object_type, -3)

    def test_image_bank_and_16bit_decode(self) -> None:
        with demo_reader.DemoReader(self.exe_path) as reader:
            info = reader.get_image_info(5)
            self.assertEqual((info.width, info.height), (2, 1))
            self.assertEqual((info.hotspot_x, info.hotspot_y), (1, 0))
            image = reader.decode_image(5)
            self.assertEqual(image.size, (2, 1))
            self.assertEqual(image.getpixel((0, 0)), (255, 0, 0, 255))
            self.assertEqual(image.getpixel((1, 0)), (0, 255, 0, 255))

    def test_transparent_color_is_keyed_out(self) -> None:
        entry = demo_reader.mfa_reader.ImageEntry(
            handle=1,
            checksum=0,
            references=0,
            width=2,
            height=1,
            graphic_mode=demo_reader.GRAPHIC_MODE_16BIT,
            flags=0,
            hotspot_x=0,
            hotspot_y=0,
            action_x=0,
            action_y=0,
            transparent_color=[255, 0, 0, 0],
            payload_offset=0,
            payload_size=0,
        )
        image = demo_reader.decode_rgb565_image(entry, struct.pack("<HH", 0xF800, 0x07E0))
        self.assertEqual(image.getpixel((0, 0)), (255, 0, 0, 0))
        self.assertEqual(image.getpixel((1, 0)), (0, 255, 0, 255))

    def test_false_pame_is_skipped(self) -> None:
        fake = b"PAME" + b"\x00" * 40
        path = Path(self.tmp.name) / "con_falso.exe"
        path.write_bytes(fake + _runtime_exe_bytes())
        with demo_reader.DemoReader(path) as reader:
            self.assertEqual(reader.pame_offset, len(fake))

    def test_forced_pame_offset(self) -> None:
        with demo_reader.DemoReader(self.exe_path, pame_offset=0) as reader:
            self.assertEqual(reader.pame_offset, 0)

    def test_invalid_pame_raises(self) -> None:
        path = Path(self.tmp.name) / "no_pame.exe"
        path.write_bytes(b"MZ" + b"\x00" * 64)
        with self.assertRaises(demo_reader.RuntimeFormatError):
            demo_reader.DemoReader(path)

    def test_find_frame_helpers(self) -> None:
        with demo_reader.DemoReader(self.exe_path) as reader:
            self.assertEqual(reader.find_frame("Escena Demo").index, 0)
            self.assertEqual(
                reader.find_frame_with_objects(["Death egg"]).index,
                0,
            )
            with self.assertRaises(KeyError):
                reader.find_frame("No existe")
            with self.assertRaises(KeyError):
                reader.find_frame_with_objects(["Sonic"])


class TestExportDemoScene(unittest.TestCase):
    """Deterministic export with the synthetic runtime."""

    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.exe_path = self.root / "demo_sintetica.exe"
        self.exe_path.write_bytes(_runtime_exe_bytes())

    def test_two_runs_same_bytes(self) -> None:
        out_a = self.root / "a"
        out_b = self.root / "b"
        stale = out_a / "images" / "999.png"
        stale.parent.mkdir(parents=True)
        stale.write_bytes(b"stale")
        first = export_demo_scene.export_frame(self.exe_path, 0, out_a)
        second = export_demo_scene.export_frame(self.exe_path, 0, out_b)
        for key in ("objects", "instances", "images", "notes"):
            self.assertEqual(first[key], second[key], key)
        self.assertFalse(stale.exists())
        doc_a = (out_a / "escena.json").read_bytes()
        doc_b = (out_b / "escena.json").read_bytes()
        self.assertEqual(doc_a, doc_b)
        document = json.loads(doc_a.decode("utf-8"))
        self.assertEqual(document["schema_version"], 1)
        self.assertEqual(document["nombre"], "Escena Demo")
        self.assertEqual(document["tamano"], {"ancho": 320, "alto": 240})
        self.assertEqual(document["color_fondo"], [255, 255, 255])
        self.assertEqual(len(document["capas"]), 1)
        self.assertEqual(set(document["objetos"]), {"0", "1"})
        self.assertEqual(document["imagenes"], {})
        self.assertEqual(
            document["instancias"],
            [
                {"x": 10, "y": 20, "capa": 0, "handle": 0},
                {"x": -5, "y": 7, "capa": 0, "handle": 1},
            ],
        )

    def test_frame_selector_by_name(self) -> None:
        out = self.root / "por_nombre"
        stats = export_demo_scene.export_frame(self.exe_path, "Escena Demo", out)
        self.assertEqual(stats["instances"], 2)

    def test_unknown_source_extension(self) -> None:
        with self.assertRaises(ValueError):
            export_demo_scene.export_frame(self.root / "algo.txt", 0, self.root / "x")

    def test_parse_frame_selector(self) -> None:
        self.assertEqual(export_demo_scene._parse_frame_selector("53"), 53)
        self.assertEqual(export_demo_scene._parse_frame_selector("Untitled"), "Untitled")


class TestRealDemoExe(unittest.TestCase):
    """Integration against the read-only 2007 demo executable."""

    @classmethod
    def setUpClass(cls) -> None:
        if not DEMO_EXE.exists():
            raise unittest.SkipTest(f"demo exe not found at {DEMO_EXE}")
        cls.demo = demo_reader.DemoReader(DEMO_EXE)

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "demo") and cls.demo is not None:
            cls.demo.close()

    def test_header_and_frame_list(self) -> None:
        self.assertEqual(self.demo.pame_offset, 2476821)
        self.assertEqual(len(self.demo.frames), 13)
        self.assertEqual(self.demo.frames[0].name, "Intro")
        self.assertEqual(len(self.demo.objects), 873)
        self.assertEqual(len(self.demo.images), 2593)

    def test_angel_island_frame(self) -> None:
        frame = self.demo.get_frame(10)
        self.assertEqual(frame.name, "Untitled")
        self.assertEqual((frame.width, frame.height), (320, 240))
        self.assertEqual(len(frame.instances), 31)
        # No hay ningun objeto ausente de FrameItems (antes salia oi=21450 por desfase).
        self.assertTrue(all(i in self.demo.objects for i in frame.object_indices()))
        by_name: dict[str, list[tuple[int, int, int]]] = {}
        for inst in frame.instances:
            name = self.demo.objects[inst.object_index].name
            by_name.setdefault(name, []).append((inst.x, inst.y, inst.parent_type))
        self.assertEqual(by_name["Death egg 2"], [(71, 55, 0)])
        self.assertEqual(by_name["Active object 2"], [(172, 155, 0)])
        self.assertEqual(by_name["deb1"], [(92, 191, 0)])
        self.assertEqual(by_name["deb4"], [(291, 146, 0)])
        self.assertEqual(by_name["deb5"], [(188, 165, 0)])
        self.assertEqual(by_name["deb3"], [(254, 212, 0)])
        self.assertEqual(by_name["deb2"], [(174, 233, 0)])
        self.assertEqual(by_name["5"], [(321, 135, 0)])
        self.assertEqual(by_name["3"], [(320, 93, 0)])
        self.assertEqual(by_name["2"], [(320, 26, 0)])
        self.assertEqual(by_name["1"], [(318, 30, 0)])
        self.assertEqual(by_name["Perspective object"], [(0, 0, 0)])
        self.assertEqual(by_name["Sonic 3 Boss Explosion"][0], (159, -190, 0))
        self.assertGreater(len(frame.events), 0)

    def test_first_image_decodes_16bit(self) -> None:
        info = self.demo.get_image_info(193)
        image = self.demo.decode_image(193)
        self.assertEqual(image.size, (info.width, info.height))
        self.assertEqual(image.mode, "RGBA")

    def test_object_properties_and_ink_decoded(self) -> None:
        death_egg = self.demo.objects[847]
        self.assertEqual(death_egg.name, "Death egg")
        self.assertEqual(death_egg.image_handles, [1089])
        self.assertEqual(death_egg.ink_effect, 0)

        death_egg_2 = self.demo.objects[848]
        self.assertEqual(death_egg_2.name, "Death egg 2")
        self.assertEqual(len(death_egg_2.animations[0]["directions"][0]["frames"]), 6)

        streek = self.demo.objects[853]
        self.assertEqual(streek.name, "streek")
        self.assertEqual(streek.ink_effect, 9)  # ADD
        self.assertEqual(len(streek.animations[0]["directions"]), 32)

        explosion = self.demo.objects[860]
        self.assertEqual(explosion.name, "Sonic 3 Boss Explosion")
        self.assertEqual(explosion.ink_effect, 5)  # OR
        self.assertEqual(explosion.ink_param, 128)
        self.assertEqual(len(explosion.image_handles), 6)

    def test_object_movements_decoded(self) -> None:
        # Nubes con trayectoria (type=5)
        expected_clouds = {
            851: 10,  # '1'
            852: 8,   # '2'
            850: 7,   # '3'
            862: 4,   # '5'
        }
        for oi, max_speed in expected_clouds.items():
            movs = self.demo.objects[oi].movements
            self.assertEqual(len(movs), 1)
            mov = movs[0]
            self.assertEqual(mov["type"], 5)
            self.assertEqual(mov["type_name"], "path")
            self.assertEqual(mov["max_speed"], max_speed)
            self.assertTrue(mov["loop"])
            self.assertTrue(mov["reposition_at_end"])
            self.assertFalse(mov["reverse_at_end"])
            self.assertEqual(len(mov["nodes"]), 1)
            node = mov["nodes"][0]
            self.assertEqual(node["speed"], max_speed)
            self.assertEqual(node["dir"], 16)
            self.assertEqual((node["dx"], node["dy"]), (-320, 0))
            self.assertEqual(node["length"], 320)
            self.assertEqual(node["pause"], 0)

        # Death Egg e islas: estaticos (type=0)
        for oi in (847, 848, 866, 867, 868, 869, 870):
            movs = self.demo.objects[oi].movements
            self.assertEqual(len(movs), 1)
            self.assertEqual(movs[0]["type"], 0)
            self.assertEqual(movs[0]["type_name"], "static")

        # Fragmentos Active object 6: bouncing ball (type=4)
        frag_mov = self.demo.objects[859].movements[0]
        self.assertEqual(frag_mov["type"], 4)
        self.assertEqual(frag_mov["type_name"], "ball")
        self.assertEqual(frag_mov["speed"], 20)
        self.assertEqual(frag_mov["decel"], 14)

    def test_export_is_deterministic(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out_a = Path(tmp) / "a"
            out_b = Path(tmp) / "b"
            export_demo_scene.export_frame(DEMO_EXE, 10, out_a)
            export_demo_scene.export_frame(DEMO_EXE, 10, out_b)
            self.assertEqual(
                (out_a / "escena.json").read_bytes(),
                (out_b / "escena.json").read_bytes(),
            )
            self.assertEqual(
                (out_a / "images" / "1089.png").read_bytes(),
                (out_b / "images" / "1089.png").read_bytes(),
            )


if __name__ == "__main__":
    unittest.main()
