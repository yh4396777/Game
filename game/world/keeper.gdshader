shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://world/face_motion.gdshaderinc"
uniform sampler2D canvas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D uncovered_eye : source_color, filter_linear_mipmap, repeat_disable;
uniform bool bare_eyes=false;
uniform vec3 skylight=vec3(.83,.9,1.);
uniform vec3 lamp=vec3(.58,.42,.3);
uniform float offset=0.;
uniform float wet=0.;
uniform float step_phase = 0.;
uniform float torch=0.;
uniform vec3 source_point=vec3(0.);
uniform vec4 spill=vec4(0.);
uniform vec4 window_light=vec4(0.);
uniform vec4 floor_return=vec4(.035,.026,.021,0.);
uniform vec4 portrait=vec4(0.,0.,1.,1.);
uniform sampler2D cuts : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pattern=vec4(0.);
uniform float air=0.;
uniform float visibility=1.;
varying vec3 local;

void vertex() {
	VERTEX=fit_face(VERTEX,COLOR.a,UV);
	if(UV.x>=2. && pattern.z>0.) {
		// Ease in at wrist and hem to keep the seams joined to hands and hips.
		float rise=1.-smoothstep(.56,1.,UV.y);
		VERTEX.x*=1.+rise*pattern.w;
		VERTEX.z*=1.+pattern.w*rise*.5*(1.-smoothstep(37.,63.,abs(VERTEX.z)));
	}
	local=VERTEX;
	float hem=smoothstep(.65,1.,COLOR.a);
	VERTEX.x-=hem*step_phase*VERTEX.z*.23;
	VERTEX.z+=hem*step_phase*2.3;
}
void fragment() {
	if (visibility<1. && fract(dot(floor(FRAGCOORD.xy),vec2(.75487766,.56984029)))>=visibility) discard;
	vec3 n=normalize(NORMAL);
	if (dot(n,VIEW)<0.) n=-n;
	vec3 key=normalize(vec3(offset,.6,.39));
	float ndl=max(0.,(dot(n,key)+.22)/1.22);
	float rim=pow(max(0.,1.-abs(dot(n,VIEW))),2.);
	float rain=fract(sin(dot(floor(local.xy*2.),vec2(12.922,78.7)))*4398.1);
	vec3 cloth;
	if (UV.x>1.99 && pattern.z>0.) {
		vec2 flat_uv=UV-vec2(2.,0.);
		float swatch=pattern.y*3.+pattern.x;
		// The metal brooch, apron strap and fastenings are sewn on one side.
		// The other half takes its fabric from the plain side seam.
		float plain=(1.-smoothstep(-3.,1.,local.z))*(1.-smoothstep(.32,.55,flat_uv.x));
		float seam=.0;
		if (swatch==0. || swatch==3. || swatch==6.) seam=.052;
		flat_uv.x=mix(seam,1.,flat_uv.x);
		if (swatch==7. || swatch==4. || swatch==6. || swatch==5. || swatch==0.) {
			flat_uv.x=mix(flat_uv.x,.58+flat_uv.x*.41,plain);
		}
		vec2 patch=(pattern.xy+vec2(.021)+flat_uv*.958)/3.;
		cloth=texture(cuts,patch).rgb*COLOR.rgb*pattern.z;
	}else {
		cloth=texture(canvas,portrait.xy+UV*portrait.zw).rgb * COLOR.rgb;
		// The owner's painted head has dark glass in the source. Blend in
		// the unframed eye socket and restore the temple behind the arms.
		if (bare_eyes && abs(COLOR.a-.27)<.01) {
			vec2 uv=UV;
			float lens=(1.-smoothstep(.283,.336,uv.x))*smoothstep(.245,.30,uv.y)*(1.-smoothstep(.419,.46,uv.y));
			float arm=(1.-smoothstep(.49,.555,uv.x))*(1.-smoothstep(.014,.038,abs(uv.y+.112*uv.x-.35)));
			vec3 temple=texture(canvas,uv+vec2(0.,.051)).rgb;
			cloth=mix(cloth,temple*COLOR.rgb,arm);
			vec2 eye_uv=vec2(.2335+(.50*abs(local.z)-6.)*.009, .3495+(.0-local.y+35.)*.0125);
			vec3 eye=texture(uncovered_eye,eye_uv).rgb*vec3(.53,.43,.39);
			cloth=mix(cloth,eye*COLOR.rgb,lens);
		}
	}
	// Machined fittings use vertex colours, with brushed wear in joint space.
	bool alloy=UV.x<0.;
	if (alloy) {
		float scuff=.5+.5*sin(local.y*1.68+local.x*.39);
		cloth=COLOR.rgb*(.78+.16*scuff);
	}
	// Low chroma in shadow. Source pigment remains visible on lit folds.
	float luma=dot(cloth,vec3(.24,.67,.09));
	cloth=mix(vec3(luma),cloth,.74+.16*ndl);
	vec3 base=cloth*(skylight*(.69+.21*n.y)+lamp*(.16+.93*ndl));
	float floor_view=clamp(.34-.66*n.y,0.,1.);
	base+=cloth*floor_return.rgb*floor_view;
	vec3 reflected_key=normalize(vec3(offset,-.71,.4));
	float sheen=pow(max(0.,dot(n,normalize(VIEW+reflected_key))),alloy?18.:7.);
	base+=floor_return.a*sheen*(lamp+.34*skylight)*(alloy?.24:.028+wet*.082);
	if (alloy) base+=(skylight*.16+lamp*.35)*pow(max(0.,dot(n,normalize(VIEW+key))),9.);
	// A rear edge exists only where a window or an opening supplies light.
	vec3 back=normalize(vec3(window_light.w,.42,-.70));
	float edge=max(0.,dot(n,back));
	base+=window_light.rgb*edge*(cloth*.88+(.10+.21*wet)*rim);
	float spec=pow(max(0.,dot(n,normalize(VIEW+key))),14.);
	base+=(skylight*.28+lamp)*(.012+.105*wet)*spec*(.48+.52*rain);
	base+=vec3(.23,.27,.29)*torch*max(0.,dot(n,normalize(vec3(.54,-.64,.7))))*COLOR.a;
	if (dot(spill.rgb,spill.rgb)>0.) {
		vec3 incident = (VIEW_MATRIX*vec4(source_point,1.)).xyz-VERTEX;
		float r=max(.02,length(incident));
		vec3 L=incident/r;
		float shine=pow(max(0.,dot(n,normalize(VIEW+L))),alloy?12.:22.);
		vec3 bounce=cloth*(.13+1.27*max(0.,dot(n,L)))+vec3(shine*(.12+.25*wet+(alloy?.65:0.)));
		base+=spill.rgb*bounce/(.53+.66*r*r);
	}
	ALBEDO=mix(base,vec3(.074,.097,.112),air);
}
