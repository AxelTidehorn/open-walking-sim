"""Offline regression for the temporary urban import. No real city data."""
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

TOOLS = Path(__file__).resolve().parents[1] / "tools"
SAMPLE = "--urban-sample=56.8777,14.8091,250"


def fixture_xml():
    lat, lon = 56.8777, 14.8091
    kx, ky = 111320 * math.cos(math.radians(lat)), 110540
    root = ET.Element("osm", version="0.6")
    ET.SubElement(root, "bounds", minlat=str(lat-250/ky), maxlat=str(lat+250/ky),
                  minlon=str(lon-250/kx), maxlon=str(lon+250/kx))
    ids = {}

    def node(xz):
        if xz not in ids:
            x,z = xz
            ids[xz] = str(len(ids)+1)
            ET.SubElement(root,"node",id=ids[xz],lat=str(lat-z/ky),lon=str(lon+x/kx))
        return ids[xz]

    def tags(element, values):
        for k,v in values.items(): ET.SubElement(element,"tag",k=k,v=v)

    def way(wid, points, **values):
        refs = [node(p) for p in points]
        w = ET.SubElement(root,"way",id=str(wid))
        for ref in refs: ET.SubElement(w,"nd",ref=ref)
        tags(w,values)
        return w

    def relation(rid, members, values):
        e = ET.SubElement(root,"relation",id=str(rid))
        for wid,role in members:
            ET.SubElement(e,"member",type="way",ref=str(wid),role=role)
        tags(e,{"type":"multipolygon",**values})

    def rect(x,z,w=10,h=12):
        return [(x,z),(x+w,z),(x+w,z+h),(x,z+h),(x,z)]

    way(100,[(-100,0),(100,0)],highway="residential")
    way(101,rect(-55,5),building="yes")
    relation(201,[(101,"outer")],{"building":"apartments","building:levels":"3"})
    p = rect(-42,5)
    way(102,p[:3])
    way(103,p[2:][::-1])
    relation(202,[(103,"outer"),(102,"outer")],{"building":"apartments","building:levels":"4"})
    way(104,rect(-29,5),building="yes")
    way(105,rect(60,30,25,25),building="yes")
    way(106,rect(67,37,5,5),building="detached")
    relation(203,[(105,"outer"),(106,"inner")],{"building":"apartments"})
    way(107,rect(0,20)[:-1],building="yes")
    way(108,rect(20,20),building="no")
    p = rect(-20,-40,30,20)
    way(109,p[:3])
    way(110,p[2:][::-1])
    relation(204,[(109,"outer"),(110,"outer")],{"place":"square","surface":"paving_stones"})
    way(111,rect(40,-40,25,25),amenity="parking")
    way(112,rect(45,-35,5,5))
    relation(205,[(111,"outer"),(112,"inner")],{"amenity":"parking"})
    bad = way(113,[(0,1),(0,2)],highway="residential")
    ET.SubElement(bad,"nd",ref="99999")
    way(114,[(120,20),(140,30),(120,30),(130,20),(120,20)],building="yes")
    return ET.tostring(root, encoding="utf-8", xml_declaration=True)


class PreviewTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.source = Path(self.temp.name) / "sample.osm"
        self.source.write_bytes(fixture_xml())

    def run_builder(self, *args):
        # Deny network and external enrichment even if existing environment has credentials.
        code = """
import builtins,runpy,sys,urllib.request
def no_network(*a,**kw): raise AssertionError('network not allowed')
urllib.request.urlopen=no_network
original=builtins.__import__
def checked(name,*a,**kw):
    if name.split('.')[0] in ('numpy','lantmateriet','lm_buildings','road_widths'):
        raise AssertionError('external enrichment not allowed: '+name)
    return original(name,*a,**kw)
builtins.__import__=checked
sys.path.insert(0,sys.argv[1])
sys.argv=sys.argv[2:]
runpy.run_path(sys.argv[0],run_name='__main__')
"""
        return subprocess.run([sys.executable,"-E","-c",code,str(TOOLS),str(TOOLS/"build_world.py"),*args],
                              cwd=self.temp.name, text=True, capture_output=True, timeout=15)

    def preview(self):
        return self.run_builder(SAMPLE,"--urban-preview",str(self.source))

    def test_import(self):
        result = self.preview()
        self.assertEqual(result.returncode,0,result.stderr)
        w = json.loads(result.stdout)
        meta = w["urban_sample"]
        self.assertEqual(meta["osm_sha256"],hashlib.sha256(self.source.read_bytes()).hexdigest())
        self.assertEqual(meta["coverage"],"declared_bounds_cover_extent")
        self.assertEqual(meta["mode"],"osm_preview_flat")
        self.assertEqual(meta["enrichment"],"none")
        self.assertEqual(w["height"]["src"],"synthetic_flat")
        self.assertEqual(w["height"]["n"],101)
        self.assertEqual(w["height"]["dm"],[0]*10201)
        self.assertEqual(w["cover"],{})
        self.assertEqual(sorted((b[0],b[2]) for b in w["b"]),
                         [("apartments",3),("apartments",4),("detached",0),("yes",0)])
        self.assertEqual(len(w["r"]),1)
        self.assertEqual([a[0] for a in w["areas"]],["sett_square"])
        counts=meta["geometry"]["counts"]
        for reason,n in {"building_relation_imported":2,"building_relation_holes_unsupported":1,
                         "area_relation_imported":1,"area_relation_holes_unsupported":1,
                         "way_owned_by_tagged_relation":3,"way_missing_nodes_or_short_way":1,
                         "building_way_open_or_short_ring":1,"building_way_not_a_building":1,
                         "building_way_self_intersection":1}.items():
            self.assertEqual(counts.get(reason),n,counts)
        self.assertIn("FLAT PLACEHOLDER TERRAIN",result.stderr)
        self.assertEqual(list(Path(self.temp.name).iterdir()),[self.source])

    def test_no_bounds(self):
        root=ET.fromstring(self.source.read_bytes())
        root.remove(root.find("bounds"))
        self.source.write_bytes(ET.tostring(root))
        r=self.preview()
        self.assertEqual(r.returncode,0,r.stderr)
        self.assertEqual(json.loads(r.stdout)["urban_sample"]["coverage"],"unverified_no_bounds")

    def test_bad_inputs(self):
        for raw, message in [(b"<html/>","Expected an OSM XML"),(b"<osm/>","no usable buildings"),
                             (b"<!DOCTYPE osm><osm/>","without DTD/entities"),
                             ("<!DOCTYPE osm><osm/>".encode("utf-16"),"without DTD/entities"),
                             (b"<osm><bounds minlat='1' maxlat='2' minlon='1' maxlon='2'/></osm>","do not cover")]:
            with self.subTest(message=message):
                self.source.write_bytes(raw)
                r=self.preview()
                self.assertNotEqual(r.returncode,0)
                self.assertIn(message,r.stderr)

    def test_opt_in_required(self):
        for args in [(SAMPLE,"--urban-preview"),("moheda","--urban-preview",str(self.source)),
                     (SAMPLE,"--urban-preview","--urban-plan",str(self.source))]:
            r=self.run_builder(*args)
            self.assertNotEqual(r.returncode,0)
            self.assertNotIn("network not allowed",r.stderr)

if __name__ == "__main__": unittest.main()
