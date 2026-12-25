// The Walpurgis fire (festivals.gd): tongues of flame, sparks and smoke, each a billboard born in the pile that rises and thins out.
// Drawn like chimney smoke (smoke.gdshader), dithered and not blended.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
global uniform vec3 g_amb;
global uniform float g_pxk;
uniform vec2 wind = vec2(0.);
uniform float burn = 1.;  // 0..1: down to embers late at night
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying vec3 k;  // kind (0 flame, 1 spark, 2 smoke), age, fade

void vertex() {
	float h = INSTANCE_CUSTOM.x, kind = INSTANCE_CUSTOM.z, turn = INSTANCE_CUSTOM.y * 6.283;
	float speed = kind < .5 ? .75 + .5 * h : kind < 1.5 ? .22 + .16 * h : .07 + .03 * h;
	float n = TIME * speed + INSTANCE_CUSTOM.w, age = fract(n);
	float r = fract(sin(floor(n) * 12.9 + h * 78.2) * 43758.5);
	vec3 p = MODEL_MATRIX[3].xyz;
	float up = kind < .5 ? (2.2 + 2.6 * r) * burn : kind < 1.5 ? 9. + 9. * r : 26.;
	float out_ = (kind < .5 ? 1.7 * sqrt(r) * (1. - age * .75) : kind < 1.5 ? .8 + 2.2 * age * r : .8 + 1.5 * age);
	p += vec3(cos(turn + r * 6.) * out_, .3 + (kind < .5 ? 1.2 * (1. - r) : 1.8) + age * up, sin(turn + r * 6.) * out_);
	p.xz += wind * age * (kind < .5 ? .12 : kind < 1.5 ? 1.2 : 4. * age);
	p.xz += vec2(sin(TIME * 3. + turn), cos(TIME * 2.6 + turn)) * age * (kind < .5 ? .15 : .7);
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vec2 sz = kind < .5 ? vec2(1.1, 2.1) * (1. - age * .8) * (.4 + .6 * burn) : kind < 1.5 ? vec2(max(.05, 1.1 * g_pxk * -vc.z)) : vec2(2. + age * 8.);
	k = vec3(kind, age, kind < .5 ? smoothstep(0., .12, age) * (1.15 - age) : kind < 1.5 ? step(r, .35 + .65 * burn) * step(age, .8) * 2. : smoothstep(0., .1, age) * (1. - age) * .42);
	vc.xy += VERTEX.xy * sz;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	vec2 q = (UV - vec2(.5, .5)) * 2.;
	float r = k.x < .5 ? length(vec2(q.x * (1.25 - .75 * q.y), q.y)) : length(q);  // a flame is wide at its foot and pointed at the top
	float a = k.x > .5 && k.x < 1.5 ? k.z : k.z * (1. - r * r) * (k.x < .5 ? 1.5 : 1.);
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > a) discard;
	float heat = (1. - r) * .7 + (1. - k.y) * .55;
	ALBEDO = k.x < .5 ? mix(mix(vec3(.85, .16, .03), vec3(1., .5, .08), smoothstep(.15, .6, heat)), vec3(1.25, .95, .5), smoothstep(.6, 1.05, heat))
		: k.x < 1.5 ? mix(vec3(1.2, .75, .25), vec3(.9, .25, .05), k.y) : mix(vec3(.5, .22, .1), g_amb * .5 + .05, smoothstep(0., .3, k.y));
}
