# Norra Munksjön · Jönköping

[Eight views of the assembled district](preview.jpg)

This is an exterior model of the north end of the lake. Six GLBs share the same origin. Import at unit scale without centring individual meshes. The assembly script adds the [existing bridge](../bridges/Munksjobron.glb) once, rotates it onto the mapped centreline and removes its isolated water preview. No change to the live map, game code or collision data.

| Asset | Contents |
| --- | --- |
| Atollen | Three mapped blocks, three timber and glass pavilions at Bauers brygga, café tables, awnings, planters and lakefront seating |
| Rattscentrum | Six footprints including the police building, district court, new appeals court and parking structure |
| Campus | 16 footprints including the engineering school, library, business school, health school, Campus Arena and neighbouring Science Park buildings |
| Spira | Faceted waterfront theatre with a glazed base and pale upper volume |
| Kvarter | 85 simpler context footprints, including Länsstyrelsen and surrounding streetscapes |
| Mark | Shore, floating pier, lake, ground, bridge approaches, roads, paths, parking, 205 tree positions, 39 benches and three cycle parking locations |

## Accuracy

The 114 footprints include parts of complexes. They are the mapped building ways selected by centre point inside the study rectangle, excluding polygons smaller than 10 square metres. This is not a complete survey. The background buildings use generic roofs, colours and window rhythms. The principal facades are visual interpretations of the photographs below. Building heights use tagged floor counts where available and estimates elsewhere. Roof equipment, balcony spacing, shop fronts, stains, plantings, furniture shapes and parking bay layouts are illustrative. Street elevations are flat except for the bridge approaches, which are simplified ramps. Paths and roads are visual surfaces. No routing, functional entrances or interiors.

## Sources

* [Jkpg City](https://jkpgcity.se/) and Destination Jönköping photographs of the [night skyline](https://jkpg.com/images/18.53a44b241a1a16bea5cddf9/1793970466011/Atollen08_J%C3%B6nk%C3%B6ping_DJAB_1920x1080.webp), [Bauers brygga](https://jkpg.com/images/18.17606153196108fa203377d4/1744829975097/bryggan%20exteri%C3%B6r.webp) and [waterfront seating](https://jkpg.com/images/18.17606153196108fa20333ffe/1744785611220/cityh%C3%A4ng_atollen_djab_1920x1080.webp). These inform the three projecting glazed volumes, warm wood, awnings, railings, trees, riprap and apartments above retail. The promenade geometry follows the mapped quay and piers.
* [Göta hovrätt](https://sv.wikipedia.org/wiki/Göta_hovrätt) moved to the western shore in 2023. [Courthouse exterior](https://commons.wikimedia.org/wiki/File:Göta_Hovrätt_och_kammarrätten_i_Jönköping.jpg) shows the stepped mass, narrow vertical fins and lawn. [Rättscentrum](https://commons.wikimedia.org/wiki/File:Rättscentrum,_Jönköping_02.jpg) shows the contrasting brown police block, pale diagonal screen, glazed link, stone seating and planting. The old courthouse at Hovrättstorget is outside the study.
* [Campus aerial](https://commons.wikimedia.org/wiki/File:Aerial_view_of_Jönköping_University,_Sweden.jpg) and [lake view](https://commons.wikimedia.org/wiki/File:Jönköpings_högskola_Munksjön.jpg) show the ochre engineering school wings, horizontal glazing and taller buildings behind. The remaining campus buildings use simpler mapped forms.
* [Spira from the lake](https://commons.wikimedia.org/wiki/File:Spira_Munksjön_Jönköping.jpg). The outline and waterside paths come from the map, the height breaks and vertical orange accents from the photograph.

Textures are generated locally. Reference photos are linked only.

## Map and licence

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The local derivative database [map.json](map.json) is provided under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Retain map attribution when displaying or redistributing the derived scene. [Source extent](https://www.openstreetmap.org/#map=16/57.7790/14.1669). The file contains selected polygons, road lines, furniture points and OSM building way IDs. Local coordinates in metres use east = (longitude − 14.165) × 59500 and north = (latitude − 57.78) × 111365. Exported GLB axes are X east, Y up, Z south. Lake level is −1.62 m. These are local approximations.

## Rebuild

Keep the sibling asens-by, bridges and waterfront directories. From this folder, run the following in a Python environment with GEOS 3.10 or later.

```sh
python -m pip install 'trimesh>=4.6' 'shapely>=2.1' numpy Pillow
python city.py
python assemble.py
```

The first script regenerates the six parts. The second can also run independently against the existing assets to create NorraMunksjon.glb. Use either the assembled file or its parts in a scene.
