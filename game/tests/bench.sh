#!/bin/bash
# Frame cost: looks round in 8 headings at each place's spawn (main.gd --bench) in the Mobile renderer and prints what each frame draws.
#   tests/bench.sh <godot> [more game args, e.g. --at=x,z,0]
# Objects, draw calls and primitives (view + sun shadow) are the same on every machine and every run: they are the numbers to
# watch as the world grows, and BUDGET below fails the run when one grows past it. The milliseconds are only comparable on the
# same machine; in the container, lavapipe draws on the CPU, so gpu_ms is hundreds of times an iPad's.
# With no display it runs under Xvfb, on /opt/lavapipe's Vulkan driver when there is one.
set -u
GODOT=${1:?usage: bench.sh <godot> [game args]}
shift
PROJ=$(cd "$(dirname "$0")/.." && pwd)
RUN=("$GODOT" --fixed-fps 60 --path "$PROJ" --rendering-method mobile)
if [ -z "${DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}"); fi
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
"$GODOT" --headless --path "$PROJ" --import >/dev/null 2>&1

# Budget per place: max draw calls and max primitives in one frame, view and shadow together. Not what the iPad can take (unknown,
# docs/DECISIONS.md D-003), but an alarm: about 25 % over what the 2026-12-12 build draws (lowered after each saving), so a change that makes the world much
# heavier is seen and decided on, not found later on the iPad. Raise a budget on purpose, in the same commit as what needs it.
declare -A DRAWS=([moheda]=2450 [salka]=510)  # measured 1953, 409 (Moheda with coarse far trees; Sälka with its north tile, D-007: 298 alone)
declare -A PRIMS=([moheda]=2350000 [salka]=800000)  # measured 1 746 341, 635 240 (Sälka alone 346 182: the north tile's full ground in view
# adds ~0.3 M; distant tiles drawn coarse belongs with loading them while walking)

bad=0
for area in moheda salka; do
	out=$("${RUN[@]}" -- --bench --area=$area --hour=13 --cover=0.1 "$@" 2>&1 | grep '^BENCH')
	echo "$out"
	sum=$(echo "$out" | grep BENCH_SUMMARY)
	[ -n "$sum" ] || { echo "$area: no summary (the game failed to start)"; bad=1; continue; }
	d=$(echo "$sum" | sed -E 's/.*max_draws=([0-9]+).*/\1/')
	p=$(echo "$sum" | sed -E 's/.*max_primitives=([0-9]+).*/\1/')
	if [ "${DRAWS[$area]}" -gt 0 ] && [ "$d" -gt "${DRAWS[$area]}" ]; then echo "OVER BUDGET: $area draws $d > ${DRAWS[$area]}"; bad=1; fi
	if [ "${PRIMS[$area]}" -gt 0 ] && [ "$p" -gt "${PRIMS[$area]}" ]; then echo "OVER BUDGET: $area primitives $p > ${PRIMS[$area]}"; bad=1; fi
	echo
done
[ $bad -eq 0 ] && echo "within budget" || exit 1
