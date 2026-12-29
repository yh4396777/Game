shader_type canvas_item;

// Camera positions use the 1600x900 reference frame. Only the close shelving
// is out of focus. Never blur the figures or the UI on the separate canvas.
uniform vec2 rack;
uniform vec2 lamp;
uniform float zoom = 1.0;
uniform float dusk = 0.0;
uniform float night = 0.0;
uniform float trading = 0.0;
uniform float entry = 0.0;
uniform float draft = 0.0;
uniform float rain = 0.62;
uniform float wet = 0.0;
uniform float seconds = 0.0;
uniform vec2 headlights;
uniform float speaker = 0.0;

void fragment() {
	vec2 p = UV * vec2(1600.0,900.0);
	vec2 aisle = (p-rack) / zoom;
	vec2 room = (p-lamp) / zoom;
	float left = 1.0-smoothstep(12.,47.,aisle.x);
	float bottom = smoothstep(307.,344.,aisle.y);
	float outer = smoothstep(480.,553.,abs(aisle.x-679.));
	float near = max(left,bottom * outer)*(1.-speaker);
	vec3 col = COLOR.rgb;
	if (near>0.01) {
		vec2 d = zoom*vec2(2.34/1600.,2.34/900.);
		vec3 blurred = col*4.;
		for (int n=0; n<8; ++n) {
			float a = float(n)*0.785398;
			vec2 dir = vec2(cos(a),sin(a))*d;
			blurred += texture(TEXTURE,UV+dir).rgb*2.;
			blurred += texture(TEXTURE,UV+dir*1.9).rgb;
		}
		col = mix(col,blurred/28.,near);
	}
	float luma = dot(col, vec3(.2126,.7152,.0722));
	col = mix(col,vec3(luma),.26);
	float pool = 1.0-smoothstep(.1,1.0,length(room/vec2(420.,435.)));
	float stair = 1.0-smoothstep(0.,1.,length((room-vec2(515.,260.))/vec2(235.,265.)));
	float beam = 1.0-smoothstep(0.,1.,length(room/vec2(207.,72.)));
	col = col*vec3(.932,.977,.98) + vec3(.009,.016,.017);
	col += vec3(.01,.01,.006)*beam;
	col *= mix(vec3(1.),mix(vec3(.62,.74,.89),vec3(1.07,.99,.88),pool),dusk);
	col *= mix(vec3(1.),vec3(.49,.54,.61),night);
	col += vec3(.068,.045,.023)*stair*night;
	// The fluorescent strip warms the immediate work area when open.
	col += trading*pool*(col*vec3(.072,.045,.004)+vec3(.012,.009,.004));
	vec2 pavement = (room-vec2(-373.,431.))/vec2(376.,85.);
	float slab = 1.-smoothstep(.1,1.,length(pavement));
	float glint = .56+.24*sin(223.*pavement.y+seconds*2.)+.2*sin(473.*pavement.y-seconds);
	col += slab*glint*vec3(.022,.047,.068)*wet;
	vec2 hole = room-vec2(-455.,216.);
	float path = 1.-smoothstep(.1,1.,length(hole/vec2(232.,341.)));
	col += path*entry*vec3(.032,.064,.081);
	col += path*draft*vec3(.018,.031,.039)*(1.-entry);
	// During storm days the counter remains a warm island. Exterior
	// illumination drops and the panes take on the colour of the harbour.
	float window = (1.-smoothstep(-380.,-275.,room.x))*smoothstep(-114.,-56.,room.y);
	float storm = smoothstep(.24,1.,rain);
	col *= mix(vec3(1.),vec3(.61,.76,.87),window*storm);
	col *= 1.-.113*storm*(1.-pool);
	if (headlights.y>.001) {
		// 窗框截住车灯。入射角变化时，同一束光在潮湿地板上拉长。
		vec2 pane = room+vec2(898.,239.);
		float x = mix(-110.,735.,headlights.x);
		float transom = 1.-smoothstep(2.,12.,abs(pane.x-183.));
		float slot = (1.-transom)*(1.-smoothstep(336.,350.,pane.x));
		slot += entry*smoothstep(366.,388.,pane.x)*(1.-smoothstep(519.,545.,pane.x));
		float glass = slot*exp(-length((pane-vec2(x,387.))/vec2(96.,62.)));
		float reflected = exp(-length((pane-vec2(x+76.,657.))/vec2(145.,34.)));
		float earth = reflected*(.35+.58*glint)*(.5+.5*entry);
		col += vec3(.64,.57,.38)*headlights.y*(glass+.65*earth);
	}
	// The strip is off after the shopkeeper returns.
	float strip = 1.-smoothstep(.95,1.2,max(abs(room.x/112.),abs(room.y/9.)));
	col *= 1.-strip*night*.71;
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
	// Keep the counter readable while admitting the window behind the guest.
	float panel=1.-smoothstep(.0,1.,length((room-vec2(-313.,158.))/vec2(332.,317.)));
	float faces=1.-smoothstep(.1,1.,length((room-vec2(-83.,130.))/vec2(366.,249.)));
	float shoulder=smoothstep(.02,.41,luma);
	float rim=(.7+.3*trading)*(.68+.32*(1.-night));
	col+=panel*shoulder*rim*vec3(.08,.105,.12);
	col+=faces*rim*vec3(.94,.78,.61)*(.24*sqrt(max(luma,0.))+.11*luma);
	col*=mix(.79,1.09,smoothstep(.01,.38,luma));
	col=mix(col,vec3(dot(col,vec3(.22,.69,.09))),.07);
	COLOR.rgb=col+(grain-.5)*(.013+.024*shoulder);
}
