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
With only the weighted driving flag, the camera follows the existing
suspension. The independent steady-gaze experiment below changes only the
driver view. Comfort remains unverified.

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
playtest and owner approval. Compare camera stabilization separately before combining it with weighted
driving; do not compensate for the same body motion twice.


## Follow-up — steady gaze, not a floating eye (Experiment)

Four independent combinations, same location and input:

    godot --path game
    godot --path game -- --drive-feel=weighted
    godot --path game -- --drive-view=steady
    godot --path game -- --drive-feel=weighted --drive-view=steady

The existing body model, seat and eye position stay attached to the sprung
chassis. Only the camera's angular pose is softened relative to that body:
remove instantaneous car heading, filter the road orientation in local axes
(0.18 s time constant), blend in 24% of the current sprung-body rotation,
and limit the correction against that body to 5 degrees. These are candidate
comfort values, not measured vestibular limits. The steady gaze follows
sustained hills/banking, not an absolute locked horizon. Never filter heading,
mouse/touch look or the photo camera's handheld drift. No new camera shake,
translation smoothing, altered FOV or suspension on top of the existing
springs. The camera may still move vertically over road bumps; the cabin and
mirrors retain their original movement. Enter/park clears the filter, and
the first pose is the exact original view. The pause path stops gaze filtering
and live report accumulation; existing instrument/mirror behavior is not
changed. The photo record format and revisit behavior are also unchanged.

### Synthetic measurement (Godot 4.8 headless)

    godot --headless --path game --script tests/test_driver_view.gd

Six seconds after a two-second warmup, a synthetic 2.4-degree pitch and
1.7-degree roll sinusoid (deliberately above some normal suspension travel).
No actual road data, camera rendering, vestibular evaluation or player test.

| Orientation workload | Original RMS angle | Steady RMS angle | Original RMS angular rate | Steady RMS angular rate |
|---|---:|---:|---:|---:|
| Sprung body only, 3 Hz | 2.080° | 0.499° | 39.04 °/s | 9.37 °/s |
| Road and body, 3 Hz | 2.080° | 0.801° | 39.04 °/s | 15.04 °/s |
| Road and body, 0.25 Hz | 2.080° | 2.007° | 3.27 °/s | 3.15 °/s |

Thus the isolated high-frequency body tilt amplitude falls about 76%, fast
road tilt about 61%, while about 96.5% of slow tilt amplitude remains.
Eye translation is numerically identical. At 30/60/120 Hz the measured
body-only RMS angles agree to 0.001°. Tests also verify the maximum correction
on sudden steep grade changes, steady slopes/banking, heading wrap, immediate
free-look/drift, pause and reset. The original driving-feel checks still pass.
The actual Car.sit integration was exercised in a temporary stub world with
all four flag combinations. The full-world test_car.gd gained an integration
assertion for CI, but that full scene has not been run locally.

### Real-route measurement

    godot --path game -- --drive-view=steady --drive-view-report

Optionally add the weighted driving flag. Every five *active simulation*
seconds, locally print `DRIVER_VIEW_LIVE` JSON with time-weighted RMS angular
rate of the original body tilt and the candidate view tilt, and the peak
correction. Both use the same actual pose, remove car heading, and exclude
player look and photo drift. No location, player input, network transmission,
or automatic logging in normal play. An incomplete interval is discarded
on parking/exit. This is diagnostic, not FPS, a real-world comfort measure
or a substitute for actually driving.

Keep the test on the existing Moheda–Vrigstad road. Compare four independent
configurations on the same road, including crest, washboard/gravel, bend,
brake, reverse, stationary camera and pause/resume; look to the sides at the
windows and mirrors. If the scene seems to slide around the dashboard, dial
back the correction first. Actual cockpit visibility, Mobile rendering,
performance, visual comfort, full-world tests and Godot 4.5 remain open.

## Follow-up — five-speed automatic and engine response (Experiment)

Compare the existing weighted model, the new automatic (which enables the
weighted model), and the combined comfort configuration:

    godot --path game -- --drive-feel=weighted
    godot --path game -- --drive-powertrain=auto
    godot --path game -- --drive-powertrain=auto --drive-view=steady
    godot --path game -- --drive-powertrain=auto --drive-powertrain-report

No new binding, vehicle or save format. The original model and weighted-only
candidate remain available exactly as before. The automatic introduces a
gear state (-1 reverse, 1..5 forward), sequential shifts with a 0.32 s soft
torque dip, 0.85 s dwell, different up/down thresholds, and sustained-demand
kickdown. Opposite input brakes before the car can engage the other direction.
Stop, pause, parking and the existing collisions/surface/steering system still
apply. No automatic creep, manual gear selector, cruise control, traction
simulation, or fuel bookkeeping.

Ratios in m/s per 1000 rpm: 2.4, 4.0, 5.8, 7.8, 10.4. At 80 km/h this gives
about 2137 rpm in fifth and 2849 rpm in fourth. Deliberately generic
comfortable-estate values, not the specifications of the owner's car model.
RPM tracks the coupled wheel speed with a little launch-slip proxy and a
bounded spin-up/down rate. Each gear supplies a different acceleration
ceiling; pedal, torque envelope, rolling/drag proxy and road grade drive
the existing weighted integrator. Engine braking is stronger at higher
coupled RPM in lower gears and decouples near rest. Downhill coasting can
accelerate if the slope overcomes the drag; an already stationary car holds.
This is kinematic tuning, not measured engine torque or fluid-coupling physics.

