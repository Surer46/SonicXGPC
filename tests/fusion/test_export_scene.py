"""Tests for tools/fusion/export_scene.py and exported scene assets.

Checks the committed escena.json and PNG files under port/assets/doomsday and
port/assets/death_egg_fall without opening the .mfa, plus a fake-reader
determinism test.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_export_scene.py"
"""

from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_scene  # noqa: E402
import mfa_reader  # noqa: E402

SCENES: dict[str, dict[str, object]] = {
    "doomsday": {
        "dir": REPO_ROOT / "port" / "assets" / "doomsday",
        "nombre": "The Doomsday",
        "tamano": {"ancho": 427, "alto": 224},
        "color_fondo": [255, 255, 255],
        "capas": 4,
        "objects": 85,
        "instances": 184,
        "images": 311,
        "notes_names": [
            "Ini",
            "Window Control",
            "Discord Rich Presence",
            "Text Blitter",
            "Blowfish Object",
            "Direct Show",
        ],
        "first_instances": [
            {"x": 0, "y": -41, "capa": 0, "handle": 766},
            {"x": 320, "y": -41, "capa": 0, "handle": 766},
            {"x": 0, "y": 185, "capa": 0, "handle": 754},
            {"x": -3, "y": 181, "capa": 0, "handle": 771},
        ],
    },
    "death_egg_fall": {
        "dir": REPO_ROOT / "port" / "assets" / "death_egg_fall",
        "nombre": "Death Egg Fall",
        "tamano": {"ancho": 320, "alto": 480},
        "color_fondo": [64, 64, 224],
        "capas": 1,
        "objects": 65,
        "instances": 100,
        "images": 365,
        "notes_names": [
            "Ini",
            "Window Control",
            "Discord Rich Presence",
            "Text Blitter",
            "Character",
            "MS Laser",
        ],
        "first_instances": [
            {"x": -110, "y": -276, "capa": 0, "handle": 830},
            {"x": -239, "y": -275, "capa": 0, "handle": 840},
            {"x": -207, "y": -275, "capa": 0, "handle": 852},
            {"x": -175, "y": -275, "capa": 0, "handle": 804},
        ],
    },
}


