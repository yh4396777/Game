extends "res://ui/foley_props.gd"
## Cut the working tape in place; edits do not affect the copy delivered to Xiaoman.
const F=preload("res://shop/foley.gd")
const Audio=preload("res://world/foley_audio.gd")
const Pickup=preload("res://ui/foley_pickup.gd")
const METER_FACE=preload("res://art/radio.png")
const X0:=226
const CH_W:=1300
const ROW:=34
const NAME_X:=65
const NAME_WIDTH:=X0-NAME_X-12
const TRACK=Rect2(X0,527,CH_W,7*ROW)
const FORCE=Rect2(1170,225,330,42)
const EXIT=Rect2(1416,39,118,52)
const RECORD=Rect2(75,778,163,64)
const LISTEN=Rect2(253,778,166,64)
const UNDO=Rect2(434,778,164,64)
const CLEAR=Rect2(610,778,170,64)
const TAPE=Rect2(1162,378,162,105)
const STRIKE=Rect2(1159,265,346,54)
var p
var s
var f
var deck:=Audio.new()
var cursor:=0
var selected:=0
var force:=70
var at:=Vector2(-1,-1)
var hovered:=-1
var grab:=-1
var rotating:=false
var grip:=Vector2.ZERO
var home_position:=[]
var home_phase:=0.
var home_force:=0
var pressed:=Vector2.ZERO
var prev:=Vector2.ZERO
var travel:=0.
var last_shake:=0
var sliding:=false
var shifting:=-1
var shift_origin:=0
var active_clip:=-1
var last_sound:={}
var age:={}
var cue:={}
var notice:=""
var show_until:=0
var takes:=[]
var clearing:=false
var playing_master:=false
var _needle:=0.
var pickup:Pickup
var cassette:SubViewport

func setup(host) -> void:
	p=host
	s=p.s
	f=s.foley
	accessibility_name="《末班船》拟音台"
	if f.draft.is_empty() and s.trade.clues.has("trial:foley"): selected=4
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	add_child(deck)
	deck.stop()
	deck.sounding.connect(_sounding)
	deck.ended.connect(_end)
	cassette=Pickup.cover(self)
	queue_redraw()

func _save() -> void:
	p.command.emit("keepsave")
	queue_redraw()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if pickup: pickup.interrupt()
		if grab>=0:
			f.layout[grab]=home_position
			if grab==0: fan_phase=home_phase
			age.erase(grab)
		if shifting>=0:
			f.draft[shifting].t=shift_origin
			cursor=shift_origin
			if takes: takes.pop_back()
		if sliding: force=home_force
		sliding=false
		rotating=false
		slat_lift=-1.
		settling=0.
		grab=-1
		shifting=-1
		clearing=false
		if deck.running: _stop()
		queue_redraw()

func _sounding(hit:Dictionary) -> void:
	last_sound=hit
	cue[hit.n]=hit
	age[hit.n]=0.
	queue_redraw()

func _end() -> void:
	age.clear()
	_needle=0.
	playing_master=false
	cursor=0
	_save()

func _stop() -> void:
	cursor=clampi(int(deck.elapsed),0,Audio.LIMIT-1)
	deck.stop()
	playing_master=false
	age.clear()
	_needle=0.
	_save()

func _process(delta:float) -> void:
	if pickup: pickup.tick(delta)
	if deck.running: cursor=int(deck.elapsed)
	if deck.running or not age.is_empty() or settling>0.: queue_redraw()
	settling=maxf(0.,settling-380.*delta)
	if age.has(0) and not rotating and not T.reduced:
		var fraction:float=clampf(age[0]*1000./Audio.duration(cue[0]),0.,1.)
		fan_phase=fposmod(fan_phase+delta*(7.+.19*cue[0].force)*(1.-fraction),TAU)
	for n in age.keys():
		age[n]+=delta
		if age[n]>Audio.duration(cue[n])*.001: age.erase(n)
	if age.is_empty():
		_needle=0.
	else:
		var peak:=_peak()
		# 电平表起针快、落针慢。减少动效时一声只抬起，留住峰值直到静音。
		_needle=maxf(_needle,peak) if T.reduced else lerpf(_needle,peak,1.-exp(-delta*(24. if peak>_needle else 7.)))
	if show_until and Time.get_ticks_msec()>=show_until:
		show_until=0
		notice=""
		queue_redraw()

