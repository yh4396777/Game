// Fixed material slots on the CC0 anatomical meshes. Positions and fine
// shading stay in the joint's space even when the camera crosses the nose.
uniform vec4 features=vec4(.97,.27,.065,0.);
uniform vec2 grip=vec2(.2);
// Local half-extents at the left hand. Equal axes indicate a round handle.
uniform vec2 held_size=vec2(0.);
uniform float blink=0.;
uniform float utterance=0.;
uniform float smile=0.;
float band(float x,float center,float width) {
	return 1.-smoothstep(.1,1.,abs(x-center)/width);
}
mat2 knuckle(float angle) {
	return mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
}
vec3 articulate(vec3 p,vec2 slot,inout vec3 n) {
	if(slot.x>5.5 && slot.x<7.5){
		float side=slot.x<6.5?1.:-1.;
		float hold=side>0.?grip.x:grip.y;
		float thumb=smoothstep(.22,.9,slot.y);
		float finger=1.-thumb;
		float wrist=smoothstep(8.,24.,-p.y);
		// Flex the distal joint before the knuckles. Both rotations carry
		// their own normals and die out smoothly across each joint ring.
		mat2 distal=knuckle(side*hold*finger*1.57*smoothstep(27.,35.,-p.y));
		mat2 base=knuckle(side*hold*finger*wrist*.66);
		vec2 tip=vec2(-31.,-side*5.);
		vec2 joint=vec2(-22.,-side*3.);
		p.yz=distal*(p.yz-tip)+tip;
		p.yz=base*(p.yz-joint)+joint;
		n.yz=base*distal*n.yz;
		p+=vec3(7.,7.5,-9.*side)*hold*thumb*wrist;
		// Oppose the thumb against the handle instead of letting curled
		// fingertips pass through it. A thin page needs a flatter pinch.
		vec2 extent=side>0.?held_size:vec2(4.75);
		if(extent.x>0. && hold>.35){
			vec2 axis=vec2(-18.,-11.*side);
			vec2 delta=p.yz-axis;
			float arc=smoothstep(.20,.53,thumb)*(1.-smoothstep(.8,1.,thumb))*smoothstep(.35,.81,hold);
			delta.x+=arc*hold*3.;
			p.y+=arc*hold*3.;
			vec2 q=abs(delta/extent);
			float d=extent.x==extent.y?length(q):max(q.x,q.y);
			vec2 lift=delta*(1./max(.05,d)-1.);
			p.yz+=lift*(1.-step(1.,d))*smoothstep(.35,.81,hold);
		}
	}
	if(abs(slot.x-4.)<.1){
		float lid=band(p.y,37.6,3.4)*band(abs(p.z),8.4,6.)*(1.-smoothstep(-25.,-19.,p.x));
		p.y-=blink*lid*2.6;
		if(smile>0.){
			float cheek=band(abs(p.z),10.,8.)*(1.-smoothstep(-24.,-10.,p.x));
			p.y+=smile*cheek*(1.84*band(p.y,16.,9.)+.61*band(p.y,31.,6.));
		}
		if(utterance>0.){
			// 下颌向耳根回收。上唇固定，运动在耳前、嘴角与咽喉逐渐消失。
			float chin=(1.-smoothstep(-26.,-7.,p.x))*(1.-smoothstep(13.6,16.7,p.y));
			chin*=smoothstep(-7.,2.,p.y)*(1.-smoothstep(9.,22.,abs(p.z)));
			p.xy+=vec2(.66,-2.35)*utterance*chin;
		}
	}
	return p;
}

// 来客头模的下端接在领口里。个别宽脸底环仍带着肩头两翼，
// 转头时会穿出领口。仅收颈根，保留下颌、耳朵和不同人物的脸宽。
vec3 visitor_neck(vec3 p) {
	float base=1.-smoothstep(-.8,4.7,p.y);
	float width=abs(p.z);
	p.z-=sign(p.z)*max(0.,width-15.1)*base*.92;
	return p;
}

// 墨线随眉弓、眼袋和颧骨走。年龄来自原角色的鬓色，日晒沿鼻梁和颧骨加深。
// grain 只取自该角色肖像的局部笔触，灯光和五官仍由头模给出。
vec3 visitor_ink(vec3 dye,vec3 p,float grain) {
	float z=abs(p.z);
	float y=p.y;
	float age=features.y;
	float tanline=features.z;
	float front=1.-smoothstep(-20.,-7.,p.x);
	float side=band(z,10.,8.);
	float wear=(.24+.82*age+.57*tanline)*front;
	float lid=front*side*band(y,36.9-.027*(z-9.)*(z-9.),.92);
	float waterline=front*side*band(y,33.2+.036*(z-9.)*(z-9.),.68);
	float brow=front*band(z,9.,7.6)*band(y,39.2+.33*z-.020*z*z,.97+tanline);
	float bag=side*band(y,31.4+.074*(z-9.)*(z-9.),.72);
	float fold=band(z,7.+.46*(21.-y),.94)*band(y,18.,6.);
	float bridge=band(z,1.8+.26*(y-40.),.63)*band(y,41.9,4.7);
	float arch=band(z,3.,9.)*band(y,46.5+.48*sin(.4*z),.63);
	float ridge=front*band(z,11.,8.)*band(y,28.+.23*z,2.4);
	float nose=front*band(z,3.,1.94)*band(y,23.2,.97);
	float whisker=front*band(z,4.,8.)*band(y,20.3-.24*z,2.3)*features.x;
	float stubble=(1.-smoothstep(10.,16.+.41*z,y))*smoothstep(0.,9.,y)*features.x;
	dye*=1.-.49*lid-.24*brow-.34*nose-.20*whisker;
	dye*=1.-wear*(.31*bag+.34*fold+.23*bridge+.17*arch);
	dye+=vec3(.082,.062,.039)*(ridge+.72*waterline);
	dye+=vec3(.058,.018,.008)*tanline*front*side*band(y,30.,13.);
	dye*=1.+grain*(.28+.29*age+.67*(stubble+whisker));
	return dye;
}

