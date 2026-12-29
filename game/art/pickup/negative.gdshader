shader_type canvas_item;
render_mode unshaded;
uniform float exposure=1.0;
uniform float ink=1.0;
uniform float black=0.0;
uniform float flare=0.0;
uniform float search=-3.;
uniform float impact=-2.;
uniform sampler2D tin_plate : source_color, filter_linear, repeat_disable;
uniform float grain_frame=0.0;
float noise(vec2 p){
	return fract(52.982*fract(dot(p, vec2(.06711056,.00583715))));
}
float value(vec3 v){return dot(v,vec3(.26,.64,.1));}
// 罐沿内约十五厘米宽。坐标按原画的水面标定，水平方向是半径，纵向是透视压缩的深度。
vec3 droplet(vec3 bg,vec2 uv,vec2 offset,vec2 size){
	vec2 q=offset/size;
	float radius=length(q);
	if(radius<1.08){
		vec3 n=vec3(q,sqrt(max(0.,1.-radius*radius)));
		vec3 under=texture(tin_plate,uv-.009*n.xy).rgb;
		float edge=pow(1.-n.z,2.);
		float key=max(0.,dot(n,normalize(vec3(-.5,.53,.7))));
		vec3 bead=under*.46+vec3(.18,.28,.34)*edge;
		bead+=vec3(.98,.79,.48)*(smoothstep(.602,.968,radius)*.61+pow(key,31.));
		bead+=vec3(.44,.51,.55)*smoothstep(.47,.95,q.y);
		bg=mix(bg,bead,1.-smoothstep(.94,1.06,radius));
	}
	return bg;
}
vec3 tin(vec3 bg,vec2 uv,vec2 p){
	if(impact<0.){
		float fall=clamp(1.+impact/.34,0.,1.);
		float y=-108.+108.*fall*fall;
		return droplet(bg,uv,p-vec2(.0,y),vec2(5.3,6.4+1.5*fall));
	}
	float t=impact;
	vec2 plane=vec2(p.x,p.y*6.75);
	float r=length(plane);
	float wake=r-121.*t;
	float ring=exp(-abs(wake)*.061)*(.24+.76*exp(-1.97*t));
	float raindrop=sin(.57*wake+.009*r);
	float inside=smoothstep(-21.,-9.,p.y)*(1.-smoothstep(7.,11.,p.y));
	bg+=vec3(.54,.66,.71)*ring*inside*max(0.,raindrop);
	bg*=1.-.36*ring*inside*max(0.,-raindrop);
	if(t<.46 && abs(p.x)<96. && p.y> -75. && p.y<16.){
		// 雨滴撞开一圈薄水冠，每粒小水珠都有自己的离水速度和落点。
		float a=clamp(t/.187,0.,1.);
		float h=21.*4.*a*(1.-a);
		float rim=abs(p.x)/(7.+31.*a);
		float line=p.y+h*(.33+.67*pow(min(1.08,rim),2.7))+.86*sin(p.x*.57);
		if(rim<1. && h>.1){
			float glint=exp(-abs(line)*1.32)+.51*exp(-abs(line+2.7));
			bg+=vec3(.75,.66,.48)*glint;
			bg+=vec3(.11,.14,.17)*smoothstep(-1.,1.,line)*(1.-smoothstep(-1.,1.,p.y));
		}
		for(int i=0;i<15;i++){
			float angle=float(i)*2.39996;
			float seed=noise(vec2(float(i),17.));
			float speed=233.+seed*279.;
			float d=(91.+136.*seed)*t;
			vec2 pos=vec2(cos(angle)*d,sin(angle)*d*.112-t*(speed-1270.*t));
			if(pos.y<=7.){
				bg=droplet(bg,uv,p-pos,vec2(1.+seed*1.35,1.1+seed*1.72));
			}
		}
	}
	return bg;
}
void fragment(){
	vec2 p=UV;
	vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x*1.24,0.);
	vec2 dy=vec2(0.,TEXTURE_PIXEL_SIZE.y*1.27);
	vec3 original=texture(TEXTURE,p).rgb;
	if(impact>=-.46) original=tin(original,p,p/TEXTURE_PIXEL_SIZE-vec2(384.,837.));
	vec3 col=original*exposure;
	float edge=abs(value(texture(TEXTURE,p+dx).rgb-texture(TEXTURE,p-dx).rgb))+abs(value(texture(TEXTURE,p+dy).rgb-texture(TEXTURE,p-dy).rgb));
	float grain=noise(floor(FRAGCOORD.xy)+grain_frame);
	float key=value(col);
	float plate=smoothstep(-.07,1.11,key);
		vec3 paper=mix(vec3(.022,.043,.058),vec3(.373,.47,.478),smoothstep(.03,.49,plate));
	paper=mix(paper,vec3(.94,.889,.746),smoothstep(.44,1.,plate));
	paper+=.71*(col-value(col));
	vec3 result=mix(col,paper,ink*.31);
	result*=1.-.14*smoothstep(.19,.68,edge)*ink;
	if(search>-.92){
		float k=SCREEN_UV.x+.145*SCREEN_UV.y-search;
		float veil=exp(-k*k*36.)*(1.-smoothstep(.24,.89,SCREEN_UV.y));
		float blade=exp(-k*k*289.);
		result+=(vec3(.24,.33,.37)*veil+vec3(.096,.105,.103)*blade)*(.91+grain*.13);
	}
	result+=.009*(grain-.5);
	result+=vec3(.8,.84,.66)*flare;
	result*=1.-.17*pow(length((SCREEN_UV-.5)*vec2(1.55,1.88)),2.);
	COLOR=vec4(mix(result,vec3(.007,.013,.02),black),1.);
}