func _say(text:String) -> void:
	notice=text
	show_until=Time.get_ticks_msec()+3500
	queue_redraw()

func _remember() -> void:
	takes.append(f.draft.duplicate(true))
	if takes.size()>24: takes.pop_front()

func _undo() -> void:
	if deck.running: _stop()
	if takes.is_empty():
		if not f.draft.is_empty(): f.draft.pop_back()
	else: f.draft=takes.pop_back()
	active_clip=-1
	_save()

func _remove(i:int) -> void:
	if i<0 or i>=f.draft.size(): return
	if deck.running: _stop()
	_remember()
	f.draft.remove_at(i)
	active_clip=-1
	_save()

func _perform(n:int,strength:=-1) -> void:
	if n<0 or n>=f.available(): return
	selected=n
	var hit:Dictionary=f.hit(s,n,int(deck.elapsed),force if strength<0 else strength)
	if deck.live:
		if f.draft.size()>=F.MAX_HITS:
			_stop()
			_say("磁带已满，先删去一声。")
			return
		_remember()
		f.draft.append(hit)
		active_clip=f.draft.size()-1
	deck.strike(hit)

func _record() -> void:
	if deck.running:
		_stop()
		return
	notice=""
	deck.start(f.draft,cursor,true)
	queue_redraw()

func _listen(master:=false) -> void:
	if deck.running:
		_stop()
		return
	var events:Array=f.master if master else f.draft
	if events.is_empty():
		_say("还没录下声音。")
		return
	playing_master=master
	deck.start(events,0)
	queue_redraw()

func _can_submit() -> bool:
	return not pickup and f.accepted and not deck.running and (f.delivered>0 or f.ready(f.draft) and f.at_counter(s))

func _submit() -> void:
	if not _can_submit(): return
	if f.delivered:
		_listen(true)
		return
	var ticket=f.wait_at_counter(s)
	if not ticket: return
	pickup=Pickup.new()
	add_child(pickup)
	pickup.begin(self,ticket)
	clearing=false
	notice=""
	_save()

func back_to_studio()->void:
	if not pickup: return
	remove_child(pickup)
	pickup.queue_free()
	pickup=null
	if deck.running: _stop()
	at=Vector2.INF
	hovered=-1
	queue_redraw()

func _position_of(n:int)->Array:
	if n!=grab and age.has(n) and deck.running and not deck.live: return [cue[n].x,cue[n].y]
	return f.layout[n]

func _front() -> Array:
	var rows:=range(f.available())
	rows.sort_custom(func(a,b):return _position_of(a)[1]<_position_of(b)[1])
	if grab>=0:
		rows.erase(grab)
		rows.append(grab)
	return rows

func _pick(pos:Vector2) -> int:
	var order:=_front()
	order.reverse()
	for n in order:
		var uv:=_position_of(n)
		var offset:Vector2=(pos-point(uv[0],uv[1]))/depth(uv[1])
		if touches(n,offset): return n
	return -1

func harbor_pointer()->int:
	if pickup: return pickup.cursor(at)
	if grab>=0 or shifting>=0 or sliding: return Input.CURSOR_DRAG
	if FORCE.has_point(at) or _clip_at(at)>=0 or _pick(at)>=0: return Input.CURSOR_MOVE
	if EXIT.has_point(at) or STRIKE.has_point(at) or TAPE.has_point(at) and _can_submit(): return Input.CURSOR_POINTING_HAND
	if RECORD.has_point(at) and (not deck.running or deck.live): return Input.CURSOR_POINTING_HAND
	if LISTEN.has_point(at) and not deck.live and (deck.running or f.draft): return Input.CURSOR_POINTING_HAND
	if not deck.running:
		if UNDO.has_point(at) and (takes or f.draft): return Input.CURSOR_POINTING_HAND
		if CLEAR.has_point(at) and f.draft: return Input.CURSOR_POINTING_HAND
	if TRACK.grow_individual(0,39,0,0).has_point(at) or Rect2(32,TRACK.position.y,X0-32,ROW*f.available()).has_point(at):
		return Input.CURSOR_POINTING_HAND
	return Input.CURSOR_ARROW

