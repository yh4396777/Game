extends Node2D
## 铺门笺与旧纸图。纸图只读藏品，不订阅世界状态。
const T = preload("res://ui/theme.gd")
const Chart = preload("res://ui/chart.gd")
const Keys = preload("res://ui/keymap.gd")
const Load=preload("res://pack/return_load.gd")
const Air=preload("res://raid/air.gd")
const Prices=preload("res://shop/street_prices.gd")
const INK := Color("203937")
const TEAL := Color("315952")
const RED := Color("972f20")
const SEPIA := Color("5c4832")
const SHEET := Rect2(250,120,1100,660)
var _papers: Array[Dictionary]
var _index := 0
var _paper: ShaderMaterial
var _lift: Tween
var _rng := RandomNumberGenerator.new()

static func render(p) -> void:
	if not p.s.away() and p.arg!="papers":
		p.set_meta("map_phone",false)
		_door(p)
		return
	var pages: Array[Dictionary] = p.s.harbor.trail.stories.maps()
	if pages.is_empty():
		p.clear()
		return
	p._area(SHEET.position.x,SHEET.position.y,SHEET.size.x,SHEET.size.y)
	p.card.pivot_offset = SHEET.size * .5
	var ink := new()
	ink._papers = pages
	ink._paper = _background(p.card, OLD_PAPER)
	p.card.add_child(ink)
	ink._turn(-1)
	if pages.size() > 1:
		ink._leaf(p,-1,"上一张",49)
		ink._leaf(p,1,"下一张",841)
	_button(p,Keys.hint(KEY_M,"收起",p.show_keys),"back",Rect2(435,555,230,68)).set_meta("entry",true)

func _leaf(p, delta: int, title: String, x: int) -> void:
	var hint := ("←  " + title if delta < 0 else title + "  →") if p.show_keys else title
	var b := T.button(p.card,hint,Rect2(x,555,210,68),_turn.bind(delta),false,T.px(21))
	b.set_meta("intent","previous_paper" if delta<0 else "next_paper")
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)
	_style(b,false)

func _input(ev: InputEvent) -> void:
	if _papers.size()<2: return
	var step := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if Keys.resolve(ev.keycode)==KEY_M: return
		if ev.keycode in [KEY_LEFT,KEY_PAGEUP]: step = -1
		if ev.keycode in [KEY_RIGHT,KEY_PAGEDOWN]: step = 1
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index==MOUSE_BUTTON_WHEEL_UP: step = -1
		if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN: step = 1
	if step:
		get_viewport().set_input_as_handled()
		_turn(step)

func _turn(step: int) -> void:
	_index = posmod(_index+step,_papers.size())
	var page := _papers[_index]
	var card := get_parent() as Control
	card.accessibility_name = "%s。%s。%s" % [page.title,page.source,page.note]
	var seed_value := posmod(hash(page.id),997)
	_paper.set_shader_parameter("offset",float(seed_value))
	_paper.set_shader_parameter("perforated",page.motif=="rail")
	var rest := -.022 + .004*(seed_value%10)
	if _lift: _lift.kill()
	card.rotation = rest
	if not T.reduced:
		card.rotation += .031 * step
		_lift = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_lift.tween_property(card,"rotation",rest,.16)
	queue_redraw()

static func _sheet(p, r: Rect2) -> Node2D:
	p._area(r.position.x, r.position.y, r.size.x, r.size.y)
	_background(p.card,Chart.PAPER)
	var pen := Node2D.new()
	p.card.add_child(pen)
	return pen

static func _background(card: Control, code: String) -> ShaderMaterial:
	var page := ColorRect.new()
	card.add_child(page)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = card.size * Vector2(1180.0 / 1100, 740.0 / 660)
	page.position = (card.size - page.size) * .5
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	page.material = mat
	return mat

static func _button(p, title: String, command: String, r: Rect2, strong := false) -> Button:
	var b: Button = p._btn(title, command, r.position.x, r.position.y, r.size.x, strong, r.size.y, T.px(26 if strong else 21))
	_style(b, strong or command=="aid")
	return b

