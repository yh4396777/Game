extends Node2D
## 床边和清晨用同一个场景。这里只走镜头时间，绝不重放夜结。
const T=preload("res://ui/theme.gd")
const Climate=preload("res://world/climate.gd")
const QUAY=preload("res://art/foreshore.png")
const PORT=preload("res://art/port.png")
const IRON=preload("res://art/harbor_fittings.png")
enum Shot { FERRY, HOIST, PIER, LANE, STREET }
const PLATES:=[preload("res://art/far.png"),PORT,preload("res://art/pier.png"),
	preload("res://art/west_lane/dry.png"),preload("res://art/street.png")]
const FRAME:=Rect2(0,0,1600,900)
var elapsed:=0.
var _duration:=0.
var _morning:=false
var _quiet:=false
var _rain:=0.
var _wind:=0.
var _drift:=0.
var _wet:=0.
var _tide:=0.
var _clarity:=0.
var _lamps:=1.
var _from:={}
var _to:={}
var _shot:=Shot.FERRY
var _pan:=0.
var _crop:=Rect2()
var _dusk:=0.
var _date:=""
var _sky:=Sprite2D.new()
var _light:=ShaderMaterial.new()
var _shore:=Node2D.new()
var _glow:Texture2D

func _ready()->void:
	hide()
	_sky.centered=false
	_light.shader=preload("res://world/first_light.gdshader")
	_sky.material=_light
	add_child(_sky)
	add_child(_shore)
	_shore.draw.connect(_draw_shore)

func sky_at(s)->Dictionary:
	var air:=Climate.sample(s,float(s.day.hour))
	air.hour=s.day.hour
	air.kind=s.weather_name()
	air.low=s.day.scarce
	air.tide={"west":-.65,"low":0.,"east":1.}[s.harbor.tide(s.day.day)]
	return air

func shot_for(s,evening:Dictionary,dawn:Dictionary)->Shot:
	# 相邻两天分开取景，不记额外进度，也不动经营用的随机数。
	# 暴雨停渡。风暴刚过即使恢复船期，也不回放昨夜冒雨开船的画面。
	var day:int=s.day.day
	if day%2:
		if evening.low or dawn.low or day%4==1: return Shot.LANE
		return Shot.PIER
	if "暴雨" in [evening.kind,dawn.kind]:
		if dawn.kind=="暴雨" and (day%4==0 or evening.rain>.15): return Shot.STREET
	elif s.harbor.boat(day): return Shot.FERRY
	return Shot.HOIST

func begin(g,bed:Rect2,evening:Dictionary)->void:
	elapsed=0.
	_morning=false
	_quiet=g.panel.quiet_motion
	_from=evening
	_to=sky_at(g.s)
	_dusk=1.-smoothstep(18.,20.,float(evening.hour))
	_duration=.62 if _quiet else (4.4 if g.s.day.day==2 else 3.5+.7*_dusk)
	_date="第 %d 日"%g.s.day.day
	var w=g.world
	w.cancel_walk()
	w.active=false
	w.player.pose(w.facing,false)
	w.weather.set_process(false)
	w.marks.queue_redraw()
	_glow=w._bloom
	if not _quiet:
		_drift=0.
		_shot=shot_for(g.s,_from,_to)
		_pan=Climate.noise(float(g.s.day.day),posmod(g.s.draw_seed,65521))
		_sky.texture=PLATES[_shot]
		_sky.scale=FRAME.size/_sky.texture.get_size()
		_light.set_shader_parameter("view_id",int(_shot))
		_light.set_shader_parameter("evening",_dusk)
		_sky_frame(0.,0.)
		# 从床沿两端靠近时，转向床外，坐下时让重心落在床面上。
		var offset:float=w.player.position.x-bed.get_center().x
		if bed.has_area() and absf(offset)>20.: w.facing=signi(offset)
	_sky.hide()
	_shore.hide()
	show()
	g._sync_transition()
	queue_redraw()

func skip_requested(ev:InputEvent)->bool:
	if elapsed<.35 or _quiet: return false
	if ev is InputEventKey:
		return ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE,KEY_SPACE]
	return ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT

func _wake(g)->void:
	if _morning: return
	_morning=true
	g.world.weather.set_process(true)
	g._sync(true)
	g.world.update_view(0.,false)

func finish(g)->void:
	var w=g.world
	w.building.keeper.bed_rest=0.
	_wake(g)
	w.update_view(0.,false)
	if not _quiet: g.audio.shore_air(_to.rain,_to.wetness,_to.wind,w.closeup.exposure)
	hide()
	g._sync_transition()

