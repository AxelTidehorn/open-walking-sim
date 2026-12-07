#!/bin/bash
# Screenshot regression for refactors: renders 12 views and, given a baseline directory, requires them to match it byte for byte.
#   tests/regression.sh <godot> <outdir> [<baseline-dir>]
# Make a baseline from the code before the change, then run again after it:
#   tests/regression.sh godot /tmp/before && ... edit ... && tests/regression.sh godot /tmp/after /tmp/before
# --fixed-fps makes TIME in the shaders deterministic, so two runs of the same code give identical PNGs. Rendering goes through
# OpenGL (Xvfb on a machine with no display), so the sky is not drawn: it checks sun, light, palettes, the viewfinder, menus and
# photos, not the Mobile renderer. 1-10 are views, 11-12 are real exposures (a fast shutter, and about 1/8 s with 8 frames averaged).
set -u
GODOT=${1:?usage: regression.sh <godot> <outdir> [<baseline-dir>]}
OUT=${2:?usage: regression.sh <godot> <outdir> [<baseline-dir>]}
BASE=${3:-}
PROJ=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"
RUN=("$GODOT" --fixed-fps 60 --path "$PROJ" --rendering-driver opengl3)
if [ -z "${DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}"); fi
"$GODOT" --headless --path "$PROJ" --import >/dev/null 2>&1  # the class_name cache must know the scripts

i=0
while IFS= read -r args; do
	i=$((i + 1))
	"${RUN[@]}" -- --shot="$OUT/$i.png" --grain=0 $args >/dev/null 2>&1
	[ -f "$OUT/$i.png" ] || { echo "$i: no picture (the game failed to start): $args"; exit 2; }
done <<'LIST'
--tod=0 --frames=6
--tod=1 --season=5 --frames=6
--tod=3 --frames=6
--tod=4 --season=2 --frames=6
--hour=7 --cover=0.1 --season=4 --frames=6
--hour=18.5 --cover=0.7 --season=1 --turn=90 --frames=6
--tod=3 --photo --lens=3 --ap=2 --frames=6
--tod=0 --photo --lens=4 --iso=3 --afp=2 --frames=6
--tod=2 --photo --lens=0 --mf=12 --season=6 --frames=6
--tod=3 --menu=pause --frames=6
--tod=0 --photo --shoot --frames=8
--tod=3 --photo --shoot --ap=0 --frames=8
LIST
echo "rendered $i pictures into $OUT"

[ -n "$BASE" ] || exit 0
bad=0
for n in $(seq 1 $i); do
	if cmp -s "$OUT/$n.png" "$BASE/$n.png"; then echo "$n ok"; else echo "$n DIFFERS"; bad=$((bad + 1)); fi
done
if [ $bad -eq 0 ]; then echo "PASS: identical to $BASE"; else echo "FAIL: $bad of $i differ from $BASE"; exit 1; fi
