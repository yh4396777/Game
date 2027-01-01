shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 sky;
uniform vec3 warm;
uniform float exposure;
uniform float saturation;
uniform float night_depth = 0.0;
uniform vec2 blackout = vec2(0.);
uniform vec2 floor_limits;
uniform vec4 stage_frame;
uniform int bulb_count = 0;
uniform vec4 bulbs[12];

// 灯挂在哪一层就只照这一层。半径用街上的步幅，镜头移动时光斑跟门框一起走。
vec3 night_surface(vec3 col, vec2 point, float luma) {
	float light = 0.;
	for (int i=0; i<12; i++) {
		if (i>=bulb_count) { break; }
		vec4 source = bulbs[i];
		vec2 offset = point-source.xy;
		float spread = .68+.36*smoothstep(-57.,57.,offset.y);
		vec2 radius = vec2(source.z*spread,104.);
		vec2 delta = offset/radius;
		float shade = (1.-smoothstep(.14,1.,dot(delta,delta)))*source.w;
		light = max(light,shade);
	}
	// 阴影里留住台阶的横棱与鞋底，窗后大片旧墙不按发亮的灯丝处理。
	float plane = floor_limits.x+150.*round((point.y-floor_limits.x)/150.);
	float level = abs(point.y-clamp(plane,floor_limits.x,floor_limits.y));
	float tread = 1.-smoothstep(1.,13.,level);
	float gold = max(0.,col.r-col.b);
	float lamp = smoothstep(.14,.41,gold)*smoothstep(.32,.66,luma);
	float reflect = max(lamp,.44*smoothstep(.74,.99,luma));
	float preserve = max(light*.78,max(reflect,tread*.22));
	float edge = min(point.x-blackout.x,blackout.y-point.x);
	float out_of_power = blackout.y>blackout.x ? smoothstep(-118.,118.,edge) : 0.;
	float density = night_depth*(1.+.55*out_of_power)*(1.-preserve);
	float mid = .78+.28*smoothstep(.028,.28,luma);
	vec3 tint = mix(vec3(1.07,1.,.88),vec3(1.),light);
	return col*max(vec3(.22),1.-density*mid*tint);
}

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
	if (night_depth>0.) { col=night_surface(col,stage_frame.xy+UV*stage_frame.zw,luma); }
	// 固定在像素上，静帧无闪烁。幅度不超过两档 8 位色阶。
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
	COLOR = vec4(col+grain*.012,1.);
}
