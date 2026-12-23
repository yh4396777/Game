extends RefCounted
## 连续街道从铺门出发，纸图单独翻阅。旧行程继续使用原来的夜航板。
const Harbor = preload("res://raid/harbor.gd")
const T = preload("res://ui/theme.gd")
const Keys = preload("res://ui/keymap.gd")

const Chart = preload("res://ui/chart.gd")
const INK := Chart.BLUE
const RED := Chart.RED
const SOFT := Color("394f4d")
const FAINT := Color("304d565b")
const PINS := {
	"apartment":Vector2(120,461),"ferry":Vector2(308,490),"depot":Vector2(495,461),
	"factory":Vector2(120,286),"office":Vector2(308,332),"subway":Vector2(495,286),
	"scrapyard":Vector2(120,139),"fringe":Vector2(308,164),"club":Vector2(495,124)
}

static func render(p) -> void:
	if p.s.flow.modern and p.s.flow.stage=="trading" and (not p.s.away() or p.s.harbor.roaming):
		preload("res://ui/trail_map.gd").render(p)
		return
	if p.s.flow.modern:
		preload("res://ui/block_map.gd").render(p,_need,_sketch)
		return
	var s = p.s
	var id: String = p.arg if PINS.has(p.arg) and s.harbor.open_site(s,p.arg) else "apartment"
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
	var seen: Dictionary=p.get_meta("ink_routes",{})
	if seen.get("session")!=s.get_instance_id(): seen={"session":s.get_instance_id()}
	var changed:=not seen.has(id)
	seen[id]=true
	p.set_meta("ink_routes",seen)
	trace.set_meta("stroke",1.0)
	if changed and not p.quiet_motion:
		trace.set_meta("stroke",0.0)
		trace.create_tween().tween_method(_stroke.bind(trace),0.0,1.0,.20)
	var n := 0
	for spot: String in PINS:
		if not s.harbor.open_site(s,spot): continue
		var point: Vector2 = PINS[spot]
		var command := "routes/"+spot
		n += 1
		var b := _button(p,"",command,Rect2(point-Vector2(89,65),Vector2(178,124)),INK)
		b.accessibility_name = Harbor.DISTRICTS[spot]+"　"+Harbor.ROUTES[spot].name
		b.set_meta("entry",spot==id)
		p.shortcuts[KEY_0+n] = command
	p.shortcuts[KEY_B] = "bag"
	var bag := _button(p,"","bag",Rect2(902,28,66,68),INK)
	bag.accessibility_name = "背包"
	var close := _button(p,"×","back",Rect2(981,28,68,68),INK)
	close.accessibility_name="收起"
	close.add_theme_font_size_override("font_size",T.px(28))
	if s.flow.modern and s.flow.can_leave(s)!="": return
	var direct: bool = s.harbor.can_start(id)
	var walk := "depart/walk_"+id
	var command := "depart/"+id if direct else walk
	var title := "走近路出发" if direct else "沿街出发"
	if not s.flow.modern: title="走近路" if direct else "沿街步行"
	var primary := _button(p,Keys.hint(KEY_E,title,p.show_keys),command,Rect2(638,436,354,74),INK)
	primary.add_theme_font_size_override("font_size",T.px(26))
	p.shortcuts[KEY_E] = command
	var aid:bool=s.can_seek_aid()
	var claim:bool=not s.harbor.rewards.is_empty()
	if direct:
		_button(p,"沿街步行",walk,Rect2(796 if aid and claim else 710,555,210,64),INK)
	if aid:
		_button(p,"求助领一餐一水，放弃夜探","aid",Rect2(366 if claim else 101,555,414,64),RED)
	if claim:
		var award: Dictionary = s.harbor.rewards.front()
		var offer := "领%s　%d 分" % [s.inv.info(award.kind).name,award.q]
		_button(p,offer,"claim",Rect2(24,555,328,64) if aid else Rect2(45,555,400,64),RED)

static func _stroke(amount: float, c: Node2D) -> void:
	c.set_meta("stroke",amount)
	c.queue_redraw()

