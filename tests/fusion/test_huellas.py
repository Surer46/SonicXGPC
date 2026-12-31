"""Pruebas de tests/huellas.py (A586): huella de entradas y sellos compartidos."""

from __future__ import annotations

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import tests.huellas as huellas


def _preparar_raiz(base: Path) -> tuple[Path, Path]:
    """Crea un repo falso con una prueba configurada y un .mfa."""
    (base / "tests").mkdir(parents=True)
    (base / "tools" / "mod").mkdir(parents=True)
    (base / "data" / "dir").mkdir(parents=True)
    (base / "tools" / "mod" / "a.py").write_text("print('a')\n", encoding="utf-8")
    (base / "data" / "dir" / "x.json").write_text('{"x": 1}\n', encoding="utf-8")
    (base / "test.mfa").write_bytes(b"mfa-contenido")
    config = {
        "test_x.py": {
            "rutas": ["tools/", "data/dir/", "data/dir/x.json"],
            "mfa": "test.mfa",
        }
    }
    (base / "tests" / "huellas.json").write_text(
        json.dumps(config), encoding="utf-8"
    )
    sellos = base / "sellos"
    return base, sellos


class TestHuella(unittest.TestCase):
    def test_misma_entrada_misma_huella(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            _, h1 = huellas.huella_de_prueba("tests/fusion/test_x.py", raiz)
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertEqual(h1, h2)
            self.assertEqual(len(h1), 64)

    def test_cambia_un_byte(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            _, h1 = huellas.huella_de_prueba("test_x.py", raiz)
            (raiz / "tools" / "mod" / "a.py").write_text("print('b')\n", encoding="utf-8")
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertNotEqual(h1, h2)

    def test_cambia_un_nombre(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            _, h1 = huellas.huella_de_prueba("test_x.py", raiz)
            (raiz / "tools" / "mod" / "a.py").rename(raiz / "tools" / "mod" / "b.py")
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertNotEqual(h1, h2)

    def test_anadir_o_quitar_archivo(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            _, h1 = huellas.huella_de_prueba("test_x.py", raiz)
            nuevo = raiz / "data" / "dir" / "y.txt"
            nuevo.write_text("nuevo\n", encoding="utf-8")
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertNotEqual(h1, h2)
            nuevo.unlink()
            _, h3 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertEqual(h1, h3)

    def test_pycache_no_cuenta(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            _, h1 = huellas.huella_de_prueba("test_x.py", raiz)
            cache = raiz / "tools" / "mod" / "__pycache__"
            cache.mkdir()
            (cache / "a.cpython-312.pyc").write_bytes(b"basura")
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertEqual(h1, h2)

    def test_mfa_cuenta_nombre_tamano_y_fecha(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, _ = _preparar_raiz(Path(tmp))
            mfa = raiz / "test.mfa"
            _, h1 = huellas.huella_de_prueba("test_x.py", raiz)
            stat = mfa.stat()
            mfa.write_bytes(b"mfa-contenido-2")
            os_utime = __import__("os").utime
            os_utime(mfa, (stat.st_atime, stat.st_mtime + 10))
            _, h2 = huellas.huella_de_prueba("test_x.py", raiz)
            self.assertNotEqual(h1, h2)

    def test_archivo_que_falta_da_codigo_4(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, sellos = _preparar_raiz(Path(tmp))
            (raiz / "data" / "dir" / "x.json").unlink()
            with contextlib.redirect_stderr(io.StringIO()):
                codigo, huella = huellas.consultar("test_x.py", raiz, sellos_dir=sellos)
            self.assertEqual(codigo, 4)
            self.assertIsNone(huella)
            with self.assertRaises(huellas.HuellaError):
                huellas.calcular_huella(["data/dir/x.json"], "test.mfa", raiz)

    def test_consulta_y_sello(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, sellos = _preparar_raiz(Path(tmp))
            codigo, huella = huellas.consultar("test_x.py", raiz, sellos_dir=sellos)
            self.assertEqual(codigo, 3)
            self.assertIsNotNone(huella)
            self.assertEqual(huellas.sellar("test_x.py", huella, raiz, sellos_dir=sellos), 0)
            codigo2, huella2 = huellas.consultar("test_x.py", raiz, sellos_dir=sellos)
            self.assertEqual((codigo2, huella2), (0, huella))

    def test_no_sella_si_la_huella_cambio(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, sellos = _preparar_raiz(Path(tmp))
            _, huella_vieja = huellas.huella_de_prueba("test_x.py", raiz)
            (raiz / "tools" / "mod" / "a.py").write_text("print('cambio')\n", encoding="utf-8")
            with contextlib.redirect_stderr(io.StringIO()):
                codigo = huellas.sellar("test_x.py", huella_vieja, raiz, sellos_dir=sellos)
            self.assertEqual(codigo, 4)
            self.assertFalse(sellos.exists() and any(sellos.iterdir()))

    def test_main_imprime_huella_y_devuelve_codigos(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            raiz, sellos = _preparar_raiz(Path(tmp))
            with (
                mock.patch.object(huellas, "REPO_ROOT", raiz),
                mock.patch.object(huellas, "directorio_sellos", return_value=sellos),
            ):
                out = io.StringIO()
                with contextlib.redirect_stdout(out):
                    codigo = huellas.main(["consulta", "test_x.py"])
                self.assertEqual(codigo, 3)
                huella = out.getvalue().strip()
                self.assertEqual(len(huella), 64)
                self.assertEqual(huellas.main(["sella", "test_x.py", huella]), 0)
                out2 = io.StringIO()
                with contextlib.redirect_stdout(out2):
                    self.assertEqual(huellas.main(["consulta", "test_x.py"]), 0)
                self.assertEqual(out2.getvalue().strip(), huella)
                (raiz / "test.mfa").unlink()
                with contextlib.redirect_stderr(io.StringIO()):
                    self.assertEqual(huellas.main(["consulta", "test_x.py"]), 4)


if __name__ == "__main__":
    unittest.main()
