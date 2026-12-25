// Dust off a gravel road (see dust.gd). A puff is dragged a little after its vehicle, rises, widens, drifts and thins out. Lit like thin smoke: brightest
// towards the sun. Dithered like the chimney smoke (the post pass copies the picture before blending).
// INSTANCE_CUSTOM: x when it was stirred up (dust.gd's clock), y its own number, z how much of it there is, w the vehicle's speed / 40 m/s.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_sun;
global uniform vec3 g_sun_dir;
global uniform vec2 g_wind;
global uniform float g_cover;
uniform float now;
uniform float life;
uniform float wrap;
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
varying float fade;
varying float toward;

float h1(float n){ return fract(sin(n) * 43758.5453); }

void vertex() {
	float h = INSTANCE_CUSTOM.y, t = mod(now - INSTANCE_CUSTOM.x, wrap), age = min(t / life, 1.);
	vec3 p = MODEL_MATRIX[3].xyz + normalize(MODEL_MATRIX[2].xyz) * INSTANCE_CUSTOM.w * 40. * .16 * (1. - exp(-2.5 * t));
	p.y += .2 + (.5 + 1.1 * h1(h * 71.)) * (1. - exp(-.7 * t));
	p.xz += g_wind * t * .07 + (vec2(h1(h * 37.), h1(h * 53.)) - .5) * 1.6 * (1. - exp(-t));
	float sz = .9 + (2.2 + 1.6 * h1(h * 19.)) * (1. - exp(-.6 * t));
	fade = INSTANCE_CUSTOM.z * smoothstep(0., .02, age) * pow(1. - age, 1.3) * 1.1 * smoothstep(1.5, 7., distance(p, INV_VIEW_MATRIX[3].xyz));  // not a screen of dots right before the eye
	toward = pow(max(dot(normalize(p - INV_VIEW_MATRIX[3].xyz), g_sun_dir), 0.), 4.) * (1. - smoothstep(.4, .9, g_cover));
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vc.xy += VERTEX.xy * sz * step(.001, INSTANCE_CUSTOM.z);
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	float r = length(UV - .5) * 2.;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > fade * (1. - r * r)) discard;
	ALBEDO = clamp(g_amb * .85 + g_sun * (.24 + .55 * toward), 0., 1.25) * vec3(.82, .73, .58) + .03;  // the road's own colour, paler (world.gdshader gravel_road)
}