static func _ring(c: Node2D, id: String) -> void:
	var ring := PackedVector2Array()
	for i in ceili(float(c.get_meta("stroke",1.0))*68):
		var a := -1.84+i*0.096
		var rx:=105 if id=="fringe" and T.large else 94
		ring.append(PINS[id]+Vector2(cos(a)*(rx+sin(3*a)*2),sin(a)*61).rotated(-0.042)+Vector2(i*0.08-3,-2))
	if ring.size()>1:
		c.draw_polyline(ring,Color("a32a25c6"),4.8,true)
		c.draw_polyline(Transform2D(0,Vector2(1,-2))*ring,Color("a32a2552"),1.7,true)

static func _button(p, label: String, command: String, rect: Rect2, tone: Color) -> Button:
	var b: Button = p._btn(label,command,rect.position.x,rect.position.y,rect.size.x,false,rect.size.y,T.px(22))
	for key in ["font_color","font_focus_color"]: b.add_theme_color_override(key,tone)
	for key in ["font_hover_color","font_pressed_color"]: b.add_theme_color_override(key,RED)
	b.add_theme_constant_override("outline_size",0)
	b.set_meta("custom_focus",true)
	b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
	b.draw.connect(func():
		if not b.has_focus() and not b.is_hovered(): return
		var edge:=Vector2(b.size.x*.5,b.size.y-5)
		b.draw_line(edge-Vector2(27,0),edge+Vector2(25,-2),RED,2.7,true))
	return b

static func _need(s, id: String) -> String:
	if s.flow.modern:
		var events:Dictionary=s.market.events(s.day.day)
		if events.has("strike"):
			if id=="depot": return "3F　码头工人 · 罢工"
			if id=="ferry": return "B1　冷藏室\n港口罢工 · 配送延迟"
		if id in ["factory","scrapyard"] and events.has("shutdown"):
			return "停产整顿 · 工业品紧缺"
		if id=="apartment" and not s.harbor.visited.has("apartment"):
			return "1F　冰箱与救济箱\n2F　收音机" if s.day.day<=7 else "1F　冰箱\n2F　收音机"
		if id=="depot" and not s.inv.list_at("shipment").is_empty():
			return "1F　补给船有货"
	match id:
		"apartment":
			if s.broadcast and not s.unlocked: return "送餐车　·　铁柜钥匙"
			if not s.broadcast: return "二楼　·　收音机"
			if not s.inv.list_at("tools").is_empty(): return "地下室　·　工具箱"
		"ferry":
			if s.harbor.referral and not s.harbor.boarded: return "栈桥　·　病人转船"
			if s.lid_read() and not s.harbor.ledger_read:
				if s.inv.field.state("ledger")=="lost": return "2F　唱片匣 · 残留压痕"
				return "2F　办公室 · 值班簿"
			if s.harbor.visited.has("ferry"):
				var cold:Array=s.inv.list_at("cold")
				var food:bool=cold.any(func(item): return item.kind=="meal")
				var water:bool=cold.any(func(item): return item.kind=="water")
				if food and water: return "B1　冷藏室 · 口粮和水"
				if food or water: return "B1　冷藏室 · "+("口粮" if food else "水")
		"depot":
			if s.harbor.driver_found and not s.harbor.registered: return "安置点　·　老梁"
			if not s.inv.list_at("freight").is_empty(): return "托运柜　·　已到港"
			if not s.flow.modern and s.day.day-s.day.day%3>s.harbor.shipment: return "补给船到港"
			if s.harbor.visited.has("depot") and not s.inv.list_at("unload").is_empty(): return "卸货区　·　建材"
	if s.flow.modern:
		return {"apartment":"B1　水箱和工具箱","ferry":"B1　冷藏室\n1F　配餐台","depot":"1F　卸货区与建材",
			"factory":"1F　车床料箱和工业件","office":"1F　商场样品柜","scrapyard":"1F　拆机台与电子零件",
			"fringe":"1F　工具柜","club":"1F　会所酒柜"}.get(id,"")
	var thirsty:bool=s.inv.count_kind("water")==0
	if s.inv.count_kind("meal")==0 and s.inv.count_kind("beef")==0: return "缺餐缺水" if thirsty else "缺餐"
	if thirsty: return "缺水"
	var need: String = s.market.need_text(s)
	if need.begins_with("第"): return need
	if need.begins_with("备货"): return need.trim_prefix("备货　")
	return ""

