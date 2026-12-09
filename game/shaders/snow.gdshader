// Falling snow as real flakes: one MultiMesh of small camera-facing squares that live in a box round the camera and wrap when it moves.
// They are opaque, so they get depth (houses hide them), parallax and a size by distance, and the post pass hazes, palettises and dithers them with the scene.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_sky_hor;
uniform float fall;
uniform float rain;  // 1: the same particles fall as fast, thin streaks
const vec3 BOX = vec3(32., 18., 32.);

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 h = vec3(h1(id), h1(id + 11.1), h1(id + 23.7));
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 base = h * BOX;
	base.y -= TIME * mix(.9 + h.x * .7, 7. + h.x * 2., rain);  // fall
	base.x += TIME * .5 + sin(TIME * .7 + id) * .35 * (1. - rain);  // a light wind and a wobble each (rain does not wobble)
	base.z += cos(TIME * .5 + id * 1.3) * .35 * (1. - rain);
	vec3 rel = mod(base - cam, BOX) - BOX * .5;
	float d = length(rel);
	float sz = max(.012, d * .0035) * step(h.z, clamp(fall * mix(1.6, .55, rain), 0., 1.)) * step(.7, d);  // never under a pixel at 480 rows; none this close
	vec4 vc = VIEW_MATRIX * vec4(cam + rel, 1.);
	vc.xy += VERTEX.xy * sz * mix(vec2(1.), vec2(.5, 6.), rain);  // a raindrop over a frame is a short streak
	vc.x += VERTEX.y * sz * 6. * .18 * rain;  // leaning a little with the wind
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ALBEDO = clamp(g_sky_hor * mix(.8, .82, rain) + vec3(mix(.2, .03, rain)), 0., 1.);  // rain: just lighter than the haze, a faint streak, not a white line
}
