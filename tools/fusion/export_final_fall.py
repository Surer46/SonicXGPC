"""Export layouts, visual previews, and Final Fall assets from an extracted .mfa.

Reuses tools/fusion/mfa_reader.py without loading all images into memory at once.

Usage:
    python -I tools/fusion/export_final_fall.py ^
      --mfa "C:\\...\\SonicXGClassic-compressed 16by9ONLY.mfa" ^
      --images "C:\\...\\Images" ^
      --decompiled-out "C:\\ProyectosNE\\SXGPC\\decompiled" ^
      --assets-out "port/assets/final_fall/images"
"""

from __future__ import annotations

import argparse
import functools
import json
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import mfa_reader  # noqa: E402

# Color legends (RGB)
OBSTACLE_COLORS: dict[tuple[str, str | None], tuple[int, int, int]] = {
    ("solid", "fine"): (0, 220, 80),       # Bright green
    ("solid", "box"): (0, 180, 255),       # Cyan
    ("platform", "fine"): (255, 220, 0),   # Yellow
    ("platform", "box"): (255, 180, 0),    # Amber
    ("ladder", "fine"): (255, 0, 220),     # Magenta
    ("ladder", "box"): (200, 0, 255),      # Purple
    ("transparent", "fine"): (255, 110, 0),
    ("transparent", "box"): (255, 80, 0),
}

ACTIVE_OUTLINE_DEFAULT = (255, 48, 48)     # Red
ACTIVE_OUTLINE_LAYER_A = (0, 140, 255)     # Blue (Qualifier 17 / Layer 0)
ACTIVE_OUTLINE_LAYER_B = (255, 0, 255)     # Magenta (Qualifier 18 / Layer 1)
ACTIVE_OUTLINE_SWITCHER = (255, 255, 0)    # Yellow (LayerChange_*)


def _find_final_fall_indices(mfa: mfa_reader.MFAReader) -> dict[str, int]:
    found: dict[str, int] = {}
    for summary in mfa.get_frame_summaries():
        name = summary["name"]
        if name == "Final Fall Act 1":
            found["act1"] = summary["index"]
        elif name == "Final Fall Act 2":
            found["act2"] = summary["index"]
    if "act1" not in found or "act2" not in found:
        raise RuntimeError(f"Could not find both Final Fall acts; found={found}")
    return found


def _paste_clipped(canvas: Image.Image, sprite: Image.Image, x: int, y: int) -> None:
    cw, ch = canvas.size
    sw, sh = sprite.size
    if x >= cw or y >= ch or x + sw <= 0 or y + sh <= 0:
        return
    sx0 = max(0, -x)
    sy0 = max(0, -y)
    sx1 = min(sw, cw - x)
    sy1 = min(sh, ch - y)
    dx = max(0, x)
    dy = max(0, y)
    crop = sprite if (sx0 == 0 and sy0 == 0 and sx1 == sw and sy1 == sh) else sprite.crop((sx0, sy0, sx1, sy1))
    canvas.paste(crop, (dx, dy), crop)


def _paste_solid_mask_clipped(
    canvas: Image.Image, sprite: Image.Image, x: int, y: int, color: tuple[int, int, int]
) -> None:
    cw, ch = canvas.size
    sw, sh = sprite.size
    if x >= cw or y >= ch or x + sw <= 0 or y + sh <= 0:
        return
    sx0 = max(0, -x)
    sy0 = max(0, -y)
    sx1 = min(sw, cw - x)
    sy1 = min(sh, ch - y)
    dx = max(0, x)
    dy = max(0, y)
    crop = sprite if (sx0 == 0 and sy0 == 0 and sx1 == sw and sy1 == sh) else sprite.crop((sx0, sy0, sx1, sy1))
    alpha = crop.getchannel("A")
    # Any pixel with alpha > 0 is solid in Fusion fine collision
    mask = alpha.point(lambda a: 255 if a > 0 else 0)
    canvas.paste(color, (dx, dy, dx + (sx1 - sx0), dy + (sy1 - sy0)), mask)


