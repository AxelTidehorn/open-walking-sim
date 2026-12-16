"""Run with python3 game/tests/test_car_wheels.py after baking the cars."""
from pathlib import Path
import struct
import sys
import unittest

import numpy as np

GAME = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(GAME / "tools"))
from car_wheels import TAIL_LIGHTS, partition


def projected_area(tris):
    a, b, c = tris.transpose(1, 0, 2)
    return np.cross(b-a, c-a)[:, 2].sum() / 2


class CarGeometry(unittest.TestCase):
    def test_cut_through_vertex(self):
        # Both halves must retain the vertex on the plane, including on
        # subsequent cuts along a boundary shared by two lamp sections.
        tri = np.array([[[-1., 0, 0], [1., 0, 0], [0, 1., 0]]])
        outside, inside = partition(tri, [([1, 0, 0], 0)])
        self.assertAlmostEqual(projected_area(outside), .5)
        self.assertAlmostEqual(projected_area(inside), .5)

    def test_tail_light_coverage(self):
        for model, sections in TAIL_LIGHTS.items():
            with (GAME / "assets" / (model + ".car")).open("rb") as f:
                for _ in range(6):  # sixth material is the rear lights
                    count, = struct.unpack("<I", f.read(4))
                    tris = np.fromfile(f, "<f4", count*3).reshape(-1, 3, 3)
            expected = sum((b-a+d-c)*(high-low)/2
                           for (low, a, b), (high, c, d) in zip(sections, sections[1:]))
            self.assertLessEqual(tris[:, :, 2].max(), -1.90, model)
            for side in (-1, 1):
                lamp = tris[(side*tris[:, :, 0] > 0).all(axis=1)]
                self.assertAlmostEqual(-projected_area(lamp), expected, places=6, msg=model)


if __name__ == "__main__":
    unittest.main()