func _hit_rect(e:Dictionary) -> Rect2:
	var x:=float(X0)+float(e.t)*CH_W/Audio.LIMIT
	return Rect2(x,TRACK.position.y+e.n*ROW+1,minf(CH_W+X0-x,Audio.duration(e)*CH_W/float(Audio.LIMIT)),ROW-2)

func _clip_at(pos:Vector2) -> int:
	for i in range(f.draft.size()-1,-1,-1):
		if _hit_rect(f.draft[i]).has_point(pos): return i
	return -1

func _seek(x:float) -> int:
	return clampi(roundi((x-X0)*Audio.LIMIT/CH_W),0,Audio.LIMIT-1)

func _move(pos:Vector2) -> void:
	if sliding:
		force=clampi(roundi((pos.x-FORCE.position.x)*100./FORCE.size.x),0,100)
	elif grab>=0:
		var k:=depth(f.layout[grab][1])
		if rotating:
			var hub:=pressed-grip+HUB*k
			if pos.distance_to(hub)>9:
				var angle:float=(prev-hub).angle_to(pos-hub)
				fan_phase+=angle
				travel+=absf(angle)*110.
		elif slat_lift>=0:
			var lift:=clampf((pressed.y-pos.y)/k,0.,ROLL)
			travel+=absf(lift-slat_lift)*k*3.
			slat_lift=lift
		else:
			f.layout[grab]=place(pos-grip)
			travel+=pos.distance_to(prev)
		# Repeated strokes during one gesture, with a brief lockout between
		# shakes so the rate of incoming mouse events never becomes the beat.
		if travel>138 and (rotating or slat_lift>=0 or grab in [1,5]) and Time.get_ticks_msec()-last_shake>410:
			var strength:=roundi(lerpf(force,slat_lift*.9,.5)) if slat_lift>=0 else force
			_perform(grab,strength)
			last_shake=Time.get_ticks_msec()
			travel=0.
		prev=pos
	elif shifting>=0:
		var t:=shift_origin+_seek(pos.x)-_seek(pressed.x)
		f.draft[shifting].t=clampi(t,0,Audio.LIMIT-1)
		cursor=f.draft[shifting].t
	else:
		hovered=_pick(pos)
	queue_redraw()

func _lift(pos:Vector2) -> void:
	if grab>=0:
		if pos.distance_to(pressed)<6. and travel<6. and last_shake==0: _perform(grab)
		elif not deck.running: _save()
		if slat_lift>0. and not T.reduced: settling=slat_lift
	elif shifting>=0:
		if shift_origin==f.draft[shifting].t:
			takes.pop_back()
			deck.strike(f.draft[shifting])
		_save()
	sliding=false
	rotating=false
	slat_lift=-1.
	grab=-1
	shifting=-1
	queue_redraw()

