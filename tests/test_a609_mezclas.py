"""Pruebas A609: export_blends.py y port/assets/common/blends.json."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import export_blends  # noqa: E402

DUMP_DIR = Path(
    r"C:\ProyectosNE\SXGPC\decompiled\_nebula\Dumps\Sonic XG Classic Community's Cut"
)
MFA_PATH = DUMP_DIR / "SonicXGClassic-compressed 16by9ONLY.mfa"
BLENDS_JSON_PATH = REPO_ROOT / "port" / "assets" / "common" / "blends.json"


class TestBlendsJsonStructure(unittest.TestCase):
    """Valida estructura, orden y tintas permitidas en blends.json (sin .mfa)."""

    def test_json_ordenado_y_tintas_validas(self) -> None:
        self.assertTrue(BLENDS_JSON_PATH.exists(), f"Falta {BLENDS_JSON_PATH}")
        data = json.loads(BLENDS_JSON_PATH.read_text(encoding="utf-8"))
        self.assertIn("objects", data)
        objs = data["objects"]
        self.assertIsInstance(objs, list)
        self.assertGreater(len(objs), 0)
        handles = []
        for entry in objs:
            self.assertEqual(set(entry.keys()), {"handle", "nombre", "tinta", "parametro"})
            self.assertIsInstance(entry["handle"], int)
            self.assertIsInstance(entry["nombre"], str)
            self.assertIn(entry["tinta"], (1, 5, 9), f"Tinta no permitida en {entry}")
            self.assertIsInstance(entry["parametro"], int)
            handles.append(entry["handle"])
        self.assertEqual(handles, sorted(handles), "blends.json debe estar ordenado por handle")
        self.assertEqual(len(handles), len(set(handles)), "handles duplicados en blends.json")

        by_handle = {e["handle"]: e for e in objs}
        # Referencias clave de A609
        self.assertEqual(by_handle[1539]["tinta"], 5)  # crabice (OR)
        self.assertEqual(by_handle[1562]["tinta"], 5)  # crabfire (OR)
        self.assertEqual(by_handle[1646]["tinta"], 9)  # Active 75 (ADD)
        self.assertEqual(by_handle[1655]["tinta"], 9)  # Active 80 (ADD)
        self.assertEqual(by_handle[1274]["tinta"], 9)  # Active 73 (ADD)
        self.assertNotIn(1638, by_handle)  # crab bullet es normal
        self.assertNotIn(1642, by_handle)  # crab bullet 2 es normal
        # El agua (tinta 11) no entra.
        self.assertTrue(all(e["tinta"] != 11 for e in objs))


class TestBlendsAgainstMfa(unittest.TestCase):
    """Compara blends.json contra el .mfa real y verifica determinismo."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f".mfa no encontrado en {MFA_PATH}")

    def test_coincide_con_mfa_y_es_determinista(self) -> None:
        committed = BLENDS_JSON_PATH.read_text(encoding="utf-8")
        with tempfile.TemporaryDirectory() as tmp:
            out1 = Path(tmp) / "blends1.json"
            out2 = Path(tmp) / "blends2.json"
            export_blends.write_blends_json(MFA_PATH, out1)
            export_blends.write_blends_json(MFA_PATH, out2)
            text1 = out1.read_text(encoding="utf-8")
            text2 = out2.read_text(encoding="utf-8")
            self.assertEqual(text1, text2, "Dos corridas de export_blends.py difieren")
            self.assertEqual(committed, text1, "blends.json no coincide con el .mfa")


if __name__ == "__main__":
    unittest.main()
