#!/usr/bin/env bash
# Import the project once (including its class_name cache), then run every non-rendering GDScript self-check.
# Usage from the repository root: bash game/tests/run_all.sh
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
  test_pick.gd
  test_local_choice.gd
  test_street_wear.gd
  test_music.gd
  test_palette.gd
  test_people.gd
  test_pedestrians.gd
  test_photo_camera.gd
  test_photos.gd
  test_place_picker.gd
  test_main_input.gd
  test_routes.gd
  test_release.gd
  test_tiles.gd
  test_grids.gd
  test_map.gd
  test_traffic.gd
  test_buses.gd
  test_town.gd
  test_train.gd
  test_ducks.gd
  test_walker.gd
  test_weather.gd
)

echo
echo "===== test_review_views.py ====="
python3 "$TEST_DIR/test_review_views.py"

for test in "${tests[@]}"; do
  echo
  echo "===== $test ====="
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script "res://tests/$test"
done

echo
echo "All headless tests passed."