func _press(pos:Vector2) -> void:
	if grab>=0 or sliding or shifting>=0: return
	if not CLEAR.has_point(pos): clearing=false
	if EXIT.has_point(pos):
		_leave()
		return
	if RECORD.has_point(pos) and (not deck.running or deck.live): _record()
	elif LISTEN.has_point(pos) and not deck.live and (deck.running or f.draft): _listen()
	elif UNDO.has_point(pos) and not deck.running and (takes or f.draft): _undo()
	elif CLEAR.has_point(pos) and not deck.running and f.draft:
		if deck.running: _stop()
		if clearing:
			_remember()
			f.draft.clear()
			active_clip=-1
			cursor=0
			_save()
		clearing=not clearing
	elif TAPE.has_point(pos): _submit()
	elif STRIKE.has_point(pos): _perform(selected)
	elif FORCE.has_point(pos):
		home_force=force
		sliding=true
		_move(pos)
	elif TRACK.grow_individual(0,39,0,0).has_point(pos):
		if deck.running: _stop()
		pressed=pos
		shifting=_clip_at(pos)
		active_clip=shifting
		if shifting>=0:
			_remember()
			shift_origin=f.draft[shifting].t
			selected=f.draft[shifting].n
			cursor=shift_origin
		else: cursor=_seek(pos.x)
	elif Rect2(32,TRACK.position.y,X0-32,ROW*f.available()).has_point(pos):
		selected=floori((pos.y-TRACK.position.y)/ROW)
	else:
		var target:=_pick(pos)
		if target>=0:
			var visible_pos:=_position_of(target)
			grab=target
			home_phase=fan_phase
			home_position=f.layout[target].duplicate()
			selected=grab
			pressed=pos
			prev=pos
			travel=0
			last_shake=0
			grip=pos-point(visible_pos[0],visible_pos[1])
			var local:=grip/depth(visible_pos[1])
			var radius:=local.distance_to(HUB)
			rotating=grab==0 and radius>=17 and radius<66
			if grab==4 and absf(local.x)<35. and local.y> -35.: slat_lift=0.
	queue_redraw()

func _leave() -> void:
	if deck.running: _stop()
	else: _save()
	p.command.emit("back")

func _gui_input(ev:InputEvent) -> void:
	if not ev is InputEventMouse: return
	at=ev.position
	if pickup:
		pickup.mouse(ev)
		accept_event()
		return
	if ev is InputEventMouseMotion:
		_move(at)
	elif ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed: _press(at)
			else: _lift(at)
		elif ev.pressed:
			match ev.button_index:
				MOUSE_BUTTON_WHEEL_UP: force=mini(100,force+5)
				MOUSE_BUTTON_WHEEL_DOWN: force=maxi(0,force-5)
				MOUSE_BUTTON_RIGHT:
					if grab>=0 or shifting>=0 or sliding:
						_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
					elif _clip_at(at)>=0: _remove(_clip_at(at))
					else: _leave()
			queue_redraw()
	accept_event()

func _input(e:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if not pickup and e is InputEventJoypadButton and e.button_index==JOY_BUTTON_A and e.pressed and _can_submit() and not (grab>=0 or shifting>=0 or sliding):
		get_viewport().set_input_as_handled()
		_submit()
		return
	if pickup and e is InputEventKey:
		get_viewport().set_input_as_handled()
		if not e.echo: pickup.key(e.keycode,e.pressed)
		return
	if pickup and e is InputEventJoypadButton:
		var code:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_P}.get(e.button_index,0)
		if code:
			get_viewport().set_input_as_handled()
			pickup.key(code,e.pressed)
		return
	if not e is InputEventKey or not e.pressed: return
	if e.echo and e.keycode not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_MINUS,KEY_EQUAL]: return
	if e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if grab>=0 or shifting>=0 or sliding or clearing: _notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		else: _leave()
		return
	if shifting>=0 or grab>=0 or sliding: return
	clearing=false
	match e.keycode:
		KEY_R:
			if not deck.running or deck.live: _record()
		KEY_P:
			if not deck.live and (deck.running or f.draft): _listen()
		KEY_U:
			if not deck.running and (takes or f.draft): _undo()
		KEY_SPACE,KEY_E: _perform(selected)
		KEY_HOME:
			if deck.running: _stop()
			cursor=0
		KEY_ENTER,KEY_KP_ENTER: _submit()
		KEY_MINUS: force=maxi(0,force-5)
		KEY_EQUAL,KEY_PLUS: force=mini(100,force+5)
		KEY_DELETE,KEY_BACKSPACE: _remove(active_clip)
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			if deck.running: _stop()
			cursor=clampi(cursor+(-500 if e.keycode==KEY_BRACKETLEFT else 500),0,Audio.LIMIT-1)
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
			var pair:Array=f.layout[selected]
			var x:=int(e.keycode==KEY_RIGHT)-int(e.keycode==KEY_LEFT)
			var y:=int(e.keycode==KEY_DOWN)-int(e.keycode==KEY_UP)
			f.layout[selected]=[clampi(int(pair[0])+25*x,0,1000),clampi(int(pair[1])+60*y,0,1000)]
		_:
			var n:int=e.keycode-KEY_1
			if n<0 or n>=f.available(): return
			selected=n
			if deck.live: _perform(n)
	get_viewport().set_input_as_handled()
	queue_redraw()

