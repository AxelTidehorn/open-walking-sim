# Experiment 07 — Gouache look

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: does a painted, hand-made surface on top of the flat scene from experiment 06 feel better than either the clean flat look or the pixel looks?

## How it is built

The scene, lighting and presets are those of experiment 06 (toon ramp, blue shadows, painted sky, lamp point lights). On top of that come three passes:

1. **Scene** to a full-resolution target.
2. **Brush pass:** a Kuwahara filter at half resolution with a 7×7 kernel squashed into dabs that are longer than wide. A slow flow field rotates the kernel, so the dabs lean mostly horizontal, varying by about ±45°. Flat areas become patches of paint, and small details such as windows become dabs. B turns it off.
3. **Composite:**
   - stroke texture following the same flow field
   - pigment pooling, which darkens the edges of every shape
   - granulation
   - an uneven wash
   - warm paper
   - a slight hand wobble of the image

   K turns these off.

## Controls

As experiment 06, plus B for the brush. K turns paper and paint texture off.

## What to judge

1. Does it read as a painting in motion, or as a filter?
2. Do the paint textures "swim" when you turn? The stroke texture, paper and wobble are fixed to the screen (the shower-door effect). This is the known weak point of painterly filters, and the reason I recommended 06 first.
3. Are details such as windows and lamps still readable after the brush?

## Known limits

- **Screen space:** the brush strokes and paper sit in screen space, not on the surfaces, so they do not follow the world when you move. Fixing that means painting the textures onto the surfaces, which is bigger work.
- **Cost:** the Kuwahara pass reads 64 samples per half-resolution pixel. Check the frame rate on a real GPU.
- **Verification:** still screenshots in headless Chromium with software WebGL only.

Data © OpenStreetMap contributors, ODbL.
