extends RefCounted
## 箱盖绕后铰链转动。屏幕里的箱底就是物资格，打开、取物和合盖都不持有库存。
const T = preload("res://ui/theme.gd")
const Grid = preload("res://pack/grid.gd")
const Icons = preload("res://ui/icons.gd")
const Receptacles = preload("res://raid/receptacles.gd")
const Lids = preload("res://ui/loot_lids.gd")
const Local = preload("res://world/room_receptacle.gd")
const PROPS = preload("res://art/opening_objects.png")
const WOOD = preload("res://art/walnut_case.png")
const TICKET = preload("res://art/freight_slip.png")
# 和摊前清运单上的箱号、货物、地址相同。签名留在清运单上。
const BILL_PRINT := 296
const BILL_ROWS := [
	["CANTEEN  27",22,-13],
	["COUNTER + SIGN",20,26],
	["9 WEST LANE",20,64],
]
const CLOSE_UP := Rect2(500,126,600,540)
const OPEN_TIME := .32
const CLOSE_TIME := .17
const TAKE_TIME := .19
const BRACE := Rect2(64,965,38,127)
const CATCH := Rect2(304,970,74,74)
const CLASP := Rect2(321,945,42,75)
const BOARDS := Rect2(113,1041,426,97)
const STEEL := Rect2(1099,931,53,170)
static var _beam: GradientTexture2D
var phase := 0.
var metal := false
var kind := "crate"
var style := ""
var tint := Color.WHITE
var opening_time := OPEN_TIME
var retiring := false
var pulling := false
var stocked := true
var _start := Vector2.ZERO
var _progress := 0.
var _hover_left := .45
var _over_grip := false
var lit := false
var transfers := {}
var manual := false
var unlatched := false
var lifted := false
var _clasp := 0.
var _jam := false
const LATCH_PULL := 124.
const LID_PULL := 622.
signal hardware(cue:String)

func _init(loc: String, lamp: bool) -> void:
	kind = Receptacles.kind(loc)
	style = Receptacles.style(loc)
	tint = Receptacles.tint(loc)
	opening_time = Lids.DURATION.get(kind,OPEN_TIME)
	if style=="manhole": opening_time = .78
	elif style in Local.DURATION: opening_time = Local.DURATION[style]
	metal = loc in ["tools","locker","trunk","cold","sealed","relay","lathe","fridge","circuit","tank"]
	lit = lamp
	manual = loc=="opening_box"
	phase = 1. if T.reduced and not manual else 0.

# 阶段只属于这次打开的箱壳，库存始终留在原格。
func sealed() -> bool:
	return manual and not lifted

func face(box:Rect2) -> Rect2:
	if not manual or phase>=1.: return box
	var f:=smoothstep(.56,1.,phase)
	return Rect2(CLOSE_UP.position.lerp(box.position,f),CLOSE_UP.size.lerp(box.size,f))

func engage() -> void:
	if not sealed() or pulling: return
	if unlatched:
		lifted = true
		hardware.emit("open_crate")
		if T.reduced: phase = 1.
	else:
		unlatched = true
		hardware.emit("latch")
		if T.reduced: _clasp = 1.

func _settle(dt:float) -> bool:
	if pulling: return false
	var old := Vector2(_clasp,phase)
	_clasp = move_toward(_clasp,float(unlatched),dt/.15)
	phase = move_toward(phase,float(lifted),dt/(.46 if lifted else .29))
	return old!=Vector2(_clasp,phase)

func grip_at(at:Vector2) -> bool:
	var offset := at-Vector2(CLOSE_UP.get_center().x,CLOSE_UP.end.y)
	if unlatched: return absf(offset.x)<300 and offset.y>=-196 and offset.y<=58
	return absf(offset.x)<62 and offset.y>=-74 and offset.y<=66

func handle(event:InputEventMouse) -> void:
	var at:=event.position
	_over_grip=grip_at(at)
	if not pulling:
		if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT): return
		_jam = not unlatched and not _over_grip and CLOSE_UP.has_point(at) and at.y>CLOSE_UP.end.y-130
		if not _over_grip and not _jam: return
		pulling = true
		_start = at
		_progress = phase if unlatched else _clasp
		return
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: interrupt()
		return
	var distance:=_start.y-at.y
	if unlatched:
		phase=clampf(_progress+distance/LID_PULL,0.,.56)
	else:
		_clasp=clampf(_progress+distance/LATCH_PULL,0.,.08 if _jam else 1.)
	if event is InputEventMouseButton and not event.pressed:
		pulling=false
		if not _jam and (_clasp>=.73 if not unlatched else phase>=.32): engage()
		elif T.reduced: interrupt()
		_jam=false

