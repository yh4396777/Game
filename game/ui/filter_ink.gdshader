shader_type canvas_item;
render_mode unshaded;

uniform float amount=1.;
uniform bool deep=false;
uniform bool low=false;

// A dry, continuous brushstroke. The paper grain stays still as the ink retreats.
float grain(vec2 cell) {
	vec3 p=fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec2 p=(UV-.5)*96.;
	float r=length(p);
	float a=atan(p.y,p.x);
	float phase=fract(a/TAU+.25);
	float paper=grain(floor(UV*145.));
	float line=grain(vec2(floor(phase*32.),floor(r*1.5)));
	float fibre=grain(vec2(floor(phase*104.),floor(r*1.5)));
	float drift=sin(a*3.+.3)*.36+sin(a*7.)*.22;
	float d=abs(r-39.+drift)+.74*paper+.89*fibre;
	float track=1.-smoothstep(4.,6.3,d+line*.5);
	float rim=1.-smoothstep(5.9,7.9,d+.6*line);
	float wash=1.-smoothstep(39.,48.,r+paper*.9);
	float lead=phase+.003*(fibre-.5);
	float full=amount<=0.?0.:(amount>=1.?1.:1.-smoothstep(amount-.002,amount+.002,lead));
	float stroke=track*full;
	vec3 charcoal=vec3(.053,.068,.071);
	vec3 dry=mix(vec3(.32,.33,.32),vec3(.39,.4,.39),paper);
	vec3 chalk=low?vec3(1.,.57,.32):vec3(.96,.91,.79);
	if(deep) {
		dry=vec3(.31,.32,.33);
		chalk=low?vec3(1.,.74,.42):vec3(1.,.99,.95);
	}
	vec3 pigment=mix(dry,chalk*(.88+.12*line+.06*fibre),full);
	vec3 color=mix(charcoal,pigment,track);
	float opacity=max(rim,max(stroke,wash*(deep?.996:.93)));
	COLOR=vec4(color,opacity);
}
