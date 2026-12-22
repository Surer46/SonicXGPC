"""Pruebas unitarias e integración para tools/pixel_art/zone_thumbnails.py (A98).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_zone_thumbnails.py"
"""

from __future__ import annotations

import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
FUSION_TESTS_DIR = REPO_ROOT / "tests" / "fusion"
for _p in (PIXEL_ART_DIR, FUSION_TESTS_DIR):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import zone_thumbnails  # noqa: E402
from test_mfa_reader import MFA_PATH  # noqa: E402
from tests.procesos import run_tool  # noqa: E402


def _build_synthetic_composite(width: int = 560, height: int = 420) -> Image.Image:
    """Crea un compuesto RGBA determinista con rasgos únicos en cada cuadrante."""
    img = Image.new("RGBA", (width, height), (28, 44, 92, 255))
    draw = ImageDraw.Draw(img)

    cell = 40
    for cy in range(0, height, cell):
        for cx in range(0, width, cell):
            r = (cx * 7 + cy * 3 + 30) % 220
            g = (cx * 3 + cy * 11 + 50) % 220
            b = (cx * 5 + cy * 5 + 90) % 220
            draw.rectangle([cx, cy, cx + cell - 1, cy + cell - 1], fill=(r, g, b, 255))

    draw.rectangle([240, 150, 380, 290], fill=(24, 160, 64, 255))
    draw.rectangle([255, 165, 315, 225], fill=(240, 48, 48, 255))
    draw.rectangle([320, 180, 370, 265], fill=(248, 216, 24, 255))
    draw.ellipse([270, 230, 330, 285], fill=(248, 248, 248, 255))
    draw.rectangle([292, 200, 328, 236], fill=(16, 32, 168, 255))
    return img