def _draw_quick_backdrop(
    canvas: Image.Image,
    x: int,
    y: int,
    obj: mfa_reader.ObjectItem,
    get_img: Any,
    obstacle_color: tuple[int, int, int] | None = None,
) -> None:
    raw_w = int(obj.extra.get("width", 0))
    raw_h = int(obj.extra.get("height", 0))
    if raw_w < 0:
        x += raw_w
        raw_w = -raw_w
    if raw_h < 0:
        y += raw_h
        raw_h = -raw_h
    if raw_w <= 0 or raw_h <= 0:
        return

    cw, ch = canvas.size
    rx0 = max(0, x)
    ry0 = max(0, y)
    rx1 = min(cw, x + raw_w)
    ry1 = min(ch, y + raw_h)
    if rx0 >= rx1 or ry0 >= ry1:
        return

    if obstacle_color is not None:
        if obj.collision_type == "box" or not obj.images:
            draw = ImageDraw.Draw(canvas)
            draw.rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=obstacle_color)
            return
        tile = get_img(obj.images[0])
        tw, th = tile.size
        if tw <= 0 or th <= 0:
            return
        for ty in range(y, y + raw_h, th):
            if ty >= ry1 or ty + th <= ry0:
                continue
            for tx in range(x, x + raw_w, tw):
                if tx >= rx1 or tx + tw <= rx0:
                    continue
                clip_x0 = max(rx0, tx)
                clip_y0 = max(ry0, ty)
                clip_x1 = min(rx1, tx + tw)
                clip_y1 = min(ry1, ty + th)
                sub = tile.crop((clip_x0 - tx, clip_y0 - ty, clip_x1 - tx, clip_y1 - ty))
                _paste_solid_mask_clipped(canvas, sub, clip_x0, clip_y0, obstacle_color)
        return

    fill_type = obj.extra.get("fill_type", 0)
    if fill_type == 3 and obj.images:
        tile = get_img(obj.images[0])
        tw, th = tile.size
        if tw <= 0 or th <= 0:
            return
        for ty in range(y, y + raw_h, th):
            if ty >= ry1 or ty + th <= ry0:
                continue
            for tx in range(x, x + raw_w, tw):
                if tx >= rx1 or tx + tw <= rx0:
                    continue
                clip_x0 = max(rx0, tx)
                clip_y0 = max(ry0, ty)
                clip_x1 = min(rx1, tx + tw)
                clip_y1 = min(ry1, ty + th)
                sub = tile.crop((clip_x0 - tx, clip_y0 - ty, clip_x1 - tx, clip_y1 - ty))
                canvas.paste(sub, (clip_x0, clip_y0), sub)
    elif fill_type in (1, 2):
        c1 = obj.extra.get("color1", [128, 128, 128, 255])
        draw = ImageDraw.Draw(canvas)
        draw.rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=(c1[0], c1[1], c1[2]))


