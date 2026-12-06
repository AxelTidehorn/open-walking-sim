# game/ — Open Walking Sim in Godot 4

Status: Experiment (vertical slice). Not production. The look (D-002) and engine (D-003) are accepted. The world model, creator layer, persistence and streaming are not, so this code stays concrete and simple.

## What it is

Moheda generated in Godot from OSM data, drawn in the accepted haze look, walkable on PC and iPad.

| File | Role |
|---|---|
| `data/moheda.json` | OSM extract in local metres: buildings, roads, water, rail, forest. Built by `experiments/02-look-prototype/build_data.py`. Data © OpenStreetMap contributors, ODbL |
| `world/generator.gd` | Builds the world from that data into plain data (triangle lists, instance lists, lamps, footprints, spawn). It knows nothing about rendering |
| `world/car_models.gd` | The three low-poly period cars |
| `world/mesh_kit.gd` | Primitives: box, prism, cylinder, bar, icosphere |
| `main.gd` | App shell: turns generator data into nodes, low-res viewport, presets (time of day, season), walking, touch, HUD |
| `shaders/world.gdshader` | Every surface: material detail, seasons, snow, lighting, glass, wet reflections |
| `shaders/post.gdshader` | The look: strokes, sky, haze layers, halos, lamp cones, snowfall, dither, palette |
| `shaders/grain.gdshader` | Upscale + film grain |
| `tests/test_generator.gd` | Headless self-check |

## Where it came from

The generator is a port of experiment 04's JavaScript generator. It uses the same rules and the same random sequence, so the scene matches experiments 04 and 08:

- The test checks that the counts match: 713 lamps, 559 buildings, 123 parked cars and 28 751 instances.
- Differences are small. Polygon triangulation differs (56 of 215 000 triangles), and spruce tiers lean slightly differently.

The rendering is experiment 08's: Mobile renderer by default, with shader lamps. Forward+ uses engine spot lights instead.

## Run

- **PC:** open `game/project.godot` in Godot 4.5+ and press F5.
- **iPad:** open the `game` folder in Xogot.

The controls are as in 04, with touch on tablets: the left half walks, the right half looks, and buttons along the bottom replace the keys.

Self-check:

```bash
godot --headless --path game -s tests/test_generator.gd
```

## Next

Shape the style by changing rules here, and record what proves right in docs/ART_DIRECTION.md.

Known gaps:

- Generic surface patterns.
- No terrain height.
- Fixed random seed.
- The web export (Compatibility) does not work yet. See D-003.