def _sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class TestZoneThumbnailsUnit(unittest.TestCase):
    """Pruebas rápidas sin depender del .mfa."""

    def test_parse_act_catalog_reads_zones_and_filenames(self) -> None:
        zones = zone_thumbnails.parse_act_catalog(zone_thumbnails.DEFAULT_CATALOG_PATH)
        by_id = {z["id"]: z for z in zones}
        self.assertIn("the_doomsday", by_id)
        self.assertIn("final_fall", by_id)
        self.assertEqual(by_id["the_doomsday"]["archivo"], "the_doomsday.png")
        self.assertEqual(by_id["final_fall"]["archivo"], "final_fall.png")

    def test_search_finds_known_position_and_scale_in_synthetic_composite(self) -> None:
        comp = _build_synthetic_composite(560, 420)
        target_cx, target_cy = 310, 220
        target_scale = 0.60
        src_span = int(round(zone_thumbnails.THUMB_SIZE / target_scale))
        x0 = target_cx - src_span // 2
        y0 = target_cy - src_span // 2
        thumb = (
            comp.crop((x0, y0, x0 + src_span, y0 + src_span))
            .resize(
                (zone_thumbnails.THUMB_SIZE, zone_thumbnails.THUMB_SIZE),
                Image.Resampling.BILINEAR,
            )
            .convert("RGB")
        )

        match = zone_thumbnails.find_thumbnail_match(comp, thumb)
        self.assertLessEqual(
            abs(match.center_x - target_cx),
            4,
            f"center_x={match.center_x}, esperado ~{target_cx} (match={match})",
        )
        self.assertLessEqual(
            abs(match.center_y - target_cy),
            4,
            f"center_y={match.center_y}, esperado ~{target_cy} (match={match})",
        )
        self.assertLessEqual(
            abs(match.scale - target_scale),
            0.05,
            f"scale={match.scale}, esperado ~{target_scale} (match={match})",
        )
        self.assertLess(match.diff, 10.0, f"Diferencia demasiado alta en coincidencia exacta: {match}")

    def test_search_with_parallax_bg_finds_position_with_transparent_sky(self) -> None:
        fg = Image.new("RGBA", (560, 420), (0, 0, 0, 0))
        draw = ImageDraw.Draw(fg)
        # Plataforma distintiva solo en la mitad inferior alrededor de (310, 220).
        draw.rectangle([230, 220, 390, 310], fill=(32, 180, 72, 255))
        draw.rectangle([265, 235, 310, 295], fill=(235, 56, 48, 255))
        draw.rectangle([320, 240, 365, 290], fill=(248, 216, 24, 255))

        bg_strip = Image.new("RGB", (320, 240), (40, 80, 200))
        bg_draw = ImageDraw.Draw(bg_strip)
        bg_draw.rectangle([0, 0, 319, 100], fill=(96, 152, 248))
        bg_draw.ellipse([120, 20, 180, 80], fill=(252, 244, 180))

        target_cx, target_cy = 310, 220
        target_scale = 0.70
        src_span = int(round(zone_thumbnails.THUMB_SIZE / target_scale))
        x0 = target_cx - src_span // 2
        y0 = target_cy - src_span // 2
        bg_slice = bg_strip.crop((40, 0, 40 + src_span, src_span)).convert("RGBA")
        fg_slice = fg.crop((x0, y0, x0 + src_span, y0 + src_span))
        thumb = (
            Image.alpha_composite(bg_slice, fg_slice)
            .resize(
                (zone_thumbnails.THUMB_SIZE, zone_thumbnails.THUMB_SIZE),
                Image.Resampling.BILINEAR,
            )
            .convert("RGB")
        )

        match = zone_thumbnails.find_thumbnail_match(fg, thumb, bg_strip_rgb=bg_strip)
        self.assertLessEqual(abs(match.center_x - target_cx), 6, f"match={match}")
        self.assertLessEqual(abs(match.center_y - target_cy), 6, f"match={match}")
        self.assertLess(match.diff, 15.0, f"match={match}")

    def test_crop_1to1_is_112x112_opaque_unfiltered_and_non_uniform(self) -> None:
        comp = _build_synthetic_composite(560, 420)
        bg_tile = Image.new("RGB", (64, 64), (80, 120, 200))
        cropped, (crop_x, crop_y) = zone_thumbnails.crop_thumbnail_1to1(comp, bg_tile, 310, 220)

        self.assertEqual(cropped.size, (zone_thumbnails.THUMB_SIZE, zone_thumbnails.THUMB_SIZE))
        self.assertEqual(cropped.mode, "RGBA")
        alphas = set(cropped.getchannel("A").tobytes())
        self.assertEqual(alphas, {255}, f"Alfa inesperado en recorte 1:1: {sorted(alphas)}")

        expected = comp.crop(
            (
                crop_x,
                crop_y,
                crop_x + zone_thumbnails.THUMB_SIZE,
                crop_y + zone_thumbnails.THUMB_SIZE,
            )
        )
        self.assertEqual(cropped.tobytes(), expected.tobytes())

        colors = cropped.getcolors(maxcolors=100000)
        self.assertIsNotNone(colors)
        assert colors is not None
        self.assertGreater(len(colors), 1, "El recorte resultó de un solo color")

    def test_comparison_sheet_has_valid_size_and_no_semitransparency(self) -> None:
        comp = _build_synthetic_composite(240, 240)
        a = comp.crop((0, 0, 112, 112)).convert("RGB")
        b = comp.crop((40, 40, 152, 152)).convert("RGBA")
        sheet = zone_thumbnails.build_comparison_sheet(
            [("zona_prueba", a, b, {"modo": "recorte_1a1", "escala": 0.6, "diferencia": 1.2})]
        )
        self.assertEqual(sheet.mode, "RGBA")
        self.assertGreaterEqual(sheet.width, zone_thumbnails.THUMB_SIZE * 2)
        self.assertGreaterEqual(sheet.height, zone_thumbnails.THUMB_SIZE)
        self.assertEqual(set(sheet.getchannel("A").tobytes()), {255})

    def test_fixed_crops_and_split_configs_are_valid(self) -> None:
        for zid, spec in zone_thumbnails.FIXED_CROPS.items():
            self.assertGreaterEqual(spec.frame_index, 0, f"{zid}: frame inválido")
            self.assertGreater(spec.scale, 0.0, f"{zid}: escala inválida")
        for zid, (lf, lcov, rf, rcov) in zone_thumbnails.SPLIT_ZONE_CANDIDATE_FRAMES.items():
            self.assertTrue(lf and rf, f"{zid}: faltan frames candidatos")
            self.assertGreater(lcov, 0.0)
            self.assertGreater(rcov, 0.0)

    def test_final_fall_and_cyber_city_fixed_crops_are_pinned(self) -> None:
        self.assertIn("final_fall", zone_thumbnails.FIXED_CROPS)
        ff = zone_thumbnails.FIXED_CROPS["final_fall"]
        self.assertEqual(ff.frame_index, 9)
        self.assertEqual((ff.center_x, ff.center_y), (1812, 2346))
        self.assertEqual((ff.bg_x, ff.bg_y), (308, 60))
        self.assertEqual(ff.scale, 1.0)

        self.assertIn("cyber_city", zone_thumbnails.FIXED_CROPS)
        cc = zone_thumbnails.FIXED_CROPS["cyber_city"]
        self.assertEqual(cc.frame_index, 25)
        self.assertEqual((cc.center_x, cc.center_y), (5494, 2565))
        self.assertEqual((cc.bg_x, cc.bg_y), (236, 100))
        self.assertEqual(cc.scale, 1.0)