static func _style(b: Button, accent: bool) -> void:
	b.set_meta("custom_focus", true)
	for state in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state, RED if accent or state!="font_color" else INK)
	b.draw.connect(func():
		if not (b.has_focus() or b.is_hovered()): return
		var a := Vector2(b.size.x * .5, b.size.y - 6)
		b.draw_line(a - Vector2(39,0), a + Vector2(40,-1), RED, 2.5, true))

static func _door(p) -> void:
	var s = p.s
	if p.arg=="filter" and Air.offered(s):
		var cost:="换芯后滤罐多 %d 秒，只用这一晚。\n付 %d G，手里剩 %d G。"%[int(Air.BONUS),Air.FEE,s.day.cash-Air.FEE]
		if s.day.cash<Air.FEE:
			p._choice("旧街摊换芯","还差 %d G。原来的滤罐照样能用。"%(Air.FEE-s.day.cash),"","back")
		else:
			p._choice("旧街摊换芯",cost,"换芯出发","filter_depart/"+str(s.day.day),"先不换")
		return
	var reason: String = s.flow.can_leave(s)
	var evening: bool = s.day.hour >= 18 and s.day.hour < 22
	if reason.is_empty() and not evening: reason = "夜探时段为 18:00 至 22:00。"
	if reason.is_empty() and s.day.pressure >= 5: reason = "压力过高，今晚无法外出。"
	var extras := []
	if not s.harbor.rewards.is_empty() and evening and s.day.raid == "fresh":
		var ticket: Dictionary = s.harbor.rewards.front()
		extras.append(["领取%s　%d 分" % [s.inv.info(ticket.kind).name, ticket.q], "claim"])
	if s.can_seek_aid(): extras.append(["求助一餐一水 · 放弃夜探", "aid"])
	if Air.offered(s):
		extras.push_front(["旧街摊换芯　%d G　多 %d 秒"%[Air.FEE,int(Air.BONUS)],"filter_offer/"+str(s.day.day)])
	var w := 760 if T.large else 568
	var seconds:=Air.capacity(s)
	var spare:=seconds>Air.BASE
	var wanted:=Prices.wanted(s) if reason.is_empty() else ""
	var height := (394 if T.large else 335) + extras.size() * 64
	if reason.is_empty():
		height+=136 if T.large else 90
		height+=T.px(33)*(1+int(spare)+int(wanted!=""))
	var pen := _sheet(p, Rect2(1490-w, 461-height*.5, w, height))
	p.card.pivot_offset = p.card.size*.5
	p.card.rotation = -.018
	var tide: String = {"low":"低潮", "east":"东街涨潮", "west":"西街涨潮"}[s.harbor.tide(s.day.day)]
	var weather := "%02d:00　%s　%s" % [s.day.hour, s.weather_name(), tide]
	var note := reason
	if reason.is_empty():
		var time:=preload("res://ui/field_reserves.gd").clock(seconds)
		note="滤罐  "+time+("　出门装入包内滤芯 ×1" if spare else "　今晚只走一趟")
		note+="\n跑得越快越费气，翻箱也耗气。"
		note+="\n耗尽就撤回，带不回新找到的东西。"
		if spare: note+="\n标成自留的滤芯不消耗。"
		if Load.bare_limit(s)>Load.PIPE_LOAD: note+="\n吃饱了，攀管能背 %d kg。"%(Load.pipe_limit(s)/1000)
		else: note+="\n吃饱后，攀管能多背 %d kg。"%(Load.MEAL_BONUS/1000)
		if s.body.illness>0: note+="\n肠胃不舒服，喝足也省不了力。"
		elif s.Run.water_saving(s)>0: note+="\n水喝够了，侧闪省 %d 点体力。"%int(s.Run.WATER_SAVING)
		else: note+="\n喝足后，侧闪省 %d 点体力。"%int(s.Run.WATER_SAVING)
		if wanted!="": note+="\n"+wanted
	p.card.accessibility_name = weather + "。" + note
	pen.draw.connect(_note.bind(pen, w, weather, note))
	var y := height - extras.size()*64 - 109
	if reason.is_empty():
		_button(p, Keys.hint(KEY_E, "推门夜探", p.show_keys), "depart/trail", Rect2(24,y,w*.49,70), true)
		p.shortcuts[KEY_E] = "depart/trail"
	_button(p, Keys.hint(KEY_B, "背包", p.show_keys), "bag", Rect2(w*.52,y,w*.24,70))
	p.shortcuts[KEY_B] = "bag"
	p.shortcuts[KEY_TAB] = "bag"
	_button(p, "留下", "back", Rect2(w*.76,y,w*.20,70)).set_meta("entry", true)
	for action in extras:
		y += 65
		_button(p, action[0], action[1], Rect2(32,y,w-64,62))

