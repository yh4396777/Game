shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://world/anatomy.gdshaderinc"

uniform vec3 skylight=vec3(.6,.7,.8);
uniform vec3 lamp=vec3(.84,.67,.47);
uniform float offset=.58;
uniform vec4 window_light=vec4(0.);
uniform vec3 relief=vec3(0.);
uniform float wet=0.;
uniform vec3 performance=vec3(0.);
uniform vec2 glance=vec2(0.);
varying vec3 local;

// 眉弓和眼珠在同一张头模上。台面反光照到下颌，头发的湿亮只留在外缘。
void vertex(){
	float worry=performance.z;
	float chin=1.-smoothstep(4.,22.,VERTEX.y);
	float front=1.-smoothstep(-20.,-8.,VERTEX.x);
	if(abs(UV.x-4.)<.1){
		float angle=band(VERTEX.y,41.,5.)*front;
		VERTEX.y+=angle*worry*(2.3-.17*abs(VERTEX.z));
		VERTEX.x-=front*(1.18*chin+.52*band(VERTEX.y,26.,4.));
		VERTEX.z*=1.+.045*chin;
		float throat=band(VERTEX.y,1.,12.)*band(VERTEX.z,0.,9.)*front;
		VERTEX.xy+=vec2(-1.2,1.7)*throat*performance.y;
	}
	if(abs(UV.x-5.)<.1){
		VERTEX.y-=.37*performance.x;
	}
	VERTEX=articulate(VERTEX,UV,NORMAL);
	local=VERTEX;
}

void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	float rim=pow(1.-max(0.,dot(n,VIEW)),2.);
	vec3 key=normalize(vec3(offset,.67,.48));
	float toward=dot(n,key);
	float soft=max(.165,fwidth(toward)*.82);
	float shape=mix(.5+.5*toward,.28*smoothstep(-.19-soft,-.02+soft,toward)+.72*smoothstep(.28-soft,.39+soft,toward),.59);
	float side=dot(n,normalize(vec3(-.92,.44,-.36)));
	float lip=smoothstep(.12,.71,rim);
	vec3 dye=pigment(local,UV);
	vec3 base;
	if(UV.x>7.5){
		base=dye*(skylight*.94+lamp*.67*shape);
		base+=vec3(.094,.119,.141)*smoothstep(.1,.78,n.y)*(.36+.42*lip);
	} else if(UV.x>4.5 && UV.x<5.5){
		vec2 pupil=vec2(local.z-sign(local.z)*8.13,local.y-35.6)+glance;
		float radius=length(pupil);
		float iris=1.-smoothstep(1.83,2.055,radius);
		vec3 brown=mix(vec3(.205,.116,.058),vec3(.026,.021,.018),smoothstep(1.26,1.93,radius));
		base=mix(vec3(.739,.681,.576),brown,iris);
		base=mix(base,vec3(.015,.014,.022),1.-smoothstep(.72,.94,radius));
		base*=skylight*.54+lamp*shape*.54;
		base*=1.-.49*smoothstep(.22,1.92,pupil.y);
		float dot1=1.-smoothstep(.10,.36,length(pupil-vec2(.66,.59)));
		float dot2=1.-smoothstep(.06,.19,length(pupil+vec2(.83,.56)));
		base+=vec3(.84,.833,.69)*(dot1+.71*dot2)*(1.-blink);
	} else {
		float front=1.-smoothstep(-22.,-6.,local.x);
		float jaw=front*band(local.y,14.,10.)*band(abs(local.z),12.,10.);
		float cheek=front*band(local.y,28.,6.)*band(abs(local.z),11.,6.);
		float socket=front*band(local.y,33.,4.)*band(abs(local.z),9.,7.);
		float temple=band(local.x,-11.,15.)*band(local.y,37.,11.);
		float hairline=smoothstep(43.+4.*front,55.+2.*front,local.y)+.64*temple;
		float lip_tint=band(local.y,15.6-2.*utterance,1.7)*front*band(abs(local.z),3.,7.);
		dye+=vec3(.077,.017,.008)*cheek-vec3(.056,.044,.031)*socket;
		dye*=1.-.095*jaw-.19*hairline;
		dye*=vec3(1.,1.-.17*lip_tint,1.-.2*lip_tint);
		float shade=.57*shape+.43*smoothstep(-.31,.83,toward);
		base=dye*(skylight*(.28+.065*n.y)+lamp*(.089+1.08*shade));
		base+=vec3(.051,.068,.079)*shade*shade;
		base+=vec3(.023,.052,.055)*max(.0,-n.y)*shade;
		float rain=pow(max(.0,dot(n,normalize(key+VIEW))),39.);
		base+=vec3(.13,.108,.092)*rain*(.39+.44*wet);
	}
	base+=window_light.xyz*max(side,.0)*(.14+.63*lip);
	base*=1.-.26*lip*(1.-shape);
	base+=vec3(.16,.23,.26)*lip*smoothstep(-.21,.54,n.y)*max(0.,n.y-.41*n.x);
	ALBEDO=base;
}
