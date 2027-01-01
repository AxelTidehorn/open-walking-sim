# Jönköpings stadspark

[Six exterior studies](preview.jpg) in metres with baked-in procedural textures. No game changes, interiors, collisions or moving machinery.

Each individual GLB has a local origin near ground level. Stadsparken.glb includes the six with their ground patches plus a flat slice of park, paths, stream and trees. Use either the individual models or the scene to avoid duplicates. The assembled scene shares the Öster and Munksjön origin (14.165° E, 57.780° N). In GLB, east is +X and north is −Z. The buildings are about 1.2–1.5 km west of the origin.

## References

[Park history and gallery](https://sv.wikipedia.org/wiki/Jönköpings_stadspark). Each row links to the source photograph and mapped footprint. Images were consulted for proportions and materials only.

| File stem | Wikimedia Commons | OpenStreetMap | Details |
| --- | --- | --- | --- |
| Fagelmuseet | [Photo](https://commons.wikimedia.org/wiki/File:F%C3%A5gelmuseet_J%C3%B6nk%C3%B6ping.jpg) | [Way 158684627](https://www.openstreetmap.org/way/158684627) | Brick porch, green lettering, wing walls and ramp |
| Traddrageriet | [Photo](https://commons.wikimedia.org/wiki/File:J%C3%B6nk%C3%B6pings_stadspark_tr%C3%A5ddrageriet_02.JPG) | [Way 1116626380](https://www.openstreetmap.org/way/1116626380) | Water wheel, flume, pond edge, sod and fence |
| Ryggasstugan | [Photo](https://commons.wikimedia.org/wiki/File:J%C3%B6nk%C3%B6pings_stadspark_Rygg%C3%A5sstugan_fr%C3%A5n_Sj%C3%B6aryd_01.JPG) | [Way 1116626386](https://www.openstreetmap.org/way/1116626386) | Lower middle room, two gables, turf and pale chimneys |
| Trossboden | [Photo](https://commons.wikimedia.org/wiki/File:Trossbod.JPG) | [Way 184344020](https://www.openstreetmap.org/way/184344020) | Plank ramp, stacked doors and tiled roof |
| Loftboden | [Photo](https://commons.wikimedia.org/wiki/File:Loftbod_J%C3%B6nk%C3%B6ping.JPG) | [Way 1116626385](https://www.openstreetmap.org/way/1116626385) | Raised timber floor and picnic table |
| Sockenmagasinet | [Photo](https://commons.wikimedia.org/wiki/File:Sockenmagasin_1757_Ingatorps_socken.JPG) | [Way 184344021](https://www.openstreetmap.org/way/184344021) | Porch, low steps and high vents |

The footprints inform position, size and axis. Heights, entrance directions, concealed sides, weathering, pond shape, path widths, ground cover and tree locations are estimates. This only covers selected buildings. The intermittent stream is shown with water.

Map data in map.json and scene layout © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The extract stores outlines and clipped lines in local metres at 59,500 m per longitude degree and 111,365 m per latitude degree. Path rows contain way ID, type and points.

## Rebuild

From this directory run `python park.py` with NumPy, Pillow, trimesh 4, Shapely 2.1+ and Matplotlib. Keep sibling folders asens-by, bridges, schools and waterfront in place. The command overwrites all seven GLBs.

