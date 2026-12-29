extends Control
## 夜探原件。放映位置与摸到的纸面只在眼前有效，收起不保留未完成的一半。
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
var _return:Button
var _pause:Button
var _take:Button
var _projectors:Array[Button]=[]
var _near:Button
var _language:Button
var _translated:=false
var _sides:Array[CanvasItem]=[]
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
	_return=_button(panel.KeyMap.hint(KEY_E,"收起",panel.show_keys),Rect2(1273,788,223,71),"back",panel.command.emit.bind("back"))
	panel.shortcuts[panel.KeyMap.key(KEY_E)]="back"
	get_window().focus_exited.connect(suspend.bind(true))
	get_window().focus_entered.connect(suspend.bind(false))
	_sync()
	# 上件东西的“收起”不能盖过本件的第一个实物操作。
	_p._choices[0].grab_focus()
	set_process(false)

func _page()->void:
	_paper=Leaf.new()
	add_child(_paper)
	if subject==TAG:
		_paper.setup(Vector2(804,425),Vector2(352,528),_render_leaf,_quiet,.074)
	else:
		_paper.setup(Vector2(782,389),Vector2(764,582),_render_leaf,_quiet,-.047)
	_paper.settled.connect(_face)
	_paper.magnified.connect(func(near:bool): _near.text="放远些" if near else "凑近看")
	_button("翻到背面",Rect2(126,788,262,71),"turn",_paper.flip)
	_near=_button("凑近看",Rect2(520,788,225,71),"zoom",_paper.zoom)
	_language=_button("看中文",Rect2(900,788,225,71),"translate",_translate)
	_face(false)

func _render_leaf(surface:CanvasItem,back:bool)->void:
	if not _sides.has(surface): _sides.append(surface)
	if subject==TAG: Art.tag(surface,back,_translated)
	else: Art.manifest(surface,back,_translated)

func _translate()->void:
	if _freeze or not _paper or _paper._moving(): return
	_translated=not _translated
	_language.text="看原文" if _translated else "看中文"
	# 只重画当前原件。翻稳后才记读到背面，不让对照译文代替翻面。
	for surface in _sides:
		surface.queue_redraw()
		surface.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	_paper._pose(_paper.angle)

func _face(back:bool)->void:
	_p._choices[0].text="翻回正面" if back else "翻到背面"
	if subject==TAG:
		accessibility_name="移交号 0711。旧港口七号仓，老泵房留底。" if back else "两只军衣袖口的箭头朝向相反。海通义体回收，第 0711 号，东岸左臂，西岸右臂。"
	else:
		accessibility_name="验收要求，受试者可独立描述一处值得保卫的故乡。试播机随货发往旧港口引船桩七号仓。" if back else "海通义体 0711。术后记忆修复，回家。东西两岸国土保卫军均为货号十一，四十七秒，九月十四日验收。"
	if not _caption: return
	_cue("leaf")
	if back: _note()

func _controls()->void:
	for j in 2:
		var label:String=(["放原卷","倒回去"] if _original else ["放东岸版","放西岸版"])[j]
		var key:String=(["original","rewind"] if _original else ["east","west"])[j]
		var button:=_button(label,Rect2(1222,325+104*j,291,76),key,_switch.bind(j))
		_projectors.append(button)
		# 按机器电键或按旁边的动作文字，都只操作对应的一个开关。
		_contact(Vector2(1078,364+104*j),button)
	_pause=_button("暂停",Rect2(1230,537,275,73),"pause_reel",_hold)
	_contact(Vector2(696,610),_pause)

func _contact(at:Vector2,b:Button)->void:
	var pad:=Button.new()
	add_child(pad)
	pad.position=at-Vector2(44,43)
	pad.size=Vector2(88,86)
	pad.flat=true
	pad.focus_mode=FOCUS_NONE
	pad.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	pad.accessibility_name=b.text
	for state in ["normal","hover","pressed","focus"]: pad.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	pad.pressed.connect(func():
		if b.is_visible_in_tree() and not b.disabled:
			b.grab_focus()
			b.pressed.emit())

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
	if lost and _paper: _paper.cancel()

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
	if _pause:
		_pause.text="暂停" if running else "接着放"
		_pause.visible=side>=0 and seconds<_duration()
		if _original: _projectors[1].disabled=side<0
	if _done and _original and not _take:
		var w=_p.s.water_book
		var verb:String=w.reel_action(_p.s)
		if verb!="" and _message not in [w.TAKEN,w.RETURNED]:
			var intent:="field_choice/"+subject
			_take=_button(verb,Rect2(1210,658,312,78),intent,_p.command.emit.bind(intent))
	if _take: _take.visible=side<0 or seconds>=_duration()
	queue_redraw()

func _input(ev:InputEvent)->void:
	if _freeze or not is_visible_in_tree(): return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		get_viewport().set_input_as_handled()
		_return.pressed.emit()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_T and _language:
		get_viewport().set_input_as_handled()
		_translate()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_SPACE and _pause and _pause.visible:
		get_viewport().set_input_as_handled()
		_hold()

func _draw()->void:
	draw_rect(Rect2(0,0,1600,900),Color("040609ce" if T.deep else "06090ac8"))
	T.shade(self,Rect2(-185,-178,1972,1456),Vector2(.49,.51),.92)
	if subject==TAG:
		draw_texture_rect(Art.CLOTH,Rect2(229,12,1140,760),false)
	elif subject==BILL:
		draw_set_transform(Vector2(805,395),.054)
		draw_texture_rect(Art.PAPER,Rect2(-383,-284,766,568),false,Color("948c77"))
		draw_set_transform(Vector2.ZERO)
	if not _ready_here:
		if _machine: draw_texture_rect(Art.MACHINE,Art.CASE,false,Color("918b7b"))
		else: Art.paper_strip(self,Vector2(808,367),-.11,512,["HAITONG  /  RETURNS","MATCH SERIAL NO."],1)
		return
	if not _machine: return
	Art.machine(self,_original,side,seconds,_done,not running,_missing,_quiet)
	if _original and side<0:
		if not _missing and not _done:
			draw_set_transform(Vector2(1362,140),-.06,Vector2.ONE*1.35)
			Icons.archive_reel(self)
			draw_set_transform(Vector2.ZERO)
		if _missing and _p.s.water_book.filing=="cover":
			Art.paper_strip(self,Vector2(1355,411),-.05,289,["ORIGINAL SEALED"],0)
