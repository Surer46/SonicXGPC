"""Export a scene frame from an extracted .mfa: images/ + escena.json.

Deterministic and generic: receives the .mfa, a 0-based frame index, and an
output directory. Reuses tools/fusion/mfa_reader.py, export_animations.py,
export_layout.py, and export_logo.py without copying their parsing logic.

Usage (from worktree root):
    python -I -B tools/fusion/export_scene.py "<path-to-mfa>" <frame_index> <out_dir>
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

import export_animations  # noqa: E402
import export_layout  # noqa: E402
import mfa_reader  # noqa: E402
from export_logo import save_deterministic_png  # noqa: E402

SCHEMA_VERSION = 1


def _is_extension(obj: mfa_reader.ObjectItem) -> bool:
    return obj.type_id not in mfa_reader.OBJECT_TYPE_NAMES


def _extension_image_handles(obj: mfa_reader.ObjectItem) -> list[int]:
    """Return drawing image handles stored inside extension data, if known."""
    if obj.extra.get("extension_name") == "KcBoxB":
        box = export_layout.decode_kcboxb(obj.extra["extension_data_raw"])
        return [int(box["image"])]
    return []


def object_image_handles(obj: mfa_reader.ObjectItem) -> list[int]:
    """All image handles drawn by an object, without duplicates, in reader order."""
    handles = [int(h) for h in obj.images]
    for handle in _extension_image_handles(obj):
        if handle not in handles:
            handles.append(handle)
    return handles


def _opacity(ink_effect: int, ink_effect_param: int) -> float | None:
    """Alpha for semitransparent ink (BLEND n = (128 - n) / 128); None otherwise."""
    if ink_effect == 1:
        return (128 - ink_effect_param) / 128
    if ink_effect == 0:
        return 1.0
    return None


def _scene_animations(obj: mfa_reader.ObjectItem) -> list[dict[str, Any]]:
    if not obj.animations:
        return []
    out: list[dict[str, Any]] = []
    for anim in export_animations._normalize_animations(obj.animations):
        directions: list[dict[str, Any]] = []
        for d in anim["directions"]:
            directions.append(
                {
                    "direccion": int(d["direction"]),
                    "velocidad_min": int(d["min_speed"]),
                    "velocidad_max": int(d["max_speed"]),
                    "repeticion": int(d["repeat"]),
                    "cuadro_retorno": int(d["repeat_frame"]),
                    "imagenes": [int(h) for h in d["frames"]],
                }
            )
        out.append(
            {
                "indice": int(anim["index"]),
                "nombre": str(anim["name"]),
                "direcciones": directions,
            }
        )
    return out


def _alterable_values(obj: mfa_reader.ObjectItem) -> list[int]:
    return [int(v["value"]) for v in obj.extra.get("alterable_values", [])]


def build_scene_document(
    reader: Any,
    frame_index: int,
) -> tuple[dict[str, Any], list[int]]:
    """Build the escena.json document and the sorted list of image handles used."""
    frame = reader.read_frame(frame_index)
    notes: list[str] = []
    objects_out: dict[str, Any] = {}
    used_images: set[int] = set()

    for handle in sorted(frame.objects.keys()):
        obj = frame.objects[handle]
        images = object_image_handles(obj)
        if _is_extension(obj) and not images:
            notes.append(
                f"Extensión sin dibujo excluida de images/: {obj.name!r} "
                f"(handle {handle}, {obj.type_name})."
            )
        used_images.update(images)
        objects_out[str(handle)] = {
            "nombre": obj.name,
            "tipo": obj.type_name,
            "tinta": int(obj.ink_effect),
            "tinta_param": int(obj.ink_effect_param),
            "opacidad": _opacity(int(obj.ink_effect), int(obj.ink_effect_param)),
            "transparente": bool(obj.transparent),
            "transicion_entrada": obj.fade_in,
            "transicion_salida": obj.fade_out,
            "valores_alterables": _alterable_values(obj),
            "animaciones": _scene_animations(obj),
            "imagenes": images,
        }

    missing_instance_objects = sorted(
        {int(inst.handle) for inst in frame.instances} - set(frame.objects.keys())
    )
    if missing_instance_objects:
        notes.append(
            "Instancias con handle de objeto inexistente: "
            + ", ".join(str(h) for h in missing_instance_objects)
            + "."
        )

    images_meta: dict[str, Any] = {}
    for handle in sorted(used_images):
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
            "indice": int(layer.index),
            "nombre": layer.name,
            "flags": int(layer.flags),
            "desplazamiento": [float(layer.scroll_x), float(layer.scroll_y)],
        }
        for layer in frame.layers
    ]
    instances = [
        {
            "x": int(inst.x),
            "y": int(inst.y),
            "capa": int(inst.layer),
            "handle": int(inst.handle),
        }
        for inst in frame.instances
    ]

    document = {
        "schema_version": SCHEMA_VERSION,
        "nombre": frame.name,
        "tamano": {"ancho": int(frame.width), "alto": int(frame.height)},
        "color_fondo": [int(c) for c in frame.background_color[:3]],
        "capas": layers,
        "imagenes": images_meta,
        "objetos": objects_out,
        "instancias": instances,
        "notes": notes,
    }
    return document, sorted(used_images)


def export_scene(reader: Any, frame_index: int, out_dir: Path) -> dict[str, Any]:
    """Export images/<handle>.png and escena.json for one frame under out_dir."""
    out_dir = Path(out_dir)
    document, image_handles = build_scene_document(reader, frame_index)

    images_dir = out_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)
    expected_pngs = {f"{handle}.png" for handle in image_handles}
    for path in sorted(images_dir.iterdir()):
        if not path.is_file():
            continue
        if path.name.endswith(".png") and path.name not in expected_pngs:
            path.unlink()
        elif path.name.endswith(".png.import") and path.name[: -len(".import")] not in expected_pngs:
            path.unlink()

    for handle in image_handles:
        image = reader.decode_image(handle).convert("RGBA")
        save_deterministic_png(image, images_dir / f"{handle}.png")

    json_bytes = (
        json.dumps(document, ensure_ascii=False, indent=2) + "\n"
    ).encode("utf-8")
    scene_path = out_dir / "escena.json"
    scene_path.write_bytes(json_bytes)

    return {
        "escena": str(scene_path),
        "objects": len(document["objetos"]),
        "instances": len(document["instancias"]),
        "images": len(image_handles),
        "notes": len(document["notes"]),
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export a scene frame (.mfa) to images/ and escena.json."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("frame_index", type=int, help="0-based frame index")
    parser.add_argument("out_dir", type=Path, help="Output scene directory")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    with mfa_reader.MFAReader(args.mfa) as mfa:
        stats = export_scene(mfa, args.frame_index, args.out_dir)
    print(
        f"Wrote {stats['escena']} | objects={stats['objects']}, "
        f"instances={stats['instances']}, images={stats['images']}, notes={stats['notes']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
