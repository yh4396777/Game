shader_type canvas_item;
uniform float roll = 0.0;

// 沿原图的轮毂转动辐条，车架和轮缘的受光保持不动。
void fragment() {
	vec2 center = UV.x * 1280.0 < 1016.0 ? vec2(893.0, 1079.0) : vec2(1137.0, 1080.0);
	vec2 d = UV * 1280.0 - center;
	if (dot(d, d) < 68.0 * 68.0) {
		float c = cos(roll);
		float s = sin(roll);
		COLOR = texture(TEXTURE, (center + mat2(vec2(c, -s), vec2(s, c)) * d) / 1280.0);
	}
}