def render_frame_previews(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    images_dir: Path | None,
    visual_out: Path,
    obstacles_out: Path,
) -> dict[str, Any]:
    """Render 1:1 visual preview and obstacle mask preview for a frame."""

    @functools.lru_cache(maxsize=256)
    def get_img(handle: int) -> Image.Image:
        if images_dir is not None:
            p = images_dir / f"{handle}.png"
            if p.exists():
                with Image.open(p) as im:
                    return im.convert("RGBA")
        return mfa.decode_image(handle)

    bg = tuple(frame.background_color[:3])
    vis_canvas = Image.new("RGB", (frame.width, frame.height), bg)
    obs_canvas = Image.new("RGB", (frame.width, frame.height), (0, 0, 0))
    vis_draw = ImageDraw.Draw(vis_canvas)
    obs_draw = ImageDraw.Draw(obs_canvas)

    # Group instances by layer preserving original instance order inside each layer
    by_layer: dict[int, list[mfa_reader.InstanceInfo]] = {}
    for inst in frame.instances:
        by_layer.setdefault(inst.layer, []).append(inst)

    drawn_counts = {"backdrop": 0, "quick_backdrop": 0, "active": 0, "obstacles": 0}

    for layer_idx in sorted(by_layer.keys()):
        for inst in by_layer[layer_idx]:
            obj = frame.objects.get(inst.handle)
            if obj is None:
                continue

            if obj.type_id == 0:  # Quick Backdrop
                _draw_quick_backdrop(vis_canvas, inst.x, inst.y, obj, get_img, obstacle_color=None)
                drawn_counts["quick_backdrop"] += 1
                if obj.obstacle_type and obj.obstacle_type != "none":
                    col = OBSTACLE_COLORS.get((obj.obstacle_type, obj.collision_type), (255, 128, 0))
                    _draw_quick_backdrop(obs_canvas, inst.x, inst.y, obj, get_img, obstacle_color=col)
                    drawn_counts["obstacles"] += 1

            elif obj.type_id == 1:  # Backdrop (top-left at inst.x, inst.y in Fusion)
                if not obj.images:
                    continue
                sprite = get_img(obj.images[0])
                _paste_clipped(vis_canvas, sprite, inst.x, inst.y)
                drawn_counts["backdrop"] += 1
                if obj.obstacle_type and obj.obstacle_type != "none":
                    col = OBSTACLE_COLORS.get((obj.obstacle_type, obj.collision_type), (255, 128, 0))
                    if obj.collision_type == "box":
                        x0 = max(0, inst.x)
                        y0 = max(0, inst.y)
                        x1 = min(frame.width, inst.x + sprite.width)
                        y1 = min(frame.height, inst.y + sprite.height)
                        if x0 < x1 and y0 < y1:
                            obs_draw.rectangle([x0, y0, x1 - 1, y1 - 1], fill=col)
                    else:
                        _paste_solid_mask_clipped(obs_canvas, sprite, inst.x, inst.y, col)
                    drawn_counts["obstacles"] += 1

            elif obj.type_id == 2:  # Active (inst.x, inst.y is hotspot)
                if obj.images:
                    ih = obj.images[0]
                    ie = mfa.images[ih]
                    dx = inst.x - ie.hotspot_x
                    dy = inst.y - ie.hotspot_y
                    sw, sh = ie.width, ie.height
                    if dx < frame.width and dy < frame.height and dx + sw > 0 and dy + sh > 0:
                        sprite = get_img(ih)
                        _paste_clipped(vis_canvas, sprite, dx, dy)
                        if 17 in obj.qualifiers:
                            outline = ACTIVE_OUTLINE_LAYER_A
                        elif 18 in obj.qualifiers:
                            outline = ACTIVE_OUTLINE_LAYER_B
                        elif "layerchange" in obj.name.lower():
                            outline = ACTIVE_OUTLINE_SWITCHER
                        else:
                            outline = ACTIVE_OUTLINE_DEFAULT
                        x0 = max(0, dx)
                        y0 = max(0, dy)
                        x1 = min(frame.width - 1, dx + sw - 1)
                        y1 = min(frame.height - 1, dy + sh - 1)
                        if x0 <= x1 and y0 <= y1:
                            vis_draw.rectangle([x0, y0, x1, y1], outline=outline, width=1)
                        drawn_counts["active"] += 1
                else:
                    if 0 <= inst.x < frame.width and 0 <= inst.y < frame.height:
                        vis_draw.rectangle(
                            [inst.x, inst.y, min(frame.width - 1, inst.x + 15), min(frame.height - 1, inst.y + 15)],
                            outline=ACTIVE_OUTLINE_DEFAULT,
                            width=1,
                        )
                        drawn_counts["active"] += 1

    visual_out.parent.mkdir(parents=True, exist_ok=True)
    obstacles_out.parent.mkdir(parents=True, exist_ok=True)
    vis_canvas.save(visual_out, format="PNG", optimize=True)
    obs_canvas.save(obstacles_out, format="PNG", optimize=True)
    get_img.cache_clear()
    return {
        "visual_size": vis_canvas.size,
        "obstacles_size": obs_canvas.size,
        "drawn_counts": drawn_counts,
    }


