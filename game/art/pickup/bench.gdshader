shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D tooth : filter_linear_mipmap, repeat_enable;
uniform sampler2D quay : source_color, filter_linear_mipmap, repeat_disable;
uniform float seconds=0.;
uniform float live=1.;
uniform vec3 handset=vec3(1.,0.,1.);
varying vec2 place;
float hash(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
void vertex(){
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
float ripples(vec2 p){
	vec2 tile=floor(p);
	vec2 state=fract(p)-.5;
	float r=hash(tile);
	state+=.26*(vec2(hash(tile+3.),hash(tile-28.))-.5);
	float cycle=fract(.81*seconds+r*29.);
	float gap=abs(length(state)-cycle*.42);
	return (1.-smoothstep(.0,max(.011,fwidth(gap)*1.8),gap))*(1.-cycle)*step(.78,r);
}
void fragment(){
	vec2 p=place;
	vec3 paint=texture(tooth,p*vec2(.86,1.66)).rgb;
	vec3 grime=texture(tooth,p*vec2(2.06,7.76)).rgb;
	float wet=smoothstep(.19,.68,.59*paint.r+.41*grime.g);
	float marks=texture(tooth,p*vec2(.92,46.)).r;
	float splash=ripples(p*10.6);
	float scratch=smoothstep(.64,.86,marks);
	// 灯柱的碎影从场站一侧落向台沿，雨圈跟着铁皮上的落点走。
	vec2 uv=vec2(.25+.246*p.x,.582-.225*p.y);
	uv+=vec2(.013,.026)*((grime.r-.5)+.42*(marks-.5)+splash);
	vec3 image=texture(quay,clamp(uv,vec2(.008,.34),vec2(.488,.66))).rgb;
	float stripe=exp(-abs(p.x+.032+grime.r*.017)*9.);
	float glow=(stripe*.67+.22*exp(-abs(p.x-.36)*24.))*live;
	vec3 table=mix(vec3(.12,.147,.16),.76*image+.12,wet*.68)*(.73+.49*grime.g);
	table+=vec3(.46,.33,.17)*glow*(.28+.85*wet);
	table+=vec3(.32,.27,.19)*scratch+vec3(.34,.32,.27)*splash;
	float edge=min(.59-abs(p.x),.32-abs(p.y));
	table+=vec3(.26,.16,.07)*(1.-smoothstep(.001,.008,edge))*(.19+paint.g);
	vec2 delta=p-handset.xz;
	delta=mat2(vec2(.986,-.169),vec2(.169,.986))*delta;
	float contact=1.-smoothstep(.0,.025+handset.y*.41,length(max(abs(delta)-vec2(.093,.040),vec2(0.))));
	table*=1.-contact*.91*(1.-smoothstep(.0,.16,handset.y));
	float bleed=exp(-abs(delta.x+.031)*50.-abs(delta.y-.042)*13.)*live;
	table+=vec3(.06,.24,.22)*bleed*wet;
	ALBEDO=table;
}
