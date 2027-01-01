shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://world/face_motion.gdshaderinc"
#include "res://world/anatomy.gdshaderinc"
#include "res://world/lei_hair.gdshaderinc"
#include "res://world/lei_ink.gdshaderinc"
uniform sampler2D canvas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D hide_grain : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D paper_tooth : filter_linear_mipmap, repeat_enable;
uniform sampler2D lei_skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D keeper_atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 paint_coord;
uniform sampler2D uncovered_eye : source_color, filter_linear_mipmap, repeat_disable;
uniform bool bare_eyes=false;
uniform bool close_up=false;
uniform bool lei_actor=false;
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
uniform float patrol_fill=0.;
uniform vec3 relief=vec3(.35,0.,0.);
uniform float visibility=1.;
varying vec3 local;
uniform vec4 body_frame=vec4(0.);
uniform float grounded=0.;
varying vec3 body;

// 两层不等长的擦痕固定在关节局部，随衣袖一起转。远镜低于两像素的排线逐渐并入底色。
vec2 rubbing(vec3 p) {
	vec2 fiber=vec2(dot(p,vec3(.57,.77,.23)),dot(p,vec3(-.83,.29,.56)));
	vec3 soft=texture(paper_tooth,fiber/vec2(254.,630.)).rgb;
	vec3 tooth=texture(paper_tooth,vec2(fiber.y-.36*fiber.x,fiber.x+.83*p.z)/vec2(175.,317.)).rgb;
	float grit=clamp(1.48*(soft.r-.31)+1.17*(tooth.b-.5)+.7*(soft.g-.5),-.5,.5);
	float trace=fiber.x*.103+.24*soft.b+.03*sin(fiber.y*.45)+.05*tooth.g;
	float stroke=1.-smoothstep(.017,.198,abs(fract(trace)-.5));
	stroke=mix(stroke,.21,smoothstep(.25,.6,fwidth(trace)));
	float fine=dot(fiber,vec2(.38,-.15))+.51*soft.b+.24*tooth.r;
	float drag=1.-smoothstep(.035,.24,abs(fract(fine)-.5));
	drag=mix(drag,.27,smoothstep(.20,.52,fwidth(fine)));
	return vec2(grit,stroke*.79+drag*.55);
}

// 在这张立绘的眼线与唇线间取两层不同尺度的颜料差。
// 不把平面上的眼鼻贴到立体脸上，也不继承原画上的固定光源。
float portrait_stroke(vec3 p) {
	float x=.5+.0072*p.z+.0022*p.x;
	float y=mix(face_levels.x,face_levels.z,.45+.008*(25.-p.y));
	vec2 sample_at=portrait.xy+(face_bounds.xy+face_bounds.zw*vec2(1.-x,y))*portrait.zw;
	float fine=dot(texture(canvas,sample_at).rgb,vec3(.28,.59,.13));
	float wash=dot(texture(canvas,sample_at,1.72).rgb,vec3(.28,.59,.13));
	return clamp((fine-wash)/(.072+wash),-.38,.38);
}

// 银鬓顺着发束拐入耳后。帽檐在帽身上有一道折影，不从正面重复到脸上。
vec3 visitor_trim(vec3 dye,vec3 p,float slot) {
	float dry=sin(1.3*p.z+.53*p.y+.29*p.x+sin(.63*p.z-.32*p.y));
	float kink=.24*dry+.31*sin(.17*p.y+.25*p.x);
	if(slot<8.5){
		float t=.39*p.z+.11*p.x+.06*p.y+kink;
		float chalk=west_stroke(t,.15)*smoothstep(-.27,.74,dry);
		float charcoal=west_stroke(1.37*t+.39,.18);
		float temple=smoothstep(11.,19.,abs(p.z))*(1.-smoothstep(1.,18.,p.x));
		return dye*(.91-.25*charcoal+.07*dry)+vec3(.13,.125,.12)*chalk*(.29+.76*features.y+.25*temple);
	}
	float border=p.y+(.11*p.x+.07*p.z)*(1.-smoothstep(43.,73.,p.y));
	float brim=smoothstep(42.,44.,border)*(1.-smoothstep(51.,52.5,border));
	float piping=band(border,51.,.86)+band(border,44.,.81);
	float nap=west_stroke(.30*p.z+.19*p.x+.024*p.y+.07*kink,.19);
	dye*=slot>11.5?vec3(.48,.57,.72):vec3(.88,.89,.86);
	return dye*(1.-.29*brim+.34*piping+.11*dry-.23*nap*brim);
}

