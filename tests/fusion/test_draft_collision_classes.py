"""Pruebas para tools/fusion/draft_collision_classes.py.

Las frames son sintéticas (no se necesita el .mfa). Una prueba por regla,
bordes del mapa, orden por handle, que no sobrescribe y que
build_collision.load_classification abre el resultado.

Run from the worktree root:
    python -m unittest tests.fusion.test_draft_collision_classes
"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402
import draft_collision_classes as draft_mod  # noqa: E402
import mfa_reader  # noqa: E402

FRAME_W = 320
FRAME_H = 240


def _obj(handle: int, name: str, type_name: str = "Active", qualifiers: list[int] | None = None) -> mfa_reader.ObjectItem:
    return mfa_reader.ObjectItem(
        handle=handle,
        name=name,
        type_id=2,
        type_name=type_name,
        qualifiers=list(qualifiers or []),
    )


def _inst(handle: int, x: int = 0, y: int = 0, layer: int = 0) -> mfa_reader.InstanceInfo:
    return mfa_reader.InstanceInfo(x=x, y=y, handle=handle, layer=layer)


def _frame(index: int, name: str, objects: dict[int, mfa_reader.ObjectItem], instances: list[mfa_reader.InstanceInfo]) -> mfa_reader.FrameData:
    return mfa_reader.FrameData(
        index=index,
        handle=index,
        name=name,
        width=FRAME_W,
        height=FRAME_H,
        background_color=[0, 0, 0],
        flags=0,
        layers=[mfa_reader.LayerInfo(index=0, name="Layer", flags=0, scroll_x=1.0, scroll_y=1.0)],
        objects=objects,
        instances=instances,
    )


def _result(frames: dict[int, mfa_reader.FrameData], known: dict[tuple[int, str], set[str]], sizes: dict[int, tuple[int, int]]) -> dict[str, Any]:
    return draft_mod.draft(frames, known, sizes)


class RuleAIgnoreOutsideTest(unittest.TestCase):
    def test_sin_instancia_dentro_del_mapa_es_ignore(self) -> None:
        frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, 500, 500)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, {}, sizes)
        objs = res["frames"]["0"]["objects"]
        self.assertEqual(len(objs), 1)
        self.assertEqual(objs[0]["handle"], 10)
        self.assertEqual(objs[0]["classification"], "ignore")
        self.assertFalse(objs[0]["doubtful"])
        self.assertEqual(objs[0]["reason"], draft_mod.REASON_OUTSIDE)


class MapBordersTest(unittest.TestCase):
    def test_limites_del_mapa(self) -> None:
        # Dentro: (0,0), (W-1, H-1). Fuera: (W, H), (-1, -1).
        cases = [
            (0, 0, False),
            (FRAME_W - 1, FRAME_H - 1, False),
            (FRAME_W, 0, True),
            (0, FRAME_H, True),
            (-1, 0, True),
            (0, -1, True),
            (FRAME_W, FRAME_H, True),
        ]
        for x, y, expect_ignore in cases:
            with self.subTest(x=x, y=y):
                frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, x, y)])
                sizes = {0: (FRAME_W, FRAME_H)}
                res = _result({0: frame}, {}, sizes)
                obj = res["frames"]["0"]["objects"][0]
                if expect_ignore:
                    self.assertEqual(obj["classification"], "ignore")
                    self.assertEqual(obj["reason"], draft_mod.REASON_OUTSIDE)
                else:
                    self.assertEqual(obj["classification"], "dynamic")  # rule (d)
                    self.assertTrue(obj["doubtful"])


class RuleBSingleKnownTest(unittest.TestCase):
    def test_una_clasificacion_conocida(self) -> None:
        known = {(10, "Foo"): {"static_solid"}}
        frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, known, sizes)
        obj = res["frames"]["0"]["objects"][0]
        self.assertEqual(obj["classification"], "static_solid")
        self.assertFalse(obj["doubtful"])
        self.assertEqual(obj["reason"], draft_mod.REASON_SAME)

    def test_ignorar_ignore_al_contar_conocidas(self) -> None:
        known = {(10, "Foo"): {"ignore", "static_platform"}}
        frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, known, sizes)
        obj = res["frames"]["0"]["objects"][0]
        self.assertEqual(obj["classification"], "static_platform")
        self.assertFalse(obj["doubtful"])


class RuleCMultipleKnownTest(unittest.TestCase):
    def test_varias_clasificaciones_usa_alfabetica_y_doubtful(self) -> None:
        known = {(10, "Foo"): {"dynamic", "static_solid", "static_platform"}}
        frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, known, sizes)
        obj = res["frames"]["0"]["objects"][0]
        self.assertEqual(obj["classification"], "dynamic")  # primera alfabéticamente
        self.assertTrue(obj["doubtful"])
        self.assertIn("dynamic", obj["reason"])
        self.assertIn("static_platform", obj["reason"])
        self.assertIn("static_solid", obj["reason"])


class RuleDNewTest(unittest.TestCase):
    def test_objeto_no_conocido_activo_es_dynamic(self) -> None:
        frame = _frame(0, "F0", {10: _obj(10, "Foo", type_name="Active", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, {}, sizes)
        obj = res["frames"]["0"]["objects"][0]
        self.assertEqual(obj["classification"], "dynamic")
        self.assertTrue(obj["doubtful"])
        self.assertEqual(obj["reason"], draft_mod.REASON_NEW)

    def test_objeto_no_conocido_no_activo_es_static_solid(self) -> None:
        frame = _frame(0, "F0", {10: _obj(10, "Foo", type_name="Backdrop", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, {}, sizes)
        obj = res["frames"]["0"]["objects"][0]
        self.assertEqual(obj["classification"], "static_solid")
        self.assertTrue(obj["doubtful"])


class OrderAndFilterTest(unittest.TestCase):
    def test_objetos_ordenados_por_handle_y_solo_calificadores_de_colision(self) -> None:
        # 30 y 10 con calificador de colision, 20 sin calificador (debe excluirse).
        objects = {
            30: _obj(30, "C", qualifiers=[14]),
            10: _obj(10, "A", qualifiers=[14]),
            20: _obj(20, "B", qualifiers=[99]),
        }
        instances = [_inst(10, 10, 10), _inst(20, 20, 20), _inst(30, 30, 30)]
        frame = _frame(0, "F0", objects, instances)
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, {}, sizes)
        handles = [o["handle"] for o in res["frames"]["0"]["objects"]]
        self.assertEqual(handles, [10, 30])


class LoadKnownTest(unittest.TestCase):
    def test_lee_todos_los_json_de_la_carpeta(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            (d / "zone_a_collision_objects.json").write_text(
                json.dumps({
                    "schema_version": 1,
                    "source_mfa": "x.mfa",
                    "rules": [],
                    "notes": "",
                    "frames": {
                        "0": {
                            "frame_index": 0,
                            "frame_name": "F0",
                            "objects": [
                                {"handle": 10, "name": "Foo", "type": "Active", "qualifiers": [1], "classification": "static_solid", "doubtful": False, "reason": "r"},
                                {"handle": 10, "name": "Foo", "type": "Active", "qualifiers": [1], "classification": "dynamic", "doubtful": True, "reason": "r2"},
                            ],
                        }
                    },
                }, ensure_ascii=False),
                encoding="utf-8",
            )
            (d / "zone_b_collision_objects.json").write_text(
                json.dumps({
                    "schema_version": 1,
                    "source_mfa": "x.mfa",
                    "rules": [],
                    "notes": "",
                    "frames": {
                        "1": {
                            "frame_index": 1,
                            "frame_name": "F1",
                            "objects": [
                                {"handle": 10, "name": "Foo", "type": "Active", "qualifiers": [1], "classification": "static_platform", "doubtful": False, "reason": "r"},
                            ],
                        }
                    },
                }, ensure_ascii=False),
                encoding="utf-8",
            )
            # archivo que no calza el patrón, se ignora
            (d / "otro.json").write_text("{}", encoding="utf-8")

            known = draft_mod.load_known(d)
        self.assertEqual(known[(10, "Foo")], {"static_solid", "dynamic", "static_platform"})


class NoOverwriteAndLoadClassificationTest(unittest.TestCase):
    def test_no_sobrescribe_archivo_existente(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "out.json"
            out.write_text("CONTENIDO PREVIO", encoding="utf-8")
            # mfa inexistente: como el archivo ya existe, main retorna antes de leerlo.
            code = draft_mod.main([str(Path(tmp) / "noexiste.mfa"), "--frames", "0", "--out", str(out)])
            self.assertEqual(code, 0)
            self.assertEqual(out.read_text(encoding="utf-8"), "CONTENIDO PREVIO")

    def test_result_abre_con_load_classification(self) -> None:
        frame = _frame(0, "F0", {10: _obj(10, "Foo", qualifiers=[14])}, [_inst(10, 10, 10)])
        sizes = {0: (FRAME_W, FRAME_H)}
        res = _result({0: frame}, {}, sizes)
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "draft.json"
            out.write_text(json.dumps(res, indent=2, ensure_ascii=False), encoding="utf-8")
            by_handle = build_collision.load_classification(out, 0)
        self.assertIn(10, by_handle)
        self.assertEqual(by_handle[10]["classification"], "dynamic")


if __name__ == "__main__":
    unittest.main()
