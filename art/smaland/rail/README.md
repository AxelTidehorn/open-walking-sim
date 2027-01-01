# Five railway scenes in Småland

[Compare the models](preview.jpg)

Individual GLBs in local metres. Platforms and track lengths are illustrative sections. These exterior studies use estimated dimensions, inferred rear elevations and procedural textures. No collision, route data or game placement.

* [Berga](https://sv.wikipedia.org/wiki/Berga_station) · [platform photograph](https://commons.wikimedia.org/wiki/File:Berga_station.JPG). Striped awnings, burgundy trim, pale walls, station lettering and elevated clock.
* [Sävsjö](https://sv.wikipedia.org/wiki/Sävsjö_station) · [street elevation](https://commons.wikimedia.org/wiki/File:Sävsjö_stationshus.JPG). The 1926 station has painted timber, an offset gable, oval window, white door surround and a long ramp. The rail behind the building is a placeholder for context.
* [Hultsfred](https://sv.wikipedia.org/wiki/Hultsfreds_station) · [platform view](https://commons.wikimedia.org/wiki/File:Hultsfred_station.JPG). The 1902 building has a roof lantern, decorative frieze, arched openings and a projecting canopy.
* [Västervik](https://sv.wikipedia.org/wiki/Västerviks_station) · [track crossing](https://commons.wikimedia.org/wiki/File:Västervik_station.JPG). Modelled from the crossing with a pale centre bay, balustrade details and a small area of parking. Bay count estimated.
* [Värnamo](https://sv.wikipedia.org/wiki/Värnamo_station) · [historical yard photograph](https://commons.wikimedia.org/wiki/File:Värnamo_station_4.jpg). **Demolished in 2022.** A separate historical study of the brick water tower, grassy sidings, rusty rails and trackside equipment. The turnout geometry is decorative.

Run with Python from this folder alongside asens-by, bridges, schools and waterfront. The script replaces all five GLBs.

```sh
python -m pip install numpy Pillow 'trimesh>=4' matplotlib 'shapely>=2.1'
python rail.py
```
