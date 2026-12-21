import copy
import json
import unittest

from profile_pack import (ROOT, LIMIT, compile_preview, encoded, read_preview,
                          select_preview, sha, measure)


class PreviewTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalogue = json.loads((ROOT / "catalog.json").read_text())

    def load(self, country="SE"):
        raw = compile_preview(self.catalogue, country)
        return read_preview(raw, sha(raw), country)

    def rejected(self, raw, country="SE"):
        with self.assertRaises(ValueError):
            read_preview(raw, sha(raw), country)

    def test_exact_context_and_presence(self):
        se = self.load()
        for presence in ("unknown", "absent", None):
            self.assertIsNone(select_preview(se, "SE", "M1", "centre_line", "built_up", presence))
        for context in ("unknown", "speed_le_50_kmh", None):
            self.assertIsNone(select_preview(se, "SE", "M1", "centre_line", context, "present"))
        r = select_preview(se, "SE", "M1", "centre_line", "outside_built_up", "present")
        self.assertEqual(r["reference"]["gap_mm"], 9000)
        self.assertIsNone(r["width_mm"])
        self.assertEqual(r["status"], "width_unresolved")
        no = self.load("NO")
        r = select_preview(no, "NO", "1000", "centre_line", "speed_le_50_kmh", "present")
        self.assertEqual((r["width_mm"], r["reference"]["colour"]), (100, "yellow"))
        self.assertEqual(select_preview(no, "NO", "1000", "lane_line", "speed_le_50_kmh",
                                        "present")["reference"]["colour"], "white")

    def test_explicit_width_wins_and_conflict_is_reported(self):
        pack = self.load()
        for value, status in ((100, "explicit_width"), (120, "width_conflict")):
            r = select_preview(pack, "SE", "M1", "centre_line", "built_up", "present", value)
            self.assertEqual((r["width_mm"], r["status"]), (value, status))

    def test_determinism(self):
        reversed_catalogue = dict(self.catalogue, records=list(reversed(self.catalogue["records"])))
        self.assertEqual(compile_preview(self.catalogue, "SE"),
                         compile_preview(reversed_catalogue, "SE"))

    def test_mismatched_reference(self):
        for key, value in (("country", "NO"), ("region", "smaland"),
                           ("activation", "approved"), ("evidence", "community_hypothesis")):
            catalogue = copy.deepcopy(self.catalogue)
            row = next(r for r in catalogue["records"] if r["id"] == "se_m1_centre_line_built_up")
            row[key] = value
            with self.assertRaises(ValueError):
                compile_preview(catalogue, "SE")

    def test_tamper(self):
        raw = compile_preview(self.catalogue, "SE")
        with self.assertRaises(ValueError):
            read_preview(raw + b" ", sha(raw), "SE")

    def test_wrong_country(self):
        self.rejected(compile_preview(self.catalogue, "NO"))
        with self.assertRaises(ValueError):
            compile_preview(self.catalogue, "ZZ")

    def test_invalid_payloads(self):
        pack = self.load()
        variants = [dict(pack, version=2), dict(pack, version=True),
                    dict(pack, runtime_enabled=True), dict(pack, script="res://evil.gd")]
        for k, v in (("dash_mm", True), ("gap_mm", -1), ("widths_mm", [100]*9),
                     ("widths_mm", [100, 100]), ("sources", ["unreviewed"]), ("colour", "red"),
                     ("context", "unknown"), ("shader", "evil")):
            p = copy.deepcopy(pack)
            p["rows"][0][k] = v
            variants.append(p)
        p = copy.deepcopy(pack)
        p["rows"][0] = p["rows"][1]
        variants.append(p)
        for p in variants:
            self.rejected(encoded(p))

    def test_invalid_json_and_bounds(self):
        for raw in (b"{}", b'{"a":1,"a":2}', b'{"x":NaN}', b"[" * 2000 + b"]" * 2000,
                    b" " * (LIMIT+1), b"\xff", b'{"x":1e309}', b'{"x":'):
            self.rejected(raw)
        raw = compile_preview(self.catalogue, "SE").replace(b'"dash_mm":3000', b'"dash_mm":1e309')
        self.rejected(raw)

    def test_measurement(self):
        report = measure()
        self.assertLess(report["SE"]["preview"]["json_bytes"], 2000)
        self.assertLess(report["research_separate_gzip_bytes"], report["research_disk_bytes"])
        self.assertLess(report["synthetic_10000_buildings"]["column_header_rows"]["json_bytes"],
                        report["synthetic_10000_buildings"]["verbose"]["json_bytes"])


if __name__ == "__main__":
    unittest.main()
