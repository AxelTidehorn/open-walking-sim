// Falling snow and rain: one MultiMesh of small quads that live in a box round the camera and wrap when it moves.
// They are opaque, so they get depth (houses hide them), parallax and a size by distance, and the post pass hazes, palettises and dithers them with the scene.
// Snow: camera-facing flakes, wobbling. Rain: a streak along each drop's path, as long as it falls in ~1/20 s (the eye's and a slow
// shutter's smear), so drizzle is specks and a cloudburst long lines; never under a pixel wide, or it broke into dashes.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_sky_hor;
global uniform float g_pxk;  // metres per pixel per metre of distance (main.gd)
uniform float fall;
uniform float clear;  // metres round the eyes with none, in a car
uniform float rain;  // 1: rain
uniform float drop = .5;  // the kind's drop size (atmosphere.gd RAINS): 0 drizzle .. 1 cloudburst; for snow the flakes' size
global uniform vec2 g_wind;  // m/s (atmosphere.gd), slanting the drops
global uniform vec4 g_drift;  // metres the wind has carried things over x, z; the crowns' swing; the gust now (atmosphere.gd blow)
const vec3 BOX = vec3(32., 10., 32.);

// integer hash (PCG): sin() of big numbers is only as exact as the GPU's fast sin, which on some GPUs clumps the drops so one part of the screen is empty
float h1(float n) { uint x = uint(n * 16.) * 747796405u + 2891336453u; x = ((x >> ((x >> 28u) + 4u)) ^ x) * 277803737u; return float((x >> 22u) ^ x) / 4294967295.; }
varying float shade;
varying float low;  // a flake seen against the ground (below the eyes), not the sky

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 h = vec3(h1(id), h1(id + 11.1), h1(id + 23.7));
	float k = h1(id + 5.3);  // this drop's own size
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float v = mix(.9 + h.x * .7, mix(2., 8.5, drop) * (.75 + .5 * k), rain);  // fall speed: drizzle drifts at ~2 m/s, big drops ~9
	float share = mix(mix(.1, .3, drop), mix(.12, .5, drop), rain);  // rain and snow go with the wind at the ground (a fraction of the clouds')
	vec2 side = g_wind * share;
	vec3 base = h * BOX;
	base.y -= TIME * v;
	base.xz += g_drift.xy * share;
	base.x += sin(TIME * .7 + id) * .35 * (1. - rain);  // flakes wobble
	base.z += cos(TIME * .5 + id * 1.3) * .35 * (1. - rain);
	vec3 rel = mod(base - cam, BOX) - BOX * .5;
	rel.y += 3.;  // the box reaches 2 m under the eyes and 8 above (it was 9 and 9: seven metres of it under the ground, so the lower half of the picture was nearly empty of flakes)
	float d = length(rel);
	float dense = clamp(fall * mix(1.6 * mix(.6, 1.3, drop), mix(.3, 1., drop * drop), rain), 0., 1.);  // drizzle: few faint streaks in its haze; a cloudburst: the most and longest
	float on = step(h1(id + 41.7), dense) * step(max(.7, clear), d);  // its own number: h.z is where the drop is, and thinning by it left the rain in one slab of the world
	vec3 c = cam + rel;
	if (rain > .5) {
		vec3 dir = normalize(vec3(side.x, -v, side.y));
		vec3 across = normalize(cross(dir, c - cam));
		float len = max(v * .05, .18) * (1. + d * .01);
		float w = max(d * g_pxk * 1.05, mix(.002, .004, drop));  // at least a pixel
		c += (dir * VERTEX.y * len + across * VERTEX.x * w) * on;
		shade = .8 + .4 * k;
	} else {
		vec4 vc0 = VIEW_MATRIX * vec4(c, 1.);
		float sz = max(.012, d * .0035) * mix(.7, 1.5, drop);
		vc0.xy += VERTEX.xy * sz * on;
		c = (INV_VIEW_MATRIX * vc0).xyz;
		shade = 1.;
	}
	low = step(rel.y, -.2);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c, 1.);  // off: a quad of no size
}

void fragment() {
	// rain: a little lighter than the haze it falls through, the big drops a little brighter; drizzle all but melts into it
	vec3 rc = g_sky_hor * mix(.8, .74, drop) + vec3(mix(.01, .055, drop)) * shade;
	vec3 sc = mix(g_sky_hor * .8 + vec3(.2), g_sky_hor * .62 + vec3(.04, .06, .1), low);  // white on the sky, a shaded blue-grey against the snow on the ground, where white vanishes
	ALBEDO = clamp(mix(sc, rc, rain), 0., 1.);
}
