shader_type canvas_item;
uniform float sweep=0.;
void fragment(){
	vec3 light=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-vec2(.5,.49))*vec2(1.31,1.);
	float glint=UV.x+UV.y*.33-mix(-.54,1.9,sweep);
	float through=1.-smoothstep(.052,.34,abs(glint));
	float bar=1.-smoothstep(.003,.041,abs(glint+.046));
	light*=(1.06-.59*dot(d,d))*vec3(1.02,1.,.968);
	light+=vec3(.045,.087,.13)*through*(1.-bar*.84)*(light+.25);
	COLOR=vec4(light,1.);
}
