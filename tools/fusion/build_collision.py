"""Build 16x16 Mega Drive / Sonic Physics Guide collision tables from a Fusion .mfa.

Reuses tools/fusion/mfa_reader.py without duplicating .mfa parsing or loading all
game images into memory at once. Rasterizes full-act collision masks onto 1-bit
bitmaps per layer (A, B) and solidity (full, top_only), slices into 16x16 cells
strip-by-strip, computes signed heights/widths, widths_exact flag, and Mega Drive
clockwise angles, deduplicates tiles, extracts layer switchers, logs empty
unrepresentable cells (columna_*) and approximate-width cells (widths_exact=false)
to docs/colision_revisar.md, and optionally renders visual review/diff PNGs.

Angle calculation (deterministic, reproducible):
- Completely solid cell (all 16 columns == 16): angle = 255 (FLAGGED_ANGLE).
- Exposed surface points are taken from partial columns (0 < |heights[c]| < 16)
  and partial rows (0 < |widths[r]| < 16):
    * Floor (heights[c] > 0): top edge at y = 16 - heights[c], oriented left-to-right.
    * Ceiling (heights[c] < 0): bottom edge at y = -heights[c], oriented right-to-left.
    * Left wall (widths[r] < 0): right edge at x = -widths[r], oriented top-to-bottom.
    * Right wall (widths[r] > 0): left edge at x = 16 - widths[r], oriented bottom-to-top.
  In all cases the tangent vector (tx, ty) in screen coordinates (+x right, +y down)
  keeps solid pixels on its right (outward normal = (ty, -tx)).
- For solidity == "top_only" with at least one positive partial column, the floor
  surface (heights > 0) is always used. Otherwise, the longer set of partial surface
  samples (horizontal vs vertical; horizontal wins ties) defines the line segment
  between its first and last sample points, yielding integer vector (tx, ty) with
  tx, ty in [-15..15].
- For solidity == "full" cells whose own exposed surface is a degenerate corner
  (<= 1 partial column or <= 1 partial row, and fewer than 5 on both axes, e.g.
  1-4 px corner tips or corner notches where single-cell tangents collapse to
  cardinal angles 0/64/128/192), the angle is computed from the connected
  solid/empty pixel boundary in the full layer bitmap within a Chebyshev radius
  of 8 pixels around the cell's exposed surface centroid: summing the oriented
  unit tangents of all solid/empty 4-connected pixel edges yields the exact
  chord vector (tx, ty) across the local 17x17 window (keeping solid on the
  right).
- Mega Drive clockwise angle in 0..255 (matching port/engine/simulation/collision/tile_collision.gd,
  where degrees = (256 - angle) * 1.40625 mod 360):
      angle = int(math.floor(math.atan2(ty, tx) * 128.0 / math.pi + 0.5)) % 256
  By Niven's theorem, tan(q * pi) is rational only at multiples of pi/4 (which yield
  exact integer angles 0, 32, 64, 96, 128, 160, 192, 224), so atan2(ty, tx) * 128 / pi
  never lands on a half-integer for integer (tx, ty) in [-15..15]^2; rounding half-up
  is therefore bit-exact and reproducible across platforms. Angle 255 is reserved
  strictly for FLAGGED_ANGLE (completely full cells).

Usage:
    python -I tools/fusion/build_collision.py build ^
      --mfa "<path.mfa>" --frame-index 9 ^
      --classification tools/fusion/final_fall_collision_objects.json ^
      --out port/assets/final_fall/collision/act1.json

    python -I tools/fusion/build_collision.py build-final-fall ^
      --mfa "<path.mfa>" --images "<DUMP/Images>" ^
      --classification tools/fusion/final_fall_collision_objects.json ^
      --out-dir port/assets/final_fall/collision ^
      --review-md docs/colision_revisar.md ^
      --previews-dir "<decompiled/previews>" ^
      --visual-out-dir "<decompiled/collision>"
"""

from __future__ import annotations

import argparse
from collections import deque
import functools
import json
import math
import re
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import mfa_reader  # noqa: E402
import zones  # noqa: E402

SCHEMA_VERSION = 1
TILE_SIZE = 16
EMPTY_INDEX = -1
FLAGGED_ANGLE = 255
SHORT_SURFACE_MIN_SAMPLES = 5
NEIGHBORHOOD_ANGLE_RADIUS = 8
FLAT_FLOOR_ANGLE_TOLERANCE = 16
WALL_RIGHT_ANGLE = 64   # 0x40 (90 deg, solid on left, right edge of platform)
WALL_LEFT_ANGLE = 192   # 0xC0 (270 deg, solid on right, left edge of platform)
CEILING_ANGLE = 128     # 0x80 (180 deg, flat ceiling)
NOTCH_MAX_GAP = 27      # Sonic is 28 px tall rolled up, so he never fits in a notch
NOTCH_MAX_DEPTH = 32    # deeper gaps are passages
NOTCH_MIN_DEPTH = 6     # shallower: the widest point of a smooth loop curve
NOTCH_MIN_HEIGHT = 4
NOTCH_MIN_PIXELS = 20
NOTCH_BACK_FRACTION = 0.75
LEDGE_MIN_COLUMNS = 5
LEDGE_CLEARANCE = 4
CURVE_LOOKAHEAD_CELLS = 6
CURVE_ANGLE_STEP = 32
FRINGE_MIN_JUMP = 4
FRINGE_MIN_REVERSALS = 3
GENERATOR_ID = "tools/fusion/build_collision.py"
# Opt-in rules, listed under "rules" in a zone's classification JSON.
RULE_NOTCH_KEEPS_FACE = "notch_keeps_opposite_face"
RULE_FILL_POCKETS = "fill_enclosed_pockets"
RULE_FILL_UNDER_THIN = "fill_under_thin_floors"
RULE_EXTEND_NEAR_EDGE = "extend_near_edge"
VALID_RULES = frozenset(
    {RULE_NOTCH_KEEPS_FACE, RULE_FILL_POCKETS, RULE_FILL_UNDER_THIN, RULE_EXTEND_NEAR_EDGE}
)
NEAR_EDGE_GAP = 2
# A pocket where a standing player fits is a playable place and is never filled.
POCKET_PLAYER_WIDTH = 20
POCKET_PLAYER_HEIGHT = 40

COLLISION_QUALIFIERS = frozenset({14, 15, 17, 18})
VALID_CLASSIFICATIONS = frozenset({"static_solid", "static_platform", "dynamic", "ignore"})
VALID_OVERRIDE_LAYERS = frozenset({"A", "B", "AB"})

LAYER_SWITCHER_KINDS: dict[str, str] = {
    "LayerChange_To0": "to_a",
    "LayerChange_To1": "to_b",
    "LayerChange_Switch": "toggle",
}



def _classify_1d_line(bits: list[int] | tuple[int, ...]) -> tuple[int | None, str | None]:
    """Encode a 16-pixel 1D slice into a signed length or return an exact failure reason.

    Returns:
        (0, None) if all empty.
        (16, None) if all solid.
        (+k, None) if solid pixels form one contiguous run touching index 15 (bottom/right).
        (-k, None) if solid pixels form one contiguous run touching index 0 (top/left).
        (None, reason) if not representable:
            - "both_edges_gap": touches both index 0 and index 15 with a gap in between.
            - "floating": single run touching neither index 0 nor index 15.
            - "internal_gap": multiple runs without touching both outer edges.
    """
    total = sum(bits)
    if total == 0:
        return 0, None
    if total == TILE_SIZE:
        return TILE_SIZE, None

    runs: list[tuple[int, int]] = []
    i = 0
    while i < TILE_SIZE:
        if bits[i]:
            j = i
            while j < TILE_SIZE and bits[j]:
                j += 1
            runs.append((i, j))
            i = j
        else:
            i += 1

    if len(runs) == 1:
        start, end = runs[0]
        if start == 0:
            return -(end - start), None
        if end == TILE_SIZE:
            return end - start, None
        return None, "floating"

    if bits[0] and bits[TILE_SIZE - 1]:
        return None, "both_edges_gap"
    return None, "internal_gap"


def _approximate_row_width(bits: list[int] | tuple[int, ...]) -> int:
    """Compute approximate signed width for a 16-pixel row from edge-contiguous runs.

    Contract rule (B3b):
    - Full row (all 16 solid): 16.
    - Let r be the contiguous solid run touching the right edge (index 15),
      and l be the contiguous solid run touching the left edge (index 0).
    - If r == 0 and l == 0 (empty or floating row): 0.
    - If r >= l: +r.
    - If l > r: -l.
    """
    if all(bits):
        return TILE_SIZE
    left_run = 0
    while left_run < TILE_SIZE and bits[left_run]:
        left_run += 1
    right_run = 0
    while right_run < TILE_SIZE and bits[TILE_SIZE - 1 - right_run]:
        right_run += 1
    if right_run == 0 and left_run == 0:
        return 0
    if right_run >= left_run:
        return right_run
    return -left_run


def reconstruct_from_heights(heights: list[int]) -> list[list[int]]:
    """Reconstruct a 16x16 binary pixel grid (row-major [y][x]) from signed heights."""
    if len(heights) != TILE_SIZE:
        raise ValueError(f"Expected {TILE_SIZE} heights, got {len(heights)}")
    grid = [[0] * TILE_SIZE for _ in range(TILE_SIZE)]
    for x, h in enumerate(heights):
        if h == 0:
            continue
        if h == TILE_SIZE:
            for y in range(TILE_SIZE):
                grid[y][x] = 1
        elif 0 < h < TILE_SIZE:
            for y in range(TILE_SIZE - h, TILE_SIZE):
                grid[y][x] = 1
        elif -TILE_SIZE < h < 0:
            for y in range(-h):
                grid[y][x] = 1
        else:
            raise ValueError(f"Invalid height value {h} at column {x}")
    return grid


def reconstruct_from_widths(widths: list[int]) -> list[list[int]]:
    """Reconstruct a 16x16 binary pixel grid (row-major [y][x]) from signed widths."""
    if len(widths) != TILE_SIZE:
        raise ValueError(f"Expected {TILE_SIZE} widths, got {len(widths)}")
    grid = [[0] * TILE_SIZE for _ in range(TILE_SIZE)]
    for y, w in enumerate(widths):
        if w == 0:
            continue
        if w == TILE_SIZE:
            for x in range(TILE_SIZE):
                grid[y][x] = 1
        elif 0 < w < TILE_SIZE:
            for x in range(TILE_SIZE - w, TILE_SIZE):
                grid[y][x] = 1
        elif -TILE_SIZE < w < 0:
            for x in range(-w):
                grid[y][x] = 1
        else:
            raise ValueError(f"Invalid width value {w} at row {y}")
    return grid


def _vector_to_md_angle(tx: int, ty: int) -> int:
    """Convert oriented screen-space tangent (tx, ty) to Mega Drive angle 0..254."""
    if tx == 0 and ty == 0:
        return 0
    raw = math.atan2(ty, tx) * (128.0 / math.pi)
    angle = int(math.floor(raw + 0.5)) % 256
    if angle == FLAGGED_ANGLE:
        return 0
    return angle


