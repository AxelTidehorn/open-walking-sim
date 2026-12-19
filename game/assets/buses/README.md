# Regional buses

Experiment. Six stylised exterior models for Somewhere. The paint schemes, fleet markings and destination boards are illustrative. No interior or collision is included; `traffic.gd` runs the coaches on the places' bus lines (game/README.md, Regional buses).

| Scene | Destination | Body length | Axles |
|---|---|---:|---:|
| `jonkoping_coach.glb` | blank | 14.85 m | 3 |
| `kronoberg_coach.glb` | blank | 14.55 m | 3 |
| `coach.glb` | blank, white, no county's name | 14.55 m | 3 |
| `jonkoping.glb` | 500 Jönköping | 13.0 m | 2 |
| `kronoberg.glb` | 145 Växjö | 14.8 m | 3 |
| `skane.glb` | 130 Lund | 12.2 m | 2 |

The three coaches have blank destination boards and a `Board_F`, `Board_B`, `Board_L` and `Board_R` node at each board's centre (+Z out of the body, +Y up the board), where `traffic.gd` writes the line and destination. They have a raised passenger deck, swept windscreen, single-leaf doors and underfloor luggage bays. The three original low-entry variants have wider doors and a lower window line.

Instance any GLB directly under a Node3D. Keep this folder under `res://assets/buses/` for the shared Godot vertex colour material. The GLBs also contain their own colours for other viewers. The origin is at road level halfway along the body. Forward is +Z. The doors are on the right (−X). Each wheel pivots about local X at its hub, radius 0.51 m. Axle numbers run from front to back.

To change the paint or destination, edit FLEET and, for new letters, FONT in `game/tools/regional_buses.py`. From the repository root run

```sh
blender -b --python-exit-code 1 -P game/tools/regional_buses.py  # or: python3.11 game/tools/regional_buses.py with pip's bpy==4.3.0 (and numpy<2)
godot --headless --path game --import
godot --headless --path game --script tests/test_buses.gd
```

Visual references include the [JLT bus photograph](https://www.jlt.se/globalassets/dokument-2026/bilder/nya-bussar---nyhetsbild.png) and the [Kronoberg press gallery](https://via.tt.se/pressrum/3236795/lanstrafikenkronoberg/m). All geometry and graphics are generated locally.