static func _note(c: Node2D, w: int, weather: String, note: String) -> void:
	# 夜班笺上的旧铺门印，暖光从卷帘下漏出来。
	var base := Vector2(95,128)
	c.draw_set_transform(base)
	c.draw_rect(Rect2(-37,-63,74,63), INK, false, 2)
	c.draw_rect(Rect2(-33,-59,66,55), Color(TEAL,.22))
	for y in range(-58,-8,6): c.draw_line(Vector2(-33,y), Vector2(33,y), INK, 1.5)
	c.draw_line(Vector2(-44,-68),Vector2(44,-68),INK,5)
	c.draw_line(Vector2(-30,-6),Vector2(30,-6),RED,4)
	c.draw_line(Vector2(-49,1),Vector2(48,1),INK,2)
	for x in range(-30,31,9): c.draw_line(Vector2(x,5),Vector2(x*1.35,15),Color(RED,.6),1.3)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_string(T.display(),Vector2(168,84),"临街门",0,-1,T.px(33),INK)
	c.draw_string(T.FONT,Vector2(169,131),weather,0,-1,T.px(20),TEAL)
	c.draw_line(Vector2(42,162),Vector2(w-42,160),Color(INK,.6),1.6)
	c.draw_multiline_string(T.story(),Vector2(52,208),note,0,w-94,T.px(21),-1,INK)

# 每张旧纸的破口、渍圈、地图底纹和描线只随纸张变化。翻回同一页笔迹不抖动。
const OLD_PAPER := """
shader_type canvas_item;
render_mode unshaded;
uniform float offset;
uniform bool perforated;
float hash2(vec2 p) {
	vec3 k=fract(p.xyx*vec3(.1031,.1030,.0973));
	k+=dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}
float grain(vec2 p) {
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p)), i=floor(p);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}
float crease(float d) {
	return sign(d)*.09*exp(-abs(d)*.11)+.13*exp(-abs(d)*.8)-.035*exp(-abs(d)*.03);
}
void fragment() {
	vec2 p=UV*vec2(1180.,740.)-40.;
	vec2 q=p+offset;
	vec2 dist=min(p,vec2(1100.,660.)-p);
	float pulp=hash2(floor(q));
	float dust=grain(q/4.);
	float tide=grain(q/75.);
	float tear=grain(q/16.)*6.+dust*3.+pulp*1.7;
	float edge=min(min(dist.x,dist.y),dist.x+dist.y-12.-27.*grain(p/170.+offset));
	if (perforated) edge=min(edge,length(vec2(dist.x,mod(p.y,22.)-11.))-8.);
	float fold=min(abs(p.x-354.),abs(p.x-740.));
	edge=min(edge,dist.y+fold*.55-7.-20.*grain(p/112.+offset));
	edge=min(edge,dist.x+.53*abs(p.y-328.)-4.-21.*grain(p/91.+offset))-tear;
	float ripple=tear*.3+grain(q/34.)*2.;
	float light=crease(p.x-354.+ripple)+crease(740.-p.x+ripple)+crease(p.y-328.+ripple);
	float ring=length((p-vec2(953.-mod(offset,145.),461.))*vec2(.93,1.))+ripple;
	float stain=(1.-smoothstep(0.,8.,abs(ring-85.)))*.24*grain(q/17.)+.13*smoothstep(.60,.89,tide);
	float worn=(1.-smoothstep(0.,53.,edge))*(.06+.20*dust);
	vec3 tint=mix(vec3(.90,.81,.62),vec3(.82,.83,.74),hash2(vec2(offset)));
	vec3 paper=tint-vec3(.74,.90,1.)*(worn+stain+length(p-vec2(520.,332.))*.00019);
	paper+=light+.077*(pulp-.5)+.055*(dust-.5)+.078*(tide-.5);
	float mask=smoothstep(-.67,.67,edge);
	float shade=.76*smoothstep(-30.,2.,edge+p.y*.014-4.);
	COLOR=vec4(mix(vec3(.038,.025,.015),paper,mask),mix(shade,1.,mask));
}
"""

