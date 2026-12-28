shader_type canvas_item;
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear;
uniform vec2 source;
uniform vec4 frame=vec4(0.,0.,1600.,900.);
uniform vec2 axis;
uniform float unit;
uniform float floor_plane;
uniform float air;
uniform float power;
void fragment() {
	vec3 base=textureLod(scene,SCREEN_UV,0.).rgb;
	vec2 q=(UV*frame.zw+frame.xy-source)/unit;
	float x=dot(q,axis),y=abs(dot(q,vec2(-axis.y,axis.x)));
	float radius=max(1.,x*.32+1.);
	float cone=(1.-smoothstep(.10,1.46,y/radius))*smoothstep(-1.,4.,x)*(1.-smoothstep(103.,315.,x));
	float falloff=1./(1.+max(0.,x)*.012);
	float clip_plane=(1.-smoothstep(floor_plane-4.,floor_plane+7.+18.*air,q.y))*smoothstep(-100.-80.*air,-83.-80.*air,q.y);
	float halo=exp(-length(q)*.095)+1.5*exp(-length(q)*.45);
	float hit=cone*(.35+.65*smoothstep(20.,105.,x));
	float mist=cone*(.058+.079*air)*falloff;
	float bounce=exp(-abs(q.y-floor_plane)*.21)*cone;
	// 保留明窗、镜面和铜件的纹理，越亮的底色留给手电的余量越少。
	vec3 reflected=base*2.03*hit;
	vec3 lit=reflected/(1.+reflected)+vec3(.026*hit+mist+bounce*.09);
	lit=mix(lit,vec3(1.),1.-exp(-halo*1.04));
	COLOR=vec4(base+(1.-base)*lit*vec3(.88,.95,1.)*power*clip_plane,1.);
}
