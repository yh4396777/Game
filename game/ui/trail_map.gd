extends Node2D
## 铺门笺与旧纸图。纸图只读藏品，不订阅世界状态。
const T = preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Sketch = preload("res://ui/harbor_sketch.gd")
const PaperIndex = preload("res://ui/paper_index.gd")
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
const COPY_WIDTH:=344
const EXTRA_PITCH:=66
var _papers: Array[Dictionary]
var _index := 0
var _paper: ShaderMaterial
var _lift: Tween
var _tabs: Array[Button] = []
var _clip: Button
var _clip_page := -1
var _book: RefCounted
var _mark := -1
var _run_id:String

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
	var initial:=-1
	if pages.size() > 1:
		initial=ink._index_pages(p)
		ink._leaf(p,-1,"上一张",49)
		ink._leaf(p,1,"下一张",841)
	ink._turn(initial)
	_button(p,Keys.hint(KEY_M,"收起",p.show_keys),"back",Rect2(435,555,230,68)).set_meta("entry",true)

# 纸夹随本次翻阅保留。只挂在这一本旧纸图上，不写入存档或改动公用纸样。
func _index_pages(p) -> int:
	_run_id=p.s.run_id
	_book = p.s.harbor.trail.stories
	var clip: Dictionary = _book.get_meta("paperclip",{})
	for i in _papers.size():
		var page := _papers[i]
		if clip.get("id")==page.id and clip.get("run")==_run_id: _mark=i
		var tab := _tool(p,"paper/"+page.id,Rect2(1090,62+i*84,157,72),_open.bind(i))
		p.card.move_child(tab,0)
		tab.set_meta("title",page.title)
		tab.draw.connect(PaperIndex.tab.bind(tab,i,page.motif,p.show_keys and Keys.key(KEY_M)!=KEY_1+i))
		_tabs.append(tab)
	_clip = _tool(p,"clip_paper",Rect2(425,17,290,80),_release_clip)
	_clip.button_down.connect(func(): _clip_page=_index)
	_clip.draw.connect(PaperIndex.clip.bind(_clip,p.show_keys and Keys.key(KEY_M)!=KEY_C))
	if _mark>=0:
		# 新捡的图先摊开一次，下次再回到夹住的地方。
		if clip.get("latest")==_papers.back().id: return _mark
		clip.latest=_papers.back().id
	return -1

static func _tool(p, id:String, area:Rect2, action:Callable) -> Button:
	var b:=T.button(p.card,"",area,action,false,T.px(T.LINE_ITEM))
	b.set_meta("intent",id)
	b.set_meta("custom_focus",true)
	for state in ["hover","pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)
	return b

func _open(i:int) -> void:
	if i!=_index: _turn(i-_index)

func _release_clip() -> void:
	# 同一只夹子会随纸页重画。按下后翻过页，即使又翻回也不延续上次的手势。
	if _clip_page==_index: _toggle_clip()

func _toggle_clip() -> void:
	_clip_page=-1
	if _mark==_index:
		_mark=-1
		_book.remove_meta("paperclip")
	else:
		_mark=_index
		_book.set_meta("paperclip",{"run":_run_id,"id":_papers[_mark].id,"latest":_papers.back().id})
	_refresh_tabs()

func _refresh_tabs() -> void:
	if not _clip: return
	for i in _tabs.size():
		var tab:=_tabs[i]
		tab.set_meta("current",i==_index)
		tab.set_meta("marked",i==_mark)
		tab.accessibility_name=("正在看" if i==_index else "翻至")+str(tab.get_meta("title"))+("，夹着纸夹" if i==_mark else "")
		tab.queue_redraw()
	_clip.set_meta("marked",_mark==_index)
	_clip.set_meta("distant",_mark>=0 and _mark!=_index)
	_clip.accessibility_name="取下纸夹" if _mark==_index else ("夹住这张" if _mark<0 else "移到这张")
	_clip.queue_redraw()

func _leaf(p, delta: int, title: String, x: int) -> void:
	var hint := ("←  " + title if delta < 0 else title + "  →") if p.show_keys else title
	var b := T.button(p.card,hint,Rect2(x,555,210,68),_turn.bind(delta),false,T.px(T.BODY))
	b.set_meta("intent","previous_paper" if delta<0 else "next_paper")
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)
	_style(b,false)

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or get_parent().is_queued_for_deletion(): return
	if _papers.size()<2: return
	var step := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed or Keys.resolve(ev.keycode)==KEY_M: return
		if ev.keycode>=KEY_1 and ev.keycode<KEY_1+_papers.size():
			get_viewport().set_input_as_handled()
			_open(ev.keycode-KEY_1)
			return
		if ev.keycode==KEY_C:
			get_viewport().set_input_as_handled()
			if not _clip.button_pressed: _toggle_clip()
			return
		if ev.keycode in [KEY_LEFT,KEY_PAGEUP]: step = -1
		if ev.keycode in [KEY_RIGHT,KEY_PAGEDOWN]: step = 1
	elif ev is InputEventMouseButton:
		if not ev.pressed:
			if ev.button_index==MOUSE_BUTTON_LEFT and not Rect2(Vector2.ZERO,_clip.size).has_point(_clip.get_global_transform().affine_inverse()*ev.position):
				_clip_page=-1
			return
		if ev.button_index==MOUSE_BUTTON_WHEEL_UP: step = -1
		if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN: step = 1
	if step:
		get_viewport().set_input_as_handled()
		_turn(step)

