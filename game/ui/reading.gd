extends Control
## A single paper-white text flow. Only the last turn owns interactive rows.
const T = preload("res://ui/theme.gd")
static var _units: RegEx

var _clip := Control.new()
var _paper := Control.new()
var _buttons: Array[Button] = []
var _jump: Button
var _start := 0.0
var _answers_y := 0.0
var _current_y := 0.0
var _limit := 0.0
var _at := 0.0
var _dragging := false
var _has_history := false
var _large := false
var focus := 0
var reviewing := false
var reading := false
var service: Button

# Preserve amounts, ellipses and punctuation when paginating short dialogue.
static func rows(body: String, width: int, px: int, face: Font = null) -> Array[String]:
	if not face: face = T.story()
	if not _units:
		_units = RegEx.new()
		_units.compile("[0-9]+(?:[.：:][0-9]+)?[ 　]*[G份天克小时瓶分]?|……|.")
	var result: Array[String] = []
	for beat in body.split("\n",false):
		var line := ""
		for hit in _units.search_all(beat):
			var token: String = hit.get_string()
			if not line.is_empty() and face.get_string_size(line+token,0,-1,px).x>width:
				var cut := line.length()
				if cut>1 and (token in "，。？！、」”）" or line.right(1) in "「“（"): cut-=1
				result.append(line.left(cut))
				line=line.substr(cut)
			line+=token
		if line!="": result.append(line)
	return result

static func typeset(label: Label, px: int, height: int) -> void:
	label.add_theme_font_override("font",T.story())
	label.add_theme_constant_override("line_spacing",height-ceili(T.story().get_height(px)))

# Keep the speaker and a complete request in the low reply strip. The full
# text has already been paginated, so longer reminders can start at a clause.
static func _cue(speaker:String,body:String,width:int,px:int) -> Array[String]:
	var prefix:=speaker+"　" if speaker!="" else ""
	var cue:=rows(prefix+body,width,px)
	if cue.size()<=2: return cue
	for i in body.length()-1:
		if body[i] not in "。！？；，": continue
		var tail:=body.substr(i+1).strip_edges()
		if tail.is_empty() or tail[0] in "」”": continue
		var part:=rows(prefix+tail,width,px)
		if part.size()<=2: return part
	return [cue[0],cue[1].left(-1)+"…"]

func _block(body: String, x: int, y: int, width: int, px: int, line: int, tint: Color) -> int:
	var lines := rows(body,width,px)
	var h := line*lines.size()
	var text := T.label(_paper,"\n".join(lines),Rect2(x,y,width,h),px,tint)
	typeset(text,px,line)
	return h

