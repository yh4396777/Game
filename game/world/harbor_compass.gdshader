shader_type spatial;
// 珐琅盘和外缘夜光刻度共用同一套盘面坐标。只照亮刻线附近的釉面。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D chart : source_color, filter_linear_mipmap_anisotropic;
uniform bool graduated;
uniform float elapsed;
varying vec2 dial;
void vertex() {
	dial = graduated ? vec2(VERTEX.x,-VERTEX.z) : VERTEX.xy;
}
void fragment() {
	float r = length(dial);
	float p = texture(grain, dial * 0.81).r;
	float dust = texture(grain,dial * 8.0).r;
	if (graduated) {
		float turn = fract(atan(dial.x,dial.y)/TAU + 1.0);
		float unit = turn * 36.0;
		float dist = abs(fract(unit+0.5)-0.5);
		float minor = abs(fract(unit*5.0+0.5)-0.5);
		float mid = abs(fract(unit)-0.5);
		float aa = max(0.001, fwidth(r)*0.7);
		float scale = 1.0-smoothstep(0.003-aa,0.003+aa,minor*0.035);
		scale *= smoothstep(0.998-aa,0.998+aa,r);
		float half_tick = 1.0-smoothstep(0.005-aa,0.005+aa,mid*0.1745);
		half_tick *= smoothstep(0.973-aa,0.973+aa,r);
		scale = max(scale,half_tick);
		float step_id = mod(floor(unit+0.5),36.0);
		float start = 0.933 - (1.0-step(0.5,mod(step_id,3.0)))*0.032;
		float d = length(vec2(dist*0.1745, max(start-r,0.0)));
		float recess = 1.0-smoothstep(0.013-aa,0.013+aa,d);
		float tick = 1.0-smoothstep(0.008-aa,0.008+aa,d);
		float age = elapsed - (step_id * 0.049 + 0.09);
		float charge = smoothstep(0.0,0.18,age);
		float pulse = charge * (1.0-smoothstep(0.18,0.70,age));
		float strength = 0.09 + charge * 0.72 + pulse * 0.9;
		vec3 phosphor = vec3(0.085,0.706,0.92);
		vec3 base = mix(vec3(0.012,0.028,0.046),vec3(0.96,0.67,0.30),scale);
		base = mix(base,vec3(0.003,0.008,0.014),recess);
		ALBEDO = mix(base,vec3(0.065,0.25,0.34),tick)*(0.78+0.35*dust);
		float rim_light = exp(-d*(53.0-pulse*16.0))*(0.37+pulse*0.26);
		EMISSION = phosphor * strength * (tick + rim_light) * (0.89+0.24*p);
		ROUGHNESS = 0.44;
		METALLIC = scale*0.4;
	} else {
		vec3 art = texture(chart,vec2(dial.x,-dial.y)/2.16+0.5).rgb;
		float inlay = smoothstep(0.15,0.60,art.r);
		float light = 0.93 + (p-0.5)*0.21+(dust-0.5)*0.1;
		ALBEDO = art * light;
		EMISSION = art * (0.22+0.15*inlay)*light;
		METALLIC = 0.28*inlay;
		ROUGHNESS = 0.39 + 0.15*p - inlay*0.15;
	}
}
