"""Tests for tools/fusion/export_hidden_palace.py and port/assets/hidden_palace/.

Checks the exported room data without requiring the .mfa at runtime:
- every cited image exists and matches manifest dimensions;
- collision tables follow the exact Final Fall format;
- player start sits over solid ground;
- all 7 pedestals have top_only collision, match their emerald geometrically,
  and are reachable from the solid floor;
- off-map/other-zone junk and Master Emerald are excluded and documented;
- room audio files exist.

Run from the worktree root:
    python -I -B -m unittest tests/fusion/test_hidden_palace.py -v
"""

from __future__ import annotations

import json
import sys
import unittest
from collections import deque
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
if str(FUSION_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(FUSION_TOOLS_DIR))

import build_collision  # noqa: E402

ASSETS_DIR = REPO_ROOT / "port" / "assets" / "hidden_palace"
COLLISION_JSON = ASSETS_DIR / "collision.json"
LAYOUT_JSON = ASSETS_DIR / "layout.json"
PEDESTALES_JSON = ASSETS_DIR / "pedestales.json"
ANIMATIONS_JSON = ASSETS_DIR / "animations.json"
IMAGES_DIR = ASSETS_DIR / "images"
IMAGES_MANIFEST = IMAGES_DIR / "manifest.json"
AUDIO_JSON = ASSETS_DIR / "audio.json"

MAX_SINGLE_JUMP_PX = 96


def _sample_collision_pixel(
    collision_doc: dict,
    x: int,
    y: int,
    layer: str = "A",
) -> str | None:
    """Return 'full', 'top_only', or None for world pixel (x, y) on the given layer."""
    ts = int(collision_doc["tile_size"])
    cx, cy = x // ts, y // ts
    grid = collision_doc["layers"][layer]
    if cy < 0 or cy >= len(grid) or cx < 0 or cx >= len(grid[0]):
        return None
    tidx = grid[cy][cx]
    if tidx == collision_doc["empty_index"]:
        return None
    tile = collision_doc["tiles"][tidx]
    pixels = build_collision.reconstruct_from_heights(tile["heights"])
    if pixels[y % ts][x % ts]:
        return str(tile["solidity"])
    return None


def _find_floor_y_below(
    collision_doc: dict,
    x: int,
    start_y: int,
    solidity: str = "full",
) -> int | None:
    """Scan downward from start_y at column x for the first pixel of the given solidity."""
    h = int(collision_doc["height_px"])
    for y in range(start_y, h):
        if _sample_collision_pixel(collision_doc, x, y) == solidity:
            return y
    return None