func advance(g,delta:float)->void:
	var last:=elapsed/_duration
	elapsed+=delta
	if elapsed>=_duration:
		finish(g)
		return
	var t:=elapsed/_duration
	if t>=.5: _wake(g)
	queue_redraw()
	if _quiet: return
	var w=g.world
	var settle:=smoothstep(.052,.184,t)*(1.-smoothstep(.785,.976,t))
	w.building.keeper.bed_rest=settle
	if not _morning:
		# 保持入睡前的床位、机位和窗光，包括玩家另摆的折叠床。
		w.phase+=delta
		w.building.sync(w)
	else: w.update_view(delta,false)
	if last<.158 and t>=.158: g.audio.cue("timber")
	if last<.928 and t>=.928: g.audio.footfall(false,true)
	var mix:=smoothstep(.162,.307,t)*(1.-smoothstep(.693,.853,t))
	_sky.visible=mix>0.
	_shore.visible=_sky.visible
	if not _sky.visible: return
	_sky.modulate.a=mix
	_shore.modulate.a=mix*mix
	_sky_frame(t,delta)
	g.audio.shore_air(_rain,_wet,_wind,mix*.87)
	if last<.414 and t>=.414:
		match _shot:
			Shot.FERRY: g.audio.harbor_horn()
			Shot.HOIST: g.audio.cue("wire")
			Shot.PIER: g.audio.cue("rope")
			Shot.LANE: if _wet>.18: g.audio.cue("pipe")
			Shot.STREET: g.audio.cue("plate")
	_shore.queue_redraw()

func _sky_frame(t:float,delta:float)->void:
	# 风换向先于雨带，地上留着昨夜的水。雨滴按累积风程移动，换风不跳帧。
	var change:=smoothstep(.325,.61,t)
	_rain=lerpf(_from.rain,_to.rain,change)
	_wind=lerpf(_from.wind,_to.wind,smoothstep(.256,.592,t))
	_drift+=_wind*delta
	_wet=lerpf(_from.wetness,_to.wetness,smoothstep(.397,.697,t))
	_clarity=lerpf(_from.visibility,_to.visibility,smoothstep(.342,.66,t))
	_tide=lerpf(_from.tide,_to.tide,smoothstep(.24,.7,t))
	_lamps=lerpf(.22 if _from.low else 1.,.22 if _to.low else 1.,smoothstep(.39,.455,t))
	var heat:=lerpf(_from.temperature,_to.temperature,change)
	var acid:=lerpf(float(_from.kind=="酸雨"),float(_to.kind=="酸雨"),change)
	_light.set_shader_parameter("passage",t)
	_light.set_shader_parameter("rain",_rain)
	_light.set_shader_parameter("clarity",_clarity)
	_light.set_shader_parameter("lamps",_lamps)
	_light.set_shader_parameter("wetness",_wet)
	_light.set_shader_parameter("wind",_drift)
	_light.set_shader_parameter("warmth",smoothstep(0.,25.,heat))
	_light.set_shader_parameter("acid",acid)
	_light.set_shader_parameter("tide",_tide)
	# 用同一取景框定位画上的信号灯、檐口、近处吊钩，移动时保持接触。
	var p:=smoothstep(.115,.884,t)
	var zoom:=.955-.025*_pan
	var x:=p
	match _shot:
		Shot.PIER:
			zoom=.97-p*.074
			x=.8
		Shot.LANE:
			_crop=Rect2(.07+.175*p,.503,.704,.494)
		Shot.HOIST: x=1.-p
		Shot.STREET: zoom=.86+.116*p
	if _shot!=Shot.LANE: _crop=Rect2(x*(1.-zoom),.56*(1.-zoom),zoom,zoom)
	_light.set_shader_parameter("window",Vector4(_crop.position.x,_crop.position.y,_crop.size.x,_crop.size.y))

func _draw()->void:
	var t:=elapsed/_duration
	if _quiet:
		draw_rect(FRAME,Color("0b131a",smoothstep(0.,.44,t)*(1.-smoothstep(.56,1.,t))))
	else:
		draw_rect(FRAME,Color("050c16",.76*smoothstep(.083,.236,t)*(1.-smoothstep(.73,.956,t))))

