shader_type canvas_item;
render_mode unshaded;
#include "res://world/rain_trace.gdshaderinc"

uniform float passage;
uniform float rain;
uniform float clarity;
uniform float lamps;
uniform float wetness;
uniform float wind;
uniform float tide;
uniform float warmth;
uniform float acid;
uniform float evening;
uniform int view_id;
uniform vec4 window;

void fragment() {
	// 取景顺序同 overnight.Shot。西巷的旧画分成上下两格，只取下半格卷帘门。
	float t = passage;
	bool harbor = view_id < 2;
	bool pier = view_id == 2;
	bool lane = view_id == 3;
	bool street = view_id == 4;
	vec2 p = window.xy + UV * window.zw;
	float height = lane ? (p.y-.5)*2. : p.y;
	float waterline = harbor ? .71 : (pier ? .735 : .806);
	float sea = smoothstep(waterline,waterline+.042,height);
	// 栈桥、岸上的铁链和系缆桩不随水纹抖动。
	if (view_id==1) sea *= 1.-smoothstep(.801,.835,height);
	if (pier) sea *= 1.-smoothstep(.774,.793,height);
	float swell = harbor ? .52+rain*.72+abs(wind) : wetness*.57;
	float ripple = sin(p.y*710.+t*22.)+.62*sin(p.y*233.+p.x*43.-t*17.-wind);
	p += vec2(.0023,.00094)*sea*ripple*swell;
	if (harbor) p.y += sea*.003*tide;
	vec3 base = texture(TEXTURE,p).rgb;
	vec2 dx = vec2(2.4*TEXTURE_PIXEL_SIZE.x,0.);
	base = quiet_streaks(texture(TEXTURE,p-dx).rgb,texture(TEXTURE,p+dx).rgb,base,rain);
	// 傍晚打烊，残照先退到山后。夜探归来时已经入夜，直接从夜色开始。
	float high = 1.-smoothstep(.18,.58,height);
	float dawn = smoothstep(.374,.606,t-.071*(1.-high));
	float dusk = evening*(1.-smoothstep(.275,.433,t));
	float light = dot(base,vec3(.22,.69,.09));
	float warm = smoothstep(.08,.25,base.r-base.b)*smoothstep(.41,.69,base.r);
	if (harbor) warm *= smoothstep(.32,.44,p.y);
	float row = fract(sin(dot(floor(p*vec2(96.,80.)),vec2(11.9,27.3)))*471.4);
	float lamp = warm*(1.-smoothstep(.43,.584,t-.092*row))*(1.-dusk*.52);
	vec3 night = vec3(.092,.194,.304)*light + base*vec3(.045,.091,.12);
	vec3 morning = mix(base,vec3(light),.31)*mix(vec3(.84,.995,1.16),vec3(1.23,1.06,.90),warmth);
	if (!harbor) {
		// 近处的原画本来就在屋檐下，天亮时把落在湿地和铁皮上的暖灯收回。
		night += base * (pier ? .24 : .53);
		if (!pier) morning += vec3(.54,.6,.62)*sqrt(light)*(.44+high*.43+sea*.22);
		morning = mix(morning,vec3(.51,.59,.62)*light*1.23,.67*warm);
	}
	morning *= (1.-.32*rain);
	night = mix(night,base*vec3(1.14,.81,.61)+vec3(.18,.052,.004)*high,dusk*(.8-.55*rain));
	vec3 color = mix(night,morning,dawn);
	float haze = sin(p.x*17.-wind*7.-t*2.+sin(p.y*17.))*.23+.77;
	float fog = (1.-clarity)*haze*(.87*high+.84*exp(-abs(height-.61)*6.));
	// 门廊和雨棚在雾前，侧巷和远山在雾后。
	if (pier) fog *= .14+.81*smoothstep(.6,.71,p.x);
	if (lane) fog *= .09+.89*(1.-smoothstep(.13,.33,p.x));
	if (street) fog *= .15+.64*high*smoothstep(.23,.35,p.x)*(1.-smoothstep(.68,.74,p.x));
	// 浓雾贴着巷口的地面滚进来，雨天仅在远处留一层薄雾。
	float low = .76+.058*sin(p.x*10.+t*4.+wind*5.);
	fog += (1.-smoothstep(.36,.55,clarity))*.34*haze*exp(-abs(height-low)*6.8);
	color = mix(color,mix(vec3(.12,.22,.31),vec3(.83,.84,.83),dawn),fog);
	// 日光从左侧云隙越过山脊，酸雨和浓雾里只有散射光。
	float glow = exp(-length((p-vec2(.16,.17))*vec2(3.2,4.1)));
	float breaklight = smoothstep(.396,.587,t)*(1.-rain*.93)*smoothstep(.38,.88,clarity)*(1.-acid);
	if (!harbor) breaklight *= .19;
	color += vec3(1.,.54,.19)*glow*breaklight*light*(.52+warmth*.55);
	float path = exp(-abs(p.x-.18+.021*ripple)*14.)*sea;
	color += vec3(1.,.63,.33)*path*breaklight*(.04+.57*smoothstep(.40,.57,light+.035*ripple));
	color += vec3(.94,.51,.13)*lamp*lamps*(harbor ? 1. : .52);
	if (street) {
		// 舵轮灯管和路面倒影共用一处开关。
		float neon = smoothstep(.30,.6,base.r-base.g)*(1.-smoothstep(.47,.494,t));
		color += vec3(.67,.05,.009)*neon*lamps;
	}
	color *= mix(vec3(1.),vec3(.92,1.05,.84),acid);
	vec2 edge = UV-.5;
	color *= 1.-.86*dot(edge,edge);
	COLOR = vec4(color,COLOR.a);
}
