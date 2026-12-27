// Exhaust and road spray (see spray.gd): each puff is worked out from its vehicle's tail (the instance's place and heading), its age
// and the speed, so it trails back over the road. Dithered like the chimney smoke (the post pass copies the picture before blending).
// INSTANCE_CUSTOM: x the puff's own number, y speed / 40 m/s, z how much of it there is, w 0 exhaust, 1 off the wheels.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_sun;
global uniform vec2 g_wind;
uniform float snowy;
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying float fade;
varying float wheel;

float h1(float n){ return fract(sin(n) * 43758.5453); }

void vertex() {
	float k = INSTANCE_CUSTOM.x, speed = INSTANCE_CUSTOM.y * 40., amount = INSTANCE_CUSTOM.z;
	wheel = INSTANCE_CUSTOM.w;
	vec3 fwd = normalize(MODEL_MATRIX[2].xyz), side = normalize(MODEL_MATRIX[0].xyz);
	float h = h1(k * 91.7 + MODEL_MATRIX[1].y), life = mix(1.6, .7, wheel);
	float age = fract(TIME / life + k * 7.31);
	float t = age * life;  // seconds since it left the vehicle
	vec3 p = MODEL_MATRIX[3].xyz - fwd * speed * t * mix(.8, .25, wheel);
	float lr = h > .5 ? 1. : -1.;
	float sz;
	if (wheel < .5) {
		p += side * (-.55 + (h1(k * 37.) - .5) * .3 * age) + vec3(0., .32 + t * .45, 0.) - fwd * (.1 + t * .5) + vec3(g_wind.x, 0., g_wind.y) * t * .5;
		sz = .12 + age * .9;
		fade = (1. - age) * smoothstep(0., .1, age) * amount * .8;
	} else {
		float up = h1(k * 53.);
		p += side * lr * (.75 + age * (.3 + h1(k * 17.))) + vec3(0., .15 + up * 2.2 * t - 3. * t * t, 0.) + fwd * (.3 - h1(k * 29.) * .6);
		p.y = max(p.y, MODEL_MATRIX[3].y + .05);
		sz = mix(.05, .07, snowy) + age * mix(.6, .45, snowy);
		fade = (1. - age) * amount * mix(.75, .9, snowy);
	}
	fade *= smoothstep(3., 6., distance(p, INV_VIEW_MATRIX[3].xyz));  // or it came in through the dash of one's own car
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vc.xy += VERTEX.xy * sz * step(.001, amount);
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	float r = length(UV - .5) * 2.;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > fade * (1. - r * r)) discard;
	vec3 light = clamp(g_amb * .85 + g_sun * .3, 0., 1.);
	ALBEDO = light * mix(.75, mix(.7, .95, snowy), wheel) + mix(.12, mix(.14, .22, snowy), wheel);
}