def compute_angle(heights: list[int], widths: list[int], solidity: str = "full") -> int:
    """Compute Mega Drive clockwise surface angle (0..255) for a representable tile."""
    if all(h == TILE_SIZE for h in heights):
        return FLAGGED_ANGLE

    pos_h = [(c, TILE_SIZE - heights[c]) for c in range(TILE_SIZE) if 0 < heights[c] < TILE_SIZE]
    neg_h = [(c, -heights[c]) for c in range(TILE_SIZE) if -TILE_SIZE < heights[c] < 0]
    neg_w = [(-widths[r], r) for r in range(TILE_SIZE) if -TILE_SIZE < widths[r] < 0]
    pos_w = [(TILE_SIZE - widths[r], r) for r in range(TILE_SIZE) if 0 < widths[r] < TILE_SIZE]

    # One-way platforms always expose their walkable top surface when present.
    if solidity == "top_only" and pos_h:
        if len(pos_h) >= 2:
            x0, y0 = pos_h[0]
            x1, y1 = pos_h[-1]
            return _vector_to_md_angle(x1 - x0, y1 - y0)
        return 0

    if len(pos_h) >= len(neg_h):
        h_pts, h_is_ceil = pos_h, False
    else:
        h_pts, h_is_ceil = neg_h, True

    if len(neg_w) >= len(pos_w):
        w_pts, w_is_right = neg_w, False
    else:
        w_pts, w_is_right = pos_w, True

    use_horizontal = (len(h_pts) >= len(w_pts) and (len(h_pts) >= 2 or len(w_pts) < 2)) or (
        len(h_pts) >= 2 and len(w_pts) < 2
    )

    if use_horizontal:
        if len(h_pts) >= 2:
            x0, y0 = h_pts[0]
            x1, y1 = h_pts[-1]
            if h_is_ceil:
                # Ceiling: solid is above -> tangent goes right-to-left
                return _vector_to_md_angle(x0 - x1, y0 - y1)
            # Floor: solid is below -> tangent goes left-to-right
            return _vector_to_md_angle(x1 - x0, y1 - y0)
        return 128 if h_is_ceil else 0

    if len(w_pts) >= 2:
        x0, y0 = w_pts[0]
        x1, y1 = w_pts[-1]
        if w_is_right:
            # Right wall: solid on right -> tangent goes bottom-to-top
            return _vector_to_md_angle(x0 - x1, y0 - y1)
        # Left wall: solid on left -> tangent goes top-to-bottom
        return _vector_to_md_angle(x1 - x0, y1 - y0)
    return 192 if w_is_right else 64


def is_short_surface(
    heights: list[int],
    widths: list[int],
    min_samples: int = SHORT_SURFACE_MIN_SAMPLES,
) -> bool:
    """Return True if a non-full cell has a degenerate corner surface (<= 1 partial
    column or <= 1 partial row, and fewer than min_samples on both axes), where a
    single-cell tangent collapses to a cardinal angle (0, 64, 128, or 192)."""
    if all(h == TILE_SIZE for h in heights):
        return False
    pos_h = sum(1 for h in heights if 0 < h < TILE_SIZE)
    neg_h = sum(1 for h in heights if -TILE_SIZE < h < 0)
    pos_w = sum(1 for w in widths if 0 < w < TILE_SIZE)
    neg_w = sum(1 for w in widths if -TILE_SIZE < w < 0)
    h_cnt = max(pos_h, neg_h)
    w_cnt = max(pos_w, neg_w)
    return min(h_cnt, w_cnt) <= 1 and max(h_cnt, w_cnt) < min_samples


def compute_neighborhood_angle(
    bitmap_bytes: bytes,
    bw: int,
    bh: int,
    cx: int,
    cy: int,
    radius: int = NEIGHBORHOOD_ANGLE_RADIUS,
) -> int | None:
    """Compute Mega Drive angle from the connected solid/empty boundary around cell (cx, cy).

    Starts from all boundary solid pixels inside cell (cx, cy) and explores the
    8-connected solid boundary within Chebyshev distance `radius` of their
    centroid (exact integer arithmetic). Sums oriented unit tangents of every
    4-connected solid/empty edge (keeping solid on the right):
      - empty above (y-1): (+1,  0)
      - empty below (y+1): (-1,  0)
      - empty right (x+1): ( 0, +1)
      - empty left  (x-1): ( 0, -1)
    """
    x0 = cx * TILE_SIZE
    y0 = cy * TILE_SIZE
    x1 = min(bw, x0 + TILE_SIZE)
    y1 = min(bh, y0 + TILE_SIZE)

    def _is_solid(x: int, y: int) -> bool:
        if x < 0 or y < 0 or x >= bw or y >= bh:
            return False
        return bitmap_bytes[y * bw + x] != 0

    seed_pixels: list[tuple[int, int]] = []
    for py in range(y0, y1):
        row_off = py * bw
        for px in range(x0, x1):
            if bitmap_bytes[row_off + px]:
                if (
                    not _is_solid(px, py - 1)
                    or not _is_solid(px, py + 1)
                    or not _is_solid(px - 1, py)
                    or not _is_solid(px + 1, py)
                ):
                    seed_pixels.append((px, py))

    if not seed_pixels:
        return None

    n_seed = len(seed_pixels)
    sum_x = sum(p[0] for p in seed_pixels)
    sum_y = sum(p[1] for p in seed_pixels)
    max_dist_scaled = radius * n_seed

    visited = set(seed_pixels)
    q = deque(seed_pixels)
    tx_sum = 0
    ty_sum = 0

    while q:
        px, py = q.popleft()
        if not _is_solid(px, py - 1):
            tx_sum += 1
        if not _is_solid(px, py + 1):
            tx_sum -= 1
        if not _is_solid(px + 1, py):
            ty_sum += 1
        if not _is_solid(px - 1, py):
            ty_sum -= 1

        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                nx, ny = px + dx, py + dy
                if (nx, ny) in visited:
                    continue
                if abs(nx * n_seed - sum_x) > max_dist_scaled or abs(ny * n_seed - sum_y) > max_dist_scaled:
                    continue
                if not _is_solid(nx, ny):
                    continue
                if (
                    not _is_solid(nx, ny - 1)
                    or not _is_solid(nx, ny + 1)
                    or not _is_solid(nx - 1, ny)
                    or not _is_solid(nx + 1, ny)
                ):
                    visited.add((nx, ny))
                    q.append((nx, ny))

    if tx_sum == 0 and ty_sum == 0:
        return None
    return _vector_to_md_angle(tx_sum, ty_sum)


def _is_floor_angle(angle: int) -> bool:
    """Return True if angle is flat or near-flat floor (0x00, 0xFF, or within +/-16 of 0x00)."""
    return (
        angle == FLAGGED_ANGLE
        or angle <= FLAT_FLOOR_ANGLE_TOLERANCE
        or angle >= 256 - FLAT_FLOOR_ANGLE_TOLERANCE
    )


def _cell_top_row(heights: list[int]) -> int | None:
    """Return topmost solid row (0..15) for a floor-like cell (no negative heights), else None."""
    if any(h < 0 for h in heights):
        return None
    pos = [h for h in heights if h > 0]
    if not pos:
        return None
    return TILE_SIZE - max(pos)


def _is_flat_platform_edge(
    layer_cells: list[list[dict[str, Any] | None]],
    raw_non_empty: list[list[bool]],
    cx: int,
    cy: int,
) -> bool:
    """Return True if cell (cx, cy) is the top outer edge of a flat platform.

    A41b rule (defect of our single-cell extraction, not of the original): when a
    rectangular platform edge occupies fewer columns than rows inside a 16x16 cell,
    compute_angle picks the vertical side and assigns wall angle 0x40 or 0xC0. In
    Sonic 2, top edges of flat platforms carry floor angle 0x00 so landing from the
    air does not enter wall mode (LANDING_STEEP) or trap the player.

    A cell qualifies iff:
    1. Full-solid cell with exact wall angle 0x40 (right edge) or 0xC0 (left edge)
       and floor-like heights (no negative/ceiling columns).
    2. Not on the top map border (cy > 0) and the cell directly above (cx, cy - 1)
       is empty both in the output grid and in the raw bitmap (excludes cells right
       below unrepresentable columna_* loop segments).
    3. The interior neighbor (cx + dx, cy) — dx = +1 for 0xC0, dx = -1 for 0x40 —
       exists, has a floor angle (0x00, 0xFF, or within +/-16 of 0x00), and its
       surface row at the shared column matches this cell's top solid row. If
       top_row == 0, the cell above that interior neighbor must not be full (0xFF),
       excluding buried wall columns.
    4. Does not continue a curved wall/loop below: if top_row == 0 and the cell
       below (cx, cy + 1) exists with a curved/overhang angle (anything other than
       the same straight vertical side, flat floor, or full block 0xFF), keep the
       wall angle.
    """
    tile = layer_cells[cy][cx]
    if tile is None or tile["solidity"] != "full":
        return False
    ang = tile["angle"]
    if ang not in (WALL_RIGHT_ANGLE, WALL_LEFT_ANGLE):
        return False
    top_row = _cell_top_row(tile["heights"])
    if top_row is None:
        return False

    # Condition 2: open air above (and not top border of the map).
    if cy == 0 or layer_cells[cy - 1][cx] is not None or raw_non_empty[cy - 1][cx]:
        return False

    # Condition 3: flush with interior floor neighbor.
    dx = 1 if ang == WALL_LEFT_ANGLE else -1
    nx = cx + dx
    if nx < 0 or nx >= len(layer_cells[cy]):
        return False
    nb = layer_cells[cy][nx]
    if nb is None or not _is_floor_angle(nb["angle"]):
        return False
    nb_col = 0 if dx == 1 else TILE_SIZE - 1
    nb_h = nb["heights"][nb_col]
    if nb_h <= 0:
        return False
    if TILE_SIZE - nb_h != top_row:
        return False
    if top_row == 0:
        up_nb = layer_cells[cy - 1][nx]
        if up_nb is not None and up_nb["angle"] == FLAGGED_ANGLE:
            return False

    # Condition 4: do not flatten a vertical cell that continues into a curved wall/overhang.
    if top_row == 0 and cy + 1 < len(layer_cells):
        dn = layer_cells[cy + 1][cx]
        if dn is not None:
            dn_ang = dn["angle"]
            if dn_ang != ang and not _is_floor_angle(dn_ang):
                return False

    return True


def _is_flat_floor_wall_base(
    layer_cells: list[list[dict[str, Any] | None]],
    cx: int,
    cy: int,
) -> bool:
    """Return True if cell (cx, cy) is an inside corner where a vertical wall (or
    hanging wall with ceiling columns) meets a flat floor.

    Examples:
    - Full wall + floor: heights = [16]*k + [h]*(16-k) or [h]*(16-k) + [16]*k
    - Hanging wall + floor: heights = [-c]*m + [16]*k + [h]*(16-m-k) (k >= 1)

    Because the vertical wall segment has more partial rows than the floor has partial
    columns, single-cell compute_angle assigns 0x40/0xC0. When Sonic falls along the
    wall and lands on the floor pixels of this cell, _land() enters wall mode and
    drives Sonic downward into the solid floor. Setting angle = 0x00 keeps the wall
    solid for horizontal sensors (E/F use widths) while making the floor pixels safe
    to land on.

    Conditions:
    1. Full-solid cell with exact wall angle 0x40 (wall on left, floor on right) or
       0xC0 (wall on right, floor on left).
    2. No column has height 0.
    3. On the open side (right for 0x40, left for 0xC0), a contiguous uniform flat
       floor shelf with 0 < h < 16.
    4. All remaining columns on the wall side are full (h == 16) or ceiling (h < 0),
       with at least one full column (h == 16).
    5. The neighbor on the floor side (dx = +1 for 0x40, dx = -1 for 0xC0) exists,
       has a floor angle (0x00, 0xFF, or within +/-16 of 0x00), and its height at the
       shared column matches the flat floor shelf height.
    """
    tile = layer_cells[cy][cx]
    if tile is None or tile["solidity"] != "full":
        return False
    ang = tile["angle"]
    if ang not in (WALL_RIGHT_ANGLE, WALL_LEFT_ANGLE):
        return False
    heights = tile["heights"]
    if any(h == 0 for h in heights):
        return False

    # Floor shelf must be contiguous, uniform (0 < h < 16), and attached to the open side
    # (right for 0x40, left for 0xC0).
    dx = 1 if ang == WALL_RIGHT_ANGLE else -1
    if dx == 1:
        floor_h = heights[-1]
        if not (0 < floor_h < TILE_SIZE):
            return False
        split = TILE_SIZE
        while split > 0 and heights[split - 1] == floor_h:
            split -= 1
        wall_cols = heights[:split]
    else:
        floor_h = heights[0]
        if not (0 < floor_h < TILE_SIZE):
            return False
        split = 0
        while split < TILE_SIZE and heights[split] == floor_h:
            split += 1
        wall_cols = heights[split:]

    if not wall_cols:
        return False
    if any(h != TILE_SIZE and h > 0 for h in wall_cols):
        return False
    if not any(h == TILE_SIZE for h in wall_cols):
        return False

    nx = cx + dx
    if nx < 0 or nx >= len(layer_cells[cy]):
        return False
    nb = layer_cells[cy][nx]
    if nb is None or not _is_floor_angle(nb["angle"]):
        return False
    nb_col = 0 if dx == 1 else TILE_SIZE - 1
    return nb["heights"][nb_col] == floor_h


