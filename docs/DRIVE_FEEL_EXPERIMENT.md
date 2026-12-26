# Drive feel experiment (#203)

Status: Experiment, opt-in. Builds on the car actually present on main
(D-035, D-037), not the earlier proposal for a new vehicle system. No new
vehicle body, road, place, input mapping, save format, or physics engine.
Driving still serves walking and photography.

## Try it

From the repository root, use identical place, weather and route for A/B:

    godot --path game
    godot --path game -- --drive-feel=weighted

The second command uses the optional candidate for the existing player car.
The original remains the default. NPC traffic, the driver's cabin, shared
road-height/collision/suspension/audio path and gear approximation are not
replaced. The steering wheel indicates the candidate's available curvature.
The cabin/camera still follows the existing suspension: comfort is not yet
verified, and no new camera motion is added.

## Candidate

- A small kinematic longitudinal model, integrated at substeps no longer
  than 1/120 s inside the existing main-loop update. Position and collision
  still use the existing rear-axle step at the outer frame interval. No
  claim of completely fixed-step vehicle physics or tire slip simulation.
- Smooth throttle onset (12 m/s³), brake transition (24 m/s³) and coast
  transition (18 m/s³); these are initial tuning values. Stop before
  reversing, hold still with no throttle, reset response on parking or
  collision. Use grade as in the existing model, with no unintended rollback
  from rest under a held pedal.
- Road, mapped unpaved carriageway (existing `WorldView.on_gravel`) and
  off-road (existing coarse `ground_kind`) blend lateral, braking and
  rolling resistance limits. Road is a proxy, not a proof of dry asphalt;
  there is no verified wet/snow/ice, individual contact-patch, or road-width
  grip model. Keep the existing forward/reverse/field speed targets.
- Steering curvature is speed limited, and shares a heuristic acceleration
  ellipse with longitudinal demand. Heavy steering under braking reserves
  some lateral capacity at the cost of braking force; it does not abruptly
  force the car straight. No oversteer/drift or traction-control system.

## Isolated numerical comparison (Godot 4.8 headless)

    godot --headless --path game --script tests/test_drive_feel.gd

The test also runs in `tests/run_all.sh`. Flat surface, full pedal, no other
vehicles, no terrain/collision/traffic. The old comparator copies the current
Car.drive speed formula for this controlled case; it is not a replay of a
complete car or a real-world braking distance measurement.

| Scenario | Current | Weighted |
|---|---:|---:|
| 0–80 km/h | 10.87 s | 11.00 s |
| Peak launch acceleration change (jerk), 60 Hz | 204 m/s³ | 12.0 m/s³ |
| Brake from 80 km/h, road / asphalt proxy | 35.27 m | 43.82 m |
| Brake from 80 km/h, gravel proxy | same as road | 58.05 m |
| Brake from 80 km/h, grass profile | not compared | 78.55 m |

Braking starts with zero stored acceleration in the candidate; no reaction
time. Candidate 30/60/120 Hz runs all reached 80 in 11.00 s, approximately
142.84 m in the isolated integration. No promise of identical real route
position or camera at different frame rates. Tests also cover stationary
hold, reverse, coast, braking response, low-speed lock, lateral acceleration,
surface transition, steering under brake and recovery to field speed.

Actual `Car.drive` smoke checked in a temporary stub world with the candidate
flag on and off: movement, stop at a blocking boundary, no penetration at
the final pose, and reset/park. The full current repository/assets were not
available locally; no real-world scene, full tests, Godot 4.5, camera feel,
GPU cost or driving playtest was verified.

## Next gate

On the same route in Moheda, then the existing road to Vrigstad, compare
parking starts, 30–80 km/h cruising, medium bends, hard braking while turning,
reverse in tight space, gravel transitions and actual suspension along the
road. Log speed and yaw at matched inputs and inspect wheel contact, collisions,
camera motion, and stream seams. Try shorter road braking / less grip loss
if the candidate feels too cautious. Only make it the default after a
playtest and owner approval. Investigate cabin stabilization separately; do
not compensate for the same body motion twice.
