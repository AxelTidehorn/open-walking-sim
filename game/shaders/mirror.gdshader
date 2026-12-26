// A mirror on the player's own car (world/cabin.gd): the picture from the one camera that looks back behind the car, found by where the reflected ray goes,
// so each mirror shows its own part of it and the view slides as the head turns. Where that picture has nothing: the sky, as post.gdshader has it in the main one.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

global uniform vec3 g_sky_hor;
global uniform vec3 g_sky_top;
uniform sampler2D rear : source_color, filter_linear, repeat_disable;
uniform mat4 to_rear;  // from the world to that camera's picture
varying vec3 wp;
varying vec3 n;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	n = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 R = reflect(normalize(wp - CAMERA_POSITION_WORLD), normalize(n));
	vec4 c = to_rear * vec4(wp + R * 25., 1.);
	vec2 uv = vec2(.5) + vec2(.5, -.5) * c.xy / c.w;
	vec4 t = c.w > 0. && uv == clamp(uv, 0., 1.) ? texture(rear, uv) : vec4(0.);
	ALBEDO = (mix(g_sky_hor, g_sky_top, clamp(R.y * 1.5, 0., 1.)) * (1. - t.a) + t.rgb) * .9;  // sRGB numbers, as post.gdshader takes them
}
