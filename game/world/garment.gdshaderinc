// Each sheet has two rows of 512 px poses. Sample both the opacity contour
// and the creases painted inside it, keeping the original face and clothing.
	// This runs inside fragment() so the built-in TEXTURE does not need to
	// cross a sampler argument on the compatibility and headless drivers.
	float height = 1.-fract(UV.y*2.);
	float crown = smoothstep(.29,.97,height);
	float key = source.w*side;
	float wet = sky.w;
	vec2 light = normalize(vec2(key*1.16,-1.));
	vec4 top = texture(SHEET,UV + pixel*vec2(0.,-2.3));
	vec4 along = texture(SHEET,UV + pixel*light*3.0);
	vec4 near = texture(SHEET,UV + pixel*light*9.0);
	float back = 1.-texture(SHEET,UV + pixel*vec2(-4.1*side,-1.)).a;
	float wide = 1.-texture(SHEET,UV + pixel*light*19.).a;
	float grazing = (1.-along.a)*.56 + (1.-near.a)*.27 + wide*.17;
	float skylight = (1.-top.a)*.77+back*.27;
	float ridge = clamp(dot(color-along.rgb,vec3(.37,.57,.06))*4.,0.,.48);
	float diffuse = .42+crown*.54 + (ridge*.28+grazing*.49);
	float fabric = 1.-smoothstep(.23,.49,color.r);
	vec3 cloth = color * (sky.rgb*(.8+crown*.24) + source.rgb*diffuse);
	vec3 rim = vec3(.54,.73,.91)*sky.rgb*(.17+.14*wet);
	cloth += (skylight*rim + (grazing*(.19+crown*.22)+ridge*.12)*source.rgb)*(.44+.56*fabric);
	// The wet patches on the jacket catch the source when moving through a
	// light pool. The hairline retains a few intermittent blue glints.
	float gloss = smoothstep(.055,.22,color.g-color.r*.44);
	float rain = .6+.4*sin(TIME*4.1+floor(UV.x*521.)*17.+UV.y*75.);
	vec3 shine = vec3(.36,.64,.92)+source.rgb*.75;
	cloth += (gloss*.055 + rain*skylight*.122 + ridge*.114) * shine * wet * fabric;
	cloth += vec3(.009,.018,.025)*(.49+wet*.48);