func _action(area:Rect2,title:String,accent:=false,hot:="") -> void:
	var tint:=T.GOLD if accent else T.PAPER
	if area.has_point(at):
		draw_rect(area,Color(T.PAPER,.07))
		tint=T.FOCUS
	if accent: draw_line(Vector2(area.position.x+6,area.end.y),area.end-Vector2(6,0),Color(tint,.64),1.6)
	var caption:=title+("   "+hot if T.hints and hot!="" else "")
	var px:=T.px(T.BODY)
	T.text(self,caption,area.position.x,area.get_center().y+px*.35,px,tint,area.size.x,1)

# 右下表头与轨道画同一段采样的峰值。安静时指针回零，无声的空白不抬针。
func _level(hit:Dictionary,phase:float)->float:
	var strength:float=(.42+hit.y*.00058)*(.24+hit.force*.0076)
	return Audio.peak(hit.n,phase)*strength

func _peak()->float:
	var peak:=0.
	for n in age:
		var phase:float=age[n]*1000./Audio.duration(cue[n])
		peak=maxf(peak,_level(cue[n],phase))
	return peak

func _meter()->void:
	var lit:=not age.is_empty()
	var plate:=Rect2(1304,776,210,67)
	draw_texture_rect_region(METER_FACE,plate,Rect2(580,151,1000,317),Color.WHITE if lit or deck.running else Color("afa49b"))
	var pivot:=Vector2(1409,917)
	var arc:=-PI*.5-.59
	var ink:=Color("2c211c")
	draw_arc(pivot,120.,arc,arc+.95,38,ink,1.5,true)
	draw_arc(pivot,120.,arc+.95,arc+1.18,12,Color("873f29"),2.5,true)
	for i in 21:
		var ray:=Vector2.from_angle(arc+1.18*i/20.)
		draw_line(pivot+ray*120.,pivot+ray*(129. if i%5==0 else 125.),ink,1.3,true)
	var needle:=Vector2.from_angle(arc+_needle*1.18)
	var end:=pivot+needle*127.
	var base:=pivot+needle*(-91./needle.y)
	draw_line(base+Vector2.ONE,end+Vector2.ONE,Color("6337297a"),3.,true)
	draw_line(base,end,ink,1.7,true)

func _track() -> void:
	var events:Array=f.master if playing_master else f.draft
	# 每道短刻度对应键盘挪带的一格，长刻度之间正好容下合同要求的跨度。
	var ticks:=int(Audio.LIMIT/500.)
	for j in ticks+1:
		var x:=X0+float(CH_W)*j/ticks
		var bar:=j*500%F.MIN_SPAN==0
		var y:=TRACK.position.y
		draw_line(Vector2(x,y-(16. if bar else 7.)),Vector2(x,y-2.),T.SOFT if bar else T.RULE,2. if bar else 1.)
		if bar: draw_line(Vector2(x,y),Vector2(x,TRACK.end.y),T.RULE,1.)
	for n in f.available():
		var y:float=TRACK.position.y+n*ROW
		if n==selected: draw_rect(Rect2(55,y,TRACK.end.x-55,ROW),Color(T.PAPER,.067))
		var px:=T.px(T.CAPTION)
		var baseline:=y+ROW*.5+px*.35
		if T.hints: T.text(self,str(n+1),33,baseline,px,T.SOFT,24,1)
		T.text(self,F.SOUNDS[n],NAME_X,baseline,px,T.FOCUS if n==selected else T.PAPER,NAME_WIDTH)
	for i in events.size():
		var hit:Dictionary=events[i]
		var box:=_hit_rect(hit)
		var c:Color=Audio.COLORS[hit.n]
		draw_rect(box,Color(c,.19))
		var extent:=Audio.duration(hit)*CH_W/float(Audio.LIMIT)
		for j in range(1,floori(box.size.x),3):
			var amp:float=_level(hit,j/extent)*8.+1
			var m:=Vector2(box.position.x+j,box.get_center().y)
			draw_line(m-Vector2(0,amp),m+Vector2(0,amp),c,2.)
		draw_line(box.position,Vector2(box.position.x,box.end.y),c,2.)
		if i==active_clip and not playing_master: draw_rect(box,T.PAPER,false,1.)
	var x:float=X0+float(cursor)*CH_W/Audio.LIMIT
	var color:=T.RUST if deck.live else T.GOLD
	draw_line(Vector2(x,TRACK.position.y-3),Vector2(x,TRACK.end.y+1),color,2.)
	draw_colored_polygon([Vector2(x-5,TRACK.position.y-7),Vector2(x+5,TRACK.position.y-7),Vector2(x,TRACK.position.y+3)],color)

