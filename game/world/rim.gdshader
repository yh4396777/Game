shader_type canvas_item;

#define SHEET TEXTURE
uniform vec4 sky = vec4(.83,.87,.94,0.);
uniform vec4 source = vec4(.34,.30,.21,-.7);

varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	float side = sign(dFdx(UV.x));
	if (pixel.x < .003) {
		if (opacity < .94) {
			// Short, broken reflection in the wet boards, seen below the feet.
			float depth = clamp(.94-fract(UV.y*2.),0.,1.);
			float ripple = sin(UV.y*329.+TIME*2.)+sin(UV.y*791.-TIME*2.3);
			vec2 v = UV + vec2(ripple*pixel.x*(1.+depth*12.),0.);
			vec4 reflected = texture(TEXTURE,v);
			COLOR.rgb = reflected.rgb*vec3(.58,.70,.87)+vec3(.023,.042,.067);
			COLOR.rgb += source.rgb*max(0.,ripple)*.108;
			COLOR.a = reflected.a*(1.-smoothstep(.04,1.,depth))*(.82+ripple*.085);
		} else if (COLOR.a > .025) {
			vec3 color = COLOR.rgb;
			#include "res://world/garment.gdshaderinc"
			COLOR.rgb = cloth;
		}
	}
}
