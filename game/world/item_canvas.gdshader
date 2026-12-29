shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color;
varying vec3 local;
varying vec3 axis;
void vertex(){
	local=VERTEX;
	axis=NORMAL;
}
void fragment(){
	vec3 n=axis*axis;
	vec2 p=mix(mix(local.xy,vec2(local.x,-local.z),n.y),local.zy,n.x);
	float tide=texture(patina,p*.79).r;
	float rough=texture(patina,p*4.2).r;
	float fray=texture(patina,p*13.).r;
	vec2 thread=vec2(p.x+.12*p.y,p.y)*213.;
	float weave=sin(thread.x)*sin(thread.y);
	float detail=1.-smoothstep(.8,3.,length(fwidth(thread)));
	float fade=smoothstep(.54,.89,.4*tide+.4*rough+.2*fray+UV.x*.14);
	float crease=.4+.6*texture(patina,p*vec2(.42,4.)+vec2(0.,.51*tide)).r;
	vec3 canvas=mix(pigment.rgb,vec3(.43,.295,.17),fade*.73);
	ALBEDO=canvas*(.64+.34*tide+.27*fray+.1*detail*weave)*crease;
	ROUGHNESS=.59+.27*rough;
	SPECULAR=.19+fade*.23;
}
