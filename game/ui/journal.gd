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
	p._card("港区日志",1312 if p.large_type else 1080,760 if p.large_type else 742)
	var book := new()
	p.card.add_child(book)
	book._bind(p)

func _collect(s) -> void:
	var h = s.harbor
	if h.registered:
		_add("安置点","老梁和车队六名工人都登记了。","depot","ledger")
	elif h.driver_found:
		_add("食堂的口信","老梁还在南堤。食堂在等他的口信。","depot","ledger")
	if h.ledger_read:
		_add("星期四的代班","值班簿上，周四代班的是梁。改班车去了南堤。","depot","ledger","南堤")
	if h.manifest_read:
		_add("六只饭盒","出发簿只记了一人。回条指向楼上安置点。","depot","clue")
	if h.referral:
		var news:="转诊簿上夹着家属电话。末班船从一楼栈桥走。"
		if h.informed: news="家属已经接到电话。"
		if h.boarded: news="家人替病人提起行李。" if h.informed else "林岚一路将病人送到船上。"
		_add("末班船",news,"ferry","ledger")
	if s.lid_read():
		var kept: bool = s.inv.owned().any(func(i): return i.kind=="clue")
		var status:String=s.copy["story.kept" if kept else "story.gone"]
		if h.driver_found: status="饭盒还在手里。" if kept else "原件已经不在手里。"
		var note: String = s.copy["story.seen"]+"\n\n"+status
		if s.market.holders.has("clue"): note+="\n原件在%s手里。" % s.market.holders.clue
		_add("饭盒里的纸条",note,"ferry","clue")
	if s.market.flags.get("reunion",false):
		_add("靠窗那一桌","小满再也不用把那份饭收到打烊了。","ferry","meal")
	if s.tao: _add("第二份饭",s.copy["story.tao"],"","meal")
	if s.broadcast: _add("港务台",s.copy["story.radio"],"apartment","receiver")
	if s.market.flags.get("morning_book",false):
		_add("照常营业","封航前夜，陶叔问明早开不开门。我在门上贴了「照常营业」。")
	for kind in s.market.holders:
		if kind=="clue" and s.lid_read(): continue
		_add(s.inv.info(kind).name,"原件在%s手里。" % s.market.holders[kind],"",kind)
	if records.is_empty(): _add("开门前",s.copy["shop.dawn"])
	if s.day.log.is_empty(): return
	var lines: PackedStringArray = []
	var date := ""
	for index in range(s.day.log.size()-1,-1,-1):
		var line:String=preload("res://core/stock_text.gd").source(s.day.log[index])
		var split := line.find(" · ")
		if split!=-1 and line.begins_with("第") and line.left(split).ends_with("日"):
			if line.left(split)!=date:
				date = line.left(split)
				lines.append(("\n" if not lines.is_empty() else "")+date)
			line = line.substr(split+3)
		lines.append(line)
	_add("流水","\n".join(lines))

func _add(name_id: String, body: String, place := "", art := "", where := "") -> void:
	if where.is_empty() and Routes.PINS.has(place): where=Routes.Harbor.ROUTES[place].name
	records.append({"title":name_id,"body":body,"place":place,"art":art,"where":where})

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
	if mark.get("session")==p.s.get_instance_id() and mark.get("latest")==records[0].title:
		scroll_positions=mark.get("positions",{})
		for i in records.size():
			if mark.title==records[i].title: selected=i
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
	host.set_meta("journal_selection",{"session":host.s.get_instance_id(),"title":row.title,
		"latest":records[0].title,"positions":scroll_positions})
	for i in rows.size():
		rows[i].add_theme_color_override("font_color",T.PAPER if i==selected else T.SOFT)
		rows[i].queue_redraw()
	entry_art.queue_redraw()
	text.visible=not on_map
	sheet.visible=on_map
	if row.title!=active_title:
		active_title=""
		text.text=row.body
		text.get_v_scroll_bar().value=0
		active_title=row.title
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
