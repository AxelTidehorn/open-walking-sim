# Development Lab — Experiment

Developer-only scene. It is not in the game menu, changes no save data and
does not change the default movement. Open
`res://experiments/development_lab.tscn` in the Godot editor and Run Current
Scene (F6), or from `game/`:

    godot --path . res://experiments/development_lab.tscn

Right-click captures the mouse; WASD moves, Shift runs, Escape releases the
mouse to use the controls. Red markers are 5 m apart and the poles give
near-field visual references. This is intentionally a red-first calibration
scene, not a finished piece of the world.

- **A: Current** restores the original Walker parameters.
- **B: Weight** is an unapproved slower, less abrupt candidate (not a change
  to gameplay defaults): 1.8/5.4 m/s walk/run, 6/9 m/s² accel/brake,
  0.65× existing sway. A/B reset the pose, velocity, distance and sway.
- Sliders tune the actual `Walker` instance, not a parallel movement model;
  the readout displays instantaneous speed, travelled distance and vertical
  sway. Reset pose leaves the tuning unchanged.

Compare start, stop, 180° direction changes, sideways walking and running on
the same straight track. Prefer grounded, responsive motion without increased
head oscillation. Save preferred values in a test note before making a game
change (#202). Camera input, terrain, collision, photo mode, sound and car
handling are not reproduced here. Verify candidates in the actual game before
adoption. Driving (#203), sound and lighting may have their own small test
scenes later; no general test-scene framework yet.

Checks from `game/`:

    godot --headless --path . --script tests/test_walker.gd
    godot --headless --path . --script tests/test_walker_tuning.gd
    godot --headless --path . res://experiments/development_lab.tscn --quit-after 5

All three ran without errors in Godot 4.8 headless on 2026-12-26. Interactive
Mobile rendering, the red-first visual check and perceived movement weight
remain unverified. The project's 4.5 baseline has not been tested here.

## Urban slice — Experiment

For the isolated synthetic street-front comparison, open
`res://experiments/urban_slice.tscn` or run:

    godot --path . res://experiments/urban_slice.tscn

Same production-generated fixture, two variants, matched camera views.
Run the headless comparison with `godot --headless --path . --script
experiments/urban_compare.gd`. For a real compact sample, data preparation,
scope, results and limitations, see
[Urban prototype 02](../../docs/URBAN_PROTOTYPE_02.md).
