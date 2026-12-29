extends Control
## 柜台原件。报价只在松手且仍对准同一动作时提交。
signal finished(result:String)
const Deal=preload("res://shop/till_antique.gd")
const T=preload("res://ui/theme.gd")
const Lock=preload("res://ui/lock_tension.gd")
const OBJECT:=Rect2(47,150,924,600)
const CENTER:=Vector2(509,450)
const CAPTIONS:={
	"power":"拨开关","dial":"转动旋钮","contact":"轻推插头","back":"查看背盖螺丝",
	"wind":"拧表冠","beat":"贴耳听","gears":"细看机芯",
	"lens":"转动镜头","snap":"按快门","film":"拨开暗盒扣",
	"wick":"升灯芯","glass":"细看灯罩","seal":"按紧油塞",
	"lock":"试锁","weigh":"掂量分量","stamp":"查看铅封","spin":"转个面",
	"quote":"谈价","return":"推回去","cancel":"再看看","leave":"还给货主"}
var loupe:=false
var host
var s
var row:Dictionary
var model=preload("res://world/antique_display.gd").new()
var viewport:=SubViewport.new()
var eye:=Camera3D.new()
var speaker:=preload("res://world/bench_audio.gd").new()
var lock
var active:=false
var power:=false
var tuning:=.16
var message:=""
var stage:=""
var hover:=""
var pressed:=""
var point:=Vector2.ZERO
var start:=Vector2.ZERO
var yaw:=-.21
var pitch:=.2
var open:=false
var chosen:=0
var closed:=false
var keyboard:=false
var audio_key:=""
var bounced:=false
var timed:=0.
var lift:=0.
var click_left:=0.

func setup(p)->void:
	host=p
	s=p.s
	row=Deal.offer(s)
	if not get_parent(): p.add_child(self)
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	focus_mode=Control.FOCUS_ALL
	grab_focus()
	if row.is_empty(): return
	viewport.size=Vector2i(OBJECT.size)
	viewport.msaa_3d=Viewport.MSAA_2X
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	add_child(viewport)
	add_child(speaker)
	viewport.add_child(eye)
	eye.position.z=10.
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("baceed")
	env.ambient_light_energy=.71
	eye.environment=env
	for x in [-1.,1.]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-34.,47.*x,0.)
		light.light_color=Color("ffdec2") if x<0 else Color("bcd6dd")
		light.light_energy=1.45 if x<0 else .51
		viewport.add_child(light)
	viewport.add_child(model)
	model.assemble(row)
	if row.kind=="pocket_watch": model.position.y=-.23
	eye.size=model.size_y-(.47 if loupe else 0.)
	model.rotation=Vector3(pitch,yaw,0)
	open=row.open
	model.motion(1.,false,tuning,false,open)
	accessibility_name=row.name
	accessibility_description="方向键转动，Tab 切换部件，空格动手。"
	queue_redraw()

func interrupt()->void:
	pressed=""
	speaker.stop()
	audio_key=""
	lift=0.
	if lock: lock.relax()
	queue_redraw()

func back()->bool:
	interrupt()
	if lock or stage!="":
		lock=null
		stage=""
		message=""
		_focus("")
		return true
	return false

