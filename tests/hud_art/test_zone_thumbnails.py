"""Pruebas unitarias e integración para tools/pixel_art/zone_thumbnails.py (A98).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_zone_thumbnails.py"
"""

from __future__ import annotations

import contextlib
import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
FUSION_TESTS_DIR = REPO_ROOT / "tests" / "fusion"
for _p in (PIXEL_ART_DIR, FUSION_TESTS_DIR):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import zone_thumbnails  # noqa: E402
from test_mfa_reader import MFA_PATH  # noqa: E402


def _build_synthetic_composite(width: int = 560, height: int = 420) -> Image.Image:
    """Crea un compuesto RGBA determinista con rasgos únicos en cada cuadrante."""
    img = Image.new("RGBA", (width, height), (28, 44, 92, 255))
    draw = ImageDraw.Draw(img)

    # Cuadrícula de fondo con colores distintos por celda para evitar ambigüedad.
    cell = 40
    for cy in range(0, height, cell):
        for cx in range(0, width, cell):
            r = (cx * 7 + cy * 3 + 30) % 220
            g = (cx * 3 + cy * 11 + 50) % 220
            b = (cx * 5 + cy * 5 + 90) % 220
            draw.rectangle([cx, cy, cx + cell - 1, cy + cell - 1], fill=(r, g, b, 255))

    # Rasgos distintivos alrededor de la posición objetivo (310, 220).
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

    def test_crop_1to1_is_112x112_opaque_unfiltered_and_non_uniform(self) -> None:
        comp = _build_synthetic_composite(560, 420)
        bg_tile = Image.new("RGB", (64, 64), (80, 120, 200))
        cropped, (crop_x, crop_y) = zone_thumbnails.crop_thumbnail_1to1(comp, bg_tile, 310, 220)

        self.assertEqual(cropped.size, (zone_thumbnails.THUMB_SIZE, zone_thumbnails.THUMB_SIZE))
        self.assertEqual(cropped.mode, "RGBA")
        alphas = set(cropped.getchannel("A").tobytes())
        self.assertEqual(alphas, {255}, f"Alfa inesperado en recorte 1:1: {sorted(alphas)}")

        # Sin reescalar ni filtrar: cada píxel coincide exacto con el compuesto fuente.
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

        for out_dir, sheet_path in ((cls.out_a, cls.sheet_a), (cls.out_b, cls.sheet_b)):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc = zone_thumbnails.main(
                    [str(MFA_PATH), str(out_dir), "--hoja", str(sheet_path)]
                )
            if rc != 0:
                raise AssertionError(f"zone_thumbnails.main salió con código {rc}")

        cls.meta_a = json.loads((cls.out_a / "imagenes.json").read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "_tmpdir") and cls._tmpdir is not None:
            cls._tmpdir.cleanup()

    def test_outputs_are_112x112_opaque_and_non_uniform(self) -> None:
        self.assertEqual(self.meta_a.get("schema_version"), 1)
        piezas = self.meta_a["piezas"]
        self.assertEqual(set(piezas.keys()), {"the_doomsday", "final_fall"})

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
        self.assertEqual(piezas["final_fall"]["origen"]["modo"], "recorte_1a1")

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


