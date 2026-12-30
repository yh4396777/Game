extends "res://ui/foley_props.gd"
## Cut the working tape in place; edits do not affect the copy delivered to Xiaoman.
const F=preload("res://shop/foley.gd")
const Audio=preload("res://world/foley_audio.gd")
const TRACK=Rect2(210,582,1300,182)
const FORCE=Rect2(1170,247,330,42)
const EXIT=Rect2(1416,39,118,52)
const RECORD=Rect2(75,778,163,64)
const LISTEN=Rect2(253,778,166,64)
const UNDO=Rect2(434,778,164,64)
const CLEAR=Rect2(610,778,170,64)
const SUBMIT=Rect2(1159,455,346,62)
const STRIKE=Rect2(1159,300,346,54)
const X0=210
const CH_W=1300
const ROW:=26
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

func setup(host) -> void:
	p=host
	s=p.s
	f=s.foley
	if f.draft.is_empty() and s.trade.clues.has("trial:foley"): selected=4
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	add_child(deck)
	deck.stop()
	deck.sounding.connect(_sounding)
	deck.ended.connect(_end)
	queue_redraw()

func _save() -> void:
	p.command.emit("keepsave")
	queue_redraw()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if grab>=0: f.layout[grab]=place(pressed-grip)
		if shifting>=0: f.draft[shifting].t=shift_origin
		sliding=false
		rotating=false
		slat_lift=-1.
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
	playing_master=false
	cursor=0
	_save()

func _stop() -> void:
	cursor=clampi(int(deck.elapsed),0,Audio.LIMIT-1)
	deck.stop()
	playing_master=false
	age.clear()
	_save()

func _process(delta:float) -> void:
	if deck.running: cursor=int(deck.elapsed)
	if deck.running or not age.is_empty(): queue_redraw()
	for n in age.keys():
		age[n]+=delta
		if age[n]>Audio.duration(cue[n])*.001: age.erase(n)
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
	return f.accepted and not deck.running and (f.delivered>0 or f.ready(f.draft))

func _submit() -> void:
	if not _can_submit(): return
	if f.delivered:
		_listen(true)
		return
	var why:String=f.deliver(s)
	if why!="":
		_say(why)
		return
	_save()
	_say("她要带去食堂，给父亲听。")

func _front() -> Array:
	var rows:=range(f.available())
	rows.sort_custom(func(a,b):return f.layout[a][1]<f.layout[b][1])
	if grab>=0:
		rows.erase(grab)
		rows.append(grab)
	return rows

func _pick(pos:Vector2) -> int:
	var order:=_front()
	order.reverse()
	for n in order:
		var uv:Array=f.layout[n]
		var offset:Vector2=(pos-point(uv[0],uv[1]))/depth(uv[1])
		if absf(offset.x)<=RADII[n] and offset.y>=-HEIGHT[n]*2-5 and offset.y<=13: return n
	return -1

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
			var hub:=pressed-grip-Vector2(0,98)*k
			if pos.distance_to(hub)>9:
				var angle:float=(prev-hub).angle_to(pos-hub)
				fan_phase+=angle
				travel+=absf(angle)*110.
		elif slat_lift>=0:
			slat_lift=clampf((pressed.y-pos.y)/k,0.,110.)
			travel+=absf(pos.y-prev.y)*3.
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
		mouse_default_cursor_shape=CURSOR_DRAG if hovered>=0 else CURSOR_ARROW
	queue_redraw()

func _lift(pos:Vector2) -> void:
	if grab>=0:
		if pos.distance_to(pressed)<6. and travel<6. and last_shake==0: _perform(grab)
		elif not deck.running: _save()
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
	elif SUBMIT.has_point(pos): _submit()
	elif STRIKE.has_point(pos): _perform(selected)
	elif FORCE.has_point(pos):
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
	elif pos.y>TRACK.position.y and pos.y<TRACK.end.y and pos.x<X0:
		selected=mini(f.available()-1,floori((pos.y-TRACK.position.y)/ROW))
	else:
		grab=_pick(pos)
		if grab>=0:
			selected=grab
			pressed=pos
			prev=pos
			travel=0
			last_shake=0
			grip=pos-point(f.layout[grab][0],f.layout[grab][1])
			var local:=grip/depth(f.layout[grab][1])
			var radius:=local.distance_to(Vector2(0,-98))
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
					if grab>=0 or shifting>=0:
						_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
					elif _clip_at(at)>=0: _remove(_clip_at(at))
					else: _leave()
			queue_redraw()
	accept_event()

