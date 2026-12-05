# Art-direction synthesis 01

Status: Candidate. It reads patterns from [REFERENCES.md](REFERENCES.md) batch 01 and the user's keyword "Edward Hopper". It does not change ART_DIRECTION.md until the user accepts it.

## Strongest recurring signals

1. **Light is the subject.**
   - Almost every image is golden hour, blue hour or night with a few point lights: street lamps, lit windows, headlights.
   - One light source often carries the whole image (0369, 0379, 0384).
   - This is Hopper's core: hard, directional light falling on ordinary surfaces.
2. **Ordinary infrastructure is the beauty.** Power lines and poles, street lamps, signs, road markings, parked cars and fences appear in about two thirds of the images. These are exactly what OSM lacks (see experiments/01-osm-audit), so the generator has to supply them.
3. **Emptiness and solitude.** No crowds. At most one small figure. Quiet, slightly melancholic, "liminal". This fits a walking game and Hopper.
4. **Reduction instead of detail.** Pixel art, posterised colour, flat planes. Detail is *suggested* by colour and light, not modelled. This is the north star ("there isn't actually that much here…") made visible.
5. **Limited palette with warm/cool contrast.** Orange sun against blue shadow, yellow lamps against blue night. Saturation is mostly restrained.
6. **Big skies.** Painted cumulus and sunset clouds are a major element in about a third of the images. The sky is an art-directed feature, not a backdrop.
7. **Weather and season change the mood.** Snow (5 images), autumn leaves and wet asphalt (0387), summer fields (0382, 0385).
8. **Vernacular.** Wooden houses (0366, 0383, 0388), panel blocks, small-town streets. Several look Eastern European or Nordic rather than generic.

## Two visual families, which need a decision

| | Pixel / dither texture (P, P3) | Flat shapes + hard light (F) |
|---|---|---|
| Examples | 0369, 0374, 0375, 0377, 0383, 0387 | 0366, 0371, 0372, 0376 |
| Character | Texture, grain, nostalgic, painterly | Clean, graphic, Hopper-like |
| Shared | Simplified forms, strong light, limited palette | |

They can be combined, for example flat-shaded geometry with hard Hopper light, rendered at low resolution with palette quantisation. The P3 images matter most here, because they show that **3D scenes can carry this look** (0369, 0373, 0374, 0375, 0377).

## Tensions with the current ART_DIRECTION.md

- **Stylisation.** The current text says "perceptual realism". The references point toward stronger stylisation than that wording suggests.
- **Bloom.** "Avoid excessive bloom" is in the anti-goals, yet lamp halos are a recurring wanted element (0368, 0370). Stylised halos are probably wanted; generic bloom is not.
- **Cinematic look.** "Avoid making every scene look like a cinematic screenshot" sits against a batch that is almost all magic hour. Hopper's answer is calm composition rather than drama, but it is still worth deciding.
- **Provenance.** Two images are marked "AI modified" (0370, 0380). They are fine as mood references, but the anti-goal "AI-slop visual randomness" still applies to the result.

## Gaps in the evidence

- **Light conditions:** ordinary midday light and overcast. Most play time will look like that.
- **Rain:** only 0387 shows wet surfaces.
- **Close range:** what things look like at 1–5 m. Most images are mid or long shots.
- **Swedish specifics:** only 0366 and 0383 come close. Own photos from Moheda would fill this.

## Implications for rendering (hypothesis)

If the pixel/low-res direction holds, it is **cheaper** than the dense close-range realism the architecture currently assumes:

- Render at a low internal resolution and upscale with point filtering.
- Quantise the palette and use ordered dither, plus simple painterly textures.
- Vegetation density, texture resolution and Lumen/Nanite-style features matter much less. Light, sky, fog and colour grading matter much more.
- This weakens the case for a heavyweight engine.

**Main risk:** pixel crawl and shimmer in a moving first-person camera. Still images hide it. It needs an early, cheap experiment: one street, low-res plus dither, walked through in motion. The photographic camera's depth of field in a pixelated world also needs testing; 0386 suggests it can work.

## User answers (2026-12-05)

1. **Visual family:** the combination, "if it works". Hopper decides what is lit and how the image is composed; low-res/dither rendering decides how it is drawn. Status: Candidate, pending the motion experiment above.
2. **Interiors:** entering houses would be nice; at minimum, players should be able to see into houses and photograph through windows.
   - Recommendation: fake interiors behind every window as the baseline. Interior mapping (a parallax "room behind the glass" shader) works on procedural buildings with no modelled rooms.
   - A few hand-built enterable buildings later, if it proves worth it. Generating enterable interiors procedurally is a large cost and is deferred.

## Open questions

- Which 3–5 images are closest to the game? Are any in the batch wrong?
