"""Run with python3 game/tests/test_car_wheels.py after baking the cars."""
from pathlib import Path
import struct
import sys
import unittest

import numpy as np

GAME = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(GAME / "tools"))
from car_smooth import normals
from car_wheels import INNER_LIGHTS, PILLAR_ROWS, TAIL_LIGHTS, partition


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

    def test_smoothing_keeps_real_edges(self):
        # A roof with a 3 cm dent beside an upright side: the dent evens out, the edge stays.
        roof = lambda x, z: [x, .03 if (x, z) == (1, 1) else 0., z]
        quads = [[roof(x, z), roof(x, z+1), roof(x+1, z+1), roof(x+1, z)] for x in (0, 1) for z in (0, 1)]
        quads += [[[0, 0, z], [0, -1, z], [0, -1, z+1], [0, 0, z+1]] for z in (0, 1)]
        out = normals(np.array([[q[0], q[i], q[i+1]] for q in quads for i in (1, 2)], float))
        self.assertGreater(out[:8, :, 1].min(), np.cos(np.radians(1.5)))
        self.assertGreater(np.abs(out[8:, :, 0]).min(), .999)

    def test_every_corner_has_a_normal(self):
        for path in sorted((GAME / "assets").glob("*.car")):
            data, at, sizes = path.read_bytes(), 0, []
            for _ in range(9):
                sizes.append(struct.unpack_from("<I", data, at)[0])
                at += 4 + sizes[-1]*12
            n = np.frombuffer(data, "<f4", offset=at+16).reshape(-1, 3)
            self.assertEqual(len(n), sizes[0] + sizes[1], path.stem)
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-5)

    def rear_parts(self, model, limit=-1.89):
        with (GAME / "assets" / (model + ".car")).open("rb") as f:
            parts = []
            for _ in range(6):
                count, = struct.unpack("<I", f.read(4))
                tris = np.fromfile(f, "<f4", count*3).reshape(-1, 3, 3)
                parts.append(tris[(tris[:, :, 2] < limit).all(axis=1)])
            return parts

    def test_tail_light_coverage(self):
        for model in TAIL_LIGHTS:
            parts = self.rear_parts(model)
            expected = sum((b-a+d-c)*(high-low)/2
                           for sections in (TAIL_LIGHTS[model], INNER_LIGHTS.get(model, []))
                           for (low, a, b), (high, c, d) in zip(sections, sections[1:]))
            if model == "estate90":
                expected -= 2*.010*((.53-.321) + (.757-.546))  # dark row dividers
            for side in (-1, 1):
                areas = []
                for tris in (parts[3], parts[5]):  # clear and red lenses
                    lamp = tris[(side*tris[:, :, 0] > 0).all(axis=1)]
                    areas.append(-projected_area(lamp))
                self.assertGreater(min(areas), 0, model)
                self.assertAlmostEqual(sum(areas), expected, places=6, msg=model)

    def test_pillar_seams(self):
        for model, rows in PILLAR_ROWS.items():
            body, glass, trim, clear, _, red = self.rear_parts(model, -1.7)
            skin = np.vstack([body, glass]).reshape(-1, 3)
            seals = trim.reshape(-1, 3)
            for side in (-1, 1):
                for i, (y, a, b, z) in enumerate(rows):
                    for x in (a, b):
                        point = (side*x, y, z)
                        self.assertTrue(np.isclose(seals, point).all(axis=1).any(), point)
                        if model == "suv00" and i == 1 and x == b:
                            continue  # midpoint of a continuous edge
                        self.assertTrue(np.isclose(skin, point).all(axis=1).any(), point)
                lenses = np.vstack([clear, red])
                lens = lenses[(side*lenses[:, :, 0] > 0).all(axis=1)]
                x, y, _ = lens.reshape(-1, 3).T
                heights, inner, outer, _ = zip(*rows)
                self.assertTrue((side*x > np.interp(y, heights, inner)).all(), model)
                self.assertTrue((side*x < np.interp(y, heights, outer)).all(), model)

    def test_suv_rear_glass(self):
        # The whole pane should fill the trapezoid between the lamps.
        glass = self.rear_parts("suv00", -1.7)[1]
        x, y, z = glass.transpose(2, 0, 1)
        np.testing.assert_allclose(z, -2.114 + .725*(y-1.188), atol=1e-6)
        self.assertTrue((abs(x) <= .613 - .4*(y-1.188) + 1e-6).all())
        self.assertAlmostEqual(-projected_area(glass), (.6054+.461)*(1.568-1.207), places=6)

    def test_sedan_rear(self):
        parts = self.rear_parts("sedan240")
        # Six lens cells per side. Check that the entire panel is covered
        # exactly once, including the dividers and the area behind the plate.
        panel = np.concatenate([parts[i] for i in (0, 2, 3, 5)])
        panel = panel[np.isclose(panel[:, :, 2], -2.23).all(axis=1)]
        self.assertAlmostEqual(-projected_area(panel), 1.584*(.895-.646), places=6)
        for side in (-1, 1):
            red = parts[5][(side*parts[5][:, :, 0] > 0).all(axis=1)]
            self.assertEqual(len(red), 10)
        bumper = np.concatenate([parts[2], parts[3]])
        face = bumper[np.isclose(bumper[:, :, 2], -2.297).all(axis=1)]
        self.assertAlmostEqual(-projected_area(face), 1.74*(.646-.434), places=6)


if __name__ == "__main__":
    unittest.main()
