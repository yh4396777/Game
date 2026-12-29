shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D hide : filter_linear_mipmap, repeat_enable;
uniform sampler2D cover : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tone : source_color;
uniform bool painted=false;
varying vec3 local;
varying vec3 local_n;

void vertex(){
	local=VERTEX;
	local_n=NORMAL;
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 axis=abs(local_n);
	vec2 plane_uv=axis.y>axis.x && axis.y>axis.z?local.xz:(axis.x>axis.z?local.zy:local.xy);
	vec3 hide_grain=texture(hide,plane_uv*vec2(3.2,5.5)).rgb;
	float scratch=smoothstep(.69,.83,texture(hide,plane_uv*vec2(1.31,43.)).r);
	float rim=pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),2.);
	float key=max(0.,dot(n,normalize(vec3(-.34,1.,.46))));
	float fillet=smoothstep(.37,.52,n.y)*(1.-smoothstep(.83,.995,n.y));
	vec3 pigment=tone*(.55+hide_grain.r*.48+key*.24);
	pigment+=vec3(.17,.22,.24)*rim*.67;
	pigment+=vec3(.34,.29,.21)*fillet*(.15+hide_grain.g*.43);
	pigment+=vec3(.14,.12,.088)*scratch;
	if(painted){
		vec3 enamel=texture(cover,UV).rgb;
		pigment=enamel*(.88+key*.17)+.026*scratch;
	}
	ALBEDO=pigment;
}
