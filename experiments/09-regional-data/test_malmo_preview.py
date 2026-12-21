import gzip
import json
import tempfile
import unittest
from pathlib import Path

from malmo_preview import audit_xml, check_xml, encode, open_archive, report

ROOT = Path(__file__).parent

def xml_building(bid="test", status="gällande", roof=True, ground=True, link=False):
    def surface(kind, z):
        pos=f"0 0 {z} 10 0 {z} 10 10 {z} 0 10 {z} 0 0 {z}"
        if link:
            ms='<b:lod3MultiSurface xlink:href="#external"/>'
        else:
            ms=f'<b:lod3MultiSurface><g:MultiSurface><g:surfaceMember><g:Polygon><g:exterior><g:LinearRing><g:posList>{pos}</g:posList></g:LinearRing></g:exterior></g:Polygon></g:surfaceMember></g:MultiSurface></b:lod3MultiSurface>'
        return f'<b:boundedBy><b:{kind}>{ms}</b:{kind}></b:boundedBy>'
    return (f'<c:cityObjectMember><b:Building g:id="{bid}"><a:status>{status}</a:status>'
            + (surface("RoofSurface",26) if roof else "")
            + (surface("GroundSurface",20) if ground else "")
            + '</b:Building></c:cityObjectMember>')

def xml_model(*buildings):
    return ('<c:CityModel xmlns:c="http://www.opengis.net/citygml/2.0"'
            ' xmlns:b="http://www.opengis.net/citygml/building/2.0"'
            ' xmlns:g="http://www.opengis.net/gml" xmlns:a="3CIM-Sweden/2.0"'
            ' xmlns:xlink="http://www.w3.org/1999/xlink">'
            '<g:boundedBy><g:Envelope srsName="EPSG:3008" srsDimension="3"/></g:boundedBy>'
            + "".join(buildings) + '</c:CityModel>').encode()


class MalmoAuditTest(unittest.TestCase):
    def test_existing_vs_planned_and_unknown(self):
        r=audit_xml(xml_model(xml_building(),xml_building("planned","planerad"),
                              xml_building("unverified","other")))
        self.assertEqual(len(r["rows"]),1)
        self.assertEqual(r["building_status"],{"gällande":1,"planerad":1,"unknown":1})
        self.assertEqual(r["rows"][0]["roof_top_delta_z"],6.0)
        self.assertEqual(r["rows"][0]["roof_slope_hint"],"horizontal_like")
        self.assertFalse(r["runtime_enabled"])
        self.assertEqual(r["source"]["vertical_datum"],"unverified")

    def test_missing_and_linked_surface(self):
        r=audit_xml(xml_model(xml_building("no-roof",roof=False),
                              xml_building("link",link=True)))
        self.assertEqual(r["rows"],[])
        self.assertEqual(r["rejections"],{"linked surface":1,"missing roof/ground semantics":1})

    def test_duplicate_building_identity(self):
        with self.assertRaises(ValueError):
            audit_xml(xml_model(xml_building(),xml_building()))

    def test_bad_crs_and_doctype(self):
        for raw in (xml_model().replace(b"EPSG:3008",b"EPSG:4326"),
                    b'<!DOCTYPE x [<!ENTITY x SYSTEM "file:///etc/passwd">]><x/>',
                    b'\x00<xml>',b'<!ENTITY a "b">'):
            with self.assertRaises(ValueError):
                audit_xml(raw)

    def test_archive_not_pinned(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"bad.zip";p.write_bytes(b"bad")
            with self.assertRaises(ValueError):
                open_archive(p)

    def test_actual_committed_derived_fixture(self):
        raw=(ROOT/"malmo_envelopes_preview.json").read_bytes()
        p=json.loads(raw)
        self.assertEqual(raw,encode(p))
        self.assertEqual(p["source"]["licence"],"CC0-1.0")
        self.assertFalse(p["runtime_enabled"])
        self.assertEqual(p["building_status"],{"gällande":513,"planerad":4})
        self.assertEqual(p["rejections"],{"missing/ambiguous LoD3 surface":1})
        self.assertEqual(len(p["rows"]),512)
        self.assertEqual(len(set(x["id"] for x in p["rows"])),512)
        self.assertTrue(all(x==0 for x in p["existing_appearance_fields_populated"].values()))
        self.assertEqual(report(p)["roof_hints"],{"horizontal_like":88,"sloping_present":417,"unknown":7})
        self.assertLess(len(gzip.compress(raw,mtime=0)),30000)
        for row in p["rows"]:
            self.assertEqual(set(row),{"id","roof_top_delta_z","roof_low_delta_z","ground_span_z",
                                      "ground_holes","roof_slope_hint","unresolved_roof_slope_faces"})


if __name__=="__main__":
    unittest.main()
