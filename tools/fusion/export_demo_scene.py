"""Export one scene frame to images/ + escena.json, from the demo or the complete game.

The demo source is the Multimedia Fusion 2 runtime ``.exe`` of the 2007 demo and
is read with ``tools/fusion/demo_reader.py``. The complete game source is the
extracted ``.mfa`` and is delegated to ``tools/fusion/export_scene.py`` so both
sources produce the same ``escena.json`` schema.

Deterministic: the same input produces byte-identical output on every run.

Usage (from worktree root):
    python -I -B tools/fusion/export_demo_scene.py "<demo.exe>" 10 port/assets/angel_island_destruction/demo
    python -I -B tools/fusion/export_demo_scene.py "<completa.mfa>" 53 port/assets/angel_island_destruction/completa
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import demo_reader  # noqa: E402
import export_scene  # noqa: E402
import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1


def _demo_objects_for_frame(reader: demo_reader.DemoReader, frame: demo_reader.RuntimeFrame) -> set[int]:
    """Object indices used by instances or by any event clause of the frame."""
    used = set(frame.object_indices())
    clauses = [c for e in frame.events for c in e.conditions] + [
        c for e in frame.events for c in e.actions
    ]
    for clause in clauses:
        if clause.object_type >= 0:
            used.add(clause.object_info)
        for param in clause.params:
            value = param.value
            if isinstance(value, dict):
                for key in ("object_info", "create_object_info", "shoot_object_info"):
                    if key in value:
                        used.add(int(value[key]))
    return used


def build_demo_scene_document(
    reader: demo_reader.DemoReader, frame_index: int
) -> tuple[dict[str, Any], list[int]]:
    """Build the escena.json document for a demo frame (same schema as export_scene)."""
    frame = reader.get_frame(frame_index)
    notes: list[str] = [
        "Fuente: runtime MMF2 de la demo de 2007 (PAME), no el .mfa.",
        "El runtime no guarda nombres de capa: se emite una sola capa logica "
        "con las instancias en orden de creacion.",
    ]
    objects_out: dict[str, Any] = {}
    used_images: set[int] = set()
    for index in sorted(_demo_objects_for_frame(reader, frame)):
        obj = reader.objects.get(index)
        if obj is None:
            notes.append(f"Instancia o evento referencia el objeto {index}, ausente de FrameItems.")
            continue
        valid_images = [int(h) for h in obj.image_handles if int(h) in reader.images]
        if len(valid_images) != len(obj.image_handles):
            missing = [int(h) for h in obj.image_handles if int(h) not in reader.images]
            notes.append(
                f"Objeto {index} ({obj.name!r}) referencia imagenes fuera del banco: {missing}."
            )
        used_images.update(valid_images)
        animaciones: list[dict[str, Any]] = []
        for anim in obj.animations:
            direcciones = [
                {
                    "direccion": int(d["direction"]),
                    "velocidad_min": int(d["min_speed"]),
                    "velocidad_max": int(d["max_speed"]),
                    "repeticion": int(d["repeat"]),
                    "cuadro_retorno": int(d["repeat_frame"]),
                    "imagenes": [int(h) for h in d["frames"]],
                }
                for d in anim["directions"]
            ]
            animaciones.append(
                {
                    "indice": int(anim["index"]),
                    "nombre": str(anim["name"]),
                    "direcciones": direcciones,
                }
            )
        objects_out[str(index)] = {
            "nombre": obj.name,
            "tipo": obj.type_name,
            "tinta": int(obj.ink_effect),
            "tinta_param": int(obj.ink_param),
            "opacidad": export_scene._opacity(int(obj.ink_effect), int(obj.ink_param)),
            "transparente": bool(obj.transparent),
            "transicion_entrada": None,
            "transicion_salida": None,
            "valores_alterables": [],
            "animaciones": animaciones,
            "imagenes": valid_images,
        }

    images_meta: dict[str, Any] = {}
    image_handles = sorted(used_images)
    for handle in image_handles:
        info = reader.get_image_info(handle)
        images_meta[str(handle)] = {
            "archivo": f"images/{handle}.png",
            "ancho": int(info.width),
            "alto": int(info.height),
            "hotspot": [int(info.hotspot_x), int(info.hotspot_y)],
            "action_point": [int(info.action_x), int(info.action_y)],
        }

    layers = [
        {
            "indice": 0,
            "nombre": "Layer 1",
            "flags": 0,
            "desplazamiento": [1.0, 1.0],
        }
    ]
    instances = [inst.to_scene_dict() for inst in frame.instances]
    document = {
        "schema_version": SCHEMA_VERSION,
        "nombre": frame.name,
        "tamano": {"ancho": frame.width, "alto": frame.height},
        "color_fondo": [int(c) for c in frame.background_color[:3]],
        "capas": layers,
        "imagenes": images_meta,
        "objetos": objects_out,
        "instancias": instances,
        "notes": notes,
    }
    return document, image_handles


def export_demo_scene(
    reader: demo_reader.DemoReader, frame_index: int, out_dir: Path
) -> dict[str, Any]:
    """Write escena.json (and images/, when there are any) for one demo frame."""
    out_dir = Path(out_dir)
    document, image_handles = build_demo_scene_document(reader, frame_index)

    images_dir = out_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)
    expected_pngs = {f"{handle}.png" for handle in image_handles}
    for path in sorted(images_dir.iterdir()):
        if path.is_file() and path.name not in expected_pngs:
            path.unlink()
    for handle in image_handles:
        image = reader.decode_image(handle)
        image.save(images_dir / f"{handle}.png", format="PNG", compress_level=9, optimize=False)

    out_dir.mkdir(parents=True, exist_ok=True)
    json_bytes = (json.dumps(document, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    scene_path = out_dir / "escena.json"
    scene_path.write_bytes(json_bytes)
    return {
        "escena": str(scene_path),
        "objects": len(document["objetos"]),
        "instances": len(document["instancias"]),
        "images": len(image_handles),
        "notes": len(document["notes"]),
    }


def export_frame(
    source: Path,
    frame_selector: int | str,
    out_dir: Path,
    pame_offset: int | None = None,
) -> dict[str, Any]:
    """Dispatch on the source extension: runtime .exe -> demo, .mfa -> complete."""
    source = Path(source)
    if source.suffix.lower() == ".exe":
        with demo_reader.DemoReader(source, pame_offset=pame_offset) as demo:
            if isinstance(frame_selector, str):
                frame = demo.find_frame(frame_selector)
            else:
                frame = demo.get_frame(frame_selector)
            return export_demo_scene(demo, frame.index, out_dir)
    if source.suffix.lower() in (".mfa", ".mfu2"):
        with mfa_reader.MFAReader(source) as mfa:
            if isinstance(frame_selector, str):
                matches = [f["index"] for f in mfa.get_frame_summaries() if f["name"] == frame_selector]
                if not matches:
                    raise KeyError(f"No hay frame {frame_selector!r} en {source.name}")
                frame_index = matches[0]
            else:
                frame_index = frame_selector
            return export_scene.export_scene(mfa, frame_index, out_dir)
    raise ValueError(f"Fuente no soportada: {source}")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export a scene frame (.exe demo or .mfa complete) to images/ and escena.json."
    )
    parser.add_argument("fuente", type=Path, help="Runtime .exe of the demo or extracted .mfa")
    parser.add_argument("frame", help="0-based frame index or exact frame name")
    parser.add_argument("out_dir", type=Path, help="Output scene directory")
    parser.add_argument(
        "--pame-offset",
        type=int,
        default=None,
        help="Force the PAME offset instead of searching for it",
    )
    return parser.parse_args(argv)


def _parse_frame_selector(text: str) -> int | str:
    try:
        return int(text)
    except ValueError:
        return text


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    stats = export_frame(
        args.fuente,
        _parse_frame_selector(args.frame),
        args.out_dir,
        pame_offset=args.pame_offset,
    )
    print(
        f"Wrote {stats['escena']} | objects={stats['objects']}, "
        f"instances={stats['instances']}, images={stats['images']}, notes={stats['notes']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
