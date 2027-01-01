extends Control
## 推车上问一件，钱盘上交一件。试听和报价只留在眼前这一回。
const Cart=preload("res://world/old_barrow.gd")
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Device=preload("res://shop/device.gd")
const Icons=preload("res://ui/icons.gd")
const Props=preload("res://ui/counter_props.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Reading=preload("res://ui/reading.gd")
const Cash=preload("res://ui/quay_counter.gd")
const Music=preload("res://world/keepsake_audio.gd")
const Model=preload("res://world/bench_models.gd")
const Audio=preload("res://world/bench_audio.gd")
const MACHINE:=Rect2(496,183,630,447)
const CASH:=Rect2(1189,341,274,237)
const JUG:=Rect2(564,300,348,380)
const EXIT:=Rect2(1464,42,83,76)
const BUTTONS:={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}
var p
var game
var s
var n
var station:=""
var targets:={}
var slots:={}
var selected:={}
var hot:=""
var focused:=""
var keys:=false
var held:=""
var held_key:=0
var down:=Vector2.ZERO
var position_now:=Vector2.ZERO
var warning:=""
var notice:=""
var business_day:=0
var catch_day:=0
var view:SubViewport
var model:Model
var song:=Audio.new()
var tick:=AudioStreamPlayer.new()
var playing:=false
var witnessed:=false
var trial

func setup(panel)->void:
	p=panel
	game=p.get_parent().get_parent()
	s=p.s
	n=s.neighbours
	station=p.arg
	business_day=s.day.day
	catch_day=n.catch_day
	p._area(0,0,1600,900)
	p.card.set_meta("own_surface",true)
	p.card.set_meta("old_stall",self)
	p.card.add_child(self)
	size=p.card.size
	mouse_filter=MOUSE_FILTER_STOP
	add_child(song)
	add_child(tick)
	tick.stream=preload("res://art/foley/cue.wav")
	tick.bus=&"HarborEvents"
	get_window().focus_exited.connect(interrupt)
	get_window().mouse_exited.connect(_release)
	_refresh()

func _live()->bool:
	return is_inside_tree() and is_visible_in_tree() and not is_queued_for_deletion() and p.card==get_parent() and p.page=="neighbours" and p.arg==station and p.s==s and game.s==s and s.neighbours==n

func _present()->bool:
	if not _live() or game.paused or game.focus_lost or game.world.stair or game.world.nearby()!=station or s.day.day!=business_day: return false
	return n.at_cart(s) if station=="old_barrow" else n.at_jug(s) and n.catch_day==catch_day

func _target(id:String,rect:Rect2,caption:String)->void:
	var b:=Button.new()
	b.position=rect.position
	b.size=rect.size
	b.mouse_filter=MOUSE_FILTER_IGNORE
	b.focus_mode=FOCUS_ALL
	b.flat=true
	b.accessibility_name=caption
	b.set_meta("custom_focus",true)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(b)
	targets[id]=b
	b.focus_entered.connect(func(): focused=id; queue_redraw())
	b.pressed.connect(_activate.bind(id))

func _refresh(prefer:="")->void:
	_release()
	for b in targets.values():
		remove_child(b)
		b.queue_free()
	targets.clear()
	slots.clear()
	if station=="eaves_jug":
		_target("jug",JUG,"提起壶把，收一壶原水")
	elif selected:
		var sell:bool=selected.amount>0
		_target("item",MACHINE,"给"+_speaker()+"放一面" if sell and not selected.why and not playing and not witnessed else "放回"+_name(selected.kind))
		if not selected.why and (not sell or witnessed):
			_target("cash",CASH,("收钱，整机和零件一起交出。" if sell else "付钱。")+T.money(abs(selected.amount))+"。"+_risk())
	else:
		var stock:Array=n.STOCK.keys()
		stock.insert(0,"turntable")
		for i in stock.size():
			var k:String=stock[i]
			var deal:Dictionary=n.ask(s,k)
			if not deal: continue
			var r:=Rect2(478+209*(i%5),157+177*(i/5),198,162)
			slots[k]=r
			_target(k,r,_shelf_text(deal))
	_target("leave",EXIT,"离开" if not selected else "放回去")
	focused=prefer if targets.has(prefer) else targets.keys()[0]
	targets[focused].grab_focus()
	accessibility_description=_say()
	queue_redraw()

func _name(k:String)->String:
	return "银桥戏院的海燕" if k=="turntable" else s.inv.info(k).name

func _shelf_text(deal:Dictionary)->String:
	if deal.amount>0: return "背包里的海燕，拿给客人听听。"
	return _name(deal.kind)+"　"+T.money(abs(deal.amount))

func _risk()->String:
	if not selected or selected.amount<=0 or not witnessed: return ""
	var note:String=selected.warning.trim_suffix("随整机交出机内零件。")
	if selected.guest=="engineer" and not s.foley.archive_click: note+="交出去就录不了换幕声了。"
	return note

func _speaker()->String:
	if station=="eaves_jug": return ""
	match selected.get("guest",""):
		"engineer": return "杜师傅"
		"steward": return "严先生"
	return "老纪"

func _say()->String:
	if warning: return warning
	if station=="eaves_jug": return "檐下接的雨水，还没验过。"
	if selected:
		if selected.why: return _name(selected.kind)+"，"+T.money(abs(selected.amount))+"。"+selected.why
		match selected.get("guest",""):
			"engineer":
				if witnessed: return "就是这一声。当年一响，我就得去拉幕。里头的零件别拆，整台留给我吧。"
				return "听……" if playing else "老纪说你收了戏院的海燕。我是老杜，以前管放映。能放一面吗？"
			"steward":
				if witnessed: return "这回没杂声。这个价，连里头的零件一起，您看行吗？"
				return "再听一圈。" if playing else "我姓严，替桥南舞厅来听机子。放一面吧，别让舞伴跟着杂音踩错拍。"
		if selected.kind=="turntable": return "小满说的那台海燕。银桥戏院的，转起来有点响。你要能修，试好了背来，我替你找个买主。"
		return _name(selected.kind)+"，给你放"+_destination(selected.dest)+"？"
	var here:=focused if keys else hot
	if slots.has(here):
		var offer:Dictionary=n.ask(s,here)
		if offer: return _shelf_text(offer)
	if notice: return notice
	if slots.is_empty(): return "车上空了。明天我再来。"
	if n.theatre.visitor(s)!="": return "那位等你的，来听海燕。"
	return "我是老纪，收旧货的。车上就这些，挑吧。"

func _destination(loc:String)->String:
	if s.inv.is_bin(loc): return s.inv.bin_name(loc)
	return "背包里" if loc=="bag" else "柜上"

func _deck()->void:
	view=SubViewport.new()
	view.size=Vector2i(840,596)
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	view.gui_disable_input=true
	add_child(view)
	var cam:=Camera3D.new()
	cam.position=Vector3(0,0,9.)
	cam.fov=31.
	view.add_child(cam)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-41,-32,0)
	sun.light_color=Color("ffe2b5")
	sun.light_energy=1.6
	view.add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-12,45,0)
	fill.light_color=Color("96bcd1")
	fill.light_energy=.86
	view.add_child(fill)
	model=Model.new()
	view.add_child(model)
	if selected.has("item"):
		model.build("record",selected.item.device.parts,selected.item.id)
	else:
		var sample:=Device.make({"kind":"turntable","q":selected.q,"id":"","origin":"银桥戏院"})
		model.build("record",sample.parts)
	model.rotation=Vector3(.59,-.28,0.)
	model.animate(0.,false,0,false)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _audition()->void:
	trial=n.theatre.audition(s,selected)
	if not trial: _reset("这台动过了，再看一眼。"); return
	playing=true
	song.play_test("waltz")
	Music.loop_track(song)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_refresh()