func _input(e:InputEvent) -> void:
	if not is_visible_in_tree() or not e is InputEventKey or not e.pressed: return
	if e.echo and e.keycode not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_MINUS,KEY_EQUAL]: return
	if e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if grab>=0 or shifting>=0 or sliding or clearing: _notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		else: _leave()
		return
	if shifting>=0 or grab>=0: return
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
	var px:=T.px(21)
	T.text(self,caption,area.position.x,area.get_center().y+px*.35,px,tint,area.size.x,1)

func _track() -> void:
	var events:Array=f.master if playing_master else f.draft
	for j in 11:
		var x:=X0+CH_W*j*.1
		T.text(self,"%02d"%(j*2),x-24,TRACK.position.y-10,T.px(16),T.SOFT,48,1)
		draw_line(Vector2(x,TRACK.position.y),Vector2(x,TRACK.end.y),T.RULE,1.)
	for n in f.available():
		var y:float=TRACK.position.y+n*ROW
		if n==selected: draw_rect(Rect2(70,y,1440,ROW),Color(T.PAPER,.047))
		var px:=T.px(16)
		var baseline:=y+ROW*.5+px*.35
		if T.hints: T.text(self,str(n+1),52,baseline,px,T.SOFT,21,1)
		T.text(self,F.SOUNDS[n],77,baseline,px,Audio.COLORS[n],X0-80)
	for i in events.size():
		var hit:Dictionary=events[i]
		var box:=_hit_rect(hit)
		var c:Color=Audio.COLORS[hit.n]
		draw_rect(box,Color(c,.19))
		var strength:float=(.42+hit.y*.00058)*(.24+hit.force*.0076)
		var extent:=Audio.duration(hit)*CH_W/float(Audio.LIMIT)
		for j in range(1,floori(box.size.x),3):
			var amp:float=Audio.peak(int(hit.n),j/extent)*strength*8.+1
			var m:=Vector2(box.position.x+j,box.get_center().y)
			draw_line(m-Vector2(0,amp),m+Vector2(0,amp),c,2.)
		draw_line(box.position,Vector2(box.position.x,box.end.y),c,2.)
		if i==active_clip and not playing_master: draw_rect(box,T.PAPER,false,1.)
	var x:float=X0+float(cursor)*CH_W/Audio.LIMIT
	var color:=T.RUST if deck.live else T.GOLD
	draw_line(Vector2(x,TRACK.position.y-3),Vector2(x,TRACK.end.y+1),color,2.)
	draw_colored_polygon([Vector2(x-5,TRACK.position.y-7),Vector2(x+5,TRACK.position.y-7),Vector2(x,TRACK.position.y+3)],color)

