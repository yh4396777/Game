shader_type canvas_item;
render_mode unshaded;

uniform float darkness = 0.;
uniform float rain = .5;
uniform float board = 0.;
uniform float seconds = 0.;

void fragment() {
	vec2 pos=UV*vec2(1672.,941.);
	vec3 base=COLOR.rgb;
	float wet=smoothstep(.24,1.,rain);
	float timber=smoothstep(680.,691.,pos.y)*(1.-smoothstep(733.,757.,pos.y));
	float lamp=smoothstep(.065,.29,base.r-base.b)*smoothstep(.27,.72,base.r);
	float brightness=.5+.5*sin(pos.x*.009+sin(seconds*.2)*.9);
	float sky=(1.-smoothstep(140.,520.,pos.y))*(.27+.73*brightness);
	vec3 light=mix(vec3(.67,.77,.86),vec3(.35,.46,.58),darkness);
	light*=1.-.19*wet-.28*sky*wet;
	// Drenched timber absorbs sky light. Warm reflections break only along
	// its painted grain and widen on the approach to the gangway.
	vec3 color=base*light*(1.-timber*.24*wet);
	float groove=.5+.5*sin(pos.y*1.96+sin(pos.x*.04+seconds*.31));
	float gold=exp(-abs(pos.x-526.)*.010)+exp(-abs(pos.x-1457.)*.012)*(.4+.7*board);
	color+=timber*gold*groove*(.4+.6*wet)*vec3(.08,.051,.019);
	color+=lamp*vec3(.21,.128,.059)*(.76+darkness*.24);
	float cone=(1.-smoothstep(.21,1.,length((pos-vec2(526.,558.))/vec2(140.,181.))));
	color+=cone*vec3(.063,.038,.014)*(1.-.51*timber);
	COLOR=vec4(color,1.);
}
