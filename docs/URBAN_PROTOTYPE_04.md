# Urban prototype 04 — exact shared edges and bounded ground links

Follow-up to [prototype 03](URBAN_PROTOTYPE_03.md), still opt-in in draft PR #205. The normal shipping world and existing location selection are unchanged.

## Geometry rules

- **Contact is not proximity.** For the joined-roof experiment, both buildings must already qualify for the untyped multi-storey frontage treatment, share the same frontage group, and have stable rectangular footprints with exactly one full coincident edge and opposite outward normals. The road overlap/clipping checks must leave both footprints intact. No centimetre-scale snapping, partial-edge inference, movement or merges. Known-use/POI/edit precedence remains.
- Inside that shared wall, suppress only complete generated windows (including trim) below the neighbour's generated wall top. The random draws still happen; windows above remain. Where the source storey count was unknown, the previous marked inference drives generated height, not a purported fact about real windows. The classified exterior street edge gets the entrance.
- Use existing flat roof geometry or a deterministic street-parallel pitched roof confined to the actual four corners, no projected eaves, gutter or coping. Roof shape is a visual fallback. No change to mapped ground footprints or observed wall heights. No support yet for interrupted/nonrectangular shared edges, real roof tags, different wall construction, or a full existing building next to a named/edited one.
- **Bounded ground link.** Only bridge a 0.10–1.00 m gap from an existing `sett_square` yard edge spanning the full applied facade. Reject overlap with other footprints, yards, mapped parks/forest/water/parking/industrial areas; sample existing green land cover, wet areas and car roads. The normal yard material, footstep query and clearance lists are reused. The strip is an in-memory visual inference; it never replaces source areas or paves backyards wholesale. It is not a general sidewalk network or a guarantee against unmapped green space.

## Synthetic experiments (Godot 4.8 headless)

| Fixture | Static triangles A → B | Instance transforms A → B | Buildings | Notes |
| --- | ---: | ---: | ---: | --- |
| Street (unchanged input) | 20,663 → 20,708 | 2,385 → 1,402 | 9 → 9 | Previous counts preserved |
| Joined | 21,239 → 18,642 | 2,302 → 1,299 | 9 → 9 | Six joined houses; 45 covered windows removed, 20 exposed side windows retained |
| Links | 20,606 → 20,659 | 2,542 → 1,444 | 9 → 9 | One 0.5 m × 12 m inferred strip, green/partial controls untouched |

All three opt-in variants preserve output footprints. The original default fixture still serializes to SHA-256 `6440de0588ebf17e334def229f58a1d536d7bd857ffef4d71cb40f17e9ecc05b`. The joined test verifies both roof variants, unchanged mapped wall heights, negative controls for partial contact, duplicate footprints and a 1 cm gap, and ten actual roof triangles on the north row staying inside one source footprint. The links test checks ground/clearance and the actual generated ground triangle at the sample point, refuses the mapped park and incomplete alignment, and verifies unchanged source areas. These geometry counts are not GPU timing or measured FPS.

## Compare in the lab

From `game/`:

    godot --headless --path . --script tests/test_urban_joined.gd
    godot --headless --path . --script tests/test_urban_ground_link.gd
    godot --headless --path . --script experiments/urban_compare.gd -- --fixture=joined
    godot --headless --path . --script experiments/urban_compare.gd -- --fixture=links
    godot --path . experiments/urban_slice.tscn -- --fixture=joined
    godot --path . experiments/urban_slice.tscn -- --fixture=links

For the visual scene, select the fixture in the editor's `fixture_mode` property or the CLI flag. The red overlay marks classified street fronts, shared walls and the ends of ground links. Switch between A/B, use the same camera and focal length, turn off markers for visual assessment. In addition to headless generation, the visual lab now accepts a **local compact world**, with the same input guard as the headless compare runner and matching data-derived cameras. After obtaining urban sample data as described in prototype 02:

    godot --path . experiments/urban_slice.tscn -- --world=/tmp/urban-vaxjo.json --district=-240,-240,480,480

Both modes were exercised using the same *synthetic* local JSON export. The visual scene rejects out-of-bounds inputs. For local samples, camera 1/2 use the first applied frontage when one exists; otherwise they give elevated district views. This is diagnostic, not a playable new location.

## Remaining gate

Moheda's existing observations remain a negative control; the real Växjö extract was not accessible. Do not equate synthetic results with a city validated against real mapping. Verify roof shapes and street/yard boundaries, any visual seam or hidden opening, moving player/car views, and real PC Mobile-renderer performance on the first actual larger-city sample. The Godot 4.5 baseline remains untested here. Next: use a real extract rather than tune more assumptions into this tiny fixture.
