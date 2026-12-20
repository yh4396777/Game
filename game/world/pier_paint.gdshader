shader_type canvas_item;
render_mode unshaded;
#include "res://world/rain_trace.gdshaderinc"

uniform float darkness = 0.;
uniform float rain = .5;
uniform float wetness = .5;
uniform float clarity = .75;
uniform float drift = 0.;
uniform float warmth = .5;
uniform float board = 0.;
uniform float seconds = 0.;

void fragment() {
	vec2 pos=UV*vec2(1672.,941.);
	vec3 base=COLOR.rgb;
	vec2 side = vec2(2.4*TEXTURE_PIXEL_SIZE.x,0.);
	if (pos.y<674.) base=quiet_streaks(texture(TEXTURE,UV-side).rgb,texture(TEXTURE,UV+side).rgb,base,rain);
	float wet=wetness*mix(.57,1.,smoothstep(904.,1295.,pos.x));
	float timber=smoothstep(680.,691.,pos.y)*(1.-smoothstep(733.,757.,pos.y));
	float lamp=smoothstep(.065,.29,base.r-base.b)*smoothstep(.27,.72,base.r);
	float sheen = smoothstep(.21,.52,base.g);
	base *= 1.-timber*(1.-wet)*sheen*.56;
	lamp *= 1.-timber*(1.-wet);
	float brightness=.5+.5*sin(pos.x*.009-drift*.42+sin(seconds*.2)*.9);
	float sky=(1.-smoothstep(140.,520.,pos.y))*(.27+.73*brightness);
	vec3 light=mix(vec3(.67,.77,.86),vec3(.35,.46,.58),darkness);
	light*=1.-.19*wet-.28*sky*rain;
	light*=mix(vec3(.91,.99,1.045),vec3(1.065,1.,.945),warmth);
	// Drenched timber absorbs sky light. Warm reflections break only along
	// its painted grain and widen on the approach to the gangway.
	vec3 color=base*light*(1.-timber*.24*wet);
	float groove=.5+.5*sin(pos.y*1.96+sin(pos.x*.04+seconds*.31));
	float gold=exp(-abs(pos.x-526.)*.010)+exp(-abs(pos.x-1457.)*.012)*(.4+.7*board);
	color+=timber*gold*groove*(.07+.93*wet)*vec3(.12,.082,.035);
	// 雾停留在候船室后方，避开近侧屋檐和登船板。
	float distance_fog = smoothstep(1077.,1143.,pos.x)*(1.-smoothstep(332.,673.,pos.y));
	color=mix(color,light*vec3(.44,.52,.56),distance_fog*(1.-clarity)*.76);
	color+=lamp*vec3(.21,.128,.059)*(.76+darkness*.24);
	float cone=(1.-smoothstep(.21,1.,length((pos-vec2(526.,558.))/vec2(140.,181.))));
	color+=cone*vec3(.063,.038,.014)*(1.-.51*timber);
	COLOR=vec4(color,1.);
}
