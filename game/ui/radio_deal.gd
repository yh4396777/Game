extends RefCounted
## 收下之前只动外部开关。货主报的是整机价，玩家自己写一个数。
const Deal=preload("res://shop/radio_deal.gd")
const Access=preload("res://ui/business_access.gd")
const T=preload("res://ui/theme.gd")
const Hardware=preload("res://ui/repair_hardware.gd")
const Props=preload("res://ui/counter_props.gd")
const Ledger=preload("res://ui/ledger.gd")
const Icons=preload("res://ui/icons.gd")
const LIST:="stock:0:radio"
const TEST:=LIST+":test"
const ENTRY:="desk_do/radio_test"

# 右页取货点就是机身。单件名册已经在左页摆好了整机。
static func on_shelf(p)->void:
	var single:bool=p.card.has_meta("desk_single")
	var edge:=304
	var center:=Vector2(Ledger.col(p,242 if single else 767),388 if single else 300)
	var b:Button=p._btn("",ENTRY,roundi(center.x)-edge/2,roundi(center.y)-edge/2,edge,false,edge)
	b.accessibility_name="拿起旧磅房的收音机"
	b.accessibility_description="开价 %d G。先试音，买下才放上工位。"%Deal.lot(p.s).ask
	b.set_meta("custom_focus",true)
	for state in ["pressed","hover"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(func():
		var hot:=b.has_focus() or b.is_hovered()
		if not single:
			var y:=-5 if hot and not T.reduced else 0
			Icons.stock(b,"scrap_radio",Rect2(0,y,edge,edge))
		if hot: T.pointer(b,Vector2(-16,edge*.5),T.FOCUS,5.))
	Ledger.paragraph(p,"「旧磅房的，收不到台。\n按按旋钮，坏件的钱我让。」",493,325 if single else 465,566,155,T.SPEECH)

static func back(g)->bool:
	var p=g.panel
	if p.arg!=TEST: return false
	var trial=p.card.get_meta("radio_deal",null) if p.card.has_meta("radio_deal") else null
	if trial and trial.tag.writing:
		trial.tag.back()
		return true
	if trial: trial.interrupt()
	g.show_page("desk",LIST)
	for b in p._choices:
		if b.get_meta("intent","")==ENTRY: b.grab_focus()
	return true

static func show(p)->void:
	p._area(0,0,1600,900)
	p.card.set_meta("own_surface",true)
	var trial:=Inspection.new()
	p.card.set_meta("radio_deal",trial)
	p.card.add_child(trial)
	trial.setup(p)

static func commit(g,param:String)->void:
	var p=g.panel
	if param!="radio_test" or g.paused or g.focus_lost or not g.s.flow.modern: return
	if p.page!="desk" or not Access.offered(p,ENTRY) or not Deal.available(g.s): return
	if g.world.nearby()!="handbench" or not Access.allows(g.s,"desk",TEST): return
	g.show_page("desk",TEST)

class Inspection extends Control:
	var stage:=preload("res://world/bench_stage.gd").new()
	var speaker:=preload("res://world/bench_audio.gd").new()
	var fittings:=Hardware.new()
	var tag:=preload("res://ui/price_tag.gd").new()
	var ink:=Control.new()
	var p
	var host
	var s
	var lot:Dictionary
	var d:Dictionary
	var running:=false
	var pending_press:=""
	var disc_out:=false
	var tool:=0
	var hot:=""
	var reading:=""
	var start:=Vector2.ZERO
	var before:={}
	var dragging:=false
	var bound:=false
	var committing:=false

	func setup(panel)->void:
		p=panel
		s=p.s
		host=p.get_parent().get_parent()
		size=Vector2(1600,900)
		mouse_filter=MOUSE_FILTER_STOP
		focus_mode=FOCUS_ALL
		lot=Deal.lot(s)
		d=Deal.machine(lot,"sample",lot.ask)
		d.view[3]=6.
		add_child(stage)
		stage.setup(s,d)
		fittings.lay_desk(stage)
		add_child(speaker)
		ink.size=size
		ink.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(ink)
		ink.draw.connect(_draw_ink)
		add_child(tag)
		tag.begin(s,lot.ask)
		tag.available=_can_write
		tag.paid.connect(_pay)
		tag.cancelled.connect(_refresh)
		tag.draw.connect(_tag_state)
		grab_focus()
		bound=true
		_refresh()

	func _live()->bool:
		return bound and not committing and is_visible_in_tree() and p.page=="desk" and p.arg==TEST and p.card==get_parent() and host.s==s and not host.paused and not host.focus_lost

	func _near()->bool:
		return s.level==2 and not s.away() and s.coast.landing=="" and absf(s.feet.x-host.world.player.position.x)<3. and host.world.nearby()=="handbench" and Access.allows(s,"desk",TEST)

	func _can_write()->bool:
		return _live() and pending_press==""

	func _pay(amount:int)->void:
		if not _can_write() or not _near() or tag.value!=amount: return
		committing=true
		var err:=Deal.buy(s,lot,amount,d)
		if err!="":
			committing=false
			host.toast(err)
			return
		s.changed()
		host._sync()
		if s.bench.radio_refused==s.day.day:
			host.show_page("desk","stock")
			host.toast("货主收走了机子。明天再来谈价。")
		else:
			var id:String=s.bench.rack.keys().back()
			host.show_page("desk","rack:0:"+id)
			for b in p._choices:
				if b.get_meta("intent","")=="hands/"+id: b.grab_focus()
			host.audio.cue("coin")
			host.toast("付了 %d G，收音机放上了工位。"%amount)
		host.checkpoint()

	func _tag_state()->void:
		if not bound: return
		ink.queue_redraw()
		accessibility_description=tag.accessibility_name+"。"+tag.accessibility_description if tag.writing else "空格按旋钮，M 换档，方括号调频，F 翻面，回车拿起价签。"

	func _refresh()->void:
		stage.pose()
		if pending_press=="knob": stage.model.pieces.knob.position.z-=.042
		elif running: stage.model.pieces.knob.position.z-=.021
		fittings.controls(self)
		fittings.weight.transform=stage.model.transform*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,stage.model.floor_y-.005,0))
		accessibility_name="旧磅房的收音机，品质 %d，开价 %d G。%s"%[lot.q,lot.ask,reading]
		_tag_state()

	func _draw_ink()->void:
		T.shade(ink,Rect2(752,-210,1040,655),Vector2(.64,.23),.86)
		ink.draw_string(T.story(),Vector2(1022,132),"旧磅房的收音机",HORIZONTAL_ALIGNMENT_LEFT,505,T.px(T.TITLE),T.PAPER)
		T.text(ink,"品质 %d"%lot.q,1024,193,T.px(T.LINE_ITEM),T.SOFT)
		var x:=Hardware.EXIT.get_center()
		for side in [-1,1]:
			var off:=Vector2(11,side*11)
			ink.draw_line(x-off,x+off,T.FOCUS if hot=="exit" else T.SOFT,2.6,true)
		var caption:=_caption()
		if caption!="":
			var width:=minf(675.,T.FONT.get_string_size(caption,0,-1,T.px(T.BODY)).x+72.)
			Props.caption(ink,caption,Vector2(444,803),width,T.BODY)

	func _caption()->String:
		if tag.writing:
			return "「价压得太低，我就把它带走。」" if 0<tag.value and tag.value<lot.ask and tag.value<=s.day.cash else ""
		if running and not p.captions and not reading.ends_with("MHz"): return ""
		if hot=="knob" and reading=="" and p.show_keys: return "按下试音" if stage.mode==0 else "按下收听"
		if hot=="band" and p.show_keys: return "调频" if stage.mode==0 else "试音"
		return reading

	func _rest()->void:
		running=false
		stage.lit=false
		stage.playing=false
		speaker.stop()
		reading=""

	func _power()->void:
		if running: _rest()
		else:
			var result:=Deal.Device.listen(d,stage.mode)
			stage.lit=result.lit
			stage.playing=result.active
			reading=result.text
			speaker.play_test(result.sound)
			running=true
		p.sound.cue("dial")
		_refresh()

	func _change_band()->void:
		_rest()
		stage.mode=1-stage.mode
		reading=Deal.Device.MODES.radio[stage.mode]
		p.sound.cue("dial")
		_refresh()

	func _tune(freq:int)->void:
		freq=clampi(freq,880,1080)
		if d.freq==freq: return
		d.freq=freq
		d.tests.erase("1")
		if running and stage.mode==1: Deal.Device.listen(d,1)
		reading="%.1f MHz"%(d.freq*.1)
		_refresh()

	func _zoom(step:int)->void:
		d.view[2]=clampf(d.view[2]+step*.08,.82,1.12)
		_refresh()

	func _target(pos:Vector2)->String:
		if Hardware.EXIT.has_point(pos): return "exit"
		var mesh:=stage.pick(pos)
		var key:=fittings.machine(self,mesh,pos)
		return key if key!="" else ("body" if mesh!="" else "")

	func _hover(pos:Vector2)->void:
		var icon:int=tag.handle_cursor(pos)
		hot="" if icon>=0 else _target(pos)
		mouse_default_cursor_shape=icon if icon>=0 else (CURSOR_DRAG if hot=="body" else CURSOR_POINTING_HAND if hot!="" else CURSOR_ARROW)
		ink.queue_redraw()

	func _mouse(ev:InputEventMouse)->bool:
		var pos:=get_global_transform().affine_inverse()*ev.position
		if ev is InputEventMouseMotion:
			if pending_press=="":
				_hover(pos)
				return false
			if start.distance_to(pos)>7.: dragging=true
			if dragging and pending_press=="body":
				d.view[0]=before.view[0]+(pos.x-start.x)*.008
				d.view[1]=clampf(before.view[1]+(pos.y-start.y)*.005,-.8,.8)
			elif dragging and pending_press=="knob":
				_tune(before.freq+roundi((pos.x-start.x+start.y-pos.y)*.5))
				return true
			_refresh()
			return true
		if not ev is InputEventMouseButton: return false
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if ev.pressed and pending_press=="":
				var step:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1
				if _target(pos)=="knob": _tune(d.freq+step)
				else: _zoom(step)
			return true
		if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
			if pending_press!="": interrupt()
			else: p.command.emit("back")
			return true
		if ev.button_index!=MOUSE_BUTTON_LEFT: return false
		if ev.pressed:
			_hover(pos)
			pending_press=hot
			dragging=false
			start=pos
			before={"view":d.view.duplicate(),"freq":d.freq,"tests":d.tests.duplicate(),"reading":reading}
			_refresh()
			return pending_press!=""
		if pending_press=="": return false
		var action:=pending_press
		var tapped:=not dragging and pos.distance_to(start)<8.
		pending_press=""
		_refresh()
		if tapped and _target(pos)==action:
			match action:
				"knob": _power()
				"band": _change_band()
				"exit": p.command.emit("back")
		return true

	func interrupt()->void:
		if not bound: return
		if pending_press!="":
			d.view=before.view
			d.freq=before.freq
			d.tests=before.tests
			reading=before.reading
		pending_press=""
		hot=""
		tag.interrupt()
		_refresh()

	func _input(ev:InputEvent)->void:
		if not _live() or tag.writing or tag._pressed!="": return
		var vp:=get_viewport()
		if ev is InputEventMouse:
			if _mouse(ev): vp.set_input_as_handled()
			return
		var key:=0
		if ev is InputEventKey and ev.pressed and not ev.echo: key=ev.keycode
		if ev is InputEventJoypadButton and ev.pressed:
			key={JOY_BUTTON_X:KEY_SPACE,JOY_BUTTON_Y:KEY_M,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_LEFT_SHOULDER:KEY_BRACKETLEFT,JOY_BUTTON_RIGHT_SHOULDER:KEY_BRACKETRIGHT}.get(ev.button_index,0)
		if key==0: return
		if pending_press!="":
			if key==KEY_ESCAPE: interrupt()
		elif key==KEY_ESCAPE: p.command.emit("back")
		elif key==KEY_SPACE and fittings.projection.has("knob"): _power()
		elif key==KEY_M and fittings.projection.has("band"): _change_band()
		elif key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT] and fittings.projection.has("knob"):
			_tune(d.freq+(1 if key==KEY_BRACKETRIGHT else -1))
		elif key in [KEY_MINUS,KEY_EQUAL]: _zoom(1 if key==KEY_EQUAL else -1)
		elif key==KEY_F:
			d.view[0]=0. if cos(d.view[0])<0 else PI
			d.view[1]=.12
			_refresh()
		elif key==KEY_HOME:
			d.view=[-.28,.23,1.,6.,0.]
			_refresh()
		else: return
		vp.set_input_as_handled()
