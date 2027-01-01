# Traffic and parked cars

Status: Experiment. All thirteen cars use the same nine-part format in `game/assets/<type>.car`. Parked cars, traffic and filling station visitors draw from `CarModels.TYPES` and `SHARE`. The player's car stays `estate90` with its fitted cabin.

## Six additional cars (build 93)

The owner selected these six unbadged studies for the fleet. They have new bodies and use wheels scaled from existing models. Together they take 30% of random picks. These weights are design choices. Individual streets and journeys vary.

| Type | Body | Nominal length | Wheel source | Share |
|---|---|---:|---|---:|
| bruks80 | 1980s boxy estate | 4.67 m | sedan240 | 4% |
| svep90 | 1990s liftback | 4.45 m | sedan90 | 5% |
| tur00 | 2000s estate | 4.69 m | estate00 | 7% |
| hojd10 | 2010s crossover | 4.55 m | suv00 | 7% |
| vind90 | 1990s sport coupé | 4.20 m | coupe | 2% |
| lill00 | 2000s three-door hatchback | 3.73 m | hatch00 | 5% |

![The six additional cars in Godot, with the game's materials](car-studies.jpg)

## Original seven Meshy models

Rebaked 2026-12-15 from Meshy models:

| type | model | length |
|---|---|---|
| sedan240 | Volvo 240-like sedan | 4.6 m |
| estate90 | Passat B4-like estate | 4.5 m |
| hatch00 | Golf-like hatchback | 4.0 m |
| coupe | E46-like coupe | 4.4 m |
| estate00 | V70-like estate | 4.6 m |
| sedan90 | Mondeo-like sedan | 4.4 m |
| suv00 | 2000s SUV | 4.6 m |

For a new type, measure the axles in metres and add an entry in `AXLES` in `game/tools/car_wheels.py`, bake it, add it to `CarModels.TYPES`/`SHARE` and `PAINT` (`world/generator.gd`), and its cabin line to `CT` in `world.gdshader`, in the same order. Update `CAR_COUNT` there as well. `CarModels.glass_alpha` puts moving cars a quarter of an index below the parked value so the same glass fits both and only parked cars collect frost.

![Seven traffic models with separate wheels in the Godot Mobile renderer](car-lineup.png)

![Rear view of the same seven models](car-rear.png)

![Rear lights on the sedan240, estate00 and suv00](car-tail-lights.png)

![SUV tailgate and full-height rear lights from three angles](car-suv-rear.png)

![Split rear lights on the estate90 and coupe](car-split-lamps.png)

## Body details

The final pass in `game/tools/car_wheels.py` fits blank plates to the existing front and rear panels and pairs the handles on both sides. Each entry in `FITTINGS` specifies two plate centres (height, signed Z) and the handles (distance from the centreline, height, one Z per door), in metres. Only add an entry after measuring the new body. The coupe and sedan90 have narrow centre posts cut directly into their side glass. The estate00 uses matched solid centre posts with shared vertices along both window edges. The hatchback's lower door seam is welded and the estate90's tailgate is flattened where the old badge was.

The finishing pass aligns door skins and trim along the measured profiles in `DOORS`. The bumper strips extend to the wheel openings. For the estate00 and suv00, `PILLAR_EDGES` locates the original vertices shared with the rear glass, tailgate and quarter panels. `PILLAR_ROWS` sets the new height, inner and outer distances from the centreline and depth in metres. The new corner has a narrow bevel around a recessed lens. The estate90 and coupe use separate outer and inner lenses across the tailgate or boot seam. The sedan240 uses a flat rear panel with two rows of three lenses per side and a straight bumper lip. All five models use the silver trim material for clear lenses so only the red sections light up. Run `python3 game/tests/test_car_wheels.py` to check the cuts and the coverage of both lamps after baking.

## Even panels (build 39)

Meshy's doors and bonnets are not quite flat, and `world.gdshader` lights the world triangle by triangle, so every dent showed as facets. `game/tools/car_smooth.py` moves no point: it works out a normal for each corner of the paint and the glass (parts B and Gl) and appends them to the `.car` file after the wheel floats, one f32 xyz per corner. Neighbouring triangles within about 14 degrees of each other are averaged into one panel, larger ones counting more; an edge sharper than 32 degrees stays sharp. `world.gdshader` uses them for classes 23 and 15 only. `bake_car.py` runs it on a fresh bake; by hand: `python3 tools/car_smooth.py assets/*.car` (a second run changes nothing). `STRAYS` takes away paint in the wrong place: on the coupe what was left of a badge on the bonnet (D-019) and flecks on the wipers. Trim, tyres and lamps are still lit flat, and the outline is as angular as before.

## Wheels

![Coupe wheel rig with a fixed camera, rolling and steering both ways](car-wheels.gif)

The previews use the traffic meshes and Mobile shader with studio lighting. The coupe stays in place to show the wheel motion without camera movement.

`bake_car.py` calls `car_wheels.finish` on a fresh bake. The seven checked-in cars were converted from their existing seven-part files, as the original GLBs are not in the repository. The finishing pass repairs local material errors, cuts out the fixed wheels, lines the arches and builds one tyre and rim per model. The first seven parts retain their order. Two more triangle lists (W tyre, R rim) are centred on the X axle, followed by four little-endian floats for rear Z, front Z, half-track and radius. Unlisted types retain their fixed wheels.

`CarModels.model` folds four copies into the black and chrome parts for parked cars. Traffic instances the tyre and rim separately at each hub. Signed travel and heading change determine wheel rotation and steering, with a tighter arc for the inside wheels. Check all thirteen rigs and the traffic simulation with `godot --headless --path game --script tests/test_traffic.gd` after importing the project.

## Body motion

![Estate accelerating, turning and braking](car-motion.gif)

The preview uses a scripted manoeuvre on a flat test surface in Godot Mobile. The cars in Moheda follow curved lane connections through junctions and steer towards their direction of travel. Four terrain samples plus the road mesh offset approximate the tyre contacts. A damped spring moves the body relative to the axles when the car accelerates, brakes, turns or crosses a change in grade. Travel is limited to 5 cm. The SUV has a softer response and the coupe a firmer one. The headlights move with the body.

## Source models

Flow: a Meshy model in two steps, then `game/tools/bake_car.py` splits it into the parts the game already draws (body, glass, rubber, chrome, plates, tail lamps, headlamps). The body is tinted per car from `PAINT` in `world/generator.gd`, like the hand-built cars.

**1. Shape.** Text to 3D, preview, no texture, symmetry on:

> A low-poly boxy Swedish family estate car from the late 1980s, parked, seen as a simple game prop. Hard-edged slab-sided body, flat roof, near-vertical rear tailgate, flat hood, upright windshield, rectangular headlights, plain bumpers, wheels with simple steel rims. No badges, no logos, no text, no license plates, no interior detail, no mirrors on stalks. Simplified chunky shapes with clear flat planes and crisp edges, like a low-poly PlayStation 1 era vehicle model. Four wheels touching the ground, car level, side view orientation, centered. Neutral grey, no texture.

Other bodies: change only the first sentence (sedan with a separate boot, small early-2000s hatchback, old single-cab pickup, 1990s panel van).

**2. Colours.** Texture it with flat colours that mean parts, no PBR, then remesh to about 3 000 triangles (tri):

> Flat unlit solid colours, no shading, no highlights, no reflections, no shadows, no dirt, no gradients, no wear. Paint colour on the whole body, roof, hood, doors, pillars and bumpers: pure saturated magenta #FF00FF. Windows and windshield: pure black #000000. Tyres: pure dark grey #303030. Wheel rims and chrome trim: pure light grey #C8C8C8. Headlights: pure white #FFFFFF. Tail lights: pure red #FF0000. Grille and underside: pure dark grey #303030.

**3. Bake.** `python3 tools/bake_car.py in.glb assets/<name>.car <length in m>` (from `game/`; numpy and Pillow). It turns the car to the game's frame (nose to +z, wheels at y = 0) and scales it to the length, and prints the `cabin vec4(...)` line for `CT` in `world.gdshader` (where the side windows start and end, the belt line and the glass height: the cabin behind the glass is stretched onto them). The source GLB is not kept in the repo. Meshy's car proportions are stubby (wide and tall for their length): pick the length so the body, without mirrors, comes out about 1.8 m wide.

Known: the part split is per triangle from the texture colour at its centre, so a wrong colour in Meshy's texture is a wrong part in the game. Meshy paints windows, tyres and underside black or dark grey in either order, so the bake sorts the dark by place: below 45 % of the height it is rubber; above, the windows are whichever dark covers more of the greenhouse; dark below the side windows' bottom edge (door handles, arch and lamp trim) is rubber too, or the cabin shader drew seats in the tyres (the first four Meshy cars did). Red in the front half (indicators) becomes chrome. A model with no white lamps (the V70-like estate) has no headlamp part: driving at dusk it still throws its beam, but no lamp glows on the car. Meshy ignored the polygon target in step 1 (1.2 M triangles); step 2's remesh fixes it.

**Clean-up (2026-12-15).** After the split the bake cleans each car: white or red more than 0.5 m from the ends is trim (the coupe's rims were lamps); a car with no white lamps gets its forward-facing grey patches off the middle as headlamps; glass out past the side windows is mirror, not window; a dark patch on a lamp's face and height (Meshy's smoked lenses), or with two lamp neighbours, is lamp; lamp specks go; small compact chrome or black patches on the middle of either end are badges: they take the colour round them and are pressed flat into the body (the coupe's grille kidneys go the same way); a black blot on one side with no twin across the car is paint. Each lamp gets a flat lens over its outline, a few mm in front of everything inside it, with walls back to the body. **Drawn lamps:** where the texture's lamp shape is wrong (sedan240 front and back, estate90 back, coupe and sedan90 front and back), `LAMPS` in `bake_car.py` gives the outline instead (x, y on the right, mirrored), kept inside the end's flat face; the texture's lamp round it becomes black housing. A lamp that would stand out more than 6 cm is reported by the bake.
