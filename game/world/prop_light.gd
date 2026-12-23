extends RefCounted
## 静物与人物共用世界坐标。方向从脚点指向主灯，雨量只算实际淋到的雨。
## 地面积水可在停雨后保留。灯和水膜都由场景传入，不推进时钟或随机序列。
static func sample(ambient := Color("afc7d7"), key := Color("f0c99a"), direction := Vector2(-.6,-1), rain := 0.,
		strength := 1., wetness := -1.) -> Light:
	return Light.new(ambient,key,direction,rain,strength,wetness)

class Light:
	var ambient: Color
	var key: Color
	var direction: Vector2
	var rain: float
	var strength: float
	var wetness: float
	var _shade: Color
	var _grade: Color
	static var _soft: GradientTexture2D

	func _init(sky: Color, lamp: Color, to_source: Vector2, rainfall: float,
			power: float, film: float) -> void:
		ambient = Color(sky,1.)
		key = Color(lamp,1.)
		direction = Vector2.UP if to_source.is_zero_approx() else to_source.normalized()
		rain = clampf(rainfall,0.,1.)
		strength = clampf(power,0.,1.)
		wetness = rain if film<0. else clampf(film,0.,1.)
		_shade = Color("121d27").lerp(ambient,.095)
		_grade = Color.WHITE.lerp(ambient,.34-.14*strength).lerp(key,.23*strength)
		if not _soft:
			_soft = GradientTexture2D.new()
			_soft.width = 96
			_soft.height = 32
			_soft.fill = GradientTexture2D.FILL_RADIAL
			_soft.fill_from = Vector2(.5,.5)
			_soft.fill_to = Vector2(1.,.5)
			_soft.gradient = Gradient.new()
			_soft.gradient.offsets = PackedFloat32Array([0.,.45,.75,1.])
			_soft.gradient.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color(1.,1.,1.,.44),Color(1.,1.,1.,0.)])

	## 仅乘入表面反射色，保留贴图透明度。吸水后纸和木料的反照率降得更多。
	func tint(base: Color, material := "wood") -> Color:
		var absorb := .135
		match material:
			"metal": absorb = .065
			"paper": absorb = .18
			"stone": absorb = .11
		return Color(base*_grade*(1.-rain*absorb),base.a)

	## 道具前绘制。阴影向背光侧延伸，正上方光源只留短影。
	func shade(c: CanvasItem, foot: Vector2, width: float, height: float, material := "wood") -> void:
		if width<=0. or height<=0.: return
		var slope := -direction.x/maxf(.52,absf(direction.y))
		var reach := clampf(slope*height*.27,-51.,51.)
		var depth := clampf(height*.085,3.,10.)
		var offset := Vector2(reach,depth)
		var weight := strength*(1.-rain*.24)
		if weight>.01:
			var near := Vector2(width*.42,0)
			var far := near*.87
			var swept := PackedVector2Array([foot-near,foot+near,foot+offset+far,foot+offset-far])
			var dense := Color(_shade,.32*weight)
			var thin := Color(_shade,.025*weight)
			c.draw_polygon(swept,PackedColorArray([dense,dense,thin,thin]))
			var spread := Vector2(width*1.23+absf(reach),depth*1.52)
			c.draw_texture_rect(_soft,Rect2(foot+offset*.47-spread*.5,spread),false,Color(_shade,.18*weight))
		var contact := Vector2(width*1.32,clampf(width*.145,4.,11.))
		c.draw_texture_rect(_soft,Rect2(foot-contact*.5,contact),false,Color(_shade,.64))
		if wetness>.015:
			_reflect(c,foot,width,depth,material)

	func _reflect(c: CanvasItem, foot: Vector2, width: float, depth: float, material: String) -> void:
		var amount := wetness*(.25+.75*strength)
		var glint := ambient.lerp(key,.58)
		var start := foot+Vector2(direction.x*width*.24,2.)
		var length := minf(width*.66,32.)
		var sheen := .14 if material=="metal" else .085
		for i in 6:
			var t := i/6.
			var ripple := sin(foot.x*.15+i*3.83)
			var at := start+Vector2(ripple*width*.1,t*depth*1.5)
			var half := Vector2(length*(.31+ripple*.12)*(1.-.41*t),0)
			c.draw_line(at-half,at+half,Color(glint,sheen*amount*(1.-t)),1.2,true)

	## 道具后绘制。只给受光边的局部磨损加亮，避免给整条轮廓描线。
	func paint(c: CanvasItem, foot: Vector2, width: float, height: float, material := "wood") -> void:
		if width<=0. or height<=0. or strength<=0.: return
		var metal := material=="metal"
		var sheen := .31 if metal else (.11 if material=="paper" else .17)
		sheen *= strength*(1.+rain*(.29 if metal else .08))
		var top := foot-Vector2(0,height)
		var side := signf(direction.x)
		var extent := Vector2(width*.48,0)
		var light := key.lerp(ambient,.23)
		if direction.y<0.:
			var ridge := top+Vector2(direction.x*width*.18,.8)
			var lit := Color(light,sheen*-direction.y)
			c.draw_line(ridge-extent*.52,ridge+extent*.52,lit,1.25 if metal else 1.,true)
		if absf(direction.x)<.04: return
		var rim := top+extent*side+Vector2(0,height*.06)
		var drop := Vector2(0,height*.33)
		var edge := Color(light,sheen*absf(direction.x))
		c.draw_line(rim,rim+drop,edge,1.25 if metal else 1.,true)
		var back := top-extent*side+Vector2(0,height*.08)
		var dark := Color(_shade,.18*strength*absf(direction.x))
		var fade := Color(_shade,0.)
		var depth := Vector2(width*.19*side,0)
		var length := Vector2(0,height*.86)
		c.draw_polygon(PackedVector2Array([back,back+depth,back+length+depth,back+length]),PackedColorArray([dark,fade,fade,dark]))
