"""Throwaway: convert an OSM extract into compact local-metre JSON for the look prototype.

Usage: python3 build_data.py <file.osm> <lat0> <lon0> <half_size_m> > data.json
"""
import sys, json, math, xml.etree.ElementTree as ET

path, lat0, lon0, half = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
kx = 111320 * math.cos(math.radians(lat0)); ky = 110540
root = ET.parse(path).getroot()
nodes = {n.get('id'): (round((float(n.get('lon')) - lon0) * kx, 1), round(-(float(n.get('lat')) - lat0) * ky, 1)) for n in root.iter('node')}
inside = lambda p: abs(p[0]) <= half and abs(p[1]) <= half
tags = lambda e: {t.get('k'): t.get('v') for t in e.findall('tag')}
ways = {}
for w in root.iter('way'):
    ways[w.get('id')] = (tags(w), [nodes[nd.get('ref')] for nd in w.findall('nd') if nd.get('ref') in nodes])

out = {"b": [], "r": [], "water": [], "river": [], "rail": [], "forest": [], "green": []}
def add_area(key, pts):
    if len(pts) >= 4 and pts[0] == pts[-1] and any(map(inside, pts)): out[key].append(pts)
for t, pts in ways.values():
    if not pts or not any(map(inside, pts)): continue
    if 'building' in t: out["b"].append([t['building'], pts])
    elif 'highway' in t and t['highway'] not in ('platform',): out["r"].append([t['highway'], pts])
    elif t.get('natural') == 'water': add_area("water", pts)
    elif 'waterway' in t: out["river"].append(pts)
    elif t.get('railway') == 'rail': out["rail"].append(pts)
    elif t.get('landuse') == 'forest' or t.get('natural') == 'wood': add_area("forest", pts)
    elif t.get('leisure') == 'park' or t.get('landuse') in ('grass', 'meadow') or t.get('amenity') == 'grave_yard': add_area("green", pts)
def rings(parts):
    """Stitch way segments end to end into closed rings; drop what cannot close (cut off by the bbox)."""
    parts, done = [list(p) for p in parts if len(p) > 1], []
    while parts:
        ring = parts.pop()
        while ring[0] != ring[-1]:
            for i, q in enumerate(parts):
                if q[0] == ring[-1]: ring += q[1:]
                elif q[-1] == ring[-1]: ring += q[-2::-1]
                elif q[-1] == ring[0]: ring = q[:-1] + ring
                elif q[0] == ring[0]: ring = q[:0:-1] + ring
                else: continue
                parts.pop(i); break
            else: break
        if ring[0] == ring[-1]: done.append(ring)
    return done
assert rings([[(0, 0), (1, 0)], [(1, 1), (1, 0)], [(1, 1), (0, 0)], [(5, 5), (6, 6)]]) == [[(1, 1), (0, 0), (1, 0), (1, 1)]]
# multipolygon relations: outer rings only (shortcut: no inner holes, fine for a look test)
for r in root.iter('relation'):
    t = tags(r)
    key = "water" if t.get('natural') == 'water' else "forest" if t.get('landuse') == 'forest' else "green" if t.get('amenity') == 'grave_yard' else None
    if not key: continue
    outer = [ways[m.get('ref')][1] for m in r.findall('member') if m.get('type') == 'way' and m.get('role') == 'outer' and m.get('ref') in ways]
    for ring in rings(outer): add_area(key, ring)
out["attribution"] = "© OpenStreetMap contributors, ODbL"
json.dump(out, sys.stdout, separators=(',', ':'))
