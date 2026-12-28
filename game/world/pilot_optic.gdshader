shader_type spatial;
render_mode blend_mix, cull_back;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec2 bearing = vec2(0.,1.);
varying vec3 point;
varying vec3 eye;

void vertex() {
	point = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
}

void fragment() {
	// 玻璃里散开的亮晕随视线对准灯芯。只在灯罩表面着色。
	vec3 ray = normalize(eye-point);
	vec3 near_point = point-ray*dot(point,ray);
	near_point.y *= .78;
	float haze = exp(-3.5*dot(near_point,near_point));
	float front = max(0.,dot(normalize(point.xz),bearing));
	float focus = pow(front,11.);
	float streak = pow(front,86.);
	float edge = pow(clamp(1.-dot(VIEW,NORMAL),0.,1.),2.5);
	float dust = texture(patina, vec2(UV.y*4.,point.y*.67)).r;
	float glint = texture(patina, vec2(UV.y*17.,point.y*10.)).r;
	vec3 reflected = reflect(-VIEW,NORMAL);
	float pane = smoothstep(.87,.994,dot(reflected,normalize(vec3(-.89,.51,.61))));
	float strip = smoothstep(.978,.999,dot(normalize(reflected.xz),normalize(vec2(.8,-.4))));
	strip *= 1.-smoothstep(.12,.7,abs(reflected.y));
	float ridge = abs(NORMAL.y);
	float sweep = (.64*focus+1.15*streak)*(.19+ridge*.55+.31*haze);
	float shine = .41*pane + .47*strip + .24*edge;
	float warm = (.18+.67*haze+sweep)*(.87+.24*dust);
	ALBEDO = vec3(.13,.136,.086)*(.73+.43*dust);
	ROUGHNESS = .14+.11*glint;
	METALLIC = .12;
	SPECULAR = .38;
	EMISSION = vec3(1.,.445,.092)*warm+vec3(.61,.82,.92)*shine+vec3(.21,.31,.19)*streak;
	ALPHA = clamp(.089+.34*haze+.6*shine+.29*sweep+.15*ridge+.03*dust,.10,.83);
}
