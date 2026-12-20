// 减弱原画中两侧都比中心暗的细雨丝。保留窗灯、云边和码头轮廓。
vec3 quiet_streaks(vec3 left, vec3 right, vec3 paint, float rainfall) {
	vec3 neighbor = max(left,right);
	float line = min(paint.r-neighbor.r,min(paint.g-neighbor.g,paint.b-neighbor.b));
	float mask = smoothstep(.003,.019,line)*(1.-smoothstep(.065,.19,line));
	return paint-vec3(max(0.,line)*mask*(1.-rainfall*.33));
}