The original cabin tachometer and the existing traffic RPM-to-pitch mapping
now use this RPM on the experimental player car. For the same RPM/speed we
blend the local engine gain proxy with pedal and shifting load. No new audio
sample or alternate NPC sound. Existing game credit for `car.ogg`: GGBotNet,
Car Sound Effects Pack, CC0, low-passed and mixed with synthesized road noise.
Because it is a combined loop, adjusting gain also affects its road-noise
component; a separate tyre/load recording mix is a future listening test.
No audio playback/listening verification in the isolated environment.

### Numerical verification (Godot 4.8 headless)

    godot --headless --path game --script tests/test_powertrain.gd

| Test on synthetic flat road | Result |
|---|---:|
| Full pedal, 0–80 km/h | 10.53 s (weighted without engine: 11.00 s) |
| Full pedal shift sequence to 80 | 1 → 2 → 3 |
| First upshift at full / 45% pedal | about 4585 / 2813 rpm |
| Minimum coupling during shift | 0.18 (normalized torque factor, not contact grip) |
| Settled fifth at bench-held 80 | 2137 rpm |
| Sustained full pedal at 80 | one kickdown to 4th, 2849 rpm |
| 30 s at balanced partial pedal (~57%) | 80.0 km/h, fifth |
| 15 s with short binary keyboard taps, starting at 80 | 76.7 km/h, no shifts |
| Model overrun term at 80, 5th / 4th | 0.159 / 0.362 m/s² (in addition to drag) |

The shift points above are the sampled RPM immediately before the midpoint
gear change, not the upshift command threshold. The 30/60/120 Hz isolated
0–80 times agree within 0.01 s and distance within 0.19 m. Tests also cover
brake-to-reverse, hill hold, downhill/uphill coast, field speed recovery,
RPM/gear bounds, no hunting on moderate demand, gain changes, pause, and
reset. Keyboard-tap duty cycle is a diagnostic input, not a recommended
control technique or a real speed hold.

The existing driving and gaze self-checks pass unchanged. The actual
Car.drive integration passed start/collision/park and RPM/gear/gain/state
checks in a temporary stub world with auto on and off; the combined steady
view smoke also passed. Add an actual car and traffic-mix assertion to the
existing full-scene test_car.gd for CI. Full world/assets, full suite, Godot
4.5, real PC performance, audible shift quality and camera comfort are
not verified locally.

Optional `--drive-powertrain-report` emits local gear-shift events and one
state line per active simulation second (speed, rpm, gear, load and shift).
No traffic telemetry, location data or network upload. Compare starts in
town, 60–80 km/h gentle cruising, throttle lift, kickdown, slopes and
parking on the actual Moheda–Vrigstad road. Retune after listening and
driving, particularly the sound on lift/shift and the analog-vs-keyboard
pedal behavior. Do not make any candidate default before owner playtest.

## Follow-up — opt-in independent driving sound

    godot --path game -- --drive-audio=layered
    godot --path game -- --drive-powertrain=auto --drive-view=steady --drive-audio=layered --drive-audio-report

This is an experimental replacement of the player-car combined loop, not
source separation of that loop. The original loop remains the default and
NPCs retain their original sounds. Four original procedural mechanical SFX
loops (engine, asphalt, gravel, wind) use four positional players. Motor
pitch follows RPM and gain follows drivetrain load (pedal proxy without
auto); road texture and wind depend on vehicle speed independently of RPM.
Road/grass/gravel selection uses existing surface queries; grass is a quieter
coarse-texture proxy. Gain blends over 0.18 s. Parking stops every layer,
pause holds the mix in silence, and place unloading frees the players.
Existing muffle attenuation is preserved. Outside ambience such as birds,
river, insect and wind is reduced in the cabin (fully blended gain 0.28);
rain remains more audible (gain 0.65). No changes to NPC/external traffic
audio, thunder, fireworks, UI or shutter; no wet-road/slip model, glass
filter, recorded engine audio, startup, suspension impacts or cruise control.

Each mono 16-bit loop is four seconds at 24 kHz. All four PCM arrays total
768,000 bytes; synthesized once on first use (cached on subsequent place
loads), no new shipped audio asset, no external audio or per-frame synthesis.
First setup was about 0.40 s in the isolated headless test, not yet profiled
on the target machine. The placeholder textures are deliberately generic,
not a measured motor recording. Optional local report logs RPM, speed, surface,
gains and pitches once per active simulation second; nothing is uploaded.

    godot --headless --path game --script tests/test_drive_audio.gd
    godot --headless --path game --script experiments/render_drive_audio.gd -- --out=/absolute/path/preview.wav

The new isolated numerical test passed (Godot 4.8 headless), including
determinism, PCM sizes, peak/DC, loop seams relative to internal sample changes,
RPM/surface/speed/load separation, cabin gain, cache reuse, crossfade,
pause/resume, park and node teardown. The measured loop RMS values are 0.318,
0.179, 0.145, 0.192; all peak amplitudes 0.70. Prior isolated driving, view and
powertrain tests pass; actual Car.drive plus layered player smoke passed with
auto both off and on in a temporary stub world. Added full-scene test_car
and test_audio assertions for existing CI, not executed here. The offline
30-second mono renderer uses the same loops, powertrain, target and smoothing,
a fixed +6 dB monitor gain (measured output peak 0.503; no clipping), and a
final fade. It does not simulate spatialization or cabin ambience. Starts
idle, accelerates to ~80 km/h, crosses onto gravel at 17.5 s, brakes after
22 s, then idles. This is a listening probe, not the finished game mix.
No auditory verification, actual playtest, full asset suite or Godot 4.5
verification here. Replace/retune the synthesized textures after listening;
the separated mix can also accept original recorded or synthesized stems
later, without modifying vehicle physics.