class TestZoneThumbnailsMemory(unittest.TestCase):
    """La zona 1:1 no se duplica al reducirla ni conviven dos zonas a la vez."""

    def test_resize_in_strips_matches_pil_bytes_with_partial_alpha(self) -> None:
        width, height = 397, zone_thumbnails.RESIZE_STRIP_HEIGHT * 3 + 41
        channels = [
            Image.frombytes(
                "L",
                (width, height),
                bytes((x * a + y * b + x * y) % 256 for y in range(height) for x in range(width)),
            )
            for a, b in ((7, 3), (3, 11), (5, 5), (13, 9))
        ]
        img = Image.merge("RGBA", channels)
        for size in ((23, 31), (57, 40), (8, 8), (width, 50), (40, height)):
            with self.subTest(size=size):
                self.assertEqual(
                    zone_thumbnails._resize_box_in_strips(img, size).tobytes(),
                    img.resize(size, Image.Resampling.BOX).tobytes(),
                )

    def test_search_never_premultiplies_the_whole_composite(self) -> None:
        comp = _build_synthetic_composite(560, 420)
        thumb = comp.crop((200, 120, 424, 344)).resize((112, 112)).convert("RGB")
        premultiplied: list[int] = []
        original_convert = Image.Image.convert

        def spy(self: Image.Image, mode: str | None = None, *args: object, **kwargs: object):
            if mode == "RGBa":
                premultiplied.append(self.height)
            return original_convert(self, mode, *args, **kwargs)

        with mock.patch.object(Image.Image, "convert", spy):
            zone_thumbnails.find_thumbnail_match(comp, thumb, scales=(0.5,))

        self.assertTrue(premultiplied)
        self.assertLess(max(premultiplied), comp.height)

    def test_split_thumbnail_releases_each_zone_before_composing_the_next(self) -> None:
        events: list[str] = []

        def fake_compose(_mfa: object, frame_index: int):
            events.append(f"compose {frame_index}")
            fg = mock.Mock()
            fg.close.side_effect = lambda: events.append(f"close {frame_index}")
            frame = mock.Mock()
            frame.name = str(frame_index)
            return fg, None, frame

        half = Image.new("RGBA", (zone_thumbnails.HALF_THUMB, zone_thumbnails.THUMB_SIZE))
        match = zone_thumbnails.MatchResult(0, 0, 0.5, 1.0, 1.0)
        with (
            mock.patch.object(zone_thumbnails, "compose_frame_1to1", fake_compose),
            mock.patch.object(zone_thumbnails, "find_thumbnail_match", return_value=match),
            mock.patch.object(zone_thumbnails, "crop_thumbnail_1to1", return_value=(half, (0, 0))),
        ):
            zone_thumbnails._generate_split_thumbnail(
                None, Image.new("RGB", (112, 112)), (33,), 0.1, (34, 35), 0.1
            )

        self.assertEqual(
            events,
            ["compose 33", "close 33", "compose 34", "close 34", "compose 35", "close 35"],
        )


