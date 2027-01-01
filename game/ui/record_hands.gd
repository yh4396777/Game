extends "res://ui/record_surface.gd"
## 铜扣、片袋、唱针和压片的热区都来自当前相机。松开前只驱动模型预览。
const Tracks=preload("res://raid/record_beats.gd")
var m
var table:Rect2
var jackets:={}
var cues:={}
var _start:=""
var _kind:=""
var _grip:=0.
var _path:=0.
var _before:=0.
var _target:=Vector2.ZERO
var _origin:=Vector2.ZERO
var _last:=Vector2.ZERO
var _spin:=0.
var _orbit:=false
var _ready:=false
var _large:=""
var _glimpse:=0.
var _ink:=""

func mount(d)->void:
	place(d)
	m=d.model
	table=d.VIEW
	m.item.visible=d._can_pair() and d.gear!=""
	m.grid.visible=d._can_pair()
	m.weight.visible=m.grid.visible
	if not m.opened:
		_knob("lid","掀起铜扣",true)
	elif not m.lifted:
		_knob("cover","从纸套抽到转盘",true)
		_knob("lid","合盖")
	elif m.dirt.visible:
		_knob("disc","拂掉标签上的灰",true)
		_knob("cover","收回纸套")
	elif m.playing:
		_knob("play","抬针",true)
	elif not m.stacked:
		_knob("play","落针",true)
		_knob("disc","翻到另一面")
		_knob("cover","收回纸套")
		if m.grid.visible: _knob("grid","放上节拍片")
	elif not m.locked:
		if m.aligned!=0:
			_knob("grid","转动节拍片",true)
			d.allowed.append("align")
		else: _knob("weight","套进中轴",true)
		_knob("unstack","取下透明片")
	else:
		_knob("play","落针",true)
		_knob("weight","取下压片")
		_knob("assign","装入"+("B 位" if m.flipped else "A 位"))
	if m.item.visible: _knob("gear",d.s.inv.info(d.s.inv.items[d.gear].kind).name)
	if d.r.flags.has("trim") and m.item.visible: _knob("trim","换饰面")
	var y:=157.
	for track:String in Tracks.TITLE:
		if not d.r.owns(d.s,track): continue
		var id:="track:"+track
		var card:=Rect2(1309.,y,154.,154.)
		jackets[id]=card
		target(id,card,"《"+Tracks.TITLE[track]+"》")
		y+=217.
	_ink=d.notes
	d.notes=""
	queue_redraw()

func _name(id:String)->String:
	if id=="unstack": return "grid"
	if id in ["assign","trim"]: return "gear"
	return id

func _knob(id:String,detail:String,main:=false)->void:
	var pos:Vector2=table.position+m.point(_name(id))
	var b:=target(id,Rect2(pos-Vector2(22,22),Vector2(44,44)),detail,main)
	cues[id]=detail
	if id=="unstack": b.accessibility_description="拖出转盘，放回右边。"
	if id=="play": b.accessibility_description="《%s》%s 面"%[Tracks.TITLE[desk.key],"B" if m.flipped else "A"]

func _process(_dt:float)->void:
	if not _live(): return
	for id in cues:
		var centre:Vector2=m.point(_name(id))+table.position
		if id=="unstack" or (id=="grid" and m.stacked): centre=table.position+m.point("mark")
		if id=="assign": centre=table.position+m.point("weight")+Vector2(0,46)
		if id=="trim": centre.y-=52.
		buttons[id].position=centre-Vector2(22,22)
	m.light_on(_name(who()) if who() in cues else "")
	if who() in cues or grabbed or _orbit: queue_redraw()

func interrupt()->void:
	super.interrupt()
	_start=""
	_kind=""
	_grip=0.
	_path=0.
	_orbit=false
	_ready=false
	_large=""
	_glimpse=0.
	if is_instance_valid(m): m.unhand()

func _pick(where:Vector2)->String:
	for id in jackets:
		if jackets[id].has_point(where): return id
	if not table.has_point(where): return ""
	var parts:Array=cues.keys()
	if "unstack" in cues and not "grid" in parts: parts.append("grid")
	var name_at:String=m.pick(where-table.position,parts)
	if name_at=="grid" and name_at not in cues: return "unstack"
	if name_at=="gear":
		if "assign" in cues and where.x<table.position.x+m.point("gear").x: return "assign"
		if "trim" in cues and where.y<table.position.y+m.point("gear").y-2.: return "trim"
	return name_at

