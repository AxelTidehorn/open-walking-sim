// Chimney smoke (see smoke.gd): each puff is born at the chimney top (the instance's place), rises, drifts with the wind, widens and thins out.
// Drawn as a billboard with an ordered dither, not blended: the post pass is drawn from a copy taken before the transparent pass (as for glass).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_sun;
uniform vec2 wind = vec2(0.);
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying float fade;

void vertex() {
	float h = INSTANCE_CUSTOM.x, k = INSTANCE_CUSTOM.y, on = INSTANCE_CUSTOM.z;
	float age = fract(TIME * (.09 + .04 * h) + k + h * 5.);  // a puff lives ~10 s
	vec3 p = MODEL_MATRIX[3].xyz + vec3(0., .1 + age * 6., 0.);
	p.xz += wind * age * age * 2.5 + vec2(sin(TIME * .7 + k * 6.3 + h * 9.), cos(TIME * .6 + k * 5.1)) * age * .5;
	float sz = (.7 + age * 3.) * on;
	fade = (1. - age) * smoothstep(0., .08, age) * 1.1;
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vc.xy += VERTEX.xy * sz;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	float r = length(UV - .5) * 2.;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > fade * (1. - r * r)) discard;
	ALBEDO = clamp(g_amb * .85 + g_sun * .2, 0., 1.) * .8 + .1;  // grey-blue in shade, warmer in the sun
}
