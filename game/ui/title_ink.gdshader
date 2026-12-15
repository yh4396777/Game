shader_type canvas_item;
void fragment(){
	vec2 p = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	float fleck = fract(sin(dot(mod(p,vec2(182.,133.)),vec2(17.19,46.2)))*8431.781);
	float wear = smoothstep(.92,.998,fleck)*(.55+.36*sin(p.y*.13+p.x*.04));
	COLOR.a *= 1.0-wear;
	COLOR.rgb *= .98-.09*sin(p.y*.084+p.x*.018);
}