func _contract_progress()->Vector2:
	return Vector2(minf(1.,float(f.types(f.draft))/F.MIN_KINDS),minf(1.,float(f.recorded_span(f.draft))/F.MIN_SPAN))

func _condition(label:String,left:float,amount:float,divisions:int)->void:
	var mark:=T.FOCUS if amount>=1. else T.SOFT
	T.text(self,label,left,409,T.px(T.CAPTION),mark)
	var start:=Vector2(left,429.)
	var span:=Vector2(126.,0.)
	draw_line(start,start+span,T.RULE,4.)
	if amount>0.:
		var fill:=amount if amount>=1. else minf(amount,.96)
		draw_line(start,start+span*fill,mark,4.)
	for i in range(1,divisions):
		var at_mark:=start+span*float(i)/divisions
		draw_line(at_mark-Vector2(0,3),at_mark+Vector2(0,3),T.DEEP,3.)
	if amount>=1.:
		var tip:=start+span+Vector2(10.,-1.)
		draw_polyline(PackedVector2Array([tip-Vector2(4,3),tip+Vector2(0,1),tip+Vector2(9,-9)]),mark,2.,true)

func _inspector() -> void:
	var n:=selected
	T.carbon(self,Rect2(1127,87,415,406),.94)
	var detail:String=F.NAMES[n]
	T.text(self,detail,1166,141,T.px(T.ACTION),T.PAPER)
	var owner:bool=f.owns(s,n)
	var note:="" if owner or f.delivered else "借用 %d G"%F.RENT
	T.text(self,note,1350,141,T.px(T.CAPTION),T.GOLD,156,2)
	T.text(self,F.SOUNDS[n],1166,183,T.px(T.BODY),T.FOCUS if T.deep else Audio.COLORS[n])
	T.text(self,"力度",1166,224,T.px(T.CAPTION),T.SOFT)
	T.text(self,str(force),1398,224,T.px(T.CAPTION),T.PAPER,108,2)
	var x:=FORCE.position.x+force*FORCE.size.x*.01
	draw_line(Vector2(1170,246),Vector2(1500,246),T.RULE,4.)
	draw_line(Vector2(1170,246),Vector2(x,246),T.GOLD,3.)
	draw_circle(Vector2(x,246),7.,T.GOLD,true,-1,true)
	_action(STRIKE,F.MOTION[n],false,"空格")
	draw_line(Vector2(1165,324),Vector2(1506,324),T.RULE,1.)
	var spoken:String=detail+"，"+F.SOUNDS[n]
	if note!="": spoken+="，"+note
	if deck.live: spoken+="。正在录音"
	if f.delivered:
		spoken+="。小满已取走母带。回车听留底。"
		T.text(self,"母带小满拿走了。",1166,361,T.px(T.TAB),T.PAPER)
	elif f.accepted:
		var rent:int=f.rental(f.draft)
		spoken+="。酬金 %d G，借用费 %d G"%[F.FEE,rent]
		T.text(self,"酬金 %d G"%F.FEE+("　借用 −%d G"%rent if rent else ""),1166,363,T.px(T.CAPTION),T.PAPER)
		if _can_submit():
			spoken+="。回车拿到柜台等小满。"
		else:
			var marks:=_contract_progress()
			_condition("四种声音",1166.,marks.x,F.MIN_KINDS)
			_condition("录满四秒",1355.,marks.y,1)
			spoken+="。四种声音，已录 %d 种。"%f.types(f.draft)+("已录满四秒。" if marks.y>=1. else "还没录满四秒。")
	else:
		T.text(self,"工作带",1166,411,T.px(21),T.SOFT)
	if _can_submit():
		var hot:=TAPE.has_point(at)
		var box:=TAPE.grow(4. if hot else 0.)
		draw_texture_rect(cassette.get_texture(),Rect2(box.position+Vector2(3,7),box.size),false,Color("020406ba"))
		draw_texture_rect(cassette.get_texture(),box,false,Color.WHITE if hot else Color("dad6ca"))
		var line:="听留底" if f.delivered else "拿到柜台"
		if T.hints or f.delivered: T.text(self,line+("  ↵" if T.hints else ""),1337,441,T.px(T.CAPTION),T.FOCUS if hot else T.SOFT,188)
	if accessibility_description!=spoken: accessibility_description=spoken

