# Art-direction synthesis 02 — sun, weather and Moheda

Status: Candidate. It builds on [SYNTHESIS_01.md](SYNTHESIS_01.md) and reads [REFERENCES.md](REFERENCES.md) batch 02 plus the user's own statements below. It does not change ART_DIRECTION.md until the user accepts it.

## User statements (2026-12-05, verbatim intent)

1. **The sun is always a driver.** The reference feeling is the sun in GTA Vice City: so strong that you cannot see through it when you face it at sunset. When the sun shines there should be godrays, and you should always know where the sun is.
2. **Weather is felt, not only seen.** When it rains you should feel the rain against your face. When it is cold you should feel it in your spine.

These are stated goals, so they rank above the generic anti-goals in ART_DIRECTION.md. They are recorded as Candidate, not Accepted.

## What batch 02 adds

### The user's own photography (6251–6280)
- **Shooting into the sun is the signature.** Four of six photos are backlit with flare arcs, haze and bokeh (6255, 6268, 6280, partly 6254). This is the same thing as statement 1 seen through a lens.
- **Close range and shallow depth of field.** Stems, flowers, bark at 0.3–2 m. This fills the "close range" gap from synthesis 01.
- **Graphic infrastructure against sky** (6251) confirms the power-line signal from batch 01.
- **Frame within frame** (6267): a dark tunnel opening onto light.

### Moheda as it is (Street View 9718–9723)
- Mixed vernacular: red brick villas, board-clad wooden houses (red, green, white), yellow brick with green frames, 3-storey rental blocks with glazed balconies, low industrial sheds.
- Street furniture and edges: grass verges instead of sidewalks on residential streets, low hedges, stone walls, cobblestone traffic islands, pylon signs, a gas station canopy, a workshop chimney, birches everywhere.
- Light in all six: flat overcast. This is what most of the year looks like, and it is the baseline the game must make beautiful, not only golden hour.

### Other light (0389–0393)
- Low sun on pine bark, red cottage against deep green, still water reflections, a gravel road with a roundpole fence: the Swedish summer-evening palette.
- The two renderings (0392, 0393) contribute haze and light shafts through foliage, not their polish or composition.

## Tensions to decide

1. **Blinding sun vs. "avoid excessive bloom/HDR".** The user's statement wins for the sun. Proposed rule: *the sun is allowed to blind; nothing else is.* Lamps get stylised halos (synthesis 01), the sun gets glare, godrays and exposure, and generic bloom on every bright surface stays an anti-goal.
2. **Glare vs. pixel/dither.** A blown-out sun quantised to ~10 levels produces hard rings of colour around the disc. This may be a feature (it reads as pixel-art sun) or ugly. Only a test can tell.
3. **Overcast baseline vs. a sun-driven identity.** If the sun is the driver, overcast days need their own hook: soft wrap light, rain, wet reflections, the sun as a bright patch behind clouds so you still "know where it is".
4. **Lens flare belongs to whom?** The user's photos have flare because of a lens. Proposed: the eye view gets glare and godrays; flare arcs and bokeh belong to the camera viewfinder, which ties the sun to the photography mechanic.

## Implications for rendering and feel (hypothesis)

Sun (cheap, fits the low-res pipeline):
- Sun disc rendered far above scene brightness, then tone-mapped *before* quantisation.
- Screen-space godrays: radial blur from the sun's screen position over an occlusion mask (trees, houses). Cheap, and works at low resolution.
- Exposure that reacts when facing the sun: the world darkens into silhouette, which is what makes the sun "impossible to look through".
- Long hard shadows and a strong warm/cool split so the sun's direction is readable even when it is off-screen.

Rain and cold have to work through screen, sound and camera, because a walking game has no body to feel with:
- Rain: drops hitting and running on the screen, which the photo camera inherits as drops on the lens; wet surfaces and reflections; hiss and drip audio that changes under roofs and trees; slight squint/narrowed exposure when walking into the wind.
- Cold: visible breath, frost creeping at the screen or viewfinder edges, cold blue grade, wind audio, tiny camera shiver when standing still, slower hands on the camera.
- **Sound is probably half of "feel it in the spine".** The architecture has no audio section yet; that is a gap.

## Recommended next experiment

Extend experiment 02 (look prototype) with a sun-glare iteration: an HDR sun disc, screen-space godrays, exposure reaction when facing the sun, all through the existing low-res/dither pass. It answers tensions 1 and 2 in one short test. Rain and cold come after, because they need audio and a wider prototype.

## User feedback on look test 01 (2026-12-05)

- Liked the first prototype.
- Wants **higher resolution and more detail**.
- Is "weak for always having a little **grain**".
- Likes **cinematic colours with clear grading**.
- Asked for a ~40 mm focal length.