func handle_cursor(pos:Vector2)->int:
	if _orbit or grabbed: return Input.CURSOR_DRAG
	var id:=_pick(pos)
	if id in jackets or id in ["gear","assign","trim"]: return Input.CURSOR_POINTING_HAND
	return Input.CURSOR_MOVE if id else -1

func _press(id:String)->void:
	grabbed=id
	_kind=id
	_start=id
	down=at
	_last=at
	_ink=""
	_ready=false
	_grip=0.
	_path=0.
	if id in jackets or id in ["gear","assign","trim"]: return
	_origin=table.position+m.point(_name(id))
	_target=table.position+m.point("peg")
	match id:
		"disc":
			_kind="wipe" if m.dirt.visible else "turn"
		"lid":
			_target=_origin+Vector2(0,158 if m.opened else -156)
		"cover":
			if m.lifted:
				_origin=table.position+m.point("disc")
				_target=table.position+m.point("rest")
		"grid":
			if m.stacked:
				_kind="ring"
				_before=m.index_angle(at-table.position)
				_spin=m.ink_offset
		"unstack":
			_kind="grid"
			_target=table.position+m.point("plate")
		"weight":
			if m.locked: _target=table.position+m.point("cap")
		"play":
			if m.playing: _target=_origin+Vector2(135,0)
			else: _target=_origin.lerp(_target,.65)
	if _kind!="ring": m.hand(_kind,0.)

func _along(a:Vector2,b:Vector2)->float:
	var v:=b-a
	return clampf((at-down).dot(v)/maxf(1.,v.length_squared()),0.,1.)

func _motion()->void:
	if not grabbed: return
	if grabbed in jackets or grabbed in ["gear","assign","trim"]:
		_ready=hot==grabbed or (grabbed in jackets and at.distance_to(table.position+m.point("cover"))<136.)
		return
	var mid:Vector2=table.position+m.point("peg")
	var arm:=at-down
	var distance:=arm.length()
	var p:=_along(_origin,_target)
	_ready=false
	match _kind:
		"lid":
			_ready=p>.52 and absf(arm.x)<166.
		"wipe":
			# 只累计真正穿过标签的那一段，快速扫过和分多帧慢擦应当等效。
			var delta:=at-_last
			var radius:float=m.camera.unproject_position(m.spot("disc")+Vector3(.49,0,0)).distance_to(m.point("disc"))
			if delta.length()>0.1:
				var axis:=delta.normalized()
				var offset:=mid-_last
				var side:=absf(offset.cross(axis))
				if side<radius:
					var along:=axis.dot(offset)
					var half:=sqrt(radius*radius-side*side)
					_path+=maxf(0.,minf(delta.length(),along+half)-maxf(0.,along-half))
			p=clampf(_path/maxf(1.,radius*1.42),0.,1.)
			_ready=p>=.98 and mid.distance_to(at)<radius*3.6
		"turn":
			var rest:Vector2=table.position+m.point("rest")
			if at.distance_to(rest)<129. and distance>182.:
				_kind="cover"
				_start="cover"
				_origin=mid
				_target=rest
				p=_along(mid,rest)
				_ready=at.distance_to(rest)<130.
			else:
				p=clampf(absf(arm.x)/157.,0.,1.)
				_ready=p>.66 and absf(arm.y)<142. and distance<285.
		"ring":
			var phase:float=m.index_angle(at-table.position)
			if at.distance_to(mid)>21.:
				_spin=wrapf(_spin+wrapf(phase-_before,-PI,PI),-PI,PI)
				_before=phase
			p=_spin
			_ready=absf(_spin)<.29 and at.distance_to(mid)<155.
			if at.distance_to(table.position+m.point("plate"))<127.:
				_kind="grid"
				_start="unstack"
				_origin=mid
				_target=table.position+m.point("plate")
				p=1.
				_ready=true
		"play":
			_ready=(p>.47 and absf(arm.y)<121. and distance<247.) or (not m.playing and at.distance_to(mid)<106. and distance>20.)
		_:
			var radius:=109. if _kind!="weight" else 73.
			_ready=at.distance_to(_target)<radius and distance>35.
			if _ready: p=1.
	_last=at
	_grip=p
	m.hand(_kind,p)

func _release()->void:
	var cmd:=_start
	var press:=down.distance_to(at)<9.
	var do_it:=_ready and Rect2(Vector2.ZERO,size).has_point(at)
	if grabbed in ["assign","gear","trim"] or grabbed in jackets: do_it=do_it or (press and hot==grabbed)
	var align:=_kind=="ring" and do_it
	interrupt()
	if do_it:
		if align: desk._act("align")
		else: _activate(cmd)
		return
	queue_redraw()

