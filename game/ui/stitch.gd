extends Control
const Relative=preload("res://core/relative_time.gd")
## 在纸样原点与伞面坐标之间换算。键盘与鼠标共用剪口和线迹。
signal leave
const S = preload("res://shop/stitch.gd")
const Landed = preload("res://shop/landed_goods.gd")
const T = preload("res://ui/theme.gd")
const Icons = preload("res://ui/icons.gd")
const EXIT := Rect2(1374,20,184,62)
const TOOL := Rect2(1210,610,330,75)
const BACK := Rect2(1210,704,330,62)
const MODE := Rect2(1210,150,330,52)
const BIN := Vector2(1060,433)
const SNIP := Vector2(1017,572)
const PHASE := {"layout":"排纸样","cut":"裁片","pin":"夹边","sew":"送布","thread":"收线","turn":"翻面","ready":"验衣","staff":"定制台夜班"}
const STEEL := Color("bec3bc")
const BRASS := Color("e1bc75")
const LINEN := Color("d9ceae")
const TEAL := Color("3e7974")
const RED := Color("b05940")
const DARK := Color("14191b")
var s
var desk
var mode := 0
var row := 0
var selected := {}
var stock := {}
var armed := false
var at := Vector2.ZERO
var turn := 0
var message := ""
var mouse := Vector2(-99,-99)
var _drag := ""
var _offset := Vector2.ZERO
var _last := Vector2.ZERO
var _clip := 0
var _back := false
var _shear_heading := 0.0
var _cut_from := 0
var _seam_speed := 0.
var _last_feed := 0
var _slow := false
var _audio
var _beat := 0
var _cloth: Texture2D
var _staff := false
var _min := 1
var _max := 1
var _plan := {}
var _open := false

func setup(session) -> void:
	s=session
	desk=s.stitch
	size=Vector2(1600,900)
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	_open=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	_cloth=_weave()
	if not desk.job.is_empty():
		at=S._vec(desk.job.at)
		turn=int(desk.job.turn)
		armed=true
	for kind in S.MODES[0]+S.MODES[1]:
		stock[kind]=desk.available(s,kind,true)
		selected[kind]=0
	if not stock.oilskin.is_empty() and Landed.special_oilskin(s.inv.items[stock.oilskin[0].id]):
		selected.oilskin=-1
	if _inputs().size()<2 and not stock.oilskin.is_empty(): mode=1
	if DisplayServer.get_name()!="headless":
		_audio=AudioStreamPlayer.new()
		add_child(_audio)
		_audio.bus=&"HarborMotion"
		_audio.max_polyphony=3
		_audio.volume_db=-11.0
	queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_cancel()

func _cancel() -> void:
	_drag=""
	_slow=false
	_seam_speed=0.
	queue_redraw()

func _exit() -> void:
	_cancel()
	_open=false
	leave.emit()

func _phase() -> String:
	if _staff: return "staff"
	if not desk: return ""
	if desk.job.is_empty() and armed: return "cut"
	return desk.phase()

func _inputs() -> Array:
	if not desk.job.is_empty(): return desk.job.inputs
	var inputs := []
	for kind in S.MODES[mode]:
		if not stock[kind].is_empty() and selected[kind]>=0: inputs.append(stock[kind][selected[kind]])
	return inputs

func _first() -> Dictionary:
	if not desk.job.is_empty(): return desk.job.inputs[0]
	if _staff: return {"kind":"oilskin","id":"P00000"}
	var kind: String=S.MODES[mode][0]
	if stock[kind].is_empty() or selected[kind]<0: return {"kind":"oilskin","id":"P00000"}
	return stock[kind][selected[kind]]

func _pocket() -> Vector2:
	return Vector2(74,99) if desk.job.is_empty() else S._vec(desk.job.pocket)

func _arm() -> void:
	if mode==1 and selected.oilskin<0: message="要用蓝印油布，先选中它。"; return
	if _inputs().size()!=S.MODES[mode].size(): message="凑齐台边的用料再开裁"; return
	if not S.fits(at,turn): message="纸样超出布边"; return
	message=S.Workshop._check_time(s.day)
	if message=="": armed=true; _fx(0)

func _key_edge() -> int:
	if desk.job.is_empty(): return _cut_from
	var i: int=desk.job.cut.find(false,_cut_from)
	if i<0: i=desk.job.cut.find(false)
	return maxi(0,i)

func _next_corner() -> void:
	var i:=_key_edge()
	_cut_from=0
	for end in desk.corners:
		if end<=i or end>=desk.cut_line.size()-1: continue
		_cut_from=end
		break

func _shear_key(dir: Vector2) -> void:
	var i:=_key_edge()
	var axis: Vector2=(desk.cut_line[i+1]-desk.cut_line[i]).rotated(TAU*turn/24.)
	if dir!=Vector2.ZERO and dir.dot(axis.normalized())<.55:
		message="按剪口朝向走剪"
		return
	var last:=i+10
	for end in desk.corners:
		if end>i: last=mini(end,last); break
	_cut_part(range(i,last))

func _move_pattern(pos: Vector2) -> void:
	# 即便纸样稍偏出伞面，也别让纸边遮住台外的操作区。
	var low:=Vector2(-260,-110)
	var high:=-low
	for point: Vector2 in S.OUTLINE:
		var v:=point.rotated(TAU*turn/24.)
		low=low.max(Vector2(-521,-321)-v)
		high=high.min(Vector2(521,321)-v)
	at=pos.round().clamp(low.ceil(),high.floor())

func _rotate(n: int) -> void:
	turn=posmod(turn+n,24)
	_move_pattern(at)
	_fx(0)

func _select(n: int) -> void:
	if row==0:
		mode=posmod(mode+n,S.MODES.size())
	else:
		var kind: String=S.MODES[mode][row-1]
		if selected[kind]<0: selected[kind]=0 if n>0 else stock[kind].size()-1
		elif not stock[kind].is_empty(): selected[kind]=posmod(selected[kind]+n,stock[kind].size())