def find_edge_notches(
    full_bytes: bytes, top_bytes: bytes, bw: int, bh: int
) -> list[tuple[int, list[tuple[int, int]]]]:
    """Find shallow notches on the vertical edges of platforms (A256, rule 1).

    A candidate pixel is air whose vertical air run is shorter than Sonic (at most
    NOTCH_MAX_GAP px) with full-solid pixels above and below. Because a column is a
    candidate only when both lips cover it, the fill ends flush with the lip that
    sticks out the least. A 4-connected group of candidates is a notch when it is
    NOTCH_MIN_DEPTH to NOTCH_MAX_DEPTH px deep, at least NOTCH_MIN_HEIGHT px tall, has solid
    at the back and open air on the other side (corridors, curves and closed holes
    do not qualify) and touches no top-only cell.

    Returns (wall_angle, pixels) per notch: 0x40 when the back is on the left,
    0xC0 when it is on the right.
    """
    cand = bytearray(bw * bh)
    for x in range(bw):
        column = full_bytes[x::bw]
        y = column.find(0)
        while y >= 0:
            end = y + 1
            while end < bh and not column[end]:
                end += 1
            if y > 0 and end < bh and end - y <= NOTCH_MAX_GAP:
                for yy in range(y, end):
                    cand[yy * bw + x] = 1
            y = column.find(0, end)

    top_cells = {
        ((i % bw) // TILE_SIZE, (i // bw) // TILE_SIZE) for i, v in enumerate(top_bytes) if v
    }
    notches: list[tuple[int, list[tuple[int, int]]]] = []
    start = cand.find(1)
    while start >= 0:
        cand[start] = 2
        stack = [(start % bw, start // bw)]
        pixels: list[tuple[int, int]] = []
        while stack:
            x, y = stack.pop()
            pixels.append((x, y))
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < bw and 0 <= ny < bh and cand[ny * bw + nx] == 1:
                    cand[ny * bw + nx] = 2
                    stack.append((nx, ny))
        start = cand.find(1, start + 1)

        rows: dict[int, tuple[int, int]] = {}
        for x, y in pixels:
            lo, hi = rows.get(y, (x, x))
            rows[y] = (min(lo, x), max(hi, x))
        width = max(r[1] for r in rows.values()) - min(r[0] for r in rows.values()) + 1
        if not NOTCH_MIN_DEPTH <= width <= NOTCH_MAX_DEPTH or len(rows) < NOTCH_MIN_HEIGHT or len(pixels) < NOTCH_MIN_PIXELS:
            continue
        if any((x // TILE_SIZE, y // TILE_SIZE) in top_cells for x, y in pixels):
            continue
        solid_left = sum(1 for y, r in rows.items() if r[0] > 0 and full_bytes[y * bw + r[0] - 1])
        solid_right = sum(1 for y, r in rows.items() if r[1] < bw - 1 and full_bytes[y * bw + r[1] + 1])
        back_left = solid_left >= NOTCH_BACK_FRACTION * len(rows) and solid_right <= len(rows) // 2
        back_right = solid_right >= NOTCH_BACK_FRACTION * len(rows) and solid_left <= len(rows) // 2
        if back_left != back_right:
            notches.append((WALL_RIGHT_ANGLE if back_left else WALL_LEFT_ANGLE, pixels))
    return notches


def fill_edge_notches(
    full_bytes: bytes, top_bytes: bytes, bw: int, bh: int
) -> tuple[bytes, dict[tuple[int, int], int]]:
    """Fill the notches of find_edge_notches.

    Returns the new full-solid bitmap and {(cx, cy): wall_angle} of touched cells.
    """
    out = bytearray(full_bytes)
    cells: dict[tuple[int, int], int] = {}
    for angle, pixels in find_edge_notches(full_bytes, top_bytes, bw, bh):
        for x, y in pixels:
            out[y * bw + x] = 255
            cells[(x // TILE_SIZE, y // TILE_SIZE)] = angle
    return bytes(out), cells


def _notch_angle_faces_away(widths: list[int], wall_angle: int) -> bool:
    """Return True if the cell's own wall face points against the notch angle.

    A420: a thin curved wall can keep a sliver of a notch behind it. The notch
    fill then sits on the back of the wall, and its angle would replace the angle
    of the face the player runs on. wall_angle 0x40 expects solid on the left
    (negative widths) and 0xC0 solid on the right (positive widths).
    """
    from_left = any(-TILE_SIZE < w < 0 for w in widths)
    from_right = any(0 < w < TILE_SIZE for w in widths)
    if wall_angle == WALL_RIGHT_ANGLE:
        return from_right and not from_left
    return from_left and not from_right


def _air_components(full_bytes: bytes, bw: int, bh: int) -> list[list[tuple[int, int, int]]]:
    """4-connected components of air, each as row-ordered runs (y, x0, x1)."""
    air = re.compile(b"\x00+")
    runs: list[tuple[int, int, int]] = []
    parent: list[int] = []

    def _root(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    previous: range = range(0)
    for y in range(bh):
        first = len(runs)
        above = previous.start
        for match in air.finditer(full_bytes[y * bw : (y + 1) * bw]):
            x0, x1 = match.span()
            index = len(runs)
            runs.append((y, x0, x1))
            parent.append(index)
            while above < previous.stop and runs[above][2] <= x0:
                above += 1
            other = above
            while other < previous.stop and runs[other][1] < x1:
                parent[_root(other)] = _root(index)
                other += 1
        previous = range(first, len(runs))

    components: dict[int, list[tuple[int, int, int]]] = {}
    for index, run in enumerate(runs):
        components.setdefault(_root(index), []).append(run)
    return list(components.values())


def _player_fits(runs: list[tuple[int, int, int]]) -> bool:
    """Return True if the row-ordered runs contain a box the size of the player."""
    rows: dict[int, list[tuple[int, int]]] = {}
    for y, x0, x1 in runs:
        if x1 - x0 >= POCKET_PLAYER_WIDTH:
            rows.setdefault(y, []).append((x0, x1))
    # (x0, x1, height): columns that stayed free over the last `height` rows.
    open_boxes: list[tuple[int, int, int]] = []
    last_y = -2
    for y, spans in rows.items():
        if y != last_y + 1:
            open_boxes = []
        last_y = y
        grown = {(x0, x1): 1 for x0, x1 in spans}
        for x0, x1 in spans:
            for bx0, bx1, height in open_boxes:
                lo, hi = max(x0, bx0), min(x1, bx1)
                if hi - lo >= POCKET_PLAYER_WIDTH:
                    grown[(lo, hi)] = max(grown.get((lo, hi), 0), height + 1)
        if max(grown.values()) >= POCKET_PLAYER_HEIGHT:
            return True
        open_boxes = [(x0, x1, height) for (x0, x1), height in grown.items()]
    return False


def fill_enclosed_pockets(full_bytes: bytes, top_bytes: bytes, bw: int, bh: int) -> bytes:
    """Make solid the small air pockets sealed inside full-solid terrain (A420).

    Thin rails over posts leave holes under the surface, and a cell with air on
    both sides of a rail cannot be encoded. Filling sealed air never moves a face
    the player can reach. Pockets that reach the map border, hold top-only pixels
    or fit the player are kept.
    """
    out = bytearray(full_bytes)
    for runs in _air_components(full_bytes, bw, bh):
        if any(y == 0 or y == bh - 1 or x0 == 0 or x1 == bw for y, x0, x1 in runs):
            continue
        if any(any(top_bytes[y * bw + x0 : y * bw + x1]) for y, x0, x1 in runs):
            continue
        if _player_fits(runs):
            continue
        for y, x0, x1 in runs:
            out[y * bw + x0 : y * bw + x1] = b"\xff" * (x1 - x0)
    return bytes(out)


def _cell_has_pixel(layer_cells: list[list[dict[str, Any] | None]], x: int, y: int) -> bool:
    """Solid pixel as the engine sees it: unrepresentable cells are air."""
    tile = layer_cells[y // TILE_SIZE][x // TILE_SIZE]
    if tile is None:
        return False
    h = tile["heights"][x % TILE_SIZE]
    row = y % TILE_SIZE
    return row >= TILE_SIZE - h if h > 0 else row < -h


def _is_exposed_wall_ledge(
    layer_cells: list[list[dict[str, Any] | None]], cx: int, cy: int
) -> bool:
    """Return True if a wall-angled cell has a flat walkable top (A256, rule 2).

    Same defect as A41b, in the cases it misses: a step on a taller wall, or a
    platform edge below an unrepresentable cell. At least LEDGE_MIN_COLUMNS
    adjacent columns of equal height must have LEDGE_CLEARANCE px of air over
    them. As in A41b, the lip of a curved wall keeps its angle: the player landing
    on it flows into the curve.
    """
    tile = layer_cells[cy][cx]
    if tile is None or tile["solidity"] != "full":
        return False
    ang = tile["angle"]
    if ang not in (WALL_RIGHT_ANGLE, WALL_LEFT_ANGLE):
        return False
    heights = tile["heights"]
    inner_col = 0 if ang == WALL_RIGHT_ANGLE else TILE_SIZE - 1
    if min(heights) < 0 or heights[inner_col] == 0:
        return False
    for below_cy in range(cy + 1, min(cy + 1 + CURVE_LOOKAHEAD_CELLS, len(layer_cells))):
        below = layer_cells[below_cy][cx]
        if below is None or below["angle"] in (0, FLAGGED_ANGLE):
            break
        if below["angle"] != ang:
            if abs(below["angle"] - ang) < CURVE_ANGLE_STEP:
                return False
            break
    run = 0
    run_height = 0
    for c, h in enumerate(heights):
        x = cx * TILE_SIZE + c
        top_y = (cy + 1) * TILE_SIZE - h
        exposed = h > 0 and top_y >= LEDGE_CLEARANCE and not any(
            _cell_has_pixel(layer_cells, x, top_y - d) for d in range(1, LEDGE_CLEARANCE + 1)
        )
        run = (run + 1 if h == run_height else 1) if exposed else 0
        run_height = h
        if run >= LEDGE_MIN_COLUMNS:
            return True
    return False


def _is_flat_platform_tip(
    layer_cells: list[list[dict[str, Any] | None]],
    raw_non_empty: list[list[bool]],
    cx: int,
    cy: int,
) -> bool:
    """Return True if cell (cx, cy) is the outer tip of a flat platform (A608).

    A rounded tip can cause compute_neighborhood_angle to assign a steep angle
    even though the cell's own top surface is completely flat. A tip qualifies
    when:
    1. Full-solid cell with a non-flat, non-full angle (not 0 or 255) and
       floor-like heights (no negative/ceiling columns).
    2. Open air above (not top map border, cell above empty in output and raw
       bitmap).
    3. Solid columns form one contiguous block touching one side (left or right),
       all at the exact same height h, and the other side ends in empty columns.
    4. The interior neighbor is flat floor (angle 0 or 255) at the exact same
       height on the shared column.
    5. When h == 16, excludes buried walls and curved/overhang walls below
       (same guards as _is_flat_platform_edge).
    """
    tile = layer_cells[cy][cx]
    if tile is None or tile["solidity"] != "full":
        return False
    if tile["angle"] in (0, FLAGGED_ANGLE):
        return False
    heights = tile["heights"]
    if any(h < 0 for h in heights):
        return False
    if cy == 0 or layer_cells[cy - 1][cx] is not None or raw_non_empty[cy - 1][cx]:
        return False
    for inner_dx in (-1, 1):
        if inner_dx == -1:
            h = heights[0]
            if h <= 0:
                continue
            k = 0
            while k < TILE_SIZE and heights[k] == h:
                k += 1
            if k == TILE_SIZE or any(heights[c] != 0 for c in range(k, TILE_SIZE)):
                continue
        else:
            h = heights[TILE_SIZE - 1]
            if h <= 0:
                continue
            k = TILE_SIZE - 1
            while k >= 0 and heights[k] == h:
                k -= 1
            if k < 0 or any(heights[c] != 0 for c in range(k + 1)):
                continue
        nx = cx + inner_dx
        if nx < 0 or nx >= len(layer_cells[cy]):
            continue
        nb = layer_cells[cy][nx]
        if nb is None or nb["angle"] not in (0, FLAGGED_ANGLE):
            continue
        nb_col = TILE_SIZE - 1 if inner_dx == -1 else 0
        if nb["heights"][nb_col] != h:
            continue
        if h == TILE_SIZE:
            up_nb = layer_cells[cy - 1][nx]
            if up_nb is not None and up_nb["angle"] == FLAGGED_ANGLE:
                continue
            if cy + 1 < len(layer_cells):
                dn = layer_cells[cy + 1][cx]
                if dn is not None:
                    wall_ang = WALL_RIGHT_ANGLE if inner_dx == -1 else WALL_LEFT_ANGLE
                    if dn["angle"] != wall_ang and not _is_floor_angle(dn["angle"]):
                        continue
        return True
    return False


def _is_ceiling_cell(tile: dict[str, Any] | None) -> bool:
    """Full-solidity cell whose surface is only a ceiling (hanging or full columns)."""
    if tile is None or tile["solidity"] != "full":
        return False
    heights = tile["heights"]
    return min(heights) < 0 and all(h <= 0 or h == TILE_SIZE for h in heights)


def _is_jagged_ceiling(tile: dict[str, Any] | None) -> bool:
    """Ceiling whose profile zigzags (grass fringe); loop curves are monotonic."""
    if not _is_ceiling_cell(tile):
        return False
    depth = [TILE_SIZE if h == TILE_SIZE else -h for h in tile["heights"]]
    steps = [b - a for a, b in zip(depth, depth[1:])]
    if max(abs(s) for s in steps) < FRINGE_MIN_JUMP:
        return False
    signs = [s > 0 for s in steps if s]
    return sum(a != b for a, b in zip(signs, signs[1:])) >= FRINGE_MIN_REVERSALS


def _is_ceiling_fringe(
    layer_cells: list[list[dict[str, Any] | None]], cx: int, cy: int
) -> bool:
    """Return True if a ceiling cell carries a meaningless angle (A256, rule 3).

    Either its own profile is jagged, or it sits inside a fringe or a flat
    ceiling: both horizontal neighbours are ceilings that are jagged or 0x80.
    With two 0x80 neighbours the cell must be far from 0x80, so that the apex of
    a smooth curve keeps its angle.
    """
    tile = layer_cells[cy][cx]
    if not _is_ceiling_cell(tile) or tile["angle"] in (CEILING_ANGLE, FLAGGED_ANGLE):
        return False
    if _is_jagged_ceiling(tile):
        return True
    if cx == 0 or cx + 1 >= len(layer_cells[cy]):
        return False
    sides = (layer_cells[cy][cx - 1], layer_cells[cy][cx + 1])
    jagged = [_is_jagged_ceiling(s) for s in sides]
    flat = [_is_ceiling_cell(s) and s["angle"] == CEILING_ANGLE for s in sides]
    if not all(j or f for j, f in zip(jagged, flat)):
        return False
    return any(jagged) or abs(tile["angle"] - CEILING_ANGLE) > FLAT_FLOOR_ANGLE_TOLERANCE


def _ramp_tip_angle(
    layer_cells: list[list[dict[str, Any] | None]], cx: int, cy: int
) -> int | None:
    """Angle of the climb for the tip cell of a ramp that ends in the air (A485).

    The tip holds the end of the climb and the back cut of the drawing, so its
    own angle averages both and comes out flat, which stops the launch. A tip is
    a floor cell that rises from the slope cell behind it (same height at the
    shared edge), peaks, falls to empty columns, and has no cell ahead or above.
    Returns None if the cell is not a ramp tip.
    """
    tile = layer_cells[cy][cx]
    if tile is None or tile["solidity"] != "full" or tile["angle"] != 0:
        return None
    if cy == 0 or layer_cells[cy - 1][cx] is not None or min(tile["heights"]) < 0:
        return None
    for ahead in (1, -1):
        if not (0 <= cx + ahead < len(layer_cells[cy]) and 0 <= cx - ahead < len(layer_cells[cy])):
            continue
        behind = layer_cells[cy][cx - ahead]
        if behind is None or layer_cells[cy][cx + ahead] is not None:
            continue
        heights = tile["heights"][::ahead]
        # Climbing to the right uses angles below 0x100; to the left, above 0.
        climb = (256 - behind["angle"]) % 256 if ahead == 1 else behind["angle"]
        if not FLAT_FLOOR_ANGLE_TOLERANCE < climb < WALL_RIGHT_ANGLE:
            continue
        if behind["heights"][::ahead][-1] != heights[0]:
            continue
        if heights[-1] == 0 and max(heights) > heights[0] and max(heights) > [h for h in heights if h][-1]:
            return behind["angle"]
    return None


def apply_flat_floor_wall_base_to_doc(collision_doc: dict[str, Any]) -> list[dict[str, Any]]:
    """Apply _is_flat_floor_wall_base to an existing collision.json dict in-place.

    Cells matching the rule get angle = 0. Shared tile definitions are copied per cell
    before updating so untouched cells keep their original angle, and the palette is
    re-deduplicated in canonical first-appearance order (layer A then B, row-major).
    Returns the list of changed cells.
    """
    src_tiles = collision_doc["tiles"]
    wc = collision_doc["width_cells"]
    hc = collision_doc["height_cells"]
    changed: list[dict[str, Any]] = []

    expanded: dict[str, list[list[dict[str, Any] | None]]] = {}
    for lname in ("A", "B"):
        rows = collision_doc["layers"][lname]
        layer_cells: list[list[dict[str, Any] | None]] = [
            [dict(src_tiles[idx]) if idx != EMPTY_INDEX else None for idx in row]
            for row in rows
        ]
        coords: list[tuple[int, int]] = []
        for cy in range(hc):
            for cx in range(wc):
                if _is_flat_floor_wall_base(layer_cells, cx, cy):
                    coords.append((cx, cy))
        for cx, cy in coords:
            cell_tile = layer_cells[cy][cx]
            assert cell_tile is not None
            changed.append(
                {
                    "layer": lname,
                    "cx": cx,
                    "cy": cy,
                    "old_angle": cell_tile["angle"],
                    "heights": list(cell_tile["heights"]),
                }
            )
            cell_tile["angle"] = 0
        expanded[lname] = layer_cells

    if not changed:
        return changed

    new_tiles: list[dict[str, Any]] = []
    tile_to_idx: dict[tuple[tuple[int, ...], tuple[int, ...], int, str, bool], int] = {}
    for lname in ("A", "B"):
        layer_cells = expanded[lname]
        new_rows: list[list[int]] = []
        for cy in range(hc):
            row_indices: list[int] = []
            for cx in range(wc):
                tile = layer_cells[cy][cx]
                if tile is None:
                    row_indices.append(EMPTY_INDEX)
                else:
                    tkey = (
                        tuple(tile["heights"]),
                        tuple(tile["widths"]),
                        tile["angle"],
                        tile["solidity"],
                        tile["widths_exact"],
                    )
                    idx = tile_to_idx.get(tkey)
                    if idx is None:
                        idx = len(new_tiles)
                        tile_to_idx[tkey] = idx
                        new_tiles.append(tile)
                    row_indices.append(idx)
            new_rows.append(row_indices)
        collision_doc["layers"][lname] = new_rows
    collision_doc["tiles"] = new_tiles
    return changed


def _format_failure_reason(h_reasons: set[str], w_reasons: set[str]) -> str:
    """Build a canonical Spanish reason label for unrepresentable cells."""
    h_map = {
        "floating": "columna_flotante",
        "both_edges_gap": "columna_arriba_y_abajo",
        "internal_gap": "columna_hueco_interno",
    }
    w_map = {
        "floating": "fila_flotante",
        "both_edges_gap": "fila_izquierda_y_derecha",
        "internal_gap": "fila_hueco_interno",
    }
    parts: list[str] = []
    for k in sorted(h_reasons):
        parts.append(h_map[k])
    for k in sorted(w_reasons):
        parts.append(w_map[k])
    return " + ".join(parts)


def _extend_near_edge(
    bits: list[int] | tuple[int, ...],
    max_gap: int = NEAR_EDGE_GAP,
) -> list[int]:
    """Extend a floating solid run to its closer cell edge when within max_gap px.

    Only applies when neither edge (0 nor 15) is already solid, so slopes and
    floors anchored to an edge are untouched. If both edges are within max_gap,
    extends to the closer one (tie goes to edge 15, matching _approximate_row_width).
    """
    if bits[0] or bits[TILE_SIZE - 1]:
        return list(bits)
    first = -1
    last = -1
    for i, b in enumerate(bits):
        if b:
            if first < 0:
                first = i
            last = i
    if first < 0:
        return list(bits)
    gap_lo = first
    gap_hi = TILE_SIZE - 1 - last
    if gap_lo > max_gap and gap_hi > max_gap:
        return list(bits)
    out = list(bits)
    if gap_hi <= gap_lo:
        for i in range(last + 1, TILE_SIZE):
            out[i] = 1
    else:
        for i in range(first):
            out[i] = 1
    return out


MIXED_MAX_HEIGHT_STEP = 2


def _mixed_continuous_floor_heights(
    full_grid: list[list[int]],
    top_grid: list[list[int]],
    extend_near_edge: bool = False,
) -> list[int] | None:
    """Return positive floor heights for a mixed (full + top_only) cell if its union forms a continuous floor.

    Every column must be occupied by a single contiguous run either touching the
    bottom edge or floating as a horizontal strip, never ceiling-only, and adjacent
    columns may differ in top height by at most MIXED_MAX_HEIGHT_STEP pixels.
    """
    heights: list[int] = []
    for c in range(TILE_SIZE):
        col_bits = [
            1 if (full_grid[r][c] or top_grid[r][c]) else 0
            for r in range(TILE_SIZE)
        ]
        if extend_near_edge:
            col_bits = _extend_near_edge(col_bits)
        val, rsn = _classify_1d_line(col_bits)
        if rsn == "floating":
            val = TILE_SIZE - col_bits.index(1)
        elif rsn is not None or val is None or val <= 0:
            return None
        heights.append(val)

    for c in range(TILE_SIZE - 1):
        if abs(heights[c + 1] - heights[c]) > MIXED_MAX_HEIGHT_STEP:
            return None
    return heights


def analyze_cell_16x16(
    full_grid: list[list[int]],
    top_grid: list[list[int]] | None = None,
    extend_near_edge: bool = False,
) -> tuple[dict[str, Any] | None, str | None]:
    """Analyze one 16x16 cell from full and optional top_only binary grids.

    Returns:
        (None, None) if cell is completely empty.
        (None, reason_str) if cell has any columna_* failure or non-continuous mixed solidity (stays empty).
        (tile_dict, None) if cell is exactly representable by both heights and widths (widths_exact=True).
        (tile_dict, reason_str) if heights are exact but widths fail (widths_exact=False, approximated widths).
    """
    has_full = any(any(row) for row in full_grid)
    has_top = any(any(row) for row in top_grid) if top_grid is not None else False
    if not has_full and not has_top:
        return None, None
    if has_full and has_top:
        assert top_grid is not None
        merged_heights = _mixed_continuous_floor_heights(
            full_grid, top_grid, extend_near_edge=extend_near_edge
        )
        if merged_heights is None:
            return None, "solidez_mixta_full_y_top_only"
        grid = reconstruct_from_heights(merged_heights)
        solidity = "top_only"
    else:
        grid = full_grid if has_full else top_grid
        assert grid is not None
        solidity = "full" if has_full else "top_only"

    heights: list[int] = []
    h_reasons: set[str] = set()
    for c in range(TILE_SIZE):
        col_bits = [1 if grid[r][c] else 0 for r in range(TILE_SIZE)]
        if extend_near_edge:
            col_bits = _extend_near_edge(col_bits)
        val, rsn = _classify_1d_line(col_bits)
        if rsn is not None:
            h_reasons.add(rsn)
        else:
            assert val is not None
            heights.append(val)

    widths: list[int] = []
    w_reasons: set[str] = set()
    for r in range(TILE_SIZE):
        row_bits = [1 if grid[r][c] else 0 for c in range(TILE_SIZE)]
        if extend_near_edge:
            row_bits = _extend_near_edge(row_bits)
        val, rsn = _classify_1d_line(row_bits)
        if rsn is not None:
            w_reasons.add(rsn)
            widths.append(_approximate_row_width(row_bits))
        else:
            assert val is not None
            widths.append(val)

    if h_reasons:
        return None, _format_failure_reason(h_reasons, w_reasons)

    widths_exact = len(w_reasons) == 0
    angle = compute_angle(heights, widths, solidity=solidity)
    tile = {
        "heights": heights,
        "widths": widths,
        "angle": angle,
        "solidity": solidity,
        "widths_exact": widths_exact,
    }
    approx_reason = None if widths_exact else _format_failure_reason(set(), w_reasons)
    return tile, approx_reason


def load_classification(path: Path, frame_index: int) -> dict[int, dict[str, Any]]:
    """Load explicit object classification map for a frame from JSON."""
    raw = json.loads(path.read_text(encoding="utf-8"))
    frames = raw.get("frames", {})
    key = str(frame_index)
    if key not in frames:
        raise ValueError(f"Frame index {frame_index} not present in classification file {path}")
    by_handle: dict[int, dict[str, Any]] = {}
    for entry in frames[key].get("objects", []):
        h = int(entry["handle"])
        cls = entry["classification"]
        if cls not in VALID_CLASSIFICATIONS:
            raise ValueError(f"Invalid classification {cls!r} for handle {h} in {path}")
        if h in by_handle:
            raise ValueError(f"Duplicate handle {h} for frame {frame_index} in {path}")
        by_handle[h] = entry
    return by_handle


def load_instance_overrides(
    path: Path, frame_index: int
) -> dict[tuple[int, int, int, int], dict[str, Any]]:
    """Load optional per-instance collision overrides keyed by (handle, x, y, frame_layer)."""
    raw = json.loads(path.read_text(encoding="utf-8"))
    frame_entry = raw.get("frames", {}).get(str(frame_index))
    if frame_entry is None:
        return {}
    overrides: dict[tuple[int, int, int, int], dict[str, Any]] = {}
    for entry in frame_entry.get("instance_overrides", []):
        cls = entry["classification"]
        if cls not in VALID_CLASSIFICATIONS:
            raise ValueError(f"Invalid override classification {cls!r} in {path}")
        col_layer = entry.get("collision_layer")
        if col_layer is not None and col_layer not in VALID_OVERRIDE_LAYERS:
            raise ValueError(f"Invalid override collision_layer {col_layer!r} in {path}")
        key = (int(entry["handle"]), int(entry["x"]), int(entry["y"]), int(entry["frame_layer"]))
        if key in overrides:
            raise ValueError(f"Duplicate instance override {key} for frame {frame_index} in {path}")
        overrides[key] = entry
    return overrides


def load_rules(path: Path) -> frozenset[str]:
    """Load the opt-in generator rules of a zone from its classification JSON."""
    rules = frozenset(json.loads(path.read_text(encoding="utf-8")).get("rules", []))
    unknown = rules - VALID_RULES
    if unknown:
        raise ValueError(f"Unknown rules {sorted(unknown)} in {path}")
    return rules


def validate_frame_classification(
    frame: mfa_reader.FrameData,
    classification_map: dict[int, dict[str, Any]],
) -> None:
    """Fail if any object with qualifier 14, 15, 17, or 18 is missing or mismatched."""
    missing: list[str] = []
    mismatched: list[str] = []
    for h, obj in sorted(frame.objects.items()):
        if not (set(obj.qualifiers) & COLLISION_QUALIFIERS):
            continue
        entry = classification_map.get(h)
        if entry is None:
            missing.append(f"handle={h} name={obj.name!r} qualifiers={obj.qualifiers}")
        elif entry["name"] != obj.name:
            mismatched.append(
                f"handle={h}: expected name={entry['name']!r}, found {obj.name!r}"
            )
    if missing or mismatched:
        parts = []
        if missing:
            parts.append("Unclassified qualified objects: " + "; ".join(missing))
        if mismatched:
            parts.append("Name mismatches: " + "; ".join(mismatched))
        raise ValueError(f"Frame {frame.index} ({frame.name}): " + " | ".join(parts))


def _paste_alpha_1bit(
    mask_img: Image.Image,
    sprite_rgba: Image.Image,
    x: int,
    y: int,
    clip_w: int,
    clip_h: int,
) -> None:
    """OR opaque pixels (alpha > 0) of sprite_rgba into 1-bit mask_img clipped to clip_w x clip_h."""
    sw, sh = sprite_rgba.size
    x0 = max(0, x)
    y0 = max(0, y)
    x1 = min(clip_w, x + sw)
    y1 = min(clip_h, y + sh)
    if x0 >= x1 or y0 >= y1:
        return
    sx0, sy0 = x0 - x, y0 - y
    sx1, sy1 = x1 - x, y1 - y
    crop = (
        sprite_rgba
        if (sx0 == 0 and sy0 == 0 and sx1 == sw and sy1 == sh)
        else sprite_rgba.crop((sx0, sy0, sx1, sy1))
    )
    alpha = crop.getchannel("A")
    bm = alpha.point(lambda a: 255 if a > 0 else 0, mode="1")
    mask_img.paste(1, (x0, y0, x1, y1), bm)


def _rasterize_quick_backdrop_1bit(
    target_imgs: list[Image.Image],
    x: int,
    y: int,
    obj: mfa_reader.ObjectItem,
    get_img: Any,
    clip_w: int,
    clip_h: int,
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

    rx0 = max(0, x)
    ry0 = max(0, y)
    rx1 = min(clip_w, x + raw_w)
    ry1 = min(clip_h, y + raw_h)
    if rx0 >= rx1 or ry0 >= ry1:
        return

    if obj.collision_type == "box" or not obj.images:
        for img in target_imgs:
            ImageDraw.Draw(img).rectangle([rx0, ry0, rx1 - 1, ry1 - 1], fill=1)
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
            cx0 = max(rx0, tx)
            cy0 = max(ry0, ty)
            cx1 = min(rx1, tx + tw)
            cy1 = min(ry1, ty + th)
            sub = tile.crop((cx0 - tx, cy0 - ty, cx1 - tx, cy1 - ty))
            for img in target_imgs:
                _paste_alpha_1bit(img, sub, cx0, cy0, clip_w, clip_h)


def rasterize_frame_collision(
    mfa: mfa_reader.MFAReader,
    frame: mfa_reader.FrameData,
    classification_map: dict[int, dict[str, Any]],
    images_dir: Path | None = None,
    instance_overrides: dict[tuple[int, int, int, int], dict[str, Any]] | None = None,
) -> tuple[Image.Image, Image.Image, Image.Image, Image.Image, list[dict[str, Any]]]:
    """Rasterize full-act 1-bit masks (a_full, b_full, a_top, b_top) and extract layer switchers."""
    validate_frame_classification(frame, classification_map)
    if instance_overrides:
        for (oh, _ox, _oy, _ol), ov in instance_overrides.items():
            ov_obj = frame.objects.get(oh)
            if ov_obj is None:
                raise ValueError(f"Frame {frame.index}: override handle {oh} not found")
            if "name" in ov and ov["name"] != ov_obj.name:
                raise ValueError(
                    f"Frame {frame.index}: override handle {oh} expected name={ov['name']!r}, found {ov_obj.name!r}"
                )

    w_px, h_px = frame.width, frame.height
    w_cells = (w_px + TILE_SIZE - 1) // TILE_SIZE
    h_cells = (h_px + TILE_SIZE - 1) // TILE_SIZE
    bw, bh = w_cells * TILE_SIZE, h_cells * TILE_SIZE

    a_full = Image.new("1", (bw, bh), 0)
    b_full = Image.new("1", (bw, bh), 0)
    a_top = Image.new("1", (bw, bh), 0)
    b_top = Image.new("1", (bw, bh), 0)

    @functools.lru_cache(maxsize=128)
    def get_img(handle: int) -> Image.Image:
        if images_dir is not None:
            p = images_dir / f"{handle}.png"
            if p.exists():
                with Image.open(p) as im:
                    return im.convert("RGBA")
        return mfa.decode_image(handle)

    layer_switchers: list[dict[str, Any]] = []

    for inst in frame.instances:
        obj = frame.objects.get(inst.handle)
        if obj is None:
            continue

        # Layer switchers (Active objects named LayerChange_*)
        if obj.type_id == 2 and obj.name in LAYER_SWITCHER_KINDS:
            if obj.images:
                ih = obj.images[0]
                ie = mfa.images[ih]
                sprite = get_img(ih)
                bbox = sprite.getchannel("A").getbbox()
                if bbox is not None:
                    bx0, by0, bx1, by1 = bbox
                    rx = inst.x - ie.hotspot_x + bx0
                    ry = inst.y - ie.hotspot_y + by0
                    rw = bx1 - bx0
                    rh = by1 - by0
                    if rx < w_px and ry < h_px and rx + rw > 0 and ry + rh > 0:
                        layer_switchers.append(
                            {
                                "kind": LAYER_SWITCHER_KINDS[obj.name],
                                "x": rx,
                                "y": ry,
                                "width": rw,
                                "height": rh,
                                "source_object": obj.name,
                            }
                        )
            continue

        if obj.type_id == 0:  # Quick Backdrop
            if obj.obstacle_type == "solid":
                _rasterize_quick_backdrop_1bit([a_full, b_full], inst.x, inst.y, obj, get_img, w_px, h_px)
            elif obj.obstacle_type == "platform":
                _rasterize_quick_backdrop_1bit([a_top, b_top], inst.x, inst.y, obj, get_img, w_px, h_px)

        elif obj.type_id == 1:  # Backdrop (top-left at inst.x, inst.y)
            if obj.obstacle_type not in ("solid", "platform") or not obj.images:
                continue
            targets = [a_full, b_full] if obj.obstacle_type == "solid" else [a_top, b_top]
            ih = obj.images[0]
            ie = mfa.images[ih]
            x0 = max(0, inst.x)
            y0 = max(0, inst.y)
            x1 = min(w_px, inst.x + ie.width)
            y1 = min(h_px, inst.y + ie.height)
            if x0 >= x1 or y0 >= y1:
                continue
            if obj.collision_type == "box":
                for tgt in targets:
                    ImageDraw.Draw(tgt).rectangle([x0, y0, x1 - 1, y1 - 1], fill=1)
            else:
                sprite = get_img(ih)
                for tgt in targets:
                    _paste_alpha_1bit(tgt, sprite, inst.x, inst.y, w_px, h_px)

        elif obj.type_id == 2:  # Active (inst.x, inst.y is hotspot)
            override = (
                instance_overrides.get((obj.handle, inst.x, inst.y, inst.layer))
                if instance_overrides
                else None
            )
            entry = override if override is not None else classification_map.get(obj.handle)
            if entry is None:
                continue
            cls = entry["classification"]
            if cls not in ("static_solid", "static_platform"):
                continue
            if not obj.images:
                continue
            ih = obj.images[0]
            ie = mfa.images[ih]
            dx = inst.x - ie.hotspot_x
            dy = inst.y - ie.hotspot_y
            if dx >= w_px or dy >= h_px or dx + ie.width <= 0 or dy + ie.height <= 0:
                continue
            sprite = get_img(ih)
            if cls == "static_platform":
                targets = [a_top, b_top]
            else:
                col_layer = entry.get("collision_layer")
                if col_layer == "A":
                    targets = [a_full]
                elif col_layer == "B":
                    targets = [b_full]
                elif col_layer == "AB":
                    targets = [a_full, b_full]
                else:
                    qset = set(obj.qualifiers)
                    if 17 in qset and 18 not in qset:
                        targets = [a_full]
                    elif 18 in qset and 17 not in qset:
                        targets = [b_full]
                    else:
                        targets = [a_full, b_full]
            for tgt in targets:
                _paste_alpha_1bit(tgt, sprite, dx, dy, w_px, h_px)

    get_img.cache_clear()
    layer_switchers.sort(
        key=lambda s: (s["y"], s["x"], s["kind"], s["width"], s["height"], s["source_object"])
    )
    return a_full, b_full, a_top, b_top, layer_switchers


def fill_under_thin_floors(full_grid: list[list[int]]) -> list[list[int]]:
    """Make each column solid from its topmost pixel down to the bottom of the cell (A430).

    A thin floor that is open below cannot be encoded as a height and its cell
    would be dropped as air. The walked surface does not move; only the
    underside gets thicker, by less than a tile.
    """
    out = [row[:] for row in full_grid]
    for r in range(1, TILE_SIZE):
        for c in range(TILE_SIZE):
            if out[r - 1][c]:
                out[r][c] = 1
    return out


def build_collision_from_bitmaps(
    width_px: int,
    height_px: int,
    a_full: Image.Image,
    b_full: Image.Image,
    a_top: Image.Image,
    b_top: Image.Image,
    source_info: dict[str, Any],
    layer_switchers: list[dict[str, Any]] | None = None,
    act_label: str | None = None,
    rule_log: list[tuple[str, str, int, int]] | None = None,
    rules: frozenset[str] = frozenset(),
) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    """Slice 1-bit collision bitmaps strip-by-strip into contract collision dict + review entries."""
    width_cells = (width_px + TILE_SIZE - 1) // TILE_SIZE
    height_cells = (height_px + TILE_SIZE - 1) // TILE_SIZE
    bw, bh = width_cells * TILE_SIZE, height_cells * TILE_SIZE

    for name, im in [("a_full", a_full), ("b_full", b_full), ("a_top", a_top), ("b_top", b_top)]:
        if im.size != (bw, bh):
            raise ValueError(f"Bitmap {name} size {im.size} != expected {(bw, bh)}")

    tiles: list[dict[str, Any]] = []
    tile_to_idx: dict[tuple[tuple[int, ...], tuple[int, ...], int, str, bool], int] = {}
    layers_out: dict[str, list[list[int]]] = {"A": [], "B": []}
    review_entries: list[dict[str, Any]] = []
    label = act_label or str(source_info.get("frame_name", ""))

    # Process layer A then layer B in row-major order, one 16-px horizontal strip at a time
    for layer_name, full_im, top_im in [("A", a_full, a_top), ("B", b_full, b_top)]:
        full_bytes = full_im.convert("L").tobytes()
        top_bytes = top_im.convert("L").tobytes()
        if RULE_FILL_POCKETS in rules:
            full_bytes = fill_enclosed_pockets(full_bytes, top_bytes, bw, bh)
        full_bytes, notch_cells = fill_edge_notches(full_bytes, top_bytes, bw, bh)
        layer_cells: list[list[dict[str, Any] | None]] = []
        raw_non_empty: list[list[bool]] = []
        for cy in range(height_cells):
            y0 = cy * TILE_SIZE
            y1 = y0 + TILE_SIZE
            full_strip = full_bytes[y0 * bw : y1 * bw]
            top_strip = top_im.crop((0, y0, bw, y1)).convert("L").tobytes()
            cell_row: list[dict[str, Any] | None] = []
            raw_row: list[bool] = []
            for cx in range(width_cells):
                x0 = cx * TILE_SIZE
                full_grid = [
                    [1 if full_strip[r * bw + x0 + c] else 0 for c in range(TILE_SIZE)]
                    for r in range(TILE_SIZE)
                ]
                top_grid = [
                    [1 if top_strip[r * bw + x0 + c] else 0 for c in range(TILE_SIZE)]
                    for r in range(TILE_SIZE)
                ]
                has_raw = any(any(row) for row in full_grid) or any(any(row) for row in top_grid)
                raw_row.append(has_raw)
                tile, reason = analyze_cell_16x16(full_grid, top_grid)
                if tile is None and reason is not None and RULE_FILL_UNDER_THIN in rules:
                    full_grid = fill_under_thin_floors(full_grid)
                    top_grid = fill_under_thin_floors(top_grid)
                    tile, reason = analyze_cell_16x16(full_grid, top_grid)
                if RULE_EXTEND_NEAR_EDGE in rules and (
                    tile is None or not tile["widths_exact"]
                ):
                    tile, reason = analyze_cell_16x16(
                        full_grid, top_grid, extend_near_edge=True
                    )
                if tile is None:
                    cell_row.append(None)
                    if reason is not None:
                        review_entries.append(
                            {
                                "kind": "empty",
                                "act": label,
                                "frame_index": source_info.get("frame_index"),
                                "layer": layer_name,
                                "cx": cx,
                                "cy": cy,
                                "x_px": cx * TILE_SIZE,
                                "y_px": cy * TILE_SIZE,
                                "reason": reason,
                            }
                        )
                else:
                    if tile["solidity"] == "full" and is_short_surface(tile["heights"], tile["widths"]):
                        ctx_angle = compute_neighborhood_angle(full_bytes, bw, bh, cx, cy)
                        if ctx_angle is not None:
                            tile["angle"] = ctx_angle
                    if (cx, cy) in notch_cells and tile["angle"] != FLAGGED_ANGLE:
                        notch_angle = notch_cells[(cx, cy)]
                        if RULE_NOTCH_KEEPS_FACE not in rules or not _notch_angle_faces_away(
                            tile["widths"], notch_angle
                        ):
                            tile["angle"] = notch_angle
                    cell_row.append(tile)
                    if reason is not None:
                        review_entries.append(
                            {
                                "kind": "approx_widths",
                                "act": label,
                                "frame_index": source_info.get("frame_index"),
                                "layer": layer_name,
                                "cx": cx,
                                "cy": cy,
                                "x_px": cx * TILE_SIZE,
                                "y_px": cy * TILE_SIZE,
                                "reason": reason,
                            }
                        )
            layer_cells.append(cell_row)
            raw_non_empty.append(raw_row)

        # Post-pass: assign flat floor angle (0x00) to top outer edges of flat platforms
        # and L-shaped wall-floor inside corners flush with flat ground.
        edge_coords: list[tuple[int, int]] = []
        for cy in range(height_cells):
            for cx in range(width_cells):
                if _is_flat_platform_edge(layer_cells, raw_non_empty, cx, cy) or _is_flat_floor_wall_base(
                    layer_cells, cx, cy
                ):
                    edge_coords.append((cx, cy))
        for cx, cy in edge_coords:
            cell_tile = layer_cells[cy][cx]
            assert cell_tile is not None
            cell_tile["angle"] = 0

        # A256: ledges left with a wall angle, then grass fringes under ceilings.
        all_cells = [(cx, cy) for cy in range(height_cells) for cx in range(width_cells)]
        ledges = [c for c in all_cells if _is_exposed_wall_ledge(layer_cells, *c)]
        for cx, cy in ledges:
            layer_cells[cy][cx]["angle"] = 0
        # A608: flat platform tips whose neighborhood gave a false slope angle.
        flat_tips = [c for c in all_cells if _is_flat_platform_tip(layer_cells, raw_non_empty, *c)]
        for cx, cy in flat_tips:
            layer_cells[cy][cx]["angle"] = 0
        fringes = [c for c in all_cells if _is_ceiling_fringe(layer_cells, *c)]
        for cx, cy in fringes:
            layer_cells[cy][cx]["angle"] = CEILING_ANGLE
        tips = [(c, _ramp_tip_angle(layer_cells, *c)) for c in all_cells]
        for (cx, cy), angle in tips:
            if angle is not None:
                layer_cells[cy][cx]["angle"] = angle
        if rule_log is not None:
            for rule, coords in (("notch", sorted(notch_cells)), ("ledge", ledges), ("fringe", fringes)):
                rule_log.extend((rule, layer_name, cx, cy) for cx, cy in coords)

        layer_rows: list[list[int]] = []
        for cy in range(height_cells):
            row_indices: list[int] = []
            for cx in range(width_cells):
                tile = layer_cells[cy][cx]
                if tile is None:
                    row_indices.append(EMPTY_INDEX)
                else:
                    tkey = (
                        tuple(tile["heights"]),
                        tuple(tile["widths"]),
                        tile["angle"],
                        tile["solidity"],
                        tile["widths_exact"],
                    )
                    idx = tile_to_idx.get(tkey)
                    if idx is None:
                        idx = len(tiles)
                        tile_to_idx[tkey] = idx
                        tiles.append(tile)
                    row_indices.append(idx)
            layer_rows.append(row_indices)
        layers_out[layer_name] = layer_rows

    collision_doc = {
        "schema_version": SCHEMA_VERSION,
        "source": {
            "mfa": source_info["mfa"],
            "frame_index": source_info["frame_index"],
            "frame_name": source_info["frame_name"],
            "generator": GENERATOR_ID,
        },
        "tile_size": TILE_SIZE,
        "width_px": width_px,
        "height_px": height_px,
        "width_cells": width_cells,
        "height_cells": height_cells,
        "empty_index": EMPTY_INDEX,
        "flagged_angle": FLAGGED_ANGLE,
        "tiles": tiles,
        "layers": layers_out,
        "layer_switchers": list(layer_switchers or []),
    }
    return collision_doc, review_entries


def format_collision_json(collision_doc: dict[str, Any]) -> str:
    """Serialize collision.json deterministically with one row per line in layers.A/B."""
    lines: list[str] = ["{"]
    lines.append(f'  "schema_version": {json.dumps(collision_doc["schema_version"])},')
    lines.append('  "source": {')
    src = collision_doc["source"]
    lines.append(f'    "mfa": {json.dumps(src["mfa"], ensure_ascii=False)},')
    lines.append(f'    "frame_index": {json.dumps(src["frame_index"])},')
    lines.append(f'    "frame_name": {json.dumps(src["frame_name"], ensure_ascii=False)},')
    lines.append(f'    "generator": {json.dumps(src["generator"], ensure_ascii=False)}')
    lines.append("  },")
    for k in ("tile_size", "width_px", "height_px", "width_cells", "height_cells", "empty_index", "flagged_angle"):
        lines.append(f'  "{k}": {json.dumps(collision_doc[k])},')

    # Tiles (compact per tile for readability & clean diffs)
    tiles = collision_doc["tiles"]
    if not tiles:
        lines.append('  "tiles": [],')
    else:
        lines.append('  "tiles": [')
        for i, t in enumerate(tiles):
            comma = "," if i + 1 < len(tiles) else ""
            t_str = (
                f'    {{"heights": {json.dumps(t["heights"], separators=(", ", ": "))}, '
                f'"widths": {json.dumps(t["widths"], separators=(", ", ": "))}, '
                f'"angle": {t["angle"]}, '
                f'"solidity": {json.dumps(t["solidity"])}, '
                f'"widths_exact": {json.dumps(t["widths_exact"])}}}{comma}'
            )
            lines.append(t_str)
        lines.append("  ],")

    # Layers: strictly one row per line for git diff
    lines.append('  "layers": {')
    for li, lname in enumerate(("A", "B")):
        rows = collision_doc["layers"][lname]
        lcomma = "," if li == 0 else ""
        if not rows:
            lines.append(f'    "{lname}": []{lcomma}')
        else:
            lines.append(f'    "{lname}": [')
            for ri, row in enumerate(rows):
                rcomma = "," if ri + 1 < len(rows) else ""
                lines.append("      " + json.dumps(row, separators=(",", ":")) + rcomma)
            lines.append(f"    ]{lcomma}")
    lines.append("  },")

    # Layer switchers
    switchers = collision_doc["layer_switchers"]
    if not switchers:
        lines.append('  "layer_switchers": []')
    else:
        lines.append('  "layer_switchers": [')
        for i, sw in enumerate(switchers):
            comma = "," if i + 1 < len(switchers) else ""
            lines.append("    " + json.dumps(sw, ensure_ascii=False, separators=(", ", ": ")) + comma)
        lines.append("  ]")

    lines.append("}")
    return "\n".join(lines) + "\n"


def compute_stats(collision_doc: dict[str, Any], review_entries: list[dict[str, Any]]) -> dict[str, Any]:
    """Compute summary counts required for acceptance criteria and delivery reporting."""
    tiles = collision_doc["tiles"]
    tile_is_top = [t["solidity"] == "top_only" for t in tiles]
    tile_has_neg = [
        any(h < 0 for h in t["heights"]) or any(w < 0 for w in t["widths"])
        for t in tiles
    ]
    tile_widths_approx = [not t["widths_exact"] for t in tiles]

    layer_non_empty: dict[str, int] = {}
    layer_top_only: dict[str, int] = {}
    layer_negative: dict[str, int] = {}
    layer_widths_approx: dict[str, int] = {}
    for lname in ("A", "B"):
        ne = 0
        to = 0
        neg = 0
        wa = 0
        for row in collision_doc["layers"][lname]:
            for idx in row:
                if idx != EMPTY_INDEX:
                    ne += 1
                    if tile_is_top[idx]:
                        to += 1
                    if tile_has_neg[idx]:
                        neg += 1
                    if tile_widths_approx[idx]:
                        wa += 1
        layer_non_empty[lname] = ne
        layer_top_only[lname] = to
        layer_negative[lname] = neg
        layer_widths_approx[lname] = wa

    empty_entries = [e for e in review_entries if e.get("kind", "empty") == "empty"]
    approx_entries = [e for e in review_entries if e.get("kind") == "approx_widths"]

    def _summarize(entries: list[dict[str, Any]]) -> tuple[dict[str, int], dict[str, dict[str, int]]]:
        by_reason: dict[str, int] = {}
        by_layer_reason: dict[str, dict[str, int]] = {"A": {}, "B": {}}
        for e in entries:
            r = e["reason"]
            by_reason[r] = by_reason.get(r, 0) + 1
            lmap = by_layer_reason[e["layer"]]
            lmap[r] = lmap.get(r, 0) + 1
        return (
            dict(sorted(by_reason.items(), key=lambda kv: (-kv[1], kv[0]))),
            {
                ln: dict(sorted(m.items(), key=lambda kv: (-kv[1], kv[0])))
                for ln, m in by_layer_reason.items()
            },
        )

    empty_by_reason, empty_by_layer_reason = _summarize(empty_entries)
    approx_by_reason, approx_by_layer_reason = _summarize(approx_entries)

    sw_counts: dict[str, int] = {"to_a": 0, "to_b": 0, "toggle": 0}
    for sw in collision_doc["layer_switchers"]:
        sw_counts[sw["kind"]] = sw_counts.get(sw["kind"], 0) + 1

    return {
        "frame_index": collision_doc["source"]["frame_index"],
        "frame_name": collision_doc["source"]["frame_name"],
        "width_px": collision_doc["width_px"],
        "height_px": collision_doc["height_px"],
        "width_cells": collision_doc["width_cells"],
        "height_cells": collision_doc["height_cells"],
        "distinct_tiles": len(tiles),
        "distinct_top_only_tiles": sum(1 for x in tile_is_top if x),
        "distinct_negative_tiles": sum(1 for x in tile_has_neg if x),
        "distinct_widths_approx_tiles": sum(1 for x in tile_widths_approx if x),
        "non_empty_cells": layer_non_empty,
        "top_only_cells": layer_top_only,
        "negative_cells": layer_negative,
        "widths_exact_false_cells": layer_widths_approx,
        "empty_review_total": len(empty_entries),
        "empty_review_by_reason": empty_by_reason,
        "empty_review_by_layer_reason": empty_by_layer_reason,
        "approx_review_total": len(approx_entries),
        "approx_review_by_reason": approx_by_reason,
        "approx_review_by_layer_reason": approx_by_layer_reason,
        "layer_switchers": sw_counts,
    }


def _append_review_section(
    lines: list[str],
    heading: str,
    description: str,
    entries: list[dict[str, Any]],
) -> None:
    """Append one review section (summary by reason, breakdown by act/layer, cell list)."""
    lines.append(f"## {heading}")
    lines.append("")
    lines.append(description)
    lines.append("")
    lines.append(f"**Total de entradas (acto × capa):** {len(entries)}")
    lines.append("")

    global_by_reason: dict[str, int] = {}
    by_act_layer_reason: dict[tuple[str, str], dict[str, int]] = {}
    for e in entries:
        r = e["reason"]
        global_by_reason[r] = global_by_reason.get(r, 0) + 1
        key = (e["act"], e["layer"])
        m = by_act_layer_reason.setdefault(key, {})
        m[r] = m.get(r, 0) + 1

    lines.append("### Resumen por motivo")
    lines.append("")
    lines.append("| Motivo | Conteo total |")
    lines.append("|---|---:|")
    for rsn, cnt in sorted(global_by_reason.items(), key=lambda kv: (-kv[1], kv[0])):
        lines.append(f"| `{rsn}` | {cnt} |")
    lines.append("")

    lines.append("### Desglose por acto y capa")
    lines.append("")
    lines.append("| Acto | Capa | Motivo | Conteo |")
    lines.append("|---|---|---|---:|")
    for (act, layer), rmap in sorted(by_act_layer_reason.items()):
        for rsn, cnt in sorted(rmap.items(), key=lambda kv: (-kv[1], kv[0])):
            lines.append(f"| {act} | {layer} | `{rsn}` | {cnt} |")
    lines.append("")

    lines.append("### Lista de celdas")
    lines.append("")
    lines.append("| Acto | Capa | cx | cy | x (px) | y (px) | Motivo |")
    lines.append("|---|---|---:|---:|---:|---:|---|")
    for e in sorted(entries, key=lambda x: (x["act"], x["layer"], x["cy"], x["cx"])):
        lines.append(
            f"| {e['act']} | {e['layer']} | {e['cx']} | {e['cy']} | {e['x_px']} | {e['y_px']} | `{e['reason']}` |"
        )
    lines.append("")


def write_review_markdown(
    out_path: Path,
    all_review_entries: list[dict[str, Any]],
) -> None:
    """Write docs/colision_revisar.md in two sections: empty cells and approximate-width cells."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    empty_entries = [e for e in all_review_entries if e.get("kind", "empty") == "empty"]
    approx_entries = [e for e in all_review_entries if e.get("kind") == "approx_widths"]

    lines: list[str] = [
        "# Celdas de colisión para revisión",
        "",
        "Generado automáticamente por `tools/fusion/build_collision.py` (regla 3.1 de `docs/PLAN.md`).",
        "",
    ]
    _append_review_section(
        lines,
        "Celdas vacías (no representables)",
        "Celdas con al menos un motivo `columna_*` (alturas no representables sin aproximar). Quedan vacías (`-1`) en su capa correspondiente.",
        empty_entries,
    )
    _append_review_section(
        lines,
        "Celdas con anchos aproximados",
        "Celdas con `heights` exactos pero con algún motivo `fila_*`. Sí se escriben en `collision.json` con `widths_exact = false` y `widths` aproximados por tramos contiguos desde los bordes izquierdo y derecho.",
        approx_entries,
    )

    out_path.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def render_review_images(
    collision_doc: dict[str, Any],
    review_entries: list[dict[str, Any]],
    a_full: Image.Image,
    b_full: Image.Image,
    a_top: Image.Image,
    b_top: Image.Image,
    preview_path: Path,
    visual_out_dir: Path,
    act_tag: str,
    loop1_crop: tuple[int, int, int, int] | None = None,
    zone_id: str = zones.DEFAULT_ZONE_ID,
) -> dict[str, Any]:
    """Render per-layer overlay and pixel-difference PNGs (plus optional Loop 1 crops)."""
    visual_out_dir.mkdir(parents=True, exist_ok=True)
    w_px = collision_doc["width_px"]
    h_px = collision_doc["height_px"]
    w_cells = collision_doc["width_cells"]
    h_cells = collision_doc["height_cells"]
    bw, bh = w_cells * TILE_SIZE, h_cells * TILE_SIZE
    tiles = collision_doc["tiles"]

    # Precompute 16x16 1-bit masks from heights for each palette tile
    tile_masks_1bit: list[Image.Image] = []
    for t in tiles:
        grid = reconstruct_from_heights(t["heights"])
        im = Image.new("1", (TILE_SIZE, TILE_SIZE), 0)
        px = bytearray(TILE_SIZE * TILE_SIZE)
        for r in range(TILE_SIZE):
            off = r * TILE_SIZE
            row = grid[r]
            for c in range(TILE_SIZE):
                if row[c]:
                    px[off + c] = 255
        im = Image.frombytes("L", (TILE_SIZE, TILE_SIZE), bytes(px)).convert("1")
        tile_masks_1bit.append(im)

    empty_review_by_layer: dict[str, set[tuple[int, int]]] = {"A": set(), "B": set()}
    for e in review_entries:
        if e.get("kind", "empty") == "empty":
            empty_review_by_layer[e["layer"]].add((e["cx"], e["cy"]))

    with Image.open(preview_path) as base_im:
        base_rgb = base_im.convert("RGB")
        # Dim background slightly (60%) so collision overlay stands out cleanly
        base_dim = base_rgb.point(lambda v: (v * 6) // 10)

    results: dict[str, Any] = {}

    for lname, orig_full, orig_top in [("A", a_full, a_top), ("B", b_full, b_top)]:
        recon_full = Image.new("1", (bw, bh), 0)
        recon_top = Image.new("1", (bw, bh), 0)
        recon_approx = Image.new("1", (bw, bh), 0)
        approx_cells: list[tuple[int, int]] = []
        rows = collision_doc["layers"][lname]

        for cy in range(h_cells):
            y0 = cy * TILE_SIZE
            row = rows[cy]
            for cx in range(w_cells):
                idx = row[cx]
                if idx == EMPTY_INDEX:
                    continue
                x0 = cx * TILE_SIZE
                tm = tile_masks_1bit[idx]
                t = tiles[idx]
                if t["solidity"] == "top_only":
                    recon_top.paste(1, (x0, y0, x0 + TILE_SIZE, y0 + TILE_SIZE), tm)
                    if not t["widths_exact"]:
                        approx_cells.append((cx, cy))
                elif not t["widths_exact"]:
                    recon_approx.paste(1, (x0, y0, x0 + TILE_SIZE, y0 + TILE_SIZE), tm)
                    approx_cells.append((cx, cy))
                else:
                    recon_full.paste(1, (x0, y0, x0 + TILE_SIZE, y0 + TILE_SIZE), tm)

        # 1) Overlay on dimmed B2 preview (all reconstructed from heights):
        #    - full solid (widths_exact=true): bright green (0, 230, 80)
        #    - top_only: bright yellow (255, 220, 0) (same as B3)
        #    - widths_exact=false: bright yellow (255, 240, 0) solid pixels + amber outline (255, 160, 0)
        #    - empty review cells (columna_*): magenta box (255, 0, 200) + white outline
        overlay = base_dim.copy()
        rf_crop = recon_full.crop((0, 0, w_px, h_px))
        rt_crop = recon_top.crop((0, 0, w_px, h_px))
        ra_crop = recon_approx.crop((0, 0, w_px, h_px))
        overlay.paste((0, 230, 80), (0, 0, w_px, h_px), rf_crop)
        overlay.paste((255, 220, 0), (0, 0, w_px, h_px), rt_crop)
        overlay.paste((255, 240, 0), (0, 0, w_px, h_px), ra_crop)
        draw_ov = ImageDraw.Draw(overlay)
        for cx, cy in approx_cells:
            x0 = cx * TILE_SIZE
            y0 = cy * TILE_SIZE
            x1 = min(w_px - 1, x0 + TILE_SIZE - 1)
            y1 = min(h_px - 1, y0 + TILE_SIZE - 1)
            if x0 <= x1 and y0 <= y1:
                draw_ov.rectangle([x0, y0, x1, y1], outline=(255, 160, 0))
        for cx, cy in sorted(empty_review_by_layer[lname]):
            x0 = cx * TILE_SIZE
            y0 = cy * TILE_SIZE
            x1 = min(w_px - 1, x0 + TILE_SIZE - 1)
            y1 = min(h_px - 1, y0 + TILE_SIZE - 1)
            if x0 <= x1 and y0 <= y1:
                draw_ov.rectangle([x0, y0, x1, y1], fill=(255, 0, 200), outline=(255, 255, 255))

        ov_path = visual_out_dir / f"{zone_id}_{act_tag}_layer{lname}_overlay.png"
        overlay.save(ov_path, format="PNG", optimize=True)

        loop_crop_path = None
        if loop1_crop is not None:
            loop_crop_path = visual_out_dir / f"{zone_id}_{act_tag}_loop1_layer{lname}.png"
            overlay.crop(loop1_crop).save(loop_crop_path, format="PNG", optimize=True)

        # 2) Difference image against original rasterization (reconstructed from heights):
        #    - matching solid: dark green (0, 80, 30)
        #    - mismatching pixels: bright red (255, 0, 0)
        #    - matching empty: black (0, 0, 0)
        diff_img = Image.new("RGB", (w_px, h_px), (0, 0, 0))
        diff_outside_review = 0
        diff_inside_review = 0
        rev_set = empty_review_by_layer[lname]

        for cy in range(h_cells):
            y0 = cy * TILE_SIZE
            y1 = min(h_px, y0 + TILE_SIZE)
            sh = y1 - y0
            if sh <= 0:
                continue
            of_b = orig_full.crop((0, y0, w_px, y1)).convert("L").tobytes()
            ot_b = orig_top.crop((0, y0, w_px, y1)).convert("L").tobytes()
            rf_b = recon_full.crop((0, y0, w_px, y1)).convert("L").tobytes()
            rt_b = recon_top.crop((0, y0, w_px, y1)).convert("L").tobytes()
            ra_b = recon_approx.crop((0, y0, w_px, y1)).convert("L").tobytes()
            strip_rgb = bytearray(w_px * sh * 3)
            for i in range(w_px * sh):
                o_sol = 1 if (of_b[i] or ot_b[i]) else 0
                r_sol = 1 if (rf_b[i] or rt_b[i] or ra_b[i]) else 0
                if o_sol != r_sol:
                    strip_rgb[i * 3] = 255
                    cx = (i % w_px) // TILE_SIZE
                    if (cx, cy) in rev_set:
                        diff_inside_review += 1
                    else:
                        diff_outside_review += 1
                elif o_sol:
                    strip_rgb[i * 3 + 1] = 80
                    strip_rgb[i * 3 + 2] = 30
            diff_strip = Image.frombytes("RGB", (w_px, sh), bytes(strip_rgb))
            diff_img.paste(diff_strip, (0, y0))

        diff_path = visual_out_dir / f"{zone_id}_{act_tag}_layer{lname}_diff.png"
        diff_img.save(diff_path, format="PNG", optimize=True)

        results[lname] = {
            "overlay_path": str(ov_path),
            "diff_path": str(diff_path),
            "loop1_crop_path": str(loop_crop_path) if loop_crop_path else None,
            "diff_pixels_outside_review": diff_outside_review,
            "diff_pixels_inside_review": diff_inside_review,
        }

    return results


def build_act_collision(
    mfa_path: Path,
    frame_index: int,
    classification_path: Path,
    out_json_path: Path,
    images_dir: Path | None = None,
    rule_log: list[tuple[str, str, int, int]] | None = None,
) -> tuple[dict[str, Any], list[dict[str, Any]], tuple[Image.Image, Image.Image, Image.Image, Image.Image]]:
    """Build and write collision.json for one frame index from an .mfa."""
    cls_map = load_classification(classification_path, frame_index)
    instance_overrides = load_instance_overrides(classification_path, frame_index)
    with mfa_reader.MFAReader(mfa_path) as mfa:
        frame = mfa.read_frame(frame_index)
        a_full, b_full, a_top, b_top, switchers = rasterize_frame_collision(
            mfa, frame, cls_map, images_dir=images_dir, instance_overrides=instance_overrides
        )
        source_info = {
            "mfa": mfa.path.name,
            "frame_index": frame.index,
            "frame_name": frame.name,
        }
    collision_doc, review_entries = build_collision_from_bitmaps(
        width_px=frame.width,
        height_px=frame.height,
        a_full=a_full,
        b_full=b_full,
        a_top=a_top,
        b_top=b_top,
        source_info=source_info,
        layer_switchers=switchers,
        act_label=frame.name,
        rule_log=rule_log,
        rules=load_rules(classification_path),
    )
    out_json_path.parent.mkdir(parents=True, exist_ok=True)
    out_json_path.write_text(format_collision_json(collision_doc), encoding="utf-8", newline="\n")
    return collision_doc, review_entries, (a_full, b_full, a_top, b_top)


def _cmd_build(args: argparse.Namespace) -> int:
    rule_log: list[tuple[str, str, int, int]] = []
    doc, reviews, bitmaps = build_act_collision(
        rule_log=rule_log,
        mfa_path=args.mfa,
        frame_index=args.frame_index,
        classification_path=args.classification,
        out_json_path=args.out,
        images_dir=args.images,
    )
    stats = compute_stats(doc, reviews)
    print(json.dumps(stats, ensure_ascii=False, indent=2))
    for rule in ("notch", "ledge", "fringe"):
        hits = [e for e in rule_log if e[0] == rule]
        examples = [f"{e[1]}({e[2] * TILE_SIZE},{e[3] * TILE_SIZE})" for e in hits[:: max(1, len(hits) // 5)][:5]]
        print(f"Rule {rule}: {len(hits)} cells, e.g. {' '.join(examples)}")
    if args.review_md:
        write_review_markdown(args.review_md, reviews)
        print(f"Wrote review markdown: {args.review_md} ({len(reviews)} entries)")
    if args.preview and args.visual_out_dir:
        tag = args.act_tag or f"frame{args.frame_index}"
        crop = zones.FINAL_FALL.acts[0].loop_crop if args.loop1_crop else None
        vis_res = render_review_images(
            doc, reviews, bitmaps[0], bitmaps[1], bitmaps[2], bitmaps[3],
            args.preview, args.visual_out_dir, tag, loop1_crop=crop
        )
        print(json.dumps(vis_res, ensure_ascii=False, indent=2))
    return 0


def _cmd_build_zone(args: argparse.Namespace) -> int:
    zone = zones.get_zone(args.zone)
    all_reviews: list[dict[str, Any]] = []
    summary: dict[str, Any] = {}

    for act in zone.acts:
        tag, fi, loop_crop = act.tag, act.frame_index, act.loop_crop
        out_json = (args.out_dir or zone.assets_dir / "collision") / f"{tag}.json"
        doc, reviews, bitmaps = build_act_collision(
            mfa_path=args.mfa,
            frame_index=fi,
            classification_path=args.classification or zone.collision_cls_path,
            out_json_path=out_json,
            images_dir=args.images,
        )
        all_reviews.extend(reviews)
        st = compute_stats(doc, reviews)
        st["json_bytes"] = out_json.stat().st_size

        if args.previews_dir and args.visual_out_dir:
            prev_path = args.previews_dir / f"{zone.id}_{tag}.png"
            st["visual_review"] = render_review_images(
                doc, reviews, bitmaps[0], bitmaps[1], bitmaps[2], bitmaps[3],
                prev_path, args.visual_out_dir, tag, loop1_crop=loop_crop, zone_id=zone.id
            )
        summary[tag] = st

    if args.review_md:
        write_review_markdown(args.review_md, all_reviews)
        summary["review_md"] = str(args.review_md)
        summary["total_review_entries"] = len(all_reviews)

    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build 16x16 Sonic collision maps from Fusion .mfa")
    sub = parser.add_subparsers(dest="command", required=True)

    p_build = sub.add_parser("build", help="Build collision.json for a single frame index")
    p_build.add_argument("--mfa", type=Path, required=True, help="Path to extracted .mfa")
    p_build.add_argument("--frame-index", type=int, required=True, help="0-based frame index")
    p_build.add_argument("--classification", type=Path, required=True, help="Object classification JSON")
    p_build.add_argument("--out", type=Path, required=True, help="Output collision.json path")
    p_build.add_argument("--images", type=Path, default=None, help="Optional DUMP/Images directory")
    p_build.add_argument("--review-md", type=Path, default=None, help="Optional colision_revisar.md output")
    p_build.add_argument("--preview", type=Path, default=None, help="Optional B2 preview PNG for overlay")
    p_build.add_argument("--visual-out-dir", type=Path, default=None, help="Optional dir for overlay/diff PNGs")
    p_build.add_argument("--act-tag", type=str, default=None, help="Optional tag for visual output filenames")
    p_build.add_argument("--loop1-crop", action="store_true", help="Also crop Act 1 Loop 1")
    p_build.set_defaults(func=_cmd_build)

    # "build-final-fall" is the name older documentation uses.
    p_ff = sub.add_parser(
        "build-zone",
        aliases=["build-final-fall"],
        help="Build both acts of a zone, review markdown, and visual PNGs",
    )
    p_ff.add_argument("--mfa", type=Path, required=True, help="Path to extracted .mfa")
    zones.add_zone_argument(p_ff)
    p_ff.add_argument("--classification", type=Path, default=None, help="Default: <zone>_collision_objects.json")
    p_ff.add_argument("--out-dir", type=Path, default=None, help="Default: port/assets/<zone>/collision")
    p_ff.add_argument("--images", type=Path, default=None, help="Optional DUMP/Images directory")
    p_ff.add_argument("--review-md", type=Path, default=None, help="Output path for docs/colision_revisar.md")
    p_ff.add_argument("--previews-dir", type=Path, default=None, help="B2 previews directory")
    p_ff.add_argument("--visual-out-dir", type=Path, default=None, help="Output directory for visual review PNGs")
    p_ff.set_defaults(func=_cmd_build_zone)

    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