static func _draw(c: Node2D, id: String, p) -> void:
	var s=p.s
	var route: Dictionary = Harbor.ROUTES[id]
	var label := T.FONT
	c.draw_string(T.story(),Vector2(49,52),"旧城区 · 港湾街",0,-1,T.px(23),INK)
	c.draw_string(label,Vector2(628,70),"第 %d 日　%s" % [s.day.day,s.weather_name()],0,-1,T.px(20),SOFT)
	# 开口和袋盖只用两道墨线，和左侧地标共用笔触。
	c.draw_arc(Vector2(935,52),7,PI,TAU,13,INK,2,true)
	c.draw_rect(Rect2(921,52,28,26),INK,false,2.1)
	c.draw_line(Vector2(921,62),Vector2(949,62),INK,1.8)
	c.draw_line(Vector2(935,59),Vector2(935,66),INK,3)
	c.draw_string(T.story(),Vector2(624,151),route.name,0,-1,T.px(34),INK)
	c.draw_string(label,Vector2(868,151),Harbor.DISTRICTS[id],0,-1,T.px(20),SOFT)
	c.draw_string(label,Vector2(628,203),route.risk,0,-1,T.px(22),RED if route.risk=="高危" else SOFT)
	c.draw_string(label,Vector2(736,203),("%s    每晚一趟"%s.weather_name()) if s.flow.modern else "%d 分钟" % (route.time/60),0,-1,T.px(20),SOFT)
	var upper := Harbor.street_level(id)==2
	var approach := ""
	if upper:
		var x: int = Harbor.STREET_DOORS[id]
		approach = "上栈桥　·　"+("西段" if x<720 else ("中段" if x<1150 else "东段"))
		c.draw_string(label,Vector2(629,247),approach,0,-1,T.px(20),SOFT)
	elif id=="depot":
		c.draw_string(label,Vector2(629,247),"B1 临水，重伤倒下会溺亡",0,-1,T.px(20),RED)
	elif id=="ferry" and s.weather_name()=="暴雨":
		c.draw_string(label,Vector2(629,247),"暴雨停航，可沿栈桥步行",0,-1,T.px(20),SOFT)
	var tide: String = s.harbor.tide(s.day.day)
	var sea: String = {"low":"低潮","west":"西街涨潮","east":"东街涨潮"}[tide]
	if tide=="low" and s.harbor.visited.has("street"): sea+="　·　潮滩货箱"
	if s.harbor.boat(s.day.day): sea = ("低潮" if tide=="low" else sea)+"　·　临时渡船"
	for k in 2:
		var waves := PackedVector2Array()
		for i in 38: waves.append(Vector2(629+i,282+8*k+sin(i*PI/9.3)*2.6))
		c.draw_polyline(waves,SOFT,1.7,true)
	c.draw_string(label,Vector2(682,296),sea,0,-1,T.px(20),INK)
	var needs := _need(s,id)
	if upper and s.harbor.visited.has(id) and not (id in ["factory","scrapyard"] and s.market.events(s.day.day).has("shutdown")):
		needs=str(route.hint)
		var level: int = Harbor.City.SITES[id].event[1]
		var hint := needs.get_slice("　",2)
		var next: int = Harbor.City.next_day(s,id)
		if next>s.day.day: hint = ""
		if id=="fringe" and s.harbor.searched.has("relay_call"):
			hint = "答复北岸" if s.harbor.registered else "南堤仓库找老梁"
			if s.harbor.searched.has("relay_lit"): hint = "七盏灯"
		needs = "1F　"+needs.get_slice("　",0)
		if hint!="": needs+="\n"+["B1","1F","2F","3F"][level]+"　"+hint
	if s.flow.modern and id=="subway":
		needs="B1　旧货商"
		if s.market.orders.has("coffee") and s.records.counter.coffee_left(s)>0:
			needs+="\n烘焙铺寄卖 %d 袋咖啡"%s.records.counter.coffee_left(s)
		elif s.flow.flags.has("lost") and not s.flow.flags.has("bought_glasses"):
			needs+="\n1F　失物摊 · 墨镜"
	if not needs.is_empty():
		var color := RED if needs.begins_with("缺") or needs.begins_with("第") else INK
		c.draw_multiline_string(label,Vector2(628,351),needs,0,414,T.px(21),2,color)
	var blocked:String=s.flow.can_leave(s) if s.flow.modern else ""
	if blocked!="":
		c.draw_multiline_string(label,Vector2(628,474),blocked,0,409,T.px(22),2,RED)
	else:
		c.draw_line(Vector2(673,507),Vector2(954,504),INK,2.7,true)
		c.draw_line(Vector2(927,498),Vector2(954,504),INK,2.7,true)
	# 圈选和地图保留铅笔纹理，修过的近路盖一枚朱砂勾。
	_shore(c,s.harbor.boat(s.day.day),true,s.harbor.open_site(s,"scrapyard"))
	var n := 0
	for key: String in PINS:
		if not s.harbor.open_site(s,key): continue
		n += 1
		var spot: Vector2 = PINS[key]
		c.draw_set_transform(spot,0)
		var color := INK if key==id else SOFT
		_sketch(c,key,color)
		if s.harbor.can_start(key):
			var done := Vector2(75,-43)
			c.draw_polyline(PackedVector2Array([done+Vector2(-8,-1),done+Vector2(-3,6),done+Vector2(12,-13)]),INK,3.1,true)
		if p.show_keys:
			c.draw_string(label,Vector2(-88,-43),str(n),0,-1,T.px(18),color)
		c.draw_string(label,Vector2(-90,33),str(Harbor.ROUTES[key].name),HORIZONTAL_ALIGNMENT_CENTER,180,T.px(20),color)
		c.draw_set_transform(Vector2.ZERO,0)

