shader_type canvas_item;
render_mode unshaded;

// Distances in logical pixels. The card's margins stay solid even on the
// wet side. Only the narrow outside strip needs the broken fibre outline.
uniform vec2 extent;
uniform vec2 origin;
uniform float progress = 1.0;
uniform float opacity = .94;
uniform float spread = 1.0;
uniform sampler2D scenes : source_color, filter_linear, repeat_disable;
uniform vec4 crop;
uniform int subject = -1;
uniform bool still = false;
uniform bool meal = true;
uniform bool water = true;
uniform bool collected = false;
uniform vec4 ink : source_color;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float wash(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			   mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y)-.5;
}

void fragment() {
	vec2 p=UV*(extent+vec2(168.,128.))-vec2(84.,64.);
	vec2 gap=min(p,extent-p);
	float edge=min(gap.x,gap.y);
	float body=1.;
	float bloom=0.;
	float damp=0.;
	float density=opacity;
	if(edge<22.) {
		float west=1.-smoothstep(-4.,extent.x*.5,p.x);
		float strength=spread*(.19+.81*west);
		float broad=wash(p*.012)*38.+wash(p*.029)*17.;
		float fine=wash(p*.134)*8.+wash(p*vec2(.54,1.12))*4.;
		float tooth=hash(floor(p))-.5;
		float wiggle=(broad+fine)*strength+fine*.29+tooth*2.8;
		float coast=edge+8.+wiggle;
		// The wash dries at the data edge. Streaks break across the wet side.
		body=smoothstep(-2.-strength*7.,4.,coast);
		damp=1.-smoothstep(0.,15.,abs(coast));
		float fringe=edge+strength*(33.+1.4*broad-fine)+10.;
		bloom=(.16*smoothstep(-9.,6.,fringe)+.19*smoothstep(-18.,2.,coast))*smoothstep(-63.,-45.,edge);
		density=max(opacity*body,bloom*smoothstep(.18,.99,progress));
	}
	float distance_to_source=length((p-origin)/extent);
	if(progress<1.) {
		float t=progress*4.5;
		float front=distance_to_source*.58+wash(p*.014)*.18;
		density*=.19+.81*smoothstep(front-.35,front+.12,t);
	}
	vec3 base=ink.rgb*(1.-.43*damp);
	if(subject>=0) {
		vec2 uv=(p-crop.xy)/crop.zw;
		if(all(greaterThan(uv,vec2(.001))) && all(lessThan(uv,vec2(.999)))) {
			vec2 cell=vec2(float(subject%3),float(subject/3));
			vec3 picture=texture(scenes,(cell+uv*.98+.01)/3.).rgb;
			vec2 rim=min(uv,1.-uv);
			float fibres=wash(p*.047)*.085+wash(p*.132)*.037;
			float bleed=smoothstep(.0,.175,min(rim.x,rim.y)+fibres);
			bleed*=1.-smoothstep(.70,1.,uv.x+fibres);
			bleed*=smoothstep(.10,.68,progress+fibres-.12*uv.x);
			if(subject==4) {
				if(!water) bleed*=smoothstep(.38,.48,uv.x);
				if(!meal) bleed*=1.-smoothstep(.37,.47,uv.x)*smoothstep(.45,.57,uv.y);
			}
			if(subject==0 && collected) {
				// A pale, dry patch on the planks after the last crate was removed.
				vec2 q=uv-vec2(.68,.77);
				float trace=length(vec2(q.x+.92*q.y,q.y)*vec2(1.,2.));
				picture+=vec3(.045,.032,.021)*(1.-smoothstep(.105,.129,trace+fibres*.24));
			}
			if(subject==7 && !still) {
				float t=fract(TIME*.163);
				vec2 q=uv-vec2(.29-.047*t,.19+t*.52);
				picture+=vec3(.15,.16,.17)*(1.-smoothstep(.001,.008,length(q*vec2(1.,.38))))*sin(t*3.14159);
			}
			// Light only, never displace the painted objects.
			if(subject<=2 && !still) {
				float band=smoothstep(.45,.68,uv.y)*(1.-smoothstep(.65,.92,uv.y));
				picture*=1.+band*.13*sin(uv.y*164.+sin(uv.y*65.)+TIME*2.3);
			}
			base=mix(base,picture*.86,bleed*body);
		}
	}
	COLOR=vec4(base,density*COLOR.a);
}
