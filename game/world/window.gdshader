shader_type canvas_item;
uniform float time_of_day;
uniform float clock;
uniform float travel;
uniform float storm;
uniform float clarity = 1.;
uniform float damp;
uniform float warmth;
uniform float wind;
uniform float drift;
float pool(vec2 p, vec2 center, vec2 span) {
	vec2 d=(p-center)/span;
	return exp(-dot(d,d));
}
void fragment() {
	vec2 uv=UV;
	vec3 paint=texture(TEXTURE,uv).rgb;
	float evening=smoothstep(13.,19.,time_of_day);
	float glass=step(.38,uv.x)*step(uv.x,.768)*step(.222,uv.y)*step(uv.y,.532);
	float cloud=sin(clock*.33+uv.x*6.)*.055+cos(clock*.17)*.08;
	float day=(1.-evening)*(.96+cloud-.12*storm)*(.79+.21*clarity);
	float lamp=pool(uv,vec2(.239,.54),vec2(.081,.154))+pool(uv,vec2(.789,.537),vec2(.083,.16));
	float bounce=pool(uv,vec2(.24,.78),vec2(.065,.056))+pool(uv,vec2(.777,.78),vec2(.066,.053));
	float sky=pool(uv,vec2(.57,.34),vec2(.335,.35));
	// Shafts break up behind the mullions. The distant boats drift slower than the near wall.
	float r=uv.x+uv.y*.512+travel*.012+cloud*.032;
	float shaft=.46+.3*sin(48.*r)+.14*sin(r*174.)+.15*sin(r*95.);
	float spill=pool(uv,vec2(.423,.506),vec2(.27,.23))*(1.-glass);
	vec3 room=mix(vec3(.38,.5,.66),vec3(1.02,1.025,1.),day);
	room+=vec3(.17,.19,.2)*sky*day;
	room+=vec3(.67,.44,.21)*(lamp+.55*bounce)*(.27+evening);
	paint*=room;
	paint+=vec3(.068,.08,.092)*shaft*spill*day;
	paint+=vec3(.065,.038,.012)*lamp*(.72+.06*sin(1.72*clock));
	if (glass>.0) {
		// Diffuse light behind the glass. Preserve the dark timber grille.
		float light = smoothstep(.09,.28,paint.g);
		vec3 haze = mix(vec3(.29,.42,.54),vec3(.58,.62,.63),warmth)*(.38+.62*day);
		paint = mix(paint,haze,.41*(1.-clarity)*light);
		float fall = fract(uv.y*3.5-clock*1.35);
		float slant = (uv.x+travel*.026-fall*wind*.16-drift*.21)*217.;
		float flicker = fract(sin(floor(slant)*78.624)*4375.14);
		float rain = smoothstep(.91,.995,fract(slant))*smoothstep(.78,.96,fall)*flicker;
		paint += vec3(.10,.12,.14)*rain*storm*light;
		float lane=floor(uv.x*355.);
		float phase=fract(sin(lane*13.544)*382.38);
		float bead=fract(uv.y*5.-clock*(.13+.68*phase)+phase*3.);
		float streak=(1.-smoothstep(.0,.068,bead))*(1.-smoothstep(.02,.26,abs(fract(uv.x*355.)-.5)));
		paint+=vec3(.11,.132,.151)*streak*(.5*storm+.5*damp)*light;
		paint*=1.-evening*.48;
	}
	paint*=smoothstep(0.,.063,min(uv.x,1.-uv.x));
	COLOR=vec4(paint,1.);
}
