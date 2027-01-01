extends Control
## 夜探原件。放映位置与摸到的纸面只在眼前有效，收起不保留未完成的一半。
const Ink=preload("res://ui/field_ink.gd")
const T=preload("res://ui/theme.gd")
const Art=preload("res://ui/archive_art.gd")
const Leaf=preload("res://ui/paper_leaf.gd")
const Icons=preload("res://ui/icons.gd")
const TAG:="story_bucket_tag"
const BILL:="story_pump_copy"
const SAMPLE:="story_jetty_scale"
const REEL:="story_carbon_leaf"
var _reel_audio:=preload("res://world/archive_audio.gd").new()
var _p
var subject:=""
var _paper:Leaf
var _caption:Label
var _pause:Button
var _take:Button
var _projectors:Array[Button]=[]
var _gloss:=preload("res://ui/print_gloss.gd").new()
var _ink:=Ink.new()
var _faces:Array[Ink]=[]
var _slips:=[]
var _printed:=[]
var _outside:=false
var _using_keys:=false
var _machine:=false
var _original:=false
var _done:=false
var _ready_here:=false
var _missing:=false
var _evidence:=false
var _quiet:=false
var _freeze:=false
var _message:=""
var _hint:=""
var side:=-1
var seconds:=0.
var played:=0
var running:=false

func _button(label:String,area:Rect2,verb:String,action:Callable)->Button:
	var b:=T.button(self,label,area,action,false,T.px(24))
	b.set_meta("intent",verb)
	if _p._choices.is_empty(): b.set_meta("entry",true)
	_p._choices.append(b)
	return b