func _draw() -> void:
	var page := _papers[_index]
	_rng.seed = hash(page.id)
	_fragments(page.motif)
	match page.motif:
		"yard": _yard()
		"wharf": _wharf()
		"mill": _mill()
		"rail": _rail()
		"hill": _hill()
		"mast": _mast()
	for i in 3:
		_line([350+i,40,351+i,296,350+i,466,351+i,589],Color(1.,.94,.78,.16),1.1)
		_line([37,324+i,166,325+i,537,324+i,710,325+i],Color(1.,.94,.78,.19),1.1)
	# 铅印标题和手记分开。折痕处不排小字。
	draw_set_transform(Vector2(67,105),-.035)
	draw_string(T.display(),Vector2.ZERO,page.title,0,625,T.px(35),INK)
	_line([0,16,128,14,245,16,308,13],Color(SEPIA,.75),1.5)
	draw_set_transform(Vector2(765,241),.015)
	draw_string(T.story(),Vector2.ZERO,page.source,0,300,T.px(19),RED)
	var note: String = page.note.replace("，","，\n")
	draw_multiline_string(T.story(),Vector2(-4,67),note,0,314,T.px(20),-1,INK)
	draw_set_transform(Vector2.ZERO)
	_line([56,544,388,541,590,542,910,540,1043,543],Color(SEPIA,.63),1.1)

func _points(coords: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0,coords.size()-1,2): points.append(Vector2(coords[i],coords[i+1]))
	return points

func _line(coords: Array, ink := INK, weight := 2.) -> void:
	var path := _points(coords)
	var stroke := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var start := path[i-1]
		var end := path[i]
		var count := ceili(start.distance_to(end)/12.)
		for j in range(1,count):
			stroke.append(start.lerp(end,j/float(count))+Vector2(_rng.randf_range(-1,1),_rng.randf_range(-1,1)))
		stroke.append(end)
	draw_polyline(stroke,ink,weight,true)
	if weight>=2.: draw_polyline(Transform2D(0.,Vector2(2,1))*stroke,Color(ink,.19),1.2,true)

func _fill(coords: Array, color: Color, pen := true) -> void:
	draw_colored_polygon(_points(coords),color)
	if pen: _line(coords+coords.slice(0,2))

func _fragments(motif: String) -> void:
	var pale := Color(INK,.16)
	# 残留的地籍图只画散落的房基，位置来自纸张种子，与关卡坐标无关。
	for cluster in [Vector2(61,186),Vector2(388,79),Vector2(602,64),Vector2(806,63),Vector2(779,440)]:
		draw_set_transform(cluster,_rng.randf_range(-.32,.27))
		for y in range(0,74,24):
			var x := 0
			while x<137:
				var w := _rng.randi_range(14,49)
				if _rng.randf()>.30:
					var block := Rect2(x,y,w,_rng.randi_range(14,20))
					draw_rect(block,Color(TEAL,_rng.randf_range(.04,.17)))
					draw_rect(block,pale,false,1.3)
				x += w+_rng.randi_range(4,15)
	draw_set_transform(Vector2.ZERO)
	var bank := [51,386,133,376,165,392,210,392,218,422,290,430,342,420,386,439,440,438,537,428,561,442,609,419,657,431,710,412]
	var low := motif in ["mast","wharf"]
	var wash := Color(TEAL,.24 if low else .105)
	_fill(bank+[698,462,593,485,460,505,334,489,245,506,130,485,69,458],wash,false)
	_line(bank,Color(INK,.62),1.65)
	for depth in [5,11,18]:
		var contour := _points(bank)
		for n in contour.size(): contour[n] += Vector2(_rng.randf_range(-2.,2.),depth)
		draw_polyline(contour,Color(TEAL,.39),1.25,true)
	for i in 102:
		var x := _rng.randi_range(78,660)
		var y := _rng.randi_range(445,505)
		_line([x,y,x+_rng.randi_range(5,38),y+_rng.randi_range(-2,2)],Color(TEAL,_rng.randf_range(.2,.56)),1.4)
	for i in 60:
		var x := _rng.randi_range(76,656)
		var y := _rng.randi_range(142,330)
		_line([x,y,x+_rng.randi_range(10,50),y-2],pale,1.1)
	# 小罗盘印和缺墨的外圈，没有随朝向旋转的指针。
	var rose := Vector2(975,117)
	for r in [41,46]:
		draw_arc(rose,r,-1.7,4.31,64,Color(RED,.56),1.55,true)
	for i in 8:
		draw_set_transform(rose,PI*i/4.-.27)
		var h := 57 if i%2==0 else 29
		_fill([-7,-7,0,-h,0,0],Color(RED,.76),false)
		_line([0,-h,7,-7],Color(RED,.69),1.35)
	draw_set_transform(Vector2.ZERO)

