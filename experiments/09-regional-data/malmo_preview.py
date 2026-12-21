"""Audit the pinned CC0 3CIM Malmö archive; derive small research descriptors.
No archive extraction, map join, XLinks, geometry import or runtime activation.
"""
import argparse
import collections
import hashlib
import io
import json
import math
from pathlib import Path
import stat
import xml.etree.ElementTree as ET
import zipfile

from urban_preview import face_slope

SOURCE = "https://github.com/3CIM/3CIM2.0/blob/main/testdata/Malmo_testdata_IJGI_2025.zip"
DIGEST = "9888dc51aadf45b96ff43c505bb198abfa24a81d64658507039725671846d155"
BLOB = "ebd458b2c680b017ccff838079b590ee7cbd928e"
MEMBER = "Malmo_testdata_IJGI_2025.gml"
MAX_ZIP = 8*1024*1024
MAX_XML = 64*1024*1024
MAX_POINTS = 2_000_000
CORE = "{http://www.opengis.net/citygml/2.0}"
BLDG = "{http://www.opengis.net/citygml/building/2.0}"
GML = "{http://www.opengis.net/gml}"
ADE = "{3CIM-Sweden/2.0}"
XLINK = "{http://www.w3.org/1999/xlink}"
APPEARANCE_FIELDS = ("architecturalStyle", "facadeAppearanceMaterial",
                     "facadeBaseAppearanceMaterial", "roofAppearanceMaterial",
                     "parametricModuleSequenceType", "facadeAppearanceColor",
                     "facadeBaseAppearanceColor", "roofAppearanceColor", "windowFrameAppearanceColor")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def open_archive(path):
    with Path(path).open("rb") as f:
        blob = f.read(MAX_ZIP+1)
    require(len(blob) <= MAX_ZIP and hashlib.sha256(blob).hexdigest() == DIGEST,
            "archive is oversized or not the pinned source")
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        infos = z.infolist()
        require(len(infos)==1, "unexpected archive entries")
        info=infos[0]
        require(info.filename==MEMBER and not info.is_dir()
                and stat.S_ISREG(info.external_attr>>16)
                and 0 < info.file_size <= MAX_XML
                and 0 < info.compress_size and info.file_size/info.compress_size <= 20,
                "unexpected archive member")
        with z.open(info) as f:
            raw=f.read(MAX_XML+1)
        require(len(raw)==info.file_size and len(raw)<=MAX_XML, "uncompressed size mismatch")
    return raw


def check_xml(raw):
    require(type(raw) is bytes and len(raw)<=MAX_XML, "XML size limit")
    # UTF-8 only; reject all DTD/entity declarations before parsing, no schema
    # loading/XInclude or external links. Deliberately narrow to this source.
    require(b"\0" not in raw and b"<!DOCTYPE" not in raw and b"<!ENTITY" not in raw,
            "XML declaration/encoding not allowed")
    raw.decode("utf-8", errors="strict")


def tag_name(tag):
    return tag.rsplit("}",1)[-1]


def ring_coords(ring, budget):
    require(len(ring)==1 and ring[0].tag==GML+"posList", "unresolved/non-posList ring")
    text=ring[0].text or ""
    require(len(text)<300_000,"ring text limit")
    tokens=text.split()
    require(12<=len(tokens)<=3*4096 and len(tokens)%3==0, "ring cardinality")
    vals=[float(t) for t in tokens]
    require(all(math.isfinite(x) and abs(x)<1e8 for x in vals), "coordinate range")
    pts=list(zip(vals[0::3],vals[1::3],vals[2::3]))
    budget[0]-=len(pts)
    require(budget[0]>=0,"coordinate budget")
    require(pts[0]==pts[-1] and len(set(pts[:-1]))>=3,"unclosed/degenerate ring")
    return pts[:-1]


def surface_points(surface, budget):
    # Only explicit LoD3 polygons, no following CityGML links (even local ones).
    multis=surface.findall(BLDG+"lod3MultiSurface")
    require(len(multis)==1,"missing/ambiguous LoD3 surface")
    # In the source the solid references semantic surfaces; read the actual
    # polygon definitions within boundedBy, not the solid's linked shell.
    require(not any(XLINK+"href" in el.attrib for el in multis[0].iter()),"linked surface")
    require(all(el.get("srsName") in (None,"EPSG:3008") and
                el.get("srsDimension") in (None,"3") for el in multis[0].iter()),
            "unexpected surface CRS/dimension")
    polys=list(multis[0].iter(GML+"Polygon"))
    require(0<len(polys)<=4096,"missing/too many polygons")
    coords=[]; outer=[]; holes=0
    for polygon in polys:
        ex=polygon.findall(GML+"exterior")
        require(len(ex)==1 and len(ex[0])==1 and ex[0][0].tag==GML+"LinearRing",
                "unsupported exterior")
        ring=ring_coords(ex[0][0],budget)
        coords.extend(ring);outer.append(ring)
        for interior in polygon.findall(GML+"interior"):
            require(len(interior)==1 and interior[0].tag==GML+"LinearRing","unsupported interior")
            coords.extend(ring_coords(interior[0],budget)); holes+=1
    return coords,outer,holes