class TestZoneThumbnailsIntegration(unittest.TestCase):
    """Integración contra el .mfa de solo lectura escribiendo solo en directorios temporales."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f"MFA not found at {MFA_PATH}")
        cls._tmpdir = tempfile.TemporaryDirectory()
        root = Path(cls._tmpdir.name)
        cls.out_a = root / "run_a"
        cls.out_b = root / "run_b"
        cls.sheet_a = root / "hoja_a.png"
        cls.sheet_b = root / "hoja_b.png"

        run_tool(
            PIXEL_ART_DIR / "zone_thumbnails.py",
            [
                [str(MFA_PATH), str(out_dir), "--hoja", str(sheet_path)]
                for out_dir, sheet_path in ((cls.out_a, cls.sheet_a), (cls.out_b, cls.sheet_b))
            ],
        )

        cls.meta_a = json.loads((cls.out_a / "imagenes.json").read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "_tmpdir") and cls._tmpdir is not None:
            cls._tmpdir.cleanup()

    def test_outputs_are_112x112_opaque_and_non_uniform(self) -> None:
        self.assertEqual(self.meta_a.get("schema_version"), 1)
        piezas = self.meta_a["piezas"]
        catalogo = zone_thumbnails.parse_act_catalog(zone_thumbnails.DEFAULT_CATALOG_PATH)
        self.assertEqual(set(piezas.keys()), {zona["id"] for zona in catalogo})

        for zid, entry in piezas.items():
            with self.subTest(zone=zid):
                png_path = self.out_a / entry["archivo"]
                self.assertTrue(png_path.is_file(), f"Falta {png_path}")
                self.assertGreater(png_path.stat().st_size, 0, f"Archivo vacío: {png_path}")
                with Image.open(png_path) as im:
                    self.assertEqual(im.size, (112, 112), f"{zid}: tamaño {im.size}")
                    self.assertEqual(im.mode, "RGBA", f"{zid}: modo {im.mode}")
                    alphas = set(im.getchannel("A").tobytes())
                    self.assertEqual(
                        alphas,
                        {255},
                        f"{zid}: contiene transparencia o semitransparencia {sorted(alphas)}",
                    )
                    colors = im.getcolors(maxcolors=100000)
                    self.assertIsNotNone(colors)
                    assert colors is not None
                    self.assertGreater(
                        len(colors),
                        1,
                        f"{zid}: imagen de un solo color ({len(colors)})",
                    )

                self.assertEqual((entry["ancho"], entry["alto"]), (112, 112))
                origen = entry["origen"]
                self.assertIn("posicion", origen)
                self.assertIn("escala", origen)
                self.assertIn("diferencia", origen)
                self.assertEqual(len(origen["posicion"]), 2)

        self.assertEqual(piezas["the_doomsday"]["origen"]["modo"], "compuesto_manual")
        self.assertEqual(piezas["final_fall"]["origen"]["modo"], "tabla_fija")
        self.assertEqual(piezas["final_fall"]["origen"]["frame"], 9)
        self.assertEqual(piezas["final_fall"]["origen"]["posicion"], [1812, 2346])
        self.assertEqual(piezas["cyber_city"]["origen"]["modo"], "tabla_fija")
        self.assertEqual(piezas["cyber_city"]["origen"]["frame"], 25)
        self.assertEqual(piezas["cyber_city"]["origen"]["posicion"], [5494, 2565])
        self.assertEqual(piezas["peak_panic"]["origen"]["modo"], "recorte_1a1")

    def test_two_runs_produce_identical_bytes(self) -> None:
        files_a = sorted(p.name for p in self.out_a.iterdir() if p.is_file())
        files_b = sorted(p.name for p in self.out_b.iterdir() if p.is_file())
        self.assertEqual(files_a, files_b)
        for name in files_a:
            with self.subTest(file=name):
                self.assertEqual(
                    _sha256(self.out_a / name),
                    _sha256(self.out_b / name),
                    f"Bytes distintos entre corridas para {name}",
                )
        self.assertTrue(self.sheet_a.is_file())
        self.assertEqual(
            _sha256(self.sheet_a),
            _sha256(self.sheet_b),
            "La hoja de comparación no es determinista",
        )

    def test_outputs_match_versioned_assets_byte_for_byte(self) -> None:
        versioned = REPO_ROOT / "port" / "assets" / "ui" / "zonas"
        for path in sorted(self.out_a.iterdir()):
            with self.subTest(file=path.name):
                self.assertEqual(
                    _sha256(path),
                    _sha256(versioned / path.name),
                    f"{path.name} difiere de la copia versionada",
                )

    def test_exceeding_threshold_without_fixed_crop_raises_naming_zone(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError) as ctx:
                zone_thumbnails.generate_zone_thumbnails(
                    mfa_path=MFA_PATH,
                    out_dir=Path(tmp),
                    diff_threshold=1.0,
                )
        self.assertIn("peak_panic", str(ctx.exception))


if __name__ == "__main__":
    unittest.main()