func _gesture_hint()->String:
	if not T.hints: return ""
	if hovered==0: return "转扇叶，挪底座"
	if hovered==4: return "拉把手，挪顶梁"
	if deck.live: return "按数字键录一声"
	if active_clip>=0 and not deck.running: return "拖动声段调顺序，右键删除"
	if hovered>=0: return "拖动物件调远近"
	if not deck.running: return "数字键选物件，空格试听"
	return ""

func _draw() -> void:
	if pickup: return
	draw_rect(Rect2(0,0,1600,900),Color("080c10ab"))
	T.shade(self,Rect2(-400,-120,2300,1150),Vector2(.55,.4),.74)
	T.carbon(self,Rect2(31,492,1525,374),.96)
	draw_string(T.story(),Vector2(82,75),"末班船",0,-1,T.px(T.TITLE),T.PAPER)
	var quote:="小满    「我要它回来的时候。」" if f.accepted else "拟音台"
	if _can_submit() and not f.delivered: quote="小满    「我送完这趟饭，到柜台来取。」"
	T.text(self,quote,280,73,T.px(T.BODY),T.SOFT)
	_action(EXIT,"返回")
	board()
	for n in _front():
		var pos:=_position_of(n)
		var progress:float=age[n]*1000./Audio.duration(cue[n]) if age.has(n) else 0.
		prop(n,point(pos[0],pos[1]),depth(pos[1]),age.get(n,-1.),selected==n,hovered==n,
			cue[n].force if age.has(n) else force,progress)
	microphone()
	_inspector()
	_track()
	if not deck.running or deck.live: _action(RECORD,"停录" if deck.live else "录制",not _can_submit() or f.delivered>0,"R")
	if not deck.live and (f.draft or deck.running): _action(LISTEN,"停止" if deck.running else "回听",deck.running,"P")
	if not deck.running and (f.draft or takes): _action(UNDO,"撤销",false,"U")
	if not deck.running and f.draft: _action(CLEAR,"确认清带" if clearing else "清带")
	draw_line(Vector2(74,767),Vector2(1516,767),T.RULE,1.)
	var tip:=notice
	if tip=="" and not age.is_empty() and (p.captions or deck.running and not deck.live):
		tip=F.SOUNDS[last_sound.n]+"   ·   "+F.MOTION[last_sound.n]+F.NAMES[last_sound.n]
	if tip=="": tip=_gesture_hint()
	T.text(self,tip,795,817,T.px(T.CAPTION),T.SOFT,445,1)
	if deck.live:
		draw_circle(Vector2(74,810),9.,T.RUST,true,-1,true)
		draw_circle(Vector2(71,807),2.,T.PAPER,true,-1,true)
	_meter()
