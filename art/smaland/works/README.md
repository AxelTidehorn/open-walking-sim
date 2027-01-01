# Småland | Mines and mill buildings

[Overview and detail views](preview.jpg)

Four standalone exterior studies, in metres with Y up in the GLBs. These are local scenes with independent origins, including the two sites in Taberg. Textures are generated and embedded. Hide the Huseby meshes prefixed with WaterPreview if supplying a river surface. No gameplay, collisions, traversable mine tunnels or interiors are included.

## What the references show

* **Kleva.glb** · [Kleva gruva](https://sv.wikipedia.org/wiki/Kleva_gruva) near Vetlanda. The [entrance photo](https://commons.wikimedia.org/wiki/File:Kleva_gruva_Zugang.JPG) shows lettering following the gable, red boards, a gate opening on the right, notices and gravel between trees. The lettering is modelled with thin segments. Small notices use colour blocks. The wooded slope and depth behind the doors are inferred.
* **Taberg.glb** · [Tabergsgruvan](https://sv.wikipedia.org/wiki/Tabergsgruvan). The [barred entrance](https://commons.wikimedia.org/wiki/File:Tabergsgruvan3.JPG) has a distinct asymmetric rock lip, a post on the left, broken rock and one visible rusty rail. The model ends at a dark backing behind the grille. The outer cliff is a cropped approximation.
* **Gruvbyggnad.glb** · The [timber structure at Taberg](https://commons.wikimedia.org/wiki/File:Tabergsgruvan4.JPG) has weathered red cladding, a light foundation and a long covered section on cross braces. Bay spacing, concealed deck, rear face and wooded ground are estimated. The open side is kept visible for inspection.
* **Huseby.glb** · [Huseby bruk](https://sv.wikipedia.org/wiki/Huseby_bruk) in Alvesta municipality. This study covers the light gable on the left of the [waterfront photograph](https://commons.wikimedia.org/wiki/File:A_water_mill_complex_%28149832306%29.jpg). It includes the stone base, red frames, fanlight, external wooden stairs, grass bank and a strip of water. Side windows, roof depth and bank profile are interpretations. The buildings across the channel are outside the model.

All measurements were estimated from photographs. Individual stones, trees, surface wear and stains are procedural. The linked images are references only.

## Rebuild

Keep the sibling directories waterfront, bridges and asens-by alongside works. Run from works to replace the four GLBs. The preview is rendered separately in Blender.

```sh
python -m pip install numpy Pillow 'trimesh>=4'
python works.py
```
