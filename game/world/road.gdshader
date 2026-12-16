shader_type canvas_item;
render_mode unshaded;

uniform float night;
uniform float rain;
uniform float wetness;
uniform float drift;
uniform float seconds;

void fragment() {
	vec2 p = UV/TEXTURE_PIXEL_SIZE;
	float depth = smoothstep(745.,930.,p.y);
	// 水先在石缝里聚集。路沿干后，低洼处仍然映着窗灯。
	float grooves = sin(p.y*.48+sin(p.x*.039)*1.3)*.15;
	float pockets = .45+.25*sin(p.x*.021+p.y*.083)+.13*sin(p.x*.061-p.y*.175)+grooves;
	float film = smoothstep(pockets-.18,pockets+.24,wetness);
	float glint = smoothstep(.135,.31,max(COLOR.r,COLOR.b));
	float ripple = sin(p.y*1.57+seconds*1.6+sin(p.x*.047-drift*.34));
	float ripple2 = sin(p.y*.33-seconds*1.19);
	vec3 damp = texture(TEXTURE,UV+vec2(.0023*rain*depth*(ripple+ripple2),0.)).rgb;
	damp *= vec3(.43,.54,.63)+glint*vec3(.19,.18,.11);
	vec3 dry = COLOR.rgb*(1.-glint*.46);
	COLOR.rgb = mix(dry,damp,film)*mix(vec3(1.),vec3(.62,.74,.89),night);
	COLOR.rgb += vec3(.023,.036,.045)*film*(.5+.5*ripple)*glint;
}
