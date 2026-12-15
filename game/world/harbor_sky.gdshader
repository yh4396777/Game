shader_type canvas_item;
render_mode unshaded;

uniform float hour = 7.;
uniform float rain = .24;
uniform float tide = 0.;
uniform float seconds = 0.;
uniform bool blackout = false;

void fragment() {
	// Paint once across the whole panorama. Beyond its sides and under the
	// quay, turn the strip of water back on itself rather than cutting it off.
	vec2 at = (UV * vec2(4600.,2700.) - vec2(1227.,749.)) / vec2(2040.,932.);
	at.x = 1.-abs(mod(at.x,2.)-1.);
	at.y = max(at.y,0.);
	if (at.y>1.) at.y=1.-abs(mod(at.y-.76,.48)-.24);
	float sea = smoothstep(.699,.755,at.y);
	float dark = smoothstep(14.,19.,hour);
	float late = smoothstep(18.,22.,hour);
	float sun = smoothstep(6.,11.,hour)*(1.-dark);
	float gust = sin(at.y*721.+seconds*1.1)+.63*sin(at.y*212.+at.x*38.-seconds*1.53);
	at.x += sea*(.00065+.00093*rain)*gust;
	at.y += sea*(.00082*gust+.006*tide);
	vec3 paint = texture(TEXTURE,at).rgb;
	float lamp = smoothstep(.12,.25,paint.r-paint.b)*smoothstep(.51,.76,paint.r)
		*smoothstep(.31,.38,at.y);
	vec3 daylight = mix(vec3(.75,.85,.96),vec3(.96,1.,1.),sun);
	vec3 paint_light = mix(daylight,vec3(.40,.53,.68),dark)*(1.-late*.24);
	paint_light *= 1. - rain*.23;
	vec3 color = paint * paint_light;
	// Overcast movement belongs to the distant hills. Preserve the wharf
	// silhouette and local windows rather than washing over the painted boats.
	float bank = .5+.5*sin(at.x*9.4+seconds*.043+sin(at.y*12.+seconds*.023));
	float hills = 1.-smoothstep(.24,.66,at.y);
	vec3 cloud = mix(vec3(.45,.56,.64),vec3(.16,.23,.31),dark);
	color = mix(color,cloud,hills*(.09+rain*.39)*(.6+.4*bank));
	float pulse = .82+.18*sin(at.x*316.+seconds*.45);
	if (blackout) pulse*=.25+.38*step(.52,sin(at.x*75.));
	color += vec3(.44,.25,.08)*lamp*dark*pulse*(1.-.58*late);
	COLOR=vec4(color,1.);
}
