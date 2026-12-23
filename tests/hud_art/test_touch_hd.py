"""Pruebas del generador de controles tactiles HD (A208).

Ejecucion desde la raiz del worktree:
    python -I -B -m unittest discover -s tests\\hud_art -t . -p "test_touch_hd.py"
"""

from __future__ import annotations

import hashlib
import json
import sys
import tempfile
import time
import unittest
from pathlib import Path
from typing import Dict, Set, Tuple

from PIL import Image, ImageChops

REPO_ROOT = Path(__file__).resolve().parents[2]
PIXEL_ART_DIR = REPO_ROOT / "tools" / "pixel_art"
if str(PIXEL_ART_DIR) not in sys.path:
    sys.path.insert(0, str(PIXEL_ART_DIR))

import touch_hd  # noqa: E402

DESTINO = REPO_ROOT / "port" / "assets" / "ui" / "tactil_hd"

# Medida logica del contenido de cada pieza (la misma que port/assets/ui/tactil).
MEDIDAS: Dict[str, Tuple[int, int]] = {
    "palanca_base": (64, 64),
    "palanca_perilla": (40, 40),
    "palanca_flecha_arriba": (64, 64),
    "palanca_flecha_abajo": (64, 64),
    "palanca_flecha_izquierda": (64, 64),
    "palanca_flecha_derecha": (64, 64),
    "salto": (48, 48),
    "salto_pulsado": (48, 48),
    "super": (32, 32),
    "super_pulsado": (32, 32),
    "cambio": (32, 32),
    "cambio_pulsado": (32, 32),
    "vacio": (32, 32),
    "vacio_pulsado": (32, 32),
}

_GRADOS_A_ARRIBA = {"arriba": 0, "derecha": 90, "abajo": 180, "izquierda": 270}
_DIRECCIONES = {"arriba": (0, -1), "abajo": (0, 1), "izquierda": (-1, 0), "derecha": (1, 0)}


def _hashes(directorio: Path) -> Dict[str, str]:
    return {
        ruta.relative_to(directorio).as_posix(): hashlib.sha256(ruta.read_bytes()).hexdigest()
        for ruta in sorted(directorio.rglob("*"))
        if ruta.is_file()
    }


def _mascara_flecha(img: Image.Image, lado: str) -> Set[Tuple[int, int]]:
    """Pixeles plateados (claros y azulados) de la flecha de ese lado de la palanca."""
    cx, cy = img.width // 2, img.height // 2
    radio = round(29.35 * touch_hd.ESCALA)
    dx, dy = _DIRECCIONES[lado]
    mitad = 6 * touch_hd.ESCALA
    # Lado impar: el recorte queda centrado en el pixel de la flecha y el giro de 90
    # grados es exacto (con lado par la mascara se desplaza medio pixel).
    lado_caja = 2 * mitad + 1
    x0 = cx + dx * radio - mitad
    y0 = cy + dy * radio - mitad
    recorte = img.crop((x0, y0, x0 + lado_caja, y0 + lado_caja)).convert("RGBA")
    px = recorte.load()
    return {
        (x, y)
        for y in range(recorte.height)
        for x in range(recorte.width)
        # La palanca es violeta azulada: el brillo separa la flecha plateada del aro.
        if px[x, y][0] >= 170 and px[x, y][2] - px[x, y][0] >= 8
    }


def _girar(mascara: Set[Tuple[int, int]], lado: str, n: int) -> Set[Tuple[int, int]]:
    """Gira la mascara (giro antihorario) para que la flecha mire arriba."""
    grados = _GRADOS_A_ARRIBA[lado]
    if grados == 0:
        return mascara
    if grados == 90:
        return {(y, n - 1 - x) for x, y in mascara}
    if grados == 180:
        return {(n - 1 - x, n - 1 - y) for x, y in mascara}
    return {(n - 1 - y, x) for x, y in mascara}


def _diferencia_minima(a: Set[Tuple[int, int]], b: Set[Tuple[int, int]], rango: int = 2) -> float:
    """Menor diferencia relativa entre ``a`` y ``b`` probando desplazamientos de hasta ``rango`` px."""
    mejor = 1.0
    for dx in range(-rango, rango + 1):
        for dy in range(-rango, rango + 1):
            desplazada = {(x + dx, y + dy) for x, y in b}
            union = a | desplazada
            if not union:
                return 0.0
            mejor = min(mejor, len(a ^ desplazada) / len(union))
    return mejor


def _max_diferencia(a: Image.Image, b: Image.Image) -> int:
    """Diferencia visible maxima: alfa y RGB premultiplicado (el color bajo alfa 0 no cuenta)."""
    canales_a = a.split()
    canales_b = b.split()
    alfa_a, alfa_b = canales_a[-1], canales_b[-1]
    peor = ImageChops.difference(alfa_a, alfa_b).getextrema()[1]
    for canal_a, canal_b in zip(canales_a[:-1], canales_b[:-1]):
        visible_a = ImageChops.multiply(canal_a, alfa_a)
        visible_b = ImageChops.multiply(canal_b, alfa_b)
        peor = max(peor, ImageChops.difference(visible_a, visible_b).getextrema()[1])
    return peor


