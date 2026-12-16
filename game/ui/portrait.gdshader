shader_type canvas_item;
// Worn charcoal edges, with the face left untouched.
uniform vec4 crop;
uniform bool flat_cap;
void fragment() {
	vec2 t = (UV * vec2(textureSize(TEXTURE, 0)) - crop.xy) / crop.zw;
	vec2 d = min(t, 1.0 - t);
	float paper = fract(sin(dot(floor(t * 150.0), vec2(14.31, 57.7))) * 4875.1);
	float edge = min(d.x, d.y) - 0.012 * paper - 0.005 * sin(t.y*74.0);
	// A cool rim and a restrained warm wash on the lit side of the charcoal study.
	float value = dot(COLOR.rgb,vec3(.30,.59,.11));
	float flesh = (1.0 - smoothstep(.20,.39,length((t-vec2(.59,.45))*vec2(.82,1.13))));
	float warm = flesh * smoothstep(.08,.48,value);
	vec3 rim = vec3(.76,.88,1.) * (1.0-smoothstep(.0,.33,t.x));
	COLOR.rgb = COLOR.rgb * (vec3(.99,1.,1.03) + vec3(.22,.042,-.11)*warm) + .07*rim*value;
	// The original charcoal studies sit on opaque black stock. Remove that
	// ground near the silhouette without punching holes in the eyes or cap.
	float core = length((t - vec2(.49,.37)) * vec2(1.,1.18));
	float silhouette = 1.0-smoothstep(.34,.455,core);
	if (flat_cap) {
		// Opaque bill against the bright counter lamp. Coordinates follow
		// Tao's own study; other visitors keep their original hairlines.
		vec2 cap = (t - vec2(.50,.205)) * vec2(1.,2.63);
		silhouette=max(silhouette,1.-smoothstep(.42,.48,length(cap)));
	}
	float pigment = smoothstep(.07,.17,value+.022*paper);
	float collar = smoothstep(.014,.23,1.-t.y-.05*paper);
	COLOR.a *= max(silhouette,pigment)*smoothstep(.002,.062,edge)*collar;
}
