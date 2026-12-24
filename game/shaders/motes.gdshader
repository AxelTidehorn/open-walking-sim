// Dust and pollen in the sun (see motes.gd): specks in a box round the camera, wrapped so they never run out, drifting slowly with a little wind.
// Lit like forward scattering: strongest looking towards the sun. Opaque dithered billboards (the post pass is drawn before the transparent pass).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_sun;
global uniform vec3 g_sun_dir;
global uniform float g_cover;
global uniform float g_rain;
global uniform float g_snow;
global uniform vec4 g_drift;  // metres the wind has carried things over x, z; the crowns' swing; the gust now (atmosphere.gd blow)
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
uniform float ice = 0.;  // diamond dust: crystals that flash as they turn, from any side (atmosphere.gd bitter)
const float BOX = 12.;
varying float fade;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 drift = vec3(g_drift.x * .15 + .2 * sin(TIME * .3 + id), .15 * sin(TIME * .2 + id * 2.), g_drift.y * .15 + .2 * cos(TIME * .27 + id));
	vec3 o = vec3(h1(id), h1(id + 7.), h1(id + 13.)) * BOX;
	vec3 p = cam + (mod(o + drift - cam + BOX * .5, BOX) - BOX * .5);  // a box that follows the camera, each speck keeps its place in the world
	p.y = cam.y - 1.2 + mod(o.y * 1. + drift.y - cam.y + 1.2, 4.5);  // from the ground to the height of a tree's lower crown
	float depth = dot(p - cam, fwd);
	float lum = dot(g_sun, vec3(.3, .59, .11));
	float sun = smoothstep(.15, .6, lum) * (1. - smoothstep(.4, .9, g_cover)) * (1. - clamp(g_rain * 4., 0., 1.)) * (1. - g_snow * .8 * (1. - ice));
	float toward = pow(max(dot(normalize(p - cam), g_sun_dir), 0.), 2.5);
	float tw = .6 + .4 * sin(TIME * (1.5 + h1(id + 3.) * 2.) + id);  // each catches the light a little differently
	tw = mix(tw, 2.2 * pow(.5 + .5 * sin(TIME * (3. + h1(id + 3.) * 4.) + id * 5.), 8.), ice);
	fade = sun * mix(.12 + .88 * toward, .45 + .55 * toward, ice) * tw * smoothstep(.5, 2., depth) * (1. - smoothstep(BOX * .35, BOX * .5, depth));
	float sz = max(depth, .5) * .009 * (.6 + .8 * h1(id + 5.));
	vec4 vc = VIEW_MATRIX * vec4(p, 1.);
	vc.xy += VERTEX.xy * sz;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > fade * (1. - length(UV - .5) * 2.)) discard;
	ALBEDO = mix(vec3(1., .98, .9), vec3(.92, .97, 1.05), ice) * 1.4;  // warm and over-bright so the bloom picks it up
}