func advance(dt: float, lamp: bool) -> bool:
	if phase >= 1. and lit == lamp and transfers.is_empty(): return false
	lit = lamp
	if manual and phase<1.: return _settle(dt)
	if T.reduced:
		interrupt()
	elif _over_grip and _hover_left>0.:
		_hover_left -= dt
	elif not pulling:
		phase = minf(1., phase + dt / opening_time)
	for id in transfers.keys():
		transfers[id].time += dt
		if T.reduced or transfers[id].time >= TAKE_TIME: transfers.erase(id)
	return true

func interrupt() -> void:
	phase = 0. if sealed() else 1.
	_clasp = float(unlatched)
	_jam = false
	pulling = false
	_over_grip = false
	transfers.clear()

# 鼠标对准实物时短暂停留。柜柄向下压、带子和桶盖向上掀，密码盘绕中心转。
# 不要求完成手势，放开后从当前位置继续。反复经过同一处不会一直挡住货格。
func touch(event: InputEventMouse, box: Rect2, free: bool) -> bool:
	if T.reduced or (kind=="crate" and style not in Local.DURATION): return false
	var r := box.grow(7)
	var p := event.position-r.position
	if pulling:
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_RIGHT or not event.pressed:
				pulling = false
				_over_grip = false
			return true
		var delta := (p-_start)/r.size
		match style if style=="manhole" or style in Local.DURATION else kind:
			"manhole": phase = _progress+delta.x*1.57
			"locker": phase = _progress+delta.y+maxf(0.,-delta.x)
			"bin": phase = _progress-delta.y*.94
			"parcel": phase = _progress-delta.y*.55
			"safe":
				var hub := r.size*Vector2(.37,.5)
				phase = _progress+absf((_start-hub).angle_to(p-hub))*.16
			_: phase = _progress+Local.pull(style,_start/r.size,delta)
		phase = clampf(phase,_progress,1.)
		return true
	_over_grip = free and _hover_left>0. and _grip(p,r.size)
	if not _over_grip: return false
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed: return false
		_start = p
		_progress = phase
		_hover_left = 0.
		pulling = true
	return true

func _grip(p:Vector2,size:Vector2) -> bool:
	if style in Local.DURATION: return Local.on_grip(style,p,size,phase)
	if style=="manhole":
		var lug := size*Vector2(.3+smoothstep(0.,.98,phase),.5)
		return lug.x+38.<size.x and p.distance_to(lug)<43.
	return Lids.on_grip(kind,p,size,phase)

# Commit first. A key press or click immediately reveals the real destination.
func collected(id: String, cell: Vector2, from: Dictionary) -> void:
	if T.reduced: return
	transfers[id] = {"time": -minf(.078,cell.y*.03),
		"origin": from.area.position + cell*from.step, "step": from.step}

func paint_transfers(c: CanvasItem, inv, bag: Dictionary) -> void:
	for id in transfers:
		var item: Dictionary = inv.items.get(id,{})
		if item.get("loc") != "bag": continue
		var moving: Dictionary = transfers[id]
		var f := smoothstep(0., TAKE_TIME, moving.time)
		var arc := sin(f*PI)
		var target: Vector2 = bag.area.position + Vector2(item.x,item.y)*bag.step
		var at: Vector2 = moving.origin.lerp(target,f) - Vector2(0,30*arc)
		var size := roundi(lerpf(moving.step,bag.step,f)*(1.+arc*.065))
		var shape: String = inv.info(item.kind).shape
		var rotation := Grid.orientation(item)
		var model:=Icons.Charcoal.study(item)
		Icons.draw_pack(c,model,at+Vector2(6,8+arc*14),shape,rotation,size,Color(0,0,0,.5))
		Icons.draw_pack(c,model,at,shape,rotation,size,Color.WHITE)

func _light(c: CanvasItem, area: Rect2, at: Vector2, radius: float, tone: Color) -> void:
	if not _beam:
		_beam = GradientTexture2D.new()
		_beam.width = 160
		_beam.height = 160
		_beam.fill = GradientTexture2D.FILL_RADIAL
		_beam.fill_from = Vector2(.5,.5)
		_beam.fill_to = Vector2(1.,.5)
		_beam.gradient = Gradient.new()
		_beam.gradient.offsets = PackedFloat32Array([0.,.38,.79,1.])
		_beam.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.72),Color(1,1,1,.14),Color.TRANSPARENT])
	var pool := Rect2(at - Vector2.ONE*radius, Vector2.ONE*radius*2.)
	var clip := area.intersection(pool)
	if clip.has_area():
		var scale_uv := _beam.get_size()/pool.size
		c.draw_texture_rect_region(_beam, clip, Rect2((clip.position-pool.position)*scale_uv,clip.size*scale_uv),tone)