class TestHiddenPalaceAssets(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.collision = json.loads(COLLISION_JSON.read_text(encoding="utf-8"))
        cls.layout = json.loads(LAYOUT_JSON.read_text(encoding="utf-8"))
        cls.pedestales = json.loads(PEDESTALES_JSON.read_text(encoding="utf-8"))
        cls.animations = json.loads(ANIMATIONS_JSON.read_text(encoding="utf-8"))
        cls.manifest = json.loads(IMAGES_MANIFEST.read_text(encoding="utf-8"))
        cls.audio = json.loads(AUDIO_JSON.read_text(encoding="utf-8"))

    def test_all_cited_images_exist_and_match_manifest(self) -> None:
        manifest_images = self.manifest["images"]
        self.assertEqual(self.manifest["image_count"], len(manifest_images))
        self.assertGreater(len(manifest_images), 0)

        cited: set[int] = set()
        for p in self.layout["parallax"]:
            cited.add(int(p["image"]))
        for d in self.layout["decor"]:
            if d["image"] is not None:
                cited.add(int(d["image"]))
        for o in self.layout["objects"]:
            if o["image"] is not None:
                cited.add(int(o["image"]))
        for ped in self.pedestales["pedestales"]:
            cited.add(int(ped["bloque"]["imagen"]))
        for aobj in self.animations["objects"]:
            for anim in aobj["animations"]:
                for direction in anim["directions"]:
                    for fh in direction["frames"]:
                        cited.add(int(fh))

        for handle in sorted(cited):
            key = str(handle)
            self.assertIn(key, manifest_images, f"Image handle {handle} missing from manifest.json")
            entry = manifest_images[key]
            img_path = ASSETS_DIR / entry["file"]
            self.assertTrue(img_path.is_file(), f"Missing PNG file: {img_path}")
            with Image.open(img_path) as im:
                self.assertEqual(im.size, (entry["width"], entry["height"]))

        pngs_on_disk = {p.name for p in IMAGES_DIR.glob("*.png")}
        expected_pngs = {f"{h}.png" for h in cited}
        self.assertEqual(pngs_on_disk, expected_pngs)

    def test_collision_format_matches_final_fall(self) -> None:
        col = self.collision
        self.assertEqual(col["schema_version"], 1)
        self.assertEqual(col["tile_size"], 16)
        self.assertEqual(col["width_px"], 1000)
        self.assertEqual(col["height_px"], 1280)
        self.assertEqual(col["width_cells"], 63)
        self.assertEqual(col["height_cells"], 80)
        self.assertEqual(col["empty_index"], -1)
        self.assertEqual(col["flagged_angle"], 255)
        self.assertGreater(len(col["tiles"]), 0)

        for layer_name in ("A", "B"):
            grid = col["layers"][layer_name]
            self.assertEqual(len(grid), col["height_cells"])
            for row in grid:
                self.assertEqual(len(row), col["width_cells"])

        for idx, tile in enumerate(col["tiles"]):
            self.assertEqual(len(tile["heights"]), 16, f"tile {idx} heights len")
            self.assertEqual(len(tile["widths"]), 16, f"tile {idx} widths len")
            self.assertIn(tile["solidity"], ("full", "top_only"))
            self.assertGreaterEqual(tile["angle"], 0)
            self.assertLessEqual(tile["angle"], 255)

    def test_player_start_is_over_solid_floor(self) -> None:
        ps = self.layout["player_start"]
        self.assertEqual((ps["marker_x"], ps["marker_y"]), (516, 555))
        self.assertEqual((ps["spawn_x"], ps["spawn_y"]), (532, 571))

        # Both marker and spawn sit directly above the solid floor at y=574.
        for label, x, y in (
            ("marker", ps["marker_x"], ps["marker_y"]),
            ("spawn", ps["spawn_x"], ps["spawn_y"]),
        ):
            self.assertIsNone(
                _sample_collision_pixel(self.collision, x, y - 10),
                f"{label} should have open air above ({x}, {y})",
            )
            floor_y = _find_floor_y_below(self.collision, x, y, solidity="full")
            self.assertIsNotNone(floor_y, f"No solid floor found below {label} ({x}, {y})")
            self.assertEqual(floor_y, 574, f"Expected solid floor at y=574 under {label}")

    def test_seven_pedestals_match_emeralds_and_are_reachable_over_floor(self) -> None:
        peds = self.pedestales["pedestales"]
        self.assertEqual(len(peds), 7)
        self.assertEqual([p["fase"] for p in peds], [1, 2, 3, 4, 5, 6, 7])
        self.assertEqual(len({p["color"] for p in peds}), 7)

        # Verify every pedestal block matches its emerald geometrically and sits on top_only tiles above solid ground.
        for ped in peds:
            b = ped["bloque"]
            e = ped["esmeralda"]
            self.assertTrue(ped["coincide_geometria"], f"Phase {ped['fase']} block/emerald mismatch")
            self.assertLessEqual(abs(ped["desfase_x"]), 1)
            self.assertEqual(ped["desfase_y"], 0)
            self.assertEqual(ped["nombre_bloque_equivocado"], ped["fase"] != 1)

            # Top surface of the block must be top_only collision across its center.
            top_y = int(b["y"])
            cx = int(b["centro_x"])
            self.assertEqual(
                _sample_collision_pixel(self.collision, cx, top_y),
                "top_only",
                f"Phase {ped['fase']} block top at ({cx}, {top_y}) is not top_only",
            )
            # Clear air above the pedestal top so the player can land on it.
            for dy in (4, 16, 28):
                self.assertIsNone(
                    _sample_collision_pixel(self.collision, cx, top_y - dy),
                    f"Phase {ped['fase']} blocked above pedestal at ({cx}, {top_y - dy})",
                )
            # Solid floor exists beneath every pedestal.
            floor_y = _find_floor_y_below(self.collision, cx, top_y + int(b["alto"]), solidity="full")
            self.assertIsNotNone(floor_y, f"Phase {ped['fase']} has no solid floor below x={cx}")
            self.assertEqual(floor_y, 574)

            # Emerald center sits on the block bottom line.
            self.assertEqual(int(e["y"]), int(b["base_y"]))

        # Reachability BFS from the solid floor (y=574) using jumps of <= MAX_SINGLE_JUMP_PX.
        # Floor spans x=129..768 at y=574.
        reached: set[int] = set()
        queue: deque[tuple[int, int]] = deque()
        for ped in peds:
            rise_from_floor = 574 - int(ped["bloque"]["y"])
            if 0 < rise_from_floor <= MAX_SINGLE_JUMP_PX:
                reached.add(int(ped["fase"]))
                queue.append((int(ped["bloque"]["centro_x"]), int(ped["bloque"]["y"])))

        while queue:
            ux, uy = queue.popleft()
            for ped in peds:
                fase = int(ped["fase"])
                if fase in reached:
                    continue
                vx = int(ped["bloque"]["centro_x"])
                vy = int(ped["bloque"]["y"])
                dy = uy - vy
                dx = abs(vx - ux)
                if dy <= MAX_SINGLE_JUMP_PX and dx <= 160:
                    reached.add(fase)
                    queue.append((vx, vy))

        self.assertEqual(reached, {1, 2, 3, 4, 5, 6, 7}, f"Unreachable pedestals: {set(range(1, 8)) - reached}")

    def test_junk_and_master_emerald_excluded_and_documented(self) -> None:
        exported_names = {d["object"] for d in self.layout["decor"]} | {
            o["object"] for o in self.layout["objects"]
        }
        skipped_names = {s["object"] for s in self.layout["skipped"]}

        forbidden = {
            "Master Emerald",
            "Boss_MechaSonic",
            "Level_Backdrop_01",
            "Badnik_Crabmeat",
            "Monitor_FlameShield",
            "Gimmick_Screw",
        }
        for name in forbidden:
            self.assertNotIn(name, exported_names, f"{name!r} must not be exported")
            self.assertIn(name, skipped_names, f"{name!r} must be listed in skipped")

        for s in self.layout["skipped"]:
            self.assertTrue(str(s["reason"]).strip(), f"Empty discard reason for {s['object']!r}")

        self.assertEqual(self.layout["camera_anchor"]["x"], 521)
        self.assertEqual(self.layout["camera_anchor"]["y"], -61)

    def test_animations_and_audio_complete(self) -> None:
        anim_by_name = {o["object_name"]: o for o in self.animations["objects"]}
        self.assertEqual(self.animations["summary"]["missing_image_handles"], [])
        self.assertIn("starl 4", anim_by_name)
        self.assertIn("Green Emerald 2", anim_by_name)
        for ped in self.pedestales["pedestales"]:
            em_name = ped["esmeralda"]["nombre_mfa"]
            self.assertIn(em_name, anim_by_name)
            indices = [a["index"] for a in anim_by_name[em_name]["animations"]]
            self.assertIn(0, indices, f"{em_name} missing gray anim 0")
            self.assertIn(1, indices, f"{em_name} missing colored anim 1")

        audio_by_id = {a["id"]: a for a in self.audio["audios"]}
        self.assertEqual(set(audio_by_id), {"hidden_palace", "enterss", "warpring"})
        for aid, entry in audio_by_id.items():
            if entry["origen"] == "port/assets/hidden_palace":
                path = ASSETS_DIR / entry["archivo"]
            else:
                path = REPO_ROOT / entry["archivo"]
            self.assertTrue(path.is_file(), f"Audio {aid!r} file missing: {path}")


if __name__ == "__main__":
    unittest.main()
