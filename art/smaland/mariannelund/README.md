# Mariannelund • Torget and Västra Storgatan

![Mariannelund overview, optional fictional storefronts, fountain and paint shop](preview.jpg)

The middle panorama shows the optional game layer. Torget.glb is the complete exterior study. It combines three new models (Centrumhuset, Engdahls and Torghuset) with Mathörnan from the neighbouring places folder. Each new house also has its own GLB. Metres, Y up. The standalone fronts face +Z. This is a compressed composition of photographed places, without interiors, collisions or game registration.

**Variant.glb is fictional.** Add this optional layer at the same origin as Torget.glb for a pizza shop, hairdresser and ATM. It contains only the additions. The base export excludes them. The placement is a design experiment and makes no claim about real businesses.

## Explore

The downloadable package includes Mariannelund.html. Open it in a WebGL 2 browser with JavaScript enabled. Choose one of five views using the buttons or keys 1–5. Drag to orbit, scroll to zoom, right-drag to pan. Spelvariant toggles the optional layer and moves the camera to the shops. Both models and Three.js are embedded. The repository stores the source for this viewer.

## Evidence and limits

The main reference is Håkan Skogsjö's photo series from 28 July 2016, viewed on Wikimedia Commons. No source images are embedded in the models.

- [Across the fountain](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image04.jpg) and [reverse angle on the shops](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image05.jpg) show the long dark window band, pale fascia, Centrumhuset lettering, Stenbergs sign, adjacent ICA, roadside parking, planters and fountain. The model uses a 52 × 13 m main block. Window counts, small lettering and upper services are approximated.
- [Square](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image06.jpg) and [shelter and terrace](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image07.jpg) support the benches, paved basin, central jets, shrubs, glass shelter, yellow apartment house and red parasols. Torghuset is a descriptive model name. Its shop sign is left blank. The carved stone is represented by a simple boulder.
- [Crossing](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image08.jpg), [Engdahls Färg](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image09.jpg) and [Västra Storgatan](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image12.jpg) inform the zebra markings, ochre plaster, balcony, striped awnings and forecourt. The island, branching streets and bus lane are simplified into one short street.
- [Mathörnan](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksjö_2016-07-28_image01.jpg) is reused without its previous pavement. [Map context](https://www.openstreetmap.org/#map=17/57.6167/15.5711) © OpenStreetMap contributors.

The street bends, plot orientation and spacing have been changed to fit the scene. The model is neither a surveyed layout nor an inventory of today's tenants. Rear walls, garden edges, cars, precise parking positions and surface wear are illustrative.

## Build

Keep the adjacent asens-by/build.py, schools/schools.py, places/places.py and places/Mathornan.glb files. From this directory use Python 3.12 and Node.js.

```sh
python -m pip install numpy pillow trimesh matplotlib "shapely>=2.1"
python street.py
npm install --no-save three@0.180.0 esbuild@0.25.10
python bundle.py
```

This replaces the five GLBs and produces the self-contained HTML with the Three.js MIT notice.
