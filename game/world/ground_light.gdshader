shader_type canvas_item;
render_mode unshaded;

uniform vec4 bones[11];
uniform vec4 soles[4];
uniform float weight;
uniform float reach;
uniform vec4 shade;
uniform int surface;
uniform float film;
uniform sampler2D people : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec4 sample_uv;
uniform vec3 weather;
varying vec2 plane;

void vertex(){
	plane=VERTEX;
}

float hash(vec2 p){
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float grain(vec2 p){
	vec2 a=floor(p), b=fract(p);
	b=b*b*(3.-2.*b);
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
		mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}

float sole_contact(vec2 p){
	float coverage=0.;
	for(int i=0;i<4;i+=2){
		vec2 scale=vec2(1.,.52)*shade.x;
		vec2 a=(p-soles[i].xy)/scale;
		vec2 b=(soles[i+1].xy-soles[i].xy)/scale;
		float t=clamp(dot(a,b)/max(dot(b,b),.001),0.,1.);
		float pressure=mix(soles[i].z,soles[i+1].z,t);
		float cover=1.-smoothstep(.91,6.6-2.55*pressure,length(a-b*t));
		coverage=max(coverage,pressure*cover);
	}
	// 阴雨路面的湿反光需要被鞋底压住，抬脚仍由各自的压力衰减。
	return .85*weight*coverage;
}

float shadow(vec2 p){
	// 骨段在地面的投影，鞋尖较实，肩颈和手臂的半影扩散。
	vec2 stretch=vec2(1.,.24);
	float d=1.;
	for(int i=0;i<11;i++){
		vec2 a=(p-bones[i].xy)/stretch;
		vec2 b=(bones[i].zw-bones[i].xy)/stretch;
		float t=clamp(dot(a,b)/max(dot(b,b),.00001),0.,1.);
		float far_end=clamp(mix(bones[i].y,bones[i].w,t)/(108.*shade.x*shade.y),0.,1.);
		float size=i==5?11.5:(i==4||i==6?8.:(i<4?4.7:3.2));
		float penumbra=3.6+far_end*9.;
		float gap=length(a-b*t)/shade.x-size;
		float occlusion=(1.-smoothstep(-penumbra*.57,penumbra,gap))*(1.-far_end*.48);
		d=min(d,1.-occlusion);
	}
	// 地面吃色沿木纹断开，压痕与路面一起移动，抬脚时不留下贴在鞋跟上的黑边。
	float tooth=grain((p+origin)*vec2(.14,.75));
	float wash=(1.-d)*(1.12+.28*(tooth-.5));
	return min(.86,wash*shade.z);
}

vec4 reflection(vec2 p){
	vec2 q=p+origin;
	float height=p.y/reach;
	float rain=weather.z;
	// 石缝不随角色一起滑动。木栈道的纹理沿木纹延伸，灯下的水膜破碎程度随雨量变化。
	float cracks=grain(q*vec2(.048,surface==1?.78:.28));
	float puddle=grain(q*vec2(.016,.087));
	float wet=smoothstep(.12,.86,film+.58*(puddle-.52)+.31*(cracks-.5));
	float wave=grain(vec2(q.x*.09-weather.x*weather.y*2.,q.y*.61+weather.x*.98));
	float rough=(1.-wet)*.94+.35*rain+.19;
	float ripple=(wave-.5)*rough*(.85+9.*height);
	vec2 offset=vec2(p.x+ripple+weather.y*height*4.,-height*112.+(cracks-.5)*rough*5.);
	vec2 uv=(sample_uv.xy+offset)*sample_uv.zw;
	vec2 dx=vec2((.42+3.8*height)*rough*sample_uv.z,0.);
	vec4 c=texture(people,uv)*.50+.25*(texture(people,uv-dx)+texture(people,uv+dx));
	float inside=step(.001,uv.x)*step(uv.x,.999)*step(.001,uv.y);
	float coverage=wet*(.34+.42*cracks)*(1.-smoothstep(.36,1.,height))*inside;
	coverage*=1.-smoothstep(31.,46.,abs(p.x));
	return vec4(c.rgb*vec3(.74,.86,.92),c.a*coverage);
}

void fragment(){
	float a=sole_contact(plane);
	if(shade.z>0. && plane.y<shade.w){
		a+=(1.-a)*shadow(plane)*(1.-smoothstep(.72,1.,plane.y/shade.w));
	}
	vec4 c=vec4(0.);
	if(film>.012 && plane.y>0. && plane.y<reach) c=reflection(plane);
	float opacity=a+c.a*(1.-a);
	COLOR=vec4(mix(vec3(.012,.025,.038),c.rgb,c.a*(1.-a)/max(.0001,opacity)),opacity);
}
