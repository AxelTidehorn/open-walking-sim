shader_type canvas_item;

void fragment() {
	float left = 0.48 * (1.0 - smoothstep(0.0, 0.68, UV.x));
	float top = 0.44 * (1.0 - smoothstep(0.0, 0.32, UV.y));
	float bottom = 0.67 * smoothstep(0.66, 1.0, UV.y);
	COLOR = vec4(0.035, 0.042, 0.038, max(max(left, top), bottom));
}