func paint_box(c: CanvasItem, box: Rect2, area: Rect2) -> void:
	T.shade(c,box.grow(110),Vector2(.5,.5),.88)
	if style in ["catch_basket","hanging_net"]:
		Lids.body(c,"bin",box,area,tint)
		return
	if style in Local.CABINETS:
		var panel:=box.grow(7)
		c.draw_rect(Rect2(panel.position+Vector2(0,7),panel.size),Color("100c09"))
		c.draw_texture_rect_region(WOOD,panel,Local.BOARD,Color(1.52,1.37,1.34)*tint)
		c.draw_rect(panel.grow(-6),Color("201410"),false,4.)
		c.draw_rect(area.grow(4.),Color("0b0806"))
		c.draw_texture_rect_region(WOOD,area,Rect2(20,24,809,192))
		T.carbon(c,Rect2(box.position,Vector2(box.size.x,58)),.65 if not T.deep else .92)
		T.carbon(c,Rect2(box.position.x,area.end.y+8,box.size.x,62),.64 if not T.deep else .92)
		return
	if kind!="crate":
		Lids.body(c,kind,box,area,tint)
		return
	var r := box.grow(7)
	var tone := (Color("799398") if metal else Color("b9a48b"))*tint
	c.draw_rect(Rect2(r.position+Vector2(0,8),r.size),Color("090907"))
	c.draw_texture_rect_region(PROPS,r,STEEL if metal else BOARDS,tone)
	for y in [r.position.y,area.end.y+2]:
		c.draw_texture_rect_region(PROPS,Rect2(r.position.x,y,r.size.x,70),STEEL if metal else BOARDS,tone)
	for x in [r.position.x + 3, r.end.x - 24]:
		c.draw_texture_rect_region(PROPS,Rect2(x,r.position.y,21,r.size.y),BRACE,Color("e1ecf0"))
	c.draw_texture_rect_region(WOOD,area.grow(5.),Rect2(20,24,809,192),Color(.9,1.15,1.25) if metal else Color(1.65,1.43,1.32))
	c.draw_rect(area.grow(4.),Color("00000099"),false,4.)
	for x in [r.position.x + 5, r.end.x-42]:
		for y in [r.position.y+2,r.end.y-36]:
			c.draw_texture_rect_region(PROPS,Rect2(x,y,37,35),Rect2(548,939,59,47))
	# 箱底露出原木和锁扣。只有实际可用的操作所在处压暗。
	var top := Rect2(box.position, Vector2(box.size.x,58))
	T.carbon(c,top,.59 if not T.deep else .92)
	var lock_at := Vector2(box.get_center().x,area.end.y+36)
	if manual:
		# 箱身保留锁座。提起的扣片只随盖子走。
		var height:=56.*(1.-smoothstep(.56,1.,phase))
		if height>1.:
			var plank:=Rect2(r.position.x,r.end.y-2,r.size.x,height)
			c.draw_texture_rect_region(PROPS,plank,BOARDS,Color("917b68"))
			c.draw_texture_rect_region(PROPS,Rect2(plank.position,Vector2(53,height)),Rect2(69,942,60,52),Color("c4c5be"))
			c.draw_texture_rect_region(PROPS,Rect2(plank.end-Vector2(53,height),Vector2(53,height)),Rect2(548,935,59,52),Color("c4c5be"))
			c.draw_line(Vector2(plank.position.x,plank.end.y),plank.end,Color("170f0abb"),4.)
			lock_at.y=lerpf(lock_at.y,plank.get_center().y,height/56.)
		c.draw_texture_rect_region(PROPS,Rect2(lock_at-Vector2(27,27),Vector2(54,54)),CATCH,Color("bdb9b4"))
		return
	c.draw_texture_rect_region(PROPS,Rect2(lock_at-Vector2(27,27),Vector2(54,54)),CATCH)
	var open := smoothstep(0.,.23,phase)
	c.draw_set_transform(lock_at+Vector2(0,-18),open*1.14)
	c.draw_texture_rect_region(PROPS,Rect2(-13,-5,26,49),CLASP,Color(1.3,1.18,.99))
	c.draw_set_transform(Vector2.ZERO,0)

