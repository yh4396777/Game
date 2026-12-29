shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 fold;
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
uniform float time;
varying vec3 world;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 off=world-fold;
	vec2 p=vec2(off.x+.24*off.y,off.y);
	vec2 dye=texture(fibers,p*vec2(5.4,3.7)).rg;
	vec2 noise=texture(fibers,p*vec2(26.,.97)).rg;
	float grow=smoothstep(4.25,7.,time);
	float down=1.-smoothstep(-.03,.003,p.y);
	float drop=abs(p.x+.018+.009*noise.g+.003*sin(off.y*37.));
	float edge=length(p*vec2(1.18,.85))+.022*(dye.r-.5);
	float soaked=1.-smoothstep(.042,.057,edge-.026*grow);
	float drip=down*(1.-smoothstep(.003,.008,drop))*smoothstep(-.216*grow-.01,-.186*grow,p.y);
	float wet=clamp((soaked+drip)*(1.-smoothstep(.054,.09,abs(off.z))),0.,1.);
	float mark=wet*mix(.4,1.,dye.g);
	float key=pow(max(0.,dot(normalize(NORMAL),normalize(vec3(-.42,.44,.81)))),26.);
	ALBEDO=mix(vec3(.125,.021,.014),vec3(.47,.075,.029),.71*dye.g+.25*noise.r)+.25*key*dye.r;
	ALPHA=mark*smoothstep(4.21,4.36,time);
}
