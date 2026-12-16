// Only the head surface has a face weight of .27. Eyelids converge on the
// eye line. The lower lip and jaw follow speech with a soft hinge at the ear.
uniform vec2 face_motion = vec2(0.);
vec3 animate_face(vec3 p, float weight) {
	if (abs(weight-.27)>.01) return p;
	float brow=1.-smoothstep(3.,9.,abs(p.y-36.));
	float lids=brow*(1.-smoothstep(10.,21.,abs(p.x+21.)));
	float lip=(1.-smoothstep(15.,21.,p.y))*smoothstep(0.,6.,p.y);
	float jaw=lip*(1.-smoothstep(-26.,-4.,p.x));
	p.y-=face_motion.x*lids*(p.y-36.)*.82;
	p.y-=jaw*face_motion.y*2.7;
	p.x+=jaw*face_motion.y*.9;
	return p;
}
