# Virserum • a compact narrow-gauge yard

![Station, timber freight shed and an orange railbus at Virserum](preview.jpg)

Use **Virserum.glb** for the complete 86 × 42 m diorama. Station.glb, Goods.glb and Railbus.glb are independent exports centred at their own origins. Metres, Y up. Building fronts face +Z. The railbus is stationary. This is an exterior study without game registration, physical simulation, collision or interiors.

The offline release includes **Virserum.html**. Open it in a WebGL 2 browser. Choose a view with the five buttons or keys 1–5. Drag to orbit, right-drag to pan and scroll to zoom. The compiled viewer includes Three.js with its MIT notice and embeds the entire GLB. The repository stores the viewer source and model separately.

### Reference notes

- [Station history](https://sv.wikipedia.org/wiki/Virserums_station) describes the two 1911 buildings, the freight extension in 1936 and its role in the furniture trade. The [railway association](https://smalsparet.com/cykla-dressin/cykla-dressin-fran-virserum/) describes the current route towards Flaten.
- [Platform view](https://commons.wikimedia.org/wiki/File:Smalspåret_Virserums_station.jpg), [end elevation](https://commons.wikimedia.org/wiki/File:Virserum_-_Viserums_stationshus-3_25022016-AP.JPG) and [street front](https://commons.wikimedia.org/wiki/File:1649_Järnvägstation_Virserum.jpg) show the broken roof slopes, central dormers, semicircular roof lights on the track side, green joinery, white trim, stone base and different door positions. Model body 16 × 10 m. End treatments simplified and partly mirrored.
- [Loading side](https://commons.wikimedia.org/wiki/File:Virserum_-_Virserums_station-2_25022016-AP.JPG) shows a long red store, raised timber platform, paired doors, lamps, white window casings and a track lever. The model uses a 28 × 8 m store on piers. Length, door rhythm and hidden loading side are inferred.
- [Railbus front](https://commons.wikimedia.org/wiki/File:1647_Järnvägstation_Virserum.jpg) and [opposite view](https://commons.wikimedia.org/wiki/File:1648_Järnvägstation_Virserum.jpg) inform the rounded corners, dark glazing, orange ribs and three lights. The car is a stylised composite with simplified running gear. The [station gallery](https://commons.wikimedia.org/wiki/Category:Virserums_station) includes the red telephone kiosk.
- [Location and streets](https://www.openstreetmap.org/#map=18/57.32090/15.57750) © OpenStreetMap contributors. The long gap between the two buildings is deliberately compressed to 36 m between centres. Two parallel tracks with nominal 891 mm gauge stand in for the yard. The indicator is static and no working turnout is modelled. Secondary buildings, most of the town and the full street network are omitted. Trees, surface wear, exact dimensions and object placement are artistic estimates. Photographs were viewed as references only.

### Recreate locally

Keep the sibling files ../asens-by/build.py and ../schools/schools.py. Run the following in this folder with Python 3.12 and Node.js installed.

```sh
python -m pip install numpy pillow trimesh matplotlib "shapely>=2.1"
python yard.py
npm install --no-save three@0.180.0 esbuild@0.25.10
python bundle.py
```

The Python scripts overwrite the generated models and viewer. The preview was rendered from the exported scene in Blender 4.3.2.
