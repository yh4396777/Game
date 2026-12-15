shader_type canvas_item;
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear;
uniform vec2 source;
uniform vec2 axis;
uniform float unit;
uniform float floor_plane;
uniform float air;
uniform float power;
void fragment() {
	vec3 base=textureLod(scene,SCREEN_UV,0.).rgb;
	vec2 q=(UV*vec2(1600.,900.)-source)/unit;
	float x=dot(q,axis),y=abs(dot(q,vec2(-axis.y,axis.x)));
	float radius=max(1.,x*.32+1.);
	float cone=(1.-smoothstep(.54,1.37,y/radius))*smoothstep(-1.,4.,x)*(1.-smoothstep(133.,315.,x));
	float falloff=1./(1.+max(0.,x)*.012);
	float clip_plane=(1.-smoothstep(floor_plane-4.,floor_plane+7.+18.*air,q.y))*smoothstep(-100.-80.*air,-83.-80.*air,q.y);
	float halo=exp(-length(q)*.095)+1.5*exp(-length(q)*.45);
	float hit=cone*(.35+.65*smoothstep(20.,105.,x));
	float mist=cone*(.075+.104*air)*falloff;
	float bounce=exp(-abs(q.y-floor_plane)*.21)*cone;
	vec3 lit=(base*2.9+.025)*hit+vec3(halo*.81+mist+bounce*.14);
	COLOR=vec4(base+(1.-base)*lit*vec3(.83,.93,1.)*power*clip_plane,1.);
}
