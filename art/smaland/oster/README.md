# Öster · Jönköping

[Model views](preview.jpg) · [Jönköping inventory](../orter/jonkoping.md)

Four individual building models in local metres. **Oster.glb** contains all four and the street and park sections in the coordinate system of [Norra Munksjön](../munksjon). Load this file once, without centring. The standalone buildings are centred for inspection. MarkOster.glb uses the assembled coordinates. No game registrations, interiors or collision shapes.

## Evidence and distinctions

* [Gamla rådhuset](https://sv.wikipedia.org/wiki/Gamla_rådhuset,_Jönköping), OSM way 531222943. [Front](https://commons.wikimedia.org/wiki/File:Gamla_rådhuset,_Jönköping_02.jpg) and [side](https://commons.wikimedia.org/wiki/File:Gamla_rådhuset_in_Jönköping,_Sweden.jpg). Five red bays, light pilasters, arched doorway, stepped cornice, dormer and flag. The shield is simplified. This is the former town hall on Hovrättstorget. The game already depicts the later town hall by Rådhusparken.
* [Göta hovrätts tidigare arkivbyggnad](https://sv.wikipedia.org/wiki/Göta_hovrätts_byggnad), way 114391177. [Yellow plaster, arched windows and entry ramp](https://commons.wikimedia.org/wiki/File:Göta_hovrätt_Ämbetsbyggnaden.jpg). The 1868 archive stands south of the 1650 courthouse. The roof colour follows the map tag. The old courthouse, square fountain, clipped trees and Kristine kyrka already have dedicated game code, so these assets omit them.
* [Jönköpings läns museum](https://sv.wikipedia.org/wiki/Jönköpings_läns_museum), way 596503935. [Nyrén facade](https://commons.wikimedia.org/wiki/File:2023_Jönköpings_läns_museum_2.jpg) and [view east across Museiparken](https://commons.wikimedia.org/wiki/File:Jönköpings_läns_museum_utsidan.jpg). Four sawtooth sections with glazed sides, red plaster, curved upper openings and a simplified rear volume.
* [Jönköpings stadsbibliotek](https://sv.wikipedia.org/wiki/Jönköpings_stadsbibliotek), way 596503936. [View from Slottsgatan](https://commons.wikimedia.org/wiki/File:Jönköpings_stadsbibliotek,_bild_tagen_från_Slottsgatan.jpg) and [entrance](https://commons.wikimedia.org/wiki/File:Jönköpings_stadsbibliotek.JPG). Stepped stone volumes, high strip windows and canopy. Upper setbacks and roof shells are simplified. The newer city archive further east is outside this study.

Heights, unseen elevations, furniture, road markings, vegetation and wear are estimated. The four models are exterior studies. Isolated patches of terrain are intentional. The rest of the city is omitted. Photo links are for reference only. Textures are procedural.

## Map and build

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The [selected ways](map.json) are provided under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Retain map attribution on redistribution and public display. Source metres east and north are relative to 14.165° E, 57.78° N using 59500 and 111365 metres per degree respectively. In exported GLB, X is east, Y is up, Z is south.

Keep asens-by, bridges and waterfront as siblings of oster. With Python and GEOS 3.10 or later, from this directory run the following to replace all six GLBs.

```sh
python -m pip install numpy Pillow 'trimesh>=4.6' 'shapely>=2.1'
python oster.py
```
