"""Deterministic exporter for the Introduction screen (Frame 0) assets.

Reads images and runner animations directly from the read-only Clickteam
Fusion 2.5 .mfa via tools/fusion/mfa_reader.py, splits the retouched
"SONIC XG+" title logo (port/assets/ui/logo/logo_xg.png) into separate
"SONIC" and "XG+" layers with transparency, and writes:

  - <out_dir>/fondo_sega_16x9.png        (handle 7050, 427x240)
  - <out_dir>/fondo_sega_4x3.png         (handle 1449, 320x240)
  - <out_dir>/logo_sega.png              (handle 1450, 123x38)
  - <out_dir>/corredores/<obj>_<h>.png   (Active, Active 2, Active 3; anims 0 & 1)
  - <out_dir>/titulo_sonic.png           ("SONIC" layer from logo_xg.png)
  - <out_dir>/titulo_xg.png              ("XG+" layer from logo_xg.png)
  - <out_dir>/presentacion.json          (piezas, animaciones, logo_titulo)

Optionally copies the two SEGA intro sounds into port/assets/audio/efectos/
and registers them in port/assets/audio/audio.json without duplicating
existing entries (such as 'Titlescreen').

Usage (from worktree root):
    python -I -B tools/fusion/export_intro.py <mfa> port/assets/ui/presentacion \
        --logo-dir port/assets/ui/logo \
        --sounds-dir <carpeta Sounds> \
        --audio-dir port/assets/audio
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import export_audio  # noqa: E402
import export_logo  # noqa: E402
import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1
INTRO_FRAME_INDEX = 0

STATIC_PIECES: dict[str, int] = {
    "fondo_sega_16x9": 7050,
    "fondo_sega_4x3": 1449,
    "logo_sega": 1450,
}

# Frame 0 runner object handles -> normalized key prefix.
RUNNER_OBJECTS: tuple[tuple[int, str, str], ...] = (
    (1, "active", "Active"),
    (7, "active_2", "Active 2"),
    (6, "active_3", "Active 3"),
)

# Animations 0 (heroes) and 1 (villains).
RUNNER_ANIMS: tuple[int, ...] = (0, 1)

# Samples used by Frame 0 events #9 and #10.
INTRO_AUDIO_NAMES: tuple[str, ...] = (
    "sonic 3d blast (...",
    "SEGA!",
)

# Direction codes in Fusion's 32-direction ring.
DIRECTION_LABELS: dict[int, str] = {
    0: "derecha",
    16: "izquierda",
}


def _crop_to_opaque(img: Image.Image) -> tuple[Image.Image, tuple[int, int]]:
    """Crop RGBA image tightly to its opaque bounding box and return (crop, (x0, y0))."""
    bbox = img.getbbox()
    if bbox is None:
        raise ValueError("La imagen recortada no tiene píxeles opacos")
    x0, y0, x1, y1 = bbox
    return img.crop((x0, y0, x1, y1)), (x0, y0)


def split_title_logo(
    orig_568: Image.Image,
    logo_xg_path: Path,
) -> tuple[Image.Image, Image.Image, dict[str, Any]]:
    """Split logo_xg.png into disjoint 'SONIC' and 'XG+' RGBA images.

    Uses export_logo.build_sonic_mask(orig_568) shifted by LOGO_MARGIN_X so
    that pasting both cropped pieces at their respective 'origen' positions
    onto a 171x70 transparent canvas reproduces logo_xg.png pixel-for-pixel.
    """
    logo_xg = Image.open(logo_xg_path).convert("RGBA")
    expected_w = orig_568.width + 2 * export_logo.LOGO_MARGIN_X
    if logo_xg.size != (expected_w, orig_568.height):
        raise ValueError(
            f"Tamaño inesperado de {logo_xg_path.name}: {logo_xg.size}, "
            f"esperado {(expected_w, orig_568.height)}"
        )

    sonic_mask_orig = export_logo.build_sonic_mask(orig_568)
    sonic_mask = {
        (x + export_logo.LOGO_MARGIN_X, y) for (x, y) in sonic_mask_orig
    }

    sonic_full = Image.new("RGBA", logo_xg.size, (0, 0, 0, 0))
    xg_full = Image.new("RGBA", logo_xg.size, (0, 0, 0, 0))

    w, h = logo_xg.size
    for y in range(h):
        for x in range(w):
            px = logo_xg.getpixel((x, y))
            if px[3] == 0:
                continue
            if (x, y) in sonic_mask:
                sonic_full.putpixel((x, y), px)
            else:
                xg_full.putpixel((x, y), px)

    sonic_crop, sonic_origin = _crop_to_opaque(sonic_full)
    xg_crop, xg_origin = _crop_to_opaque(xg_full)

    # Sanity check: exact pixel-for-pixel recomposition.
    rebuilt = Image.new("RGBA", logo_xg.size, (0, 0, 0, 0))
    rebuilt.alpha_composite(xg_crop, xg_origin)
    rebuilt.alpha_composite(sonic_crop, sonic_origin)
    if rebuilt.tobytes() != logo_xg.tobytes():
        raise ValueError("Las capas SONIC y XG+ no recomponen logo_xg.png exactamente")

    logo_meta_path = logo_xg_path.parent / "logo.json"
    logo_hotspot = [85, 35]
    if logo_meta_path.is_file():
        logo_meta = json.loads(logo_meta_path.read_text(encoding="utf-8"))
        logo_hotspot = list(logo_meta["images"]["logo_xg"]["hotspot"])

    info = {
        "base": "port/assets/ui/logo/logo_xg.png",
        "ancho": logo_xg.width,
        "alto": logo_xg.height,
        "hotspot": logo_hotspot,
        "sonic_origen": list(sonic_origin),
        "xg_origen": list(xg_origin),
    }
    return sonic_crop, xg_crop, info


def export_intro_assets(
    mfa_path: Path,
    out_dir: Path,
    logo_dir: Path,
) -> dict[str, Any]:
    """Export static intro images, runner animations, and split title logo."""
    out_dir.mkdir(parents=True, exist_ok=True)
    runners_dir = out_dir / "corredores"
    runners_dir.mkdir(parents=True, exist_ok=True)

    piezas: dict[str, dict[str, Any]] = {}
    animaciones: dict[str, dict[str, Any]] = {}

    with mfa_reader.MFAReader(mfa_path) as mfa:
        # 1. Static pieces (SEGA backgrounds and logo).
        for name, handle in STATIC_PIECES.items():
            img = mfa.decode_image(handle).convert("RGBA")
            if img.width == 0 or img.height == 0:
                raise ValueError(f"Imagen vacía para {name} (handle {handle})")
            info = mfa.get_image_info(handle)
            filename = f"{name}.png"
            export_logo.save_deterministic_png(img, out_dir / filename)
            piezas[name] = {
                "archivo": filename,
                "imagen": handle,
                "ancho": img.width,
                "alto": img.height,
                "hotspot": [info.hotspot_x, info.hotspot_y],
            }

        # 2. Runners (Active, Active 2, Active 3), animations 0 and 1.
        frame = mfa.read_frame(INTRO_FRAME_INDEX)
        exported_runner_handles: dict[tuple[str, int], str] = {}
        for obj_handle, key_prefix, expected_name in RUNNER_OBJECTS:
            obj = frame.objects.get(obj_handle)
            if obj is None or obj.name != expected_name:
                found = None if obj is None else obj.name
                raise ValueError(
                    f"Objeto {obj_handle} en escena {INTRO_FRAME_INDEX}: "
                    f"esperado {expected_name!r}, encontrado {found!r}"
                )
            obj_anims: dict[str, Any] = {}
            for anim_idx in RUNNER_ANIMS:
                anim = (obj.animations or {}).get(anim_idx)
                if anim is None:
                    raise ValueError(
                        f"Falta animación {anim_idx} en {expected_name!r}"
                    )
                dirs_out: dict[str, Any] = {}
                for direction in sorted(
                    anim.get("directions", []), key=lambda d: int(d["direction"])
                ):
                    dir_code = int(direction["direction"])
                    handles = [int(h) for h in direction.get("frames", [])]
                    frame_keys: list[str] = []
                    for h in handles:
                        cache_key = (key_prefix, h)
                        if cache_key not in exported_runner_handles:
                            piece_key = f"{key_prefix}_{h}"
                            img = mfa.decode_image(h).convert("RGBA")
                            info = mfa.get_image_info(h)
                            rel_file = f"corredores/{piece_key}.png"
                            export_logo.save_deterministic_png(img, out_dir / rel_file)
                            piezas[piece_key] = {
                                "archivo": rel_file,
                                "imagen": h,
                                "ancho": img.width,
                                "alto": img.height,
                                "hotspot": [info.hotspot_x, info.hotspot_y],
                            }
                            exported_runner_handles[cache_key] = piece_key
                        frame_keys.append(exported_runner_handles[cache_key])
                    dirs_out[str(dir_code)] = {
                        "direccion": DIRECTION_LABELS.get(dir_code, str(dir_code)),
                        "velocidad_min": int(direction["min_speed"]),
                        "velocidad_max": int(direction["max_speed"]),
                        "repetir": int(direction["repeat"]),
                        "cuadro_repeticion": int(direction["repeat_frame"]),
                        "orden_cuadros": frame_keys,
                        "cuadros": handles,
                    }
                obj_anims[str(anim_idx)] = {
                    "rol": "heroes" if anim_idx == 0 else "villanos",
                    "direcciones": dirs_out,
                }
            animaciones[key_prefix] = {
                "objeto": expected_name,
                "handle_objeto": obj_handle,
                "animaciones": obj_anims,
            }

        # 3. Title logo split ("SONIC" and "XG+").
        orig_568 = mfa.decode_image(export_logo.HANDLE_XG).convert("RGBA")
        logo_xg_path = logo_dir / "logo_xg.png"
        sonic_img, xg_img, logo_info = split_title_logo(orig_568, logo_xg_path)
        export_logo.save_deterministic_png(sonic_img, out_dir / "titulo_sonic.png")
        export_logo.save_deterministic_png(xg_img, out_dir / "titulo_xg.png")

        lx, ly = logo_info["hotspot"]
        sx0, sy0 = logo_info["sonic_origen"]
        xx0, xy0 = logo_info["xg_origen"]
        piezas["titulo_sonic"] = {
            "archivo": "titulo_sonic.png",
            "imagen": export_logo.HANDLE_XG,
            "ancho": sonic_img.width,
            "alto": sonic_img.height,
            "hotspot": [lx - sx0, ly - sy0],
            "origen": [sx0, sy0],
        }
        piezas["titulo_xg"] = {
            "archivo": "titulo_xg.png",
            "imagen": export_logo.HANDLE_XG,
            "ancho": xg_img.width,
            "alto": xg_img.height,
            "hotspot": [lx - xx0, ly - xy0],
            "origen": [xx0, xy0],
        }

    metadata: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "escena_origen": INTRO_FRAME_INDEX,
        "piezas": piezas,
        "animaciones": animaciones,
        "logo_titulo": logo_info,
    }
    json_bytes = (json.dumps(metadata, indent=2, ensure_ascii=False) + "\n").encode(
        "utf-8"
    )
    (out_dir / "presentacion.json").write_bytes(json_bytes)
    return metadata


def export_intro_audio(
    sounds_dir: Path,
    audio_dir: Path,
) -> list[dict[str, Any]]:
    """Copy intro SFX into audio_dir/efectos and merge them into audio.json.

    Preserves all existing entries (e.g., 'Titlescreen') without duplicating.
    """
    audio_json_path = audio_dir / "audio.json"
    if audio_json_path.is_file():
        payload = json.loads(audio_json_path.read_text(encoding="utf-8"))
    else:
        payload = {"schema_version": export_audio.SCHEMA_VERSION, "audios": []}

    existing_by_id: dict[str, dict[str, Any]] = {
        entry["id"]: entry for entry in payload["audios"]
    }
    files_by_stem: dict[str, list[Path]] = {}
    for path in sorted(sounds_dir.iterdir(), key=lambda p: p.name):
        if path.is_file():
            files_by_stem.setdefault(path.stem, []).append(path)

    added: list[dict[str, Any]] = []
    efectos_dir = audio_dir / "efectos"
    efectos_dir.mkdir(parents=True, exist_ok=True)

    for name in INTRO_AUDIO_NAMES:
        sound_id = export_audio.normalize_id(name)
        if sound_id in existing_by_id:
            continue
        candidates = files_by_stem.get(name, [])
        if len(candidates) != 1:
            raise ValueError(
                f"Se esperaba 1 archivo para {name!r} en {sounds_dir}, "
                f"encontrados: {[p.name for p in candidates]}"
            )
        source = candidates[0]
        ext = source.suffix.lower()
        converted = None
        if ext == ".wav":
            converted = export_audio.convert_wav_extensible(
                source.read_bytes(), source.name
            )
        duration_ms, frequency, channels = export_audio.measure_audio(source)
        dest_rel = f"efectos/{sound_id}{ext}"
        dest_path = audio_dir / dest_rel
        if converted is None:
            shutil.copyfile(source, dest_path)
        else:
            dest_path.write_bytes(converted)
        entry = {
            "id": sound_id,
            "archivo": dest_rel,
            "categoria": "efectos",
            "nombre": name,
            "duracion_ms": duration_ms,
            "frecuencia": frequency,
            "canales": channels,
            "escenas": [INTRO_FRAME_INDEX],
        }
        existing_by_id[sound_id] = entry
        added.append(entry)

    payload["audios"] = sorted(existing_by_id.values(), key=lambda e: e["id"])
    json_bytes = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode(
        "utf-8"
    )
    audio_json_path.write_bytes(json_bytes)
    return added


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export Introduction screen (Frame 0) images and audio from .mfa."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument(
        "out_dir",
        type=Path,
        help="Output directory (e.g. port/assets/ui/presentacion)",
    )
    parser.add_argument(
        "--logo-dir",
        type=Path,
        default=Path("port/assets/ui/logo"),
        help="Directory containing logo_xg.png and logo.json",
    )
    parser.add_argument(
        "--sounds-dir",
        type=Path,
        default=None,
        help="Optional path to extracted Sounds folder",
    )
    parser.add_argument(
        "--audio-dir",
        type=Path,
        default=Path("port/assets/audio"),
        help="Target audio asset directory containing audio.json",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    meta = export_intro_assets(args.mfa, args.out_dir, args.logo_dir)
    print(
        f"presentacion: {len(meta['piezas'])} piezas, "
        f"{len(meta['animaciones'])} corredores"
    )
    if args.sounds_dir is not None:
        added = export_intro_audio(args.sounds_dir, args.audio_dir)
        print(f"audio: {len(added)} nuevos ({[e['id'] for e in added]})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