func setup(panel,id:String)->void:
	_p=panel
	add_child(_reel_audio)
	subject=id
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	var s=panel.s
	var intro:Dictionary=s.harbor.trail.stories.preview(s,id)
	_ready_here=intro.ready
	_done=intro.done
	_hint=intro.hint
	_quiet=panel.quiet_motion
	_machine=id in [SAMPLE,REEL]
	_original=id==REEL
	accessibility_name=intro.label
	if _ready_here:
		if _machine:
			if _original:
				_missing=_done and s.water_book.reel_action(s)!="原带装包"
				_message=panel.get_meta("field_line","")
				if _missing and _message=="": _message=s.water_book.revisit(s,"carbon_leaf")
			if not _missing: _controls()
		else: _page()
	_caption=T.label(self,"",Rect2(109,728,1120,102),T.px(27),T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_caption.add_theme_font_override("font",T.story())
	add_child(_gloss)
	get_window().focus_exited.connect(suspend.bind(true))
	get_window().focus_entered.connect(suspend.bind(false))
	_sync()
	if not _projectors.is_empty(): _projectors[0].grab_focus()
	set_process(false)

func _page()->void:
	for reverse in [false,true]: _faces.append(Art.lettering(subject==TAG,reverse))
	_paper=Leaf.new()
	add_child(_paper)
	if subject==TAG:
		_paper.setup(Vector2(804,449),Vector2(352,528),_render_leaf,_quiet,.074)
	else:
		_paper.setup(Vector2(800,447),Vector2(764,582),_render_leaf,_quiet,-.047)
	_paper.set_process_input(false)
	_paper.settled.connect(_face)
	_paper.magnified.connect(func(_near:bool): _gloss.clear())
	_face(false)

func _render_leaf(surface:CanvasItem,back:bool)->void:
	Art.page(surface,subject==TAG,back,_faces[int(back)])

func _face(back:bool)->void:
	_gloss.clear()
	_ink=_faces[int(back)]
	if subject==TAG:
		accessibility_name="移交号 0711。旧港口七号仓，老泵房留底。" if back else "两只军衣袖口的箭头朝向相反。海通义体回收，第 0711 号，东岸左臂，西岸右臂。"
	else:
		accessibility_name="第 0711 号，术后记忆问询。说说你愿意保卫的故乡。试播机随带卷发往旧港口引船桩七号仓。" if back else "海通义体 0711。术后记忆修复，回家。东西两岸国土保卫军均为货号十一，四十七秒，九月十四日验收。"
	if not _caption: return
	_cue("leaf")
	if back: _note()

func _controls()->void:
	for j in 2:
		var label:String=(["放原卷","倒回去"] if _original else ["放东岸版","放西岸版"])[j]
		var key:String=(["original","rewind"] if _original else ["east","west"])[j]
		_projectors.append(_contact(Vector2(1078,364+104*j),key,label,_switch.bind(j)))
	_pause=_contact(Vector2(696,610),"pause_reel","暂停",_hold)

func _contact(at:Vector2,key:String,label:String,verb:Callable)->Button:
	var b:=_button("",Rect2(at-Vector2(44,43),Vector2(88,86)),key,verb)
	b.accessibility_name=label
	b.set_meta("custom_focus",true)
	for state in ["normal","hover","pressed","focus","disabled"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(_keycap.bind(b,key))
	b.focus_entered.connect(_focus_switch.bind(b))
	b.focus_exited.connect(b.queue_redraw)
	return b

func _show_key(b:Button)->void:
	_gloss.show_line(b.accessibility_name,b.get_rect().get_center())
	if b!=_pause: _gloss.beside(Art.CASE)

func _focus_switch(b:Button)->void:
	b.queue_redraw()
	if _using_keys and not b.disabled and b.visible:
		_show_key(b)

func _keycap(b:Button,key:String)->void:
	var down:=b.button_pressed or (running and ((b==_projectors[0] and side==0) or (b==_projectors[1] and side==1)))
	var y:=43.+(3. if down else 0.)
	var at:=Vector2(44.,y)
	var tint:=Color("342b21") if not b.disabled else Color("67584b77")
	if b.is_hovered() or (_using_keys and b.has_focus()):
		b.draw_circle(at,26.,Color("fff3d94c"))
	if key in ["east","west"]:
		b.draw_string(T.display(),at+Vector2(-22,9),"E" if key=="east" else "W",HORIZONTAL_ALIGNMENT_CENTER,44,25,tint)
	elif key=="pause_reel" and running:
		for off in [-6.,3.]: b.draw_rect(Rect2(at+Vector2(off,-11),Vector2(4,22)),tint)
	elif key=="rewind":
		for off in [-13.,0.]:
			var a:=at+Vector2(off,0)
			b.draw_colored_polygon(PackedVector2Array([a,a+Vector2(12,-10),a+Vector2(12,10)]),tint)
	else:
		b.draw_colored_polygon(PackedVector2Array([at+Vector2(-6,-11),at+Vector2(10,0),at+Vector2(-6,11)]),tint)

func _cue(which:String)->void:
	if _p.sound: _p.sound.cue(which)

func _duration()->float:
	return 14.75 if _original else 7.

func _switch(which:int)->void:
	if _freeze or _missing: return
	if _original and which==1:
		if side<0: return
		_reel_audio.stop(true)
		side=-1
		seconds=0.
		running=false
		_projectors[0].grab_focus()
		_sync()
		set_process(false)
		return
	if side==which and running: return
	_reel_audio.start(_original,which)
	side=which
	seconds=0.
	running=true
	_message=""
	set_process(true)
	_sync()

func _hold()->void:
	if _freeze or side<0 or seconds>=_duration(): return
	running=not running
	_reel_audio.hold(not running)
	set_process(running)
	_sync()

func suspend(lost:bool)->void:
	_freeze=lost
	_reel_audio.suspend(lost)
	if lost:
		_gloss.clear()
		_outside=false
		if _paper: _paper.cancel()

func _process(delta:float)->void:
	if not running or _freeze or not is_visible_in_tree(): return
	seconds=minf(_duration(),seconds+delta)
	_reel_audio.sync(seconds)
	if seconds>=_duration():
		played|=1<<side
		running=false
		set_process(false)
		if _original or played==3: _note()
		if not is_inside_tree(): return
		if not _original and played!=3: _projectors[1-side].grab_focus()
		elif _pause.has_focus(): _projectors[0].grab_focus()
	_sync()

func witnessed(id:String)->bool:
	return id==subject and _ready_here and _evidence and not _freeze and is_visible_in_tree()

func _note()->void:
	if _done or _freeze: return
	_evidence=true
	_p.command.emit("archive_seen/"+subject)
	_evidence=false
	_done=_p.s.harbor.trail.stories.read.has(subject.trim_prefix("story_"))
	if is_inside_tree(): _sync()

func _words()->String:
	if not _ready_here: return _hint
	if _message!="": return _message
	if not _machine or side<0: return ""
	if not _original:
		if seconds>=2.53 and seconds<6.88:
			return "回来啦？进来，妈给你留了饭。"
		if seconds>=7. and _done: return "她没叫我维克。"
		return ""
	if seconds<2.: return "那年……我都二十八了。"
	if seconds<4.55: return ""
	if seconds<6.95: return "怎么一句也听不懂。"
	if seconds<8.38: return "岚姐，麻烦让一让。"
	if seconds<10.5: return "您家小孩有这么高吗？"
	if seconds<13.1: return "我哪有孩子。上街逮一个来量量。"
	if seconds<_duration(): return "哎哟，这倒霉杯子！"
	return ""

func _sync()->void:
	_caption.text=_words()
	_inscriptions()
	if _pause:
		_pause.accessibility_name="暂停" if running else "接着放"
		_pause.visible=side>=0 and seconds<_duration()
		if _original: _projectors[1].disabled=side<0
		for b in [_pause,_projectors[0],_projectors[1]]: b.queue_redraw()
	if _done and _original and not _take:
		var w=_p.s.water_book
		var verb:String=w.reel_action(_p.s)
		if verb!="" and _message not in [w.TAKEN,w.RETURNED]:
			var intent:="field_choice/"+subject
			_take=_button(verb,Rect2(1210,658,312,78),intent,_p.command.emit.bind(intent))
	if _take: _take.visible=side<0 or seconds>=_duration()
	queue_redraw()

func _inscriptions()->void:
	if _paper: return
	var state:=[_ready_here,_machine,side,_done,_missing,running,seconds>=7.,_original]
	if _printed==state: return
	_printed=state
	_gloss.clear()
	_slips.clear()
	_ink.clear()
	if not _ready_here:
		if not _machine:
			Art.strip(_ink,_slips,Vector2(808,367),-.11,512,[["HAITONG  /  RETURNS","海通义体　退货处"],["MATCH SERIAL NO.","核对移交号"]],1)
		return
	if side<0: Art.screen_title(_ink,_original,_missing)
	if _done:
		if _original:
			Art.strip(_ink,_slips,Vector2(1358,180),.053,348,[["11   /   LAN","十一号　岚"],["9 Locust St.","槐树街九号"],["Crew   ext. 16","摄制组　分机 16"]],2)
		else:
			Art.strip(_ink,_slips,Vector2(1344,177),.035,371,[["Sound Archive","地方声音馆"],["11   /   Master","十一号　原卷"],["To dry dock","转干船坞"]],2)
			if side>=0 and not running:
				Art.strip(_ink,_slips,Vector2(698,456),-.035,464,[["Shop    573-0914","铺子电话　573-0914"]],0,true)
	if _missing and _p.s.water_book.filing=="cover":
		Art.strip(_ink,_slips,Vector2(1355,411),-.05,289,[["ORIGINAL SEALED","原卷已封存"]],0)

func _frame()->Transform2D:
	return _paper.sheet_frame() if _paper else Transform2D.IDENTITY

func handle_cursor(point:Vector2)->int:
	if _paper:
		if _paper.held: return Input.CURSOR_DRAG
		if _paper._on_sheet(point): return Input.CURSOR_MOVE
	return -1

func _place_gloss()->void:
	if not _gloss.visible: return
	if _paper:
		_gloss.beside(_frame()*Rect2(Vector2.ZERO,_paper.dimensions))
	elif _machine and Art.SCREEN.has_point(_gloss._anchor):
		_gloss.beside(Art.CASE)

func _rest(at:Vector2)->bool:
	if _paper: return not _paper._on_sheet(at)
	if _machine and Art.CASE.has_point(at): return false
	for b in _p._choices:
		if b.visible and b.get_rect().has_point(at): return false
	for slip in _slips:
		if slip[2].has_point((at-slip[0]).rotated(-slip[1])): return false
	return true

func _leave()->void:
	_outside=false
	_gloss.clear()
	if _paper and _paper._moving():
		_paper.cancel()
		return
	_p.command.emit("back")

func _mouse(ev:InputEventMouse)->bool:
	var at:Vector2=get_global_transform().affine_inverse()*ev.position
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		_leave()
		return true
	if _paper and _paper.held:
		_gloss.clear()
		_paper._input(ev)
		return true
	if ev is InputEventMouseMotion:
		if _using_keys:
			_using_keys=false
			for b in _p._choices: b.queue_redraw()
		if _paper and _paper._moving(): return false
		for b in _p._choices:
			if b!=_take and b.visible and not b.disabled and b.get_rect().has_point(at):
				_show_key(b)
				return false
		_gloss.probe(_ink,at,_frame())
		_place_gloss()
		return false
	if not ev is InputEventMouseButton: return false
	if ev.pressed: _gloss.clear()
	if ev.button_index==MOUSE_BUTTON_LEFT:
		if not ev.pressed and _outside:
			_outside=false
			if _rest(at): _leave()
			return true
		if ev.pressed:
			_outside=_rest(at) and not (_paper and _paper._moving())
			if _outside: return true
	if _paper and not _paper._moving() and _paper._on_sheet(at):
		_paper._input(ev)
		return true
	return false

func _key(code:int,reverse:bool)->bool:
	if code==KEY_ESCAPE or code==_p.KeyMap.key(KEY_E):
		_leave()
		return true
	if _paper and _paper._moving(): return true
	if code in [KEY_T,KEY_TAB]:
		_gloss.cycle(_ink,-1 if reverse else 1,_frame())
		_place_gloss()
		return true
	if not _paper:
		if code==KEY_SPACE and _pause and _pause.visible:
			_hold()
			return true
		if code in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: _using_keys=true
		return false
	_gloss.clear()
	match code:
		KEY_R,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER,KEY_KP_ENTER: _paper.flip()
		KEY_Z: _paper.zoom()
		KEY_UP,KEY_W,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:
			if not _paper.near: _paper.zoom()
		KEY_HOME,KEY_DOWN,KEY_S,KEY_MINUS,KEY_KP_SUBTRACT:
			if _paper.near: _paper.zoom()
		_: return false
	return true

func _input(ev:InputEvent)->void:
	if _freeze or not is_visible_in_tree() or not can_process(): return
	var viewport:=get_viewport()
	var used:=false
	if ev is InputEventMouse: used=_mouse(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo: used=_key(ev.keycode,ev.shift_pressed)
	elif ev is InputEventJoypadButton and ev.pressed:
		var key:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_SPACE,JOY_BUTTON_Y:KEY_TAB,
			JOY_BUTTON_LEFT_SHOULDER:KEY_MINUS,JOY_BUTTON_RIGHT_SHOULDER:KEY_PLUS}.get(ev.button_index,0)
		if key: used=_key(key,false)
	if used: viewport.set_input_as_handled()

func _draw()->void:
	draw_rect(Rect2(0,0,1600,900),Color("040609ce" if T.deep else "06090ac8"))
	T.shade(self,Rect2(-185,-178,1972,1456),Vector2(.49,.51),.92)
	if subject==TAG:
		draw_texture_rect(Art.CLOTH,Rect2(229,62,1140,760),false)
	elif subject==BILL:
		draw_set_transform(Vector2(811,452),.054)
		draw_texture_rect(Art.PAPER,Rect2(-383,-284,766,568),false,Color("948c77"))
		draw_set_transform(Vector2.ZERO)
	if not _ready_here:
		if _machine: draw_texture_rect(Art.MACHINE,Art.CASE,false,Color("918b7b"))
		else: Art.paint_print(self,_ink,_slips)
		return
	if not _machine: return
	Art.machine(self,_original,side,seconds,_done,not running,_missing,_quiet)
	if _original and side<0:
		if not _missing and not _done:
			draw_set_transform(Vector2(1362,140),-.06,Vector2.ONE*1.35)
			Icons.archive_reel(self)
			draw_set_transform(Vector2.ZERO)
	Art.paint_print(self,_ink,_slips)
