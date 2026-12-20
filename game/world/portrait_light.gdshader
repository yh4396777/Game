shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#define SHEET sheet
uniform vec4 sky = vec4(.83,.87,.94,0.);
uniform vec4 source = vec4(.34,.30,.21,-.7);

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform vec3 paint = vec3(1.);
uniform bool floor_image = false;

void fragment() {
	vec2 pixel = 1.0/vec2(textureSize(sheet,0));
	float side = sign(dFdx(UV.x));
	vec4 ink = texture(sheet,UV);
	if (floor_image) {
		float d = clamp(.95-fract(UV.y*2.),0.,1.);
		float streak = sin(UV.y*468.) + .86*cos(UV.y*971.);
		vec2 at = UV+vec2(streak*pixel.x*(.61+8.*d),0.);
		ink = texture(sheet,at);
		ALBEDO = ink.rgb*vec3(.38,.48,.52)+vec3(.015,.02,.024);
		ALPHA = ink.a*(1.-smoothstep(0.,.87,d))*(.52+.12*streak);
	} else {
		vec3 dx = texture(sheet,UV+vec2(pixel.x*1.8,0.)).rgb + texture(sheet,UV-vec2(pixel.x*1.8,0.)).rgb;
		vec3 dy = texture(sheet,UV+vec2(0.,pixel.y*1.8)).rgb + texture(sheet,UV-vec2(0.,pixel.y*1.8)).rgb;
		vec3 color = (ink.rgb + clamp((ink.rgb-.25*(dx+dy))*.72,vec3(-.044),vec3(.054)))*paint;
		#include "res://world/garment.gdshaderinc"
		ALBEDO = cloth;
		ALPHA = ink.a;
	}
}
