shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 base : source_color;
uniform bool metal=false;
uniform bool ash=false;
varying vec3 p;

float dust(vec2 v){
	return fract(52.982*fract(dot(v,vec2(.06711056,.00583715))));
}
float knot(vec2 at){
	vec2 a=floor(at);
	vec2 f=fract(at);
	f=f*f*(3.-2.*f);
	return mix(mix(dust(a),dust(a+vec2(1.,0.)),f.x),mix(dust(a+vec2(0.,1.)),dust(a+1.),f.x),f.y);
}
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec2 world=p.xz*1000.;
	vec2 q=mat2(vec2(.984,-.179),vec2(.179,.984))*(world-vec2(466.,-62.));
	float grain=knot(q*vec2(.039,.64)+6.3*knot(q*.065));
	float fine=dust(floor(world*1.65));
	float edge=abs(dot(n,normalize(vec3(-.27,1.,.31))));
	vec3 warm=vec3(1.04,.965,.86);
	vec3 dusk=vec3(.51,.57,.64);
	vec3 out_tint=base*mix(dusk,warm,edge);
	if(metal){
		vec3 sun=normalize(vec3(-.41,1.,.29));
		float strip=pow(max(dot(n,sun),0.),24.)+.7*pow(max(dot(n,normalize(vec3(.46,.84,-.28))),0.),8.);
		float dent=.37+.16*grain+.15*fine+.21*knot(q*.4);
		out_tint*=dent;
		out_tint+=vec3(.44,.39,.28)*strip*dent+vec3(.077,.095,.14)*pow(1.-abs(dot(VIEW,NORMAL)),3.);
	} else if(ash){
		out_tint*=.48+.32*fine+.31*grain+.13*dust(floor(q));
	} else{
		float crease=1.-smoothstep(.16,3.3,abs(q.y-17.+sin(q.x*.12)));
		float edge_shadow=1.-smoothstep(0.,13.,min(82.-abs(q.x),40.-abs(q.y)));
		float in_box=(1.-smoothstep(1.017,1.026,p.y));
		float raw=.73+.16*grain+.07*fine+.17*knot(q*.037)+.06*knot(q*.33);
		out_tint*=raw*(1.-in_box*(.12*crease+.39*edge_shadow));
	}
	float pool=1.-smoothstep(.019,.189,length((p.xz-vec2(.505,-.047))*vec2(.77,.89)));
	ALBEDO=out_tint*mix(vec3(.52,.63,.74),vec3(1.06,1.,.98),pool);
}