void vertex() {
	// Only the field meshes pack gesture tags separately from the paint UV.
	paint_coord=vec3(UV,float(CUSTOM0.z>1.5));
	if(paint_coord.z>.5) UV=CUSTOM0.xy;
	if (UV.x>3.5) VERTEX=articulate(VERTEX,UV,NORMAL);
	else VERTEX=fit_face(VERTEX,COLOR.a,UV);
	if(face_bounds.w>0. && UV.x==4.) VERTEX=visitor_neck(VERTEX);
	if(UV.x>=2. && UV.x<3.5 && pattern.z>0. && UV2.x!=4.) {
		// Ease in at wrist and hem to keep the seams joined to hands and hips.
		float rise=1.-smoothstep(.56,1.,UV.y);
		VERTEX.x*=1.+rise*pattern.w;
		VERTEX.z*=1.+pattern.w*rise*.5*(1.-smoothstep(37.,63.,abs(VERTEX.z)));
	}
	if(paint_coord.z>.5 && (UV.x==4. || UV.x==5. || UV.x==8.)) VERTEX=lei_profile(VERTEX,UV.x);
	local=VERTEX;
	float hem=UV.x>3.5?0.:smoothstep(.65,1.,COLOR.a);
	if(paint_coord.z>.5) hem=CUSTOM0.w*.30;
	VERTEX.x-=hem*step_phase*VERTEX.z*.23;
	VERTEX.z+=hem*step_phase*2.3;
	body=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-body_frame.xyz)*body_frame.w;
}
void fragment() {
	if (visibility<1. && fract(dot(floor(FRAGCOORD.xy),vec2(.75487766,.56984029)))>=visibility) discard;
	// The head stores a second UV chart on skin and eyes. It contains
	// neither a wardrobe finish nor cavity data on either side of the face.
	bool portrait_uv=UV.x>3.5 && UV.x<5.5 && UV2.y>0.;
	vec3 n=normalize(NORMAL);
	if (!portrait_uv && dot(n,VIEW)<0.) n=-n;
	// 工作灯在头顶略靠前。横穿灯下时肩、脸和鞋面依次改变入射角。
	float placed=step(.001,body_frame.w);
	float height=clamp(body.y,0.,1.);
	vec3 key=normalize(vec3(offset,.6,.39)+placed*vec3(-1.55*body.x,.67-1.04*height,-body.z));
	float ndl=max(0.,(dot(n,key)+.22)/1.22);
	float rim=pow(max(0.,1.-abs(dot(n,VIEW))),2.);
	float rain=.5+.5*sin(local.y*.36+sin(local.x*.17)+local.z*.21);
	vec3 cloth;
	bool painted=paint_coord.z>.5;
	// 来客的皮肤、眼球和毛发在第一套 UV 存分件号，第二套留空。
	// 不能拿老雷的肖像 UV 判断来客是否需要衣料排线。
	bool visitor=!painted && face_bounds.w>0. && UV.x>3.5;
	bool eyes=visitor && abs(UV.x-5.)<.1;
	bool bare=visitor && UV.x<7.5;
	bool garment=pattern.z>0. && UV.x>=0. && !painted;
	if (painted) {
		cloth=texture(keeper_atlas,paint_coord.xy).rgb;
	} else if (UV.x>3.5) {
		if(portrait_uv && abs(UV.x-4.)<.1) {
			vec3 dye=texture(lei_skin,UV2).rgb;
			// The reference already carries a portrait light. Retain the
			// scar and beard detail without baking that light into the skin.
			vec3 skin=dye*vec3(.84,.76,.70);
			vec3 throat=vec3(.437,.266,.19)*(.94+.06*rain);
			float under_jaw=1.-smoothstep(2.,17.,local.y);
			throat*=1.-.18*under_jaw*(1.-smoothstep(-12.,6.,local.x));
			cloth=mix(throat,skin,COLOR.a);
		} else if (portrait_uv && abs(UV.x-5.)<.1) {
			vec2 iris=(UV2-vec2(.5,.516))/.45;
			float radius=length(iris);
			vec3 amber=mix(vec3(.035,.022,.016),vec3(.34,.193,.087),smoothstep(.16,.21,radius));
			amber*=1.-.73*smoothstep(.25,.43,radius);
			cloth=mix(amber,vec3(.62,.53,.44),smoothstep(.415,.49,radius));
			cloth*=1.-.44*smoothstep(-.14,.32,iris.y);
			cloth+=vec3(.65,.59,.52)*(1.-smoothstep(.01,.074,length(iris-vec2(.15,.09))));
		} else {
			cloth=pigment(local,UV);
		}
	} else if (garment && UV2.x==4. && UV.x<1.) {
		cloth=texture(cuts,(pattern.xy+UV)/3.).rgb*COLOR.rgb*pattern.z;
	} else if (UV.x>1.99 && pattern.z>0.) {
		vec2 flat_uv=UV-vec2(2.,0.);
		float swatch=pattern.y*3.+pattern.x;
		// The metal brooch, apron strap and fastenings are sewn on one side.
		// The other half takes its fabric from the plain side seam.
		float plain=(1.-smoothstep(-3.,-.45,local.z))*(1.-smoothstep(.32,.55,flat_uv.x));
		// The mesh already carries a raised collar. Use the knit below the
		// pictured collar so the chest doesn't get a second roll of wool.
		if(swatch==0.){
			// 拉头居中，齿链从前襟两侧连续取样，反光带仍在同一条腰线上。
			flat_uv.y+=.155*(1.-smoothstep(.17,.56,flat_uv.y));
			float zipper=.052+.0056*clamp(local.z,-4.,7.);
			flat_uv.x=mix(zipper,flat_uv.x,smoothstep(.05,.21,flat_uv.x));
			plain*=1.-smoothstep(-5.,-2.,local.z);
		} else if(swatch==3. || swatch==6.){
			flat_uv.y=mix(.18+.62*flat_uv.y,flat_uv.y,smoothstep(.15,.50,flat_uv.y));
		} else if(swatch==2.){
			flat_uv.y=.39+.60*flat_uv.y;
		}
		if(swatch==1.){
			// Follow the fabric's straight grain without widening the shirt
			// opening under the neck as the camera passes the shoulder.
			flat_uv.x=.072+.91*flat_uv.x;
		}
		float seam=.0;
		if (swatch==3. || swatch==6.) seam=.052;
		flat_uv.x=mix(seam,1.,flat_uv.x);
		// Pull both sides of a fastened collar from a continuous front.
		// Mirroring the zipper around the sternum creates a false opening.
		if (swatch==3.) {
			float center=1.-smoothstep(.08,.41,flat_uv.x);
			flat_uv.x+=center*(.15+.12*tanh(local.z*.087));
		}
		vec2 patch=(pattern.xy+vec2(.021)+flat_uv*.958)/3.;
		cloth=texture(cuts,patch).rgb;
		if (swatch==7. || swatch==4. || swatch==6. || swatch==5. || swatch==0.) {
			// 拼接两块布的颜色。跨过扣眼时插值 UV 会把整条图案挤到胸前数个像素里。
			patch.x=(pattern.x+.021+(.58+flat_uv.x*.41)*.958)/3.;
			cloth=mix(cloth,texture(cuts,patch).rgb,plain);
		}
		cloth*=COLOR.rgb*pattern.z;
	}else {
		cloth=texture(canvas,portrait.xy+UV*portrait.zw).rgb * COLOR.rgb;
	}
	// Machined fittings use vertex colours, with brushed wear in joint space.
	float finish_id=portrait_uv ? -1. : floor(UV2.x+.5);
	bool alloy=UV.x<0. && (finish_id==0. || finish_id==5.);
	if (UV.x<0. && !painted) {
		float scuff=.5+.5*sin(local.y*1.68+local.x*.39);
		if(UV.y<-.5) scuff=.46+.11*sin(local.y*.84+local.z*.5+3.*sin(local.x*.46));
		cloth=COLOR.rgb*(.78+.16*scuff);
	}
	// The second UV carries material and baked cavity. Grain moves with
	// the part, filtered at street distances. Never sample a screen decal.
	float leather=float(finish_id==1. && !(painted && UV.x>3.5));
	float twill=float(finish_id==2. || finish_id==3. || finish_id==7.);
	float polish=leather*(.45+.62*UV2.y);
	if(leather+twill>0. && !painted){
		vec2 sample_at=vec2(local.x*.72+local.z,local.y+.16*local.z)/84.;
		vec3 swatch=texture(hide_grain,sample_at).rgb;
		float wear=clamp(UV2.y,0.,1.);
		float relief_grain=mix(swatch.b-.5,swatch.r-.27,leather);
		cloth*=.74+.44*wear+.21*relief_grain+.19*(swatch.g-.5);
		cloth+=leather*vec3(.09,.046,.024)*smoothstep(.52,.94,wear);
		polish=leather*(.45+.62*wear+.31*relief_grain);
	}
	// 先按主光、顶光和材质把明暗分组。近景的人脸留住眼眶、胡茬和颧骨的中间调。
	vec2 rub=(painted || close_up || visitor || garment)?vec2(0.):rubbing(local);
	if(garment && !close_up){
		// 底料已有织纹，暗部只留随布走的擦痕，避免再叠两层等距斜线。
		vec2 fibre=vec2(local.z+.57*local.x,local.y+.12*local.z);
		vec3 tooth=texture(paper_tooth,fibre/vec2(153.,224.)).rgb;
		rub.x=clamp(.9*(tooth.r-.31)+.59*(tooth.g-.5),-.31,.31);
	}
	float skin=bare?.73:(portrait_uv?.53:1.);
	bool flesh=bare || (painted && (portrait_uv || finish_id==8.));
	bool beard=painted && abs(UV.x-8.)<.1;
	bool locks=UV.x<0. && finish_id==6. && !painted && lei_actor;
	bool hair=locks || (visitor && abs(UV.x-8.)<.1) || (painted && (finish_id==6. || beard));
	if(locks) cloth=west_hair(COLOR.rgb,UV,UV2,n,local);
	if(visitor && abs(UV.x-4.)<.1) cloth=visitor_ink(cloth,local,portrait_stroke(local));
	if(visitor && (hair || abs(UV.x-9.)<.1 || abs(UV.x-12.)<.1)) cloth=visitor_trim(cloth,local,UV.x);
	if(painted && leather>.5) cloth=vec3(cloth.r*.85,cloth.g*.41,cloth.b*.57);
	if(painted && flesh && abs(UV.x-4.)<.1) cloth=lei_skin_ink(cloth,local,close_up);
	if(beard) cloth=close_up?mix(cloth,vec3(dot(cloth,vec3(.24,.62,.14))),.4):lei_stubble(cloth,local);
	if(hair) rub=vec2(0.);
	float light_plane=dot(n,normalize(key+vec3(.21,.23,-.07)))+.075*rub.x;
	float wash=max((garment || visitor)?.13:.065,fwidth(light_plane)*.59);
	float lit_plane=smoothstep(.44-wash,.49+wash,light_plane);
	float half_plane=smoothstep(.00-wash,.13+wash,light_plane);
	float tone=.22*half_plane+.78*lit_plane;
	if(painted) tone=mix(tone,smoothstep(-.36,.95,light_plane),(flesh || hair)?.96:.79);
	if(visitor || garment) tone=mix(tone,smoothstep(-.33,.95,light_plane),bare?.51:(hair?.76:.44));
	// Low chroma in shadow. Source pigment remains visible on lit folds.
	float luma=dot(cloth,vec3(.24,.67,.09));
	cloth=mix(vec3(luma),cloth,.74+.16*ndl);
	// Edge ink follows the mesh through a turn. Keep broad lit planes
	// warm and reserve the strongest stroke for the shadow silhouette.
	float grain=.5+.5*sin(local.x*.47+local.y*.61+1.73*sin(local.z*.27+local.y*.16));
	float edge_ink=smoothstep(.34,.91,rim)*(.50+.18*grain);
	float ink=1.-edge_ink*(1.-.6*ndl);
	if(flesh) ink=mix(ink,1.,.69);
	if(hair) ink=mix(ink,1.,.86);
	cloth*=ink;
	float falloff=1.+placed*(.18-.69*(1.-height)*(1.-height));
	float shoulder=smoothstep(.46,.85,height)*smoothstep(-.25,.8,n.y);
	float puddle=floor_return.a*(1.-smoothstep(.04,.22,height))*grounded;
	float moisture=max(puddle,wet*(.71+.29*shoulder));
	if (!alloy) cloth*=1.-.19*moisture;
	float halftone=mix(ndl,tone,.65*skin);
	vec3 base=cloth*(skylight*(.68+.22*n.y)+lamp*(.16+.93*halftone)*falloff);
	if(bare) base=cloth*(skylight*(.69+.18*n.y)+lamp*(.17+.86*halftone)*falloff);
	else if(flesh) base=cloth*(skylight*(.87+.11*n.y)+lamp*(.26+.53*halftone)*falloff);
	if(hair) base=cloth*(skylight*(.82+.075*n.y)+lamp*(.14+.51*halftone)*falloff);
	if(eyes) base+=vec3(.62,.57,.45)*(1.-blink)*(1.-smoothstep(.01,.38,
		length(vec2(local.z-sign(local.z)*8.13,local.y-35.6)-vec2(.57,.57))));
	if(UV.x>5.5) base*=.984+.032*grain;
	float floor_view=clamp(.34-.66*n.y,0.,1.);
	base+=cloth*floor_return.rgb*floor_view*(1.+placed*(.66-1.13*height));
	vec3 reflected_key=normalize(vec3(offset,-.71,.4));
	float sheen=pow(max(0.,dot(n,normalize(VIEW+reflected_key))),alloy?18.:7.);
	base+=floor_return.a*sheen*(lamp+.34*skylight)*(alloy?.24:.031+moisture*.11)*(1.-height*.65);
	if (alloy) base+=(skylight*.16+lamp*.35)*pow(max(0.,dot(n,normalize(VIEW+key))),9.);
	// A rear edge exists only where a window or an opening supplies light.
	vec3 back=normalize(vec3(window_light.w,.42,-.70));
	float edge=max(0.,dot(n,back));
	base+=window_light.rgb*edge*(cloth*.88+(.10+.21*moisture)*rim);
	float spec=pow(max(0.,dot(n,normalize(VIEW+key))),mix(11.,19.,moisture));
	float sky_spec=pow(max(0.,dot(n,normalize(VIEW+vec3(.02,.91,-.26)))),9.);
	base+=(lamp*falloff+skylight*.32)*(.065*polish+.165*float(alloy))*spec*spec;
	base+=twill*.043*rim*skylight+float(finish_id==6.)*(painted?.018:.015)*skylight*sky_spec;
	base+=(skylight*.28+lamp*falloff)*(.01+.15*moisture)*spec*(.74+.26*rain);
	base+=skylight*sky_spec*moisture*(.033+.115*shoulder+.085*puddle);
	// Face alpha is the blend to the throat, not a light mask. The lamp
	// points ahead of the hand. Only a little reflected light reaches skin.
	vec3 torch_return=portrait_uv ? cloth*.19 : vec3(.23,.27,.29)*COLOR.a;
	base+=torch_return*torch*max(0.,dot(n,normalize(vec3(.54,-.64,.7))));
	if (dot(spill.rgb,spill.rgb)>0.) {
		vec3 incident = (VIEW_MATRIX*vec4(source_point,1.)).xyz-VERTEX;
		float r=max(.02,length(incident));
		vec3 L=incident/r;
		float shine=pow(max(0.,dot(n,normalize(VIEW+L))),alloy?12.:22.);
		vec3 bounce=cloth*(.13+1.27*max(0.,dot(n,L)))+vec3(shine*(.12+.25*wet+(alloy?.65:0.)));
		base+=spill.rgb*bounce/(.53+.66*r*r);
	}
	// Split planes with a cool rear light and a warm three-quarter key. The
	// near lip is broken up by the mesh grain, never a screen-space outline.
	float silhouette=smoothstep(.04,.52,rim)*smoothstep(-.39,.41,n.y-n.x*.62);
	float cheek=smoothstep(.64,.85,height);
	float side=smoothstep(.16,.72,dot(n,normalize(vec3(.63,.53,.41)))+.02*grain);
	vec3 keylight=vec3(.91,.857,.79)*(.29+.24*cheek);
	base+=relief.x*(cloth*keylight*(.36+1.42*side)+vec3(.164,.202,.218)*silhouette*(.55+.45*grain));
	base+=relief.x*vec3(.068,.051,.036)*side*(.4+.6*cheek);
	float rail=smoothstep(.38,.85,-n.x+.32*n.y)*smoothstep(.15,.74,rim);
	base+=patrol_fill*vec3(.095,.145,.174)*rail*(.55+.45*grain)*smoothstep(.03,.35,height);
	base*=1.-.27*relief.z;
	float pigment=dot(base,vec3(.23,.68,.09));
	base=mix(base,vec3(pigment),.17);
	base*=.88+.13*smoothstep(.16,.39,pigment);
	// 背光面收进冷黑，向光面保留底料与雨水反射。在阴影边界留下断续的压笔。
	float recess=placed*(1.-smoothstep(-.10,.04,body.z));
	float shade=(1.-tone)*(.77+.23*recess);
	float pressure=smoothstep(.01,.43,light_plane)*(1.-lit_plane);
	float grain_value=rub.x*.25-rub.y*(.20+.43*pressure);
	vec3 chalk=mix(vec3(.57,.62,.70),vec3(1.29,1.24,1.18),tone);
	base*=mix(vec3(1.),chalk,skin)*(1.-.17*recess+skin*shade*grain_value);
	// 衣袖、裤脚和墨镜的亮边取自现有天光与窗光，只在朝向光源的窄折面出现。
	float lip=smoothstep(.095,.54,rim)*smoothstep(-.20,.65,n.y-.62*n.x);
	float fold=smoothstep(.35,.85,n.y)*smoothstep(.08,.43,lit_plane);
	vec3 reflected=skylight*vec3(.16,.22,.26)+window_light.rgb*.085;
	float reflected_power=flesh?.14:(painted?.54:1.);
	if(hair) reflected_power=.13;
	base+=reflected*(lip+.40*fold)*(.85+rub.x*.6)*(.40+skin*.60)*reflected_power;
	float facing_lamp=smoothstep(-.19,.45,dot(n.xy,vec2(offset,.68)));
	float key_edge=smoothstep(.055,.33,rim)*(1.-smoothstep(.48,.9,rim));
	base+=(lamp*.145+skylight*.07)*key_edge*facing_lamp*(.85+.52*rub.x)*reflected_power;
	base+=vec3(.014,.022,.032)*shade*(1.-smoothstep(.04,.22,pigment));
	// 地面对半球环境光的遮挡止于靴帮。抬脚时自然脱离遮挡，楼梯由踏板投影接管。
	if(!close_up && lei_actor && (painted || locks || (UV.x<-.5 && UV.y<-.5 && leather>.5))) base=lei_finish(base,cloth,local,n,ndl,light_plane,skylight,lamp,flesh,hair,leather>.5,locks);
	if(close_up){
		float dim=1.-smoothstep(-.14,.77,light_plane);
		base*=1.-(hair?.11:.28)*dim;
		if(leather>.5) base*=vec3(.88,.87,.91);
		if(flesh) base*=vec3(.99,.953,.933);
		base+=vec3(.04,.066,.071)*rim*max(.15,n.y-.41*n.x);
	}
	float contact=grounded*(1.-smoothstep(.0,.058,height));
	base*=1.-contact*(.44-.18*n.y);
	ALBEDO=mix(base,vec3(.074,.097,.112),air*(1.-.56*contact));
}
