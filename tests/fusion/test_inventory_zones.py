"""Unit and integration tests for tools/fusion/inventory_zones.py.

Las pruebas sinteticas no necesitan el .mfa. Las de .mfa real hacen SkipTest
cuando falta el archivo (como tests/fusion/test_logo.py).

Run from the worktree root:
    python -I -B -m unittest discover -s tests\fusion -t . -p test_inventory_zones.py
"""

from __future__ import annotations

import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

import inventory_zones  # noqa: E402
import mfa_reader  # noqa: E402
from tests.fusion.test_mfa_reader import MFA_PATH  # noqa: E402

DOCS_OUTPUT = REPO_ROOT / "docs" / "objetos-por-zona.md"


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
        width=320,
        height=240,
        background_color=[0, 0, 0],
        flags=0,
        layers=[mfa_reader.LayerInfo(index=0, name="Layer", flags=0, scroll_x=1.0, scroll_y=1.0)],
        objects=objects,
        instances=instances,
    )


class TestSyntheticInventory(unittest.TestCase):
    """Calculo de nuevos, orden, escape y solidez sin tocar el .mfa."""

    def test_nombres_base_es_union_de_frames_9_y_10(self) -> None:
        frames = {
            9: _frame(
                9,
                "Final Fall Act 1",
                {1: _obj(1, "Muro"), 2: _obj(2, "Piso")},
                [_inst(1), _inst(2)],
            ),
            10: _frame(
                10,
                "Final Fall Act 2",
                {3: _obj(3, "Piso"), 4: _obj(4, "Aro")},
                [_inst(3), _inst(4)],
            ),
        }
        self.assertEqual(inventory_zones.nombres_base(frames), {"Muro", "Piso", "Aro"})

    def test_nuevos_en_acto_ignora_base_tipos_no_active_y_handles_faltantes(self) -> None:
        base = {"Muro"}
        frame = _frame(
            11,
            "Peak Panic Act 1",
            {
                1: _obj(1, "Muro"),
                2: _obj(2, "NuevoA"),
                3: _obj(3, "NuevoB"),
                4: _obj(4, "Decor", type_name="Background"),  # no es 'Active', no cuenta
            },
            [
                _inst(1),
                _inst(2),
                _inst(2),
                _inst(2),
                _inst(3),
                _inst(3),
                _inst(9999),  # handle no esta en f.objects: se ignora y se cuenta
                _inst(4),
            ],
        )
        conteos, ignoradas = inventory_zones.nuevos_en_acto(frame, base)
        self.assertEqual(conteos, {"NuevoA": 3, "NuevoB": 2})
        self.assertEqual(ignoradas, 1)

    def test_solidez_de_calificadores(self) -> None:
        self.assertEqual(inventory_zones.solidez_de(_obj(1, "A", qualifiers=[14])), "s\u00f3lido")
        self.assertEqual(inventory_zones.solidez_de(_obj(2, "B", qualifiers=[15])), "atravesable")
        self.assertEqual(inventory_zones.solidez_de(_obj(3, "C", qualifiers=[])), "\u2014")
        self.assertEqual(inventory_zones.solidez_de(_obj(4, "D", qualifiers=[14, 15])), "s\u00f3lido")

    def test_render_ordena_por_instancias_desc_y_nombre_escapa_pipe(self) -> None:
        base_frames = {
            9: _frame(9, "Final Fall Act 1", {1: _obj(1, "Muro")}, [_inst(1)]),
            10: _frame(10, "Final Fall Act 2", {}, []),
        }
        act_frames = {
            11: _frame(
                11,
                "Peak Panic Act 1",
                {
                    1: _obj(1, "Muro"),
                    2: _obj(2, "Tubo|Roto"),
                    3: _obj(3, "Cola"),
                    4: _obj(4, "Piedra"),
                },
                [
                    _inst(2),  # Tubo|Roto x2
                    _inst(2),
                    _inst(3),
                    _inst(3),
                    _inst(3),
                    _inst(4),
                ],
            ),
        }
        frames = {**base_frames, **act_frames}
        inv = inventory_zones.construir_inventario(frames)
        zona = inv["zonas"][0]
        filas = zona["actos"][0]["filas"]
        self.assertEqual([f["nombre"] for f in filas], ["Cola", "Tubo|Roto", "Piedra"])
        self.assertEqual([f["instancias"] for f in filas], [3, 2, 1])
        self.assertEqual([f["solido"] for f in filas], ["\u2014", "\u2014", "\u2014"])

    def test_md_escape_de_pipe_en_nombre(self) -> None:
        base_frames = {
            9: _frame(9, "Final Fall Act 1", {}, []),
            10: _frame(10, "Final Fall Act 2", {}, []),
        }
        act_frames = {
            11: _frame(
                11,
                "Peak Panic Act 1",
                {1: _obj(1, "A|B|C")},
                [_inst(1)],
            ),
        }
        inv = inventory_zones.construir_inventario({**base_frames, **act_frames})
        md = inventory_zones.render_markdown(inv)
        self.assertIn("| A\\|B\\|C | 1 | \u2014 |", md)

    def test_orden_zonas_respeta_fase5_y_deja_desconocidas_al_final(self) -> None:
        self.assertEqual(
            inventory_zones.orden_zonas(["Cyber City", "Peak Panic", "Zona X"]),
            ["Peak Panic", "Cyber City", "Zona X"],
        )
        self.assertEqual(
            inventory_zones.orden_zonas(["Furious Finale", "Peak Panic"]),
            ["Peak Panic", "Furious Finale"],
        )

    def test_nuevos_vs_previas_acumula_por_orden_de_trabajo(self) -> None:
        # Base vacia: todo es nuevo.
        base_frames = {
            9: _frame(9, "Final Fall Act 1", {}, []),
            10: _frame(10, "Final Fall Act 2", {}, []),
        }
        act_frames = {
            11: _frame(11, "Peak Panic Act 1", {1: _obj(1, "Compartido")}, [_inst(1)]),
            12: _frame(12, "Peak Panic Act 2", {2: _obj(2, "SoloPP2")}, [_inst(2)]),
            13: _frame(13, "Wood Works Act 1", {3: _obj(3, "Compartido"), 4: _obj(4, "NuevoWW")}, [_inst(3), _inst(4)]),
        }
        inv = inventory_zones.construir_inventario({**base_frames, **act_frames})
        zonas = {z["nombre"]: z for z in inv["zonas"]}
        self.assertEqual(zonas["Peak Panic"]["tipos_nuevos"], 2)
        self.assertEqual(zonas["Peak Panic"]["nuevos_vs_previas"], 2)
        self.assertEqual(zonas["Wood Works"]["tipos_nuevos"], 2)
        # "Compartido" ya salio en Peak Panic; solo NuevoWW cuenta vs previas.
        self.assertEqual(zonas["Wood Works"]["nuevos_vs_previas"], 1)

    def test_frame_sin_numero_de_acto_como_cyber_city_zone_se_agrupa(self) -> None:
        frames = {
            9: _frame(9, "Final Fall Act 1", {}, []),
            10: _frame(10, "Final Fall Act 2", {}, []),
            25: _frame(25, "Cyber City Zone", {1: _obj(1, "Laser")}, [_inst(1)]),
        }
        inv = inventory_zones.construir_inventario(frames)
        self.assertEqual(len(inv["zonas"]), 1)
        zona = inv["zonas"][0]
        self.assertEqual(zona["nombre"], "Cyber City")
        self.assertEqual(len(zona["actos"]), 1)
        self.assertEqual(zona["actos"][0]["frame"], 25)
        self.assertEqual(zona["actos"][0]["acto"], 1)
        self.assertEqual(zona["tipos_nuevos"], 1)

    def test_nombre_frame_desconocido_lanza_value_error(self) -> None:
        frames = {
            9: _frame(9, "Final Fall Act 1", {}, []),
            10: _frame(10, "Final Fall Act 2", {}, []),
            11: _frame(11, "Bonus Stage", {1: _obj(1, "A")}, [_inst(1)]),
        }
        with self.assertRaises(ValueError) as ctx:
            inventory_zones.construir_inventario(frames)
        msg = str(ctx.exception)
        self.assertIn("11", msg)
        self.assertIn("Bonus Stage", msg)

    def test_render_aviso_y_determinismo(self) -> None:
        frames = {
            9: _frame(9, "Final Fall Act 1", {}, []),
            10: _frame(10, "Final Fall Act 2", {}, []),
            11: _frame(11, "Peak Panic Act 1", {1: _obj(1, "B"), 2: _obj(2, "A")}, [_inst(1), _inst(2)]),
        }
        md1 = inventory_zones.render_markdown(inventory_zones.construir_inventario(frames))
        md2 = inventory_zones.render_markdown(inventory_zones.construir_inventario(frames))
        self.assertEqual(md1, md2)
        self.assertNotIn("\r", md1)
        self.assertIn("Archivo generado", md1)
        self.assertIn("no incluye objetos que solo se crean por eventos", md1)
        self.assertNotIn("C:\\", md1)
        self.assertNotIn("C:/", md1)


