extends RefCounted
## 人流、湿脚印与玻璃上的雨是同一帧里的几层。人数取自有效队列，开门和成交
## 改变实体的动作与光色。没有剧情计时器，也不改写任何经营状态。
const Poses = preload("res://world/poses.gd")
const Weather = preload("res://world/weather.gd")
var rain := 1.0
var chill := 0.0
var _openness := 0.0
var _line := 0
var _step := 0.0
var _wet := 0.0
var _arrivals := 0
var _day := -1
var _open := false
var _light := 0.0
var _till := 0
var _ink := 0.0

func tick(shop, delta: float) -> void:
	var s = shop._s
	var d = s.day
	var t = s.trade
	var opening: bool = d.shop=="open"
	var money: int = t.received + t.paid
	if d.day!=_day:
		_wet = 0.0
		_till = money
		_day = d.day
		_line = 0
		_open = false
		_light = 0.0
	_open=opening
	_light = move_toward(_light,float(_open),delta*1.9)
	if _till!=money:
		_till=money
		_ink=.39
	_ink=maxf(0,_ink-delta)
	var waiting: int = maxi(t.queue.size()-1,0) if opening else 0
	if waiting!=_line:
		_step=0.66
		_line=waiting
	_step=maxf(0,_step-delta)
	_arrivals=clampi(int(t.buyers)+int(t.vendor)-waiting,0,9) if d.shop in ["open","closed"] else 0
	var cold := 1.-smoothstep(4,14,d.outside)
	chill = maxf(cold,1.-smoothstep(6,11,d.temperature))
	# Rain follows the same outside temperature and gust passed to the window.
	rain=clampf(.22+Weather.rainfall(s)+cold*.19+absf(shop.wind)*.84+sin(shop.clock*.27)*.083,.39,1.47)
	_openness=shop.openness
	if opening:
		_wet = minf(1.,maxf(_wet,.15+_arrivals*.12)+delta*rain*shop.openness*.51)
	else: _wet = maxf(0,_wet-delta*.05)
	var power := _light*(.94+.03*sin(shop.clock*5.27)+.03*sin(shop.clock*11.69))
	shop._lens.set_shader_parameter("trading",power)
	shop._lens.set_shader_parameter("entry",shop.openness)
	shop._lens.set_shader_parameter("draft",chill)
	shop._lens.set_shader_parameter("rain",Weather.rainfall(s))
	shop._lens.set_shader_parameter("wet",_wet)
	shop._lens.set_shader_parameter("till",maxf(sin(PI*_ink/.39)*.42,smoothstep(0,.24,shop._pulse)))
	shop._lens.set_shader_parameter("seconds",shop.clock)

func waiting_window(shop) -> void:
	var c: Node2D = shop.spray
	var t: float = shop.clock
	var glimmer := .65+.22*sin(t*1.95)+.09*sin(t*1.35)
	# The same line actually advances as a sale, refusal or timeout removes a guest.
	var queue: Array = shop._s.trade.queue
	var visible_guests := clampi(queue.size()-1,0,mini(_line,3))
	for i in range(visible_guests-1,-1,-1):
		var visitor: Dictionary = queue[i+1]
		var seller := bool(visitor.get("seller",false))
		var role := "vendor" if seller else "buyer"
		var moving := _step>0
		var frame := Poses.sample(role,"walk" if moving else "idle",1.-_step/.66,1)
		var x := 307.-i*79.-smoothstep(0.,.66,_step)*56.
		var y := 441.+i*5.+.94*cos(t*2.+i*1.7)
		var scale := .484 + .026*sin(i*4.7+_line)
		c.draw_set_transform(Vector2(x,y),0,Vector2(-scale if frame.flip else scale,scale))
		var color := Color(.21,.28,.32,.56-i*.071)
		c.draw_texture_rect_region(frame.tex,Rect2(-frame.foot,frame.crop.size),frame.crop,color)
	c.draw_set_transform(Vector2.ZERO,0)
	for x in [96.,269.,401.]:
		c.draw_circle(Vector2(x,237.+9.*sin(x)),1.48,Color("ffd59d",glimmer*.55))

func foreground(shop) -> void:
	var c: Node2D = shop._overlay
	var t: float = shop.clock
	var shade := 1.-smoothstep(18,22,shop._s.day.hour)
	var lamp: Vector2 = shop.projected(shop._point(897,238,shop.GLASS))
	var z: float = tan(deg_to_rad(shop.V_ANGLE)*.5)/tan(deg_to_rad(shop.camera.fov)*.5)
	z*=shop.GLASS/(shop.GLASS+shop.camera.position.z)
	c.draw_set_transform(lamp,0,Vector2.ONE*z)
	# A gust displaces the dust inside the fluorescent cone.
	for j in 68:
		var age := fposmod(.821*j+t*(.047+.009*(j%5)),1.)
		var x := (j%29-14)*12.6 + sin(t*.62+j)*22 + _openness*31*age
		var y := 19.+age*242.
		var alpha := (.08+.105*sin(age*PI))*sin(PI*age)*shade
		c.draw_circle(Vector2(x,y),.67+.4*(j%2),Color("ffebbf",alpha))
	c.draw_set_transform(Vector2.ZERO,0)
	# Distinct heel and toe marks lead from the wet threshold to the desk.
	if _wet>0:
		for n in 7:
			if shop.visitor.visible and not shop._leaving and n>0 and shop._guest_position()<463+n*35.: break
			var x := 449.+n*34.
			var y := 630.+n*6.+(4.2 if n%2==0 else -4.2)
			var at: Vector2 = shop.projected(shop._point(x,y,2380./(y-450.)))
			var wet := _wet*(1.-n*.085)
			c.draw_set_transform(at,.12+sin(n*1.7)*.13,Vector2(z,z*.23))
			c.draw_circle(Vector2.ZERO,13,Color("071017",wet*.66))
			c.draw_circle(Vector2(-20,0),8.5,Color("080c10",wet*.59))
			c.draw_arc(Vector2.ZERO,12,0,PI*.71,14,Color("c2d4df",wet*.36),2,true)
		c.draw_set_transform(Vector2.ZERO,0)
