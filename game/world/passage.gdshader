shader_type canvas_item;
render_mode unshaded;

uniform vec2 direction;
uniform bool jamb;
uniform float remaining;

void fragment() {
	// 街面连续时只收一层极淡的边影。过门时阴影贴来路两角退去，
	// 让脚步和前方地面保持可读，不把一根竖柱扫过整幅远景。
	vec2 uv = UV - vec2(0.5);
	float inward = 0.5 + dot(uv, direction);
	float across = abs(dot(uv, vec2(-direction.y, direction.x)));
	float corner = smoothstep(0.10, 0.52, across);
	float reach = (jamb ? 0.35 : 0.19) + corner * 0.09;
	float edge = inward + (1.0 - remaining) * 0.09;
	float shade = 1.0 - smoothstep(-0.12, reach, edge);
	float weight = jamb ? mix(0.28, 0.54, corner) : mix(0.05, 0.12, corner);
	COLOR = vec4(COLOR.rgb, COLOR.a * weight * shade);
}
