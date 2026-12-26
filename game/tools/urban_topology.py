"""Conservative topology checks for temporary city samples only.

Node IDs, not matching rounded coordinates, join OSM relation fragments.
The compact world format represents a single simple outline per row. Do not
fill holes or guess how to split unsupported multipolygons into buildings.
"""
from collections import Counter, defaultdict
import math

MAX_RING_VERTICES = 1024


def way_refs(way):
    return [nd.get("ref") for nd in way.findall("nd")]


def ring_error(refs, nodes):
    if len(refs) < 4 or refs[0] != refs[-1]:
        return "open_or_short_ring"
    if len(refs) - 1 > MAX_RING_VERTICES:
        return "ring_too_complex"
    if not all(ref in nodes for ref in refs):
        return "missing_nodes"
    p = [nodes[ref] for ref in refs[:-1]]
    if len(set(p)) != len(p):
        return "repeated_vertex"
    if not all(math.isfinite(x) and math.isfinite(y) for x, y in p):
        return "nonfinite_vertex"
    n = len(p)
    cross = lambda a, b, c: (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])
    signed_area = sum(p[i][0]*p[(i+1)%n][1]-p[(i+1)%n][0]*p[i][1] for i in range(n))
    if abs(signed_area) < .02:
        return "zero_area"
    # Adjacent edges may be collinear, but must not reverse/overlap.
    for i in range(n):
        a, b, c = p[i-1], p[i], p[(i+1)%n]
        if abs(cross(a,b,c)) < 1e-8 and (b[0]-a[0])*(c[0]-b[0])+(b[1]-a[1])*(c[1]-b[1]) < 0:
            return "backtracking_edge"
    def overlaps(a,b,c,d):
        if max(a[0],b[0]) < min(c[0],d[0]) or max(c[0],d[0]) < min(a[0],b[0]): return False
        if max(a[1],b[1]) < min(c[1],d[1]) or max(c[1],d[1]) < min(a[1],b[1]): return False
        x,y,z,w = cross(a,b,c),cross(a,b,d),cross(c,d,a),cross(c,d,b)
        return ((x <= 1e-8 and y >= -1e-8) or (y <= 1e-8 and x >= -1e-8)) and ((z <= 1e-8 and w >= -1e-8) or (w <= 1e-8 and z >= -1e-8))
    for i in range(n):
        for j in range(i+2,n):
            if i == 0 and j == n-1: continue
            if overlaps(p[i],p[(i+1)%n],p[j],p[(j+1)%n]): return "self_intersection"
    return None


def outer_ring(relation, refs_by_way, nodes):
    """Return (refs, reason). Support exactly one hole-free simple outer ring."""
    members = relation.findall("member")
    if any(m.get("role") == "inner" for m in members): return None, "holes_unsupported"
    if not members or any(m.get("type") != "way" or m.get("role") != "outer" for m in members):
        return None, "ambiguous_members"
    ids = [m.get("ref") for m in members]
    if len(set(ids)) != len(ids): return None, "duplicate_members"
    if any(i not in refs_by_way for i in ids): return None, "missing_members"
    parts = [refs_by_way[i] for i in ids]
    if any(len(part) < 2 or not all(ref in nodes for ref in part) for part in parts):
        return None, "missing_nodes_or_short_member"
    if sum(len(part) - 1 for part in parts) > MAX_RING_VERTICES:
        return None, "ring_too_complex"
    # Exactly two endpoints at each open fragment junction. Closed member
    # ways are already complete; multiple independent outers are unsupported.
    if len(parts) == 1:
        ring = list(parts[0])
    else:
        if any(part[0] == part[-1] for part in parts): return None, "multiple_or_disconnected_outers"
        ends = defaultdict(list)
        for i,p in enumerate(parts):
            ends[p[0]].append(i); ends[p[-1]].append(i)
        if any(len(indices) != 2 for indices in ends.values()): return None, "unclosed_or_branching_outer"
        ring = list(parts[0]); remaining = set(range(1, len(parts)))
        while ring[-1] != ring[0]:
            options = remaining.intersection(ends[ring[-1]])
            if len(options) != 1: return None, "unclosed_or_branching_outer"
            i = options.pop(); remaining.remove(i)
            part = parts[i]
            ring.extend(part[1:] if part[0] == ring[-1] else part[-2::-1])
        if remaining: return None, "multiple_or_disconnected_outers"
    error = ring_error(ring, nodes)
    return (None,error) if error else (ring,None)


class Report:
    """Record counts for every rejection and a bounded list of source IDs."""
    def __init__(self):
        self.counts = Counter()
        self.skipped = []
    def count(self, key): self.counts[key] += 1
    def skip(self, kind, object_id, reason):
        self.count(f"{kind}_{reason}")
        if len(self.skipped) < 200:
            self.skipped.append({"object": object_id, "kind": kind, "reason": reason})
    def result(self):
        return {"counts": dict(sorted(self.counts.items())), "skipped_examples": self.skipped,
                "examples_limited_to": 200}