vec3 pigment(vec3 p,vec2 slot) {
	float z=abs(p.z);
	float noise=sin(1.63*p.z+1.1*p.y+sin(.8*p.x))*.34+cos(.9*p.x+.73*p.y)*.33;
	noise+=.33*sin(p.y*.28+.57*p.x-.34*p.z+cos(p.x*.39-p.z*.62)*1.3);
	vec3 hair=mix(vec3(.077,.061,.05),vec3(.47,.44,.41),features.y);
	if(slot.x>13.5) {
		float rib=.82+.09*cos(.88*p.z+.046*p.y)+noise*.084;
		float collar=band(p.y,117.+.45*z,2.7);
		return vec3(.146,.16,.17)*(rib+.24*collar)*(1.-slot.y*.39);
	}
	if(slot.x>11.5) return vec3(.205,.153,.113)*(.58+.58*slot.y+.06*noise);
	if(slot.x>10.5) return vec3(.196,.444,.36)*(.94+.08*noise);
	if(slot.x>9.5) return vec3(.78,.64,.39)*(.88+.09*noise);
	if(slot.x>8.5) return vec3(.137,.152,.192)*(.36+.81*slot.y+.045*noise);
	if(slot.x>7.5){
		float brush=.5+.5*sin(p.z*2.1+p.y*.43+sin(p.x*.41)*1.5);
		float strand=cos(p.y*2.1+p.z*.73+p.x*.57+sin(p.x*.31)*3.1);
		brush*=.53+.27*strand+.17*noise;
		return hair*(.84+.29*slot.y+.18*brush+.09*noise)+vec3(.042,.057,.086)*brush;
	}
	vec3 skin=mix(vec3(.64,.399,.273),vec3(.49,.27,.187),features.z*2.3);
	if(slot.x>5.5){
		float wear=.93+.036*noise+.042*sin(1.18*p.y);
		if(slot.x<6.5 && features.x>.95) return vec3(.21,.245,.246)*wear;
		return skin*wear*mix(.59,.89,smoothstep(1.,14.,-p.y));
	}
	if(slot.x>4.5){
		float iris=smoothstep(1.35,2.,slot.y);
		return mix(vec3(.048,.032,.023),vec3(.68,.60,.49),iris);
	}
	float front=1.-smoothstep(-24.,-9.,p.x);
	float y=p.y-smile*front*band(z,10.,8.)*(1.84*band(p.y,16.,9.)+.61*band(p.y,31.,6.));
	float orbit=front*band(z,8.6,9.1);
	float eye=orbit*band(y,35.9,5.);
	float brow=orbit*band(y,39.6+.20*z-.012*z*z,2.);
	float lips=front*band(z,0.,10.4)*band(y,15.9-.036*z,2.9);
	float nose=front*band(y,23.,1.9)*band(z,3.2,2.3);
	float flush=band(y,27.,8.)*band(z,12.,9.);
	float crow=band(z,15.,5.)*front*band(y,33.1+.23*z,1.);
	float cheekbone=band(z,12.,9.)*front*band(y,26.+.29*z,4.);
	float under_eye=band(z,10.,6.)*front*band(y,31.+.06*z,1.1);
	float temple=band(z,15.,7.)*front*band(y,39.,6.);
	float crease=front*band(z,7.+(20.-y)*.61,1.6)*band(y,18.,5.);
	// Skin needs aperiodic, low-amplitude grain. The longer strokes in
	// hair and in the coat read as diagonal beard marks on bare cheeks.
	vec3 cells=fract(floor(p*2.)*vec3(.1031,.1030,.0973));
	cells+=dot(cells,cells.yzx+33.33);
	float pores=fract((cells.x+cells.y)*cells.z)-.5;
	vec3 face=skin*(.98+.026*pores-.37*eye-.43*nose+.09*cheekbone-.12*temple);
	face*=1.-(.44+.64*features.y)*(.14*crow+.22*under_eye+.18*crease)-smile*(.18*crow+.13*crease);
	face+=vec3(.039,-.013,-.012)*flush;
	face=mix(face,vec3(.45,.176,.145),lips*(.71+.18*features.w));
	face*=1.-front*band(z,0.,10.2)*band(y,16.1+.04*z,.75)*.47;
	face=mix(face,hair*.75,brow*.98);
	float stubble=(1.-smoothstep(13.,21.+z*.52,y))*smoothstep(2.,7.,y);
	float moustache=band(y,20.3-.24*z,3.1)*band(z,0.,12.);
	float jaw=max(moustache*front,stubble*(1.-smoothstep(-6.,3.,p.x)));
	face=mix(face,hair*(.93+.21*pores)+vec3(.025,.031,.036),features.x*jaw*(1.-lips));
	face*=1.-front*band(z,0.,10.1)*band(y,15.3+.06*z,.95)*.58;
	if(utterance>0.){
		float width=1.-smoothstep(4.2,9.,z);
		float gap=abs(y-15.86-.032*z+.98*utterance);
		float radius=(.32+1.41*utterance)*width;
		float inside=(1.-smoothstep(.51*radius,radius+.25,gap))*front*width;
		face=mix(face,vec3(.062,.026,.021),inside*smoothstep(0.,.24,utterance));
	}
	face*=1.-.23*band(p.x,-6.,4.)*band(z,20.,4.)*band(y,30.,7.);
	face*=.61+.39*smoothstep(-7.,13.,y);
	return face;
}