class TestRealMFAInventory(unittest.TestCase):
    """Numeros de referencia sobre el .mfa real y homogeneidad con docs/objetos-por-zona.md."""

    @classmethod
    def setUpClass(cls) -> None:
        if not MFA_PATH.exists():
            raise unittest.SkipTest(f".mfa not found at {MFA_PATH}")
        cls.mfa = mfa_reader.MFAReader(MFA_PATH)
        cls.frames = {
            fi: cls.mfa.read_frame(fi)
            for fi in [*inventory_zones.BASE_FRAMES, *inventory_zones.ACT_FRAMES]
        }

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "mfa") and cls.mfa is not None:
            cls.mfa.close()

    def _act_filas(self, frame_index: int) -> list[dict]:
        inv = inventory_zones.construir_inventario(self.frames)
        for z in inv["zonas"]:
            for a in z["actos"]:
                if a["frame"] == frame_index:
                    return a["filas"]
        raise AssertionError(f"frame {frame_index} no encontrado en el inventario")

    def test_peak_panic_act1_referencia(self) -> None:
        filas = self._act_filas(11)
        self.assertEqual(len(filas), 66)
        self.assertEqual(filas[0]["nombre"], "collapsebridge")
        self.assertEqual(filas[0]["instancias"], 15)

    def test_peak_panic_act2_referencia(self) -> None:
        filas = self._act_filas(12)
        self.assertEqual(len(filas), 90)

    def test_wood_works_referencia(self) -> None:
        filas_a1 = self._act_filas(13)
        filas_a2 = self._act_filas(14)
        self.assertEqual(len(filas_a1), 117)
        self.assertEqual(len(filas_a2), 159)

    def test_todas_las_zonas_y_actos_incluyendo_cyber_city(self) -> None:
        inv = inventory_zones.construir_inventario(self.frames)
        self.assertEqual([z["nombre"] for z in inv["zonas"]], inventory_zones.ZONA_ORDEN_TRABAJO)
        total_actos = sum(len(z["actos"]) for z in inv["zonas"])
        self.assertEqual(total_actos, 24)
        cyber = next(z for z in inv["zonas"] if z["nombre"] == "Cyber City")
        self.assertEqual([a["frame"] for a in cyber["actos"]], [25])
        self.assertGreater(cyber["tipos_nuevos"], 0)

    def test_furious_finale_y_hydro_haven_referencia(self) -> None:
        inv = inventory_zones.construir_inventario(self.frames)
        zonas = {z["nombre"]: z for z in inv["zonas"]}
        furious = zonas["Furious Finale"]
        self.assertEqual([a["frame"] for a in furious["actos"]], [33, 34, 37])
        self.assertEqual(furious["tipos_nuevos"], 224)
        self.assertEqual(furious["nuevos_vs_previas"], 131)
        hydro = zonas["Hydro Haven"]
        self.assertEqual(hydro["tipos_nuevos"], 163)
        self.assertEqual(hydro["nuevos_vs_previas"], 0)

    def test_generado_coincide_con_docs(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            out = Path(tmpdir) / "objetos-por-zona.md"
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc = inventory_zones.main([str(MFA_PATH), str(out)])
            self.assertEqual(rc, 0)
            generated = out.read_bytes()
        committed = DOCS_OUTPUT.read_bytes()
        self.assertEqual(generated, committed, "docs/objetos-por-zona.md no coincide con la salida del script")


if __name__ == "__main__":
    unittest.main()
