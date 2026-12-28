shader_type canvas_item;
render_mode unshaded;
uniform float amount=1.0;
uniform float old_amount=1.0;
uniform float settle=1.0;
uniform bool deep=false;

float grain(vec2 cell) {
	vec3 p=fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	// Pigment and stray fibres are anchored to the paper, never to TIME.
	vec2 p=UV*vec2(360.,40.);
	float x=(p.x-18.)/324.;
	float paper=grain(floor(p));
	float fibre=grain(floor(p*vec2(.057,.90)));
	float line=grain(vec2(floor(p.y*1.35),0.));
	float bleed=sin(p.x*.058)*.73+sin(p.x*.156)*.39;
	float y=p.y-20.+bleed+1.7*(x-.5);
	float d=abs(y)+.82*paper+.91*fibre;
	float ends=min(p.x-4.,355.-p.x)-6.*fibre-4.*paper;
	float stroke=(1.-smoothstep(10.,17.,d+1.7*bleed))*smoothstep(-2.,7.,ends+line*6.);
	float wash=(1.-smoothstep(11.,20.,d))*smoothstep(-2.,5.,ends+4.)*.38;
	float edge=clamp(wash+stroke*(deep?1.:.95),0.,1.);
	float dry=2.3*fibre+1.2*paper-1.65;
	float body=(1.-smoothstep(5.2,7.2,d+dry+1.6*x))*smoothstep(-.006,.002,x)*smoothstep(-.003,.009,1.-x);
	float wick=(line-.5)*.025+(fibre-.5)*.009;
	float front=amount+wick*(.45+.55*(1.-settle));
	float ink=amount<=0.?0.:(amount>=1.?1.:1.-smoothstep(-.002,.002,x-front));
	float ghost=step(x,old_amount)*(1.-settle)*.42;
	float v=mix(.024,.29+(deep?.10:.0),body);
	v=mix(v,.99-.07*paper-.07*line,body*max(ghost,ink));
	// Quarter marks stay fixed to the scale.
	float tick=abs(fract(4.*x+.5)-.5);
	if(x>.1 && x<.9 && tick<.012 && y>1.4) v*=.20;
	COLOR=vec4(vec3(v)*mix(vec3(1.),vec3(1.,.95,.85),body),edge);
}
