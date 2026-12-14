#!/bin/bash
# The start screen's film (#47): one slow turn on the spot, rendered by the game itself (Movie Maker, Mobile renderer) and
# encoded as Ogg Theora, the only video Godot plays without a plugin. Its last second is faded into its first so the loop has no seam.
#   tools/start_video.sh <godot> [game args, e.g. --area=salka --hour=21]
# The window is 1600x900 but the game draws 480 rows, so the film is scaled back to those pixels (nearest).
# Grain is left out: main.gd draws the film through the same grain material as the game, so it moves at screen resolution.
# With no display it runs under Xvfb, on /opt/lavapipe's Vulkan driver when there is one (slow: minutes, not seconds).
set -eu
GODOT=${1:?usage: start_video.sh <godot> [game args]}
shift
PROJ=$(cd "$(dirname "$0")/.." && pwd)
FPS=24
SECS=${SECS:-40}  # one full turn (9°/s)
FADE=1            # seconds of the end faded into the start
N=$(( (SECS + FADE) * FPS ))
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
RUN=("$GODOT" --path "$PROJ" --rendering-method mobile --fixed-fps $FPS --write-movie "$TMP/f.png")
if [ -z "${DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}"); fi
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
"$GODOT" --headless --path "$PROJ" --import >/dev/null 2>&1 || true
"${RUN[@]}" -- --area=moheda --nohud --grain=0 --spin=$(echo "360 / $SECS" | bc -l) --shot="$TMP/end.png" --frames=$N "$@" >/dev/null 2>&1
[ "$(ls "$TMP"/f*.png | wc -l)" -ge $N ] || { echo "only $(ls "$TMP"/f*.png | wc -l) of $N frames rendered"; exit 1; }
L=$N  # Movie Maker writes one frame more as the game quits: frame L must be exactly one turn after frame F
# [0,F) is the fade's target; the film is [F,L) with its last F frames faded into [0,F)
F=$(( FADE * FPS ))
ffmpeg -loglevel error -y -framerate $FPS -i "$TMP/f%08d.png" -filter_complex \
	"[0]scale=854:480:flags=neighbor,split[a][b];[a]trim=start_frame=$F:end_frame=$L,setpts=PTS-STARTPTS[body];[b]trim=end_frame=$F,setpts=PTS-STARTPTS[head];[body][head]xfade=transition=fade:duration=$FADE:offset=$(echo "($L - 2 * $F) / $FPS" | bc -l)" \
	-c:v libtheora -q:v 4 -an "$PROJ/assets/start.ogv"
ls -l "$PROJ/assets/start.ogv"
