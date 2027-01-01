shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear;
uniform vec2 source;
uniform vec4 frame=vec4(0.,0.,1600.,900.);
uniform vec2 axis;
uniform float unit;
uniform float floor_plane;
uniform float air;
uniform float power;
uniform vec2 walls=vec2(-9999.,9999.);
uniform float ceiling=-300.;
uniform float night=0.;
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
	if (night>.5) {
		// 灯芯照向前方。外围散光留在靠近灯筒的雨雾里，远处靠受光表面的花纹辨物。
		float core=(1.-smoothstep(.08,.82,y/radius))*smoothstep(6.,59.,x)*(1.-smoothstep(136.,293.,x));
		hit=hit*.66+core*.68;
		mist*=mix(.41,.67,air);
		bounce=exp(-abs(q.y-floor_plane)*.28)*hit;
		clip_plane=smoothstep(ceiling,ceiling+6.,q.y)*(1.-smoothstep(floor_plane-2.,floor_plane+6.+6.*air,q.y));
		clip_plane*=smoothstep(walls.x-3.,walls.x+4.,q.x)*(1.-smoothstep(walls.y-4.,walls.y+3.,q.x));
	}
	// 反射依赖表面自身的明暗。避免把暗格、锁芯和窗框刷成同一块白色。
	vec3 reflected=base*mix(2.03,2.91,night)*hit;
	vec3 lit=reflected/(1.+reflected)+vec3(mix(.026,.015,night)*hit+mist+bounce*.09);
	lit=mix(lit,vec3(1.),1.-exp(-halo*mix(1.04,.79,night)));
	COLOR=vec4(base+(1.-base)*lit*vec3(.88,.95,1.)*power*clip_plane,1.);
}