func _house(x: int, y: int, w: int, h: int) -> void:
	var base := y+h
	for i in range(-6,w+28,4):
		var ground := base-i*4./w
		_line([x+i,ground,x+i+12,ground+_rng.randf_range(4.,13.)],Color(INK,.42),1.35)
	_fill([x,y,x+w,y-8,x+w,base-4,x,base],Color("d4c298e0"))
	_fill([x+w,y-8,x+w+27,y+2,x+w+28,base-10,x+w,base-4],Color(TEAL,.32))
	_line([x-7,y+2,x+w+1,y-8,x+w+31,y+3],INK,3.2)
	for dx in range(9,w-12,19):
		for dy in range(9,h-12,24):
			var top := y+dy-7.*dx/w
			draw_rect(Rect2(x+dx,top,10,14),Color(INK,_rng.randf_range(.37,.81)))
			draw_line(Vector2(x+dx,top+5),Vector2(x+dx+10,top+4),Color("d5c4a0"),1.3)
	for i in range(6,h-9,7):
		_line([x+w,y+i-8,x+w+27,y+i],Color(INK,.58),1.15)

func _yard() -> void:
	_house(90,274,98,108)
	_house(461,317,139,116)
	for x in [478,562]:
		_line([x,227,x+3,310],INK,4.)
	_line([478,232,562,308,562,232,478,307])
	_fill([461,176,543,163,577,177,575,231,496,243,459,231],Color(TEAL,.27))
	_line([459,176,493,189,578,177,579,170,543,155,455,170,459,176],INK,2.5)
	for x in range(465,493,4): _line([x,177+(x-465)*.36,x,230+(x-465)*.36],INK,1.3)
	for y in [198,222]: _line([459,y,493,y+11,575,y])
	_line([181,251,292,287,347,292,438,277,515,245],INK,2.25)
	for x in [224,306,393]:
		var y := 267 if x==224 else 290 if x==306 else 283
		_fill([x,y,x+38,y+7,x+34,y+86,x+20,y+83,x+16,y+34,x+8,y+81,x-7,y+78],Color(RED if x==306 else TEAL,.47))
		for dx in [4,28]: _line([x+dx,y-6,x+dx-3,y+7],INK,3.4)
	_fill([318,142,355,158,328,209,288,165],Color(RED,.37))
	_line([316,143,329,210,306,220,321,232,292,255],INK,1.5)
	_line([288,165,355,158],INK,1.5)

func _wharf() -> void:
	_house(94,304,101,80)
	_line([192,301,206,193,247,197,235,321,259,372],INK,4.)
	_line([197,287,238,249,205,209,188,182,402,219,404,239,184,203,189,183])
	_line([205,183,231,144,409,219,393,335])
	for x in range(195,380,34):
		var y := 183+(x-195)*.17
		_line([x,y,x+12,y+23,x+34,y+6],INK,1.6)
	_fill([288,326,360,337,512,328,673,272,631,357,565,404,373,409,304,382],Color(TEAL,.29))
	_line([303,366,391,381,517,369,637,334],RED,5.)
	for x in range(335,570,19):
		_line([x,385,x+10,405],INK,1.5)
	_line([437,333,437,262,529,259,526,323,553,318,552,282,527,283],INK,2.7)
	_line([477,261,482,181,478,194,516,201,482,209],RED,2.1)
	for x in range(447,527,20): draw_rect(Rect2(x,273,11,18),INK)
	for x in [369,493,576]:
		_line([x,396,x-22,434,x+10,434,x,396],INK,2.8)

