shader_type canvas_item;
render_mode unshaded;

// Sample the painted mountain or far harbour only, never the screen texture.
varying vec4 pigment;
void vertex() {
	pigment = COLOR;
}
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * vec2(1.25, 0.82);
	vec4 mountain = texture(TEXTURE, UV) * 0.40;
	mountain += (texture(TEXTURE, UV + d) + texture(TEXTURE, UV - d)) * 0.15;
	d.x *= -1.0;
	mountain += (texture(TEXTURE, UV + d) + texture(TEXTURE, UV - d)) * 0.15;
	COLOR = pigment * mountain;
}
