// Matte paper under the visor. The pigment uses the same sRGB values as the cabin paint.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

global uniform vec3 g_amb;
global uniform vec3 g_gnd;
uniform sampler2D photo : filter_linear_mipmap, repeat_disable;
uniform vec2 size_m;

void fragment() {
	vec2 paper = UV * size_m;
	vec2 uv = (paper - vec2(.004, .011)) / (size_m - vec2(.008, .019));
	vec3 ink = texture(photo, uv).rgb;
	vec3 tint = vec3(.96, .91, .8);
	if (uv == clamp(uv, 0., 1.)) tint *= .095 + .91 * ink;
	float shade = mix(.36, 1., smoothstep(.003, .021, paper.y));
	ALBEDO = tint * shade * (g_amb * 1.18 + g_gnd * .63);
}
