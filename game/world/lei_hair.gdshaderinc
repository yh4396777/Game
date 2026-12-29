// 近景有墨线和逆光下的银丝，低于一个像素的擦笔渐隐，避免走动时闪烁。
float west_stroke(float trace,float width) {
	float blur=max(.012,fwidth(trace));
	float edge=abs(fract(trace)-.5);
	return (1.-smoothstep(.25*width,width+.58*blur,edge))*(1.-smoothstep(.27,.61,blur));
}

// 横向位置和沿束进度都钉在发束上。错开亮笔与压痕，发根和耳后用深色收住。
vec3 west_hair(vec3 cloth,vec2 uv,vec2 uv2,vec3 n,vec3 position) {
	float t=uv.y;
	float across=uv2.y;
	float tooth=sin(dot(position,vec3(1.31,.9,1.52))+1.1*sin(position.y*2.3+position.z*1.7));
	float flow=across+.042*sin(12.*t+3.8*across)+.015*cos(21.*t-5.*across);
	float trace=8.3*flow+.27*sin(22.*flow+6.*t)+.083*tooth;
	float dry=smoothstep(-.38,.68,.47*sin(26.*t+17.*across)+.5*cos(11.*t-23.*across)+.32*tooth);
	float charcoal=west_stroke(trace,.128);
	float scratch=west_stroke(trace*2.23-.71*t,.106);
	float chalk=west_stroke(trace+.26+.13*sin(9.*t+flow*12.),.128)*dry;
	float band=.87+.09*sin(16.*flow+8.*t)+.15*tooth;
	float silver=smoothstep(15.,48.,position.y)*(1.-.53*smoothstep(6.,28.,position.x));
	float temple=smoothstep(13.,22.,abs(position.z))*(1.-smoothstep(0.,23.,position.x));
	float crest=1.-smoothstep(48.,69.,position.y);
	float shine=.63+.37*smoothstep(-.14,.65,n.y+.21*n.z);
	vec3 under=vec3(.038,.036,.037);
	vec3 dye=cloth*band*vec3(.96,.93,.91)*(1.+.33*temple+.11*crest)+under;
	dye+=vec3(.25,.22,.19)*chalk*(.24+.76*silver)*shine;
	float roots=(1.-smoothstep(-25.,-17.,position.x))*(1.-smoothstep(51.,56.,position.y));
	dye+=vec3(.115,.082,.061)*roots*(1.-smoothstep(.08,.66,t));
	return mix(dye,under,(.26+.55*dry)*charcoal+.37*scratch*(1.-dry));
}
