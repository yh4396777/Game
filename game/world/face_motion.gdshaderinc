// UV rectangle on the original portrait sheet, and the measured levels of
// the eye, nose, lips and chin in the selected head study.
uniform vec4 face_bounds = vec4(0.);
uniform vec4 face_levels = vec4(0.);
uniform vec4 head_shape = vec4(0.);

vec3 fit_face(vec3 p, float weight) {
	if (abs(weight-.27)>.01) return p;
	float front=1.-smoothstep(-21.,-4.,p.x);
	float cheeks=smoothstep(10.,26.,p.y)*(1.-smoothstep(33.,44.,p.y));
	float mandible=1.-smoothstep(11.,27.,p.y);
	float bridge=1.-smoothstep(1.,9.,abs(p.y-26.));
	p.x-=front*bridge*head_shape.x*(1.-smoothstep(.0,10.,abs(p.z)));
	p.x-=front*mandible*head_shape.y;
	p.z*=1.+cheeks*head_shape.z+mandible*head_shape.w;
	return p;
}

vec3 fit_face(vec3 p, float weight, inout vec2 tex) {
	if (abs(weight-.27)>.01) return p;
	if (face_bounds.w>0.) {
		float x=1.-(tex.x-face_bounds.x)/face_bounds.z;
		float y=p.y;
		// One continuous projection keeps the brow and jaw attached to the
		// same skull. The remote eye appears a little lower in a 3/4 portrait.
		float far_eye=smoothstep(.73,.91,x);
		float eye=36.-1.55*far_eye;
		float v=mix(0.,face_levels.x,clamp((66.-y)/(66.-eye),0.,1.));
		v=mix(v,face_levels.y,clamp((eye-y)/(eye-26.),0.,1.));
		v=mix(v,face_levels.z,clamp((26.-y)/9.,0.,1.));
		v=mix(v,face_levels.w,clamp((17.-y)/13.,0.,1.));
		x-=smoothstep(.60,1.,x)*(1.-smoothstep(3.,18.,y))*.094;
		tex=face_bounds.xy+face_bounds.zw*vec2(1.-x,v);
	}
	return fit_face(p,weight);
}
