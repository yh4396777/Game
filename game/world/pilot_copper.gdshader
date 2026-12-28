shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color;
varying vec3 point;
varying vec3 axis;

void vertex() {
	point = VERTEX;
	axis = NORMAL;
}

void fragment() {
	// 锤纹留在灯体上。边缘凸起露出铜胎，凹处积一层青锈。
	vec2 uv = vec2(point.x + .67 * point.z, point.y + .26 * point.z);
	if (abs(axis.y) > .9) uv = point.xz;
	float wash = texture(patina, uv*.78).r;
	float pit = texture(patina, uv*3.8 + .1).r;
	float grain = texture(patina, uv*13.).r;
	float lathe = texture(patina, vec2(uv.x*.87, (point.y+.04*point.x)*42.)).r;
	float polish = smoothstep(.6,.78,pit*.45+lathe*.55+UV.x*.18);
	float salt = smoothstep(.581,.731,wash*.56+pit*.30+grain*.14)*(1.-polish);
	vec3 metal = pigment.rgb * (.29+.39*wash+.32*pit+.18*lathe+.19*grain);
	metal = mix(metal, vec3(.045,.155,.133), salt*.88);
	metal = mix(metal, vec3(.93,.56,.29), polish*.49);
	vec3 reflection = reflect(-VIEW,NORMAL);
	float horizon = smoothstep(-.04,.8,reflection.y);
	float slot = pow(max(0.,dot(reflection,normalize(vec3(-.85,.31,.69)))),25.);
	float rim = pow(max(0.,dot(reflection,normalize(vec3(.9,.22,-.43)))),12.);
	float sky = .038+horizon*.31+slot*.65+rim*.33;
	ALBEDO = metal;
	METALLIC = .63 - .49*salt;
	ROUGHNESS = clamp(.37+.23*(pit-.41)+salt*.28-.15*polish,.18,.74);
	SPECULAR = .48;
	EMISSION = sky*(metal*.85+vec3(.035,.061,.081))*(1.-.6*salt);
}
