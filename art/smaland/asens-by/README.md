# Åsens by, Haurida • Småland

![Brygghuset and Lillstugan above Undantaget and the parking study](preview.jpg)

Standalone exterior studies for Somewhere. Open each GLB separately. Metres, Y up, front towards +Z, origin on grade below the house centre. Each garden is 22 × 17 m. Garden and Fence nodes can be hidden. No game registration, collision, interiors or measured site coordinates.

## Evidence and interpretation

The [visitor guide](https://asensby.se/besok/) and [illustrated map](https://asensby.se/wp-content/uploads/2024/05/besokskarta-asensby.png) place Lillstugan (7) by the rectory courtyard, Brygghuset (8) near the lane opposite it, and Undantaget (13) further down the lane beside Södergården (14). Preserve that separation if assembling a larger scene. The kitchen garden (9) is across the hedge south of the rectory group.

Front elevations from [Åsens by's accommodation photographs](https://asensby.se/bo/stugor-rum/). The visitor map supplies the name Lillstugan, the accommodation page also uses Arrendatorbostaden.

| Study | Photo cues | Estimated body |
| --- | --- | --- |
| [Brygghuset](https://asensby.se/wp-content/uploads/2024/05/brygghuset-asensby.jpg) | Low roof with yellow moss, door left of one four-pane window, fence beyond | 7 × 4.4 m |
| [Lillstugan](https://asensby.se/wp-content/uploads/2024/05/lillstugan.jpg) | Long facade, centred ochre door with small light, pale corner boards, low steps | 12 × 5.6 m |
| [Undantaget](https://asensby.se/wp-content/uploads/2024/05/undantaget-asensby.jpg) | Projecting glazed porch, high small windows, chimney, white trim | 10.7 × 6 m |

Scale inferred from doors. Side and rear openings, foundation heights, garden boundaries, paths and wear patterns are conjectural. Undantaget omits the partly visible rear extension. Original procedural textures only. Dark lower board ends suggest splashback, timber grain breaks through paint and the roofs vary in lichen cover. Glass is opaque.

[Access instructions](https://asensby.se/om-oss/hitta/) distinguish the visitor and hostel approaches. Parking inside the reserve is forbidden. The hostel car park has two accessible spaces. Parking.glb is a separate **generic** gravel turnout with wheel tracks, sign, posts and fence. Its 30 × 21 m plot, surface, layout and furniture are illustrative. Neither actual lot nor its accessible bays are mapped here.

## Rebuild

Run `python -m pip install numpy pillow trimesh` and `python build.py` in this directory to overwrite the four GLBs. Tested with trimesh 5.2.6. Preview rendered after GLB import in Blender 4.3.2.

## Farm buildings and the rectory

![Prästgården, Svinhuset, Teklas loge, museum, Magasinet and Vebóa in row order](farm.jpg)

Run `python farm.py` next to build.py for these six additional studies. Each file has an independent plot 24 m deep. Hide Ground and Boundary nodes for reuse on different terrain. The planted beds and furniture belong to the named detail groups.

| File and visitor map number | Evidence | Interpretation |
| --- | --- | --- |
| Prastgarden.glb (6) | [Courtyard view](https://asensby.se/wp-content/uploads/2024/04/FotografEmmaIvarsson_20190924-3-kopia.jpg) shows two storeys, a central white porch and trees flanking the approach | 16 × 8 m, approximate window spacing and hedges |
| Svinhuset.glb (10) | [Lane view](https://asensby.se/wp-content/uploads/2024/05/svinhuset-asensby.jpg) shows horizontal red timber, low white-trimmed gable opening and gravel along the wall | 14 × 6 m, side entrance inferred |
| TeklasLoge.glb (1) | [Shop entrance](https://asensby.se/wp-content/uploads/2024/05/handelsbod-entre.jpg) and [venue history](https://asensby.se/fest-konferens/vara-lokaler/) inform the ramp, ochre door and converted barn | 24 × 9 m, simplified single range, doors closed, benches inferred |
| Museum.glb (16) | [Gable detail](https://asensby.se/wp-content/uploads/2024/05/museum-asens-header.jpg) and [farm museum description](https://asensby.se/besok/saker-att-gora/gardsmuseum-och-utstallningar/) | 18 × 8 m study of Södergårdens ladugård. Sign and lamp moved to the long side, secondary wing omitted |
| Magasinet.glb (4) | Exhibition building in Tekla's garden per museum guide and map | 6 × 4 m. Raised threshold and planting beds imagined, separate from the mapped kitchen garden |
| Veboa.glb (12) | Small information stop on the visitor map | 5 × 3 m. Wood stack, blank notice board and picnic table imagined |

These are facade studies. Unseen walls have simplified cladding, with no attempt to reconstruct unseen openings. The stone boundaries, planting, tree species, precise road widths and weathering are illustrative. No source photography is embedded.
