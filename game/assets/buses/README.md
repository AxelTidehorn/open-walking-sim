# Regional buses

Experiment. Five stylised exterior models for Somewhere. The paint schemes, fleet markings and destination boards are illustrative. No interior or collision is included; `traffic.gd` runs them on Moheda's bus lines (game/README.md, Regional buses).

| Scene | Destination | Body length | Axles |
|---|---|---:|---:|
| `jonkoping_coach.glb` | 500 Jönköping | 14.85 m | 3 |
| `kronoberg_coach.glb` | 145 Växjö | 14.55 m | 3 |
| `jonkoping.glb` | 500 Jönköping | 13.0 m | 2 |
| `kronoberg.glb` | 145 Växjö | 14.8 m | 3 |
| `skane.glb` | 130 Lund | 12.2 m | 2 |

The two `_coach` variants have a raised passenger deck, swept windscreen, single-leaf doors and underfloor luggage bays. The three original low-entry variants have wider doors and a lower window line.

Instance any GLB directly under a Node3D. Keep this folder under `res://assets/buses/` for the shared Godot vertex colour material. The GLBs also contain their own colours for other viewers. The origin is at road level halfway along the body. Forward is +Z. The doors are on the right (−X). Each wheel pivots about local X at its hub, radius 0.51 m. Axle numbers run from front to back.

To change the paint or destination, edit FLEET and, for new letters, FONT in `game/tools/regional_buses.py`. From the repository root run

```sh
blender -b --python-exit-code 1 -P game/tools/regional_buses.py
godot --headless --path game --import
godot --headless --path game --script tests/test_buses.gd
```

Visual references include the [JLT bus photograph](https://www.jlt.se/globalassets/dokument-2026/bilder/nya-bussar---nyhetsbild.png) and the [Kronoberg press gallery](https://via.tt.se/pressrum/3236795/lanstrafikenkronoberg/m). All geometry and graphics are generated locally.
