extends Control
## 活的对话总在同一个下沿。只有主动向上翻才取出旧话，回看中商店不接受回答。
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
static var _units: RegEx

# Preserve amounts, ellipses and punctuation when paginating short dialogue.
static func rows(body: String, width: int, px: int, face: Font = null) -> Array[String]:
	if not face: face = T.story()
	if not _units:
		_units = RegEx.new()
		# 把连续的句尾标点和引号留在最后一个字上。金额、引号和数字不会被上一行单独切走。
		_units.compile("[「『“‘《（]*(?:[0-9]+(?:[.：:][0-9]+)?[ 　]*[G份天克小时瓶分]?|……|.)[，。？！、：；」』”’》）]*")
	var result: Array[String] = []
	for beat in body.split("\n",false):
		var line := ""
		for hit in _units.search_all(beat):
			var token: String = hit.get_string()
			if not line.is_empty() and face.get_string_size(line+token,0,-1,px).x>width:
				result.append(line)
				line=""
			line+=token
		if line!="": result.append(line)
	return result

# 只平衡说话的停顿。票据、字段和已有的硬换行不重排，数字和引号仍以 rows 的词组为准。
static func speech(body:String,px:int,width:=0)->Array[String]:
	if width<=0: width=Band.measure()
	var cue:Array[String]=[]
	for beat in body.split("\n",false):
		var split:=rows(beat,width,px)
		if split.size()>=2:
			var face:=T.story()
			var pair:String=split[-2]+split[-1]
			var low:=maxi(1,pair.length()-split[-2].length()-4)
			var best:=INF
			var a:=""
			for unit in _units.search_all(pair):
				a+=unit.get_string()
				if a.length()<low or a.length()>=pair.length(): continue
				var first:=face.get_string_size(a,0,-1,px).x
				if first>width: break
				var b:=pair.substr(a.length())
				var last:=face.get_string_size(b,0,-1,px).x
				if last>width: continue
				var pause:=a.right(1) in "！？。，、；：……”』」"
				var cost:=absf(first-last)-(px*6. if pause else 0.)+(px*4. if b.length()<=3 else 0.)
				if cost<best:
					best=cost
					split[-2]=a
					split[-1]=b
		cue.append_array(split)
	return cue

static func typeset(label: Label, px: int, height: int) -> void:
	label.add_theme_font_override("font",T.story())
	label.add_theme_constant_override("line_spacing",height-ceili(T.story().get_height(px)))

var _clip:=Control.new()
var _paper:=Control.new()
var _buttons:Array[Button]=[]
var _jump:Button
var _archive:=Control.new()
var _leaves:Control
var _body:Label
var _byline:Label
var _chunks:Array[String]=[]
var _last:=""
var _cursor:=0
var _live:=Rect2()
var _limit:=0.
var _at:=0.
var _start:=0
var _end:=0
var _furthest:=0
var _archive_scroll:=0.
var _archive_end:=0.
var _has_history:=false
var _dragging:=false
var _drag_distance:=0.
var _host
var _name:=""
var focus:=0
var reviewing:=false
var reading:=false

func layout(p,last:String,lines:Array,actions:Array,past:Array,unheard:bool,preferred:int,speaker_name:="")->void:
	_host=p
	_name=speaker_name if speaker_name!="" else str(p.s.trade.current().get("name",""))
	mouse_filter=MOUSE_FILTER_IGNORE
	_clip.mouse_filter=MOUSE_FILTER_IGNORE
	_clip.clip_contents=true
	_paper.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_clip)
	_clip.add_child(_paper)
	var step:=Band.choice_h()
	var px:=T.px(T.REPLY)
	var y:=0
	for i in lines.size():
		var pieces:=speech(lines[i],px,mini(Band.WIDTH-Band.gutter(p.show_keys)-8,Band.measure()+72))
		var h:=step+maxi(pieces.size()-1,0)*Band.reply_line()
		# 左侧给同一支炭笔光标留出空间，随动且随可见行一起裁切。
		var b:=Band.reply(_paper,"\n".join(pieces),Rect2(24,y,Band.WIDTH,h),i,p.show_keys,p.command.emit.bind(actions[i]))
		b.set_meta("intent",actions[i])
		b.focus_entered.connect(_follow.bind(i))
		b.focus_entered.connect(p._focus_tick)
		_buttons.append(b)
		p._choices.append(b)
		y+=h
	var cue:=speech(last,T.px(T.SPEECH))
	# 四条短回答可以同时看全，过长的按整条移动。保留台面、说话人和最后一句。
	var full:=mini(4*step,Band.EDGE-Band.TOP-Band.GAP-Band.line()*mini(2,cue.size()))
	var bottom:=Band.EDGE if y<=full else 813
	var shown:=mini(y,mini(full,bottom-Band.TOP-Band.GAP-Band.line()*mini(2,cue.size())))
	for b in _buttons: shown=maxi(shown,ceili(b.size.y))
	var top:=bottom-shown
	position=Vector2(Band.LEFT,top)
	size=Vector2(Band.WIDTH,shown)
	_clip.position=Vector2(-24,0)
	_clip.size=size+Vector2(24,0)
	_paper.size=Vector2(_clip.size.x,y)
	_furthest=_first_to_include(_buttons.size()-1)
	_limit=_buttons[_furthest].position.y
	_start_at(0)
	var room:=mini(2,maxi(1,floori((top-Band.TOP-Band.GAP)/float(Band.line()))))
	var history:=past.duplicate()
	# 正在听的长句逐段读完。已听完的句子保留最后一段，其余原话仍可上翻。
	if cue.size()>room and unheard:
		var span:=2
		# 完整的阅读页无需为尚未出现的回答留空，只在最后一页留足接话位置。
		var consumed:=0
		while cue.size()-consumed>room:
			var end:=mini(consumed+span,cue.size()-room)
			_chunks.append("\n".join(cue.slice(consumed,end)))
			consumed=end
		cue=cue.slice(consumed)
	elif cue.size()>room:
		history.append({"voice":"guest","body":last})
		cue=cue.slice(-room)
	_last="\n".join(cue)
	_body=T.label(self,"",Rect2(0,0,Band.WIDTH,Band.line()),T.px(T.SPEECH),T.PAPER)
	typeset(_body,T.px(T.SPEECH),Band.line())
	if p.speaker: _byline=Band.speaker(self,_name,0.)
	_make_history(history)
	focus=clampi(preferred,0,_buttons.size()-1)
	_show_page(0)

