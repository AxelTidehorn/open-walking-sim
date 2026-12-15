#!/bin/bash
# Review sheet of a place: renders the standard viewpoints of tools/review_views.py (Mobile renderer; lavapipe in the container) into <outdir>.
#   tests/review.sh <godot> <area> <outdir> [more game args, e.g. --season=4]
# Built from the data in data/<area>.json with no hand edits: what it shows is what the generator makes of the map (D-008).
# <outdir>/views.jsonl says per view where the camera stands, why the old pick was replaced, or that no camera sees the target (#65).
set -u
GODOT=${1:?usage: review.sh <godot> <area> <outdir> [game args]}; AREA=${2:?area}; OUT=${3:?outdir}; shift 3
PROJ=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
RUN=("$GODOT" --fixed-fps 60 --path "$PROJ" --rendering-method mobile)
if [ -z "${DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}"); fi
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
"$GODOT" --headless --path "$PROJ" --import >/dev/null 2>&1
{ echo "spawn"; (cd "$PROJ" && python3 tools/review_views.py "$AREA" --audit "$OUT/views.jsonl" | while read -r n x z h; do echo "$n --at=$x,$z,$h"; done); } | while read -r name at; do
	"${RUN[@]}" -- --area=$AREA --shot="$OUT/$name.png" --grain=0 --nohud --hour=13 --cover=0.3 --frames=8 $at "$@" </dev/null >/dev/null 2>&1
	[ -f "$OUT/$name.png" ] && echo "$name ok" || echo "$name FAILED"
done