def envelope(building,budget):
    require(not list(building.iter(BLDG+"BuildingPart")),"unresolved building parts")
    ground=[];roof=[];slopes=[];invalid_slopes=0;holes=0
    for boundary in building.findall(BLDG+"boundedBy"):
        require(len(boundary)==1,"ambiguous boundary")
        surf=boundary[0]
        if surf.tag not in (BLDG+"GroundSurface",BLDG+"RoofSurface"): continue
        coords,outer,h=surface_points(surf,budget)
        if surf.tag==BLDG+"GroundSurface":
            ground.extend(p[2] for p in coords)
            holes+=h
        else:
            roof.extend(p[2] for p in coords)
            for ring in outer:
                try: slopes.append(face_slope(ring))
                except ValueError: invalid_slopes+=1
    require(ground and roof,"missing roof/ground semantics")
    base=min(ground); top=max(roof)-base; low=min(roof)-base
    require(0<top<=1000 and low>=-0.1,"inconsistent height envelope")
    return {"roof_top_delta_z":round(top,3),"roof_low_delta_z":round(low,3),
            "ground_span_z":round(max(ground)-base,3),"ground_holes":holes,
            "roof_slope_hint":("sloping_present" if max(slopes)>5 else "horizontal_like")
                if slopes and not invalid_slopes else None,
            "unresolved_roof_slope_faces":invalid_slopes}


def audit_xml(raw):
    check_xml(raw)
    counts=collections.Counter();status=collections.Counter();surfaces=collections.Counter()
    lod=collections.Counter();rejections=collections.Counter();appearance=collections.Counter()
    seen=set();rows=[];budget=[MAX_POINTS];depth=0;root=None;crs=None
    for event,e in ET.iterparse(io.BytesIO(raw),events=("start","end")):
        if event=="start":
            depth+=1
            require(depth<=64,"XML depth limit")
            if root is None:
                root=e
                require(e.tag==CORE+"CityModel","unexpected root")
            continue
        if e.tag==GML+"Envelope" and depth==3:
            require(e.get("srsName")=="EPSG:3008" and e.get("srsDimension")=="3",
                    "unexpected source CRS/dimension")
            crs=e.get("srsName")
        if e.tag==CORE+"cityObjectMember":
            require(depth==2 and len(e)==1,"unexpected member")
            obj=e[0];kind=tag_name(obj.tag);counts[kind]+=1
            require(sum(counts.values())<=20_000,"object count limit")
            if obj.tag==BLDG+"Building":
                state=obj.findtext(ADE+"status")
                state=state if state in ("gällande","planerad") else "unknown"
                status[state]+=1
                for item in obj:
                    if item.tag in (BLDG+"lod2Solid",BLDG+"lod3Solid"):
                        lod[state+":"+tag_name(item.tag)]+=1
                if state=="gällande":
                    for surface in obj.iter():
                        if surface.tag in (BLDG+"GroundSurface",BLDG+"RoofSurface",BLDG+"WallSurface",
                                            BLDG+"Door",BLDG+"Window"):
                            surfaces[tag_name(surface.tag)]+=1
                    for field in APPEARANCE_FIELDS:
                        if any((v.text or "").strip() for v in obj.iter(ADE+field)):
                            appearance[field]+=1
                    oid=obj.get(GML+"id")
                    require(type(oid) is str and 0<len(oid)<=128 and oid not in seen,
                            "duplicate/invalid building ID")
                    seen.add(oid)
                    try:
                        row=envelope(obj,budget)
                    except (ValueError,TypeError) as exc:
                        require(budget[0]>=0,"coordinate budget")
                        # Do not publish arbitrary parser exception strings.
                        message=str(exc) if isinstance(exc,ValueError) else "malformed surface"
                        rejections[message if message in {
                          "unresolved building parts","ambiguous boundary","missing/ambiguous LoD3 surface",
                          "linked surface","unexpected surface CRS/dimension","missing/too many polygons",
                          "unsupported exterior","unsupported interior","unresolved/non-posList ring",
                          "ring text limit","ring cardinality","coordinate range","unclosed/degenerate ring",
                          "missing roof/ground semantics","inconsistent height envelope"} else "malformed surface"]+=1
                    else:
                        rows.append(dict(id=oid,**row))
            root.remove(e)
        depth-=1
    require(crs=="EPSG:3008","missing source CRS")
    return {"version":1,"status":"research_preview","runtime_enabled":False,
            "source":{"url":SOURCE,"sha256":DIGEST,"git_blob":BLOB,"licence":"CC0-1.0",
                      "retrieved_on":"2026-12-21","horizontal_crs":crs,
                      "vertical_datum":"unverified","transform":"semantic roof/ground Z extents; no absolute heights, mesh or map join"},
            "feature_counts":dict(sorted(counts.items())),
            "building_status":dict(sorted(status.items())),"lod_counts":dict(sorted(lod.items())),
            "existing_semantic_surfaces":dict(sorted(surfaces.items())),
            "existing_appearance_fields_populated":{f:appearance[f] for f in APPEARANCE_FIELDS},
            "rejections":dict(sorted(rejections.items())),"rows":sorted(rows,key=lambda x:x["id"])}


def report(pack):
    rows=pack["rows"]
    return {**{k:v for k,v in pack.items() if k!="rows"},
            "derived_buildings":len(rows),
            "roof_top_delta_z_range":[min(r["roof_top_delta_z"] for r in rows),
                                      max(r["roof_top_delta_z"] for r in rows)] if rows else None,
            "roof_hints":dict(collections.Counter(r["roof_slope_hint"] or "unknown" for r in rows)),
            "descriptor_json_bytes":len(encode(pack))}


def encode(pack):
    return json.dumps(pack,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode()


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive",type=Path)
    parser.add_argument("--output",type=Path,help="write new derived research fixture (does not overwrite)")
    args=parser.parse_args()
    pack=audit_xml(open_archive(args.archive))
    if args.output:
        with args.output.open("xb") as f: f.write(encode(pack))
    print(json.dumps(report(pack),ensure_ascii=False,indent=2))


if __name__=="__main__":
    main()
