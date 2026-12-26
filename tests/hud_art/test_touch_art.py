"""Pruebas de validación y determinismo para el arte táctil (A81).

Ejecución desde la raíz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_*.py"
"""

from __future__ import annotations

import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Dict, List, Sequence, Set, Tuple

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
if str(PIXEL_ART_DIR) not in sys.path:
    sys.path.insert(0, str(PIXEL_ART_DIR))

import touch_art  # noqa: E402

TOUCH_DIR = REPO_ROOT / "port" / "assets" / "ui" / "tactil"
README_PATH = REPO_ROOT / "README.md"

EXPECTED_SIZES: Dict[str, Tuple[int, int]] = {
    "palanca_base.png": (64, 64),
    "palanca_perilla.png": (40, 40),
    "palanca_flecha_arriba.png": (64, 64),
    "palanca_flecha_abajo.png": (64, 64),
    "palanca_flecha_izquierda.png": (64, 64),
    "palanca_flecha_derecha.png": (64, 64),
    "salto.png": (48, 48),
    "salto_pulsado.png": (48, 48),
    "super.png": (32, 32),
    "super_pulsado.png": (32, 32),
    "cambio.png": (32, 32),
    "cambio_pulsado.png": (32, 32),
    "vacio.png": (32, 32),
    "vacio_pulsado.png": (32, 32),
    "pausa.png": (14, 15),
    "mando/xbox_a.png": (20, 20),
    "mando/xbox_b.png": (20, 20),
    "mando/xbox_x.png": (20, 20),
    "mando/xbox_y.png": (20, 20),
    "mando/ps_cruz.png": (20, 20),
    "mando/ps_circulo.png": (20, 20),
    "mando/ps_cuadrado.png": (20, 20),
    "mando/ps_triangulo.png": (20, 20),
    "mando/nintendo_a.png": (20, 20),
    "mando/nintendo_b.png": (20, 20),
    "mando/nintendo_x.png": (20, 20),
    "mando/nintendo_y.png": (20, 20),
    "mando/cruceta_arriba.png": (20, 20),
    "mando/cruceta_derecha.png": (20, 20),
    "mando/cruceta_abajo.png": (20, 20),
    "mando/cruceta_izquierda.png": (20, 20),
}

ARROW_SIDES: Dict[str, str] = {
    "palanca_flecha_arriba.png": "arriba",
    "palanca_flecha_abajo.png": "abajo",
    "palanca_flecha_izquierda.png": "izquierda",
    "palanca_flecha_derecha.png": "derecha",
}


