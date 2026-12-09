// Midge and mosquito swarms (see swarm.gd): at most one swarm in each 6 m world cell of the 5 x 5 round the camera, each a cloud
// of specks darting about its spot and bobbing up and down; the first few specks hang round the walker's head instead.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_sky_hor;
global uniform vec3 g_sun_dir;
global uniform vec3 g_sun;
varying float glow;
uniform float amount;
const float CELL = 6.;
const float SWARMS = 25.;  // the 5 x 5 cells

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float s = mod(id, SWARMS);  // which swarm
	vec2 cell = floor(cam.xz / CELL) + vec2(mod(s, 5.), floor(s / 5.)) - 2.;
	float ck = cell.x * 7.13 + cell.y * 113.71;
	vec3 hs = vec3(h1(ck + 3.1), h1(ck + 17.3), h1(ck + 41.9));  // the cell's own: whether it has a swarm, where in it, how high
	vec3 hi = vec3(h1(id + .7), h1(id + 9.2), h1(id + 27.5));
	vec3 rel = vec3((cell.x + hs.z) * CELL - cam.x, 0., (cell.y + fract(hs.x * 7.7)) * CELL - cam.z);  // the spot, fixed in the world
	rel.y = -.6 + hs.y * 1.6 + sin(TIME * (.4 + hs.z * .5) + s) * .35;  // head height or so (the eye is ~1.6 m up), drifting up and down
	float r = .15 + hi.x * .35;
	vec3 dart = vec3(sin(TIME * (2.1 + hi.y * 3.) + id), sin(TIME * (3.3 + hi.z * 2.) + id * 1.7) * .6, cos(TIME * (2.7 + hi.x * 3.) + id * 2.3)) * r;
	bool head = id < 8.;
	rel = head ? vec3(0., -.05, 0.) + dart * 1.6 : rel + dart;  // a few whine round your head
	float d = length(rel);
	glow = pow(max(dot(rel / max(d, .01), g_sun_dir), 0.), 5.);  // against the sun the wings light up
	float on = head ? step(.55, amount) * step(.45, d) : step(hs.x, amount * .8) * step(hi.z, .3 + amount) * (1. - smoothstep(8., 11., length(rel.xz)));  // tiny: seen only near
	float sz = max(.003, d * .0035) * on;  // about a pixel at 480 rows, near or far
	vec4 vc = VIEW_MATRIX * vec4(cam + rel, 1.);
	vc.xy += VERTEX.xy * sz;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ALBEDO = mix(g_sky_hor * .45, min(g_sun * 1.4 + vec3(.25, .18, .08), vec3(1.)), glow * min(length(g_sun), 1.));  // greyish specks; backlit, glowing motes
}
