shader_type spatial;
render_mode unshaded,cull_disabled;

uniform sampler2D plate : source_color, filter_linear_mipmap;
uniform sampler2D cloth : source_color, filter_linear_mipmap;
uniform vec3 ambient;
uniform vec3 key;
uniform vec3 lamp;
uniform vec3 paint : source_color;
uniform float metal;
uniform float lit;
varying vec3 local;

void vertex() {
	local=VERTEX;
}

void fragment() {
	vec3 n=normalize(NORMAL);
	vec3 r=lamp-VERTEX;
	vec3 l=normalize(r);
	float damp=.73/(1.+dot(r,r)*.93);
	float shine=pow(max(dot(n,normalize(l+VIEW)),0.),14.);
	float grain=fract(sin(dot(floor(local*1.8),vec3(5.1,19.8,7.2)))*387.9);
	float seam=smoothstep(.57,.93,1.-abs(dot(n,VIEW)));
	vec3 base=paint*(ambient*(.54+.26*n.y)+key*(.17+max(0.,dot(n,l)))*damp);
	base+=metal*(key*.39*shine*damp+seam*ambient*.13);
	// 从旧铁板中部取漆裂和锈斑，采样固定在每块实体的局部坐标上。
	vec2 p=local.xy+vec2(local.z*.41,local.z*.67);
	vec2 uv=abs(fract(p/96.+.25)-.5);
	vec3 stock=texture(plate,vec2(.634,.635)+uv*vec2(.41,.38)).rgb;
	vec3 weave=texture(cloth,vec2(.038,.038)+uv*vec2(.71,.67)).rgb;
	vec3 patina=mix(weave,stock,metal);
	base*=clamp(.37+patina*1.76,.45,1.27)*(.84+.24*grain);
	base+=metal*patina*.11+metal*vec3(.11,.043,.018)*smoothstep(.083,.18,stock.r-stock.b);
	base*=.67+.33*smoothstep(-52.,0.,local.y);
	ALBEDO=mix(base,key,lit);
}
