# Experiment 07 — Gouache look

Status: Experiment. Throwaway; not production code and not an engine choice.

Question: does a painted, hand-made surface on top of the flat scene from experiment 06 feel better than either the clean flat look or the pixel looks?

## How it is built

The scene, lighting and presets are those of experiment 06 (toon ramp, blue shadows, painted sky, lamp point lights).

**Iteration 2 (user: "can't we do it per surface? It looks like someone laid a picture over everything"):** the brushwork moved from a screen filter onto the surfaces.

- **Surface brushwork:** every scene material (onBeforeCompile on the toon and water materials) paints dabs from world position, projected triplanar along the surface normal, so the dabs stay on walls, roofs, roads, grass and trees when you move.
  - Fine dabs (0.45 m) fade out at 25–60 m.
  - Coarse dabs (2.6 m) carry the painting out to 250–600 m.
  - A third layer shifts each dab slightly warmer or cooler.
  - Granulation also sits on the surface.
  - The stroke direction varies slowly across the world, not across the screen.
- **Sky:** brushwork fixed to the sky dome.
- **Screen-space passes**, only what depends on the image content:
  - a small Kuwahara pass at half resolution (5×5, axis aligned), which softens dab edges and turns small details into paint;
  - pigment pooling at shape edges.

  The screen-fixed stroke texture, paper, wobble and flow field from iteration 1 are gone.

## Controls

As experiment 06, plus B for the brush (surface dabs and Kuwahara pass), K for pigment pooling at edges.

## What to judge

1. Does it read as painted in motion now that the strokes stay on the surfaces?
2. Are walls and grass painterly enough, or only the road and sky?
3. Are details such as windows and lamps still readable?

## Known limits

- **Dab shape:** dabs are rectangles softened by noise and the Kuwahara pass, not real brush shapes, so close up they can look like tiles.
- **Wall seams:** the triplanar blend can show seams where wall directions change.
- **Thin geometry:** wires and weeds get no meaningful strokes.
- **Verification:** still screenshots in headless Chromium with software WebGL only. Motion and real-GPU frame rate are unchecked.

Data © OpenStreetMap contributors, ODbL.
