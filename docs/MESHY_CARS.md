# Cars from Meshy

Status: Experiment. All four cars (sedan, estate, hatchback, coupe) are made this way, one `game/assets/<type>.car` each; the hand-built models are gone.

Flow: a Meshy model in two steps, then `game/tools/bake_car.py` splits it into the parts the game already draws (body, glass, rubber, chrome, plates, tail lamps, headlamps). The body is tinted per car from `PAINT` in `world/generator.gd`, like the hand-built cars.

**1. Shape.** Text to 3D, preview, no texture, symmetry on:

> A low-poly boxy Swedish family estate car from the late 1980s, parked, seen as a simple game prop. Hard-edged slab-sided body, flat roof, near-vertical rear tailgate, flat hood, upright windshield, rectangular headlights, plain bumpers, wheels with simple steel rims. No badges, no logos, no text, no license plates, no interior detail, no mirrors on stalks. Simplified chunky shapes with clear flat planes and crisp edges, like a low-poly PlayStation 1 era vehicle model. Four wheels touching the ground, car level, side view orientation, centered. Neutral grey, no texture.

Other bodies: change only the first sentence (sedan with a separate boot, small early-2000s hatchback, old single-cab pickup, 1990s panel van).

**2. Colours.** Texture it with flat colours that mean parts, no PBR, then remesh to about 3 000 triangles (tri):

> Flat unlit solid colours, no shading, no highlights, no reflections, no shadows, no dirt, no gradients, no wear. Paint colour on the whole body, roof, hood, doors, pillars and bumpers: pure saturated magenta #FF00FF. Windows and windshield: pure black #000000. Tyres: pure dark grey #303030. Wheel rims and chrome trim: pure light grey #C8C8C8. Headlights: pure white #FFFFFF. Tail lights: pure red #FF0000. Grille and underside: pure dark grey #303030.

**3. Bake.** `python3 tools/bake_car.py in.glb assets/<name>.car <length in m>` (from `game/`; numpy and Pillow). It turns the car to the game's frame (nose to +z, wheels at y = 0) and scales it to the length. The source GLB is not kept in the repo.

Known: the part split is per triangle from the texture colour at its centre, so a wrong colour in Meshy's texture is a wrong part in the game. Meshy ignored the polygon target in step 1 (1.2 M triangles); step 2's remesh fixes it.
