# Schools and indoor sport in Jönköping municipality

![Månsarp, Sanda and Idrottshuset, with details of each facade](preview.jpg)

Three standalone GLBs. Work in metres with Y up, local front facing +Z. The model origin sits at grade at the centre of the primary block. No game registration, collision, georeferencing or playable interiors. Sign lettering is geometry. Texture images are embedded. The surfaces use original procedural materials.

## What the sources show

- **Mansarp.glb**. [Månsarps skola](https://commons.wikimedia.org/wiki/File:M%C3%A5nsarps_skola.JPG) shows pale lap siding, two tall windows on the left, a blind right bay, two chimney stacks and an upper gable above a cross-braced porch. The split 18 / 96 inscription is copied from the facade. [Bus stop view](https://commons.wikimedia.org/wiki/File:M%C3%A5nsarp_bussh%C3%A5llplats.jpg) provides street and fence context. The winter photo hides the ground. Grass and an approach through the fence are inferred for a snow-free version. The bus stop itself is outside the study. Estimated body 21 × 9 m.
- **Sanda.glb**. The [field-side view](https://commons.wikimedia.org/wiki/File:Sandagymnasiet_i_Huskvarna.JPG) establishes the double sign, two long brown window bands, low pale wing, fence and grass. [View across the paths](https://commons.wikimedia.org/wiki/File:Sandagymnasiet,_Huskvarna.jpg) shows the slab ends, circulation and service structures. This model isolates the signed elevation and low wing. Other blocks, the small shed, end-wall art and full path network are omitted. Estimated long block 65 × 13 m. Repeated bays are extrapolated past obstructions.
- **Idrottshuset.glb**. The [March 2020 facade](https://commons.wikimedia.org/wiki/File:Idrottshuset,_J%C3%B6nk%C3%B6ping_2020-03-05.jpg) shows dark brick, a projecting panel frame, luminous letters, doors on either side of a glazed stairwell and pavement immediately outside. The stair is visible scenery behind a transparent pane. Use an alpha-capable viewer. [Site history](https://sv.wikipedia.org/wiki/J%C3%B6nk%C3%B6pings_idrottshus) dates the old A hall demolition to 2017 and the new building opening to January 2020. The [2011 entrance](https://commons.wikimedia.org/wiki/File:J%C3%B6nk%C3%B6pings_idrottshus_2011-06-29.JPG) is excluded. The model represents the 2020 entrance range with estimated side extensions, about 39 × 18 m. It does not reconstruct the complete complex.

Dimensions use door and storey proportions. Rear walls, depth, roof details, stair routing, drainage grates, stains and paving layouts are interpretations. The photos do not establish parking geometry, so no marked lots are included.

## Rebuild

Keep the sibling file `../asens-by/build.py`. In this folder run `python -m pip install numpy pillow trimesh matplotlib "shapely>=2.1"` and `python schools.py` to regenerate the three files. Shapely's constrained triangulation needs GEOS 3.10 or later. Letter outlines use Matplotlib's DejaVu Sans Bold. Preview rendered in Blender 4.3.2 from the GLBs.