func _turn(step: int) -> void:
	_clip_page=-1
	_index = posmod(_index+step,_papers.size())
	_refresh_tabs()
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
		card.rotation += .031 * signi(step)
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
	var b: Button = p._btn(title, command, r.position.x, r.position.y, r.size.x, strong, r.size.y, T.px(T.ACTION if strong else T.BODY))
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
	var rows:=Reading.rows(note,w-94,T.px(T.BODY))
	var y:=208+T.px(31)*(rows.size()-1)+T.px(24)
	var height:=y+109+extras.size()*EXTRA_PITCH
	var pen := _sheet(p, Rect2(1490-w, 450-height*.5, w, height))
	p.card.pivot_offset = p.card.size*.5
	p.card.rotation = -.018
	p.card.accessibility_name = weather + "。" + note
	pen.draw.connect(_note.bind(pen, w, weather, rows))
	if reason.is_empty():
		_button(p, Keys.hint(KEY_E, "推门夜探", p.show_keys), "depart/trail", Rect2(24,y,w*.52-32,70), true)
		p.shortcuts[KEY_E] = "depart/trail"
	_button(p, Keys.hint(KEY_B, "背包", p.show_keys), "bag", Rect2(w*.52,y,w*.24-6,70))
	p.shortcuts[KEY_B] = "bag"
	p.shortcuts[KEY_TAB] = "bag"
	_button(p, "留下", "back", Rect2(w*.76,y,w*.20,70)).set_meta("entry", true)
	y+=78
	for action in extras:
		_button(p, action[0], action[1], Rect2(32,y,w-64,62))
		y+=EXTRA_PITCH

static func _note(c: Node2D, w: int, weather: String, rows:Array[String]) -> void:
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
	c.draw_string(T.display(),Vector2(168,84),"临街门",0,-1,T.px(T.TITLE),INK)
	c.draw_string(T.FONT,Vector2(169,131),weather,0,-1,T.px(T.LINE_ITEM),TEAL)
	c.draw_line(Vector2(42,162),Vector2(w-42,160),Color(INK,.6),1.6)
	for i in rows.size(): c.draw_string(T.story(),Vector2(52,208+i*T.px(31)),rows[i],0,w-94,T.px(T.BODY),INK)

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
	float fold=min(abs(p.x-354.),abs(p.x-722.));
	edge=min(edge,dist.y+fold*.55-7.-20.*grain(p/112.+offset));
	edge=min(edge,dist.x+.53*abs(p.y-328.)-4.-21.*grain(p/91.+offset))-tear;
	float ripple=tear*.3+grain(q/34.)*2.;
	float light=crease(p.x-354.+ripple)+crease(722.-p.x+ripple)+crease(p.y-328.+ripple);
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
	Sketch.new().draw(self,page.motif)
	# 铅印标题和手记分开。折痕处不排小字。
	draw_set_transform(Vector2(67,105),-.035)
	var title_w:=T.display().get_string_size(page.title,0,-1,T.px(T.TITLE)).x
	draw_string(T.display(),Vector2.ZERO,page.title,0,335,T.px(T.TITLE),INK)
	draw_polyline(PackedVector2Array([Vector2(-1,15),Vector2(title_w*.6,13),Vector2(title_w+5,15)]),Color(SEPIA,.74),1.55,true)
	draw_set_transform(Vector2(736,241),.015)
	draw_string(T.story(),Vector2.ZERO,page.source,0,COPY_WIDTH,T.px(T.LINE_ITEM),RED)
	var note: String = page.note.replace("，","，\n")
	draw_multiline_string(T.story(),Vector2(0,67),note,0,COPY_WIDTH,T.px(T.BODY),-1,INK)
	draw_set_transform(Vector2.ZERO)
