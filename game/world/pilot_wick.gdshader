shader_type spatial;
render_mode unshaded, cull_back;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	float axial = 1.-smoothstep(.08,.38,abs(point.y));
	float light = clamp(dot(NORMAL,VIEW),0.,1.);
	float band = .5+.5*cos(UV.y*6.2831853*14.+point.y*3.);
	vec3 ember = mix(vec3(.87,.14,.018),vec3(1.,.56,.087),axial*.54+light*.46);
	ALBEDO = mix(ember,vec3(1.,.93,.615),pow(light,1.6)*(.49+.51*axial)*(.49+.51*band));
}