func _draw()->void:
	if not row: return
	T.shade(self,Rect2(-156,234,1202,692),Vector2(.54,.76),.53)
	T.shade(self,Rect2(104,599,789,129),Vector2(.5,.44),.77-.27*lift)
	var object_box:=OBJECT
	object_box.position.y-=lift*24.
	draw_texture_rect(viewport.get_texture(),object_box,false)
	if lock:
		T.shade(self,Rect2(61,91,899,669),Vector2(.5,.52),.92)
		lock.draw(self,CENTER)
	elif stage=="" and hover in model.fittings:
		var pos:=_position(hover)
		if keyboard:
			draw_arc(pos,25.,-.91,.89,18,T.PAPER,2.,true)
			draw_arc(pos,25.,PI-.91,PI+.89,18,T.PAPER,2.,true)
	var side:=T.px(T.BODY)
	T.shade(self,Rect2(-248,-118,1185,414),Vector2(.38,.48),.98)
	T.text(self,row.name+"　开价 "+T.money(row.ask),64,78,T.px(T.ACTION),T.PAPER)
	var detail:String=""
	if lock:
		detail="卡住了，松松手。" if lock.jam else "试试锁芯"
	elif stage=="bid": detail="「压得太狠我就不卖了。」"
	elif stage=="offer": detail="手头 "+T.money(s.day.cash)
	elif stage=="return": detail="「不收的话，我就拿回去了。」"
	elif message!="": detail=message
	elif row.kind=="scrap_radio": detail="「平时我听港务台，九十三点六。」"
	else: detail=Deal.DETAIL[Deal.ORDER.find(row.kind)].get_slice("。",0)+"。"
	T.text(self,detail,64,132,side)
	var focus:String=CAPTIONS.get(hover,"")
	if hover=="film" and open: focus="扣回暗盒"
	if hover in model.fittings and stage=="":
		T.text(self,focus,64,184,side,T.GOLD)
	if stage=="" and row.kind=="scrap_radio" and power and (row.fault!="plug" or timed>0):
		T.shade(self,Rect2(318,569,409,167),Vector2(.51,.55),.83)
		T.text(self,"%.1f MHz"%_freq(),369,673,side,T.PAPER,280,HORIZONTAL_ALIGNMENT_CENTER)
	T.carbon(self,Rect2(49,736,1502,123),.98 if T.deep else .89)
	var bar:=_buttons()
	for key in bar:
		var rect:Rect2=bar[key]
		var caption:=_label(key)
		var current:bool=key==hover
		if current:
			draw_line(rect.position+Vector2(14,rect.size.y-9),rect.end-Vector2(14,9),T.SOFT,1.5)
		T.text(self,caption,rect.position.x,rect.get_center().y+.34*T.px(T.ACTION)+(3. if pressed==key else 0.),T.px(T.ACTION),T.FOCUS if current else T.PAPER,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if stage=="offer":
		var pay:int=Deal.bids(row)[chosen]
		var line:String="还差 %d G"%(pay-s.day.cash) if pay>s.day.cash else "付过还剩 %d G"%(s.day.cash-pay)
		if message!="": line=message
		T.text(self,line,85,806,side,T.RUST if message!="" or pay>s.day.cash else T.PAPER)
	elif stage=="bid":
		T.text(self,"手头 "+T.money(s.day.cash),64,184,side,T.SOFT)
	elif lock and T.hints:
		T.text(self,"左右调针　按住空格试转",83,806,side)
	elif stage=="" and T.hints:
		T.text(self,"拖动看另一面" if not keyboard else "Tab 选部件　空格动手",81,806,side,T.SOFT)

func _buttons()->Dictionary:
	if lock: return {"cancel":Rect2(1163,750,308,92)}
	if stage=="bid":
		var result:={}
		for i in 4: result["bid"+str(i)]=Rect2(56+293*i,750,287,92)
		result.cancel=Rect2(1234,750,298,92)
		return result
	if stage=="return": return {"cancel":Rect2(825,750,292,92),"leave":Rect2(1168,750,319,92)}
	if stage=="offer":
		var result:={"cancel":Rect2(825,750,292,92)}
		if s.day.cash>=Deal.bids(row)[chosen]: result.pay=Rect2(1148,750,355,92)
		return result
	var result:={"spin":Rect2(541,750,284,92),"return":Rect2(847,750,296,92)}
	if row.kind!="crate" or row.open: result.quote=Rect2(1172,750,307,92)
	if not T.hints:
		var width:=1444./result.size()
		for i in result.size(): result[result.keys()[i]]=Rect2(78+i*width,750,width,92)
	return result

func _label(key:String)->String:
	if key=="pay": return "出价  "+T.money(Deal.bids(row)[chosen])
	if key.begins_with("bid"):
		var n:=int(key.right(1))
		var topic:String=["照收","插头","喇叭","接收板"][n] if row.kind=="scrap_radio" else ["照收","小修","翻新","拆件"][n]
		return topic+"  "+T.money(Deal.bids(row)[n])
	return CAPTIONS.get(key,"")

func _position(key:String)->Vector2:
	if key=="film" and open:
		return OBJECT.position+eye.unproject_position(model.cover.to_global(Vector3(2.974,0,-.132)))-Vector2(0,lift*24.)
	return OBJECT.position+eye.unproject_position(model.to_global(model.fittings[key][0]))-Vector2(0,lift*24.)

func _visible_part(key:String)->bool:
	var normal:Vector3=model.fittings[key][2]
	if key=="lock" and row.open: return false
	return normal.is_zero_approx() or (model.basis*normal).z>.21

func _hit(at:Vector2)->String:
	var bar:=_buttons()
	for key in bar:
		if bar[key].has_point(at): return key
	if stage!="" or lock or not OBJECT.has_point(at): return ""
	var closest:=""
	var best:=1.0
	for key in model.fittings:
		if not _visible_part(key): continue
		var radius:float=model.fittings[key][1]*OBJECT.size.y/eye.size
		var distance:=at.distance_to(_position(key))/maxf(33.,radius)
		if distance<best:
			best=distance
			closest=key
	return closest if closest!="" else "drag"

func _focus(key:String)->void:
	hover=key
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if key not in ["","drag"] else (CURSOR_DRAG if key=="drag" else CURSOR_ARROW)
	accessibility_name=row.name+"　"+_label(key)
	accessibility_description="开价 %d G。%s"%[row.ask,message]
	queue_redraw()

func _change(step:int)->void:
	var choices:=[]
	if not lock and stage=="":
		for key in model.fittings:
			if _visible_part(key): choices.append(key)
	choices.append_array(_buttons().keys())
	var idx:=choices.find(hover)
	_focus(choices[posmod(idx+step if idx>=0 else 0,choices.size())])

func _turn(x:float,y:float)->void:
	yaw=fposmod(yaw+x+PI,TAU)-PI
	pitch=clampf(pitch+y,-.65,.681)
	model.rotation=Vector3(pitch,yaw,0)
	if hover in model.fittings and not _visible_part(hover): _focus("")
	queue_redraw()

func _freq()->float:
	return roundf((88.+tuning*20.)*10.)*.1

func _radio()->void:
	var sound:="silent"
	if not power: message="开关拨回去了。"
	elif row.fault=="plug" and timed<=0.: message="指示灯没亮。"
	elif row.fault=="speaker": message="灯亮了，喇叭里没一点声。"
	elif row.fault=="board" or absf(_freq()-93.6)>.23:
		sound="noise"
		message="只有沙沙声。" if row.fault!="plug" else "插头一动，突然响了。"
	else:
		sound="radio"
		message="两声报时，听到港务台了。"
	if sound!=audio_key:
		speaker.play_test(sound)
		audio_key=sound

func _raise_word(line:String)->void:
	if Deal.reveal(s,row):
		row=Deal.offer(s)
		message=line
		bounced=true

func _turn_wheel(key:String,amount:float)->void:
	var before:=tuning
	tuning=clampf(tuning+amount,0.,1.)
	match key:
		"dial": _radio()
		"wind":
			active=true
			message="发条咬上了。"
			if floori(before*15.)!=floori(tuning*15.): host.sound.cue("dial")
		"wick": message="芯子上有铜丝。" if row.extra else "灯芯刚拉出来就碎了。"
		"lens": message="镜片有道细裂。" if not row.extra else "镜圈里刻着照相馆的花押。"
	_focus(key)

func _part(key:String)->void:
	match key:
		"power":
			power=not power
			model.face.rotation.z=-.819 if power else .104
			host.sound.cue("dial")
			_radio()
		"contact":
			host.sound.cue("insert")
			if power and row.fault=="plug":
				timed=2.8
				_radio()
				if bounced: _raise_word("「还真能响！我得加九块。」")
				bounced=true
			else: message="插头有些松。" if row.fault=="plug" else "插头压得很紧。"
		"back": message="背盖没动过，螺纹齐整。" if row.extra else "螺钉边上有撬痕。"
		"dial","wind","wick","lens": _turn_wheel(key,.02 if key=="dial" else .24)
		"beat":
			message="表停了。" if not active else ("滴答声很匀。" if row.extra else "走几下又停了。")
			if active:
				host.sound.cue("dial")
				click_left=.34
				if not row.extra: active=false
		"gears":
			message="机芯上有船锚印，十七钻。" if row.extra else ("齿尖磨平，镀层也磨穿了。" if row.q<60 else "机芯发灰，齿尖还好。")
			if row.extra and active: _raise_word("「这表还走呢？得加九块。」")
		"snap":
			timed=.22
			host.sound.cue("latch")
			message="快门回弹很快。" if row.extra else "快门片卡了一下。"
		"film":
			open=not open
			message="暗盒扣回去了。" if not open else ("里面有张底片。" if row.extra else "暗盒是空的。")
			host.sound.cue("latch")
		"glass": message="灯罩上没裂纹。" if row.extra else "灯罩内侧有一层烟灰。"
		"seal": message="油塞很紧，没漏。" if row.q>=60 else "油塞边上渗出一滴油。"
		"stamp": message="铅封上的印子很清楚。" if row.extra else "铅封有两道压痕。"
		"weigh":
			message="轻，里面有金属轻响。" if row.extra else "一角坠手。"
			timed=.35
			host.sound.cue("insert")
		"lock":
			if not Deal.can_pick(s):
				message="得带上开锁针组。"
				return
			lock=Lock.new(s.draw_seed,row.visit,s.skills.rank("pick"),false,false)
			_focus("")
	_focus(hover)

func _select(key:String)->void:
	if closed or not is_visible_in_tree() or host.page!="antique": return
	if key in model.fittings:
		if _visible_part(key): _part(key)
		return
	if not key in _buttons(): return
	if key=="spin":
		_turn(PI,0.)
		_focus("")
		return
	interrupt()
	message=""
	match key:
		"cancel": back()
		"quote": stage="bid"
		"return": stage="return"
		"pay","leave":
			var pay:int=-1 if key=="leave" else Deal.bids(row)[chosen]
			var result:=Deal.settle(s,row,pay)
			if result in ["pass","bought","refused"]:
				closed=true
				finished.emit(result)
				return
			message=result
		_:
			if key.begins_with("bid"):
				chosen=int(key.right(1))
				stage="offer"
	_focus("cancel" if stage!="" else "")

func _process(dt:float)->void:
	if not row or closed or not is_visible_in_tree(): return
	var decay:=timed>0.
	timed=maxf(0.,timed-dt)
	if click_left>0.:
		click_left=maxf(0.,click_left-dt)
		if click_left==0.: host.sound.cue("dial")
	var moving:bool=pressed=="drag" or row.kind=="crate" and (pressed=="weigh" or timed>0.)
	var before:=lift
	lift=move_toward(lift,1. if moving and not T.reduced else 0.,dt*7.4)
	if before!=lift: queue_redraw()
	if decay and timed<=0. and row.kind=="scrap_radio":
		var prior:=message
		_radio()
		if row.raised and prior.begins_with("「"): message=prior
	if lock and lock.advance(dt,host.sound):
		if Deal.unlock(s,row):
			row=Deal.offer(s)
			open=true
			message="箱里是"+s.inv.info(Deal.content(row)).name+"。"
			host.sound.cue("unlock")
		lock=null
		_focus("")
	var lit:bool=power and (row.fault!="plug" or timed>0)
	model.motion(dt,lit if row.kind=="scrap_radio" else active,tuning,pressed=="contact" or timed>0.,open)
	if row.kind=="scrap_radio": model.face.rotation.z=-.814 if power else .104
	if lock or decay or active or not is_equal_approx(model.opened,1. if open else 0.): queue_redraw()

func _gui_input(event:InputEvent)->void:
	if closed or not row or not event is InputEventMouse: return
	point=event.position
	keyboard=false
	if event is InputEventMouseMotion:
		if lock and pressed=="pick":
			lock.point(point-CENTER)
			queue_redraw()
		elif pressed in ["dial","wind","wick","lens"]:
			_turn_wheel(pressed,(event.relative.x-event.relative.y)*.004)
		elif pressed=="drag" or (pressed in model.fittings and start.distance_to(point)>14.):
			pressed="drag"
			_turn(event.relative.x*.011,event.relative.y*.009)
		else: _focus(_hit(point))
		return
	if not event is InputEventMouseButton: return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		var key:=_hit(point)
		if key in ["dial","wind","wick","lens"]: _turn_wheel(key,.005 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.005)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		start=point
		pressed=_hit(point)
		_focus(pressed)
		if lock and pressed=="" and point.distance_to(CENTER)<292.:
			if point.distance_to(CENTER)>135.:
				pressed="pick"
				lock.point(point-CENTER)
			else:
				pressed="pressure"
				lock.pressure=true
	else:
		var was:=pressed
		pressed=""
		if lock: lock.relax()
		if was!="" and was==_hit(point) and start.distance_to(point)<14.: _select(was)
	queue_redraw()

func _input(event:InputEvent)->void:
	if not row or closed or not is_visible_in_tree() or not has_focus() or not event is InputEventKey: return
	var key:int=event.keycode
	if key not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB,KEY_SPACE,KEY_ENTER,KEY_Q,KEY_E]: return
	get_viewport().set_input_as_handled()
	keyboard=true
	if not event.pressed:
		if lock:
			if key in [KEY_ENTER,KEY_SPACE]: lock.relax()
			elif key in [KEY_LEFT,KEY_RIGHT]: lock.direction=0
		return
	if pressed!="" or event.echo and key not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: return
	var dir:=1 if key in [KEY_RIGHT,KEY_DOWN,KEY_E] else -1
	if lock and key in [KEY_LEFT,KEY_RIGHT]:
		lock.direction=dir
	elif lock and key in [KEY_SPACE,KEY_ENTER] and hover!="cancel":
		lock.pressure=true
	elif key==KEY_TAB: _change(-1 if event.shift_pressed else 1)
	elif key in [KEY_SPACE,KEY_ENTER]:
		if hover in ["","drag"]: _change(1)
		else: _select(hover)
	elif stage!="": _change(dir)
	elif not lock:
		if key in [KEY_Q,KEY_E]: _turn(PI,0.)
		elif hover in ["dial","wind","wick","lens"] and key in [KEY_LEFT,KEY_RIGHT]:
			_turn_wheel(hover,dir*.005)
		elif key in [KEY_LEFT,KEY_RIGHT]: _turn(dir*.17,0.)
		else: _turn(0.,dir*.085)
	queue_redraw()
