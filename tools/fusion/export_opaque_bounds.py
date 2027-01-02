"""Export the opaque rectangle of every image the player drawing has to measure (A583).

The game reads port/assets/opaque_bounds.json while loading instead of asking the
GPU for the image (Texture2D.get_image) the first time an animation is shown.

Usage:
    python -I tools/fusion/export_opaque_bounds.py
    python -I tools/fusion/export_opaque_bounds.py --port-dir port --out <file>

Output (keys are res:// paths):
    images:  path -> [x, y, width, height] of the pixels with alpha > 0
             ([0, 0, 0, 0] if there are none), like Image.get_used_rect().
    bottoms: path -> for each column of that rectangle, the lowest row with
             alpha > 0, or -1. Only for the images BoardRest rests on the ground.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

DEFAULT_PORT_DIR = Path(__file__).resolve().parents[2] / "port"
OUTPUT_NAME = "assets/opaque_bounds.json"

SHARED_DIR = "assets/final_fall"
REMAKE_DIR = "assets/sprites_remake"
JUMP_DIR = "assets/jump_style"

# Objects of animations.json (PlayerArt and SuperSkin), plus the Spin Dash dust,
# whose foot line PlayerEffects also measures.
OBJECT_HANDLES = [
    372,  # Sonic
    385,  # Tails
    325,  # Tails' tails
    227,  # Knuckles
    282,  # Super Sonic
    889,  # Super Tails
    899,  # Super Tails' tails
    488,  # Super Knuckles
    344,  # Spin Dash dust
]
# Objects and animations BoardRest uses (SonicSkin.BOARD_GROUND_POSES).
BOARD_HANDLE = 372
BOARD_ANIMATIONS = [33, 34, 35, 36]


def shared_images(port_dir: Path) -> tuple[set[str], set[str]]:
    """Image paths (relative to port/) of the objects, and those of the board."""
    data = json.loads((port_dir / SHARED_DIR / "animations.json").read_text(encoding="utf-8"))
    objects = {int(o["object_handle"]): o for o in data["objects"]}
    images: set[str] = set()
    board: set[str] = set()
    for handle in OBJECT_HANDLES:
        for animation in objects[handle]["animations"]:
            for direction in animation["directions"]:
                paths = [f"{SHARED_DIR}/images/{int(f)}.png" for f in direction["frames"]]
                images.update(paths)
                if handle == BOARD_HANDLE and int(animation["index"]) in BOARD_ANIMATIONS:
                    board.update(paths)
    return images, board


def measure(path: Path) -> tuple[list[int], Image.Image]:
    """Opaque rectangle [x, y, w, h] and the alpha channel."""
    with Image.open(path) as image:
        alpha = image.convert("RGBA").getchannel("A")
    box = alpha.getbbox()
    if box is None:
        return [0, 0, 0, 0], alpha
    return [box[0], box[1], box[2] - box[0], box[3] - box[1]], alpha


def bottom_rows(alpha: Image.Image, rect: list[int]) -> list[int]:
    x0, y0, width, height = rect
    pixels = alpha.load()
    rows: list[int] = []
    for x in range(x0, x0 + width):
        rows.append(next((y for y in range(y0 + height - 1, y0 - 1, -1) if pixels[x, y] > 0), -1))
    return rows


def build(port_dir: Path) -> str:
    images, board = shared_images(port_dir)
    remake = {f"{REMAKE_DIR}/{p.name}" for p in (port_dir / REMAKE_DIR).glob("*.png")}
    jump = {f"{JUMP_DIR}/{p.name}" for p in (port_dir / JUMP_DIR).glob("*.png")}
    images |= remake | jump
    board |= remake
    rects: dict[str, list[int]] = {}
    bottoms: dict[str, list[int]] = {}
    for relative in sorted(images):
        rect, alpha = measure(port_dir / relative)
        rects[f"res://{relative}"] = rect
        if relative in board:
            bottoms[f"res://{relative}"] = bottom_rows(alpha, rect)
    result = {"images": rects, "bottoms": bottoms}
    return json.dumps(result, sort_keys=True, separators=(",", ":")) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--port-dir", type=Path, default=DEFAULT_PORT_DIR)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    out = args.out or args.port_dir / OUTPUT_NAME
    text = build(args.port_dir)
    out.write_bytes(text.encode("utf-8"))
    print(f"{out}: {len(json.loads(text)['images'])} images")


if __name__ == "__main__":
    main()
