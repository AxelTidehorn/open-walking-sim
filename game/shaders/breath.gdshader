// Breath in the cold (see breath.gd): every few seconds a short cluster of puffs leaves just below and in front of the camera, widens, thins out
// and drifts away with the wind. A billboard with an ordered dither, as smoke.gdshader (the post pass is drawn before the transparent pass).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_sun;
uniform float cold = 0.;
uniform float effort = 0.;
uniform vec2 wind = vec2(0.);
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying float fade;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	float period = mix(5., 2.6, effort);
	float t = mod(TIME, period);
	float born = id * .045;  // a short cluster, each puff a little after the last
	float age = clamp((t - born) / 1.8, 0., 1.);
	float on = step(born, t) * step(t - born, 1.8) * cold;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 p = cam + fwd * (.5 + age * .8) - up * (.13 - age * .05) + right * (h1(id) - .5) * .12 * (1. + age * 2.);
	p += vec3(wind.x, .15, wind.y) * age * age * .5;
	float sz = (.09 + age * .33) * on * (.7 + .5 * h1(id + 3.));
	fade = (1. - age) * smoothstep(0., .1, age) * 1.2;
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vc.xy += VERTEX.xy * sz;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	float r = length(UV - .5) * 2.;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > fade * (1. - r * r)) discard;
	ALBEDO = mix(vec3(.82, .86, .93), clamp(g_amb * .9 + g_sun * .2, 0., 1.) * .8 + .12, .3);  // pale and cool whatever the light
}
