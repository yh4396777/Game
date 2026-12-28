shader_type canvas_item;
render_mode unshaded;

uniform vec2 direction;
uniform bool jamb;
uniform float remaining;

void fragment() {
	// 来路侧的街檐或门柱随视线后退，前方地面始终可见。
	float distance_in = 0.5 + dot(UV - 0.5, direction);
	float reach = abs(direction.y) > 0.5 ? 0.22 : (jamb ? 0.41 : 0.31);
	float edge = mix(-0.15, reach, remaining);
	float d = distance_in - edge;
	float shade = 1.0 - smoothstep(-0.04, 0.19, d);
	float post = 1.0 - smoothstep(-0.007, 0.009, d);
	float rim = smoothstep(-0.031, -0.004, d) * post;
	vec3 tint = COLOR.rgb + vec3(0.16, 0.14, 0.10) * rim;
	COLOR = vec4(tint, COLOR.a * (jamb ? 0.67 * post + 0.16 * shade : 0.31 * shade));
}
