// 面部塑形与刻线在头骨局部空间着色，三维转身与光照保持独立。
float lei_oval(vec2 p,vec2 origin,vec2 extent){
	vec2 d=(p-origin)/extent;
	return exp(-dot(d,d));
}
vec3 lei_profile(vec3 p,float id) {
	float z=abs(p.z);
	float front=1.-smoothstep(-26.,-7.,p.x);
	float nose=lei_oval(vec2(z,p.y),vec2(0.,25.8),vec2(4.4,6.4));
	float chin=lei_oval(vec2(z,p.y),vec2(0.,7.),vec2(14.,6.8));
	float gaze=smoothstep(3.,5.5,z)*(1.-smoothstep(12.,16.,z));
	float brow=lei_oval(vec2(z,p.y),vec2(7.,39.5),vec2(10.,4.8));
	float socket=lei_oval(vec2(z,p.y),vec2(8.,35.),vec2(7.,2.6));
	float jaw=1.-smoothstep(9.,22.,p.y);
	if(id==8.){
		// 保留上唇与下颌的蓬松度，往耳前梳短两颊的胡须，露出伤疤的下端。
		float trim=smoothstep(8.,15.,z)*smoothstep(11.,27.,p.y)*(1.-smoothstep(-16.,-9.,p.x));
		p.y-=3.9*trim;
		p.x+=1.40*trim;
		p.z*=1.-.009*trim;
	}
	p.z*=1.+.099*jaw*front+.047*lei_oval(vec2(p.x,p.y),vec2(-16.,27.),vec2(12.,6.));
	p.x+=front*(-2.9*nose-2.5*chin-1.14*brow+.86*socket);
	if(id!=5.) p.y+=front*gaze*clamp((35.25-p.y)*.4,-.86,.48)*exp(-pow(abs((p.y-35.2)*.32),2.));
	p.y+=front*(smoothstep(2.,13.,z)-.70)*1.95*smoothstep(30.,37.,p.y)*(1.-smoothstep(40.,47.,p.y));
	p.y-=front*(1.35*nose+2.45*chin+smoothstep(4.,11.,z)*lei_oval(vec2(z,p.y),vec2(8.,15.),vec2(7.,3.))*.76);
	return p;
}
// 带收锋的笔触。用局部投影固定笔迹，缩到街景时合并细纹。
float lei_cut(vec2 p,vec2 a,vec2 b,float size,float blur){
	vec2 v=b-a;
	float t=clamp(dot(p-a,v)/dot(v,v),0.,1.);
	float d=length(p-a-t*v);
	float w=size*(.36+2.52*t*(1.-t));
	return (1.-smoothstep(max(0.,w-blur),w+blur,d))*min(1.,w/blur);
}
vec3 lei_skin_ink(vec3 c,vec3 p,bool close_up){
	float z=abs(p.z);
	vec2 u=vec2(.84*(p.x+26.)+.55*(z-16.),p.y);
	float grain=sin(dot(p,vec3(5.91,2.2,3.62))+.64*sin(p.y*4.1));
	float blur=max(.04,.55*length(fwidth(u)));
	vec2 f=vec2(z,p.y);
	float plane=1.-smoothstep(-22.,-11.,p.x);
	// 额纹、眉骨下和眼睑下的重墨避开眼球。
	float fold=lei_cut(f,vec2(.55,39.),vec2(1.9,46.5),.24,blur);
	fold+=lei_cut(f,vec2(.7,46.4),vec2(10.,47.7),.14,blur);
	fold+=lei_cut(f,vec2(.2,48.9),vec2(8.,49.6),.15,blur);
	fold+=lei_cut(f,vec2(4.5,32.2),vec2(8.9,31.1),.19,blur);
	fold+=lei_cut(f,vec2(8.6,31.1),vec2(13.6,32.9),.15,blur);
	fold+=lei_cut(f,vec2(4.8,24.5),vec2(10.1,18.6),.19,blur);
	fold+=lei_cut(u,vec2(-2.,34.8),vec2(4.7,36.4),.19,blur);
	fold+=lei_cut(u,vec2(-2.,34.2),vec2(3.4,33.2),.17,blur);
	float brow=lei_oval(f,vec2(7.,36.4+.35*(z-7.)),vec2(8.,1.97));
	c*=vec3(.86,.79,.75)*(1.-plane*(.46*brow+.62*clamp(fold,0.,1.)));
	// 只有左颊带有断续旧伤。下端向颧骨内收，交叉细痕朝耳侧。
	u.x+=.071*grain;
	float h=lei_cut(u,vec2(9.5,35.8),vec2(4.9,29.7),.32,blur);
	h=max(h,lei_cut(u,vec2(5.4,30.5),vec2(2.8,26.5),.43,blur));
	h=max(h,lei_cut(u,vec2(2.9,27.),vec2(2.2,22.3),.26,blur));
	h=max(h,lei_cut(u,vec2(-1.8,28.1),vec2(7.8,24.7),.21,blur));
	h=max(h,lei_cut(u,vec2(2.8,31.6),vec2(7.6,29.6),.16,blur));
	float nick=lei_cut(u,vec2(4.6,29.9),vec2(2.3,26.7),.22,blur);
	float scar=lei_oval(u,vec2(4.5,28.6),vec2(2.5,5.));
	if(p.z>8.) {
		c*=1.-scar*vec3(.04,.19,.21);
		c+=vec3(.21,.12,.073)*nick;
		c=mix(c,c*vec3(.31,.16,.21),h);
	}
	if(close_up) return c*(1.-.23*(1.-smoothstep(4.,21.,p.y)));
	float cheek=lei_oval(u,vec2(3.,24.),vec2(8.,8.));
	float rake=west_stroke(u.y*1.10+u.x*.57+.073*grain+.08*sin(u.x*2.),.18);
	c*=1.-cheek*rake*(.26+.16*grain);
	float beard_edge=lei_oval(u,vec2(6.,18.),vec2(8.,5.));
	c*=1.-beard_edge*rake*.27;
	float whisker=west_stroke(.67*u.x+1.31*u.y+.053*grain,.17);
	c+=vec3(.13,.12,.10)*whisker*beard_edge*smoothstep(-.2,.7,grain);
	c*=1.-.27*(1.-smoothstep(4.,21.,p.y));
	return c;
}
vec3 lei_stubble(vec3 c,vec3 p){
	float grey=dot(c,vec3(.25,.59,.16));
	float salt=.5+.5*sin(4.4*p.z+1.36*p.x-.73*p.y+sin(p.x*2.));
	return mix(c,vec3(grey),.48)*vec3(.82,.85,.88)*(.87+.31*salt);
}
vec3 lei_finish(vec3 b,vec3 cloth,vec3 p,vec3 n,float lit,float lp,vec3 sky,vec3 key,bool face,bool hair,bool hide,bool locks){
	if(locks) return max(vec3(.011),b*vec3(.90,.97,1.05)-.022);
	if(!face && !hair && !hide) return b;
	float rag=sin(p.y*6.2+p.x*3.8+1.7*sin(p.z*4.9+p.y*1.26)+.75*sin(3.*p.x+p.y));
	float hatch=west_stroke(p.y*.82+.51*p.x-.23*p.z+.065*rag+.12*sin(.7*p.x+.8*p.y),.16);
	if(face){
		float contour=west_stroke(.83*p.x-.37*p.y+.47*p.z+.11*rag,.13);
		hatch=contour*(.56+.44*rag)*smoothstep(12.,26.,p.y);
	}
	float shadow=1.-smoothstep(.07,.28,lp+.042*rag);
	float edge=1.-smoothstep(.06,.42,abs(n.z));
	float light=smoothstep(.15,.75,lit);
	b*=1.-(.22+.12*hatch)*shadow-.055*hatch+.035*rag;
	if(hide){
		// 固定在皮面上的浅色断擦痕，在受光的大褶处聚集。
		float brush=p.y*.67+.41*p.z+.21*p.x+.24*sin(.37*p.x+p.z*.3);
		float stroke=west_stroke(brush+.06*rag,.22);
		float rough=sin(p.z*2.13+p.x*1.9+1.4*sin(p.y*.61)+rag);
		float wear=.5+.5*sin(p.z*.88+.62*p.y+.66*sin(p.x*.75)+sin(.63*p.y+rag*.45));
		float crack=smoothstep(.39,.91,rough)*stroke*wear;
		b*=vec3(.82,.88,.95)*(.96+.04*rough-.16*hatch*wear);
		b+=vec3(.133,.062,.035)*crack*(.45+lit);
	}
	b*=1.-edge*(.53-.32*light);
	b+=key*edge*light*(.26+.14*rag);
	return max(b,vec3(.012,.014,.021));
}
