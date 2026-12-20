shader_type canvas_item;
render_mode unshaded;
#include "res://world/rain_trace.gdshaderinc"

uniform float hour = 7.;
uniform float rain = .24;
uniform float tide = 0.;
uniform float seconds = 0.;
uniform float drift = 0.;
uniform float clarity = .75;
uniform float warmth = .5;
uniform float damp = .55;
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
	float sunset = smoothstep(14.,17.2,hour)*(1.-smoothstep(17.2,19.1,hour));
	float gust = sin(at.y*721.+seconds*1.1)+.63*sin(at.y*212.+at.x*38.-seconds*1.53-drift);
	at.x += sea*(.00065+.00093*rain)*gust;
	at.y += sea*(.00082*gust+.006*tide);
	vec3 paint = texture(TEXTURE,at).rgb;
	vec2 side = vec2(2.4*TEXTURE_PIXEL_SIZE.x,0.);
	if (at.y<.68) paint=quiet_streaks(texture(TEXTURE,at-side).rgb,texture(TEXTURE,at+side).rgb,paint,rain);
	float lamp = smoothstep(.12,.25,paint.r-paint.b)*smoothstep(.51,.76,paint.r)
		*smoothstep(.31,.38,at.y);
	vec3 daylight = mix(vec3(.75,.85,.96),vec3(.96,1.,1.),sun);
	daylight *= mix(vec3(.86,.95,1.04),vec3(1.09,1.,.92),warmth);
	daylight += vec3(.28,.074,-.055)*sunset*clarity;
	vec3 paint_light = mix(daylight,vec3(.40,.53,.68),dark)*(1.-late*.24);
	paint_light *= 1. - rain*.23;
	vec3 color = paint * paint_light;
	// Overcast movement belongs to the distant hills. Preserve the wharf
	// silhouette and local windows rather than washing over the painted boats.
	float bank = .5+.5*sin(at.x*9.4-drift*.33+sin(at.y*12.+seconds*.023));
	float hills = 1.-smoothstep(.24,.66,at.y);
	vec3 cloud = mix(vec3(.49,.60,.69),vec3(.145,.207,.28),dark);
	cloud += vec3(.19,.065,-.021)*(sunset+.14*warmth)*(1.-rain);
	float veil = (1.-clarity)*(.28+.88*hills)*(.58+.35*bank);
	color = mix(color,cloud,veil);
	// 晴日傍晚西侧云缝透光。雨带合拢时只留下海平面一线余晖。
	float gap = smoothstep(.085,.49,at.y)*(1.-smoothstep(.51,.81,at.y));
	float rim = sunset*(1.-rain*.97)*clarity*gap*(.48+.52*bank);
	color += paint*rim*vec3(.61,.22,.054);
	color += rim*vec3(.08,.037,.006);
	// 城里不同楼层各自开灯。海上的散光比楼体晚一点消散。
	float row = floor(at.y*69.);
	float block = floor(at.x*112.);
	float pulse = .89+.11*sin(row+block*4.2+seconds*(.18+.27*fract(block*.163)));
	if (blackout) pulse*=.25+.38*step(.52,sin(at.x*75.));
	color += vec3(.44,.25,.08)*lamp*dark*pulse*(1.-.58*late)*(1.-veil*.46);
	color += vec3(.06,.048,.027)*lamp*sea*damp;
	COLOR=vec4(color,1.);
}