func _cut_part(edges: Array) -> void:
	if edges.is_empty(): return
	message=desk.cut(s,_inputs(),at,turn,edges)
	if message!="": _cancel(); return
	if _phase()=="pin": _drag=""; _fx(0)
	else: _fx(1)

func _cut_motion(a: Vector2,b: Vector2) -> void:
	if a.distance_to(b)<0.25: return
	_shear_heading=lerp_angle(_shear_heading,(b-a).angle(),minf(1.,a.distance_to(b)/8.))
	var inv:=S.transform(at,turn).affine_inverse()
	a=inv*(a-S.CENTER)
	b=inv*(b-S.CENTER)
	var edges: Array=[]
	var path: PackedVector2Array=desk.cut_line
	# 只剪过剪刃扫到的线段，跨过整片布不会自动补齐两端之间的口子。
	for i in range(path.size()-1):
		if not desk.job.is_empty() and desk.job.cut[i]: continue
		var first:=path[i]
		var last:=path[i+1]
		if Geometry2D.get_closest_point_to_segment(first,a,b).distance_to(first)>16: continue
		if Geometry2D.get_closest_point_to_segment(last,a,b).distance_to(last)>16: continue
		edges.append(i)
	_cut_part(edges)

func _clip_at(n: int) -> Vector2:
	return S.CENTER+S.CLAMPS[n]

func _toggle_clip(n: int) -> void:
	desk.clip(n)
	_fx(2)
	if _phase()!="pin": _drag=""; return
	for i in 3:
		if not (int(desk.job.clips)&(1<<i)): _clip=i; return

func _index() -> int:
	var index: int=desk.job.seam.size()
	return index+1 if index==desk.break_at else index

func _needle() -> Vector2:
	return S.CENTER+desk.track[_index()]

func _feed_key(direction: Vector2) -> void:
	var i:=_index()
	var target: Vector2=desk.track[i+1]-desk.track[i]
	if direction.dot(target.normalized())<0.55:
		message="顺着白线送布"
		return
	# 每次踏下送一截布，在拐角自动松脚。
	for n in (3 if _slow else 8):
		desk.feed(0)
		if _index() in desk.bends or _index()==desk.break_at+1 or _phase()!="sew": break
	_fx(3)

func _sew_motion(a: Vector2,b: Vector2,velocity: Vector2) -> void:
	if a.distance_to(b)<0.5: return
	# 脚踏减速，转弯时更容易沿着线迹走过。
	var now := Time.get_ticks_msec()
	var elapsed := now-_last_feed
	if elapsed>140: _seam_speed=0.
	var speed := velocity.length()
	if speed<=0. and elapsed>0 and elapsed<=80 and a.distance_to(b)<80.:
		speed=a.distance_to(b)*1000./elapsed
	_seam_speed=minf(speed,1200.)*(.35 if _slow else 1.)
	_last_feed=now
	# 送布方向取决于压脚下的布，快踩时转角会偏出粉线。反向或停在原地不走针。
	while _phase()=="sew":
		var i:=_index()
		var start:=_needle()
		var target: Vector2=S.CENTER+desk.track[i+1]
		var axis: Vector2=(target-start).normalized()
		var tolerance := 10 if i+1 in desk.bends else 3
		if (b-a).dot(axis)<=0 or (b-target).dot(axis)<-tolerance: break
		var hit:=Geometry2D.get_closest_point_to_segment(target,a,b)
		var drift: float=(hit-target).dot(axis.orthogonal())
		if hit.distance_to(target)>38: break
		var loose:=roundi(signf(drift)*maxf(0,absf(drift)-12)*0.33)
		if i+1 in desk.bends and _seam_speed>650: loose+=5
		desk.feed(loose)
		_fx(3)
		if _phase()!="sew" or _index()==desk.break_at+1: _drag=""; break

func _staff_toggle() -> void:
	if desk.sample.is_empty() or not desk.job.is_empty(): return
	_staff=not _staff
	if _staff:
		_plan=desk.batch(s,S.LIMITS[_min],S.COSTS[_max])
		row=0

func _staff_edit(n: int) -> void:
	if row==0: _min=posmod(_min+n,S.LIMITS.size())
	else: _max=posmod(_max+n,S.COSTS.size())
	_plan=desk.batch(s,S.LIMITS[_min],S.COSTS[_max])

func _submit() -> void:
	if not desk.orders.is_empty():
		if desk.orders[0].day>=s.day.day: return
		message=desk.dawn(s)
	elif _plan.error!="": return
	else: message=desk.commission(s,S.LIMITS[_min],S.COSTS[_max],_plan)
	if message=="": _exit()

func _done() -> void:
	message=desk.collect(s)
	if message=="": _exit()

func _escape() -> void:
	if _staff: _staff_toggle()
	elif _phase()=="cut" and desk.job.is_empty(): armed=false
	else: _exit()

