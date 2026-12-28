# Two churches in Aneby municipality, Småland

![Haurida on the left and Vireda on the right, with south-side details below](preview.jpg)

Standalone exterior studies. Open each GLB separately. Units are metres, Y up, east along +X and south along +Z. The origin is at grade near the nave centre. Each 42 × 30 m plot represents a cropped section of the churchyard. Paths, GateAndWall and Churchyard nodes can be hidden. No game registration, collision, interiors or measured coordinates.

## Haurida

- [Aneby pastorat](https://www.svenskakyrkan.se/aneby/haurida-kyrka) documents the timber nave, west tower, straight-ended stone choir, north sacristy and the red shingle siding and tile roof after reconstruction.
- [South-east view](https://commons.wikimedia.org/wiki/File:Haurida_kyrka.jpg) shows three tall round-headed nave lights, white masonry, a dark bell stage, four small corner spires and a taller central spire. It also shows the grass, paths and grave markers.
- [South portal](https://commons.wikimedia.org/wiki/File:Hauridakyrka_ext3.jpg) gives the alignment of the stone posts, metal gate and porch. The white pediment, chevron boarding, lanterns and small square window come from this photograph.
- [Aerial view](https://commons.wikimedia.org/wiki/File:Haurida_kyrka_fr%C3%A5n_luften.jpg) informs the low tower skirt, relative roof lengths, gate position and lane along the wall.

## Vireda

- [Aneby pastorat](https://www.svenskakyrkan.se/aneby/vireda-kyrka) describes the semicircular stone choir, north transept, sacristy and tower. Its photograph shows the square-headed south windows, bench, low stone footing and braced entrance.
- [South elevation](https://commons.wikimedia.org/wiki/File:Vireda_kyrka.jpg) shows the dark belfry with paired white openings, curved cap, lantern, slim spire and stone enclosure. [Construction overview](https://sv.wikipedia.org/wiki/Vireda_kyrka) describes tarred shingle roofs and limewashed masonry.
- [Oblique aerial](https://commons.wikimedia.org/wiki/File:0262Vireda_kyrka.jpg) shows the braced west end, arcing path, junction near the gate and hedge rows. [Wider aerial](https://commons.wikimedia.org/wiki/File:Vireda_kyrka_fr%C3%A5n_luften.jpg) shows the road and hardstanding across it. The model ends at the near road edge. No parking spaces have been inferred from that surface.

## Limits and reproduction

Illustrative scale from doors and photo proportions. Haurida's nave is modelled at 16 × 8.5 m and Vireda's at 18 × 9 m. Tower profiles, heights, joinery, rear surfaces, roof junctions and finials are approximate. Unseen elevations are simplified. The gates, walls and planting share components. Individual trees, grave markers, weather stains and path edges are illustrative. No names or source photographs are embedded. Glass is opaque.

Run `python churches.py` from this folder with numpy, Pillow and trimesh installed. Keep the adjacent `../asens-by/build.py` and `../asens-by/farm.py` for the shared geometry and material helpers. This overwrites the two GLBs. Preview rendered in Blender 4.3.2 from the exports.
