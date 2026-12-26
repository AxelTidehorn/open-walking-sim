import sys
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from urban_audit import audit_osm, audit_world
from urban_surfaces import mapped_pedestrian_yard


class UrbanAuditTest(unittest.TestCase):
    def test_explicit_areas_and_tag_coverage(self):
        root = ET.fromstring("""
        <osm>
          <node id="1"/><node id="2"/><node id="3"/>
          <node id="20"><tag k="place" v="square"/></node>
          <way id="1"><tag k="building" v="apartments"/><tag k="building:levels" v="4"/></way>
          <way id="2"><tag k="building" v="yes"/><tag k="height" v="unknown"/></way>
          <way id="3"><tag k="building" v="no"/></way>
          <way id="4"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="highway" v="pedestrian"/><tag k="area" v="yes"/><tag k="surface" v="paving_stones"/></way>
          <way id="5"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="highway" v="pedestrian"/><tag k="surface" v="asphalt"/></way>
          <way id="6"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="place" v="square"/><tag k="surface" v="sett"/></way>
          <way id="7"><nd ref="1"/><nd ref="2"/><nd ref="99"/><nd ref="1"/>
            <tag k="place" v="square"/><tag k="surface" v="asphalt"/></way>
          <way id="8"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="place" v="square"/><tag k="area" v="no"/><tag k="surface" v="asphalt"/></way>
          <way id="10"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="place" v="square"/><tag k="surface" v="asphalt"/></way>
          <way id="11"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
            <tag k="highway" v="pedestrian"/><tag k="area" v="yes"/><tag k="surface" v="gravel"/></way>
          <relation id="9"><member type="way" ref="6" role="outer"/><member type="way" ref="4" role="inner"/>
            <tag k="type" v="multipolygon"/><tag k="place" v="square"/><tag k="surface" v="sett"/></relation>
        </osm>""")
        r = audit_osm(root)
        self.assertEqual(r["building_objects"], 2)
        self.assertEqual(r["building_tag_coverage"]["building:levels"]["percent_non_placeholder"], 50.0)
        self.assertEqual(r["building_tag_coverage"]["height"]["present"], 1)
        self.assertEqual(r["building_tag_coverage"]["height"]["non_placeholder"], 0)
        squares = {s["object"]: s for s in r["square_objects"]}
        self.assertNotIn("way/5", squares)
        self.assertEqual(squares["way/4"]["candidate_yard"], "sett_square")
        self.assertTrue(squares["way/4"]["paver_import_rule_matches"])
        self.assertTrue(squares["way/6"]["old_stone_rule_matches"])
        self.assertIsNone(squares["way/7"]["candidate_yard"])
        self.assertIsNone(squares["way/8"]["candidate_yard"])
        self.assertIsNone(squares["node/20"]["candidate_yard"])
        self.assertEqual(squares["relation/9"]["geometry"], "multipolygon_with_holes")
        self.assertEqual(squares["way/10"]["candidate_yard"], "asphalt")
        self.assertTrue(squares["way/10"]["pedestrian_yard_import_rule_matches"])
        self.assertEqual(squares["way/11"]["candidate_yard"], "gravel")
        self.assertTrue(squares["way/11"]["pedestrian_yard_import_rule_matches"])
        self.assertEqual(r["new_closed_way_yard_candidates"], 3)

    def test_paver_way_classifier(self):
        tags = {"surface": "paving_stones", "highway": "pedestrian", "area": "yes"}
        nodes = {"1", "2", "3"}
        refs = ["1", "2", "3", "1"]
        self.assertEqual(mapped_pedestrian_yard(tags, refs, nodes), "sett_square")
        for surface in ("asphalt", "gravel"):
            self.assertEqual(mapped_pedestrian_yard(dict(tags, surface=surface), refs, nodes), surface)
            self.assertIsNone(mapped_pedestrian_yard(dict(tags, surface=surface, layer="1"), refs, nodes))
            self.assertIsNone(mapped_pedestrian_yard(dict(tags, surface=surface, area="no"), refs, nodes))
        for extra in ({"area": "no"}, {"bridge": "yes"}, {"tunnel": "yes"},
                      {"layer": "1"}, {"building": "yes"}, {"natural": "water"},
                      {"surface": "unknown"}, {"area": None}):
            self.assertIsNone(mapped_pedestrian_yard(dict(tags, **extra), refs, nodes))
        self.assertIsNone(mapped_pedestrian_yard(tags, refs[:-1], nodes))
        self.assertIsNone(mapped_pedestrian_yard(tags, refs, {"1", "2"}))
        self.assertIsNone(mapped_pedestrian_yard(tags, ["1", "2", "2", "1"], nodes))

    def test_compact_world(self):
        r = audit_world({"b": [["yes", [], 0], ["apartments", [], 3]],
                         "r": [[]], "areas": [["sett", []], ["park", []]], "water": [[]]})
        self.assertEqual(r["percent_with_positive_levels"], 50.0)
        self.assertEqual(r["area_kinds"]["sett"], 1)
        self.assertEqual(r["road_rows"], 1)

    def test_real_builder_offline(self):
        # Exercise the actual CLI with a cached OSM fixture; stub only
        # external enrichment, so the test cannot contact a data service.
        tools_dir = Path(__file__).resolve().parents[1] / "tools"
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            for name in ("build_world.py", "urban_surfaces.py"):
                shutil.copyfile(tools_dir / name, d / name)
            (d / "water_fixes.py").write_text("def mend(area, lines): return lines\n")
            (d / "lm_buildings.py").write_text("def tag(*args): return 'fixture'\n")
            (d / "road_widths.py").write_text("def add(out): pass\n")
            (d / "data").mkdir()
            (d / "data" / "moheda.json").write_text('{"height":{"fixture":true},"cover":{}}')
            (d / "sample.osm").write_text("""<osm version="0.6">
              <node id="1" lat="57.00436" lon="14.57281"/>
              <node id="2" lat="57.00436" lon="14.57300"/>
              <node id="3" lat="57.00426" lon="14.57300"/>
              <way id="1"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
                <tag k="highway" v="pedestrian"/><tag k="area" v="yes"/><tag k="surface" v="paving_stones"/></way>
              <way id="2"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
                <tag k="highway" v="pedestrian"/><tag k="surface" v="paving_stones"/></way>
              <way id="3"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
                <tag k="highway" v="pedestrian"/><tag k="area" v="yes"/><tag k="surface" v="sett"/></way>
              <way id="4"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
                <tag k="place" v="square"/><tag k="surface" v="asphalt"/></way>
              <way id="5"><nd ref="1"/><nd ref="2"/><nd ref="3"/><nd ref="1"/>
                <tag k="highway" v="pedestrian"/><tag k="area" v="yes"/><tag k="surface" v="gravel"/></way>
            </osm>""")
            result = subprocess.run([sys.executable, "-E", "build_world.py", "moheda",
                                     "sample.osm", "--osm-only"], cwd=d,
                                    text=True, capture_output=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            world = json.loads(result.stdout)
            self.assertEqual(sorted(a[0] for a in world["areas"]), ["asphalt", "gravel", "sett", "sett_square"])
            self.assertEqual(len(world["r"]), 1)
            self.assertEqual(world["r"][0][0], "pedestrian")
            self.assertEqual(world["height"], {"fixture": True})

            plan = subprocess.run([sys.executable, "-E", "build_world.py",
                                   "--urban-sample=56.8777,14.8091,250", "--urban-plan"],
                                  cwd=d, text=True, capture_output=True, timeout=10)
            self.assertEqual(plan.returncode, 0, plan.stderr)
            extent = json.loads(plan.stdout)
            self.assertEqual(extent["name"], "urban_sample")
            self.assertEqual(extent["side_m"], 500)
            self.assertEqual(extent["height_step_m"], 5)
            west, south, east, north = extent["osm_bbox_wsen"]
            self.assertLess(west, 14.8091)
            self.assertGreater(east, 14.8091)
            self.assertLess(south, 56.8777)
            self.assertGreater(north, 56.8777)
            for args in (["--urban-plan"], ["--urban-sample=56.8777,14.8091,900", "--urban-plan"],
                         ["--urban-sample=56.8777,14.8091,250", "--tile=1,0"],
                         ["--urban-sample=nan,14.8091,250", "--urban-plan"]):
                bad = subprocess.run([sys.executable, "-E", "build_world.py", *args],
                                     cwd=d, text=True, capture_output=True, timeout=10)
                self.assertNotEqual(bad.returncode, 0)

    def test_empty(self):
        r = audit_osm(ET.fromstring("<osm/>"))
        self.assertIsNone(r["building_tag_coverage"]["height"]["percent_non_placeholder"])
        self.assertEqual(r["square_count"], 0)


if __name__ == "__main__":
    unittest.main()
