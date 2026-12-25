// Autumn leaves, two kinds in one shader. mode 0: leaves drifting down through a box round the camera, tumbling (the quad's width follows a spin);
// mode 1: leaves lying on the ground (placed from the CPU, see leaves.gd). Opaque like the snow, so houses hide them and the post pass palettises them.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_leaf_a;
global uniform vec3 g_leaf_b;
global uniform vec3 g_amb;
global uniform vec3 g_sun;
global uniform vec4 g_drift;  // metres the wind has carried things over x, z; the crowns' swing; the gust now (atmosphere.gd blow)
uniform float mode = 0.;
uniform float amount;
uniform float clear;  // metres round the eyes with none, in a car
const vec3 BOX = vec3(26., 14., 26.);

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

varying vec3 tint;

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 h = vec3(h1(id), h1(id + 11.1), h1(id + 23.7));
	tint = mix(g_leaf_a, g_leaf_b, h.x) * (.7 + .4 * h.y);
	tint = clamp(tint * clamp(g_amb * 1.1 + g_sun * .25, vec3(.05), vec3(1.2)), 0., 1.);
	if (mode < .5) {
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 base = h * BOX;
		float fall = .55 + h.x * .5;
		base.y -= TIME * fall;
		base.xz += g_drift.xy * .1;
		base.x += sin(TIME * (.8 + h.y) + id) * .9;  // a leaf slides sideways as it falls, from side to side
		base.z += cos(TIME * (.7 + h.z) + id * 1.3) * .9;
		vec3 rel = mod(base - cam, BOX) - BOX * .5;
		float d = length(rel);
		float spin = TIME * (1.5 + h.z * 2.) + id;
		float sz = .11 * step(h.z, clamp(amount, 0., 1.)) * step(max(.8, clear), d);
		vec4 vc = VIEW_MATRIX * vec4(cam + rel, 1.);
		float c = cos(spin * .6), s = sin(spin * .6);
		vec2 q = VERTEX.xy * vec2(.35 + .65 * abs(sin(spin)), 1.);  // it flips as it tumbles
		vc.xy += vec2(q.x * c - q.y * s, q.x * s + q.y * c) * sz;
		POSITION = PROJECTION_MATRIX * vc;
	} else {
		VERTEX *= step(h.z, clamp(amount, 0., 1.));  // fewer lie there early in the autumn
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.);
	}
}

void fragment() {
	ALBEDO = tint;
}
