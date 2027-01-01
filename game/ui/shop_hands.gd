extends Control
## 一只手只碰眼前这件东西。走开、松手、切窗都不改变营业或库存。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Read=preload("res://ui/reading.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
const Prices=preload("res://shop/street_prices.gd")
const Routes=preload("res://raid/wing_routes.gd")
const HOLD:=.64
const DRAG:=83.
const WORDS:={"till":"装收银台","shelf":"架薄柜","sign":"翻牌营业","shutter_pull":"拉一截卷闸","exit":"拉门回店",Routes.CHAIN:"攀过锚链",Routes.DRAIN:"蹚过泄水管",Routes.CHUTE:"抓住滑道"}
const AXIS:={"till":Vector2.UP,"shelf":Vector2.UP,"sign":Vector2.RIGHT,"shutter_pull":Vector2.DOWN,"exit":Vector2.DOWN,Routes.CHAIN:Vector2.DOWN,Routes.DRAIN:Vector2.RIGHT,Routes.CHUTE:Vector2.UP}
var focus_id:=""
var held:=""
var committing:=""
var progress:=0.
var hint:=""
var anchor:=Vector2.ZERO
var _mouse:=false
var _dragging:=false
var _start:=Vector2.ZERO
var _ready_key:=false
var _owner:=0
var _date:=0
var _rest:=0.
var _details:=""
var _target:=Rect2()
var _at_actor:=Vector2.ZERO
var _last:=Vector2.ZERO
var _sample:=0.
var _worn:={}

func _ready()->void:
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	hide()

static func applies(g,id:String)->bool:
	var s=g.s
	var m=g.world
	if not s.flow.modern or not m.places.has(id) or m.stair: return false
	if s.away():
		if id in Routes.WORN_PATHS: return not Routes.wear_offer(s,id).is_empty()
		return id=="exit" and s.flow.stage=="trading" and m.still_at_door and m.at_night_door()
	if s.level!=1: return false
	if id=="shutter_pull": return s.neighbours.can_try_door(s)
	if id=="sign":
		return s.flow.stage=="trading" and s.day.shop=="fresh"
	if id in ["till","shelf"]:
		return s.flow.stage=="setup" and s.flow.flags.has("prints") and not s.flow.flags.has(id) and (id=="till" or s.flow.flags.has("till"))
	return false

static func _can_touch(g,id:String)->bool:
	return not id.is_empty() and applies(g,id) and not (g.focus_lost or g.paused or g.opening.visible or g.overnight.visible or g.panel.visible or g.layout.visible or g.record_desk.visible or g.field_wheel.visible or g.halls.visible or g.work_action.active or g.world.goal!="" or g.world.gate_work or g._closing) and g.world.nearby()==id

static func sign_note(s)->String:
	var pickups:int=s.market.orders.values().filter(func(o):return o.due<=s.day.day).size()
	var units:int=WalkIns.stock(s).size()
	if pickups: return "可卖 %d 件　今天约好取货 %d 单"%[units,pickups]
	var output:String=s.facilities.auto_receipt(s)
	if output!="": return output
	var note:String=Prices.gate_note(s)
	if units and note!="": return note
	return "可卖 %d 件"%units if units else "柜上和包里都没货。"

func _note(g,id:String)->String:
	match id:
		"till","shelf":
			var parts:=PackedStringArray()
			for kind in g.s.flow.PARTS[id]: parts.append(g.s.inv.info(kind).name+" × 1")
			return "　".join(parts)
		Routes.CHAIN,Routes.DRAIN,Routes.CHUTE:
			var use:=Routes.wear_offer(g.s,id)
			return "%s　耐久 %d → %d"%[use.name,use.left,use.left-1] if use else ""
		"exit": return "进门就结束今晚的夜探。"
		"sign": return sign_note(g.s)
	return ""

func _place(g)->void:
	var m=g.world
	_at_actor=m.stage.to_global(m.player.position)
	if m.closeup.visible and m.closeup._pins.has(focus_id):
		anchor=m.closeup._pins[focus_id]
	else:
		anchor=m.stage.to_global(m.pin(focus_id))

func _show(g,id:String,linger:=false)->void:
	if focus_id!=id:
		_ready_key=false
		_sample=0.
		_rest=0.
	focus_id=id
	if linger: _rest=2.6
	if _sample<=0.:
		_details=_note(g,id)
		_sample=.36
	_place(g)
	# 出门时给街景留空，只有碰门后才说结束一趟的后果。
	visible=not g.notice.visible and (id!="exit" and id not in Routes.WORN_PATHS and g.world.markers or _ready_key or held!="" or _rest>0. or g.world._hover_id==id)
	var action:String=WORDS[id]
	if progress>=1. and held in Routes.WORN_PATHS: action="松手过去"
	elif progress>=1. and held=="shutter_pull": action="松手听响"
	elif progress>=1. and held!="": action="松开回店" if id=="exit" else ("松开营业" if id=="sign" else "松手安好")
	elif _ready_key and g.panel.show_keys: action="回车  "+action
	elif g.panel.show_keys: action="按住 "+Keys.label(KEY_E)+"  "+action
	hint=action
	accessibility_name=hint+"。"+_details
	g.world.grip_label=id if visible else ""
	queue_redraw()

func attend(g,id:String)->void:
	if not _can_touch(g,id): return
	g.notice.hide()
	_sample=0.
	_show(g,id,true)

func _push(g,value:float)->void:
	progress=value
	var m=g.world
	m.hand_at=focus_id
	m.hand_pull=progress
	m.marks.queue_redraw()
	if focus_id in ["shutter_pull","sign"]: m.details.queue_redraw()
	if focus_id=="exit": m.street.trail_stage.pull_home(progress)
	if focus_id in Routes.WORN_PATHS: m.street.trail_stage.pull_crossing(focus_id,progress)
	if focus_id in ["till","shelf"]:
		m.house.installing=focus_id
		m.house.lift=progress
		m.house.queue_redraw()
	queue_redraw()

