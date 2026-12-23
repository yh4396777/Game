shader_type spatial;
render_mode blend_mix, cull_back;
uniform vec4 tint : source_color;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float opacity;
varying vec3 local;
void vertex(){
	local=VERTEX;
}
void fragment(){
	vec3 ray=reflect(-VIEW,NORMAL);
	float edge=pow(clamp(1.-dot(VIEW,NORMAL),0.,1.),2.3);
	float marks=texture(patina,vec2(UV.y*5.,local.y*.95)).r;
	float strip=smoothstep(.86,.96,dot(ray,normalize(vec3(-.9,.4,.3))));
	float bar=smoothstep(.97,.99,dot(normalize(ray.xz),normalize(vec2(.95,-.3))))*max(0.,1.-abs(ray.y*1.3));
	float shine=clamp(strip*.3+bar*.68,0.,1.);
	ALBEDO=tint.rgb*(.71+marks*.11);
	ROUGHNESS=.14+marks*.05;
	METALLIC=.08;
	SPECULAR=.62;
	EMISSION=(.11*edge+shine*.49)*vec3(.76,.86,.9)+tint.rgb*.084;
	ALPHA=min(1.,opacity+edge*.53+shine*.61+.048*abs(marks-.5));
}
