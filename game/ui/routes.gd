extends RefCounted
## 临街门旁的夜航板。选地只看信息，出发才消耗当晚机会。
const Harbor = preload("res://raid/harbor.gd")
const T = preload("res://ui/theme.gd")

const Chart = preload("res://ui/chart.gd")
const INK := Chart.BLUE
const RED := Chart.RED
const SOFT := Color("394f4d")
const FAINT := Color("304d565b")
const PINS := {"apartment":Vector2(189,209),"ferry":Vector2(426,309),"depot":Vector2(240,451)}

static func render(p) -> void:
	var s = p.s
	var id: String = p.arg if PINS.has(p.arg) else "apartment"
	p._area(250,120,1100,660)
	var card: Control = p.card
	card.pivot_offset = card.size*0.5
	card.rotation = -0.014
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sheet)
	sheet.position = Vector2(-40,-40)
	sheet.size = card.size+Vector2(80,80)
	var shader := Shader.new()
	shader.code = Chart.PAPER
	var paper := ShaderMaterial.new()
	paper.shader = shader
	sheet.material = paper
	var ink := Node2D.new()
	card.add_child(ink)
	ink.draw.connect(_draw.bind(ink,id,p))
	var trace := Node2D.new()
	card.add_child(trace)
	trace.draw.connect(_ring.bind(trace,id))
	if p.page=="night": p.remove_meta("ink_route")
	var changed: bool = p.get_meta("ink_route","")!=id
	p.set_meta("ink_route",id)
	trace.set_meta("stroke",1.0)
	if changed and not p.quiet_motion:
		trace.set_meta("stroke",0.0)
		trace.create_tween().tween_method(_stroke.bind(trace),0.0,1.0,.20)
	var n := 0
	for spot: String in PINS:
		var point: Vector2 = PINS[spot]
		var command := "routes/"+spot
		n += 1
		var b := _button(p,"",command,Rect2(point-Vector2(93,65),Vector2(186,124)),INK)
		b.accessibility_name = Harbor.ROUTES[spot].name
		p.shortcuts[KEY_0+n] = command
	var direct: bool = s.harbor.can_start(id)
	var command := "depart/"+id if direct else "depart/street"
	var primary := _button(p,"走近路" if direct else "沿街步行",command,Rect2(638,435,334,76),INK)
	primary.add_theme_font_size_override("font_size",38 if p.large_type else 32)
	p.shortcuts[KEY_B] = "bag"
	p.shortcuts[KEY_E] = command
	if direct:
		_button(p,"沿街步行","depart/street",Rect2(710,549,190,57),INK)
	if s.day.pressure>=3:
		_button(p,"求助","aid",Rect2(402,549,117,57),RED)
	if not s.harbor.rewards.is_empty():
		var award: Dictionary = s.harbor.rewards.front()
		var offer := "领%s　%d 分" % [s.inv.info(award.kind).name,award.q]
		_button(p,offer,"claim",Rect2(86,549,289,57),RED)
	var bag := _button(p,"","bag",Rect2(902,28,66,68),INK)
	bag.accessibility_name = "背包"
	var close := _button(p,"×","back",Rect2(981,28,68,68),INK)
	close.accessibility_name="收起"
	close.add_theme_font_size_override("font_size",34)

static func _stroke(amount: float, c: Node2D) -> void:
	c.set_meta("stroke",amount)
	c.queue_redraw()

static func _ring(c: Node2D, id: String) -> void:
	var ring := PackedVector2Array()
	for i in ceili(float(c.get_meta("stroke",1.0))*68):
		var a := -1.84+i*0.096
		ring.append(PINS[id]+Vector2(cos(a)*(109+sin(3*a)*2),sin(a)*69).rotated(-0.076)+Vector2(i*0.08-3,-4))
	if ring.size()>1:
		c.draw_polyline(ring,Color("a32a25c6"),4.8,true)
		c.draw_polyline(Transform2D(0,Vector2(1,-2))*ring,Color("a32a2552"),1.7,true)

static func _button(p, label: String, command: String, rect: Rect2, tone: Color) -> Button:
	var b: Button = p._btn(label,command,rect.position.x,rect.position.y,rect.size.x,false,rect.size.y,24)
	for key in ["font_color","font_focus_color"]: b.add_theme_color_override(key,tone)
	for key in ["font_hover_color","font_pressed_color"]: b.add_theme_color_override(key,RED)
	b.add_theme_constant_override("outline_size",0)
	b.add_theme_stylebox_override("hover",T.box(Color("50251e13")))
	b.add_theme_stylebox_override("pressed",T.box(Color("50251e24")))
	b.add_theme_stylebox_override("focus",T.box(Color("702c1f12"),RED,1))
	return b