def render_frame_visual_scaled(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    images_dir: Path | None,
    scale: int = 8,
) -> Image.Image:
    """Render a reduced 1/scale visual preview (backdrops and static actives) without 1:1 allocation."""
    if scale < 1:
        raise ValueError(f"scale must be >= 1, got {scale}")

    cw = max(1, (frame.width + scale - 1) // scale)
    ch = max(1, (frame.height + scale - 1) // scale)

    @functools.lru_cache(maxsize=256)
    def get_scaled_img(handle: int) -> Image.Image:
        if images_dir is not None:
            p = images_dir / f"{handle}.png"
            if p.exists():
                with Image.open(p) as im:
                    rgba = im.convert("RGBA")
            else:
                rgba = mfa.decode_image(handle)
        else:
            rgba = mfa.decode_image(handle)
        if scale == 1:
            return rgba
        sw = max(1, (rgba.width + scale // 2) // scale)
        sh = max(1, (rgba.height + scale // 2) // scale)
        return rgba.resize((sw, sh), Image.Resampling.BOX)

    bg = tuple(frame.background_color[:3])
    canvas = Image.new("RGB", (cw, ch), bg)
    draw = ImageDraw.Draw(canvas)

    by_layer: dict[int, list[mfa_reader.InstanceInfo]] = {}
    for inst in frame.instances:
        by_layer.setdefault(inst.layer, []).append(inst)

    for layer_idx in sorted(by_layer.keys()):
        for inst in by_layer[layer_idx]:
            obj = frame.objects.get(inst.handle)
            if obj is None:
                continue

            if obj.type_id == 0:  # Quick Backdrop
                raw_w = int(obj.extra.get("width", 0))
                raw_h = int(obj.extra.get("height", 0))
                qx, qy = inst.x, inst.y
                if raw_w < 0:
                    qx += raw_w
                    raw_w = -raw_w
                if raw_h < 0:
                    qy += raw_h
                    raw_h = -raw_h
                if raw_w <= 0 or raw_h <= 0:
                    continue
                rx0 = max(0, qx // scale)
                ry0 = max(0, qy // scale)
                rx1 = min(cw, (qx + raw_w + scale - 1) // scale)
                ry1 = min(ch, (qy + raw_h + scale - 1) // scale)
                if rx0 >= rx1 or ry0 >= ry1:
                    continue
                fill_type = obj.extra.get("fill_type", 0)
                if fill_type == 3 and obj.images:
                    tile = get_scaled_img(obj.images[0])
                    tw, th = tile.size
                    if tw > 0 and th > 0:
                        for ty in range(qy // scale, (qy + raw_h + scale - 1) // scale, th):
                            if ty >= ry1 or ty + th <= ry0:
                                continue
                            for tx in range(qx // scale, (qx + raw_w + scale - 1) // scale, tw):
                                if tx >= rx1 or tx + tw <= rx0:
                                    continue
                                cx0, cy0 = max(rx0, tx), max(ry0, ty)
                                cx1, cy1 = min(rx1, tx + tw), min(ry1, ty + th)
                                sub = tile.crop((cx0 - tx, cy0 - ty, cx1 - tx, cy1 - ty))
                                canvas.paste(sub, (cx0, cy0), sub)
                elif fill_type in (1, 2):
                    c1 = obj.extra.get("color1", [128, 128, 128, 255])
                    draw.rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=(c1[0], c1[1], c1[2]))

            elif obj.type_id == 1:  # Backdrop
                if not obj.images:
                    continue
                ie = mfa.images.get(obj.images[0])
                if ie is None:
                    continue
                if inst.x >= frame.width or inst.y >= frame.height or inst.x + ie.width <= 0 or inst.y + ie.height <= 0:
                    continue
                sprite = get_scaled_img(obj.images[0])
                _paste_clipped(canvas, sprite, inst.x // scale, inst.y // scale)

            elif obj.type_id == 2:  # Active (static preview: first animation frame)
                if not obj.images:
                    continue
                # Skip invisible runtime-only controller/sensor actives if offscreen
                ih = obj.images[0]
                ie = mfa.images.get(ih)
                if ie is None:
                    continue
                dx = inst.x - ie.hotspot_x
                dy = inst.y - ie.hotspot_y
                if dx >= frame.width or dy >= frame.height or dx + ie.width <= 0 or dy + ie.height <= 0:
                    continue
                # Skip hidden-at-start actives (object_flags bit 3 == 0x08 is NOT visible? Wait: keep same as B2!)
                sprite = get_scaled_img(ih)
                _paste_clipped(canvas, sprite, dx // scale, dy // scale)

    get_scaled_img.cache_clear()
    return canvas


def export_final_fall_assets(
    mfa: mfa_reader.MFAReader,
    frames: list[mfa_reader.FrameData],
    images_dir: Path,
    assets_out_dir: Path,
) -> dict[str, Any]:
    """Copy PNGs used by Final Fall instances and write manifest.json."""
    # Imported here because export_layout imports this module.
    import export_layout

    assets_out_dir.mkdir(parents=True, exist_ok=True)
    handle_usage: dict[int, list[dict[str, Any]]] = {}
    seen_pairs: set[tuple[int, int, int]] = set()

    for frame in frames:
        used_obj_handles = {inst.handle for inst in frame.instances}
        for oh in sorted(used_obj_handles):
            obj = frame.objects[oh]
            image_handles = list(obj.images)
            # KcBoxB keeps its image handle in the extension data, not in obj.images
            if obj.extra.get("extension_name") == "KcBoxB":
                box_image = export_layout.decode_kcboxb(obj.extra["extension_data_raw"])["image"]
                if box_image in mfa.images:
                    image_handles.append(box_image)
            for ih in image_handles:
                key = (ih, frame.index, oh)
                if key in seen_pairs:
                    continue
                seen_pairs.add(key)
                handle_usage.setdefault(ih, []).append(
                    {
                        "frame_index": frame.index,
                        "frame_name": frame.name,
                        "object_handle": oh,
                        "object_name": obj.name,
                        "object_type": obj.type_name,
                    }
                )

    manifest_images: dict[str, Any] = {}
    total_bytes = 0
    for ih in sorted(handle_usage.keys()):
        ie = mfa.get_image_info(ih)
        src = images_dir / f"{ih}.png"
        dst = assets_out_dir / f"{ih}.png"
        if src.exists():
            shutil.copy2(src, dst)
        else:
            img = mfa.decode_image(ih)
            img.save(dst, format="PNG")
        total_bytes += dst.stat().st_size
        manifest_images[str(ih)] = {
            "width": ie.width,
            "height": ie.height,
            "hotspot": [ie.hotspot_x, ie.hotspot_y],
            "action_point": [ie.action_x, ie.action_y],
            "objects": handle_usage[ih],
        }

    manifest = {
        "source": {
            "mfa": mfa.path.name,
            "frames": [{"index": f.index, "name": f.name} for f in frames],
            "exporter": "tools/fusion/export_final_fall.py",
        },
        "image_count": len(manifest_images),
        "images": manifest_images,
    }
    manifest_path = assets_out_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    return {
        "copied_count": len(manifest_images),
        "total_bytes": total_bytes,
        "manifest_path": str(manifest_path),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export Final Fall layouts, previews, and assets")
    parser.add_argument("--mfa", type=Path, required=True, help="Path to extracted .mfa")
    parser.add_argument("--images", type=Path, required=True, help="Path to DUMP/Images directory")
    parser.add_argument("--decompiled-out", type=Path, required=True, help="Output directory for layouts and previews")
    parser.add_argument("--assets-out", type=Path, required=True, help="Output directory for port/assets/final_fall/images")
    args = parser.parse_args(argv)

    with mfa_reader.MFAReader(args.mfa) as mfa:
        indices = _find_final_fall_indices(mfa)
        print(f"Found Final Fall frames: {indices}")

        frames_data: list[mfa_reader.FrameData] = []
        for tag, fi in [("act1", indices["act1"]), ("act2", indices["act2"])]:
            layout = mfa.build_frame_layout(fi)
            layout_path = args.decompiled_out / f"final_fall_{tag}_layout.json"
            layout_path.parent.mkdir(parents=True, exist_ok=True)
            layout_path.write_text(
                json.dumps(layout, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
                newline="\n",
            )
            print(
                f"Wrote {layout_path} (objects={len(layout['objects'])}, "
                f"instances={len(layout['instances'])}, size={layout_path.stat().st_size:,} B)"
            )

            fr = mfa.read_frame(fi)
            frames_data.append(fr)
            vis_path = args.decompiled_out / "previews" / f"final_fall_{tag}.png"
            obs_path = args.decompiled_out / "previews" / f"final_fall_{tag}_obstaculos.png"
            stats = render_frame_previews(mfa, fr, args.images, vis_path, obs_path)
            print(
                f"Rendered {vis_path.name} ({stats['visual_size']}, {vis_path.stat().st_size:,} B) and "
                f"{obs_path.name} ({stats['obstacles_size']}, {obs_path.stat().st_size:,} B) | {stats['drawn_counts']}"
            )

        asset_stats = export_final_fall_assets(mfa, frames_data, args.images, args.assets_out)
        print(
            f"Exported {asset_stats['copied_count']} images "
            f"({asset_stats['total_bytes'] / (1024 * 1024):.2f} MB) + {asset_stats['manifest_path']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
