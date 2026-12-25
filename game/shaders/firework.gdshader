// One firework (festivals.gd): each instance is a spark, drawn as a strip along its own path from the burst, or from where the shutter opened.
// Before the burst (age < 0) the first instance is the rocket on its way up. Nothing is blended: the post pass draws from a copy (as smoke.gdshader).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
global uniform float g_pxk;
uniform float age = -9.;
uniform float held = -1.;   // the age when a picture's shutter opened: the light since then stays on the film; -1 none
uniform float rise = 1.2;   // s from the ground
uniform float high = 90.;   // m
uniform float power = 34.;  // how far it spreads, m
uniform float life = 2.;
uniform float tail = .3;    // s of light behind each spark
uniform float ring = 0.;    // 1: all in one plane
uniform vec3 ink = vec3(1., .3, .2);
uniform vec3 ink2 = vec3(1., .8, .4);
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying vec4 c;

vec3 at(vec3 dir, float s) { return dir * power * (1. - exp(-2.2 * s)) - vec3(0., 1.6 * s * s, 0.); }

void vertex() {
	vec3 dir = INSTANCE_CUSTOM.xyz;
	float h = INSTANCE_CUSTOM.w, u = UV.y;
	float my = life * (.75 + .25 * h);
	vec3 a, b;
	if (age < 0.) {
		float s = clamp(1. + age / rise, 0., 1.), t = held > -8. && held < 0. ? clamp(1. + held / rise, 0., s) : max(s - .12, 0.);
		float y = mix(t, s, u);
		a = vec3(sin(y * 9.) * .5, -high * (1. - y) * (1. - y * .25), 0.);
		b = a + vec3(0., .5, 0.);
		c = vec4(1., .75, .4, u * u * .8 * step(float(INSTANCE_ID), .5) * step(-rise, age));
	} else {
		if (ring > .5) dir = normalize(vec3(dir.x, dir.x * .35 + dir.z * .2, dir.z));
		else dir *= .82 + .18 * h;
		float s = min(age, my), t = held > -8. ? max(held, 0.) : max(age - tail, 0.);
		float w = mix(min(t, my), s, u);
		a = at(dir, w);
		b = at(dir, w + .03);
		float old = held > -8. ? w / my : age / my;
		c.rgb = mix(vec3(1., .95, .85), h > .5 ? ink : ink2, smoothstep(0., .22, w)) * mix(1.35, .8, old);
		c.a = (held > -8. ? 1. : .25 + .75 * u) * (1. - smoothstep(.6, 1., old));
		if (old > .55 && held < -8.) c.a *= step(.35, fract(sin(floor(age * 14.) * 7.1 + h * 311.) * 43.7));  // crackles out
	}
	vec3 o = MODEL_MATRIX[3].xyz;
	vec4 va = VIEW_MATRIX * vec4(o + a, 1.), vb = VIEW_MATRIX * vec4(o + b, 1.);
	vec2 d = vb.xy / max(-vb.z, .1) - va.xy / max(-va.z, .1);
	d = length(d) > 1e-6 ? normalize(d) : vec2(0., 1.);
	va.xy += vec2(-d.y, d.x) * (UV.x - .5) * max(.2, g_pxk * -va.z * 1.6) * step(.01, c.a);
	POSITION = PROJECTION_MATRIX * va;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > c.a) discard;
	ALBEDO = c.rgb;
}
