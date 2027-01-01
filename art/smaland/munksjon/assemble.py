"""Combine the six exports with the existing Munksjöbron model."""

import trimesh as tm
from pathlib import Path
import math

here = Path(__file__).resolve().parent
city = tm.Scene()
for name in [
    "Mark",
    "Kvarter",
    "Atollen",
    "Campus",
    "Rattscentrum",
    "Spira",
    "Munksjobron",
]:
    bridge = name == "Munksjobron"
    f = (here.parent / "bridges" if bridge else here) / (name + ".glb")
    src = tm.load_scene(f, process=False)
    for node in src.graph.nodes_geometry:
        if bridge and node.startswith("WaterPreview"):
            continue
        mat, key = src.graph[node]
        if bridge:
            rot = tm.transformations.rotation_matrix(
                -math.atan2(22.69, 266.76), [0, 1, 0]
            )
            rot[:3, 3] = [221.45, -1.62, 160.025]
            mat = rot @ mat
        city.add_geometry(src.geometry[key], node_name=name + "_" + node, transform=mat)
city.export(here / "NorraMunksjon.glb")
