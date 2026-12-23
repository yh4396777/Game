shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D print_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 enamel : source_color;
uniform bool paper;
varying vec3 local;
varying vec3 axis;
void vertex(){local=VERTEX;axis=NORMAL;}
void fragment(){
	vec2 p=vec2(UV.y*6.28,local.y);
	if (abs(axis.y)>.98) {p=local.xz;}
	float stain=texture(patina,p*.43).r;
	float scratch=texture(patina,p*vec2(1.3,18.)+vec2(0.,p.x*1.5)).r;
	float pit=texture(patina,p*3.1).r;
	float dust=texture(patina,p*11.).r;
	float noise=stain*.44+pit*.36+dust*.2;
	float wear=smoothstep(.66,.74,noise+UV.x*.095);
	float glint=pow(max(0.,1.-dot(VIEW,NORMAL)),3.);
	vec3 base=enamel.rgb;
	if (paper) {
		base=texture(print_tex,UV2).rgb;
		float fold=pow(abs(UV2.y-.5)*2.,16.)*.18;
		float scrape=smoothstep(.68,.78,noise*.55+scratch*.45+fold);
		base=mix(base,vec3(.71,.53,.35),scrape*.9);
		base*=.535+.24*stain+.15*dust+.11*scratch;
		ROUGHNESS=.7+.18*pit;
	} else {
		base*=.73+.19*stain+.12*pit;
		base=mix(base,vec3(.08,.048,.03),wear);
		METALLIC=.09+.38*wear;
		ROUGHNESS=.18+.18*pit+.25*wear;
		EMISSION=vec3(.09,.11,.12)*glint;
	}
	ALBEDO=base;
}