func cancel(g)->void:
	if focus_id!="" or g.world.hand_at!="":
		_push(g,0.)
		g.world.hand_at=""
		g.world.grip_label=""
		if g.world.house.installing!="":
			g.world.house.installing=""
			g.world.house.queue_redraw()
	held=""
	focus_id=""
	_ready_key=false
	_owner=0
	_worn={}
	_dragging=false
	_rest=0.
	hint=""
	accessibility_name=""
	_target=Rect2()
	hide()

func start(g,id:String,pointer:bool,at:=Vector2.ZERO)->bool:
	if not _can_touch(g,id): return false
	if held!="": return true
	g.notice.hide()
	held=id
	_worn=Routes.wear_offer(g.s,id)
	_owner=g.s.get_instance_id()
	_date=g.s.day.day
	_mouse=pointer
	_dragging=false
	_ready_key=false
	_start=at
	_last=at
	_sample=0.
	_show(g,id)
	_push(g,0.)
	return true

func _same(g,id:String)->bool:
	return _owner==g.s.get_instance_id() and _date==g.s.day.day and _can_touch(g,id) and (id not in Routes.WORN_PATHS or not _worn.is_empty() and _worn==Routes.wear_offer(g.s,id))

func _finish(g,commit:bool)->void:
	var id:=focus_id
	var allowed:=_same(g,id)
	if not allowed:
		cancel(g)
		return
	var original:=_worn
	if not commit:
		var keyboard:=not _mouse
		cancel(g)
		attend(g,id)
		# 可用两次独立按键完成，避免把连续的 E 输入当作确认。
		_ready_key=keyboard
		_worn=original
		_owner=g.s.get_instance_id()
		_date=g.s.day.day
		_show(g,id)
		return
	cancel(g)
	committing=id
	match id:
		"sign": g.command("open")
		"shutter_pull": preload("res://ui/neighbourhood.gd").sound_trial(g,false)
		"exit": g.command("finish_at_door")
		Routes.CHAIN,Routes.DRAIN,Routes.CHUTE: g._crossing(id,original.action)
		_: g.command("lesson/"+id)
	committing=""

func handle(g,ev:InputEvent)->bool:
	if not held.is_empty():
		if ev is InputEventMouseMotion and _mouse:
			_last=ev.position
			var delta:=_last-_start
			if delta.length()>9.:
				_dragging=true
			if _dragging:
				var direction:Vector2=AXIS[held]
				var pull:=delta.dot(direction)
				if held in ["sign",Routes.DRAIN]: pull=absf(pull)
				_push(g,clampf(pull/DRAG,0.,1.) if absf(delta.dot(direction.orthogonal()))<80. else 0.)
			return true
		if ev is InputEventMouseButton and _mouse and ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			_finish(g,progress>=1. and ev.position.distance_to(_last)<36. and get_viewport_rect().has_point(ev.position))
			return true
		if ev is InputEventKey and not _mouse and Keys.resolve(ev.keycode)==KEY_E:
			if not ev.pressed: _finish(g,progress>=1.)
			return true
		if (ev is InputEventKey and ev.pressed) or (ev is InputEventMouseButton and ev.pressed):
			cancel(g)
			return (ev is InputEventKey and ev.keycode==KEY_ESCAPE) or ev is InputEventMouseButton
	elif _ready_key and ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_ENTER:
			_finish(g,true)
			return true
		_ready_key=false
		if ev.keycode==KEY_ESCAPE:
			cancel(g)
			return true
	return false

func advance(g,delta:float,axis:int)->void:
	if axis!=0 or g.s.day.pressure>=5 or (held!="" and not _same(g,held)) or (_ready_key and focus_id in Routes.WORN_PATHS and not _same(g,focus_id)):
		cancel(g)
		return
	var near:String=g.world.nearby()
	if not _can_touch(g,near):
		if focus_id!="": cancel(g)
		return
	if held!="" and not _dragging:
		_push(g,minf(1.,progress+minf(delta,.1)/HOLD))
	_rest=maxf(0.,_rest-delta)
	_sample-=delta
	_show(g,near)

func _draw()->void:
	if hint=="": return
	var px:=T.px(T.BODY)
	var line:=T.px(33)
	var note:=T.px(T.LINE_ITEM)
	var rows:=Read.rows(_details,760,note,T.FONT)
	var width:=ceili(T.FONT.get_string_size(hint,0,-1,px).x)
	for row in rows: width=maxi(width,ceili(T.FONT.get_string_size(row,0,-1,note).x))
	var h:=line*(1+rows.size())
	var x:=clampf(anchor.x+68.,82.,1510.-width)
	var y:=clampf(anchor.y-h-44.,150.,673.-h)
	if focus_id in ["till","shelf","exit"] or focus_id in Routes.WORN_PATHS:
		# 拿取说明避开老雷的肩膀和正在升起的柜面。
		x=clampf(maxf(anchor.x,_at_actor.x)+145.,66.,1534.-width)
		if x<_at_actor.x+110.: x=clampf(minf(anchor.x,_at_actor.x)-width-140.,66.,1534.-width)
		y=clampf(minf(anchor.y-146.,_at_actor.y-228.)-h,109.,635.-h)
	_target=Rect2(x-18,y-7,width+36,h+14)
	T.carbon(self,_target,1. if T.deep else .88)
	T.text(self,hint,x,y+line*.52+px*.35,px,T.PAPER)
	for i in rows.size():
		T.text(self,rows[i],x,y+(i+1.52)*line+note*.35,note,T.PAPER if T.deep else T.SOFT)