func _key(event: InputEventKey) -> void:
	var code:=event.keycode
	if code==KEY_SHIFT: _slow=event.pressed; return
	if not event.pressed: return
	var dir:=Vector2.ZERO
	match code:
		KEY_LEFT,KEY_A: dir=Vector2.LEFT
		KEY_UP,KEY_W: dir=Vector2.UP
		KEY_RIGHT,KEY_D: dir=Vector2.RIGHT
		KEY_DOWN,KEY_S: dir=Vector2.DOWN
	if event.echo and (dir==Vector2.ZERO or _phase() not in ["layout","pin","sew"]): return
	message=""
	var ok:=code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
	if code==KEY_ESCAPE: _escape(); return
	match _phase():
		"staff":
			if code==KEY_N: _staff_toggle()
			elif ok: _submit()
			elif desk.orders.is_empty():
				if code in [KEY_TAB,KEY_UP,KEY_DOWN]: row=1-row
				elif dir.x!=0: _staff_edit(int(dir.x))
		"layout":
			if ok or code==KEY_C: _arm()
			elif code==KEY_N: _staff_toggle()
			elif code==KEY_TAB: row=posmod(row+1,1+S.MODES[mode].size())
			elif code in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]: _select(-1 if code==KEY_BRACKETLEFT else 1)
			elif code in [KEY_Q,KEY_R]: _rotate(-1 if code==KEY_Q else 1)
			elif dir!=Vector2.ZERO: _move_pattern(at+dir*(2 if event.shift_pressed else 12))
		"cut":
			if code==KEY_TAB: _next_corner()
			elif dir!=Vector2.ZERO or code in [KEY_SPACE,KEY_C]: _shear_key(dir)
		"pin":
			if dir!=Vector2.ZERO:
				var pos:=_pocket()+dir*(2 if event.shift_pressed else 10)
				if absf(pos.x)<65 and absf(_pocket().x)==65: pos.x=65*dir.x
				desk.place_pocket(pos)
			elif code==KEY_TAB: _clip=posmod(_clip+1,3)
			elif code==KEY_SPACE or ok: _toggle_clip(_clip)
			elif code==KEY_BACKSPACE:
				for i in 3:
					if int(desk.job.clips)&(1<<i): _toggle_clip(i)
		"sew","thread":
			if code==KEY_BACKSPACE: desk.unpick()
			elif _phase()=="thread" and dir.x>0: desk.lock_thread(); _fx(1)
			elif _phase()=="sew" and dir!=Vector2.ZERO: _feed_key(dir)
		"turn":
			if dir.y<0 or code==KEY_F: desk.flip(); _fx(0)
		"ready":
			if code==KEY_F: _back=not _back
			elif ok: _done()

func _down() -> void:
	message=""
	_last=mouse
	if EXIT.has_point(mouse): _exit(); return
	match _phase():
		"layout":
			if TOOL.has_point(mouse) or mouse.distance_to(Vector2(1033,688))<80: _arm()
			elif MODE.has_point(mouse): row=0; _select(1)
			elif BACK.has_point(mouse): _staff_toggle()
			elif mouse.x>=1210:
				for i in S.MODES[mode].size():
					if Rect2(1200,211+i*68,350,62).has_point(mouse):
						row=i+1
						_select(-1 if mouse.x<1340 else 1)
			elif Geometry2D.is_point_in_polygon(mouse-S.CENTER,S.transform(at,turn)*PackedVector2Array(S.OUTLINE)):
				_drag="pattern"; _offset=at-mouse
		"staff":
			if TOOL.has_point(mouse): _submit()
			elif BACK.has_point(mouse): _staff_toggle()
			elif desk.orders.is_empty():
				for n in 2:
					if Rect2(1200,206+n*58,350,58).has_point(mouse):
						row=n
						_staff_edit(-1 if mouse.x<1350 else 1)
		"cut":
			if BACK.has_point(mouse) and desk.job.is_empty(): armed=false
			else:
				_drag="scissors"
				var path: PackedVector2Array=desk.cut_line
				var i:=_key_edge()
				_shear_heading=(path[i+1]-path[i]).angle()+turn*TAU/24.
		"pin":
			if mouse.distance_to(BIN)<85: _drag="clip"
			elif BACK.has_point(mouse):
				for n in 3:
					if int(desk.job.clips)&(1<<n): _toggle_clip(n)
			elif (mouse-S.CENTER-_pocket()).length()<74 and desk.job.clips==0:
				_drag="pocket"; _offset=_pocket()-mouse
			else:
				for i in 3:
					if _clip_at(i).distance_to(mouse)<40 and int(desk.job.clips)&(1<<i):
						_toggle_clip(i)
						_drag="clip"
						break
		"sew","thread":
			if BACK.has_point(mouse): desk.unpick()
			elif _needle().distance_to(mouse)<56: _drag="sew" if _phase()=="sew" else "thread"
		"turn":
			if (mouse-S.CENTER).y>156 and absf((mouse-S.CENTER).x)<190: _drag="turn"
		"ready":
			if TOOL.has_point(mouse): _done()
			elif BACK.has_point(mouse): _back=not _back

func _move(velocity: Vector2) -> void:
	match _drag:
		"pattern": _move_pattern(mouse+_offset)
		"scissors": _cut_motion(_last,mouse)
		"pocket": desk.place_pocket(mouse+_offset)
		"sew": _sew_motion(_last,mouse,velocity)
		"thread":
			if mouse.distance_to(SNIP)<64: desk.lock_thread(); _drag=""; _fx(1)
		"turn":
			if mouse.y<S.CENTER.y-70: desk.flip(); _drag=""; _fx(0)
	_last=mouse

func _up() -> void:
	if _drag=="clip":
		for i in 3:
			if _clip_at(i).distance_to(mouse)<50:
				if not (int(desk.job.clips)&(1<<i)): _toggle_clip(i)
				break
	_drag=""
	_seam_speed=0.

func handle(event: InputEvent) -> void:
	if not _open: return
	if event is InputEventKey:
		_key(event)
	elif event is InputEventMouseMotion:
		mouse=event.position
		_move(event.velocity)
	elif event is InputEventMouseButton:
		mouse=event.position
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: _down()
			else: _up()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and _phase()=="layout":
			_rotate(-1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else 1)
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			_slow=event.pressed
			if event.pressed and _phase()=="layout": _rotate(1)
	queue_redraw()


## 短促独立的摩擦、剪刃、木夹与针脚声，服从动作音量。
static var _sounds := {}
func _fx(kind: int) -> void:
	if not _audio: return
	var now := Time.get_ticks_msec()
	if now-_beat<64: return
	_beat=now
	if not _sounds.has(kind):
		var rng:=RandomNumberGenerator.new()
		rng.seed=kind+501
		var duration: float=[0.21,0.095,0.087,0.066][kind]
		var size_bytes:=int(16000*duration)
		var bytes:=PackedByteArray()
		bytes.resize(2*size_bytes)
		var noise:=0.0
		for n in size_bytes:
			var t:=n/16000.
			var r:=rng.randf_range(-1.,1.)
			noise=lerpf(noise,r,0.43)
			var z:=0.0
			match kind:
				0: z=sin(PI*t/duration)*noise*(0.3+pow(sin(t*27),2)*0.5)
				1: z=sin(PI*t/duration)*r*0.20+sin(4900*t)*exp(-absf(t-0.07)*220)*0.6
				2: z=(sin(1600*t)+0.5*sin(t*3900)+noise)*exp(-64*t)*0.6
				3: z=(0.5*sin(900*t)+noise)*(exp(-95*t)+0.6*exp(-105*absf(t-0.031)))
			bytes.encode_s16(n*2,int(clampf(z,-1,1)*30000))
		var wav:=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=16000
		wav.data=bytes
		_sounds[kind]=wav
	if _audio.stream!=_sounds[kind]: _audio.stream=_sounds[kind]
	_audio.pitch_scale=1.0+0.06*sin(float(now)*0.017)
	_audio.play()

