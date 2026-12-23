"""game/data/regions.json: closed vocabulary, sane shares, and every profile tied to evidence in catalog.json."""
import json
import unittest
from pathlib import Path

HERE = Path(__file__).parent
LOOK = {"facades", "shed", "barn", "tile", "black", "brick", "box", "barn_metal", "no_gutter"}
PLAN = {"layout": {"works_street", "irregular", "rings", "grid", "along_road", "closed_street", "terraces", "clustered", "row_village"},
        "house": {"mid_plot", "on_street"}, "outhouses": {"by_the_row", "back_lane", "on_street", "in_yard"}}
EXTRAS = {"picket_fence", "hedge", "park", "avenue", "stone_wall", "front_garden", "large_trees"}


class Regions(unittest.TestCase):
    def test_profiles(self):
        data = json.loads((HERE / "../../game/data/regions.json").read_text(encoding="utf-8"))
        known = {r["id"] for r in json.loads((HERE / "catalog.json").read_text(encoding="utf-8"))["records"]}
        profiles = data["profiles"]
        for name, p in profiles.items():
            with self.subTest(name):
                self.assertLessEqual(set(p), {"at", "reach_km", "records", "base", "look", "basis", "plan"})
                self.assertTrue(p["records"] and set(p["records"]) <= known)
                self.assertTrue(0 < p["reach_km"] <= 60 and p["at"])
                for lat, lon in p["at"].values():
                    self.assertTrue(54 < lat < 72 and 4 < lon < 32)
                look = p.get("look", {})
                self.assertLessEqual(set(look), LOOK)
                if "base" in p:
                    self.assertEqual(set(profiles[p["base"]]["look"]) & (LOOK - {"shed", "barn"}), LOOK - {"shed", "barn"})
                elif look:
                    self.assertLessEqual(LOOK - {"shed", "barn"}, set(look))
                self.assertLessEqual(set(p.get("basis", {}).values()), {"counted", "described", "guess"})
                self.assertLessEqual(set(p.get("basis", {})), {*look, *p.get("plan", {})})
                for table in look.get("facades", []) + ([look["shed"]] if "shed" in look else []):
                    shares = [row[0] for row in table]
                    self.assertEqual(shares, sorted(shares))
                    self.assertEqual(shares[-1], 1)
                    self.assertTrue(all(kind in {"wood", "plaster", "brick"} for _, _, kind in table))
                for tile, black in zip(look.get("tile", []), look.get("black", [])):
                    self.assertTrue(0 <= tile <= black <= 1)
                plan = p.get("plan", {})
                self.assertLessEqual(set(plan), {*PLAN, "extras", "storeys", "plot_m2", "oldest", "enclosure"})
                shares = [share for share, _ in plan.get("enclosure", [[1, ""]])]
                self.assertTrue(shares == sorted(shares) and shares[-1] == 1)
                self.assertLessEqual({kind for _, kind in plan.get("enclosure", [])}, {"picket", "hedge", "low_hedge"})
                self.assertTrue(all(plan[k] in PLAN[k] for k in PLAN if k in plan))
                self.assertLessEqual(set(plan.get("extras", [])), EXTRAS)


if __name__ == "__main__":
    unittest.main()
