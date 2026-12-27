// A fountain's water (see fountain.gd): each drop flies from its bowl's rim, falls, and starts again.
// INSTANCE_CUSTOM: x which way, y how far along, z 0 the lower bowl, 1 the upper, 2 the spout, w the drop's own number.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_sun;
global uniform vec2 g_wind;
global uniform float g_pxk;
const vec4 FROM[3] = vec4[](vec4(.95, 2.55, 1.6, 3.), vec4(.8, 4.74, .75, .5), vec4(.1, 5.86, .7, 1.2));  // how far out and up it starts, its speed out and up
const float LANDS[3] = float[](.36, 2.6, 4.74);

void vertex() {
	int k = int(INSTANCE_CUSTOM.z + .5);
	float h = INSTANCE_CUSTOM.w;
	vec4 f = FROM[k];
	f.zw *= .94 + .12 * h;
	float life = (f.w + sqrt(f.w * f.w + 19.62 * (f.y - LANDS[k]))) / 9.81;
	float t = fract(TIME / life + INSTANCE_CUSTOM.y) * life;
	float a = INSTANCE_CUSTOM.x * 6.2832 + (h - .5) * .05;
	vec3 o = vec3(cos(a), 0., sin(a));
	vec3 v = o * f.z + vec3(0., f.w - 9.81 * t, 0.);
	vec3 p = MODEL_MATRIX[3].xyz + o * (f.x + f.z * t) + vec3(g_wind.x, 0., g_wind.y) * t * t * .06;
	p.y += f.y + f.w * t - 4.905 * t * t;
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vec2 d = (VIEW_MATRIX * vec4(v, 0.)).xy;
	d = length(d) < .01 ? vec2(0., 1.) : normalize(d);
	float w = max(.012 + .014 * h, .9 * g_pxk * -vc.z);
	vc.xy += d * VERTEX.y * (.05 + .035 * length(v)) + vec2(-d.y, d.x) * VERTEX.x * w;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	if (length(UV - .5) > .5) discard;
	ALBEDO = clamp(g_amb * .9 + g_sun * .3, 0., 1.) * .85 + .04;
}
