import copy
import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from urban_preview import MAX_BYTES, audit, read_input, summary, face_slope


def model(gable=True, solid=False):
    # Synthetic 10 x 6m footprint; absolute ground 20m, eaves 26m,
    # optional ridge 29m. Geometry not taken from a real building.
    vertices = [[0,0,20], [10,0,20], [10,6,20], [0,6,20],
                [0,0,26], [10,0,26], [10,6,26], [0,6,26],
                [0,3,29], [10,3,29]]
    faces = [[[0,1,2,3]]]
    types = [{"type":"GroundSurface"},{"type":"RoofSurface"}]
    if gable:
        faces.extend([[[4,5,9,8]], [[8,9,6,7]]])
        vals = [0,1,1]
    else:
        faces.append([[4,5,6,7]])
        vals = [0,1]
    # Intentionally open envelope surface collection, not a closed solid.
    geom = {"type":"Solid" if solid else "MultiSurface", "lod":"2.2",
            "boundaries":[faces] if solid else faces,
            "semantics":{"surfaces":types, "values":[vals] if solid else vals}}
    return {"type":"CityJSON","version":"2.0",
            "metadata":{"referenceSystem":"https://www.opengis.net/def/crs/EPSG/0/7415"},
            "transform":{"scale":[1,1,1],"translate":[100000,400000,0]},
            "vertices":vertices, "CityObjects":{"synthetic":{
                "type":"Building", "geometry":[geom],
                "attributes":{"measuredHeight":9 if gable else 6,
                              "storeysAboveGround":2,"yearOfConstruction":1984,
                              "roofType":"slanted" if gable else "horizontal"}}}}


class UrbanAuditTest(unittest.TestCase):
    def row(self, doc):
        result = audit(doc)
        self.assertEqual(len(result["rows"]),1)
        self.assertFalse(result["runtime_enabled"])
        return result["rows"][0]

    def test_geometry_relative_not_elevation(self):
        r = self.row(model())
        self.assertEqual((r["roof_max_above_ground_min"],r["roof_min_above_ground_min"]),(9,6))
        self.assertEqual(r["roof_slope_hint"],"sloping_present")
        self.assertEqual(r["source_storeys_unverified"],2)
        self.assertEqual(r["source_year_unverified"],1984)
        self.assertEqual(r["flags"],[])
        self.assertIsNone(r["facade_material"])
        self.assertIsNone(r["facade_colour"])
        self.assertNotIn("roof_shape", r)

    def test_flat_and_solid(self):
        r = self.row(model(False,True))
        self.assertEqual(r["roof_slope_hint"],"horizontal_like")
        self.assertEqual(r["roof_max_above_ground_min"],6)

    def test_missing_crs_and_height_conflict(self):
        d = model()
        del d["metadata"]
        d["CityObjects"]["synthetic"]["attributes"]["measuredHeight"]=29
        r = self.row(d)
        self.assertEqual(r["height_difference"],20)
        self.assertEqual(r["flags"],["declared_height_conflict","metric_crs_unverified"])
        self.assertEqual(summary(audit(d))["flags"]["declared_height_conflict"],1)

    def test_source_roof_class_not_geometry(self):
        d = model()
        d["CityObjects"]["synthetic"]["attributes"]["roofType"]="horizontal"
        self.assertIn("roof_class_conflict", self.row(d)["flags"])

    def test_unknown_attributes_left_unknown(self):
        d = model()
        d["CityObjects"]["synthetic"]["attributes"]={"arbitrary_shader":"attack"}
        r = self.row(d)
        for k in ("declared_height_unverified","source_roof_class_unverified",
                  "source_storeys_unverified","source_year_unverified"):
            self.assertIsNone(r[k])
        self.assertNotIn("arbitrary_shader",r)

    def test_ground_holes_count_and_nonflat_ground(self):
        d = model()
        d["vertices"] += [[2,2,20],[3,2,20],[3,3,20],[2,3,20]]
        d["vertices"][0][2]=19
        d["CityObjects"]["synthetic"]["geometry"][0]["boundaries"][0].append([10,11,12,13])
        r = self.row(d)
        self.assertEqual(r["ground_surface_holes"],1)
        self.assertIn("ground_not_level",r["flags"])
        self.assertEqual(r["roof_max_above_ground_min"],10)

    def test_duplicate_lod_and_parts_quarantined(self):
        d = model()
        b = d["CityObjects"]["synthetic"]
        b["children"]=["part"]
        d["CityObjects"]["part"]={"type":"BuildingPart"}
        self.assertEqual(audit(d)["rejections"],
                         {"non_building_or_part":1,"unresolved building parts":1})
        del b["children"]
        b["geometry"]*=2
        self.assertEqual(audit(d)["rejections"]["missing or ambiguous LoD2"],1)

    def test_no_semantic_or_unknown_surfaces(self):
        for mutation in ("semantics","values","type","index","unclassified","degenerate"):
            d = model()
            g = d["CityObjects"]["synthetic"]["geometry"][0]
            if mutation=="semantics": del g["semantics"]
            if mutation=="values": g["semantics"]["values"]=[0]
            if mutation=="type": del g["type"]
            if mutation=="index": g["boundaries"][1][0][0]=9999
            if mutation=="unclassified": g["semantics"]["values"][0]=None
            if mutation=="degenerate": g["boundaries"][1][0]=[0,0,0]
            self.assertFalse(audit(d)["rows"], mutation)

    def test_bad_vertex_or_transform(self):
        for bad in (float("nan"),float("inf"),True,1.1):
            d=model()
            d["vertices"][0][0]=bad
            with self.assertRaises(ValueError):
                audit(d)
        d=model()
        d["transform"]["scale"]=[0,1,1]
        with self.assertRaises(ValueError):
            audit(d)

    def test_normal_is_translation_and_orientation_invariant(self):
        p=[(0,0,0),(3,0,0),(3,3,3),(0,3,3)]
        self.assertAlmostEqual(face_slope(p),45)
        translated=[(x+100000,y+400000,z+25) for x,y,z in reversed(p)]
        self.assertAlmostEqual(face_slope(translated),45)

    def test_pinned_input_and_parser(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"test.json"
            raw=json.dumps(model()).encode()
            p.write_bytes(raw)
            self.assertEqual(read_input(p,hashlib.sha256(raw).hexdigest()),model())
            with self.assertRaises(ValueError):
                read_input(p,"0"*64)
            for raw in (b'{"x":1,"x":2}',b'{"x":NaN}',b'['*40+b']'*40,
                        b' '*(MAX_BYTES+1), b'{"a":"unfinished'):
                p.write_bytes(raw)
                with self.assertRaises(ValueError):
                    read_input(p,hashlib.sha256(raw).hexdigest())

    def test_repeatability_object_order(self):
        d=model()
        d["CityObjects"]["another"]=copy.deepcopy(d["CityObjects"]["synthetic"])
        r=audit(d)
        d["CityObjects"]=dict(reversed(list(d["CityObjects"].items())))
        self.assertEqual(audit(d),r)


if __name__=="__main__":
    unittest.main()
