shader_type canvas_item;
render_mode unshaded;
#include "res://world/rain_trace.gdshaderinc"

// 延续门前光斑的亮灭。远港有独立的视差，入口和脚点须保持在同一跨。
uniform vec3 lit=vec3(1.);
uniform float rain=0.;
uniform float night=0.;
varying float bay;
void vertex() { bay=VERTEX.x; }

void fragment() {
	if (TEXTURE_PIXEL_SIZE.x < .00062) {
		vec2 side=vec2(2.35*TEXTURE_PIXEL_SIZE.x,0.);
		vec3 p=texture(TEXTURE,UV).rgb;
		vec3 cleaned=quiet_streaks(texture(TEXTURE,UV-side).rgb,texture(TEXTURE,UV+side).rgb,p,rain);
		vec3 tint=COLOR.rgb/max(p,vec3(.002));
		float power=bay<525.?lit.x:(bay<1150.?lit.y:lit.z);
		float window=smoothstep(.025,.185,p.r-p.b)*smoothstep(.13,.52,p.r);
		vec3 unlit=vec3(dot(cleaned,vec3(.24,.67,.09)))*vec3(.27,.36,.46);
		COLOR.rgb=mix(cleaned*tint*(1.-.29*night),mix(unlit,cleaned*tint,power),window);
	}
}
