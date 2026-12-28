# Art Direction

Status: Accepted as working direction (docs/DECISIONS.md D-002). The look is accepted; the technique that draws it is not.

This is the current visual target, not a final art bible. It will be shaped by building: the user wants to feel what is right and wrong in a growing build rather than in more isolated look tests.

Reference image: **IMG_0368** (art/moodboard/REFERENCES.md). Living reference implementation: **experiments/04-haze-look**. History and the alternatives tried (02–07): art/moodboard/SYNTHESIS_01.md and SYNTHESIS_02.md.

## Visual north star

"There isn't actually that much here, but somehow this place feels real."

The look is drawn, not photographed: a few colours, flat layers of haze and light that carries the image. Detail is suggested by colour and light more than modelled.

## The look (from 04)

These traits define the style. A build that loses one of them has drifted.

| Trait | What it means |
|---|---|
| Hard palette | Every pixel snaps to a limited palette (about 30–48 colours) chosen per time of day and season. The palette is authored, not generated. Light dither is allowed. |
| Haze as layers | Distance is quantised into a few flat haze layers, like stage flats. Toward the sun the haze takes the sun's colour. |
| Stepped halos | Sun and lamps get round halos; the palette turns the falloff into rings. Distant lamps become soft dots. |
| Light you can see | Dusty cones under lamps, banded sun shafts, strongest at golden hour. Light is banded, never dithered. |
| Strokes inside surfaces | Horizontal paint-like strokes within a surface; silhouettes, frames, corners and eaves stay crisp. |
| Pixel detail per material | Boards, brick courses, roof rows, grass tufts, asphalt cracks, foliage clumps. Detail fades out before it becomes smaller than about 1.5 pixels, so it does not crawl. |
| Bright silhouette edges | The top edge of a silhouette against distance catches the sky colour. |
| Smeared reflections | Lamp and tail-lamp reflections on wet asphalt and water as broken vertical streaks. |
| Grain | Animated film grain, 1/1000 of the screen's height per grain so it is as strong on a dense tablet screen, after the palette snap. |
| Low internal resolution | Rendered at a few hundred rows and upscaled sharply. |

**Baseline** (the state 04 opens in): blue hour, 480 rows, palette on, dither on, light effects on, medium grain, 40 mm, summer.

## User-stated drivers

These rank above generic guidance in this document.

1. **The sun is always a driver.** When it shines you should always know where it is. Facing it at sunset should be close to blinding, with shafts through trees and houses. Rule: *the sun may blind; other lights get stylised halos, not generic bloom.*
2. **Weather is felt, not only seen.** Rain against the face, cold in the spine. On a screen that means wet surfaces and reflections, drops and frost on the view or the lens, breath, sound and small camera behaviour, not only a colour grade. Sound is probably half of it and has no place in the architecture yet.
3. **Light artefacts are welcome.** The user is "not afraid to let it clip". Halos, shafts and clipped highlights are part of the look; generic bloom on every bright surface is not. *Under trial since 2026-12-28 (#229, `--pigment`, off): the user has asked for more bloom from everything bright; if it is accepted, this rule and the anti-goal below change.*

## Subject matter

From the references and Moheda itself:

- **Light is the subject.** One light source often carries the whole image: a street lamp, a lit window, the low sun.
- **Ordinary infrastructure is the beauty.** Power lines, lamps, signs, parked period cars, fences, masts. OSM lacks most of these, so the generator must supply them.
- **Emptiness and solitude.** No crowds. Quiet, slightly melancholic.
- **Swedish vernacular.** Board-clad wooden houses in red, green and white, red and yellow brick villas, three-storey rental blocks, low industrial sheds, grass verges instead of sidewalks, hedges, stone walls, birches everywhere.
- **Big skies.** The sky is art-directed, not a backdrop.
- **Interiors** are at minimum visible and photographable through windows.

## Time, weather and seasons

Time of day and season are independent axes; each changes the palette as well as the light.

- **Time of day:** golden hour, midday, overcast, blue hour, night. Overcast is most of the year and has to be beautiful on its own terms; the sun should still be locatable as a bright patch.
- **Seasons:** summer, late summer, autumn, late autumn, first snow, winter, snowmelt, spring, early summer. Seasons change foliage, grass, snow, wetness and haze, and add their own palette ramps.
- **Rain:** darkened materials, wet surfaces, smeared reflections.
- **Winter:** cold palette, snow on up-facing surfaces, frozen water, snowfall that thickens the haze.

## Detail philosophy

Prefer many small meaningful cues over a few detailed hero assets. A house reads through roof shape, cladding, window frames and cross bars, door, chimney, hedge and wear. A street reads through kerbs, lamps, signs, parked cars and verges.

Surface detail belongs to the material and stays inside its surface. Generic procedural patterns (every wooden house with the same boards) are a known weakness of 04; place-specific variation is an open question (Architecture Review 01, question 15).

## Photography

The photographic camera should reward finding light, choosing focal length, waiting for the right time and weather, and shooting into the sun. Flare arcs and bokeh probably belong to the camera viewfinder; the eye view gets halos and shafts. The accidental "overdrive" lens look (experiment 02, X) is kept as a candidate lens character or special state.

Open: how depth of field, exposure and lens character work in a palette-snapped, low-resolution image.

## Anti-goals

- photorealism for its own sake
- generic bloom and HDR on everything (the sun and stylised halos are the exception)
- detail smaller than a pixel that crawls in motion
- strokes, dither or noise that cross silhouettes and blur the drawing
- oversaturation outside the authored palette
- generic asset-store aesthetics and uniform procedural repetition
- AI-slop visual randomness
- detail that exists only to demonstrate technology

## Open questions

- How the look survives on real content at scale: many buildings, dense vegetation, close range at 1–5 m.
- Whether daylight and midday hold as well as blue hour.
- Place-specific surface detail versus generic procedural patterns.
- Photography in this look (above).
- Sound as part of weather and place.
