shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D still : source_color, filter_linear_mipmap, repeat_disable;
uniform float seconds;
uniform bool pane=false;
uniform bool wood=false;
float roll(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
uniform vec3 letter;
float fuzz(vec2 p){
	vec2 a=floor(p);
	vec2 b=fract(p);
	b=b*b*(3.-2.*b);
	return mix(mix(roll(a),roll(a+vec2(1.,0.)),b.x),mix(roll(a+vec2(0.,1.)),roll(a+1.),b.x),b.y);
}
vec3 teak(vec2 uv){
	float board=floor(uv.y*6.);
	vec2 q=uv*vec2(5.,9.)+board*12.3;
	float knot=length((uv-vec2(.317,.384))*vec2(1.13,1.67));
	float grain=1.48*fuzz(q)+.37*fuzz(q*3.)+.31*exp(-knot*32.)+board*.53;
	float lines=fuzz(vec2(uv.x*9.,uv.y*381.+12.*grain));
	float pores=fuzz(q*67.);
	float streak=fuzz(vec2(q.x*3.,q.y*14.+grain*2.));
	float thin=fuzz(vec2(uv.x*22.,uv.y*868.+28.*grain));
	float grooves=(1.-smoothstep(.014,.083,abs(fract(uv.y*6.)-.5)));
	float light=.79+.16*(grain-board*.53)+.35*lines+.45*streak;
	vec3 wood_tone=vec3(.203,.124,.077)*light;
	wood_tone+=vec3(.14,.104,.069)*thin+.05*(pores-.56);
	wood_tone+=vec3(.15,.106,.062)*smoothstep(.83,.96,thin)*smoothstep(.41,.72,pores);
	vec2 p=vec2(1.49,1.07)*(uv-.5)+vec2(.402,.0);
	vec2 d=abs(p-letter.xy)-vec2(.145,.097);
	float shadow=1.-smoothstep(.001,.015+letter.z*.54,length(max(d,vec2(0.))));
	float soot=abs(length((p-vec2(.36,-.16))*vec2(1.,.91))-.059);
	float ring=(1.-smoothstep(0.,.006,soot))*(.44+.46*pores);
	float glow=exp(-length((uv-vec2(.673,.38))*vec2(3.1,2.3)));
	return wood_tone*vec3(1.,.94,.91)*(.41+.82*glow-.17*grooves)*(1.-.47*shadow-.22*ring);
}
void fragment(){
	vec2 uv=UV;
	vec3 pigment;
	if(pane){
		vec2 coords=vec2(uv.x*126.,uv.y*9.);
		float drift=roll(vec2(floor(coords.x),5.));
		coords.y-=seconds*(3.4+2.5*drift);
		vec2 bead=abs(fract(coords)-.5);
		float glint=(1.-smoothstep(.009,.061,bead.x))*(1.-smoothstep(.05,.49,bead.y))*smoothstep(.14,.91,drift);
		vec2 sky=vec2(.34+.56*uv.x,.12+.62*uv.y);
		pigment=texture(still,sky).rgb*vec3(.48,.66,.74);
		pigment+=vec3(.25,.34,.37)*glint+.029;
	} else if(wood) {
		pigment=teak(uv);
	} else {
		pigment=texture(still,vec2(.19+.09*uv.x,.019+.116*uv.y)).rgb*.51+vec3(.22,.227,.212)*(.78+.31*fuzz(uv*39.))+.037*(fuzz(uv*186.)-.5);
		pigment*=vec3(.29,.39,.48)+vec3(1.72,.89,.34)*exp(-length((uv-vec2(.65,.41))*vec2(5.,2.7)));
	}
	ALBEDO=pigment;
}