static func _shore(c: Node2D, boat: bool, compass := true, scrapyard:=true) -> void:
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
	for pair in [["apartment","ferry"],["depot","ferry"],["factory","scrapyard"],["factory","apartment"],
			["subway","club"],["subway","depot"],["fringe","office"],["office","ferry"]]:
		if not scrapyard and "scrapyard" in pair: continue
		var a: Vector2 = PINS[pair[0]]
		var b: Vector2 = PINS[pair[1]]
		c.draw_dashed_line(a.lerp(b,0.40),a.lerp(b,0.63),INK,2.4,5.0)
	if boat: c.draw_dashed_line(Vector2(118,530),Vector2(463,545),FAINT,2.2,5.0)
	if not compass: return
	var north := Vector2(562,52)
	c.draw_circle(north,16,FAINT,false,1.0,true)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,-25),north+Vector2(-5,14),north+Vector2(0,8),north+Vector2(5,14)]),INK)

static func _sketch(c: Node2D, id: String, color: Color) -> void:
	var faint := Color(color,0.43)
	if id in ["office","club"]:
		for n in 3:
			var rise := 29+12*(n if id=="office" else (2 if n==1 else 0))
			var x := -47+32*n
			c.draw_rect(Rect2(x,-rise,29,rise),color,false,1.8)
			for y in range(-rise+8,-2,8):
				c.draw_line(Vector2(x+4,y),Vector2(x+25,y),faint,2)
		return
	if id=="fringe":
		for d in [-1,1]:
			c.draw_line(Vector2(10*d,0),Vector2(0,-47),color,2)
			for r in [14,21]:
				c.draw_arc(Vector2(0,-35),r,-.7,.7,10,color,1.7)
				c.draw_arc(Vector2(0,-35),r,PI-.7,PI+.7,10,color,1.7)
		c.draw_circle(Vector2(0,-35),4,color)
		return
	if id=="subway":
		c.draw_arc(Vector2(0,0),41,-PI,0,33,color,3)
		c.draw_arc(Vector2(0,0),33,-PI,0,33,faint,2)
		for d in [-1,1]: c.draw_line(Vector2(24*d,2),Vector2(d*6,-22),color,2)
		return
	if id=="scrapyard":
		for point in [Vector2(-42,-22),Vector2(2,-22),Vector2(-23,-46)]:
			c.draw_rect(Rect2(point,Vector2(39,22)),color,false,1.7)
			c.draw_rect(Rect2(point+Vector2(3,3),Vector2(26,16)),faint)
			c.draw_circle(point+Vector2(34,9),2,color)
		return
	if id=="factory":
		for x in [-40,-28]:
			c.draw_rect(Rect2(x,-54,6,30),color)
			c.draw_line(Vector2(x-1,-54),Vector2(x+8,-54),color,2)
	for x in [-56,57]: c.draw_line(Vector2(x,0),Vector2(x,-30),color,2.0,true)
	c.draw_line(Vector2(-77,0),Vector2(77,0),color,2,true)
	c.draw_line(Vector2(-67,4),Vector2(67,4),faint,1,true)
	if id in ["depot","factory"]:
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