class TestTouchHD(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls._tmp = tempfile.TemporaryDirectory()
        cls.salida = Path(cls._tmp.name) / "tactil_hd"
        inicio = time.perf_counter()
        cls.piezas = touch_hd.generate_all(cls.salida)
        cls.segundos = time.perf_counter() - inicio

    @classmethod
    def tearDownClass(cls) -> None:
        cls._tmp.cleanup()

    def test_todas_las_piezas_con_su_tamano(self) -> None:
        self.assertEqual(set(self.piezas), set(MEDIDAS))
        for nombre, (ancho, alto) in MEDIDAS.items():
            img = self.piezas[nombre]
            self.assertEqual(img.mode, "RGBA", f"{nombre}: modo {img.mode}")
            esperado = (
                (ancho + 2 * touch_hd.MARGEN) * touch_hd.ESCALA,
                (alto + 2 * touch_hd.MARGEN) * touch_hd.ESCALA,
            )
            self.assertEqual(img.size, esperado, f"{nombre}: tamaño {img.size}, esperado {esperado}")

    def test_bordes_con_suavizado(self) -> None:
        for nombre, img in self.piezas.items():
            alfa = set(img.getchannel("A").tobytes())
            self.assertIn(0, alfa, f"{nombre}: sin zona transparente")
            self.assertIn(255, alfa, f"{nombre}: sin zona opaca")
            self.assertTrue(any(0 < valor < 255 for valor in alfa), f"{nombre}: sin alfa intermedia (bordes duros)")

    def test_flechas_de_la_base_identicas_al_girarlas(self) -> None:
        base = self.piezas["palanca_base"]
        lado = 2 * 6 * touch_hd.ESCALA + 1
        referencia = _girar(_mascara_flecha(base, "arriba"), "arriba", lado)
        self.assertTrue(referencia, "palanca_base: no se encontro la flecha de arriba")
        for nombre in ("derecha", "abajo", "izquierda"):
            actual = _girar(_mascara_flecha(base, nombre), nombre, lado)
            self.assertTrue(actual, f"palanca_base: no se encontro la flecha de {nombre}")
            diferencia = _diferencia_minima(referencia, actual)
            # 3 %: el redondeo a 8 bits del compuesto de las cuatro flechas mueve algun
            # pixel del borde del umbral; una flecha distinta daria mucho mas.
            self.assertLessEqual(diferencia, 0.03, f"palanca_base: flecha de {nombre} distinta al girarla ({diferencia:.1%})")

    def test_flechas_encendidas_son_giros(self) -> None:
        referencia = self.piezas["palanca_flecha_arriba"]
        for nombre, grados in (
            ("palanca_flecha_derecha", 90),
            ("palanca_flecha_abajo", 180),
            ("palanca_flecha_izquierda", 270),
        ):
            girada = self.piezas[nombre].rotate(grados)
            # 8 es el redondeo de LANCZOS al ampliar: el giro no es exactamente equivariante.
            self.assertLessEqual(_max_diferencia(girada, referencia), 8, f"{nombre}: no es un giro de la flecha de arriba")

    def test_piezas_json(self) -> None:
        datos = json.loads((self.salida / "piezas.json").read_text(encoding="utf-8"))
        self.assertEqual(datos["schema_version"], 1)
        piezas = datos["piezas"]
        self.assertEqual(set(piezas), set(MEDIDAS))
        for nombre, medida in MEDIDAS.items():
            entrada = piezas[nombre]
            self.assertEqual(entrada["nombre"], nombre)
            self.assertEqual(entrada["archivo"], f"{nombre}.png")
            self.assertEqual(tuple(entrada["medida"]), medida, f"{nombre}: medida en JSON")
            self.assertEqual(entrada["escala"], touch_hd.ESCALA, f"{nombre}: escala en JSON")
            self.assertEqual(entrada["margen"], touch_hd.MARGEN, f"{nombre}: margen en JSON")

    def test_mismo_resultado_dos_veces(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            otra = Path(tmp) / "otra"
            touch_hd.generate_all(otra)
            primera = _hashes(self.salida)
            segunda = _hashes(otra)
            self.assertEqual(primera, segunda, "Dos corridas del generador produjeron archivos distintos")
            self.assertEqual(len(primera), len(MEDIDAS) + 1, "Falta alguna pieza o piezas.json")

    def test_genera_en_menos_de_60_s(self) -> None:
        self.assertLess(self.segundos, 60.0, f"la generacion tardo {self.segundos:.1f} s")

    def test_png_guardados_coinciden_si_la_carpeta_existe(self) -> None:
        if not DESTINO.is_dir():
            self.skipTest(f"No existe {DESTINO}")
        if not any(DESTINO.glob("*.png")):
            self.skipTest(f"{DESTINO} no tiene PNG guardados")
        for nombre in MEDIDAS:
            guardado = DESTINO / f"{nombre}.png"
            self.assertTrue(guardado.is_file(), f"Falta {guardado}")
            generado = self.salida / f"{nombre}.png"
            self.assertEqual(guardado.read_bytes(), generado.read_bytes(), f"{guardado} no coincide con el generador")

    def test_import_de_godot_con_mipmaps(self) -> None:
        """Las piezas se dibujan reducidas: cada .import debe generar mipmaps."""
        if not DESTINO.is_dir():
            self.skipTest(f"No existe {DESTINO}")
        for nombre in MEDIDAS:
            ruta = DESTINO / f"{nombre}.png.import"
            self.assertTrue(ruta.is_file(), f"Falta {ruta}")
            texto = ruta.read_text(encoding="utf-8")
            self.assertIn("mipmaps/generate=true", texto, f"{ruta}: sin mipmaps")
            self.assertIn(
                f'source_file="res://assets/ui/tactil_hd/{nombre}.png"',
                texto,
                f"{ruta}: source_file no apunta a la pieza",
            )


if __name__ == "__main__":
    unittest.main()