static func _need(s, id: String) -> String:
	if s.inv.count_kind("water")==0: return "缺水"
	if s.inv.count_kind("meal")==0: return "缺餐"
	var need: String = s.market.need_text(s)
	if id=="depot" and not s.inv.list_at("freight").is_empty(): return "托运柜　·　已到港"
	if need.begins_with("第"): return need
	if need.begins_with("备货"): return need.trim_prefix("备货　")
	match id:
		"apartment":
			if s.broadcast and not s.unlocked: return "送餐车　·　铁柜钥匙"
			if not s.broadcast: return "二楼　·　收音机"
			if not s.inv.list_at("tools").is_empty(): return "地下室　·　工具箱"
		"ferry":
			if s.harbor.referral and not s.harbor.boarded: return "栈桥　·　病人转船"
			if s.lid_read() and not s.harbor.ledger_read: return "办公室　·　值班簿"
			if not s.harbor.visited.has("ferry") or not s.inv.list_at("cold").is_empty(): return "冷藏室　·　餐水"
		"depot":
			if s.harbor.driver_found and not s.harbor.registered: return "安置点　·　老梁"
			if s.day.day>=3 and s.day.day%3==0: return "补给船到港"
			if not s.harbor.visited.has("depot") or not s.inv.list_at("unload").is_empty(): return "卸货区　·　建材"
	return ""

static func _draw(c: Node2D, id: String, p) -> void:
	var s=p.s
	var route: Dictionary = Harbor.ROUTES[id]
	var label := T.FONT
	c.draw_string(T.story(),Vector2(67,81),"港 湾 街",0,-1,34,INK)
	c.draw_string(label,Vector2(637,75),"第 %d 日    %02d:00" % [s.day.day,s.day.hour],0,-1,22,SOFT)
	# 开口和袋盖只用两道墨线，和左侧地标共用笔触。
	c.draw_arc(Vector2(935,52),7,PI,TAU,13,INK,2,true)
	c.draw_rect(Rect2(921,52,28,26),INK,false,2.1)
	c.draw_line(Vector2(921,62),Vector2(949,62),INK,1.8)
	c.draw_line(Vector2(935,59),Vector2(935,66),INK,3)
	c.draw_string(T.story(),Vector2(631,224),route.name,0,-1,53,INK)
	c.draw_string(label,Vector2(904,222),route.risk,0,-1,28 if p.large_type else 24,INK)
	var tide: String = s.harbor.tide(s.day.day)
	var sea: String = {"low":"低潮　·　潮滩货箱","west":"西街涨潮","east":"东街涨潮"}[tide]
	if s.harbor.boat(s.day.day): sea = ("低潮" if tide=="low" else sea)+"　·　临时渡船"
	for k in 2:
		var waves := PackedVector2Array()
		for i in 38: waves.append(Vector2(639+i,293+8*k+sin(i*PI/9.3)*2.6))
		c.draw_polyline(waves,SOFT,1.7,true)
	c.draw_string(label,Vector2(695,306),sea,0,-1,30 if p.large_type else 24,INK)
	var needs := _need(s,id)
	if not needs.is_empty():
		var color := RED if needs.begins_with("缺") or needs.begins_with("第") else INK
		var size := 30 if p.large_type else 25
		c.draw_multiline_string(label,Vector2(638,358),needs,0,399,size,2,color)
	c.draw_line(Vector2(673,507),Vector2(954,504),INK,2.7,true)
	c.draw_line(Vector2(927,498),Vector2(954,504),INK,2.7,true)
	# 圈选和地图保留铅笔纹理，修过的近路盖一枚朱砂勾。
	_shore(c,s.harbor.boat(s.day.day))
	var n := 0
	for key: String in PINS:
		n += 1
		var spot: Vector2 = PINS[key]
		c.draw_set_transform(spot,0)
		var color := INK if key==id else SOFT
		_sketch(c,key,color)
		if s.harbor.can_start(key):
			var done := Vector2(75,-43)
			c.draw_polyline(PackedVector2Array([done+Vector2(-8,-1),done+Vector2(-3,6),done+Vector2(12,-13)]),INK,3.1,true)
		var head := str(n)+"  " if p.show_keys else ""
		c.draw_string(label,Vector2(-95,38),head+str(Harbor.ROUTES[key].name),HORIZONTAL_ALIGNMENT_CENTER,190,30 if p.large_type else 24,color)
		c.draw_set_transform(Vector2.ZERO,0)

