shader_type canvas_item;
uniform int room;
uniform vec3 lamps;
uniform vec3 height;
uniform vec4 weather;
uniform float clock;
uniform float dusk;
uniform float power;
uniform vec3 torch;

float spot(vec2 p, vec2 radius) {
	vec2 uv=p/radius;
	return max(0.,1.-dot(uv,uv));
}
float pane(vec2 p) {
	if (room==0) return float(p.x>255. && p.x<1340. && p.y<451.);
	if (room==1) return float(p.x<208. && p.y<425.);
	return float(p.y<204. && (p.x<190. || (p.x>336. && p.x<1290.) || p.x>1430.));
}
void fragment() {
	vec2 p=UV*vec2(1824.,1026.)-vec2(112.,88.);
	vec3 c=texture(TEXTURE,UV).rgb;
	float glass=pane(p)*smoothstep(.19,.44,c.b)*smoothstep(-.04,.09,c.b-c.r);
	float haze=1.-weather.z;
	float sun=(1.-.37*weather.x-.18*haze)*(1.-.68*dusk);
	float warm=0.;
	float bulb=0.;
	float reflection=0.;
	for (int i=0;i<3;i++) {
		vec2 d=p-vec2(lamps[i],height[i]);
		bulb+=spot(d,vec2(60.,44.));
		warm+=spot(d-vec2(0.,159.),vec2(239.+.25*d.y,255.))*smoothstep(-19.,25.,d.y);
		reflection+=spot(vec2(d.x,p.y-739.),vec2(135.,117.));
	}
	float work=0.;
	if(room==1) {
		work=power*spot(p-vec2(906.,361.),vec2(601.,261.));
		// 蒸汽在底图上已有浅色烟迹，停机时压低这道灰白高光。
		c*=1.-.63*(1.-power)*spot(p-vec2(1357.,50.),vec2(137.,137.))*smoothstep(.12,.26,c.b);
	}
	float copper=smoothstep(.025,.26,c.r-c.b);
	vec3 base=mix(vec3(dot(c,vec3(.22,.69,.09))),c,.68);
	vec3 ambient=mix(vec3(.43,.535,.67),vec3(.92,.96,1.),sun);
	vec3 local=vec3(.98,.90,.82)*(.76+.12*work);
	vec3 paint=base*mix(ambient,local,max(copper,.89*bulb));
	paint+=base*vec3(.19,.135,.075)*(warm+.33*work+reflection*(.63+.54*weather.y));
	paint+=vec3(.22,.14,.07)*bulb*smoothstep(.28,.81,c.r);
	if(glass>0.) {
		vec2 g=vec2((p.x-.19*weather.w*p.y)*.042,p.y*.014);
		float phase=fract(sin(floor(g.x)*13.752)*156.11);
		g.y-=clock*(1.9+phase*1.2)+phase*15.;
		float streak=spot(fract(g)-vec2(.15+phase*.7,.5),vec2(.044,.139));
		paint+=glass*vec3(.68,.83,.98)*(.066*sun+.084*haze+.23*weather.x*streak);
	}
	if (torch.z!=0.) {
		vec2 v=p-torch.xy;
		float x=v.x*torch.z;
		float cone=1.-smoothstep(3.,14.+.32*max(x,0.),abs(v.y-.14*x));
		paint+=cone*smoothstep(2.,61.,x)*(1.-smoothstep(120.,590.,x))*(.085+base*.62);
	}
	COLOR=vec4(paint,1.);
}