func _make_history(past:Array)->void:
	_has_history=not past.is_empty()
	_archive.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_archive)
	_archive.hide()
	if not _has_history: return
	_leaves=Control.new()
	var w:=722 if T.large else 608
	var inner:=w-88
	var foot:=T.px(50)
	var line:=T.px(34)
	var px:=T.px(T.BODY)
	var pages:=Control.new()
	pages.clip_contents=true
	pages.mouse_filter=MOUSE_FILTER_IGNORE
	_archive.add_child(pages)
	pages.position=Vector2(44,30)
	_leaves.mouse_filter=MOUSE_FILTER_IGNORE
	pages.add_child(_leaves)
	var y:=0
	for beat in past:
		var who: String=beat.voice
		var name_id:String=_name if who=="guest" else ("老雷" if who=="reply" else "")
		var prefix:=name_id+"　" if _host.speaker and not name_id.is_empty() else ""
		var text:=rows(prefix+beat.body,inner,px)
		var h:=line*text.size()
		var entry:=T.label(_leaves,"\n".join(text),Rect2(0,y,inner,h),px,T.SOFT if who=="reply" else T.PAPER)
		typeset(entry,px,line)
		y+=h+18
	_leaves.size=Vector2(inner,y-18)
	pages.size=Vector2(inner,mini(670-foot,y-18))
	_archive_end=maxf(0.,_leaves.size.y-pages.size.y)
	_archive.size=Vector2(w,30+pages.size.y+foot+44)
	_archive.position=Vector2(1544-w,78)-position
	_jump=T.button(_archive,"回到当前",Rect2(30,_archive.size.y-foot-19,w-60,foot),resume,false,T.px(T.BODY))
	_jump.focus_mode=FOCUS_NONE
	_archive.draw.connect(_paint_history)

func _paint_history()->void:
	var sheet:=Rect2(Vector2.ZERO,_archive.size)
	T.shade(_archive,sheet.grow(53),Vector2(.5,.5),.75)
	T.carbon(_archive,sheet,.985 if T.deep else .94)
	_archive.draw_line(Vector2(41,_jump.position.y-10),Vector2(sheet.size.x-41,_jump.position.y-10),T.RULE,1.)
	if _archive_end>0:
		var y:=28.+(_archive_scroll/_archive_end)*(_jump.position.y-84.)
		_archive.draw_line(Vector2(sheet.size.x-21,y),Vector2(sheet.size.x-21,y+32),T.SOFT,2.)

func _show_page(index:int)->void:
	_cursor=clampi(index,0,_chunks.size())
	reading=_cursor<_chunks.size()
	var text:=_chunks[_cursor] if reading else _last
	var count:=1+text.count("\n")
	var y:float=Band.top(count) if reading else position.y-Band.GAP-count*Band.line()
	_body.text=text
	_body.position=Vector2(Band.LEFT,y)-position
	_body.size=Band.words_rect(y,count).size
	if _byline: _byline.position=Band.name_rect(y).position-position
	_live=Rect2(Band.LEFT-29,y,Band.WIDTH+58,Band.EDGE-y)
	_state()

func _state()->void:
	var answering:=not reading and not reviewing
	_clip.visible=answering
	_archive.visible=reviewing
	_body.visible=not reviewing
	if _byline: _byline.visible=not reviewing
	if _host.counter_tools: _host.counter_tools.queue_redraw()
	for b in _buttons:
		b.focus_mode=FOCUS_ALL if answering else FOCUS_NONE
		b.mouse_filter=MOUSE_FILTER_STOP if answering else MOUSE_FILTER_IGNORE
	if answering:
		_buttons[focus].grab_focus()
		_follow(focus)
	_host._slip=_archive.get_global_rect() if reviewing else _live
	_host.queue_redraw()
	queue_redraw()

