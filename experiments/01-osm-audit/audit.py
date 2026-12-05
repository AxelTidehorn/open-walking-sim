"""Throwaway experiment: what does OSM contain for a small area?

Usage: python3 audit.py <file.osm> S W N E [out.svg]
Get the data: curl "https://api.openstreetmap.org/api/0.6/map?bbox=W,S,E,N" -o area.osm
"""
import sys, math, collections, xml.etree.ElementTree as ET

path = sys.argv[1]; S, W, N, E = map(float, sys.argv[2:6]); svg = sys.argv[6] if len(sys.argv) > 6 else None
root = ET.parse(path).getroot()
nodes = {n.get('id'): (float(n.get('lat')), float(n.get('lon'))) for n in root.iter('node')}
tags = lambda e: {t.get('k'): t.get('v') for t in e.findall('tag')}
inside = lambda p: S <= p[0] <= N and W <= p[1] <= E
kx = 111320 * math.cos(math.radians((S + N) / 2))
xy = lambda p: ((p[1] - W) * kx, (N - p[0]) * 110540)  # metres, y down for SVG

ways = []  # (tags, points) for ways with at least one node inside the bbox
for w in root.iter('way'):
    pts = [nodes[nd.get('ref')] for nd in w.findall('nd') if nd.get('ref') in nodes]
    if pts and any(map(inside, pts)):
        ways.append((tags(w), pts))
pois = [tags(n) for n in root.iter('node') if n.find('tag') is not None and inside(nodes[n.get('id')])]

def area(pts):
    p = [xy(q) for q in pts]
    return abs(sum(p[i][0] * p[i - 1][1] - p[i - 1][0] * p[i][1] for i in range(len(p)))) / 2

def coverage(items, keys):
    for k in keys:
        vals = [t[k] for t in items if k in t]
        print(f"  {k:18s} {len(vals):4d}/{len(items)}  {collections.Counter(vals).most_common(5)}")

bld = [(t, p) for t, p in ways if 'building' in t]
print(f"BUILDINGS {len(bld)}  types {collections.Counter(t['building'] for t, _ in bld).most_common(6)}")
coverage([t for t, _ in bld], ['building:levels', 'height', 'roof:shape', 'roof:material', 'building:material', 'building:colour', 'addr:housenumber'])
a = sorted(area(p) for _, p in bld)
if a: print(f"  footprint m2: p10 {a[len(a)//10]:.0f}, median {a[len(a)//2]:.0f}, p90 {a[9*len(a)//10]:.0f}")

hw = [t for t, _ in ways if 'highway' in t]
print(f"HIGHWAYS {len(hw)}  {collections.Counter(t['highway'] for t in hw).most_common(10)}")
coverage(hw, ['name', 'surface', 'maxspeed', 'lit', 'sidewalk', 'width', 'lanes'])

print("AREAS")
for k in ['landuse', 'natural', 'leisure', 'amenity', 'waterway', 'railway', 'barrier']:
    c = collections.Counter(t[k] for t, _ in ways if k in t)
    if c: print(f"  {k}: {dict(c)}")
print(f"POINT FEATURES {len(pois)}")
c = collections.Counter(f"{k}={t[k]}" for t in pois for k in t if k in ('highway', 'amenity', 'natural', 'barrier', 'shop', 'man_made', 'railway', 'leisure', 'tourism'))
for k, n in c.most_common(25): print(f"  {n:3d} {k}")

if svg:
    w, h = xy((S, E))
    style = [  # (predicate, fill, stroke, width) drawn in order
        (lambda t: t.get('landuse') in ('forest',) or t.get('natural') == 'wood', '#cfe3c4', 'none', 0),
        (lambda t: (t.get('landuse') and t.get('landuse') != 'forest') or t.get('leisure') or t.get('amenity') == 'grave_yard', '#eeeee4', '#d8d8cc', 1),
        (lambda t: t.get('natural') == 'water' or 'waterway' in t, '#b7d3e8', '#8fb5d3', 2),
        (lambda t: t.get('railway') == 'rail', 'none', '#777', 2),
        (lambda t: t.get('highway') in ('footway', 'path', 'cycleway', 'track', 'bridleway'), 'none', '#b08a5a', 1.5),
        (lambda t: 'highway' in t, 'none', '#999', 7),
        (lambda t: 'building' in t, '#555', 'none', 0),
    ]
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.0f} {h:.0f}" width="{w:.0f}" height="{h:.0f}">',
           f'<rect width="100%" height="100%" fill="#f7f6f2"/>']
    for pred, fill, stroke, sw in style:
        for t, p in ways:
            if pred(t) and not any(q(t) for q, *_ in style[style.index((pred, fill, stroke, sw)) + 1:]):
                d = ' '.join(f'{x:.1f},{y:.1f}' for x, y in map(xy, p))
                closed = p[0] == p[-1] and fill != 'none'
                out.append(f'<{"polygon" if closed else "polyline"} points="{d}" fill="{fill if closed else "none"}" stroke="{stroke}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>')
    out.append(f'<text x="8" y="{h-8:.0f}" font-family="sans-serif" font-size="11" fill="#333">Data © OpenStreetMap contributors, ODbL. ~{w:.0f} × {h:.0f} m</text></svg>')
    open(svg, 'w').write('\n'.join(out))
    print("wrote", svg)
