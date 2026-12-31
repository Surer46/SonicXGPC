"""port/assets/opaque_bounds.json matches the images it was measured from (A583)."""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT / "tools" / "fusion") not in sys.path:
    sys.path.insert(0, str(ROOT / "tools" / "fusion"))

import export_opaque_bounds as exporter  # noqa: E402

PORT = ROOT / "port"


class TestOpaqueBounds(unittest.TestCase):
    def test_committed_file_is_the_export(self) -> None:
        committed = (PORT / exporter.OUTPUT_NAME).read_bytes().replace(b"\r\n", b"\n")
        self.assertEqual(committed, exporter.build(PORT).encode("utf-8"))

    def test_bottoms_match_the_rectangles(self) -> None:
        data = json.loads((PORT / exporter.OUTPUT_NAME).read_text(encoding="utf-8"))
        self.assertTrue(data["bottoms"])
        for path, rows in data["bottoms"].items():
            x, y, width, height = data["images"][path]
            self.assertEqual(len(rows), width, path)
            if width:
                self.assertEqual(max(rows), y + height - 1, path)

    def test_measure_and_bottom_rows(self) -> None:
        alpha = Image.new("L", (5, 4), 0)
        for point in [(1, 1), (1, 2), (3, 3)]:
            alpha.putpixel(point, 1)
        self.assertEqual(exporter.bottom_rows(alpha, [1, 1, 3, 3]), [2, -1, 3])


if __name__ == "__main__":
    unittest.main()