func _follow(index:int)->void:
	if reviewing or reading: return
	focus=index
	var use:int=_host.KeyMap.key(KEY_E)
	if _host.shortcuts.has(use): _host.shortcuts[use]=_buttons[index].get_meta("intent")
	if index<_start: _start_at(index)
	elif index>=_end: _start_at(_first_to_include(index))

func _first_to_include(index:int)->int:
	var low:=index
	var bottom:=_buttons[index].get_rect().end.y
	while low>0 and bottom-_buttons[low-1].position.y<=size.y: low-=1
	return low

func _start_at(first:int)->void:
	_start=clampi(first,0,_furthest)
	_at=_buttons[_start].position.y
	_paper.position.y=-_at
	_end=_start+1
	while _end<_buttons.size() and _buttons[_end].get_rect().end.y-_at<=size.y: _end+=1
	_clip.size.y=_buttons[_end-1].get_rect().end.y-_at
	queue_redraw()

func _roll(step:int)->void:
	_start_at(_start+step)
	var next:=clampi(focus,_start,_end-1)
	if next!=focus: _buttons[next].grab_focus()

func bookmark()->Dictionary:
	if reviewing: return {"index":0,"fraction":_archive_scroll/maxf(1.,_archive_end),"past":true,"focus":focus}
	if reading: return {"index":_cursor,"fraction":-1.,"past":false,"focus":focus}
	return {"index":focus,"fraction":_at/maxf(1.,_limit),"past":false,"focus":focus}

func restore(mark:Dictionary)->void:
	if mark.is_empty(): return
	focus=clampi(mark.focus,0,_buttons.size()-1)
	_show_page(mark.index if mark.fraction<0. else _chunks.size())
	if mark.past and _has_history: _history(mark.fraction*_archive_end)
	elif not reading:
		var first:=0
		while first<_furthest and _buttons[first+1].position.y<=roundf(_limit*mark.fraction): first+=1
		_start_at(first)
		_follow(focus)

func _history(offset:float)->void:
	if not _has_history: return
	reviewing=true
	_archive_scroll=clampf(offset,0.,_archive_end)
	_leaves.position.y=-_archive_scroll
	_archive.queue_redraw()
	_state()

func resume()->void:
	reviewing=false
	_dragging=false
	_state()

func _scroll(amount:float)->void:
	if reviewing:
		_history(_archive_scroll+amount)
	elif reading:
		_show_page(_cursor+(1 if amount>0 else -1))
	elif amount<0 and _at==0. and _has_history: _history(_archive_end)
	elif amount!=0.: _roll(1 if amount>0 else -1)

func handle(ev:InputEvent)->bool:
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if ev.pressed: _scroll(T.px(72)*(1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
			return true
		if ev.button_index==MOUSE_BUTTON_LEFT:
			_drag_distance=0.
			if not ev.pressed: _dragging=false
			elif reading and _body.get_global_rect().has_point(ev.position):
				_show_page(_cursor+1)
				return true
			elif reviewing:
				if _jump.get_global_rect().has_point(ev.position): return false
				_dragging=true
			elif _body.get_global_rect().has_point(ev.position): _dragging=true
	if ev is InputEventMouseMotion and _dragging:
		if reviewing:
			_scroll(-ev.relative.y)
		else:
			_drag_distance-=ev.relative.y
			var step:=float(Band.choice_h())
			while absf(_drag_distance)>=step:
				var amount:=signf(_drag_distance)*step
				_drag_distance-=amount
				_scroll(amount)
		return true
	if not ev is InputEventKey or not ev.pressed: return false
	match ev.keycode:
		KEY_PAGEUP,KEY_PAGEDOWN:
			_scroll(size.y*.75*(-1 if ev.keycode==KEY_PAGEUP else 1))
			return true
		KEY_UP,KEY_DOWN:
			if reviewing or reading:
				_scroll(T.px(72)*(-1 if ev.keycode==KEY_UP else 1))
				return true
		KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE:
			if reviewing:
				if not ev.echo: resume()
				return true
			if reading and ev.keycode!=KEY_ESCAPE:
				if not ev.echo: _show_page(_cursor+1)
				return true
	if reviewing or reading: return ev.keycode!=KEY_ESCAPE
	return false

func _draw()->void:
	if reviewing: return
	if reading:
		T.pointer(self,Vector2(size.x+12,Band.EDGE-28-position.y),T.SOFT,5)
	elif _limit>0:
		var y:float=(_clip.size.y-36.)*(_at/_limit)
		draw_line(Vector2(size.x+13,y),Vector2(size.x+13,y+36),Color(T.SOFT,.65),2.0)
		if _at<_limit:
			var foot:=Vector2(size.x+12,_clip.size.y-8)
			draw_polyline(PackedVector2Array([foot+Vector2(-6,-5),foot,foot+Vector2(6,-5)]),T.SOFT,2.,true)