func search_light(c: CanvasItem, area: Rect2, at: Vector2,hand:=false,oil:=false) -> void:
	if not lit: return
	# 正在辨认时跟随取物的手。翻完以后才让指针扫过箱底。
	if not area.has_point(at) or (T.reduced and not hand):
		at=area.position+area.size*Vector2(.42,.32)
	var reach:=minf(area.size.y*.8,area.size.x*.48)
	var fill:=Color(1.,.72,.41,.21) if oil else Color(.97,.93,.79,.24)
	if T.deep: fill.a*=.63
	_light(c,area,at,reach*(1.17 if oil else 1.),fill)
	if not oil: _light(c,area,at,reach*.52,Color(.95,.96,.93,fill.a*.6))

# A pinhole projection keeps both rails attached to the same axle while
# bringing the front edge closer to the camera as it passes vertical.
func _point(box: Rect2, angle: float, along: float, reach: float) -> Vector2:
	var distance := box.size.y * reach
	var scale := 1. / (1. - sin(angle)*distance/3400.)
	return box.get_center() + Vector2(box.size.x*(along-.5),cos(angle)*distance-box.size.y*.5)*scale

func _panel(c: CanvasItem, box: Rect2, angle: float, section: Rect2, uv: Rect2, tone: Color) -> void:
	var points := PackedVector2Array()
	var coords := PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var f: Vector2 = section.position + corner*section.size
		points.append(_point(box,angle,f.x,f.y))
		coords.append((uv.position + uv.size*corner)/PROPS.get_size())
	if absf(points[0].y-points[2].y) > .15:
		c.draw_polygon(points,PackedColorArray([tone]),coords,PROPS)

# 清仓单和搭扣固定在盖板上。下沿绕箱后的铰链走，搭扣再绕自己的销轴转。
func _bill(c:CanvasItem,r:Rect2,angle:float) -> void:
	var top:=_point(r,angle,.5,.28)
	var bottom:=_point(r,angle,.5,.62)
	var span:float=_point(r,angle,.775,.45).x-_point(r,angle,.225,.45).x
	if bottom.y-top.y<4.: return
	var slip:=Rect2(-170,-93,340,186)
	var height:=(bottom.y-top.y)/slip.size.y
	c.draw_set_transform((top+bottom)*.5,-.078*height,Vector2(span/slip.size.x,height))
	var uv:=Rect2(0,0,1122,789)
	c.draw_texture_rect_region(TICKET,Rect2(slip.position+Vector2(4,7),slip.size),uv,Color("130f0b9c"))
	c.draw_texture_rect_region(TICKET,slip,uv,Color("e4e6de"))
	var ink:=Color("271f1a") if T.deep else Color("433833")
	for row in BILL_ROWS:
		var tint:=Color("753b30") if row==BILL_ROWS[0] else ink
		c.draw_string(T.story(),Vector2(-BILL_PRINT*.5,row[2]),row[0],HORIZONTAL_ALIGNMENT_CENTER,BILL_PRINT,T.px(row[1]),tint)
	for x in [-82,102]:
		c.draw_texture_rect_region(PROPS,Rect2(x,-73,14,14),Rect2(553,934,18,18),Color("b7a795"))
	c.draw_set_transform(Vector2.ZERO,0.)

func _hasp(c:CanvasItem,r:Rect2,angle:float) -> void:
	var anchor:=_point(r,angle,.5,.952)
	var turn:=acos(1.-_clasp*1.91)
	var light:=1. if _over_grip or pulling else .84
	var shine:=sin(turn)
	var width:=r.size.x/614.
	var depth:=clampf(cos(angle),.08,1.)
	var scale:=Vector2(width,width*cos(turn)*depth)
	c.draw_set_transform(anchor,0.,Vector2(width,width*depth))
	c.draw_texture_rect_region(PROPS,Rect2(-48,-38,96,43),Rect2(300,927,85,38))
	if unlatched and phase<.08:
		c.draw_line(Vector2(-71,23),Vector2(71,23),Color("180f0aca"),8.)
		c.draw_line(Vector2(-69,18),Vector2(69,18),Color("d2ad7c"),2.)
	var tilt:float=-.045*shine
	var strap:=Rect2(-16,-8,32,87)
	var brass:=Rect2(329,946,27,73)
	c.draw_set_transform(anchor+Vector2(4+shine*8,9+shine*7)*width,tilt,scale)
	c.draw_texture_rect_region(PROPS,strap,brass,Color("090607a6"))
	c.draw_set_transform(anchor,tilt,scale)
	c.draw_texture_rect_region(PROPS,strap,brass,Color(1.45,1.32,1.14)*Color(light,light,light))
	c.draw_set_transform(anchor,0.,Vector2(width,width*depth))
	var lip:=Vector2(-19,68*cos(turn))
	c.draw_texture_rect_region(PROPS,Rect2(lip,Vector2(38,9+shine*6)),Rect2(311,928,58,9),Color(1.41,1.24,.99))
	c.draw_line(lip+Vector2(3,1),lip+Vector2(35,1),Color("f3d6a5"),1.8,true)
	c.draw_set_transform(Vector2.ZERO,0.)

