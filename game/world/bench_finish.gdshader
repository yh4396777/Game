shader_type spatial;

// All coordinates belong to the component. Tarnish and veneer stay on that
// particular face while it is turned, moved to the tray or held up to the lamp.
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color;
uniform int finish;
uniform float glow;
varying vec3 tool;
varying vec3 axis;

void vertex() {
	tool = VERTEX;
	axis = NORMAL;
}

void fragment() {
	vec3 w = abs(axis);
	w *= w;
	vec2 p = mix(tool.xy, vec2(tool.x, -tool.z), w.y);
	p = mix(p, vec2(tool.z, tool.y), w.x);
	float stain = texture(patina, p*.53).r;
	float pits = texture(patina, p*3.7 + vec2(.2,.7)).r;
	float grit = texture(patina, p*11.).r;
	float glints = pow(max(0.,1.-dot(VIEW,NORMAL)),3.);
	float wear = UV.x * smoothstep(.38,.77,stain*.48+pits*.52);
	float age = .70+.24*stain+.12*pits+.115*grit;
	float scratch = texture(patina, vec2(.48*p.x, 11.*(p.y-.117*p.x))).r;
	vec3 base = pigment.rgb*age;
	float gloss = .46;
	if (finish==1) {
		// Brushed metal plates, exposed castings and fasteners.
		base *= .77+.31*scratch;
		gloss = .61;
		METALLIC = .36;
	} else if (finish==2) {
		// Bent walnut. A single ripple in a thin growth line.
		float fibre = p.y + .011*stain + .007*sin(p.x*6.9 + p.y*.7);
		float cut = texture(patina,vec2(.15*p.x,3.7*fibre)).r;
		float grain = texture(patina,vec2(.27*p.x,11.5*fibre)).r;
		base *= .38 + .71*cut + .38*grain;
		gloss = .49;
	} else if (finish==3) {
		// Perforated cloth on the baffle.
		vec2 grid = p * 25.;
		grid.x += floor(grid.y) * .5;
		vec2 cell = fract(grid) - .5;
		float pore = smoothstep(.26,.38,length(cell));
		base *= mix(.06,.77,pore) * (1.-cell.y*.56);
		gloss = .24;
	} else if (finish==4) {
		// Pressed vinyl, with a runout and spaces between tracks.
		float r = length(tool.xy);
		float record = .5+.5*cos(r*378.);
		base += vec3(.044)*record;
		float arc = abs(dot(normalize(tool.xy),vec2(.78,.626)));
		base += vec3(.089,.076,.067)*pow(arc,9.)*(.25+.75*record);
		gloss = .78;
	} else if (finish==5) {
		// Fired vitreous enamel.
		gloss = .58;
	} else if (finish==6) {
		// Graduated backlight under the printed tuning scale.
		vec2 dial = tool.xy * vec2(.92,2.95);
		base *= .77+.22*glow-.26*dot(dial,dial);
		gloss = .45;
	}
	if (finish!=3 && finish!=4) {
		float nick = smoothstep(.65,.77,scratch)*smoothstep(.42,.63,pits);
		float chipped = smoothstep(.64,.84,stain*.34+pits*.38+grit*.28);
		base = mix(base,vec3(.57,.41,.27),min(1.,.72*wear+.35*nick+.47*chipped));
	}
	ROUGHNESS = clamp(1.-gloss+.36*(pits-.5)-wear*.14,.12,.93);
	SPECULAR = .35;
	ALBEDO = base*.84;
	EMISSION = base*glow+glints*gloss*.052*vec3(.85,.91,1.);
}