func _process(dt:float)->void:
	if not _live(): return
	if not _present():
		interrupt()
		if not game.focus_lost and not game.paused: p.command.emit("back")
		return
	if not playing: return
	model.animate(minf(.1,dt),true,0,true)
	if not n.theatre.heard_four(s,trial,model.revolutions):
		if not trial or trial!=n.theatre._playing: _reset("这台动过了，再看一眼。")
		return
	playing=false
	witnessed=true
	song.stop()
	if not n.theatre.aligned: tick.play()
	model.animate(.8,false,0,false)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	_refresh("item")

func _release()->void:
	held=""
	held_key=0
	hot=""
	queue_redraw()

func interrupt()->void:
	if not _live(): return
	_reset()
	keys=false

func _reset(note:="")->void:
	if trial:
		n.theatre.leave(trial)
		trial=null
	var old:String=selected.get("kind","")
	selected={}
	warning=note
	notice=""
	playing=false
	witnessed=false
	song.stop()
	tick.stop()
	if view:
		remove_child(view)
		view.queue_free()
		view=null
		model=null
	_refresh(old)

func _back()->void:
	if held: _release()
	elif selected: _reset()
	else: p.command.emit("back")

func _activate(id:String)->void:
	if not _present() or not targets.has(id) or held: return
	if id=="leave": _back(); return
	warning=""
	notice=""
	if id=="jug":
		warning=n.lift_jug(s,catch_day)
		if warning:
			accessibility_description=warning
			queue_redraw()
			return
		game.audio.cue("insert")
		s.changed()
		p.command.emit("back")
		return
	if not selected:
		if not slots.has(id): return
		selected=n.ask(s,id)
		if selected.get("kind")=="turntable": _deck()
		if selected: game.audio.cue("paper")
		_refresh()
		return
	if selected!=n.ask(s,selected.kind):
		_reset("货动过了，重新看看。")
		return
	if id=="item":
		if selected.amount>0 and not witnessed and not playing and not selected.why: _audition()
		else: _reset()
		return
	if id!="cash" or selected.amount>0 and not witnessed: return
	var deal:=selected
	var why:String=n.exchange(s,deal,trial)
	_reset(why)
	if why!="": return
	game.audio.cue("coin")
	s.changed()
	game._sync()
	game.checkpoint()
	notice=(n.theatre.buyer+"把唱机带走了。" if deal.amount>0 else _name(deal.kind)+"放在"+_destination(deal.dest)+"了。")
	_refresh()