func handle(ev:InputEvent)->bool:
	if not _live(): return false
	if not ev is InputEventMouse:
		var k:=_input_key(ev)
		if k in [KEY_Q,KEY_R,KEY_W,KEY_S,KEY_EQUAL,KEY_MINUS,KEY_F] and not grabbed and not held_key:
			if ev.pressed:
				if k==KEY_F and "disc" in buttons and not m.dirt.visible: _activate("disc")
				else: m.angle({KEY_Q:-.1,KEY_R:.1}.get(k,0.),{KEY_W:.09,KEY_S:-.09}.get(k,0.),{KEY_EQUAL:.1,KEY_MINUS:-.1}.get(k,0.))
			return true
		return keys(ev)
	if held_key: return true
	at=ev.position
	hot=_pick(at)
	by_key=false
	if hot!=_large:
		_large=""
		_glimpse=0.
	queue_redraw()
	if ev is InputEventMouseMotion:
		if _orbit: m.angle(ev.relative.x*.008,ev.relative.y*.008)
		elif grabbed: _motion()
		return grabbed!="" or _orbit or hot!=""
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT:
		if grabbed: interrupt()
		else: _orbit=ev.pressed and table.has_point(at)
		return true
	if ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and ev.pressed:
		var delta:=.105 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -.105
		if grabbed: return true
		if hot in jackets:
			_large=hot
			_glimpse=clampf(_glimpse+delta*2.,0.,1.15)
		elif table.has_point(at): m.angle(0.,0.,delta)
		return hot!="" or table.has_point(at)
	if ev.button_index!=MOUSE_BUTTON_LEFT or _orbit: return false
	if ev.pressed:
		if grabbed or ev.double_click: return true
		if not hot: return table.has_point(at)
		_press(hot)
	elif grabbed:
		_motion()
		_release()
	else: return table.has_point(at)
	return true

func sleeve_text(id:String)->Dictionary:
	var r:Rect2=jackets[id]
	return {"body":Tracks.TITLE[id.get_slice(":",1)],"px":T.px(T.LINE_ITEM),"face":T.story(),"at":Rect2(r.position+Vector2(-72,164),Vector2(298,48))}

func _sleeve(id:String)->void:
	var card:Rect2=jackets[id]
	var track:=id.get_slice(":",1)
	var here:bool=track==desk.key
	var lettering:=sleeve_text(id)
	var left:Vector2=lettering.at.position+Vector2(72,0)
	var ix:=Tracks.TITLE.keys().find(track)
	var lit:=who()==id
	if id==grabbed and down.distance_to(at)>8: card.position=at-card.size*.5
	elif lit: card.position.x-=10.
	draw_set_transform(card.get_center(),(-.042 if here else .031) if not lit else -.062)
	jacket(ix,Rect2(-card.size*.5,card.size),lit or here,10. if grabbed==id else 0.)
	draw_set_transform(Vector2.ZERO)
	var px:int=lettering.px
	var value:String=lettering.body
	var tint:Color=T.GOLD if here else (T.PAPER if lit else T.SOFT)
	draw_string(lettering.face,lettering.at.position+Vector2(0,px),value,HORIZONTAL_ALIGNMENT_CENTER,lettering.at.size.x,px,tint)
	if here:
		var w:=T.story().get_string_size(value,0,-1,px).x
		draw_line(left+Vector2(75.-w*.50,px+8),left+Vector2(79.+w*.5,px+8),tint,1.6,true)

func _draw()->void:
	if not _live(): return
	for id in jackets: _sleeve(id)
	if _glimpse>0. and _large in jackets:
		var w:=181.+_glimpse*242.
		var card:Rect2=jackets[_large]
		jacket(Tracks.TITLE.keys().find(_large.get_slice(":",1)),Rect2(1242.-w,clampf(card.get_center().y-w*.5,143,748-w),w,w),true,16.)
	var verb:=who()
	var body:=_ink
	if verb in cues and T.hints and not grabbed:
		body=cues[verb]
		if by_key: body=Keys.hint(KEY_E,body,true)
	if verb in cues and by_key:
		var centre:Vector2=buttons[verb].get_rect().get_center()
		if table.has_point(centre): T.pointer(self,centre+Vector2(-24,0),T.GOLD,6.)
	if m.playing and desk.needle.caption: return
	if body!="": Props.caption(self,body,Vector2(620,817),1106.,T.BODY,T.PAPER)
