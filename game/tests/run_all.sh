#!/usr/bin/env bash
# Import the project once (including its class_name cache), then run every non-rendering GDScript self-check.
# Usage from the repository root: bash game/tests/run_all.sh
# CI splits the run: SHARD=1 to 5 runs that shard's slow tests, SHARD=6 everything else (so a new test lands there).
# Screenshot comparisons stay in regression.sh because they need a display/renderer.

set -euo pipefail

TEST_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$TEST_DIR/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"

echo "Importing Somewhere with $GODOT_BIN..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

tests=(
  test_audio.gd
  test_birds.gd
  test_fjall.gd
  test_fjall_tiles.gd
  test_fjall_lod.gd
  test_tile_stream.gd
  test_generator.gd
  test_crops.gd
  test_road_lines.gd
  test_junctions.gd
  test_churches.gd
  test_landmarks.gd
  test_gardens.gd
  test_shore.gd
  test_foot.gd
  test_gutters.gd
  test_pick.gd
  test_region.gd
  test_fit.gd
  test_edits.gd
  test_edits_roads.gd
  test_place_check.gd
  test_shipped_edits.gd
  test_local_choice.gd
  test_street_wear.gd
  test_music.gd
  test_palette.gd
  test_people.gd
  test_pedestrians.gd
  test_photo_camera.gd
  test_photos.gd
  test_visor.gd
  test_journeys.gd
  test_place_picker.gd
  test_main_input.gd
  test_routes.gd
  test_release.gd
  test_tiles.gd
  test_grids.gd
  test_map.gd
  test_traffic.gd
  test_buses.gd
  test_parking.gd
  test_town.gd
  test_train.gd
  test_ducks.gd
  test_discoveries.gd
  test_trails.gd
  test_bingo.gd
  test_charms.gd
  test_trees.gd
  test_walker.gd
  test_weather.gd
  test_oddities.gd
  test_moose.gd
  test_yule.gd
  test_festivals.gd
  test_signs.gd
  test_roadside.gd
  test_dust.gd
  test_spray.gd
  test_car.gd
  test_drive_feel.gd
  test_powertrain.gd
  test_road.gd
  test_road_vrigstad.gd
  test_road_jonkoping.gd
  test_road_vaxjo.gd
  test_road_kalmar.gd
  test_road_varnamo.gd
  test_grade.gd
  test_sward.gd
  test_near_zero.gd
  test_ditches.gd
)

# Balanced on CI times of 2026-12-23, about 5 minutes each. A test that builds whole towns costs 30-45 s per town: keep those out of 6.
shard1="test_generator.gd test_town.gd test_journeys.gd test_road_vaxjo.gd"
shard2="test_routes.gd test_tile_stream.gd test_car.gd test_road.gd"
shard3="test_edits.gd test_edits_roads.gd test_release.gd test_traffic.gd test_grids.gd test_road_varnamo.gd"
shard4="test_junctions.gd test_gutters.gd test_yule.gd test_road_kalmar.gd test_moose.gd test_festivals.gd test_signs.gd test_road_jonkoping.gd"
shard5="test_road_lines.gd test_churches.gd test_parking.gd test_oddities.gd test_ditches.gd test_road_vrigstad.gd test_grade.gd"
shard="${SHARD:-}"
case "$shard" in
  "") ;;
  [1-5]) name="shard$shard"; read -ra tests <<< "${!name}" ;;
  6) rest=(); for test in "${tests[@]}"; do
       [[ " $shard1 $shard2 $shard3 $shard4 $shard5 " == *" $test "* ]] || rest+=("$test")
     done; tests=("${rest[@]}") ;;
  *) echo "Unknown SHARD: $shard" >&2; exit 1 ;;
esac

if [[ -z "$shard" || "$shard" == 6 ]]; then
  echo
  echo "===== test_review_views.py ====="
  python3 "$TEST_DIR/test_review_views.py"
fi

for test in "${tests[@]}"; do
  echo
  echo "===== $test ====="
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script "res://tests/$test"
done

echo
echo "All headless tests passed."
