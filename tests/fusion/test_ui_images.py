"""Unit and integration tests for tools/fusion/export_ui_images.py and port/assets/ui/.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_ui_images.py"
"""

from __future__ import annotations

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
FUSION_TESTS_DIR = REPO_ROOT / "tests" / "fusion"
for _p in (FUSION_TOOLS_DIR, FUSION_TESTS_DIR):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import export_ui_images  # noqa: E402
import mfa_reader  # noqa: E402
from test_mfa_reader import MFA_PATH  # noqa: E402

UI_OUT_DIR = REPO_ROOT / "port" / "assets" / "ui"
EFECTOS_DIR = UI_OUT_DIR / "efectos"
TARJETA_DIR = UI_OUT_DIR / "tarjeta"
TITULO_DIR = UI_OUT_DIR / "titulo"
MENU_DIR = UI_OUT_DIR / "menu"
ZONAS_DIR = UI_OUT_DIR / "zonas"
PERSONAJES_DIR = UI_OUT_DIR / "personajes"
DATA_SELECT_DIR = UI_OUT_DIR / "data_select"

EFECTOS_EXPECTED: dict[str, int] = {
    "escudo": 5721,
    "escudo_fuego": 7804,
    "escudo_agua": 83,
    "escudo_rayo": 7817,
    "invencible": 8564,
    "zapatillas": 1337,
    "super": 107,
    "anillo": 1311,
    "resorte": 9676,
    "pluma": 1772,
}

TARJETA_EXPECTED_HANDLES: dict[str, int] = {
    "fondo": 3609,
    "fondo_ancho": 8640,
    "barra_horizontal": 3610,
    "barra_vertical": 3611,
    "tira_0": 0,
    "tira_1": 12,
    "tira_2": 166,
    "tira_3": 171,
    "tira_4": 259,
    "tira_5": 267,
    "tira_6": 268,
    "tira_7": 270,
    "zona_1": 271,
    "zona_2": 10,
    "titulo/final_fall_1": 1717,
    "titulo/final_fall_2": 1731,
    "titulo/the_doomsday_1": 5043,
    "titulo/the_doomsday_2": 5156,
}

TARJETA_EXPECTED_SIZES: dict[str, tuple[int, int]] = {
    "fondo": (320, 256),
    "fondo_ancho": (427, 240),
    "barra_horizontal": (320, 50),
    "barra_vertical": (50, 240),
    **{f"tira_{i}": (98, 240) for i in range(8)},
    "zona_1": (68, 28),
    "zona_2": (77, 28),
    "titulo/final_fall_1": (99, 124),
    "titulo/final_fall_2": (99, 124),
    "titulo/the_doomsday_1": (181, 124),
    "titulo/the_doomsday_2": (181, 124),
}

TITULO_EXPECTED_HANDLES: dict[str, int] = dict(export_ui_images.TITULO)
MENU_EXPECTED_HANDLES: dict[str, int] = dict(export_ui_images.MENU)
ZONAS_EXPECTED_HANDLES: dict[str, int] = dict(export_ui_images.ZONAS)
PERSONAJES_EXPECTED_HANDLES: dict[str, int] = dict(export_ui_images.PERSONAJES)
DATA_SELECT_EXPECTED_HANDLES: dict[str, int] = dict(export_ui_images.DATA_SELECT)
DATA_SELECT_EXPECTED_SIZES: dict[str, tuple[int, int]] = {
    "encabezado": (160, 14),
    "marco_ranura": (92, 93),
    "marco_no_save": (92, 93),
    "nuevo": (112, 112),
    "robotnik_del": (47, 72),
    "etiqueta_no_save": (56, 7),
    "etiqueta_delete": (48, 7),
    "flecha_arriba": (8, 5),
    "flecha_abajo": (8, 5),
    "flecha_izquierda": (5, 8),
    "flecha_derecha": (5, 8),
}


