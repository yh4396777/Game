shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D coast : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float live;
uniform float seconds;
uniform vec3 mist: source_color = vec3(.105,.164,.19);
void fragment(){
	vec3 ray=normalize((INV_VIEW_MATRIX*vec4(VERTEX,0.)).xyz);
	float bearing=atan(ray.x,-ray.z);
	float u=.51+.632*bearing;
	float v=.588-1.53*ray.y/max(.1,length(ray.xz));
	float rim=smoothstep(.69,1.09,abs(bearing));
	u=1.-abs(mod(u,2.)-1.);
	float sea=smoothstep(.69,.709,v);
	float drift=sin(v*188.+.76*seconds+12.*u)+sin(v*341.+1.28*seconds-u*3.9);
	u+=sea*drift*.0015;
	vec3 harbor=texture(coast,vec2(u,clamp(v,.001,.996))).rgb;
	float luma=dot(harbor,vec3(.21,.68,.11));
	vec3 light=vec3(.155,.117,.084)*smoothstep(.36,.61,luma);
	harbor=mix(harbor,vec3(luma),.18);
	harbor=harbor*vec3(.59,.67,.69)+light*live;
	harbor*=1.-.41*(1.-live);
	float fog=.16+.46*rim+.6*smoothstep(.928,1.22,v);
	ALBEDO=mix(harbor,mist*vec3(.56,.65,.74),clamp(fog,.0,1.));
}
