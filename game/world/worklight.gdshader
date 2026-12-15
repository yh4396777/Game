shader_type canvas_item;
uniform bool garden;
uniform float clock;
uniform float dusk;
uniform float power;
void fragment() {
	vec3 col=texture(TEXTURE,UV).rgb;
	float silver=dot(col,vec3(.23,.61,.16));
	vec3 subdued=mix(vec3(silver),col,.62);
	float ray=UV.x+UV.y*.4+.007*cos(.55*clock);
	float sun=.94+.076*sin(.48*clock)+.045*sin(ray*32.);
	float glass=smoothstep(.09,.4,col.b)*(1.-smoothstep(.5,.76,UV.y));
	vec3 cool=mix(vec3(.83,.89,.91),vec3(.38,.49,.62),dusk)*sun;
	float copper=smoothstep(.06,.38,col.r-col.b);
	vec3 paint=subdued*mix(cool,vec3(1.,.93,.86)*power,copper);
	paint+=vec3(.032,.051,.057)*glass*sun;
	float edge=smoothstep(.31,.74,length(UV-.5));
	paint*=1.-edge*.62;
	COLOR=vec4(paint,1.);
}
