shader_type canvas_item;
render_mode unshaded;

uniform sampler2D city : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wharf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D west : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D east : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pier; // 相邻泊位间距、与起点距离、岸线宽度、落脚点在画面中的横坐标
uniform vec3 rig; // 各泊位右舷灯座在画面里的横坐标
uniform float waterline;
uniform vec2 boat;
uniform float clock;
uniform float horizon;
uniform float yaw;
uniform float speed;
uniform float weather;
uniform float night;

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(h12(i),h12(i+vec2(1,0)),f.x),
		mix(h12(i+vec2(0,1)),h12(i+vec2(1,1)),f.x),f.y);
}
float ripples(vec2 q,float t) {
	// 水纹取样在世界空间里，油门、横流和转舵不会带着天际线一起滑动。
	vec2 a=vec2(q.x*.56+q.y*.201,q.y*2.6-q.x*.43);
	float sw=noise(a+vec2(t*.26,t*.83));
	float r=noise(a*vec2(2.2,1.68)+vec2(-t*.5,-t*.63)+sw*.88);
	return mix(sw,r,.44);
}
// 三座栈桥一直在场。空隙只留拦船桩和垂缆，只有两盏灯之间有跳板。
vec4 quay(float slot,vec2 at) {
	if (at.x<0. || at.x>1.) {
		float gap=pier.x-pier.z;
		float f=at.x<0.?1.+at.x*pier.z/gap:(at.x-1.)*pier.z/gap;
		float section=fract(f*3.)-.5;
		float line=.712+.044*sin(abs(section)*3.14159);
		vec4 cable=vec4(.155,.132,.108,1.-smoothstep(.003,.009,abs(at.y-line)));
		if (at.y<.686 || abs(section)>.189) return cable;
		float u=.067+section*gap/(3.*pier.z);
		vec4 timber=texture(wharf,vec2(u,at.y));
		return timber*vec4(.68,.72,.81,1.);
	}
	if (slot<-.5) return texture(west,at);
	if (slot>.5) return texture(east,at);
	return texture(wharf,at);
}
void fragment() {
	vec2 px=UV*vec2(1600.,900.);
	float x=(px.x-800.)/875.;
	float y=px.y-horizon;
	float heading=atan(x)+yaw;
	float u=.485+.30*heading;
	float sunX=.657;
	float mist=clamp(.14+weather*.32+night*.10,0.,.73);
	vec2 skycoord=vec2(u,.856+min(y,0.)/725.);
	vec3 tint=mix(vec3(.90,.98,1.045),vec3(.41,.57,.74),night);
	vec3 sky=texture(city,skycoord).rgb*tint;
	vec3 col=sky;
	vec3 haze=mix(vec3(.44,.505,.56),vec3(.145,.214,.277),night);
	// 射线与一条固定岸线求交。斜靠时近端先放大，灯、桩脚和倒影共用这一水线。
	vec2 ray=mat2(vec2(cos(yaw),-sin(yaw)),vec2(sin(yaw),cos(yaw)))*vec2(x,1.);
	float pier_z=(pier.y-boat.y)/max(.0001,ray.y);
	float span=875.*pier.z/pier_z;
	float base=horizon+1840./pier_z;
	float world_x=boat.x+ray.x*pier_z;
	float slot=clamp(floor(world_x/pier.x+.5),-1.,1.);
	float across=(world_x-slot*pier.x)/pier.z+pier.w;
	vec2 uv=vec2(across,waterline+2.*(px.y-base)/span);
	bool on_pier=abs(world_x)<pier.x+16. && ray.y>.0;
	float sheen=0.;
	if (y>0.) {
		float depth=1840./max(1.,y);
		float t=clock*.78;
		vec2 q=ray*min(depth,210.)+boat;
		float lobe=smoothstep(6.,120.,y);
		float k=.5;
		float grad=0.;
		if (y>5.) {
			k=ripples(q,t);
			grad=k-ripples(q+vec2(.02,.074),t);
		}
		float wave=(k-.5)*smoothstep(5.,40.,y);
		float streak=wave*.045+grad*.07;
		float cut=clamp(y/370.,.0,1.);
		vec2 reflected=vec2(u+streak,.852-clamp(y*.0018+streak*2.0,.0,.71));
		vec3 refl=texture(city,reflected).rgb*tint;
		vec3 trough=mix(vec3(.17,.217,.247),vec3(.026,.074,.087),cut);
		col=mix(refl, trough*tint,.42+cut*.22)*(1.+wave*.64);
		col+=grad*lobe*vec3(.52,.59,.62);
		float gleam=exp(-abs(u-sunX+streak)*37.);
		sheen=gleam*pow(max(.0,1.4*abs(wave)+grad*1.03),3.)*(1.-night);
		col+=vec3(1.,.60,.29)*sheen;
		// 桩脚浸在水中。保留贴图底部的透明边，倒影从实际水线接起。
		if (px.y>base-2.0 && on_pier) {
			float wash=smoothstep(0.,38.,px.y-base);
			vec2 reflected_pier=vec2(across+streak*mix(62.,690.,wash)/span,waterline-(px.y-base)/(.45*span)+streak*wash*2.1);
			if (reflected_pier.y>.0 && reflected_pier.y<=1.) {
				vec4 dock=quay(slot,reflected_pier);
				col=mix(col,dock.rgb*vec3(.66,.76,.83),dock.a*(.53+.33*wave)*smoothstep(0.,.75,reflected_pier.y));
			}
			vec2 lights=abs(vec2(across*span+streak*620.)-span*vec2(.366,rig[int(slot)+1]));
			float amber=exp(-min(lights.x,lights.y)/min(30.,.05*span));
			col+=vec3(.77,.425,.116)*amber*max(.0,grad*4.0+.14)*smoothstep(0.,1.,span/780.);
			// 水面下只压暗桩脚的投影，不在空隙处画出一整条黑线。
			if (on_pier && uv.y<1.03) {
				float shadow=quay(slot,vec2(across,.93)).a;
				col*=1.-.48*shadow*(1.-smoothstep(.948,1.02,uv.y));
			}
		}
		float wake=abs(abs(px.x-800.)-1.46*y-64.-wave*58.);
		float crest=exp(-wake/28.)*smoothstep(125.,325.,y)*speed;
		col=mix(col,vec3(.55,.66,.69),clamp(crest*(.5+grad*3.),0.,.84));
	}
	if (on_pier && uv.y>=.0 && uv.y<=1.) {
		vec4 dock=quay(slot,uv);
		vec3 wharf_tint=mix(vec3(1.),vec3(.44,.53,.62),night*.48);
		col=mix(col,dock.rgb*wharf_tint,dock.a);
		mist*=1.-.88*dock.a*(1.-smoothstep(10.,67.,pier_z));
	}
	col=mix(col,haze,mist*exp(-abs(y)/108.));
	col*=1.-.30*dot(UV-.5,UV-.5);
	float grain=h12(floor(px)+floor(clock*9.))-.5;
	COLOR=vec4(col+grain*.015,1.);
}
