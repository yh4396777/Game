shader_type spatial;
render_mode unshaded;
uniform sampler2D tooth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform vec3 drive;
uniform vec3 watcher;
uniform float seconds=0.;
uniform float afterglow=0.;
varying vec2 ground;

void vertex(){ ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
float puddle(vec2 p){
	vec2 cell=floor(p);
	float random=fract(52.98*fract(dot(cell,vec2(.06711056,.00583715))));
	vec2 offset=fract(p)-.5+.24*vec2(cos(random*27.),sin(random*11.));
	float time=fract(seconds*.97+29.*random);
	float width=max(.014,fwidth(length(offset))*.69);
	float ring=1.-smoothstep(.0,width,abs(length(offset)-time*.33));
	return ring*(1.-time)*step(.77,random);
}
void fragment(){
	vec2 p=ground;
	vec3 base=texture(tooth,p*vec2(.18,.21)).rgb;
	vec3 grit=texture(tooth,p*vec2(1.41,1.23)).rgb;
	float water=smoothstep(.15,.75,.63*base.r+.37*grit.r);
	float puddles=puddle(p*2.17);
	float depth=length(VERTEX);
	vec2 screen=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	float streak=texture(tooth,p*vec2(1.88,.37)).r-.5;
	vec2 ripple=vec2(.003*streak,.038*(grit.r-.42)+.036*puddles);
	float shimmer=.68+.32*water;
	vec3 image=texture(reflection,screen+ripple).rgb;
	vec3 road=vec3(.098,.123,.139)*(.72+.63*base.r+.36*grit.r);
	// 水泥板缝、两侧被磨掉的漆带和轮迹固定在码头的坐标里。
	vec2 line=abs(fract(p/vec2(3.72,2.12)+.5)-.5);
	road*=.67+.33*smoothstep(.0003,.007,min(line.x,line.y));
	float verge=abs(p.y);
	float stripe=(1.-smoothstep(.03,.062,abs(verge-2.16)))*smoothstep(.12,.41,grit.r);
	stripe+=step(.37,fract(p.x*.69))*(1.-smoothstep(.046,.053,abs(verge-2.38)))*smoothstep(.18,.45,base.r);
	road+=vec3(.37,.26,.109)*stripe;
	road*=.73+.27*smoothstep(.076,.30,abs(verge-1.06));
	float dark=1.-smoothstep(.02,.56,length(max(abs(p-vec2(drive.x,0.))-vec2(3.27,1.16),vec2(0.))));
	road=mix(road,image,.29+.31*water)*(.96-.74*dark);
	float wheel=min(abs(p.x-drive.x+2.46),min(abs(p.x-drive.x+1.06),abs(p.x-drive.x-2.19)));
	road*=1.-.86*exp(-14.*(wheel*wheel+pow(abs(verge-1.1),2.)));
	float boot=length((p-watcher.xz)*vec2(1.31,.96));
	road*=.37+.63*smoothstep(.07,.47,boot);
	float behind=max(0.,drive.x-p.x-3.1);
	float ahead=max(0.,p.x-drive.x-3.42);
	float head=exp(-ahead*.117-abs(verge-.91)*1.48)*smoothstep(.04,1.43,ahead);
	float stop=exp(-behind*.423-abs(verge-.98)*3.7)*smoothstep(.01,1.38,behind);
	road+=vec3(.92,.76,.43)*head*(.34+.77*water)*drive.y;
	road+=vec3(.84,.096,.045)*stop*(.36+.92*water)*drive.z;
	float tracks=exp(-.102*abs(p.x+.58)-abs(verge-1.04)*3.1);
	road+=vec3(.84,.111,.052)*tracks*afterglow*(.36+.66*water);
	road+=vec3(.17,.25,.28)*puddles;
	ALBEDO=mix(road*shimmer,vec3(.085,.166,.196),smoothstep(12.,50.,depth));
}