func _exit_tree()->void:
	if trial: n.theatre.leave(trial)

func _hit(pos:Vector2)->String:
	for k:String in targets:
		if targets[k].get_rect().has_point(pos): return k
	return ""

func _navigate(k:int,reverse:bool)->void:
	_release()
	keys=true
	var ids:=targets.keys()
	var dx:=(-1 if k in [KEY_LEFT,KEY_UP] or reverse else 1)
	var next:String=ids[wrapi(ids.find(focused)+dx,0,ids.size())]
	if slots.has(focused) and k in [KEY_UP,KEY_DOWN]:
		var centre:Vector2=slots[focused].get_center()
		var best:=INF
		for kind:String in slots:
			var delta:Vector2=slots[kind].get_center()-centre
			if delta.y*dx<=0: continue
			var distance:=absf(delta.y)+absf(delta.x)*1.6
			if distance<best:
				best=distance
				next=kind
	focused=next
	targets[focused].grab_focus()
	accessibility_description=_say()
	queue_redraw()

func _input(event:InputEvent)->void:
	if not _present(): return
	if event is InputEventKey or event is InputEventJoypadButton:
		var k:int=Keys.resolve(event.keycode) if event is InputEventKey else BUTTONS.get(event.button_index,0)
		if k not in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]: return
		# 开始交谈的那次按键要由主场景收回，不让它卡住下一次交互。
		if k==KEY_E and not event.pressed and held_key!=KEY_E: return
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.echo: return
		if k==KEY_ESCAPE:
			if event.pressed: _back()
		elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
			if event.pressed: _navigate(k,event is InputEventKey and event.shift_pressed)
		elif event.pressed and not held:
			keys=true
			held_key=k
			held=focused
		elif not event.pressed and held_key==k:
			var id:=held
			_release()
			if id==focused: _activate(id)
		queue_redraw()
	elif event is InputEventMouse:
		get_viewport().set_input_as_handled()
		if held_key: return
		position_now=event.position
		keys=false
		hot=_hit(position_now)
		mouse_default_cursor_shape=CURSOR_DRAG if held else (CURSOR_POINTING_HAND if hot else CURSOR_ARROW)
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: _back()
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed and not event.double_click: held=hot; down=position_now
				elif not event.pressed and held:
					var id:=held
					var lift:=id=="jug" and down.y-position_now.y>=67. and absf(down.x-position_now.x)<190.
					var tap:=hot==held and down.distance_to(position_now)<21.
					_release()
					if tap or lift: _activate(id)
		queue_redraw()