func _mill() -> void:
	for x in [142,197]:
		_fill([x,267,x+5,134,x+30,134,x+34,268],Color(RED,.27))
		_line([x,135,x+34,135],INK,4.2)
		for i in range(0,99,8): _line([x+6,141+i,x+26,143+i],SEPIA,1.2)
	_house(107,273,278,115)
	for x in [107,201,295]:
		_fill([x,270,x+64,209,x+93,265],Color(TEAL,.29))
		for i in range(0,27,7): _line([x+6+i,269,x+62+i,216+i],SEPIA,1.2)
	_line([415,158,682,152,685,184,413,190,417,158],INK,3.)
	for x in range(424,648,38): _line([x,159,x+19,188,x+38,156])
	for x in [532,560]: _line([x,185,x+1,285],INK,3.)
	_fill([514,258,574,257,567,303,549,322,529,310],Color(INK,.44))
	_line([544,316,548,343,566,365,571,381,562,406,538,417,513,404,509,385],INK,5.)
	_fill([520,388,493,386,436,356,479,392,445,407,492,400],Color(RED,.8),false)

func _rail() -> void:
	for r in [156,139,124]:
		draw_arc(Vector2(324,362),r,-PI,0,64,Color(INK,.56),3.2,true)
	for n in 24:
		var axis := Vector2.from_angle(PI+n*PI/24.)
		draw_line(Vector2(324,362)+axis*139,Vector2(324,362)+axis*156,TEAL,1.7)
	_line([75,407,317,347,613,368,683,422],INK,3.2)
	for x in [351,472,583]:
		draw_circle(Vector2(x,395),24,Color(INK,.64))
		draw_circle(Vector2(x,395),16,INK,false,3.,true)
	_fill([296,261,321,238,593,255,637,284,635,397,302,379],Color("b8ab88"))
	_line([296,265,631,285,589,304,588,394])
	for x in range(317,566,51):
		var y := 283+(x-317)*.056
		_fill([x,y,x+37,y+2,x+36,y+55,x,y+53],Color(RED if x==470 else TEAL,.54))
	_line([302,354,636,370],RED,5.)
	_line([486,286,486,299,477,318,498,318,486,299],RED,3.)
	for x in [326,518]: _line([x,255,x-23,218,x+32,193,x-2,164,x-52,173],INK,1.8)

func _hill() -> void:
	_house(128,189,118,194)
	_house(246,161,92,234)
	_house(348,239,87,162)
	_house(454,344,153,74)
	_line([465,337,464,227,571,231,635,226,639,346],INK,2.5)
	_fill([476,228,582,232,570,294,515,310,450,281],Color(RED,.35))
	for x in [487,503,522,548,564]: _line([x,235,x-17,286],Color(RED,.6),1.7)
	for x in range(457,620,24):
		_line([x,337,x-10,313,x-1,319,x,328,x+13,304,x+11,326,x,336],TEAL,2.3)
	_line([263,158,262,136,325,133,327,150,268,155],RED,2.5)

func _mast() -> void:
	_fill([133,374,215,343,267,352,319,331,376,389,452,415,297,422,220,404],Color(TEAL,.28))
	draw_set_transform(Vector2(0,59),0.,Vector2(1.,.83))
	_fill([234,349,261,188,297,187,326,347],Color("d9c299"))
	_fill([248,260,258,216,303,214,312,254],Color(RED,.65))
	_line([241,187,318,184,305,178,305,145,251,145,251,177,240,187],INK,3.)
	_fill([241,146,276,115,317,144],Color(INK,.52))
	_line([277,116,277,99],INK,2.)
	_fill([301,153,664,104,681,197,301,169],Color(RED,.14),false)
	for x in [258,271,284,297]: _line([x,149,x,180],INK,3.6)
	for i in range(0,69,7): _line([267-i*.19,263+i,303+i*.19,261+i],Color(INK,.59),1.3)
	draw_set_transform(Vector2.ZERO)
	_line([487,407,481,233,629,224,605,233,549,307],INK,5.)
	_line([545,229,547,272],INK,3.)
	_fill([493,353,513,336,526,285,546,272,561,291,570,338,590,351],Color(RED,.6))
	draw_circle(Vector2(544,362),10,INK)