func paint_lid(c: CanvasItem, box: Rect2) -> void:
	var r := box.grow(7)
	if style=="manhole":
		preload("res://ui/manhole_lid.gd").cover(c,r,phase,retiring,tint)
		return
	if style in Local.DURATION:
		Local.cover(c,style,r,phase,tint,false,stocked)
		return
	if kind!="crate":
		Lids.cover(c,kind,r,phase,retiring,tint,style)
		return
	var rise := clampf(r.position.y-22.,15.,122.)
	var reach := (rise*(1.-r.size.y/3400.)-r.size.y*r.size.y/6800.)/r.size.y
	var turn := 1. - pow(1.-maxf(0.,(phase-.05)/.95),3.)
	var angle := turn*(PI*.5 + asin(clampf(reach,-.14,.63)))
	if manual and not retiring:
		# 先抵消透视缩短，抬起时盖沿才会跟着手指走。
		angle = acos(1.-phase*(1.+clampf(reach,-.14,.63)))
		angle += pow(1.-phase,3.)*.22*smoothstep(.7,1.,_clasp)
	var front := _point(r,angle,0.,1.)
	var far := _point(r,angle,1.,1.)
	if front.y>r.position.y:
		c.draw_rect(Rect2(front.x,front.y,far.x-front.x,13.*sin(angle)),Color("100d09aa"))
		if manual:
			var edge:=Rect2(front,Vector2(far.x-front.x,17.*sin(angle)))
			c.draw_texture_rect_region(PROPS,edge,Rect2(219,819,226,30),Color("897568"))
	var inside := front.y < r.position.y
	var dye := (Color("8299a6") if metal else Color("d7b894"))*tint
	if inside: dye *= Color(.72,.75,.79)
	var boards := 6 if style=="slats" else 4
	for i in boards:
		_panel(c,r,angle,Rect2(0,i/float(boards),1,1./boards+.001),STEEL if metal else BOARDS,dye.lightened(.06 * (i%2)))
	for x in ([.105,.835] if style=="band" else [.015,.19,.755,.93]):
		_panel(c,r,angle,Rect2(x,0,.055,1.),BRACE,Color("c2cace"))
	if manual and not inside: _bill(c,r,angle)
	else: _panel(c,r,angle,Rect2(.426,.89,.148,.11),Rect2(300,927,85,38),Color.WHITE)
	c.draw_line(front,far,Color("150f0e"),5,true)
	c.draw_line(front-Vector2(0,2),far-Vector2(0,2),Color("bda47db2"),1.5,true)
	if manual and not inside: _hasp(c,r,angle)
	for x in [.22,.78]:
		var anchor: Vector2 = r.position + Vector2(r.size.x*x,0)
		c.draw_texture_rect_region(PROPS,Rect2(anchor-Vector2(24,11),Vector2(48,22)),Rect2(136,887,60,30))

## Only the shell survives a close. It owns no input, timer for gameplay or
## reference to inventory and sits behind any newly opened panel.
class Closing extends Node2D:
	var shell
	var box: Rect2
	var area: Rect2
	var elapsed := 0.

	func _process(dt: float) -> void:
		elapsed += dt
		var plain: bool = shell.kind=="crate" and shell.style not in Local.DURATION
		var f := minf(elapsed/(CLOSE_TIME if plain else .245),1.)
		shell.retiring = true
		shell.phase = minf(shell.phase,1. - pow(f,.31) if plain else 1.-f)
		modulate.a = 1. - smoothstep(.62,1.,f)
		if f >= 1. or T.reduced: queue_free()
		else: queue_redraw()

	func _draw() -> void:
		shell.paint_box(self,box,area)
		shell.paint_lid(self,box)
