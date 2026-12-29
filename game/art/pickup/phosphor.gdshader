shader_type spatial;
render_mode unshaded,cull_disabled;

uniform float light=.88;
varying vec2 pane;
void vertex(){
	pane=VERTEX.xy*vec2(37.74,55.56);
}
void fragment(){
	float edge=max(abs(pane.x),abs(pane.y));
	float scan=.974+.026*sin(pane.y*131.);
	float lit=light*(1.-.53*smoothstep(.66,1.,edge))*scan;
	ALBEDO=mix(vec3(.042,.078,.076),vec3(.48,.884,.789),lit);
}
