extends Control
## 日志只读取会话。地名在夜航图上定位，楼层图只能合起，不能开始行走或交易。
const T = preload("res://ui/theme.gd")
const Routes = preload("res://ui/routes.gd")
const Chart = preload("res://ui/chart.gd")
const Icons = preload("res://ui/icons.gd")
var host
var records: Array[Dictionary] = []
var selected := 0
var rows: Array[Button] = []
var list := ScrollContainer.new()
var text := RichTextLabel.new()
var locate: Button
var floors: Button
var chart
var entry_art := Node2D.new()
var sheet := ColorRect.new()
var on_map := false
var left := 408
var detail_width := 628
var game: Node
var scroll_positions: Dictionary={}
var active_title:=""

static func render(p) -> void:
	p._card("港区日志",1312 if p.large_type else 1080,760 if p.large_type else 742,true,T.LEI)
	var book := new()
	p.card.add_child(book)
	book._bind(p)

func _collect(s) -> void:
	records = preload("res://story/journal.gd").new().collect(s)
	for row in records:
		if row.where.is_empty() and Routes.PINS.has(row.place):
			row.where = Routes.Harbor.ROUTES[row.place].name
		row.key = row.get("id", "title:" + row.title)

func _bind(p) -> void:
	host=p
	game=p.get_parent()
	while game!=null and not "world" in game: game=game.get_parent()
	size=p.card.size
	mouse_filter=MOUSE_FILTER_IGNORE
	_collect(p.s)
	if p.large_type: left=460
	detail_width=int(size.x)-left-48
	var mark: Dictionary = p.get_meta("journal_selection",{})
	if mark.get("session")==p.s.get_instance_id() and mark.get("latest")==records[0].key:
		scroll_positions=mark.get("positions",{})
		for i in records.size():
			if mark.title==records[i].key: selected=i
	T.label(self,"第 %d 日" % p.s.day.day,Rect2(261,26,152,56),T.px(20),T.SOFT)
	add_child(list)
	list.position=Vector2(42,128)
	list.size=Vector2(left-82,size.y-230)
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus=true
	var column := VBoxContainer.new()
	list.add_child(column)
	column.size_flags_horizontal=SIZE_EXPAND_FILL
	for i in records.size():
		if p.s.flow.modern and (i==0 or records[i].group!=records[i-1].group):
			var heading:=T.label(column,records[i].group,Rect2(),T.px(T.CAPTION),T.SOFT)
			heading.custom_minimum_size.y=T.px(36)
		var b:=T.button(column,records[i].title,Rect2(),_choose.bind(i),false,T.px(22))
		b.set_meta("custom_focus",true)
		for state in ["normal","hover","focus","pressed"]:
			var style:=StyleBoxEmpty.new()
			style.content_margin_left=28
			b.add_theme_stylebox_override(state,style)
		b.focus_entered.connect(host._focus_tick)
		b.mouse_entered.connect(host._hover.bind(b))
		b.custom_minimum_size.y=74 if p.large_type else 60
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.draw.connect(_draw_mark.bind(b,i))
		rows.append(b)
		p._choices.append(b)
	add_child(sheet)
	sheet.mouse_filter=MOUSE_FILTER_IGNORE
	sheet.position=Vector2(left-detail_width*40./1100.,92)
	sheet.size=Vector2(detail_width*1180./1100.,571)
	var paper:=ShaderMaterial.new()
	paper.shader=Shader.new()
	paper.shader.code=Chart.PAPER
	sheet.material=paper
	add_child(entry_art)
	entry_art.position=Vector2(left,123)
	entry_art.draw.connect(_illustrate)
	add_child(text)
	text.position=Vector2(left,141)
	text.size=Vector2(detail_width,size.y-264)
	text.add_theme_font_override("normal_font",T.story())
	text.add_theme_font_size_override("normal_font_size",T.px(24))
	text.add_theme_color_override("default_color",T.PAPER)
	text.add_theme_constant_override("line_separation",9)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.focus_mode=FOCUS_NONE
	text.get_v_scroll_bar().value_changed.connect(_remember)
	if game and not game.halls.visible and (not p.s.away() or p.s.harbor.area not in ["street","pier"]):
		floors=T.button(self,"楼层图",Rect2(41,size.y-90,200,62),_open_chart,false,T.px(22))
		p._choices.append(floors)
	locate=T.button(self,"",Rect2(size.x-458,size.y-90,420,62),_map,false,T.px(22))
	_show_record()
	rows[selected].grab_focus()

