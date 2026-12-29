shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 pigment : source_color;
uniform sampler2D tooth : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float surface=0.;
uniform float intensity=1.;
varying vec3 point;
varying vec3 axis;
varying vec3 scene;
void vertex(){
	point=VERTEX;
	scene=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=abs(NORMAL);
}
float fleck(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float streaks(vec2 p){
	vec2 grid=floor(p);
	vec2 q=fract(p)-.5;
	float seed=fleck(grid);
	q.x-=.32*sin(seed*79.);
	float path=abs(q.x-.021*sin(q.y*12.));
	float fall=smoothstep(-.38,-.21,q.y)*(1.-smoothstep(.14,.45,q.y));
	return (1.-smoothstep(.009,.041,path))*fall*step(.79,seed);
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	vec3 dir=(INV_VIEW_MATRIX*vec4(n,0.)).xyz;
	float depth=length(VERTEX);
	vec2 plane=axis.y>max(axis.x,axis.z)?point.xz:(axis.x>axis.z?point.zy:point.xy);
	vec3 wear=texture(tooth,plane*vec2(.22,.24)).rgb;
	vec3 rub=texture(tooth,plane*vec2(1.98,2.61)).rgb;
	float wet=texture(tooth,plane*vec2(5.73,.32)).r;
	float stain=smoothstep(.289,.624,wear.r*.72+.28*wet);
	float chip=smoothstep(.81,.92,rub.r*.73+.27*wet);
	float film=streaks(plane*vec2(21.,1.73))*(1.-smoothstep(.003,.021,length(fwidth(plane))));
	float dust=1.-smoothstep(.28,1.59,point.y+.091*wear.r-.042*rub.r);
	float edge=1.-abs(dot(n,VIEW));
	float key=dot(dir,normalize(vec3(.42,.83,-.51)));
	float bounce=dot(dir,normalize(vec3(-.72,.55,.53)));
	vec3 cool=vec3(.43,.67,.79)*(.27+.68*smoothstep(-.17,.35,key));
	vec3 amber=vec3(.84,.65,.42)*(.13+.52*smoothstep(.23,.47,bounce));
	vec3 col=pigment*(cool+amber)*(.787+.31*stain+.39*(rub.r-.45));
	float bevel=smoothstep(.048,.50,abs(dir.y))*(1.-smoothstep(.86,.99,abs(dir.y)));
	float scratch=pow(max(0.,dot(n,normalize(VIEW+vec3(-.41,.87,-.21)))),17.);
	col+=vec3(.28,.356,.37)*(.17*edge+.4*bevel+.39*scratch)*(.47+.8*wear.r);
	float peeled=smoothstep(.712,.892,.54*wear.r+.29*rub.r+.17*wet+.15*bevel+.084*dust);
	float rust=1.-smoothstep(.114,.293,.42*wet+.33*wear.r+.25*rub.r-.077*bevel);
	vec3 metal=vec3(.126,.111,.086)*(.65+.74*rub.r);
	col=mix(col,metal,.54*peeled);
	col+=vec3(.338,.238,.111)*(chip+.39*peeled*bevel);
	col=mix(col,vec3(.181,.09,.044)*(.82+.66*rub.r),.34*rust);
	col+=vec3(.106,.134,.148)*bevel*smoothstep(.344,.689,rub.r);
	col+=vec3(.074,.079,.083)*smoothstep(.727,.841,texture(tooth,plane*vec2(.83,18.79)).r);
	col*=1.-.29*dust*stain-.36*film;
	col+=vec3(.066,.088,.096)*film*scratch;
	if(surface==1.){
		// 一层深色夹胶玻璃，映出港口天窗和斜穿的桁架。
		vec3 ray=reflect(-normalize(CAMERA_POSITION_WORLD-scene),dir);
		vec2 look=scene.xz+max(.01,5.97-scene.y)*ray.xz/max(.002,ray.y);
		float lit=smoothstep(-.12,.51,ray.y);
		float joist=abs(fract(look.x/6.61+.5)-.5);
		float spar=abs(fract((look.y+2.43)*.82)-.5);
		lit*=mix(.43,1.,smoothstep(.024,.053,joist));
		lit*=mix(.74,1.,smoothstep(.012,.041,spar));
		float mark=abs(length((plane-vec2(.392,1.721))*vec2(1.,1.31))-.84);
		float frost=smoothstep(.001,.041,mark);
		col=col*.16+vec3(.022,.052,.063)+vec3(.08,.179,.21)*lit*(.52+.27*frost+.21*wear.r);
		col+=vec3(.104,.19,.22)*film;
		col+=vec3(.079,.148,.168)*pow(edge,2.);
	} else if(surface==2.){
		col=pigment*intensity*(.81+.34*wear.r);
	} else if(surface==3.){
		col=pigment*(.36+.16*stain)+col*.21;
	} else if(surface==4.){
		col=pigment*(.47+.34*wear.r)+vec3(.067,.047,.029)*stain;
		col*=.82+.29*rub.r;
	}
	float damp=1.-smoothstep(.62,.995,edge)*.53;
	col*=surface==2.?1.:damp;
	float fog=smoothstep(4.,48.,depth)*.91;
	if(surface==2.) fog*=.53;
	col=mix(col,vec3(.09,.174,.204),fog);
	col*=.06+.94*smoothstep(.44,1.22,depth);
	ALBEDO=col;
}
