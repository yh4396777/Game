shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 sky;
uniform vec3 warm;
uniform float exposure;
uniform float saturation;

// 相邻的亮像素只在轮廓窄边上散射。保留黑位和可读的逆光剪影。
void fragment() {
	vec2 p = SCREEN_UV;
	vec2 d = SCREEN_PIXEL_SIZE * 1.45;
	vec3 base = texture(scene,p).rgb;
	vec3 near_light = (texture(scene,p+d).rgb + texture(scene,p-d).rgb +
		texture(scene,p+vec2(d.x,-d.y)).rgb + texture(scene,p+vec2(-d.x,d.y)).rgb)*0.25;
	float luma = dot(base,vec3(.2126,.7152,.0722));
	vec3 col = mix(vec3(luma),base,saturation);
	col *= mix(vec3(1.),sky*1.46,.23*(1.-smoothstep(.07,.52,luma)));
	col = mix(col,near_light,.06);
	col += max(near_light-base-.15,vec3(0.))*.12;
	col *= mix(vec3(1.),warm,.12*smoothstep(.35,.82,luma));
	col *= mix(exposure,.94,smoothstep(.30,.94,luma));
	// 固定在像素上，静帧无闪烁。幅度不超过两档 8 位色阶。
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
	COLOR = vec4(col+grain*.012,1.);
}
