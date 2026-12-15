shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D canvas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 skylight=vec3(.83,.9,1.);
uniform vec3 lamp=vec3(.58,.42,.3);
uniform float offset=0.;
uniform float wet=0.;
uniform float step_phase = 0.;
uniform float torch=0.;
varying vec3 local;

void vertex() {
	local=VERTEX;
	float hem=smoothstep(.65,1.,COLOR.a);
	VERTEX.x-=hem*step_phase*VERTEX.z*.23;
	VERTEX.z+=hem*step_phase*2.3;
}
void fragment() {
	vec3 n=normalize(NORMAL);
	if (dot(n,VIEW)<0.) n=-n;
	vec3 key=normalize(vec3(offset,.6,.39));
	float ndl=max(0.,dot(n,key));
	float rim=pow(max(0.,1.-abs(dot(n,VIEW))),2.);
	float rain=fract(sin(dot(floor(local.xy*2.),vec2(12.922,78.7)))*4398.1);
	vec3 cloth=texture(canvas,UV).rgb * COLOR.rgb;
	vec3 base=cloth*(skylight*(.69+.21*n.y)+lamp*(.16+.93*ndl));
	float edge=pow(max(0.,dot(n,normalize(vec3(-.47,.86,-.05)))),2.);
	base+=skylight*(.115+.22*wet)*edge*rim;
	base+=skylight*(.03+.12*wet)*pow(max(0.,dot(n,normalize(VIEW+key))),14.)*(.48+.52*rain);
	base+=vec3(.23,.27,.29)*torch*max(0.,dot(n,normalize(vec3(.54,-.64,.7))))*COLOR.a;
	ALBEDO=base;
}
