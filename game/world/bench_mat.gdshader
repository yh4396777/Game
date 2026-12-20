shader_type spatial;
render_mode cull_disabled;
float hash21(vec2 p) {return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
void fragment() {
	vec2 p = (UV-.5)*24.;
	vec2 line=abs(fract(p*2.)-.5);
	float grid = 1.-smoothstep(.002,.014,min(line.x,line.y));
	float grain = hash21(floor(UV*4600.));
	vec3 felt = vec3(.048,.102,.094)+.013*grain+.014*grid;
	float wear=hash21(floor(vec2(p.y*197.,p.x*3.)));
	float edge = smoothstep(3.83,3.86,abs(p.y));
	ALBEDO = mix(felt,vec3(.137,.068,.042)*(.85+.26*wear),edge);
	ROUGHNESS=.88;
}