# 渡船按原画轮廓裁出。船底、水线倒影和三扇亮窗使用同一局部坐标。
const HULL:=[Vector2(607,659),Vector2(654,659),Vector2(654,628),Vector2(648,628),
	Vector2(648,624),Vector2(680,624),Vector2(680,611),Vector2(695,611),
	Vector2(695,590),Vector2(690,590),Vector2(690,587),Vector2(710,587),
	Vector2(710,575),Vector2(730,575),Vector2(730,586),Vector2(768,586),
	Vector2(768,564),Vector2(774,564),Vector2(774,587),Vector2(789,588),
	Vector2(785,592),Vector2(785,623),Vector2(804,623),Vector2(805,603),
	Vector2(818,603),Vector2(816,623),Vector2(832,624),Vector2(832,628),
	Vector2(828,628),Vector2(830,655),Vector2(899,649),Vector2(900,665),
	Vector2(884,689),Vector2(620,688),Vector2(607,669)]

func _boat(t:float,sun:float)->void:
	var c:=_shore
	var at:=Vector2(299.+_pan*205.+t*477.,698.-11.*absf(_tide)+(2.1+_rain*2.)*sin(t*21.))
	c.draw_set_transform(at,sin(t*19.)*(.01+_rain*.014),Vector2.ONE*(.72+.23*_pan))
	var hue:=Color("384957").lerp(Color("848f93"),sun).lerp(Color("87919b"),(1.-_clarity)*.49)
	# 船尾破水，烟向后散开。倒影从水线向下分段，离船越远越碎。
	for i in 12:
		var age:=fposmod(t*2.4+i/12.,1.)
		var plume:=Vector2(21.-age*(139.-_wind*66.),-123.-age*53.-sin(age*8.)*3.)
		var radius:=Vector2(13.+53.*age,9.+23.*age)
		c.draw_texture_rect(_glow,Rect2(plume-radius,radius*2.),false,Color("83919a",.18*(1.-age)))
	for i in 17:
		var width:float=283.-i*5.2
		var shift:=sin(t*21.+i*5.7)*(3.+i*.59)
		c.draw_texture_rect_region(PORT,Rect2(shift-width*.5,i*3.4,width,3.7),
			Rect2(750.-width*.5,681.-i*4.,width,4.),Color(hue,.43-i*.025))
	var outline:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in HULL:
		outline.append(p-Vector2(750,688))
		uv.append(p/PORT.get_size())
	c.draw_polygon(outline,PackedColorArray([hue]),uv,PORT)
	c.draw_texture_rect_region(PORT,Rect2(-12,-170,4,69),Rect2(738,518,4,69),hue)
	for x:float in [-51.,-25.,0.]:
		c.draw_texture_rect(_glow,Rect2(x-29,-75,58,58),false,Color("ffa857",.54-.24*sun))
		c.draw_rect(Rect2(x-4,-51,9,11),Color("ffd998",.93-.48*sun))
		for i in 26:
			var y:=5.+i*2.37
			var dx:=sin(t*24.+i*2.62+x)*(.8+i*.33)
			var glint:=.5+.5*sin(i*15.27+x+t*21.)
			c.draw_line(Vector2(x+dx-8.*glint,y),Vector2(x+dx+5.*glint,y),
				Color("ffc783",(.52-i*.019)*glint*(1.-.61*sun)),2.,true)
	for i in 14:
		var x:=-149.-i*12.
		var y:=2.+i*.73+sin(i+t*33.)*2.
		c.draw_line(Vector2(x,y),Vector2(x+23,y+1.),Color("bbd0d3",.19-i*.013),1.6,true)
	c.draw_set_transform(Vector2.ZERO)

func _hoist(t:float,sun:float)->void:
	# 近处的空钩比远处的栈桥移动得快。三根链共用悬点角度，钩尖垂在重心下方。
	var c:=_shore
	var pivot:=Vector2(995.+t*426.,-95.)
	var swing:=.09*sin(elapsed*2.58+_pan*PI)-_wind*.27
	c.draw_set_transform(pivot,swing,Vector2.ONE*1.38)
	var iron:=Color("354858").lerp(Color("938d7e"),sun)
	for i in 10:
		for x:float in [-34.,0.,34.]:
			c.draw_texture_rect_region(IRON,Rect2(x-11.,i*28.,22.,29.),Rect2(1277,444,22,30),iron)
	c.draw_texture_rect_region(IRON,Rect2(-60,277,120,212),Rect2(1227,477,120,212),iron)
	c.draw_set_transform(Vector2.ZERO)

func _screen(x:float,y:float)->Vector2:
	return ((Vector2(x,y)/_sky.texture.get_size()-_crop.position)/_crop.size)*FRAME.size