static func _shore(c: Node2D, boat: bool) -> void:
	var coast := PackedVector2Array([Vector2(431,130),Vector2(359,160),Vector2(343,190),Vector2(379,211),
		Vector2(460,189),Vector2(484,205),Vector2(535,179),Vector2(543,365),Vector2(500,395),Vector2(463,378),
		Vector2(408,411),Vector2(410,454),Vector2(377,492),Vector2(339,477),Vector2(352,415),Vector2(305,367),
		Vector2(321,334),Vector2(296,309),Vector2(221,329),Vector2(192,302),Vector2(138,298),Vector2(70,321),
		Vector2(35,494),Vector2(149,551),Vector2(553,538),Vector2(578,203),Vector2(559,131)])
	var wash := PackedColorArray()
	for n in coast.size():
		wash.append(Color("42646e1f") if n>2 and n<21 else Color("42646e00"))
	c.draw_polygon(coast,wash)
	c.draw_polyline(coast.slice(0,22),FAINT,2.4,true)
	for n in 6:
		var off := Vector2(3+n,4+n)
		c.draw_polyline(Transform2D(0.0,off)*coast.slice(8,22),Color("31484c21"),0.8,true)
	for y in range(327,503,15):
		for x in range(89,557,50):
			var pt := Vector2(x+(y%17),y)
			if not Geometry2D.is_point_in_polygon(pt,coast): continue
			if pt.distance_to(PINS.depot)<134 or pt.distance_to(PINS.ferry)<99: continue
			c.draw_line(pt,pt+Vector2(18,0),FAINT,1,true)
	for pair in [["apartment","ferry"],["depot","ferry"]]:
		var a: Vector2 = PINS[pair[0]]
		var b: Vector2 = PINS[pair[1]]
		c.draw_dashed_line(a.lerp(b,0.40),a.lerp(b,0.63),INK,2.4,5.0)
	if boat:
		c.draw_dashed_line(Vector2(147,274),Vector2(201,394),FAINT,2.2,5.0)
		c.draw_string(T.story(),Vector2(76,355),"渡口",0,-1,22,INK)
	var north := Vector2(493,159)
	c.draw_circle(north,16,FAINT,false,1.0,true)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,-25),north+Vector2(-5,14),north+Vector2(0,8),north+Vector2(5,14)]),INK)

static func _sketch(c: Node2D, id: String, color: Color) -> void:
	var faint := Color(color,0.43)
	for x in [-56,57]: c.draw_line(Vector2(x,0),Vector2(x,-30),color,2.0,true)
	c.draw_line(Vector2(-77,0),Vector2(77,0),color,2,true)
	c.draw_line(Vector2(-67,4),Vector2(67,4),faint,1,true)
	if id=="depot":
		for x in [-56,-18,20]:
			c.draw_polyline(PackedVector2Array([Vector2(x,-30),Vector2(x+27,-48),Vector2(x+37,-30)]),color,2.2,true)
			c.draw_rect(Rect2(x+9,-20,21,19),faint)
			for y in range(-17,0,4): c.draw_line(Vector2(x+9,y),Vector2(x+30,y),color,0.8,true)
		return
	if id=="ferry":
		for x in [-33,23]:
			c.draw_rect(Rect2(x,-47,11,17),color)
			c.draw_line(Vector2(x-4,-48),Vector2(x+15,-48),color,2,true)
		c.draw_line(Vector2(-68,-30),Vector2(68,-30),color,2,true)
		c.draw_line(Vector2(-76,-9),Vector2(76,-9),color,2,true)
		for x in range(-49,54,13): c.draw_circle(Vector2(x,-20),3.8,color,false,2,true)
		return
	c.draw_line(Vector2(-62,-38),Vector2(64,-38),color,3,true)
	c.draw_rect(Rect2(-50,-48,35,9),color,false,1.6)
	for x in range(-49,50,14):
		for y in [-32,-16]: c.draw_rect(Rect2(x,y,8,10),faint if x<0 else color)
