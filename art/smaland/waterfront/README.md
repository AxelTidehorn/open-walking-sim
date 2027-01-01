# Småland | From Gränna to Emmaboda

Six standalone exterior models in local metres. The GLBs contain embedded procedural textures and separate meshes for the surrounding ground. No world placement, collision shapes or game changes. The two Kalmar sites have independent origins. Hide the meshes prefixed with WaterPreview in Granna and Vasterport when using a world water surface.

[Overview and detail renders](preview.jpg)

## Reference notes

The links below document the shapes, surfaces and surroundings used for each study. The models combine views from different dates. Dimensions other than the listed reference lengths and heights are estimates. Stains, fading, vegetation placement and surface wear are authored details. No photographs are embedded.

### Granna.glb · Gränna fyr

[Gränna harbour](https://sv.wikipedia.org/wiki/Gränna_hamn) gives a tower height of 5 m. The [ferry view](https://commons.wikimedia.org/wiki/File:Ferry_MS_Christina_Brahe_02.jpg) and [lighthouse photographs](https://commons.wikimedia.org/wiki/Category:Gränna_fyr) show the taper, exterior ladder, dark lantern framing and green cap. The square concrete footing has a damp waterline. The rock arm is a short section with an estimated profile.

### Sparo.glb · Spårö båk, Västervik

The [25 m beacon](https://sv.wikipedia.org/wiki/Spårö_båk) has a square plastered shaft and a flared red roof. See the [roof and windows](https://commons.wikimedia.org/wiki/File:Spårö_Båk_IMG_8450.jpg) and [approach from the water](https://commons.wikimedia.org/wiki/File:Spårö_båk_vid_inloppet_till_hamstaden_Västervik.jpg). The island view shows exposed rock and pines. The foot of the tower is obscured, so the path, entrance steps and immediate ground are inferred. Only the summit is modelled.

### Vasterport.glb · Västerport and Ravelinsbron, Kalmar

[Gate history](https://sv.wikipedia.org/wiki/Västerport,_Kalmar) · [bridge approach](https://commons.wikimedia.org/wiki/File:Västerport_Kalmar_01.jpg) · [vault](https://commons.wikimedia.org/wiki/File:Valvet_i_Västerport_Kalmar.jpg) · [setting](https://commons.wikimedia.org/wiki/File:Kalmar_Water_Tower.jpg)

Timber decking and braces lead across Systraströmmen to the open, paved arch. Stone retaining walls support grass banks. The bridge run of about 34 m, tunnel depth and rear elevation are estimates. The decorative panel is simplified.

### Vattentorn.glb · Kalmar gamla vattentorn

[65 m tower](https://sv.wikipedia.org/wiki/Kalmars_gamla_vattentorn) · [elevation](https://commons.wikimedia.org/wiki/File:Kalmar_F_d_Vattentornet_01.JPG) · [surroundings](https://commons.wikimedia.org/wiki/File:Kalmar_Water_Tower.jpg)

Brickwork, pale bands, projecting corbels and repeated apartment windows follow the photographs. The flags extend above the masonry. The garden, path alignment and tree spacing are approximate.

### Soffan.glb · Långa soffan, Oskarshamn

[History and length](https://sv.wikipedia.org/wiki/Långa_soffan) · [bench](https://commons.wikimedia.org/wiki/File:Långa_soffan.jpg) · [harbour outlook](https://commons.wikimedia.org/wiki/File:Långa_soffan_utsikt.jpg)

Twelve 6 m sections form the 72 m seat. Faded boards and dark iron supports run between a planted retaining wall and a railing on the lower Rådhusterrassen. The terrace depth and planting pattern are estimates. The harbour beyond the railing is omitted.

### Emmaboda.glb · Emmaboda station

[Station](https://sv.wikipedia.org/wiki/Emmaboda_station) · [platform](https://commons.wikimedia.org/wiki/File:Emmaboda_station_2024_2.jpg) · [street](https://commons.wikimedia.org/wiki/File:Emmaboda_Järnvägsstationen_02.jpg) · [additional view](https://commons.wikimedia.org/wiki/File:Emmaboda_järnvägsstation.jpg)

The plastered central building, low wings, green frames, glazed bay and raised lettering follow the two elevations. The platform, two sample tracks with overhead wires, asphalt crossing, drains and parking lines represent a short section. Track count, bay layout and road markings are illustrative.

## Regenerate

Keep the sibling folders asens-by, bridges and schools alongside waterfront. From this directory run the following with Python and GEOS 3.10 or later.

```sh
python -m pip install numpy Pillow 'trimesh>=4' matplotlib 'shapely>=2.1'
python places.py
```

The script replaces all six GLBs. The preview is a separate Blender render.