class TestT083Probe(unittest.TestCase):
    def test_dump(self) -> None:
        import functools
        import time

        probe = REPO_ROOT / ".scratch" / "t083_probe2"
        probe.mkdir(parents=True, exist_ok=True)
        mfa_reader = zone_thumbnails.mfa_reader
        try:
            import numpy as np  # type: ignore
            print("NUMPY_OK", np.__version__)
        except Exception as exc:  # noqa: BLE001
            np = None
            print("NUMPY_NO", exc)

        def first_frame(obj):
            an = obj.animations or {}
            if an:
                a0 = an.get(0) or an[min(an.keys())]
                dirs = a0.get("directions") or []
                if dirs:
                    fr = dirs[0].get("frames") or []
                    if fr:
                        return fr[0]
            return obj.images[0] if obj.images else None

        with mfa_reader.MFAReader(MFA_PATH) as mfa:
            zones = zone_thumbnails.read_frame3_zones(mfa)
            for z in zones:
                for offset in (0, 1):
                    fi = z.frame_index + offset
                    try:
                        frame = mfa.read_frame(fi)
                    except Exception as exc:  # noqa: BLE001
                        continue
                    @functools.lru_cache(maxsize=1024)
                    def get_img(handle: int) -> Image.Image:
                        return mfa.decode_image(handle).convert("RGBA")

                    lines = [
                        f"FRAME {fi} {frame.name} {frame.width}x{frame.height} bg={frame.background_color}"
                    ]
                    for l in frame.layers:
                        lines.append(f"  L{l.index} {l.name} flags={l.flags} s={l.scroll_x},{l.scroll_y}")
                    by_handle = {}
                    for inst in frame.instances:
                        by_handle.setdefault(inst.handle, []).append(inst)
                    counts = {}
                    for handle, obj in sorted(frame.objects.items()):
                        if handle not in by_handle:
                            continue
                        counts[obj.type_name] = counts.get(obj.type_name, 0) + 1
                    lines.append("  TYPES " + ", ".join(f"{k}={v}" for k, v in sorted(counts.items())))
                    for handle, obj in sorted(frame.objects.items()):
                        insts = by_handle.get(handle)
                        if not insts:
                            continue
                        if obj.type_id not in (0, 1, 2) and obj.extra.get("extension_name") != "KcBoxB":
                            continue
                        fh = first_frame(obj)
                        size = None
                        if fh is not None:
                            try:
                                size = get_img(fh).size
                            except Exception:  # noqa: BLE001
                                size = None
                        layers = sorted({i.layer for i in insts})
                        xs = [i.x for i in insts]
                        ys = [i.y for i in insts]
                        fl = sorted({i.flags for i in insts})
                        if obj.type_id == 0:
                            q = obj.extra
                            lines.append(
                                f"  QUICK {obj.name} h={handle} n={len(insts)} layers={layers} flags={fl} "
                                f"size={q.get('height')}x{q.get('width')} fill={q.get('fill_type')} img={fh} {size} "
                                f"xy=[{min(xs)},{max(xs)}]x[{min(ys)},{max(ys)}]"
                            )
                        elif obj.type_id == 1:
                            lines.append(
                                f"  BKD {obj.name} h={handle} n={len(insts)} layers={layers} flags={fl} "
                                f"img={fh} {size} xy=[{min(xs)},{max(xs)}]x[{min(ys)},{max(ys)}] "
                                f"ex0=({insts[0].x},{insts[0].y})"
                            )
                        elif obj.type_id == 2:
                            lines.append(
                                f"  ACT {obj.name} h={handle} n={len(insts)} layers={layers} flags={fl} "
                                f"img={fh} {size} xy=[{min(xs)},{max(xs)}]x[{min(ys)},{max(ys)}] "
                                f"ex0=({insts[0].x},{insts[0].y})"
                            )
                        else:
                            box = None
                            raw = obj.extra.get("extension_data_raw")
                            if raw:
                                try:
                                    box = zone_thumbnails.export_layout.decode_kcboxb(raw)
                                except Exception:  # noqa: BLE001
                                    box = None
                            lines.append(
                                f"  EXT {obj.name} h={handle} ext={obj.extra.get('extension_name')} n={len(insts)} "
                                f"layers={layers} xy=[{min(xs)},{max(xs)}]x[{min(ys)},{max(ys)}] "
                                f"ex0=({insts[0].x},{insts[0].y}) box={box}"
                            )
                    (probe / f"summary_{fi}.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

                    if offset != 0:
                        continue
                    skip_layers = {
                        l.index for l in frame.layers
                        if l.name in ("GUI", "Level Card") or "GUI" in l.name or "HUD" in l.name
                    }
                    fg = Image.new("RGBA", (frame.width, frame.height), (0, 0, 0, 0))
                    drawn = 0
                    for inst in frame.instances:
                        if inst.layer in skip_layers or (inst.flags & 8) != 0 or inst.parent_type != 0:
                            continue
                        obj = frame.objects.get(inst.handle)
                        if obj is None:
                            continue
                        if obj.type_id == 0:
                            zone_thumbnails._draw_quick_backdrop(fg, inst.x, inst.y, obj, get_img)
                            drawn += 1
                        elif obj.type_id == 1 and obj.images:
                            zone_thumbnails._paste_clipped(fg, get_img(obj.images[0]), inst.x, inst.y)
                            drawn += 1
                        elif obj.type_id == 2:
                            fh = first_frame(obj)
                            if fh is not None:
                                try:
                                    zone_thumbnails._paste_clipped(fg, get_img(fh), inst.x, inst.y)
                                    drawn += 1
                                except Exception:  # noqa: BLE001
                                    pass
                    bgc = tuple(int(c) for c in frame.background_color[:3]) + (255,)
                    over = Image.new("RGBA", fg.size, bgc)
                    over.alpha_composite(fg)
                    maxw = 1100
                    scale = min(1.0, maxw / max(1, frame.width))
                    ov = over.convert("RGB").resize(
                        (max(1, int(round(frame.width * scale))), max(1, int(round(frame.height * scale)))),
                        Image.Resampling.BOX,
                    )
                    ov.save(probe / f"comp_{fi}.png")
                    print(f"COMP {fi} {z.zone_id} drawn={drawn} size={frame.width}x{frame.height}")

                    # matching with numpy if present
                    t0 = time.time()
                    orig = mfa.decode_image(z.original_handle).convert("RGB")
                    orig.save(probe / f"orig_{z.zone_id}.png")
                    if np is not None:
                        fg_arr = np.asarray(fg)
                        res = _np_match(np, fg_arr, np.asarray(orig), zone_thumbnails.SEARCH_SCALES)
                    else:
                        res = zone_thumbnails.find_thumbnail_match(fg, orig)
                    print(f"MATCH {z.zone_id} frame={fi} {res} elapsed={time.time()-t0:.1f}s")
                    fg.close()
                    over.close()
                    get_img.cache_clear()
        print("PROBE_OK")


def _np_match(np, fg_arr, thumb, scales):
    """Prototipo de búsqueda con numpy; devuelve (cx, cy, scale, diff, cov)."""
    fh, fw = fg_arr.shape[:2]
    thumb_f = thumb.astype(np.int16)

    def scan(arr, stride):
        h, w = arr.shape[:2]
        ny = (h - 112) // stride + 1
        nx = (w - 112) // stride + 1
        best_v = (999.0, 0, 0, 0.0)
        chunk = max(1, 16 if stride == 1 else 48)
        for ys in range(0, ny, chunk):
            ye = min(ny, ys + chunk)
            if stride == 1:
                sub = arr[ys:ye + 111, :]
                v = np.lib.stride_tricks.sliding_window_view(sub, (112, 112), axis=(0, 1))
                v = v.transpose(0, 1, 3, 4, 2)
                a = v[:, :, :, :, 3] >= 128
                cnt = a.sum(axis=(2, 3))
                c = cnt / (112.0 * 112.0)
                dd = np.abs(v[:, :, :, :, :3].astype(np.int16) - thumb_f[None, None, :, :, :]).sum(axis=(2, 3, 4))
                dn = np.maximum(1, cnt * 3)
                mm = np.where(c >= 0.45, dd / dn, 999.0)
                idx = int(np.argmin(mm))
                iy, ix = int(idx // mm.shape[1]), int(idx % mm.shape[1])
                if float(mm[iy, ix]) < best_v[0]:
                    best_v = (float(mm[iy, ix]), ys + iy, ix, float(c[iy, ix]))
            else:
                # stride > 1 (paso 4 sobre la ventana)
                for row in range(ys, ye):
                    sub = arr[row * stride:row * stride + 112, :w]
                    if sub.shape[0] < 112:
                        break
                    cols = list(range(0, w - 112 + 1, stride))[:nx]
                    v = np.lib.stride_tricks.sliding_window_view(sub, (112, 112), axis=(0, 1))[0, cols]
                    v = v.transpose(0, 2, 3, 1)  # (nx,112,112,4)
                    a = v[:, :, :, 3] >= 128
                    cnt = a.sum(axis=(1, 2))
                    c = cnt / (112.0 * 112.0)
                    dd = np.abs(v[:, :, :, :3].astype(np.int16) - thumb_f[None, :, :, :]).sum(axis=(1, 2, 3))
                    dn = np.maximum(1, cnt * 3)
                    mm = np.where(c >= 0.45, dd / dn, 999.0)
                    ix = int(np.argmin(mm))
                    if float(mm[ix]) < best_v[0]:
                        best_v = (float(mm[ix]), row, cols[ix], float(c[ix]))
        return best_v

    best = (255.0, 1.0, fh // 2, fw // 2, 0.0)
    for s in scales:
        sw = int(round(fw * s))
        sh = int(round(fh * s))
        if sw < 112 or sh < 112:
            continue
        small = np.asarray(
            Image.fromarray(fg_arr).resize((sw, sh), Image.Resampling.BILINEAR)
        )
        # coarse 8x8
        cw = max(8, int(round(sw * 8 / 112)))
        ch = max(8, int(round(sh * 8 / 112)))
        coarse = np.asarray(
            Image.fromarray(fg_arr).resize((cw, ch), Image.Resampling.BOX)
        )
        t8 = np.asarray(thumb.resize((8, 8), Image.Resampling.BOX)).astype(np.int16)
        cy_n = ch - 7
        cx_n = cw - 7
        mae = np.full((cy_n, cx_n), 999.0, dtype=np.float32)
        for ys in range(0, cy_n, 64):
            ye = min(cy_n, ys + 64)
            sub = coarse[ys:ye + 7]
            win = np.lib.stride_tricks.sliding_window_view(sub, (8, 8), axis=(0, 1))
            win = win.transpose(0, 1, 3, 4, 2)
            alpha = win[:, :, :, :, 3] >= 128
            cov = alpha.sum(axis=(2, 3)) / 64.0
            d = np.abs(win[:, :, :, :, :3].astype(np.int16) - t8[None, None, :, :, :]).sum(axis=(2, 3, 4))
            denom = np.maximum(1, alpha.sum(axis=(2, 3)) * 3)
            mae[ys:ye] = np.where(cov >= 0.45, d / denom, 999.0)
        k = min(11, mae.size - 1)
        flat = np.argpartition(mae.ravel(), k)[:k + 1]
        cands = sorted(
            ((float(mae.ravel()[i]), int(i % mae.shape[1]), int(i // mae.shape[1])) for i in flat)
        )
        for _, cx, cy in cands[:8]:
            sx_est = int(round(cx * sw / cw))
            sy_est = int(round(cy * sh / ch))
            pad = 28
            x0 = max(0, sx_est - pad)
            y0 = max(0, sy_est - pad)
            x1 = min(sw, sx_est + 112 + pad)
            y1 = min(sh, sy_est + 112 + pad)
            if x1 - x0 < 112 or y1 - y0 < 112:
                continue
            val, by, bx, _ = scan(small[y0:y1, x0:x1], 4)
            ry0 = max(y0, y0 + by - 8)
            rx0 = max(x0, x0 + bx - 8)
            ry1 = min(y1, y0 + by + 112 + 8)
            rx1 = min(x1, x0 + bx + 112 + 8)
            if ry1 - ry0 < 112:
                ry0 = max(0, ry1 - 112)
            if rx1 - rx0 < 112:
                rx0 = max(0, rx1 - 112)
            val, oy, ox, covv = scan(small[ry0:ry1, rx0:rx1], 1)
            if val <= 999.0:
                gx = rx0 + ox
                gy = ry0 + oy
                cxx = int(round((gx + 56) / s))
                cyy = int(round((gy + 56) / s))
                key = (val, s, cyy, cxx)
                if key < best[:4]:
                    best = (val, s, cyy, cxx, covv)
        print(f"  scale {s}: best so far {best}")
    return (best[3], best[2], best[1], round(best[0], 3), round(best[4], 3))


if __name__ == "__main__":
    unittest.main()