func _pier(t:float,sun:float)->void:
	# 只闪航标，门灯和它的倒影在天亮时一道暗下去。
	var buoy:=_screen(1153,283)
	var pulse:=pow(.5+.5*cos(elapsed*5.8),6.)
	var beam:=_screen(525,431)
	_shore.draw_texture_rect(_glow,Rect2(buoy-Vector2.ONE*60,Vector2.ONE*120),false,
		Color("ff4420",(.08+.78*pulse)*(1.-.45*sun)))
	_shore.draw_texture_rect(_glow,Rect2(beam-Vector2(185,132),Vector2(370,440)),false,
		Color("ffbc62",.41*_lamps*(1.-sun)))
	for i in 20:
		var glint:=.5+.5*cos(t*18.+i*2.63)
		var p:=_screen(1153+sin(i*2.+t*15.)*11.,701.+i*2.)
		_shore.draw_line(p,p+Vector2(13.*glint,0),Color("ff6431",.28*pulse*glint),2.,true)

func _runoff()->void:
	# 上一场雨停了，沟槽蓄的水还会往下滴。檐滴沿画上的斜边起落，落地摊成细环。
	if _wet<.035: return
	var c:=_shore
	for i in 19:
		var x:=float(i)*51.+338.
		var lip:=_screen(x,680.-.103*(x-340.))
		var floor_y:=_screen(x,1015.+i%5*12.).y
		if _shot==Shot.PIER:
			lip=_screen(x-201.,408.)
			floor_y=_screen(x,710.+i%6*7.).y
		elif _shot==Shot.STREET:
			x=558.+i*36.
			lip=_screen(x,249.+absf(x-893.)*.323)
			floor_y=_screen(x,763.+i%5*32.).y
		var rate:=.59+(i%7)*.064
		var f:=fposmod(i*.781+elapsed*rate,1.)
		var drift:=_wind*114.
		if f<.7:
			var v:=f/.7
			var drop:=lip+Vector2(drift*v,(floor_y-lip.y)*v*v)
			c.draw_line(drop,drop+Vector2(.25*drift,21.)*(.1+v),Color("cfe4ec",.44*_wet),1.5,true)
		else:
			var v:=(f-.7)/.3
			c.draw_set_transform(Vector2(lip.x+drift,floor_y),0.,Vector2(1.,.18))
			c.draw_arc(Vector2.ZERO,3.+v*23.,0.,TAU,14,Color("cedeeb",.72*(1.-v)*_wet),2.,true)
			c.draw_set_transform(Vector2.ZERO)

func _draw_shore()->void:
	var t:=elapsed/_duration
	var sun:=smoothstep(.385,.664,t)
	match _shot:
		Shot.FERRY:
			_boat(t,sun)
			var iron:=Color("1a2330").lerp(Color("474f55"),sun)
			_shore.draw_texture_rect_region(QUAY,Rect2(-108.-t*96.,738,1900,528),Rect2(0,0,1536,427),iron)
		Shot.HOIST: _hoist(t,sun)
		Shot.PIER:
			_pier(t,sun)
			_runoff()
		_: _runoff()
	if _rain>.01:
		var streaks:=PackedVector2Array()
		for layer in 2:
			streaks.clear()
			for i in roundi((830.-507.*layer)*_rain):
				var speed:=397.+(i%7)*48.+layer*251.
				var p:=Vector2(fposmod(i*387.1+i*i*.186+_drift*speed+layer*83.,1630.)-15.,fposmod(i*171.7+elapsed*speed,945.)-42.)
				streaks.append(p)
				streaks.append(p+Vector2(_wind,1.)*(8.+(i%6)*3.+12.*layer))
			if streaks: _shore.draw_multiline(streaks,Color("cfdeea",.104+.067*layer),.86+.39*layer,true)
	var opacity:=smoothstep(.448,.53,t)*(1.-smoothstep(.69,.781,t))
	if opacity<=0.: return
	var font:=T.story()
	var px:=T.px(52)
	var y:=280.
	if _shot==Shot.PIER: y=115.
	elif _shot==Shot.STREET: y=162.
	T.shade(_shore,Rect2(402,y-168.,796,338),Vector2(.5,.5),opacity*(.86 if T.deep else .44))
	var pos:=Vector2(0,y+px*.35)
	_shore.draw_string_outline(font,pos,_date,HORIZONTAL_ALIGNMENT_CENTER,1600,px,4,Color(T.DEEP,opacity*.64))
	_shore.draw_string(font,pos,_date,HORIZONTAL_ALIGNMENT_CENTER,1600,px,Color(T.FOCUS,opacity))