func _draw_mark(b: Button,i: int) -> void:
	if b.has_focus(): T.pointer(b,Vector2(10,b.size.y*.5),T.FOCUS,4.)
	elif i==selected: b.draw_line(Vector2(10,14),Vector2(10,b.size.y-14),T.PAPER,3)

func _choose(i: int) -> void:
	selected=i
	on_map=false
	_show_record()
	if host.sound: host.sound.cue("click")

func _remember(value: float) -> void:
	if active_title!="": scroll_positions[active_title]=value

func _scroll_to_record(id: String, offset: float) -> void:
	if active_title==id: text.get_v_scroll_bar().value=offset

func _show_record() -> void:
	var row: Dictionary = records[selected]
	host.set_meta("journal_selection",{"session":host.s.get_instance_id(),"title":row.key,
		"latest":records[0].key,"positions":scroll_positions})
	for i in rows.size():
		rows[i].add_theme_color_override("font_color",T.PAPER if i==selected else T.SOFT)
		rows[i].queue_redraw()
	entry_art.queue_redraw()
	text.visible=not on_map
	sheet.visible=on_map
	if row.key!=active_title:
		active_title=""
		text.text=row.body
		text.get_v_scroll_bar().value=0
		active_title=row.key
		_scroll_to_record.call_deferred(active_title,scroll_positions.get(active_title,0.))
	locate.visible=Routes.PINS.has(row.place)
	host._choices.erase(locate)
	if locate.visible:
		locate.text="回到记录" if on_map else "定位　"+row.where
		host._choices.append(locate)

func _map() -> void:
	on_map=not on_map
	_show_record()
	if host.sound: host.sound.cue("click")

func _illustrate() -> void:
	var row: Dictionary=records[selected]
	var c:=entry_art
	if on_map:
		var focus: Vector2=Routes.PINS[row.place]
		var offset:=Vector2(detail_width*.5-308,-53)
		c.draw_set_transform(offset)
		Routes._shore(c,false,false)
		for id: String in Routes.PINS:
			var at:Vector2=Routes.PINS[id]
			c.draw_set_transform(offset+at)
			Routes._sketch(c,id,Routes.INK if id==row.place else Routes.FAINT)
		c.draw_set_transform(offset)
		Routes._ring(c,row.place)
		c.draw_string(T.FONT,focus+Vector2(-92,32),row.where,HORIZONTAL_ALIGNMENT_CENTER,184,T.px(20),Routes.INK)
		c.draw_set_transform(Vector2.ZERO)
		return
	if row.art!="" and text.get_content_height()<240:
		var support:=Rect2(detail_width-347,236,296,205)
		T.shade(c,support.grow(32),Vector2(.6,.6),.46)
		Icons.draw_item(c,row.art,support,Color("b4ad9fc3"))

func _open_chart() -> void:
	if is_instance_valid(host._wash): host._wash.hide()
	chart=Chart.new()
	host.add_child(chart)
	chart.setup(game)
	chart.chosen.connect(_close_chart)
	host.card.hide()
	chart.open()

func _close_chart(_id: String) -> void:
	chart.hide()
	chart.queue_free()
	chart=null
	if is_instance_valid(host._wash): host._wash.show()
	host.card.show()
	floors.grab_focus()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or not host.visible: return
	if chart:
		get_viewport().set_input_as_handled()
		if not event.echo: chart.key(event.keycode)
	elif on_map and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not event.echo: _map()
	elif text.visible and event.keycode in [KEY_PAGEDOWN,KEY_PAGEUP]:
		get_viewport().set_input_as_handled()
		var direction:=1 if event.keycode==KEY_PAGEDOWN else -1
		text.get_v_scroll_bar().value+=direction*text.size.y*.75
