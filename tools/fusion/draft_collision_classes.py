"""Borrador automático de la clasificación de colisión de una zona nueva.

Lee los objetos con calificadores de colisión de uno o varios frames y propone
una clasificación (static_solid, static_platform, dynamic, ignore) reutilizando
lo ya clasificado en otras zonas. No necesita el .mfa para la función
:func:`draft`; solo :func:`main` lo lee a través de :mod:`mfa_reader`.

Salida con el formato de ``tools/fusion/desert_dash_collision_objects.json``:
schema_version, source_mfa, rules, notes y frames (frame_index, frame_name y
objects ordenados por handle).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import build_collision  # noqa: E402
import mfa_reader  # noqa: E402

COLLISION_QUALIFIERS = build_collision.COLLISION_QUALIFIERS

SCHEMA_VERSION = 1

REASON_OUTSIDE = "Fuera del mapa."
REASON_SAME = "Igual que en otras zonas."
REASON_NEW = "Nuevo: revisar."


def _entry(handle: int, obj: mfa_reader.ObjectItem, classification: str, doubtful: bool, reason: str) -> dict[str, Any]:
    return {
        "handle": handle,
        "name": obj.name,
        "type": obj.type_name,
        "qualifiers": list(obj.qualifiers),
        "classification": classification,
        "doubtful": doubtful,
        "reason": reason,
    }


def draft(
    frames: dict[int, mfa_reader.FrameData],
    known: dict[tuple[int, str], set[str]],
    sizes: dict[int, tuple[int, int]],
) -> dict[str, Any]:
    """Proponer una clasificación por objeto para cada frame.

    Reglas, en este orden:
    a) ninguna instancia dentro del mapa -> 'ignore', doubtful False.
    b) known (sin 'ignore') con una sola clasificación -> esa, doubtful False.
    c) known con varias -> primera alfabética, doubtful True.
    d) no conocido -> 'dynamic' si es Active, si no 'static_solid', doubtful True.
    """
    result: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_mfa": "",
        "rules": [],
        "notes": "Borrador automático: revisar todos los objetos con doubtful=true antes de build_collision.",
        "frames": {},
    }
    for index in sorted(frames.keys()):
        frame = frames[index]
        width, height = sizes.get(index, (0, 0))
        objects_out: list[dict[str, Any]] = []
        for handle in sorted(frame.objects.keys()):
            obj = frame.objects[handle]
            if not (set(obj.qualifiers) & COLLISION_QUALIFIERS):
                continue
            instances = [inst for inst in frame.instances if inst.handle == handle]
            inside = any(0 <= inst.x < width and 0 <= inst.y < height for inst in instances)
            if not inside:
                objects_out.append(_entry(handle, obj, "ignore", False, REASON_OUTSIDE))
                continue
            key = (handle, obj.name)
            if key in known:
                conocidas = known[key] - {"ignore"}
                if len(conocidas) == 1:
                    objects_out.append(
                        _entry(handle, obj, next(iter(conocidas)), False, REASON_SAME)
                    )
                elif len(conocidas) >= 2:
                    cls = sorted(conocidas)[0]
                    reason = "Varias en otras zonas: " + ", ".join(sorted(conocidas))
                    objects_out.append(_entry(handle, obj, cls, True, reason))
                else:
                    # Solo se conoce 'ignore' para este objeto en otras zonas.
                    objects_out.append(_entry(handle, obj, "ignore", False, REASON_SAME))
            else:
                classification = "dynamic" if obj.type_name == "Active" else "static_solid"
                objects_out.append(_entry(handle, obj, classification, True, REASON_NEW))
        result["frames"][str(index)] = {
            "frame_index": frame.index,
            "frame_name": frame.name,
            "objects": objects_out,
        }
    return result


def load_known(carpeta: str | Path) -> dict[tuple[int, str], set[str]]:
    """Leer todos los ``*_collision_objects.json`` de una carpeta.

    Devuelve ``{(handle, nombre): {clasificaciones usadas}}``.
    """
    known: dict[tuple[int, str], set[str]] = {}
    folder = Path(carpeta)
    for path in sorted(folder.glob("*_collision_objects.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        for frame_data in data.get("frames", {}).values():
            for obj in frame_data.get("objects", []):
                key = (int(obj["handle"]), obj["name"])
                known.setdefault(key, set()).add(obj["classification"])
    return known


def count_doubtful(result: dict[str, Any]) -> int:
    return sum(1 for frame in result["frames"].values() for obj in frame["objects"] if obj["doubtful"])


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Borrador automático de clasificación de colisión de una zona.")
    parser.add_argument("mfa", type=Path, help="Ruta al archivo .mfa")
    parser.add_argument("--frames", required=True, help="Índices de frame separados por comas, ej. 19,20")
    parser.add_argument("--out", type=Path, required=True, help="Archivo JSON de salida")
    args = parser.parse_args(argv)

    out_path = args.out
    if out_path.exists():
        print(f"El archivo ya existe y no se sobrescribe: {out_path}")
        return 0

    frame_indices = [int(x.strip()) for x in args.frames.split(",") if x.strip()]
    frames: dict[int, mfa_reader.FrameData] = {}
    sizes: dict[int, tuple[int, int]] = {}
    with mfa_reader.MFAReader(args.mfa) as mfa:
        for idx in frame_indices:
            frame = mfa.read_frame(idx)
            frames[idx] = frame
            sizes[idx] = (frame.width, frame.height)

    known = load_known(SCRIPT_DIR)
    result = draft(frames, known, sizes)

    out_path.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"Borrador escrito en {out_path}")
    print(f"Objetos dudosos: {count_doubtful(result)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