class TestExportSceneAssets(unittest.TestCase):
    """Integration checks on exported JSON + PNG files (no .mfa dependency)."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.docs: dict[str, dict] = {}
        for key, info in SCENES.items():
            json_path = Path(info["dir"]) / "escena.json"
            cls.docs[key] = json.loads(json_path.read_text(encoding="utf-8"))

    def test_scene_metadata_and_counts(self) -> None:
        for key, info in SCENES.items():
            with self.subTest(scene=key):
                doc = self.docs[key]
                self.assertEqual(doc["schema_version"], 1)
                self.assertEqual(doc["nombre"], info["nombre"])
                self.assertEqual(doc["tamano"], info["tamano"])
                self.assertEqual(doc["color_fondo"], info["color_fondo"])
                self.assertEqual(len(doc["capas"]), info["capas"])
                for layer in doc["capas"]:
                    self.assertEqual(set(layer), {"indice", "nombre", "flags", "desplazamiento"})
                    self.assertEqual(len(layer["desplazamiento"]), 2)
                    self.assertIsInstance(layer["desplazamiento"][0], float)
                    self.assertIsInstance(layer["desplazamiento"][1], float)
                self.assertEqual(len(doc["objetos"]), info["objects"])
                self.assertEqual(len(doc["instancias"]), info["instances"])
                self.assertEqual(len(doc["imagenes"]), info["images"])
                self.assertEqual(len(doc["objetos"]), len(set(doc["objetos"])))
                for handle in doc["objetos"]:
                    self.assertTrue(handle.isdigit(), f"bad object id {handle!r}")
                self.assertEqual(
                    [str(h) for h in sorted(int(h) for h in doc["objetos"])],
                    list(doc["objetos"].keys()),
                )
                notes = "\n".join(doc["notes"])
                for name in info["notes_names"]:
                    self.assertIn(name, notes)
                self.assertNotIn("KcBoxB", notes)
                for entry in doc["objetos"].values():
                    self.assertEqual(
                        set(entry),
                        {
                            "nombre",
                            "tipo",
                            "tinta",
                            "tinta_param",
                            "opacidad",
                            "transparente",
                            "transicion_entrada",
                            "transicion_salida",
                            "valores_alterables",
                            "animaciones",
                            "imagenes",
                        },
                    )

    def test_known_objects_transitions_and_animations(self) -> None:
        doc = self.docs["doomsday"]
        super_sonic = doc["objetos"]["768"]
        self.assertEqual(super_sonic["nombre"], "Super Sonic")
        self.assertEqual(super_sonic["imagenes"][:4], [9648, 9649, 5361, 5241])
        self.assertEqual([a["indice"] for a in super_sonic["animaciones"]], [0, 1])
        anim0 = super_sonic["animaciones"][0]["direcciones"][0]
        self.assertEqual(
            anim0,
            {
                "direccion": 0,
                "velocidad_min": 86,
                "velocidad_max": 86,
                "repeticion": 0,
                "cuadro_retorno": 0,
                "imagenes": [9648, 9649],
            },
        )
        anim1 = super_sonic["animaciones"][1]["direcciones"][0]
        self.assertEqual(anim1["repeticion"], 2)
        self.assertEqual(len(anim1["imagenes"]), 16)
        self.assertEqual(anim1["imagenes"][:4], [9648, 5361, 5241, 5369])

        egg_mask = doc["objetos"]["782"]
        self.assertEqual(egg_mask["nombre"], "Egg Mask")
        self.assertEqual(egg_mask["imagenes"], [3685, 3683, 3684])
        self.assertEqual([a["indice"] for a in egg_mask["animaciones"]], [0, 12, 13])
        egg12 = egg_mask["animaciones"][1]["direcciones"][0]
        self.assertEqual(
            egg12,
            {
                "direccion": 0,
                "velocidad_min": 75,
                "velocidad_max": 100,
                "repeticion": 12,
                "cuadro_retorno": 0,
                "imagenes": [3683, 3684],
            },
        )
        self.assertEqual(egg_mask["animaciones"][2]["direcciones"][0]["repeticion"], 30)

        rocket = doc["objetos"]["749"]
        self.assertEqual(rocket["nombre"], "Rocket")
        self.assertEqual(rocket["imagenes"], [4210])
        self.assertEqual(rocket["animaciones"][0]["direcciones"][0]["direccion"], 16)
        self.assertEqual(rocket["animaciones"][0]["direcciones"][0]["imagenes"], [4210])

        # Ink/opacity, alterable values and object entry/exit transitions.
        self.assertEqual(doc["objetos"]["776"]["tinta"], 1)
        self.assertEqual(doc["objetos"]["776"]["tinta_param"], 50)
        self.assertAlmostEqual(doc["objetos"]["776"]["opacidad"], 78 / 128)
        self.assertAlmostEqual(doc["objetos"]["743"]["opacidad"], 28 / 128)
        self.assertEqual(doc["objetos"]["137"]["valores_alterables"][1], 3)
        out_trans = doc["objetos"]["39"]["transicion_salida"]
        self.assertEqual(out_trans["id"], "FADE")
        self.assertEqual(out_trans["duration"], 600)
        self.assertIsNone(doc["objetos"]["39"]["transicion_entrada"])
        self.assertEqual(doc["objetos"]["760"]["transicion_entrada"]["duration"], 1000)

        fall = self.docs["death_egg_fall"]
        kcboxb = fall["objetos"]["804"]
        self.assertEqual(kcboxb["nombre"], "FF 13")
        self.assertEqual(kcboxb["tipo"], "Extension:KcBoxB")
        self.assertEqual(kcboxb["imagenes"], [1304])
        self.assertIn("1304", fall["imagenes"])

    def test_images_exist_measure_declared_and_none_extra(self) -> None:
        for key, info in SCENES.items():
            with self.subTest(scene=key):
                doc = self.docs[key]
                scene_dir = Path(info["dir"])
                self.assertEqual(
                    {p.name for p in scene_dir.iterdir()}, {"escena.json", "images"}
                )
                images_dir = scene_dir / "images"
                files = [p for p in images_dir.iterdir() if p.is_file()]
                pngs = {p.stem: p for p in files if p.name.endswith(".png")}
                sidecars = [p for p in files if p.name.endswith(".png.import")]
                self.assertEqual(
                    [p.name for p in files if not (p.name.endswith(".png") or p.name.endswith(".png.import"))],
                    [],
                )
                for png in pngs.values():
                    self.assertEqual(png.suffix, ".png")
                for sidecar in sidecars:
                    handle = sidecar.name[: -len(".png.import")]
                    self.assertIn(handle, doc["imagenes"], f"orphan import sidecar {sidecar.name}")
                self.assertEqual(set(pngs), set(doc["imagenes"]))
                self.assertEqual(len(pngs), len(set(pngs)))
                referenced: set[str] = set()
                for handle, entry in doc["imagenes"].items():
                    with self.subTest(scene=key, image=handle):
                        self.assertEqual(entry["archivo"], f"images/{handle}.png")
                        path = scene_dir / entry["archivo"]
                        self.assertTrue(path.exists(), f"missing {path}")
                        self.assertGreater(path.stat().st_size, 0)
                        with Image.open(path) as im:
                            self.assertEqual(im.size, (entry["ancho"], entry["alto"]))
                        self.assertEqual(len(entry["hotspot"]), 2)
                        self.assertEqual(len(entry["action_point"]), 2)
                for obj in doc["objetos"].values():
                    for handle in obj["imagenes"]:
                        referenced.add(str(handle))
                    for anim in obj["animaciones"]:
                        for direction in anim["direcciones"]:
                            for handle in direction["imagenes"]:
                                referenced.add(str(handle))
                self.assertLessEqual(referenced, set(doc["imagenes"]))

    def test_instances_order_and_references(self) -> None:
        for key, info in SCENES.items():
            with self.subTest(scene=key):
                doc = self.docs[key]
                instances = doc["instancias"]
                self.assertEqual(instances[:4], info["first_instances"])
                for inst in instances:
                    self.assertEqual(set(inst), {"x", "y", "capa", "handle"})
                    self.assertIn(str(inst["handle"]), doc["objetos"])
                    self.assertTrue(0 <= inst["capa"] < len(doc["capas"]))


class _FakeReader:
    """Minimal duck-typed reader for deterministic export tests (no .mfa)."""

    def __init__(self) -> None:
        self.images = {
            100: (3, 2),
            101: (2, 4),
            102: (5, 1),
            103: (4, 6),
        }
        kcboxb_data = struct.pack("<HHIIIII", 8, 8, 0, 0, 0, 0, 103) + b"\x00" * 20
        objects = {
            10: mfa_reader.ObjectItem(
                handle=10,
                name="Fondo",
                type_id=1,
                type_name="Backdrop",
                images=[100],
                ink_effect=0,
                ink_effect_param=0,
                transparent=False,
                extra={},
            ),
            20: mfa_reader.ObjectItem(
                handle=20,
                name="Sonicito",
                type_id=2,
                type_name="Active",
                images=[101, 102],
                animations={
                    0: {
                        "name": "",
                        "directions": [
                            {
                                "direction": 0,
                                "min_speed": 50,
                                "max_speed": 75,
                                "repeat": 2,
                                "repeat_frame": 1,
                                "frames": [101, 102],
                            }
                        ],
                    }
                },
                ink_effect=1,
                ink_effect_param=100,
                fade_out={
                    "filename": "cc.dll",
                    "module_name": "Fade",
                    "module": 1,
                    "id": "FADE",
                    "duration": 250,
                    "use_color": False,
                    "color": [0, 0, 0, 0],
                },
                extra={
                    "alterable_values": [
                        {"name": "", "value": 7},
                        {"name": "", "value": -3},
                    ]
                },
            ),
            30: mfa_reader.ObjectItem(
                handle=30,
                name="Caja",
                type_id=36,
                type_name="Extension:KcBoxB",
                images=[],
                animations={},
                ink_effect=0,
                ink_effect_param=0,
                extra={
                    "extension_name": "KcBoxB",
                    "extension_data_raw": kcboxb_data,
                },
            ),
            40: mfa_reader.ObjectItem(
                handle=40,
                name="Ini",
                type_id=32,
                type_name="Extension:kcini",
                images=[],
                animations={},
                ink_effect=0,
                ink_effect_param=0,
                extra={"extension_name": "kcini", "extension_data_raw": b"\x00" * 8},
            ),
        }
        self.frame = mfa_reader.FrameData(
            index=0,
            handle=1,
            name="Escena Falsa",
            width=64,
            height=48,
            background_color=[1, 2, 3],
            flags=0,
            layers=[mfa_reader.LayerInfo(index=0, name="Layer 1", flags=1, scroll_x=1.0, scroll_y=0.5)],
            objects=objects,
            instances=[
                mfa_reader.InstanceInfo(x=-5, y=10, handle=20, layer=0),
                mfa_reader.InstanceInfo(x=3, y=4, handle=40, layer=0),
                mfa_reader.InstanceInfo(x=11, y=12, handle=10, layer=0),
            ],
        )

    def read_frame(self, frame_index: int) -> mfa_reader.FrameData:
        if frame_index != 0:
            raise IndexError(frame_index)
        return self.frame

    def get_image_info(self, handle: int) -> SimpleNamespace:
        width, height = self.images[handle]
        return SimpleNamespace(
            width=width, height=height, hotspot_x=1, hotspot_y=2, action_x=3, action_y=4
        )

    def decode_image(self, handle: int) -> Image.Image:
        width, height = self.images[handle]
        return Image.new("RGBA", (width, height), (handle % 256, 10, 20, 255))


class TestExportSceneDeterminism(unittest.TestCase):
    """Fake-reader export: two runs produce identical bytes."""

    def test_fake_reader_two_runs_same_bytes_and_content(self) -> None:
        reader = _FakeReader()
        with tempfile.TemporaryDirectory() as tmpdir:
            out_a = Path(tmpdir) / "run_a"
            out_b = Path(tmpdir) / "run_b"
            stale_dir = out_a / "images"
            stale_dir.mkdir(parents=True)
            (stale_dir / "999.png").write_bytes(b"stale")
            (stale_dir / "999.png.import").write_bytes(b"stale")
            export_scene.export_scene(reader, 0, out_a)
            export_scene.export_scene(reader, 0, out_b)

            files_a = sorted(p.relative_to(out_a) for p in out_a.rglob("*") if p.is_file())
            files_b = sorted(p.relative_to(out_b) for p in out_b.rglob("*") if p.is_file())
            self.assertEqual(files_a, files_b)
            self.assertNotIn(Path("images/999.png"), files_a)
            self.assertNotIn(Path("images/999.png.import"), files_a)
            for rel in files_a:
                self.assertEqual(
                    (out_a / rel).read_bytes(),
                    (out_b / rel).read_bytes(),
                    f"non-deterministic bytes for {rel}",
                )

            doc = json.loads((out_a / "escena.json").read_text(encoding="utf-8"))
            self.assertEqual(doc["schema_version"], 1)
            self.assertEqual(doc["nombre"], "Escena Falsa")
            self.assertEqual(doc["tamano"], {"ancho": 64, "alto": 48})
            self.assertEqual(doc["color_fondo"], [1, 2, 3])
            self.assertEqual(doc["capas"][0]["desplazamiento"], [1.0, 0.5])
            self.assertEqual(set(doc["objetos"]), {"10", "20", "30", "40"})
            self.assertEqual(set(doc["imagenes"]), {"100", "101", "102", "103"})
            self.assertEqual(
                doc["instancias"],
                [
                    {"x": -5, "y": 10, "capa": 0, "handle": 20},
                    {"x": 3, "y": 4, "capa": 0, "handle": 40},
                    {"x": 11, "y": 12, "capa": 0, "handle": 10},
                ],
            )
            self.assertEqual(doc["notes"], [
                "Extensión sin dibujo excluida de images/: 'Ini' (handle 40, Extension:kcini)."
            ])
            active = doc["objetos"]["20"]
            self.assertAlmostEqual(active["opacidad"], 28 / 128)
            self.assertEqual(active["valores_alterables"], [7, -3])
            self.assertEqual(active["transicion_salida"]["duration"], 250)
            self.assertEqual(active["animaciones"][0]["indice"], 0)
            direction = active["animaciones"][0]["direcciones"][0]
            self.assertEqual(direction["velocidad_min"], 50)
            self.assertEqual(direction["velocidad_max"], 75)
            self.assertEqual(direction["repeticion"], 2)
            self.assertEqual(direction["cuadro_retorno"], 1)
            self.assertEqual(direction["imagenes"], [101, 102])
            self.assertEqual(doc["objetos"]["30"]["imagenes"], [103])
            for handle, (width, height) in reader.images.items():
                path = out_a / "images" / f"{handle}.png"
                self.assertTrue(path.exists())
                with Image.open(path) as im:
                    self.assertEqual(im.size, (width, height))
                entry = doc["imagenes"][str(handle)]
                self.assertEqual((entry["ancho"], entry["alto"]), (width, height))
                self.assertEqual(entry["hotspot"], [1, 2])
                self.assertEqual(entry["action_point"], [3, 4])


if __name__ == "__main__":
    unittest.main()