func layout(p, last: String, lines: Array, actions: Array, past: Array, column: bool, preferred: int) -> void:
	_large=p.large_type
	_has_history=not past.is_empty()
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_clip)
	_clip.mouse_filter=MOUSE_FILTER_IGNORE
	_clip.clip_contents=true
	_clip.add_child(_paper)
	_paper.mouse_filter=MOUSE_FILTER_IGNORE
	var width := (654 if _large else 476) if column else (1032 if _large else 758)
	var px := (36 if _large else 24) if column else (38 if _large else 25)
	var line := 54 if _large else 36
	var small := 33 if _large else 22
	var gap := 18 if _large else 12
	var h := (74 if _large else 52) if column else (72 if _large else 50)
	var speaker:String=p.s.trade.current().get("name","") if p.speaker else ""
	if not column:
		# Leave the visitor and register in view. Short replies use only
		# the width of the cue or the longest action.
		var extent:=T.story().get_string_size((speaker+"　" if speaker!="" else "")+last,0,-1,small).x+44.
		for reply in lines:
			extent=maxf(extent,T.story().get_string_size(reply,0,-1,px).x+120.)
		width=clampi(ceili(extent),518 if _large else 382,666 if _large else 580)
	var y := 0
	var lead_height:=0
	if column:
		p._slip = Rect2(800,52,744,796) if _large else Rect2(992,74,552,756)
		position=Vector2(842,88) if _large else Vector2(1028,106)
		size=Vector2(width,724 if _large else 692)
		var name_shown := false
		for beat in past:
			var indent := 0
			var body: String=beat.body
			match beat.voice:
				"reply": indent=27 if _large else 18
				"thought": indent=36 if _large else 24
				"guest":
					if p.speaker and not name_shown:
						y+=_block(p.s.trade.current().name,0,y,width,30 if _large else 20,45 if _large else 30,T.SOFT)
						name_shown=true
			if beat.voice in ["guest","reply"]: body="「"+body+"」"
			y+=_block(body,indent,y,width-indent,small,51 if _large else 34,T.SOFT)+gap
		_current_y=y
		var inset:=gap+6 if last==p._said else 0
		y+=_block("「"+last+"」",inset,y,width-inset,px,line,T.PAPER)+gap+6
	else:
		var cue:=_cue(speaker,last,width-32,small)
		# Leave the countertop and register above the slip even with four
		# responses and a two-line cue. Long choices scroll within it.
		if _large: h=56 if cue.size()>1 else 66
		var leading:=45 if _large else 34
		var cue_height:=leading*cue.size()
		lead_height=cue_height+(4 if _large else 14)
		var label:=T.label(self,"\n".join(cue),Rect2(16,-lead_height,width-32,cue_height),small,T.SOFT)
		typeset(label,small,leading)
	_answers_y=y
	var offset := 27 if _large else 22
	var gutter := (54 if _large else 36) if p.show_keys else 0
	if not column: offset=48 if _large else 38
	for i in lines.size():
		var left := offset+gutter
		var fragments := rows(lines[i],width-left-8,px)
		var height := h+line*(fragments.size()-1)
		var b := T.button(_paper,"",Rect2(0,y,width,height),p.command.emit.bind(actions[i]),false,px)
		b.set_meta("custom_focus",true)
		# Pointer and keyboard share one cursor. A stationary mouse must
		# never highlight a second row after a keyboard move or reflow.
		b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		b.accessibility_name=lines[i]
		_buttons.append(b)
		p._choices.append(b)
		b.focus_entered.connect(_follow.bind(i))
		b.focus_entered.connect(p._focus_tick)
		b.gui_input.connect(_hover.bind(b))
		var text_top := (h-line)>>1
		var title := T.label(b,"\n".join(fragments),Rect2(left,text_top,width-left,line*fragments.size()),px)
		typeset(title,px,line)
		if p.show_keys and i<4:
			T.label(b,str(i+1),Rect2(offset,text_top,gutter,line),30 if _large else 20,T.SOFT)
		b.draw.connect(func():
			var active:=b.has_focus() and not reviewing and not reading
			title.add_theme_color_override("font_color",T.FOCUS if active else Color("ccc9bf"))
			if active: T.pointer(b,Vector2((6 if column else 16),h*.5),T.FOCUS,4.8 if _large else 4.0))
		y+=height
	if column:
		# Move back through the history first, then the question. If the question
		# itself overflows, start at the first unread line and page down from it.
		var ideal := minf(460 if _large else 484, size.y-(y-_answers_y))
		ideal=maxf(ideal,minf(size.y*.46,_answers_y-_current_y))
		var lead := maxf(0,ideal-_answers_y)
		if lead>0:
			for node in _paper.get_children(): node.position.y+=lead
			y+=int(lead)
			_current_y+=lead
			_answers_y+=lead
		_start=minf(_current_y,maxf(0,_answers_y-ideal))
	else:
		var total:=mini(y,h*4)
		var full:=total+lead_height+(34 if _large else 30)
		var edge:=32 if _large else 26
		# 反打时沿用前一句的中线，把左右两处台面留给铃和收银机。
		var left:=800-roundi(width*.5)-edge if p.s.flow.modern and p.s.trade.serving else 1544-width-2*edge
		p._slip=Rect2(left,852-full,width+2*edge,full)
		position=p._slip.position+Vector2(edge,14+lead_height)
		size=Vector2(width,total)
	_clip.size=size
	_paper.size=Vector2(width,y)
	_limit=maxf(0,y-size.y)
	_start=minf(_limit,_start)
	_jump=T.button(self,"回到当前",Rect2(0,size.y-h,width,h),resume,false,small)
	_jump.hide()
	focus=clampi(preferred,0,_buttons.size()-1)
	_move(_start)
	if not reading: _buttons[focus].grab_focus()

func _hover(ev: InputEvent, b: Button) -> void:
	if ev is InputEventMouseMotion and not ev.relative.is_zero_approx() and not reviewing and not reading and not _dragging:
		b.grab_focus()

