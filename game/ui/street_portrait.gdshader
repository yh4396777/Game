shader_type canvas_item;
render_mode unshaded;
uniform vec4 window;
uniform bool backdrop=false;
uniform bool left=false;
uniform float density=1.0;

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(.132, .103, .171));
	v += dot(v, v.zxy+28.21);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	vec2 p=FRAGCOORD.xy;
	float crumb=grain(floor(p));
	float charcoal=grain(floor(p*vec2(.125,.33)));
	if (backdrop) {
		float edge=left? UV.x : 1.-UV.x;
		edge+=.017*charcoal+.012*crumb+.016*sin(UV.y*31.0);
		float alpha=1.-smoothstep(.76,1.,edge);
		float dust=.02*(crumb-.5)+.014*(charcoal-.5);
		COLOR=vec4(vec3(.046,.056,.061)+dust,alpha*density);
	} else {
		vec2 st=(UV-window.xy)/window.zw;
		float edge=min(min(st.x,1.-st.x),min(st.y,1.-st.y));
		float mask=smoothstep(.004,.065,edge+.025*(charcoal-.5));
		mask*=1.-smoothstep(.69,.99,st.y+.035*(crumb-.5));
		float light=dot(COLOR.rgb,vec3(.28,.61,.11));
		vec3 paint=mix(vec3(.037,.047,.054),vec3(1.,.975,.922),smoothstep(.04,.89,light));
		COLOR=vec4(paint+.031*(crumb-.5),mask*COLOR.a);
	}
}
