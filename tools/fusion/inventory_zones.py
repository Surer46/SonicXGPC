"""Inventario de objetos 'Active' nuevos por zona y acto respecto a Final Fall (base frames 9 y 10).

Lee solo el .mfa (solo lectura). No decodifica eventos: cuenta solo objetos 'Active'
colocados en el layout de cada acto, por lo tanto no incluye objetos que solo se
crean por eventos del .mfa.

Usage:
    python -I -B tools/fusion/inventory_zones.py "<ruta-del-.mfa>" docs/objetos-por-zona.md
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import mfa_reader  # noqa: E402

# Frames base: Final Fall (Actos 1 y 2). Sus nombres de objeto 'Active' definen
# lo que YA existe; lo que aparece despues y no esta alla es "nuevo".
BASE_FRAMES = (9, 10)
# Actos a inventariar: frames 11 a 34 (salvo el 26) y el 37.
ACT_FRAMES = [f for f in range(11, 35) if f != 26] + [37]

# Orden de trabajo de docs/PLAN.md, Fase 5 (Final Fall es la base, no entra aqui).
ZONA_ORDEN_TRABAJO = [
    "Peak Panic",
    "Wood Works",
    "Desert Dash",
    "Palm Paradiso",
    "Golden Gate",
    "Chaos Central",
    "Robotic Resort",
    "Sunken Star",
    "Cosmic Chasm",
    "Cyber City",
    "Hydro Haven",
    "Furious Finale",
]

CALIFICADOR_SOLIDO = 14
CALIFICADOR_ATRAVESABLE = 15

_SOLIDO = "s\u00f3lido"
_ATRAVESABLE = "atravesable"
_NINGUNO = "\u2014"

_FRAME_ACT_RE = re.compile(r"^(?P<zona>.+?)\s+Act\s+(?P<acto>\d+)$")
_FRAME_ZONE_RE = re.compile(r"^(?P<zona>.+?)\s+Zone$")


def _parse_frame_name(name: str, frame_index: int | None = None) -> tuple[str, int]:
    """'Peak Panic Act 1' -> ('Peak Panic', 1); 'Cyber City Zone' -> ('Cyber City', 1)."""
    clean = name.strip()
    m = _FRAME_ACT_RE.match(clean)
    if m:
        return m.group("zona"), int(m.group("acto"))
    m = _FRAME_ZONE_RE.match(clean)
    if m:
        return m.group("zona"), 1
    prefijo = f"Frame {frame_index}" if frame_index is not None else "Frame"
    raise ValueError(
        f"{prefijo} con nombre no reconocido (se esperaba '<Zona> Act <N>' o '<Zona> Zone'): {name!r}"
    )


def nombres_base(frames: dict[int, mfa_reader.FrameData]) -> set[str]:
    """Nombres de objetos 'Active' con instancias en los frames base (9 y 10)."""
    nombres: set[str] = set()
    for fi in BASE_FRAMES:
        f = frames[fi]
        for inst in f.instances:
            obj = f.objects.get(inst.handle)
            if obj is None or obj.type_name != "Active":
                continue
            nombres.add(obj.name)
    return nombres


def nuevos_en_acto(
    frame: mfa_reader.FrameData, base: set[str]
) -> tuple[dict[str, int], int]:
    """Tipos nuevos (nombre -> n instancias) de un acto y cuantas instancias se ignoraron.

    Se ignoran las instancias cuyo handle no esta en f.objects (se cuentan aparte)
    y los objetos que no son 'Active' o que ya estan en la base de Final Fall.
    """
    conteos: dict[str, int] = {}
    ignoradas = 0
    for inst in frame.instances:
        obj = frame.objects.get(inst.handle)
        if obj is None:
            ignoradas += 1
            continue
        if obj.type_name != "Active":
            continue
        if obj.name in base:
            continue
        conteos[obj.name] = conteos.get(obj.name, 0) + 1
    return conteos, ignoradas


def solidez_de(obj: mfa_reader.ObjectItem) -> str:
    """'solido' si tiene calificador 14, 'atravesable' si 15, '—' si ninguno."""
    if CALIFICADOR_SOLIDO in obj.qualifiers:
        return _SOLIDO
    if CALIFICADOR_ATRAVESABLE in obj.qualifiers:
        return _ATRAVESABLE
    return _NINGUNO


def objetos_activos_por_nombre(frame: mfa_reader.FrameData) -> dict[str, mfa_reader.ObjectItem]:
    """Primer objeto 'Active' de cada nombre del frame (para leer calificadores)."""
    lookup: dict[str, mfa_reader.ObjectItem] = {}
    for obj in frame.objects.values():
        if obj.type_name == "Active":
            lookup.setdefault(obj.name, obj)
    return lookup


def agrupar_actos_por_zona(
    frames: dict[int, mfa_reader.FrameData]
) -> dict[str, list[tuple[int, mfa_reader.FrameData]]]:
    """Agrupa los actos (frame, FrameData) por zona segun el nombre del frame."""
    zonas: dict[str, list[tuple[int, mfa_reader.FrameData]]] = {}
    for fi in ACT_FRAMES:
        f = frames.get(fi)
        if f is None:
            continue
        zona, _acto = _parse_frame_name(f.name, fi)
        zonas.setdefault(zona, []).append((fi, f))
    for zona in zonas:
        zonas[zona].sort(key=lambda item: item[0])
    return zonas


def orden_zonas(nombres_zonas: list[str]) -> list[str]:
    """Zonas en orden de trabajo de Fase 5; las desconocidas van al final, alfabeticas."""
    conocidas = [z for z in ZONA_ORDEN_TRABAJO if z in nombres_zonas]
    desconocidas = sorted(z for z in nombres_zonas if z not in ZONA_ORDEN_TRABAJO)
    return conocidas + desconocidas


def construir_inventario(
    frames: dict[int, mfa_reader.FrameData],
) -> dict[str, Any]:
    """Estructura determinista del inventario a partir de frames ya leidos."""
    base = nombres_base(frames)
    grupos = agrupar_actos_por_zona(frames)

    zonas_out: list[dict[str, Any]] = []
    previas: set[str] = set()
    total_ignoradas = 0

    for zona in orden_zonas(list(grupos.keys())):
        tipos_zona: set[str] = set()
        actos_out: list[dict[str, Any]] = []
        for fi, f in grupos[zona]:
            conteos, ignoradas = nuevos_en_acto(f, base)
            total_ignoradas += ignoradas
            lookup = objetos_activos_por_nombre(f)
            filas: list[dict[str, Any]] = []
            for nombre, n_inst in conteos.items():
                tipos_zona.add(nombre)
                filas.append(
                    {
                        "nombre": nombre,
                        "instancias": n_inst,
                        "solido": solidez_de(lookup[nombre]),
                    }
                )
            filas.sort(key=lambda r: (-r["instancias"], r["nombre"]))
            actos_out.append(
                {
                    "frame": fi,
                    "nombre": f.name,
                    "acto": _parse_frame_name(f.name, fi)[1],
                    "filas": filas,
                }
            )
        nuevos_vs_previas = len(tipos_zona - previas)
        zonas_out.append(
            {
                "nombre": zona,
                "actos": actos_out,
                "tipos_nuevos": len(tipos_zona),
                "nuevos_vs_previas": nuevos_vs_previas,
            }
        )
        previas |= tipos_zona

    return {
        "base_frames": list(BASE_FRAMES),
        "act_frames": ACT_FRAMES,
        "n_base": len(base),
        "instancias_ignoradas": total_ignoradas,
        "zonas": zonas_out,
    }


def _esc_table_cell(text: str) -> str:
    """Escapa '|' para que no rompa la tabla de Markdown."""
    return text.replace("|", "\\|")


def render_markdown(inv: dict[str, Any]) -> str:
    """Renderiza el inventario a Markdown determinista (final \\n)."""
    lines: list[str] = []
    lines.append("# Objetos nuevos por zona")
    lines.append("")
    lines.append(
        "> Archivo generado automáticamente por `tools/fusion/inventory_zones.py`; no editar a mano."
    )
    lines.append(
        "> Comando: `python -I -B tools/fusion/inventory_zones.py <ruta-del-.mfa> docs/objetos-por-zona.md`"
    )
    lines.append(
        "> Base: objetos `Active` con instancias en los frames 9 y 10 (Final Fall)."
    )
    lines.append(
        "> Solo cuenta objetos colocados en el layout de los frames 11 a 34 (sin el 26) y 37; "
        "no incluye objetos que solo se crean por eventos."
    )
    lines.append("")
    lines.append("## Resumen por zona")
    lines.append("")
    lines.append("| Zona | Actos | Tipos nuevos en la zona | Nuevos vs zonas previas |")
    lines.append("|---|---|---:|---:|")
    for z in inv["zonas"]:
        actos = ", ".join(str(a["acto"]) for a in z["actos"])
        lines.append(
            f"| {z['nombre']} | {actos} | {z['tipos_nuevos']} | {z['nuevos_vs_previas']} |"
        )
    lines.append("")
    lines.append(
        "La última columna cuenta los tipos que no salen en Final Fall ni en una zona anterior de la tabla."
    )
    lines.append("")
    lines.append("## Detalle por zona y acto")
    lines.append("")
    for z in inv["zonas"]:
        lines.append(f"### {z['nombre']}")
        lines.append("")
        for a in z["actos"]:
            lines.append(f"#### Acto {a['acto']} (frame {a['frame']})")
            lines.append("")
            lines.append("| Nombre | Instancias | Sólido |")
            lines.append("|---|---:|---|")
            for r in a["filas"]:
                lines.append(f"| {_esc_table_cell(r['nombre'])} | {r['instancias']} | {r['solido']} |")
            lines.append("")
    if inv["instancias_ignoradas"]:
        lines.append(
            f"Instancias con handle ausente en f.objects (ignoradas): {inv['instancias_ignoradas']}"
        )
        lines.append("")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Inventario de objetos nuevos por zona y acto vs Final Fall (lectura solo del .mfa)"
    )
    parser.add_argument("mfa", type=Path, help="Ruta al archivo .mfa de Sonic XG Classic")
    parser.add_argument("salida", type=Path, help="Ruta del Markdown de salida")
    args = parser.parse_args(argv)

    with mfa_reader.MFAReader(args.mfa) as mfa:
        frames = {i: mfa.read_frame(i) for i in [*BASE_FRAMES, *ACT_FRAMES]}

    inv = construir_inventario(frames)
    texto = render_markdown(inv)
    args.salida.parent.mkdir(parents=True, exist_ok=True)
    args.salida.write_text(texto, encoding="utf-8", newline="\n")
    print(
        f"Wrote {args.salida} ({len(texto)} bytes): "
        f"{sum(len(z['actos']) for z in inv['zonas'])} actos, "
        f"{inv['n_base']} nombres base"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