func _follow(index: int) -> void:
	if reviewing or reading: return
	focus=index
	var r:=_buttons[index].get_rect()
	if r.position.y<_at or r.size.y>size.y:
		_move(r.position.y)
	elif r.end.y>_at+size.y:
		_move(r.end.y-size.y)

func bookmark() -> Dictionary:
	for i in _paper.get_child_count():
		var child: Control=_paper.get_child(i)
		if child.position.y+child.size.y>_at:
			return {"index":i,"fraction":(_at-child.position.y)/child.size.y,"past":reviewing,"focus":focus}
	return {}

func restore(mark: Dictionary) -> void:
	if mark.is_empty() or mark.index>=_paper.get_child_count(): return
	var child: Control=_paper.get_child(mark.index)
	reviewing=mark.past
	focus=clampi(mark.focus,0,_buttons.size()-1)
	_move(child.position.y+child.size.y*mark.fraction)
	if not reading and not reviewing:
		_buttons[focus].grab_focus()
		_follow(focus)

func _move(where: float) -> void:
	_at=clampf(roundf(where),0,_limit)
	_paper.position.y=-_at
	reading=not reviewing and _answers_y+minf(_buttons[0].size.y,size.y*.4)>_at+size.y and _at<_limit
	_clip.size.y=size.y-(_jump.size.y+8.0 if reviewing else 0.0)
	_jump.visible=reviewing
	if service: service.visible=not reading and not reviewing
	for b in _buttons:
		# Old text remains available to the reader. Do not leave actionable-
		# looking numbers or clipped responses behind the return control.
		b.visible=not reviewing and not reading
		b.focus_mode=FOCUS_NONE if reviewing or reading else FOCUS_ALL
		b.mouse_filter=MOUSE_FILTER_IGNORE if reviewing or reading else MOUSE_FILTER_STOP
	queue_redraw()

func _scroll(delta: float) -> void:
	if delta<0 and _has_history and _at+delta<_start: reviewing=true
	_move(_at+delta)

func resume() -> void:
	reviewing=false
	_move(_start)
	if not reading: _buttons[focus].grab_focus()

func _advance() -> void:
	_move(minf(_at+size.y*.8,_answers_y-size.y*.34))
	if not reading: _buttons[0].grab_focus()

func handle(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if ev.pressed:
				_scroll((105 if _large else 72)*(1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
			return true
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if not ev.pressed:
				_dragging=false
			elif reading:
				_advance()
				return true
			elif get_global_rect().has_point(ev.position) and not (reviewing and _jump.get_global_rect().has_point(ev.position)):
				_dragging=reviewing or ev.position.y-position.y+_at<_answers_y
	if ev is InputEventMouseMotion and _dragging:
		_scroll(-ev.relative.y)
		return true
	if not ev is InputEventKey or not ev.pressed: return false
	match ev.keycode:
		KEY_PAGEUP,KEY_PAGEDOWN:
			_scroll(size.y*.75*(-1 if ev.keycode==KEY_PAGEUP else 1))
			return true
		KEY_UP,KEY_DOWN:
			if reviewing:
				_scroll((105 if _large else 72)*(-1 if ev.keycode==KEY_UP else 1))
				return true
			if reading:
				_scroll((105 if _large else 72)*(-1 if ev.keycode==KEY_UP else 1))
				if not reading: _buttons[0].grab_focus()
				return true
		KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE:
			if reviewing:
				if not ev.echo: resume()
				return true
			if reading and ev.keycode!=KEY_ESCAPE:
				if not ev.echo: _advance()
				return true
	if reviewing or reading: return ev.keycode!=KEY_ESCAPE
	return false

func _draw() -> void:
	if reading: T.pointer(self,Vector2(size.x+12,size.y-10),T.SOFT,5)
	if _limit>0:
		var travel:=size.y-48.
		var y:=travel*(_at/_limit)
		draw_line(Vector2(size.x+13,y),Vector2(size.x+13,y+36),Color(T.SOFT,.65),2.0)
		if not reading and not reviewing and _at<_limit:
			var foot:=size+Vector2(12,-8)
			draw_polyline(PackedVector2Array([foot+Vector2(-6,-5),foot,foot+Vector2(6,-5)]),T.SOFT,2.,true)
