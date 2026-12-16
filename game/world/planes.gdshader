shader_type canvas_item;
// Only the painted walls pass through this lens. The cast, prompts and
// inventory are rendered at full resolution after the wall plane.
uniform vec2 subject;
uniform float depth = 0.;
varying vec2 point;
varying vec4 pigment;

void vertex() {
	point = VERTEX;
	pigment = COLOR;
}

void fragment() {
	vec2 gap = abs(point-subject);
	float nearby = .32*smoothstep(96.,335.,gap.x);
	float away = smoothstep(72.,154.,gap.y);
	float focus = depth*max(nearby,away);
	if (focus > .01 && TEXTURE_PIXEL_SIZE.x < .002) {
		vec2 d = TEXTURE_PIXEL_SIZE*(.74+1.09*focus);
		vec3 sample_rgb = texture(TEXTURE,UV+d).rgb + texture(TEXTURE,UV-d).rgb;
		sample_rgb += texture(TEXTURE,UV+d*vec2(1.,-1.)).rgb + texture(TEXTURE,UV+d*vec2(-1.,1.)).rgb;
		vec3 wall = mix(COLOR.rgb,sample_rgb*pigment.rgb*.25,.80*focus);
		float grey = dot(wall,vec3(.22,.65,.13));
		COLOR.rgb = mix(wall,vec3(grey)*vec3(.91,.98,1.03),.36*focus);
	}
}