def _sha256_tree(directory: Path) -> Dict[str, str]:
    hashes: Dict[str, str] = {}
    for path in sorted(p for p in directory.rglob("*") if p.is_file()):
        hashes[path.relative_to(directory).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    return hashes


def _opaque_coords(img: Image.Image) -> Set[Tuple[int, int]]:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    return {(x, y) for y in range(h) for x in range(w) if rgba.getpixel((x, y))[3] == 255}


class TestTouchArtExport(unittest.TestCase):
    """Valida los PNG exportados en port/assets/ui/tactil/."""

    def test_pngs_exist_size_rgba_binary_alpha_and_not_empty(self) -> None:
        for rel, expected_size in EXPECTED_SIZES.items():
            path = TOUCH_DIR / rel
            self.assertTrue(path.is_file(), f"Falta el archivo {path}")
            with Image.open(path) as img:
                self.assertEqual(img.mode, "RGBA", f"{rel}: modo {img.mode}, esperado RGBA")
                self.assertEqual(img.size, expected_size, f"{rel}: tamaño {img.size}, esperado {expected_size}")
                rgba = img.convert("RGBA")
                opaque = 0
                for y in range(rgba.height):
                    for x in range(rgba.width):
                        r, g, b, a = rgba.getpixel((x, y))
                        self.assertIn(a, (0, 255), f"{rel}: alfa no binario {a} en ({x}, {y})")
                        self.assertNotEqual(
                            (r, g, b),
                            (255, 0, 255),
                            f"{rel}: píxel magenta en ({x}, {y})",
                        )
                        if a == 255:
                            opaque += 1
                self.assertGreater(opaque, 0, f"{rel}: imagen vacía")

    def test_pad_arrows_occupy_only_their_side(self) -> None:
        def belongs(side: str, x: int, y: int) -> bool:
            if side == "arriba":
                return y < 16
            if side == "abajo":
                return y >= 48
            if side == "izquierda":
                return 16 <= y < 48 and x < 32
            return 16 <= y < 48 and x >= 32

        edge_check = {
            "arriba": lambda x, y: y < 4,
            "abajo": lambda x, y: y >= 60,
            "izquierda": lambda x, y: x < 4,
            "derecha": lambda x, y: x >= 60,
        }
        for rel, side in ARROW_SIDES.items():
            with Image.open(TOUCH_DIR / rel) as img:
                coords = _opaque_coords(img)
            self.assertGreater(len(coords), 0, f"{rel}: flecha vacía")
            for x, y in coords:
                self.assertTrue(belongs(side, x, y), f"{rel}: píxel fuera de su lado en ({x}, {y})")
            self.assertTrue(
                any(edge_check[side](x, y) for x, y in coords),
                f"{rel}: no tiene píxeles junto a su borde",
            )

    def test_knob_does_not_drag_neighboring_pixels(self) -> None:
        with Image.open(TOUCH_DIR / "palanca_perilla.png") as img:
            coords = _opaque_coords(img)
        self.assertGreater(len(coords), 0, "palanca_perilla.png: imagen vacía")
        pending = set(coords)
        seed = next(iter(pending))
        pending.remove(seed)
        stack = [seed]
        seen = 1
        while stack:
            x, y = stack.pop()
            for qx, qy in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if (qx, qy) in pending:
                    pending.remove((qx, qy))
                    stack.append((qx, qy))
                    seen += 1
        self.assertEqual(seen, len(coords), "palanca_perilla.png tiene píxeles sueltos que no son de la perilla")

    def test_imagenes_json_describes_every_piece(self) -> None:
        data = json.loads((TOUCH_DIR / "imagenes.json").read_text(encoding="utf-8"))
        self.assertEqual(data["schema_version"], 1)
        piezas = data["piezas"]
        self.assertEqual(len(piezas), len(EXPECTED_SIZES))
        expected_archivos = {archivo for _, archivo, *_ in touch_art.PIEZAS}
        self.assertEqual(expected_archivos, set(EXPECTED_SIZES))
        self.assertEqual(set(piezas), {nombre for nombre, *_ in touch_art.PIEZAS})
        for name, entry in piezas.items():
            self.assertEqual(
                set(entry),
                {"archivo", "ancho", "alto", "origen", "recorte"},
                f"{name}: claves inesperadas",
            )
            rel = entry["archivo"]
            self.assertIn(rel, EXPECTED_SIZES, f"{name}: archivo desconocido {rel}")
            self.assertTrue((TOUCH_DIR / rel).is_file(), f"{name}: no existe {rel}")
            with Image.open(TOUCH_DIR / rel) as img:
                self.assertEqual((entry["ancho"], entry["alto"]), img.size, f"{name}: tamaño en JSON")
                self.assertEqual((entry["ancho"], entry["alto"]), EXPECTED_SIZES[rel], f"{name}: tamaño esperado")
            self.assertIn(entry["origen"], touch_art.ORIGENES.values(), f"{name}: origen desconocido")
            recorte = entry["recorte"]
            self.assertIsInstance(recorte, list, f"{name}: recorte no es lista")
            self.assertEqual(len(recorte), 4, f"{name}: recorte con largo distinto de 4")
            self.assertTrue(all(isinstance(v, int) for v in recorte), f"{name}: recorte no entero")
            self.assertEqual(
                (recorte[2], recorte[3]),
                EXPECTED_SIZES[rel],
                f"{name}: recorte no coincide con el tamaño de salida",
            )

        self.assertEqual(piezas["palanca_base"]["origen"], touch_art.ORIGEN_PALANCA)
        self.assertEqual(piezas["palanca_base"]["recorte"], [0, 0, 64, 64])
        self.assertEqual(piezas["palanca_perilla"]["recorte"], [5, 83, 40, 40])
        for name in ("palanca_flecha_arriba", "palanca_flecha_abajo", "palanca_flecha_izquierda", "palanca_flecha_derecha"):
            self.assertEqual(piezas[name]["recorte"], [64, 64, 64, 64])
        self.assertEqual(piezas["salto"]["recorte"], [60, 1, 48, 48])
        self.assertEqual(piezas["salto_pulsado"]["recorte"], [60, 50, 48, 48])
        self.assertEqual(piezas["pausa"]["recorte"], [60, 99, 14, 15])
        self.assertEqual(piezas["xbox_a"]["origen"], touch_art.ORIGEN_MANDO)
        self.assertEqual(piezas["cruceta_izquierda"]["recorte"], [176, 43, 20, 20])

    def test_readme_credits(self) -> None:
        text = README_PATH.read_text(encoding="utf-8")
        self.assertIn(
            "- **Referencia de la palanca táctil:** *Better Touch Controls*, de MohammedZain (GameBanana).",
            text,
        )
        self.assertIn(
            "- **Botón de pausa e iconos de mando:** *Refined MTC*, de MohammedZain (GameBanana).",
            text,
        )


def _crear_gif_sintetico(path: Path, size: Tuple[int, int], recortes: Sequence[Tuple[int, int, int, int]]) -> None:
    palette: List[Tuple[int, int, int]] = [
        (255, 0, 255),
        (255, 0, 0),
        (0, 255, 0),
        (0, 0, 255),
        (255, 255, 0),
        (0, 255, 255),
        (0, 0, 0),
        (255, 255, 255),
        (128, 128, 128),
        (128, 64, 32),
        (64, 32, 128),
        (32, 128, 64),
    ]
    flat: List[int] = []
    for color in palette:
        flat.extend(color)
    flat.extend([0] * (768 - len(flat)))
    img = Image.new("P", size)
    img.putpalette(flat)
    w, h = size
    indices: List[int] = []
    for y in range(h):
        for x in range(w):
            idx = 0
            for ri, (rx, ry, rw, rh) in enumerate(recortes):
                if rx <= x < rx + rw and ry <= y < ry + rh:
                    if (x + 2 * y + ri) % 11 == 0:
                        idx = 0
                    else:
                        idx = 1 + (ri * 3 + (x - rx) // 3 + 2 * ((y - ry) // 3)) % (len(palette) - 1)
                    break
            indices.append(idx)
    img.putdata(indices)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, format="GIF")


def _crear_controles_sinteticos(root: Path) -> Path:
    controls = root / "controls"
    # Palanca 512x512: cada bloque 4x4 guarda un color/alfa de prueba solo en su
    # píxel central (4x+2, 4y+2); el resto del bloque es un señuelo distinto.
    pad = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    px = pad.load()
    for by in range(128):
        for bx in range(128):
            if bx >= 64 and by >= 64:
                continue
            r = (bx * 7 + 3) % 256
            g = (by * 11 + 5) % 256
            b = (bx + by) % 256
            a = (0, 127, 128, 255)[(bx + by) % 4]
            for yy in range(4):
                for xx in range(4):
                    px[bx * 4 + xx, by * 4 + yy] = (1, 2, 3, 255)
            px[bx * 4 + 2, by * 4 + 2] = (r, g, b, a)
    arrow_markers = {
        (95, 65): (250, 10, 10, 255),
        (95, 124): (10, 250, 10, 255),
        (65, 95): (10, 10, 250, 255),
        (124, 95): (250, 250, 10, 255),
    }
    for (bx, by), color in arrow_markers.items():
        px[bx * 4 + 2, by * 4 + 2] = color
    pad_path = controls / touch_art.ORIGEN_PALANCA
    pad_path.parent.mkdir(parents=True, exist_ok=True)
    pad.save(pad_path, format="PNG")

    botones = [recorte for _, _, fuente, recorte, _ in touch_art.PIEZAS if fuente == "botones"]
    mando = [recorte for _, _, fuente, recorte, _ in touch_art.PIEZAS if fuente == "mando"]
    _crear_gif_sintetico(controls / touch_art.ORIGEN_BOTONES, (256, 256), botones)
    _crear_gif_sintetico(controls / touch_art.ORIGEN_MANDO, (256, 512), mando)
    return controls


def _esperado_magenta(path: Path, recorte: Tuple[int, int, int, int]) -> Image.Image:
    with Image.open(path) as raw:
        src = raw.convert("RGBA")
    x, y, w, h = recorte
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for yy in range(h):
        for xx in range(w):
            r, g, b, _ = src.getpixel((x + xx, y + yy))
            if (r, g, b) == (255, 0, 255):
                out.putpixel((xx, yy), (0, 0, 0, 0))
            else:
                out.putpixel((xx, yy), (r, g, b, 255))
    return out


def _esperado_palanca_pixel(bx: int, by: int, arrow_markers: Dict[Tuple[int, int], Tuple[int, int, int, int]]) -> Tuple[int, int, int, int]:
    if bx >= 64 and by >= 64:
        return arrow_markers.get((bx, by), (0, 0, 0, 0))
    r = (bx * 7 + 3) % 256
    g = (by * 11 + 5) % 256
    b = (bx + by) % 256
    a = (0, 127, 128, 255)[(bx + by) % 4]
    if a < 128:
        return (0, 0, 0, 0)
    return (r, g, b, 255)


class TestTouchArtSynthetic(unittest.TestCase):
    """Comprueba reducción, recorte, flechas y determinismo con entradas inventadas."""

    def test_crop_resize_alphas_and_arrow_split_are_exact(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            controls = _crear_controles_sinteticos(root)
            out = root / "out"
            touch_art.generate_all(controls, out)

            arrow_markers = {
                (95, 65): (250, 10, 10, 255),
                (95, 124): (10, 250, 10, 255),
                (65, 95): (10, 10, 250, 255),
                (124, 95): (250, 250, 10, 255),
            }

            with Image.open(out / "palanca_base.png") as img:
                base = img.convert("RGBA")
            for y in range(64):
                for x in range(64):
                    self.assertEqual(
                        base.getpixel((x, y)),
                        _esperado_palanca_pixel(x, y, arrow_markers),
                        f"palanca_base ({x}, {y})",
                    )

            with Image.open(out / "palanca_perilla.png") as img:
                perilla = img.convert("RGBA")
            for y in range(40):
                for x in range(40):
                    self.assertEqual(
                        perilla.getpixel((x, y)),
                        _esperado_palanca_pixel(5 + x, 83 + y, arrow_markers),
                        f"palanca_perilla ({x}, {y})",
                    )

            expected_arrows = {
                "palanca_flecha_arriba.png": (31, 1),
                "palanca_flecha_abajo.png": (31, 60),
                "palanca_flecha_izquierda.png": (1, 31),
                "palanca_flecha_derecha.png": (60, 31),
            }
            for rel, (mx, my) in expected_arrows.items():
                expected = touch_art.recortar_flecha(
                    Image.new("RGBA", (64, 64), (0, 0, 0, 0)), ARROW_SIDES[rel]
                )
                expected.putpixel((mx, my), arrow_markers[(64 + mx, 64 + my)])
                with Image.open(out / rel) as img:
                    self.assertEqual(img.convert("RGBA").tobytes(), expected.tobytes(), f"{rel}: recorte de flecha")

            for nombre, archivo, fuente, recorte, lado in touch_art.PIEZAS:
                if fuente == "palanca":
                    continue
                origen = controls / (touch_art.ORIGEN_BOTONES if fuente == "botones" else touch_art.ORIGEN_MANDO)
                expected = _esperado_magenta(origen, recorte)
                with Image.open(out / archivo) as img:
                    actual = img.convert("RGBA")
                self.assertEqual(actual.size, expected.size, f"{nombre}: tamaño")
                self.assertEqual(actual.tobytes(), expected.tobytes(), f"{nombre}: píxeles")

    def test_two_runs_produce_identical_bytes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            controls = _crear_controles_sinteticos(root)
            dir1 = root / "run_a"
            dir2 = root / "run_b"
            touch_art.generate_all(controls, dir1)
            touch_art.generate_all(controls, dir2)
            hashes1 = _sha256_tree(dir1)
            hashes2 = _sha256_tree(dir2)
            self.assertEqual(hashes1, hashes2, "Dos corridas del generador produjeron bytes distintos")
            self.assertEqual(len(hashes1), len(EXPECTED_SIZES) + 1, "Faltan archivos en la salida sintética")
            self.assertIn("imagenes.json", hashes1)


if __name__ == "__main__":
    unittest.main()
