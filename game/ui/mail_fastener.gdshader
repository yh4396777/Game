shader_type canvas_item;
render_mode unshaded;

// Coordinates are measured on a 592 point canvas, from the cut edge at top left.
uniform float pull : hint_range(0.,1.)=0.;
uniform float tension=0.;
uniform float ready=0.;

void fragment(){
	vec2 p=UV*592.;
	vec4 c=texture(TEXTURE,UV);
	if(p.y<95. && p.x>40. && p.x<514.) {
		float shift=pull*338.;
		float head=122.+shift;
		// The reverse gusset is an unbroken sample of the same weave.
		if(p.x<139. && p.y>10. && shift>0.) {
			vec2 fill=vec2(592.-p.x,p.y);
			c=texture(TEXTURE,fill/592.);
		}
		if(p.x>127. && p.x<head && p.y<48.) {
			float throat=sin(clamp((p.x-122.)/345.,0.,1.)*PI);
			float dy=clamp(6.3+throat*9.,6.,15.)*smoothstep(0.,14.,head-p.x);
			// Draw the two individual brass rows together behind the pull.
			vec2 row=p;
			row.y+=p.y<22.?-dy*clamp(p.y/22.,0.,1.):dy*clamp((47.-p.y)/25.,0.,1.);
			c=texture(TEXTURE,row/592.);
		}
		vec2 part=p-vec2(shift,0.);
		float metal=smoothstep(-.25,.75,min(min(part.x-99.,137.-part.x),min(part.y-12.,32.-part.y)));
		vec2 leather=part-vec2(52.,73.);
		float along=dot(leather,vec2(.785,-.619));
		float across=abs(dot(leather,vec2(.619,.785)));
		float strap=1.-smoothstep(9.,12.,across);
		strap*=smoothstep(-8.,-2.,along)*(1.-smoothstep(77.,86.,along));
		float mask=max(strap,metal);
		vec4 tab=texture(TEXTURE,part/592.);
		tab.rgb*=vec3(1.2,.98,.91)+strap*ready*vec3(.43,.24,.16)+tension*.31;
		if(shift<.01){c.rgb=mix(c.rgb,tab.rgb,mask);}
		else{c=mix(c,tab,mask);}
	}
	COLOR=c;
}