func _draw()->void:
	if not _live(): return
	var target:=focused if keys else hot
	var bg:=Rect2(403,53,1182,725)
	T.shade(self,bg.grow(167.),Vector2(.55,.53),.97)
	var x:=EXIT.get_center()
	for d in [-1,1]:
		draw_line(x-Vector2(11,11*d),x+Vector2(11,11*d),T.FOCUS if target=="leave" else T.SOFT,2.8,true)
	if station=="eaves_jug":
		draw_texture_rect_region(Cart.PLANK,Rect2(367,586,801,130),Cart.BOARD,Color("887e73"))
		Props.shadow(self,Vector2(738,638),299.)
		var lift:=0.
		if held=="jug": lift=71. if held_key else clampf(down.y-position_now.y,0.,181.)
		Icons.stock(self,"raw",Rect2(566,284-lift,344,368))
		if target=="jug": Props.caption(self,"原水",Vector2(738,151),187.,T.CAPTION)
	else:
		T.text(self,T.money(s.day.cash),507,94,T.px(T.ITEM),T.SOFT,350.)
		draw_texture_rect_region(Cart.PLANK,Rect2(414,483,1141,220),Cart.BOARD,Color("c4bbaa"))
		if selected:
			draw_texture_rect_region(Cart.PLATTER,Rect2(1140,476,383,142),Cart.PAN)
			if view:
				Props.shadow(self,Vector2(815,581),518.)
				draw_texture_rect(view.get_texture(),MACHINE,false)
			else: Icons.stock(self,selected.kind,MACHINE.grow(-31.))
			if targets.has("cash"):
				Cash.prop(self,"cash",CASH.grow(-21.),target=="cash")
				Props.caption(self,("收 " if selected.amount>0 else "付 ")+T.money(abs(selected.amount)),Vector2(1327,654),221.,T.BODY)
				if _risk()!="": Props.caption(self,_risk(),Vector2(1297,219),485.,T.LINE_ITEM,T.RUST)
		else:
			for row in 3:
				draw_texture_rect_region(Cart.PLANK,Rect2(438,263+row*177,1117,99),Cart.BOARD,Color("b5aaa2"))
			for id:String in slots:
				var r:Rect2=slots[id]
				var lit:=target==id
				var area:=r.grow(-12.)
				if lit: area.position.y-=9.
				Icons.stock(self,id,area,Color.WHITE if lit else Color("ddd6ca"))
	var text:=_say()
	var px:=T.px(T.SPEECH)
	var lines:=Reading.speech(text,px)
	var y:=Band.top(maxi(2,lines.size()))
	Band.paint(self,y,p.deep_ink)
	if p.speaker and _speaker()!="":
		var nameplate:=Band.name_rect(y)
		draw_string(T.story(),nameplate.position+Vector2(0,px+1),_speaker(),HORIZONTAL_ALIGNMENT_RIGHT,nameplate.size.x,T.px(T.TAB),T.GOLD)
	for i in lines.size():
		draw_string(T.story(),Vector2(Band.LEFT,y+px+1+Band.line()*i),lines[i],HORIZONTAL_ALIGNMENT_LEFT,Band.WIDTH,px,T.PAPER if not warning else T.RUST)