Reading: this moves the candidate from "pixel/dither as the rendering" towards **a film look**: full resolution, grain, strong per-scene grading, with Hopper still deciding light and composition. Pixel/dither is not rejected; it stays a toggle in experiment 02 until the user compares. The pixel-crawl risk from synthesis 01 shrinks accordingly. Look test 02 implements this. Status: Candidate.

## User feedback on look test 02 (2026-12-05)

- **Dither:** wants something in between, neither off nor chunky pixels.
- **Vegetation:** wants it more detailed, because the flat ground makes the place hard to feel.
- **Light:** wants more aggressive bloom and light artefacts, clear light cones and diffuse light, and is "not afraid to let it clip".

This settles tension 1 above in the user's favour: bloom and lens artefacts are wanted, not an anti-goal. What remains open is whether they belong to the eye view, the camera, or both (tension 4). Look test 03 implements the feedback. Status: Candidate.

## Kept effect: "overdrive" (found by accident, 2026-12-05)

The first build of look test 03 had three bugs at once:

- The bloom chain was not normalised, so it was about 5× too strong.
- Lens ghosts, halo ring and streak were fed by the whole bright sky instead of only very bright sources.
- The dither uniform started off, so 16 palette levels showed as hard bands.

The user's reaction: "the lens ghosts in the first contact sheet go kinda hard". Not something to have on all the time, but **to remember and use somewhere**.

What it looks like: concentric rainbow halo rings and posterised colour bands spreading from every light source, ghosts sweeping across the frame, the whole image washed in light. It is dreamlike and over-exposed.

Reproducible in experiment 02 with **X**. That key sets bloom normalisation from .2 to 1, the ghost threshold from 1.2 to 0, and turns dither off.

Candidate uses, none decided:

- A photo-camera lens character or filter, for example a cheap or old lens.
- A transient state when staring into the sun for a while, tied to "so strong you cannot see through it".
- Memory, dream or rare-weather moments.
- Golden-hour "magic" in specific places.

## Second interpretation: pixel-texture look (2026-12-05)

The user found look test 03 with overdrive too much ("not really playable, a bit distracting"). They asked for an alternative interpretation built on the game-style references, "more pixel art", built in a completely different way rather than as options on the film prototype.

This is now experiment 03:

- Everything is painted as pixel art at runtime: textures, sprites and sky.
- Rendering is low resolution.
- There is no bloom chain.

Experiment 02 stays as the film interpretation. The two are candidates to compare, and neither is decided.

## Third interpretation: the style of 0368 (experiment 04)

User request (2026-12-05): one last alternative that captures the style of IMG_0368, "more art style than circumstances". experiments/04-haze-look draws Moheda unlit and does all light, haze, halos, strokes and a hard per-preset palette in one screen-space pass. Status: Experiment, awaiting the user's verdict next to 02 and 03.

## Hybrid (experiment 05)

The user asked which of 02, 03 and 04 I prefer. I answered 03 as the base, plus 04's haze layers, lamp halos and reflections. 02 was judged too distracting and its lens ghosts are kept for a special mode. The user then asked for that in-between: experiments/05-hybrid-look. Status: Experiment. My preference is an opinion from stills, not a decision; motion on a real GPU decides.

## Flat and gouache (experiments 06 and 07)

The user asked for a completely different style to explore. I proposed the untested "flat shapes + hard light" family (closest to Hopper, and free of pixel crawl), with gouache as a painterly alternative; the user wanted both. experiments/06-flat-hopper-look is a clean, full-resolution toon render with blue shadows and a painted sky. experiments/07-gouache-look is the same scene with a brush (Kuwahara) pass, pigment pooling and paper. Status: Experiment, both.

## Direction chosen for further exploration: 04

After seeing 02–07, the user said they could not choose. They then chose to explore 04 further, "more controlled, keep it inside the surfaces". Since then 04 has gained:

- edge-aware strokes
- period cars
- a dark blue 0368-style sedan under a lamp, with lit tail lamps
- slightly stronger sun shafts
- a season axis

On 2026-12-06 the user picked these settings as the starting point for further work: **blue hour, 480 rows, palette on, dither on, light effects on, medium grain, 40 mm**. 04 now opens in that state.

Status: Experiment. This is the baseline for exploring 04, not an accepted art direction or engine decision; nothing is recorded in docs/DECISIONS.md.

## Open questions for the user

- Which 3–5 images across both batches are closest? Are the two renderings (0392, 0393) there for light only, or also for architecture?
- Are 0389–0391 your own photos?
- Is "the sun may blind, nothing else may" the right rule?