func _inspector() -> void:
	var n:=selected
	T.carbon(self,Rect2(1127,93,415,460),.94)
	var detail:String=F.NAMES[n]
	T.text(self,detail,1166,153,T.px(24),T.PAPER)
	var owner:bool=f.owns(s,n)
	var note:="" if owner or f.delivered else "借用 %d G"%F.RENT
	T.text(self,note,1334,152,T.px(18),T.GOLD,172,2)
	T.text(self,F.SOUNDS[n],1166,200,T.px(21),Audio.COLORS[n])
	T.text(self,"力度",1166,244,T.px(18),T.SOFT)
	T.text(self,str(force),1398,244,T.px(18),T.PAPER,108,2)
	var x:=FORCE.position.x+force*FORCE.size.x*.01
	draw_line(Vector2(1170,268),Vector2(1500,268),T.RULE,4.)
	draw_line(Vector2(1170,268),Vector2(x,268),T.GOLD,3.)
	draw_circle(Vector2(x,268),7.,T.GOLD,true,-1,true)
	_action(STRIKE,F.MOTION[n],false,"空格")
	draw_line(Vector2(1165,360),Vector2(1506,360),T.RULE,1.)
	if f.delivered:
		T.text(self,"第 %d 日已交母带"%f.delivered,1166,405,T.px(20),T.SOFT)
		T.text(self,"编辑仅影响工作带",1166,441,T.px(18),T.SOFT)
		if _can_submit(): _action(SUBMIT,"听小满的母带",false,"↵")
	elif f.accepted:
		var rent:int=f.rental(f.draft)
		T.text(self,"酬金 %d G"%F.FEE+("　借用 −%d G"%rent if rent else ""),1166,402,T.px(18),T.PAPER)
		if not f.ready(f.draft):
			var first:int=Audio.LIMIT
			for event in f.draft: first=mini(first,event.t)
			var elapsed:=maxi(0,Audio.length(f.draft)-first)
			T.text(self,"声源 %d / 4     %.1f / 4 秒"%[f.types(f.draft),floori(elapsed/100.)/10.],1166,440,T.px(18),T.SOFT)
		if _can_submit(): _action(SUBMIT,"交付  +%d G"%(F.FEE-rent),true,"↵")
	else:
		T.text(self,"工作带",1166,411,T.px(21),T.SOFT)

func _draw() -> void:
	draw_rect(Rect2(0,0,1600,900),Color("080c10ab"))
	T.shade(self,Rect2(-400,-120,2300,1150),Vector2(.55,.4),.74)
	T.carbon(self,Rect2(48,545,1498,321),.96)
	draw_string(T.story(),Vector2(82,85),"末班船",0,-1,T.px(33),T.PAPER)
	T.text(self,"小满    「我要它回来的时候。」" if f.accepted else "拟音台",280,81,T.px(21),T.SOFT)
	_action(EXIT,"返回")
	board()
	for n in _front():
		var pos:Array=f.layout[n]
		if age.has(n) and deck.running and not deck.live: pos=[cue[n].x,cue[n].y]
		prop(n,point(pos[0],pos[1]),depth(pos[1]),age.get(n,-1.),selected==n,hovered==n)
	_inspector()
	_track()
	if not deck.running or deck.live: _action(RECORD,"停录" if deck.live else "录制",not _can_submit() or f.delivered>0,"R")
	if not deck.live and (f.draft or deck.running): _action(LISTEN,"停止" if deck.running else "回听",deck.running,"P")
	if not deck.running and (f.draft or takes): _action(UNDO,"撤销",false,"U")
	if not deck.running and f.draft: _action(CLEAR,"确认清带" if clearing else "清带")
	draw_line(Vector2(74,767),Vector2(1516,767),T.RULE,1.)
	var tip:=notice
	if tip=="" and not age.is_empty(): tip=F.SOUNDS[last_sound.n]+"   ·   "+F.MOTION[last_sound.n]+F.NAMES[last_sound.n]
	if tip=="" and hovered==0: tip="转动扇叶，拖动底座摆放"
	if tip=="" and hovered==4: tip="拉动把手，拖动顶梁摆放"
	if tip=="":
		if deck.live: tip="按数字演奏，拖动道具调远近" if T.hints else "轻触道具演奏，拖动调远近"
		elif f.draft.is_empty() and not f.delivered: tip="录制时轻触或摇动道具"
		elif active_clip>=0: tip="拖动声段调顺序，右键删除"
		elif hovered>=0: tip="拖动道具调远近"
	T.text(self,tip,795,817,T.px(18),T.SOFT,445,1)
	var time:="%02d.%d  /  20 s"%[floori(cursor*.001),floori(cursor*.01)%10]
	T.text(self,time,1260,819,T.px(22),T.RUST if deck.live else T.PAPER,252,2)
	draw_circle(Vector2(1287,810),7.,T.RUST if deck.live else T.DISABLED,true,-1,true)