class TestUiImages(unittest.TestCase):
    """Integration tests verifying effect icons and act title-card pieces."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f"MFA not found at {MFA_PATH}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.efectos_json = json.loads(
            (EFECTOS_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.tarjeta_json = json.loads(
            (TARJETA_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.titulo_json = json.loads(
            (TITULO_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.menu_json = json.loads(
            (MENU_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.zonas_json = json.loads(
            (ZONAS_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.personajes_json = json.loads(
            (PERSONAJES_DIR / "imagenes.json").read_text(encoding="utf-8")
        )
        cls.data_select_json = json.loads(
            (DATA_SELECT_DIR / "imagenes.json").read_text(encoding="utf-8")
        )

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def test_efectos_dimensions_and_binary_alpha(self) -> None:
        self.assertEqual(set(self.efectos_json["piezas"]), set(EFECTOS_EXPECTED))
        for name, handle in EFECTOS_EXPECTED.items():
            with self.subTest(piece=name):
                entry = self.efectos_json["piezas"][name]
                self.assertEqual(entry["imagen"], handle)
                self.assertEqual(entry["archivo"], f"{name}.png")
                path = EFECTOS_DIR / f"{name}.png"
                self.assertTrue(path.exists(), f"Missing {path}")
                with Image.open(path) as im:
                    self.assertEqual(im.size, (16, 14))
                    self.assertEqual((entry["ancho"], entry["alto"]), im.size)
                    rgba = im.convert("RGBA")
                    alphas = {px[3] for px in rgba.get_flattened_data()}
                    self.assertLessEqual(alphas, {0, 255}, f"Non-binary alpha in {path}")
                    self.assertIn(255, alphas, f"Empty PNG {path}")
                info = self.mfa.get_image_info(handle)
                self.assertEqual(entry["hotspot"], [info.hotspot_x, info.hotspot_y])

    def test_tarjeta_dimensions_and_binary_alpha(self) -> None:
        self.assertEqual(set(self.tarjeta_json["piezas"]), set(TARJETA_EXPECTED_HANDLES))
        for name, handle in TARJETA_EXPECTED_HANDLES.items():
            with self.subTest(piece=name):
                entry = self.tarjeta_json["piezas"][name]
                self.assertEqual(entry["imagen"], handle)
                self.assertEqual(entry["archivo"], f"{name}.png")
                path = TARJETA_DIR / f"{name}.png"
                self.assertTrue(path.exists(), f"Missing {path}")
                with Image.open(path) as im:
                    self.assertEqual(im.size, TARJETA_EXPECTED_SIZES[name])
                    self.assertEqual((entry["ancho"], entry["alto"]), im.size)
                    rgba = im.convert("RGBA")
                    alphas = {px[3] for px in rgba.get_flattened_data()}
                    self.assertLessEqual(alphas, {0, 255}, f"Non-binary alpha in {path}")
                    self.assertIn(255, alphas, f"Empty PNG {path}")
                info = self.mfa.get_image_info(handle)
                self.assertEqual(entry["hotspot"], [info.hotspot_x, info.hotspot_y])

    def test_titulo_and_menu_dimensions_and_binary_alpha(self) -> None:
        for directory, expected_handles, meta_json in (
            (TITULO_DIR, TITULO_EXPECTED_HANDLES, self.titulo_json),
            (MENU_DIR, MENU_EXPECTED_HANDLES, self.menu_json),
            (PERSONAJES_DIR, PERSONAJES_EXPECTED_HANDLES, self.personajes_json),
        ):
            with self.subTest(group=directory.name):
                self.assertEqual(set(meta_json["piezas"]), set(expected_handles))
                for name, handle in expected_handles.items():
                    with self.subTest(piece=f"{directory.name}/{name}"):
                        entry = meta_json["piezas"][name]
                        self.assertEqual(entry["imagen"], handle)
                        self.assertEqual(entry["archivo"], f"{name}.png")
                        path = directory / f"{name}.png"
                        self.assertTrue(path.exists(), f"Missing {path}")
                        with Image.open(path) as im:
                            self.assertEqual((entry["ancho"], entry["alto"]), im.size)
                            self.assertGreater(im.width, 0)
                            self.assertGreater(im.height, 0)
                            rgba = im.convert("RGBA")
                            alphas = {px[3] for px in rgba.get_flattened_data()}
                            self.assertLessEqual(alphas, {0, 255}, f"Non-binary alpha in {path}")
                            self.assertIn(255, alphas, f"Empty PNG {path}")
                        info = self.mfa.get_image_info(handle)
                        self.assertEqual(entry["hotspot"], [info.hotspot_x, info.hotspot_y])

    def test_data_select_dimensions_and_binary_alpha(self) -> None:
        self.assertEqual(set(self.data_select_json["piezas"]), set(DATA_SELECT_EXPECTED_HANDLES))
        for name, handle in DATA_SELECT_EXPECTED_HANDLES.items():
            with self.subTest(piece=name):
                entry = self.data_select_json["piezas"][name]
                self.assertEqual(entry["imagen"], handle)
                self.assertEqual(entry["archivo"], f"{name}.png")
                path = DATA_SELECT_DIR / f"{name}.png"
                self.assertTrue(path.exists(), f"Missing {path}")
                with Image.open(path) as im:
                    self.assertEqual(im.size, DATA_SELECT_EXPECTED_SIZES[name])
                    self.assertEqual((entry["ancho"], entry["alto"]), im.size)
                    rgba = im.convert("RGBA")
                    alphas = {px[3] for px in rgba.get_flattened_data()}
                    self.assertLessEqual(alphas, {0, 255}, f"Non-binary alpha in {path}")
                    self.assertIn(255, alphas, f"Empty PNG {path}")
                info = self.mfa.get_image_info(handle)
                self.assertEqual(entry["hotspot"], [info.hotspot_x, info.hotspot_y])

    def test_no_empty_png_and_exact_piece_file_set(self) -> None:
        for directory, expected_names in (
            (EFECTOS_DIR, set(EFECTOS_EXPECTED)),
            (TARJETA_DIR, set(TARJETA_EXPECTED_HANDLES)),
            (TITULO_DIR, set(TITULO_EXPECTED_HANDLES)),
            (MENU_DIR, set(MENU_EXPECTED_HANDLES)),
            (ZONAS_DIR, set(ZONAS_EXPECTED_HANDLES)),
            (PERSONAJES_DIR, set(PERSONAJES_EXPECTED_HANDLES)),
            (DATA_SELECT_DIR, set(DATA_SELECT_EXPECTED_HANDLES)),
        ):
            with self.subTest(directory=directory.name):
                if directory == DATA_SELECT_DIR:
                    # data_select/ contiene la subcarpeta esmeraldas/ (otro generador):
                    # solo sus piezas de nivel superior entran en este conjunto.
                    png_paths = {p.stem: p for p in directory.glob("*.png")}
                else:
                    png_paths = {
                        p.relative_to(directory).with_suffix("").as_posix(): p
                        for p in directory.rglob("*.png")
                    }
                self.assertEqual(set(png_paths), expected_names)
                for name, path in png_paths.items():
                    with self.subTest(piece=f"{directory.name}/{name}"):
                        self.assertGreater(path.stat().st_size, 0, f"Empty file {path}")
                        with Image.open(path) as im:
                            self.assertGreater(im.width, 0)
                            self.assertGreater(im.height, 0)
                            self.assertTrue(
                                any(px[3] > 0 for px in im.convert("RGBA").get_flattened_data()),
                                f"Fully transparent PNG {path}",
                            )

    def test_checker_frames_come_from_titlecardcheckers2_animation(self) -> None:
        frame = self.mfa.read_frame(export_ui_images.TITLE_CARD_FRAME_INDEX)
        obj = frame.objects[export_ui_images.TITLE_CARD_CHECKERS_OBJECT]
        self.assertEqual(obj.name, "titlecardcheckers2")
        expected = export_ui_images.read_checker_frames(self.mfa)
        self.assertEqual(len(expected), 8)
        for i, handle in enumerate(expected):
            self.assertEqual(self.menu_json["piezas"][f"cuadros_{i}"]["imagen"], handle)
        self.assertEqual(self.menu_json["piezas"]["encabezado_main_menu"]["imagen"], 3655)
        self.assertEqual(self.menu_json["piezas"]["marco_zona"]["imagen"], 4011)
        self.assertEqual(
            (self.menu_json["piezas"]["marco_zona"]["ancho"], self.menu_json["piezas"]["marco_zona"]["alto"]),
            (124, 124),
        )
        self.assertEqual(len(self.zonas_json["piezas"]), 14)
        for name, entry in self.zonas_json["piezas"].items():
            with self.subTest(piece=f"zonas/{name}"):
                self.assertEqual((entry["ancho"], entry["alto"]), (112, 112))
        self.assertEqual(set(self.personajes_json["piezas"]), {"sonic", "tails", "knuckles"})
        self.assertEqual(self.personajes_json["piezas"]["sonic"]["imagen"], 3657)
        self.assertEqual(self.personajes_json["piezas"]["tails"]["imagen"], 2340)
        self.assertEqual(self.personajes_json["piezas"]["knuckles"]["imagen"], 5753)

    def test_regeneration_is_byte_deterministic(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            out_a = Path(tmpdir) / "run_a"
            out_b = Path(tmpdir) / "run_b"
            for out_d in (out_a, out_b):
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc = export_ui_images.main([str(MFA_PATH), str(out_d)])
                self.assertEqual(rc, 0)

            committed_files = sorted(
                p for p in UI_OUT_DIR.rglob("*")
                if p.is_file() and p.suffix in (".png", ".json")
                and p.relative_to(UI_OUT_DIR).parts[0] in ("efectos", "tarjeta", "titulo", "menu", "personajes", "data_select")
                and not (p.relative_to(UI_OUT_DIR).parts[0] == "data_select" and len(p.relative_to(UI_OUT_DIR).parts) > 2)
            )
            committed_rel = sorted(p.relative_to(UI_OUT_DIR) for p in committed_files)
            regenerated_a = sorted(
                p.relative_to(out_a) for p in out_a.rglob("*")
                if p.is_file() and p.suffix in (".png", ".json")
            )
            self.assertEqual(committed_rel, regenerated_a)
            for rel in committed_rel:
                bytes_a = (out_a / rel).read_bytes()
                bytes_b = (out_b / rel).read_bytes()
                bytes_committed = (UI_OUT_DIR / rel).read_bytes()
                with self.subTest(file=rel.as_posix()):
                    self.assertEqual(bytes_a, bytes_b, f"Non-deterministic bytes for {rel}")
                    self.assertEqual(
                        bytes_a, bytes_committed, f"Committed {rel} out of sync with exporter"
                    )


if __name__ == "__main__":
    unittest.main()
