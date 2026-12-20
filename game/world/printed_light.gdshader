shader_type canvas_item;
render_mode unshaded;
uniform sampler2D behind:hint_screen_texture,repeat_disable,filter_linear;
uniform bool open_air=false;
uniform float day=1.;
uniform float shaft=450.;
uniform float clock;
uniform float squall;
uniform float lamp;
uniform vec2 focus;
varying vec2 at;
void vertex(){at=VERTEX;}
float fibre(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment(){
	vec3 paper=texture(behind,SCREEN_UV).rgb;
	float value=dot(paper,vec3(.26,.62,.12));
	vec2 p=at;
	float h=mod(765.-p.y,150.);
	float foot=p.y+h;
	float wall=smoothstep(208.,237.,p.x)*(1.-smoothstep(1288.,1324.,p.x))*step(164.,p.y)*step(p.y,766.);
	float height=smoothstep(0.,7.,h)*(1.-smoothstep(114.,149.,h));
	float active_floor=1.-smoothstep(65.,152.,abs(foot-focus.y));
	float pool=exp(-pow(abs((p.x-shaft+.54*(h-74.))/152.),2.));
	float lower=exp(-pow(abs((p.x-704.+h*.31)/160.),2.));
	float local=mix(lower,pool,step(585.,foot)*step(foot,645.));
	float screen=1.-smoothstep(.30,.88,length((SCREEN_UV-.5)*vec2(1.,1.15)));
	float sun=(.77+.23*day)*(1.-.23*squall);
	float beam=local*wall*height*sun;
	float detail=fibre(floor(p*1.72))-.5;
	float tooth=fibre(floor(p*vec2(.46,2.4)))-.5;
	float tone=clamp(value+.016*tooth,0.,1.);
	float press=mix(tone,smoothstep(.03,.97,tone),.39);
	vec3 ink=mix(vec3(.025,.041,.059),vec3(.14,.168,.18),smoothstep(.0,.23,press));
	vec3 bounced=mix(ink,vec3(.88,.809,.71),smoothstep(.09,.80,press));
	vec3 paint=mix(paper,bounced,.24);
	float weight=open_air?.28:wall;
	float relief=weight*screen*(.24+.45*day+active_floor*.42);
	paint*=.90+relief*(.75-.70*tone);
	if(open_air){
		paint*=1.+.19*screen+.15*day;
		paint+=vec3(.045,.037,.026)*screen*day*sqrt(tone);
	}else{
		float gather=(.64+.36*active_floor)*(1.-lamp*.24);
		paint+=vec3(.99,.847,.64)*(.13+.24*sqrt(tone))*beam*gather*(1.-tone);
		paint+=vec3(.09,.088,.075)*active_floor*wall*height*screen*sqrt(tone);
		vec2 pt=p+vec2(2.1*clock,-.8*clock);
		float dust=fibre(floor(pt/9.));
		float speck=1.-smoothstep(.001,.068,length(fract(pt/9.)-vec2(dust,fract(53.3*dust))));
		paint+=vec3(1.,.9,.73)*step(.89,dust)*speck*beam*.5;
	}
	paint+=(detail*.038+tooth*.021)*smoothstep(.02,.21,tone);
	COLOR=vec4(clamp(paint,0.,1.),1.);
}