static var _loom: Texture2D
static func _weave() -> Texture2D:
	if _loom: return _loom
	var img:=Image.create(256,256,false,Image.FORMAT_RGB8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=301
	for y in 256:
		var grain:=rng.randf_range(-0.03,0.02)
		for x in 256:
			var twill: float=[0.15,0.04,0.,0.06][(x+int(y/2.))%4]
			var v:=clampf(0.89+grain-twill+0.04*(y%2)+rng.randf_range(-0.11,0.11),0.,1.)
			img.set_pixel(x,y,Color(v,v,v))
	_loom=ImageTexture.create_from_image(img)
	return _loom

func _line(a: Vector2,b: Vector2,c: Color,w:=1.5) -> void:
	draw_line(a,b,c,w,true)

func _fabric(poly: PackedVector2Array, c: Color) -> void:
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	for pt in poly:
		uv.append(pt/256)
		colors.append(c.lightened(0.02+0.02*sin(pt.x*.2)))
	draw_polygon(poly,colors,uv,_cloth)

func _loop(poly: PackedVector2Array, c: Color, w: float) -> void:
	draw_polyline(poly,c,w,true)
	if poly[0]!=poly[-1]: _line(poly[-1],poly[0],c,w)

func _text(value: String,x: float,y: float,sz:=22,c:=T.PAPER,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	T.text(self,value,x,y,T.px(sz),c,width,align)

func _button(rect: Rect2,title: String,active:=false) -> void:
	var parts:=title.split("    ",false,1)
	T.tool(self,rect,parts[0],parts[1] if parts.size()>1 else "",active,rect.has_point(mouse))

func _embroidery(p: Vector2,angle: float) -> void:
	draw_set_transform(p,angle)
	draw_circle(Vector2.ZERO,33,Color("1c393e"))
	draw_arc(Vector2.ZERO,30,0,TAU,56,BRASS,2,true)
	for j in 20:
		draw_arc(Vector2.ZERO,26,j*TAU/20.,j*TAU/20.+.21,3,LINEN,1.7,true)
	draw_circle(Vector2(0,-14),4,BRASS,false,2.4,true)
	_line(Vector2(0,-10),Vector2(0,15),BRASS,3)
	_line(Vector2(-10,-4),Vector2(10,-4),BRASS,3)
	draw_arc(Vector2(0,-2),17,.4,PI-.4,24,BRASS,3,true)
	for side in [-1,1]:
		_line(Vector2(side*16,5),Vector2(side*9,8),BRASS,3)
	draw_set_transform(Vector2.ZERO,0)

func _rip(p: Vector2) -> void:
	var tear := PackedVector2Array([Vector2(-18,-7),Vector2(-8,-6),Vector2(-3,-3),Vector2(3,-6),Vector2(12,-4),Vector2(18,3),Vector2(3,5),Vector2(-1,4),Vector2(-9,8),Vector2(-12,3)])
	draw_set_transform(p,.25)
	draw_colored_polygon(tear,DARK)
	_loop(tear,Color("c9b596"),1.65)
	for k in 10:
		_line(tear[k],tear[k]*1.44,Color("ceb78e"),1.25)
	_line(Vector2(-12,4),Vector2(7,-2),Color("e8e6dcaf"),1.1)
	_line(Vector2(-5,-5),Vector2(8,5),Color("e8e6dcaf"),.8)
	draw_set_transform(Vector2.ZERO,0)

func _shears(p: Vector2,angle: float,scale_v: float) -> void:
	draw_set_transform(p,angle,Vector2.ONE*scale_v)
	for side in [1,-1]:
		var arm: Vector2=Vector2(-62,side*20)
		_line(Vector2.ZERO,arm,DARK,12)
		_line(Vector2.ZERO,arm,BRASS,8)
		draw_arc(arm,17,0,TAU,36,Color("281611"),11,true)
		draw_arc(arm,17,0,TAU,36,Color("a97b41"),8,true)
		draw_arc(arm,19,3.2,6.,24,BRASS,2,true)
		var blade:=PackedVector2Array([Vector2(-8,-8*side),Vector2(7,8*side),Vector2(101,20*side),Vector2(67,8*side)])
		draw_colored_polygon(blade,STEEL.darkened(.2 if side==1 else 0.))
		_line(Vector2(7,8*side),Vector2(101,20*side),Color("fffbdb"),2)
	draw_circle(Vector2.ZERO,8,Color("59412f"))
	draw_circle(Vector2.ZERO,6,BRASS)
	_line(Vector2(-4,2),Vector2(4,-2),DARK,2)
	draw_set_transform(Vector2.ZERO,0)

func _pin(p: Vector2,angle: float) -> void:
	draw_set_transform(p,angle)
	draw_style_box(T.box(Color("12151aad"),Color.TRANSPARENT,0,3),Rect2(-9,-27,26,69))
	draw_style_box(T.box(Color("c49b63"),Color("583f2f"),1,3),Rect2(-12,-34,24,68))
	draw_rect(Rect2(-9,-31,4,61),Color("ebc988"))
	draw_rect(Rect2(-12,-10,24,10),RED)
	for n in range(-3,4): _line(Vector2(-15,n*2+9),Vector2(15,n*2+9),STEEL.darkened((n%2)*.28+.2),1.8)
	_line(Vector2(7,12),Vector2(7,-22),Color("686762"),3)
	draw_set_transform(Vector2.ZERO,0)

func _foot_at(p: Vector2) -> void:
	draw_set_transform(p,0.)
	var y: float=3.*sin(_beat*0.012)
	draw_style_box(T.box(Color("11111266"),Color.TRANSPARENT,0,5),Rect2(-19,-48,48,87))
	var steel:=PackedVector2Array([Vector2(-22,-27),Vector2(-13,-34),Vector2(14,-34),Vector2(22,-27),Vector2(22,23),Vector2(6,23),Vector2(6,-12),Vector2(-6,-12),Vector2(-6,23),Vector2(-22,23)])
	draw_colored_polygon(steel,Color("959c9c"))
	_loop(steel,Color("454c4d"),2.)
	for side in [-1,1]:
		_line(Vector2(14*side,-21),Vector2(14*side,18),Color("ddd9c9"),5)
		_line(Vector2(7*side,20),Vector2(21*side,20),Color("d5dfde"),3)
	draw_rect(Rect2(-10,-106,20,84),Color("424c52"))
	draw_rect(Rect2(-7,-106,6,84),STEEL)
	draw_style_box(T.box(Color("373d41"),STEEL,2,4),Rect2(-17,-113,34,28))
	draw_circle(Vector2(0,-98),7,BRASS)
	_line(Vector2(-4,-95),Vector2(4,-101),DARK,2)
	_line(Vector2(0,-77+y),Vector2(0,y),Color("edeae3"),3)
	draw_circle(Vector2.ZERO,3,BRASS)
	draw_set_transform(Vector2.ZERO,0)

func _desk() -> void:
	draw_rect(Rect2(0,0,1600,900),Color("121619"))
	draw_rect(Rect2(0,99,1170,675),Color("463328"))
	draw_texture_rect(_cloth,Rect2(0,99,1170,675),true,Color("49382b2e"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=375
	for n in 87:
		var y:=rng.randf_range(100,770)
		var x:=rng.randf_range(0,900)
		_line(Vector2(x,y),Vector2(x+200,y+2),Color("c9a7910c"),rng.randf_range(1,4))
	var mat:=Rect2(68,111,1077,652)
	draw_style_box(T.box(Color("253637"),Color("172724"),3,6),mat)
	for n in range(1,36): _line(Vector2(67+30*n,113),Vector2(67+30*n,761),Color("e9dbc21f"),1)
	for n in range(1,22): _line(Vector2(69,111+30*n),Vector2(1142,111+30*n),Color("e9dbc21f"),1)
	draw_style_box(T.box(Color("b79868"),Color("563c25"),2,4),Rect2(16,117,40,637))
	for n in 101:
		var length:=21 if n%5==0 else 10
		_line(Vector2(54-length,134+6*n),Vector2(54,134+6*n),Color("583c28"),1.8)
		if n%10==0: draw_string(T.FONT,Vector2(20,138+6*n),str(n/10),0,-1,13,DARK)

func _canvas_sheet(sheet: Dictionary) -> void:
	var start:=S.CENTER+S.CLOTH.position
	var area:=Rect2(start,S.CLOTH.size)
	var edges:=PackedVector2Array([start+Vector2(0,4),start+Vector2(285,2),start+Vector2(727,10),start+Vector2(981,0),start+Vector2(984,315),area.end-Vector2(6,4),area.end-Vector2(391,6),area.end-Vector2(696,2),area.end-Vector2(978,0),start+Vector2(9,436)])
	_fabric(edges,Color("457f78") if _first().kind=="umbrella" else Color("8f784e"))
	_loop(edges,Color("93afa3"),1.7)
	for j in 6:
		var a:=start+Vector2(122+147*j,8)
		var b:=start+Vector2(16+186*j,615)
		var fold:=PackedVector2Array([a-Vector2(7,0),a+Vector2(53,0),b+Vector2(24,0),b])
		draw_polygon(fold,PackedColorArray([Color("17201f60"),Color("ccb59300"),Color("41291300"),Color("23141238")]))
		_line(a,b,Color("caced07a"),1.8)
		draw_dashed_line(a+Vector2(5,0),b+Vector2(5,0),Color("aec7b099"),1.6,5)
	for i in [16,611]:
		draw_dashed_line(start+Vector2(20,i),start+Vector2(965,i),Color("ccbc9a"),1.7,6)
	if sheet.scrap.has_area() and not desk.job.is_empty():
		draw_rect(Rect2(S.CENTER+sheet.scrap.position,sheet.scrap.size),Color("c6d8c524"))

func _layout(sheet: Dictionary) -> void:
	var base:String=S.MODES[mode][0]
	if _staff or not desk.job.is_empty() or (not stock[base].is_empty() and selected[base]>=0): _canvas_sheet(sheet)
	var xf:=S.transform(S.CENTER+at,turn)
	if _staff: xf=S.transform(S.CENTER+S._vec(desk.sample.at),int(desk.sample.turn))
	var paper:=xf*PackedVector2Array(S.OUTLINE)
	draw_polyline(paper,Color("0711116b"),11,true)
	var tint:=Color("dab88690") if S.fits(at,turn) else Color("ce7568b1")
	_fabric(paper,tint)
	_loop(paper,LINEN,2.0)
	var seam:=xf*PackedVector2Array(S.SEAM)
	for j in range(1,seam.size()): draw_dashed_line(seam[j-1],seam[j],Color("684d38"),2,7)
	_line(xf*Vector2(0,-178),xf*Vector2(0,220),Color("674938a4"),2)
	for j in 5:
		var pos:=xf*Vector2(-14,-112+60*j)
		draw_circle(pos,5,Color("614731"),false,2)
	for n in [-1,1]:
		_line(xf*Vector2(n*64,-218),xf*Vector2(n*85,-146),Color("614731"),1.6)
		_line(xf*Vector2(n*85,-146),xf*Vector2(0,-178),Color("614731"),1.6)
	if _first().kind=="umbrella":
		_embroidery(S.CENTER+S.BADGE,0)
		for hole in S.holes(_first().id): _rip(S.CENTER+hole)
	if _phase()=="cut":
		var path: PackedVector2Array=xf*desk.cut_line
		if not desk.job.is_empty():
			for i in desk.job.cut.size():
				if desk.job.cut[i]:
					_line(path[i],path[i+1],Color("101e20"),6)
					var normal: Vector2=(path[i+1]-path[i]).normalized().orthogonal()
					_line(path[i]+normal*3,path[i+1]+normal*3,Color("e4d4a5"),1.4)
		var i:=_key_edge()
		var loc:=path[i]
		draw_circle(loc,14,BRASS,false,2.5,true)
		var rad: float=(path[i+1]-path[i]).angle()
		if _drag=="scissors": _shears(mouse-Vector2.RIGHT.rotated(_shear_heading)*23,_shear_heading,.56)
		else: _shears(loc-Vector2.RIGHT.rotated(rad)*24,rad,.78)
	else:
		_shears(Vector2(1033,688),-1.98,.95)
		var grip:=xf*Vector2(33,-16)
		for x in [-10,0,10]:
			for y in [-6,6]: draw_circle(grip+Vector2(x,y),2.7,Color("5c422cc7"))


func _spool(pos: Vector2,c: Color,angle: float) -> void:
	draw_set_transform(pos,angle)
	draw_style_box(T.box(Color("12161565"),Color.TRANSPARENT,0,12),Rect2(-34,-46,86,127))
	draw_rect(Rect2(-29,-49,58,98),Color("b9813b"))
	for side in [-1,1]:
		draw_style_box(T.box(Color("c69966"),Color("36241d"),2,5),Rect2(-42,side*54-8,84,16))
		_line(Vector2(-37,side*54-5),Vector2(37,side*54-5),LINEN,2)
	draw_rect(Rect2(-37,-45,74,90),c.darkened(.3))
	for i in range(-21,22):
		_line(Vector2(-36,2*i),Vector2(35,2*i+sin(i*1.7)*4),c.darkened(.1*sin(i*16.)),1.4)
	for n in [1,-1]:
		_line(Vector2(n*31,-44),Vector2(n*31,44),Color("24130956"),11.)
	_line(Vector2(-10,-45),Vector2(-10,45),Color("f6e5bf2e"),14.)
	draw_set_transform(Vector2.ZERO,0)

func _garment(sheet: Dictionary,phase: String) -> void:
	var face_out: bool=phase=="ready" and not _back
	_spool(Vector2(215,217),Color("a0563b"),-.31)
	_spool(Vector2(170,343),Color("598481"),-.38)
	_spool(Vector2(974,237),LINEN,.16)
	var pattern:=PackedVector2Array(S.OUTLINE)
	var tint:=Color("467f79") if _first().kind=="umbrella" else Color("96794b")
	var center:=S.CENTER
	var outside:=Transform2D(0.,center)*pattern
	draw_polyline(outside,Color("060a0a3d"),20,true)
	_fabric(outside,tint if face_out else tint.lightened(.16))
	_loop(outside,Color("374139"),4.5)
	for side in [-1,1]:
		var sign_v:=Vector2(side,1)
		var lapel:=PackedVector2Array([center+Vector2(64,-218)*sign_v,center+Vector2(105,-204)*sign_v,center+Vector2(79,-126)*sign_v,center+Vector2(0,-178)])
		draw_colored_polygon(lapel,tint.darkened(.37))
		_loop(lapel,Color("afbf9d"),1.4)
		var sleeve:=PackedVector2Array([center+Vector2(202,52)*sign_v,center+Vector2(278,18)*sign_v,center+Vector2(264,-14)*sign_v,center+Vector2(185,23)*sign_v])
		draw_colored_polygon(sleeve,tint.darkened(.36))
		draw_dashed_line(sleeve[2],sleeve[3],LINEN,1.7,6)
		var fold:=PackedVector2Array([center+Vector2(155,218)*sign_v,center+Vector2(115,218)*sign_v,center+Vector2(134,-63)*sign_v])
		draw_polygon(fold,PackedColorArray([Color("091d2c07"),Color("eff9e008"),Color("082731af")]))
	draw_rect(Rect2(center+Vector2(-15,-178),Vector2(29,395)),tint.darkened(.25))
	_line(center+Vector2(-15,-178),center+Vector2(-15,218),Color("dbdbbc99"),2.5)
	for n in 6:
		var at_button:=center+Vector2(0,-122+n*57)
		draw_circle(at_button,8,Color("223730"))
		draw_circle(at_button,5.5,BRASS if face_out else Color("b6ccbc"))
		draw_circle(at_button-Vector2(1,1),2.5,Color("392c22"))
	if sheet.crest: _embroidery(center+sheet.badge,-TAU*turn/24.)
	for h in sheet.rips+sheet.patched: _rip(center+h)
	var pocket:=center+_pocket()
	if not _back:
		var pocket_poly:=S.pocket_shape(pocket)
		_fabric(pocket_poly,Color("416076") if sheet.patched.is_empty() else Color("974735"))
		_loop(pocket_poly,Color("192e37"),2)
		draw_rect(Rect2(pocket+Vector2(-49,-55),Vector2(98,13)),Color("13293380"))
		draw_dashed_line(pocket+Vector2(-44,-43),pocket+Vector2(44,-43),LINEN,1.4,5)
		draw_rect(Rect2(pocket+Vector2(18,-40),Vector2(21,13)),Color("d0bb87"))
	if phase=="pin":
		if int(desk.job.clips)==0:
			for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				_line(pocket,pocket+20*d,LINEN,2)
				_line(pocket+d*20,pocket+d*14-d.orthogonal()*6,LINEN,2)
				_line(pocket+d*20,pocket+d*14+d.orthogonal()*6,LINEN,2)
		draw_circle(BIN,77,Color("121816"))
		draw_circle(BIN,71,Color("777a6b"),false,7,true)
		for i in 3:
			var p:=_clip_at(i)
			if int(desk.job.clips)&(1<<i): _pin(p,[.6,0.,-.6][i]); continue
			draw_circle(p,24,Color("121b1b9a"))
			draw_arc(p,24,0,TAU,32,BRASS if i==_clip else T.PAPER,3,true)
			draw_circle(p,5,BRASS)
			_pin(BIN+Vector2((i-1)*29,(i-1)*6),-.35+.22*i)
		if _drag=="clip": _pin(mouse,.15)
		return
	var path: PackedVector2Array=desk.track
	var prev:=center+path[0]
	for i in range(path.size()-1):
		var next:=center+path[i+1]
		if i==desk.break_at: prev=next; continue
		var axis: Vector2=(path[i+1]-path[i]).normalized()
		if i<desk.job.seam.size():
			var err: int=desk.job.seam[i]
			next+=axis.orthogonal()*err
			_line(prev+axis,next-axis,Color("332e28"),3.3)
			_line(prev+axis-Vector2.ONE,next-axis-Vector2.ONE,LINEN if err==0 else T.RUST,1.9)
		elif phase=="sew":
			_line(prev,next,Color("dce6de7b"),2.)
		prev=next
	match phase:
		"sew":
			var current:=_needle()
			var thread:=Curve2D.new()
			thread.add_point(Vector2(950,210),Vector2.ZERO,Vector2(-178,-90))
			thread.add_point(current+Vector2(0,-95),Vector2(115,-82),Vector2.ZERO)
			draw_polyline(thread.get_baked_points(),Color("ded5bb99"),1.4,true)
			var axis: Vector2=(path[_index()+1]-path[_index()]).normalized()
			var tip:=current+axis*66.
			_line(current,tip,BRASS,3)
			_line(tip,tip-axis*11+axis.orthogonal()*10,BRASS,3)
			_line(tip,tip-axis*11-axis.orthogonal()*10,BRASS,3)
			_foot_at(current)
			var tilt:=_seam_speed/1200.
			draw_set_transform(Vector2(1030,604),-.18)
			draw_style_box(T.box(Color("141c20"),Color("6d786e"),3,10),Rect2(-51,-81,102,164))
			var pedal:=Rect2(-43,-68-tilt*7,86,126+tilt*13)
			draw_style_box(T.box(Color("4b5552"),STEEL,1,7),pedal)
			for n in 9:
				var y:=pedal.position.y+15+n*(12+tilt)
				_line(Vector2(-27,y),Vector2(27,y),Color("202829"),5)
			draw_set_transform(Vector2.ZERO,0)
		"thread":
			var end: Vector2=mouse if _drag=="thread" else _needle()+Vector2(24,26)
			_line(_needle(),end,BRASS,3)
			draw_circle(end,10,BRASS,false,2,true)
			_shears(SNIP+Vector2(38,-5),PI*.96,1.)
		"turn":
			var y:=clampf(mouse.y-center.y,-70,206) if _drag=="turn" else 180.
			var line:=center.y+y
			var hem:=PackedVector2Array([Vector2(447,line),Vector2(758,line),Vector2(735,maxf(line+10,center.y+220-(180-y)*.5)),Vector2(467,maxf(line+10,center.y+220-(180-y)*.5))])
			_fabric(hem,tint.darkened(.15))
			_line(hem[0],hem[1],BRASS,3.)
			draw_dashed_line(hem[0]+Vector2(0,9),hem[1]+Vector2(0,9),LINEN,1.5,6.)
		"ready":
			_text("正面" if face_out else "里侧",535,715,21,LINEN,140,HORIZONTAL_ALIGNMENT_CENTER)

func _info(value: String,y: float,tone:=T.SOFT) -> void:
	var line:=value.replace("    "," ").replace("   "," ").replace("  "," ") if T.large else value
	_text(line,1196,y,20,tone,358.)

func _staff_info() -> void:
	if not desk.orders.is_empty():
		var due:int=desk.orders[0].day+1
		var pickup:="可以取衣" if due<=s.day.day else Relative.when(due,s.day.day)+"取衣"
		_info("雨衣 × %d"%desk.orders.size(),242,T.PAPER)
		_info(pickup,300)
		if due<=s.day.day: _button(TOOL,"取衣    E",true)
		_button(BACK,"回裁桌    N")
		return
	_info("普通油布、布贴、棉绳",183)
	_info("‹    最低品质      %d 分    ›"%S.LIMITS[_min],242,T.PAPER if row==0 else T.SOFT)
	_info("‹    单件成本      %d G    ›"%S.COSTS[_max],300,T.PAPER if row==1 else T.SOFT)
	if _plan.error!="": _info(_plan.error,387,T.RUST)
	else:
		_info("%s    ·    明早取衣"%_plan.maker,366,T.MINT)
		var total:=0
		for i in _plan.rows.size():
			var result: Dictionary=_plan.rows[i]
			total+=int(result.cost)
			var y:int=411+i*43
			_text("雨衣  × 1",1196,y,20,T.PAPER)
			_text("%d G"%result.cost,1390,y,20,T.SOFT,144,HORIZONTAL_ALIGNMENT_RIGHT)
		_line(Vector2(1196,520),Vector2(1534,520),T.RULE)
		_text("用料合计",1196,556,20,T.PAPER)
		_text("%d G"%total,1390,556,21,BRASS,144,HORIZONTAL_ALIGNMENT_RIGHT)
		if s.day.misses_opening(): _info("会错过开门",592,T.RUST)
		_button(TOOL,"交班  1 小时    E",true)
	_button(BACK,"回裁桌    N")
	if T.hints and message=="": _text("Tab 换项     ← → 调整",110,844,21)

func _info_panel(phase: String,sheet: Dictionary) -> void:
	_line(Vector2(1171,104),Vector2(1171,764),T.RULE)
	_text("雨衣",76,68,30,T.PAPER)
	_text(PHASE[phase],227,65,22,T.SOFT)
	_button(EXIT,"收起    Esc")
	_line(Vector2(0,786),Vector2(1600,786),T.RULE)
	if phase=="staff": _staff_info(); return
	var hint:=""
	var title:=""
	match phase:
		"layout","cut":
			if desk.job.is_empty():
				var basis: Array=S.MODES[mode]
				_info(("‹   旧伞改衣   ›" if mode==0 else "‹   油布裁衣   ›") if not armed else "用料",183,T.PAPER if row==0 else T.SOFT)
				for i in basis.size():
					var kind: String=basis[i]
					var name_label: String=s.inv.info(kind).name
					var y:=247+i*68
					var model:=kind
					if kind=="oilskin" and not stock[kind].is_empty():
						var piece:Dictionary=s.inv.items.get(stock[kind][maxi(selected[kind],0)].id,{})
						if piece: model=Icons.Charcoal.study(piece)
					Icons.draw_item(self,model,Rect2(1208,y-35,57,50))
					var tint:=T.FOCUS if row==i+1 else T.PAPER
					if row==i+1: T.pointer(self,Vector2(1196,y-10),T.FOCUS,4.)
					_text(name_label,1276,y,20,tint)
					if stock[kind].is_empty(): _text("缺料",1432,y,20,T.RUST)
					elif selected[kind]<0: _text("选蓝印油布 ›",1360,y,20,BRASS)
					else:
						var item: Dictionary=stock[kind][selected[kind]]
						var printed:=Landed.special_oilskin(s.inv.items.get(item.id,{}))
						_text("%d 分"%item.q,1346,y,20,tint,92,HORIZONTAL_ALIGNMENT_RIGHT)
						_text("%d G"%item.cost,1442,y,17,T.SOFT,86,HORIZONTAL_ALIGNMENT_RIGHT)
						if stock[kind].size()>1:
							_text("‹",1266,y,19,BRASS)
							_text("›",1536,y,19,BRASS)
							if row==i+1 and not armed and not printed:
								var place:String=s.inv.items.get(item.id,{}).get("loc","")
								var location:String={"bag":"背包","kitchen":"后厨","store":"仓库","shelf":"货架"}.get(place,"")
								_text("%s   %d / %d"%[location,selected[kind]+1,stock[kind].size()],1276,y+27,16,T.SOFT,252)
						if printed: _text("蓝印油布裁成普通雨衣",1276,y+27,16,T.RUST,252)
				_line(Vector2(1210,418),Vector2(1535,418),T.RULE)
				var inputs:=_inputs()
				var complete:=inputs.size()==basis.size()
				var fits:=S.fits(at,turn)
				if not fits: _info("纸样超出布边",468,T.RUST)
				elif complete:
					_info("布边   %d mm"%sheet.margin,465,T.RUST if sheet.margin<24 else T.MINT)
					var blocked:String=S.Workshop._check_time(s.day)
					if blocked=="":
						_info("开裁耗用全部选料　%d G"%S._cost(inputs),522)
						var when:=preload("res://ui/bench.gd").work_time(s.day)
						if s.day.misses_opening(): when+=" 错过营业"
						_info(when,561,T.RUST if s.day.misses_opening() else BRASS)
					else: _info(blocked,533,T.RUST)
				if armed: _button(BACK,"重排纸样    Esc")
				else:
					if complete and fits and S.Workshop._check_time(s.day)=="": _button(TOOL,"拿剪刀    C",true)
					if not desk.sample.is_empty(): _button(BACK,"定制台夜班    N")
			else:
				_shears(Vector2(1374,277),-.37,1.45)
				_info("沿白边走剪",431,T.PAPER)
			hint="方向键 / 空格  走剪     Tab  换剪口" if armed else "方向键  移动     R  旋转     Tab  选料     [  ]  换料"
		"pin":
			title="夹住衣边"
			_info("布贴压住破洞" if not sheet.patched.is_empty() else "贴袋",395,T.MINT)
			if int(desk.job.clips)!=0: _button(BACK,"松开木夹    退格")
			hint="方向键  移布贴     Tab  换位     空格  夹边"
		"sew":
			title="贴袋" if _index()>desk.break_at else "合缝"
			_info("轻踏" if _slow else ("快踏" if _seam_speed>650. else "常速"),373,BRASS)
			_button(BACK,"拆一针    退格")
			hint="方向键  送布     右键 / Shift  轻踏"
		"thread":
			title="拉紧余线"
			_button(BACK,"拆一针    退格")
			hint="→  收线"
		"turn":
			title="提起下摆"
			hint="↑  翻面"
		"ready":
			var result: Dictionary=S.evaluate(desk.job.inputs,desk.job,desk.strength())
			title="品质   %d 分"%result.q
			_info("线迹牢度    %d"%result.sewn.seams,239)
			_info("口袋完好" if result.sewn.pocket else "口袋改作补丁",284,T.SOFT if result.sewn.pocket else T.RUST)
			if sheet.scrap.has_area():
				Icons.draw_item(self,"patch",Rect2(1213,380,73,70))
				_text("布贴 × 1",1309,427,21,T.MINT)
			_info("材料成本    %d G"%S._cost(desk.job.inputs),540)
			_button(TOOL,"收衣入库    E",true)
			_button(BACK,"翻回正面    F" if _back else "看里侧    F")
			hint="Esc  留在桌上"
	if phase in ["pin","sew","ready"] and not sheet.rips.is_empty(): _info("破口    %d 处"%sheet.rips.size(),488,T.RUST)
	if title!="": _text(title,1213,183,26,T.PAPER)
	if not desk.job.is_empty() and phase=="cut": _info("已扣料",575)
	if T.hints and message=="": _text(hint,88,845,20,T.PAPER)

func _draw() -> void:
	if not _open: return
	_desk()
	var phase:=_phase()
	var sheet:=S.measure(_first(),at,turn,_pocket())
	if phase in ["layout","cut","staff"]: _layout(sheet)
	else: _garment(sheet,phase)
	T.shade(self,Rect2(0,99,1170,675),Vector2(.52,.37),.28)
	_info_panel(phase,sheet)
	if message!="": _text(message,88,845,22,T.RUST,1436)
