extends Control
## 拟音台和理货台之间只有一盘带。小满拿稳了，柜台才有钱可收。
const Tape=preload("res://shop/foley.gd")
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Reading=preload("res://ui/reading.gd")
const Props=preload("res://ui/counter_props.gd")
const Guest=preload("res://world/keeper_3d.gd")
const SHOP=preload("res://art/facade.png")
const WOOD=preload("res://art/sort_bench.png")
const CARD=preload("res://art/pickup/slips.png")
const SCALE:=392.
const FOOT:=786.
const VIC:=994.
const DOOR:=-89.
const GUEST:=626.
const NOTES:=Rect2(557,549,191,130)
const TILL:=Rect2(1002,514,306,192)
const BACK:=Rect2(1440,34,100,72)
const RECEIVER:=Rect2(481,251,323,291)
const HOME:=Vector2(874,398)
const MEET:=Vector2(800,379)
const TAKEN:=Vector2(742,419)
const HAND:=Vector2(113,76)
const LABEL:="末班船"

# 与随身物共用带壳、轮轴和磁带。小满的带子单独落名，不能拿声音馆的编号来充数。
class Cassette extends "res://world/item_models.gd":
	func _ink(parent:Node3D,at:Vector3,caption:String,font_size:float,tint:String,back:=false)->Label3D:
		return super._ink(parent,at,LABEL if caption=="渡口·童谣" else caption,font_size,tint,back)

static func _camera(view:SubViewport,height:float,at:Vector3)->Camera3D:
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	view.gui_disable_input=true
	var eye:=Camera3D.new()
	view.add_child(eye)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=height
	eye.position=at
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c7dde7")
	env.ambient_light_energy=.51
	eye.environment=env
	var sun:=DirectionalLight3D.new()
	view.add_child(sun)
	sun.position=Vector3(-3,4,4)
	sun.look_at(Vector3.ZERO)
	sun.light_color=Color("ffe0bc")
	sun.light_energy=1.03
	return eye

static func cover(studio:Control)->SubViewport:
	var view:=SubViewport.new()
	studio.add_child(view)
	view.name="LastFerry"
	view.size=Vector2i(444,288)
	_camera(view,2.45,Vector3(0,0,4))
	var tape:=Cassette.new()
	view.add_child(tape)
	tape._tape(false)
	tape.rotation=Vector3(-.17,-.092,.05)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	return view

var studio
var session
var visit:Tape.Visit
var world:=SubViewport.new()
var camera:Camera3D
var vic:Guest
var visitor:Guest
var item:=Cassette.new()
var time:=0.
var paid:=false
var placed:=0.
var pay_from:=Vector2.ZERO
var grip:=""
var held:=0
var origin:=Vector2.ZERO
var pointer:=Vector2.INF
var shift:=0.
var active:=false
var contacts:={}
var _caption:=""
var _speech_y:=0.
var _ink:=Control.new()
var _arrival:=false

func begin(owner_control:Control,ticket:Tape.Visit)->void:
	studio=owner_control
	session=studio.s
	visit=ticket
	name="FoleyCounter"
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	accessibility_name="柜台　《末班船》"
	world.size=Vector2i(size)
	add_child(world)
	camera=_camera(world,size.y/SCALE,Vector3(0,(FOOT-size.y*.5)/SCALE,4.))
	vic=_actor(VIC,"")
	visitor=_actor(DOOR,"xiaoman")
	vic.wear_glasses(session.wearing_glasses())
	vic.satchel.visible=session.flow.modern and session.flow.flags.has("bag")
	world.add_child(item)
	item._tape(false)
	item.scale=Vector3.ONE*.079
	add_child(_ink)
	_ink.mouse_filter=MOUSE_FILTER_IGNORE
	active=true
	_sound("knock")
	tick(0.)

func _actor(x:float,id:String)->Guest:
	var actor:=Guest.new("buyer" if id else "")
	world.add_child(actor)
	if id: actor.as_guest("buyer",id)
	actor.position=Vector3((x-800.)/SCALE,0.,0.)
	actor.start_offset=.84 if id else 0.
	actor.set_stride(1.21,1.7)
	actor.lighting(Color("596675"),Color("f3d7ae"),.82 if id else -.76)
	return actor

func _sound(kind:String)->void:
	if studio.p.sound: studio.p.sound.cue(kind)

func _live()->bool:
	return active and is_visible_in_tree() and studio.pickup==self and studio.p.s==session and studio.p.page=="foley" and can_process()

func _valid()->bool:
	return _live() and (paid or studio.f.present(session,visit))

func _exit_tree()->void:
	if is_instance_valid(studio) and visit: studio.f.leave(visit)

func _return()->void:
	if not active: return
	active=false
	studio.f.leave(visit)
	studio.back_to_studio()

func cancel()->void:
	if grip:
		interrupt()
		return
	_return()

func interrupt()->void:
	grip=""
	held=0
	shift=0.
	pointer=Vector2.INF
	queue_redraw()

func _arrived()->bool:
	return visit.approach>=Tape.Visit.WALK

func _money()->bool:
	return not paid and visit.offered and visit.passed>=Tape.Visit.REACH

func _tape_box()->Rect2:
	return Rect2(HOME-HAND*.5,HAND).grow(16.)

func cursor(at:Vector2)->int:
	if grip: return Input.CURSOR_DRAG
	if BACK.has_point(at) or paid: return Input.CURSOR_POINTING_HAND
	if not _arrived(): return Input.CURSOR_ARROW
	if _money() and NOTES.has_point(at): return Input.CURSOR_POINTING_HAND
	if not visit.offered and _tape_box().has_point(at): return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _start(what:String,code:int,at:Vector2)->void:
	if grip or not _valid(): return
	grip=what
	held=code
	origin=at
	pointer=at
	queue_redraw()

func _release(at:Vector2)->void:
	var what:=grip
	var via_key:=held!=0
	var tap:=origin.distance_to(at)<8.
	var pass_it:=via_key or RECEIVER.has_point(at)
	var collect:=via_key or tap and NOTES.has_point(at) or TILL.grow(20.).has_point(at)
	if what=="cash": pay_from=at-origin
	interrupt()
	if not _valid(): return
	match what:
		"back":
			if BACK.has_point(at): _return()
		"done":
			if paid and (via_key or tap): _return()
		"tape":
			if pass_it and studio.f.pass_tape(session,visit):
				shift=.5 if not via_key and not T.reduced else 0.
				_sound("insert")
		"cash":
			if collect and _money():
				var why:String=studio.f.deliver(session,visit)
				if why!="":
					_return()
					return
				paid=true
				_sound("coin")
				studio._save()
	if active: tick(0.)

func mouse(ev:InputEventMouse)->void:
	if not _valid():
		_return()
		return
	if held: return
	pointer=ev.position
	if ev is InputEventMouseMotion:
		if grip=="tape": shift=clampf((origin.x-pointer.x)/(HOME.x-MEET.x)*.5,0.,.5)
		queue_redraw()
		return
	if not ev is InputEventMouseButton: return
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		cancel()
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	if not ev.pressed:
		if grip: _release(ev.position)
		return
	if grip or ev.double_click: return
	if BACK.has_point(pointer): _start("back",0,pointer)
	elif paid: _start("done",0,pointer)
	elif _money() and NOTES.has_point(pointer): _start("cash",0,pointer)
	elif _arrived() and not visit.offered and _tape_box().has_point(pointer): _start("tape",0,pointer)

func key(code:int,down:bool)->void:
	if not _valid():
		_return()
		return
	if not down:
		if held and code==held: _release(origin)
		return
	if code==KEY_ESCAPE:
		cancel()
		return
	if grip: return
	if code==KEY_P:
		studio._listen(paid)
		return
	if code not in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]: return
	if paid: _start("done",code,Vector2.ZERO)
	elif _money(): _start("cash",code,NOTES.get_center())
	elif _arrived() and not visit.offered: _start("tape",code,HOME)

func _hand(actor:Guest,side:int,point:Vector3,amount:float)->void:
	if amount<=0.: return
	var joint:Node3D=actor.joints["Arm"+str(side)]
	actor._rest_hand(joint.get_parent().to_local(point),amount,side)
	contacts[actor]=point

func _pose(dt:float)->void:
	var walk:=clampf((visit.approach-.28)/(Tape.Visit.WALK-.28),0.,1.)
	var dist:=(GUEST-DOOR)*walk
	if T.reduced: dist=GUEST-DOOR if _arrived() else 0.
	visitor.position.x=(DOOR+dist-800.)/SCALE
	visitor.speaking=_arrived() and not T.reduced and time<Tape.Visit.WALK+2.2
	vic.perform("idle",0.,-1,0.,false,false,time)
	visitor.perform("walk" if not _arrived() and not T.reduced else "idle",dist/(SCALE*1.21),1,0.,false,false,time)
	var amount:=shift
	if visit.offered:
		amount=lerpf(shift,1.,smoothstep(0.,Tape.Visit.REACH,visit.passed))
		if T.reduced: amount=1. if _money() or paid else 0.
	var center:=HOME.lerp(MEET,amount*2.) if amount<=.5 else MEET.lerp(TAKEN,(amount-.5)*2.)
	item.position=Vector3((center.x-800.)/SCALE,(FOOT-center.y)/SCALE,.192)
	item.rotation=Vector3(-.12,.175-.35*amount,.135-.27*amount)
	contacts.clear()
	_hand(vic,1,item.to_global(Vector3(1.32,-.22,.35)),1.-smoothstep(.5,.81,amount))
	if _arrived():
		var palm:=Vector3((MEET.x-800.)/SCALE-.11,1.01,.226)
		var target:=palm.lerp(item.to_global(Vector3(-1.28,-.22,.35)),smoothstep(.12,.5,amount))
		_hand(visitor,-1,target,1.)
	if paid: placed=minf(placed+dt*3.,1.)

func _speech()->void:
	var words:=""
	if not _arrived():
		accessibility_description="门外响了三声。小满还没走到柜前。"
		return
	if paid: words="这张名片您拿着，老纪的车就在门口。银桥戏院那台海燕归他了，说是转起来有点响。"
	elif _money():
		words="租钱 %d G，我替您结了。余下 %d G，您点点。"%[visit.rent,Tape.FEE-visit.rent] if visit.rent else "说好的 %d G，您收好。"%Tape.FEE
	else: words="雷老板，我来取给爹的带子。"
	if _caption==words: return
	_caption=words
	for child in _ink.get_children():
		_ink.remove_child(child)
		child.queue_free()
	var rows:=Reading.speech(words,T.px(T.SPEECH))
	var y:=Band.top(rows.size())
	_speech_y=y
	if studio.p.speaker: Band.speaker(_ink,"小满",y)
	var body:=T.label(_ink,"\n".join(rows),Band.words_rect(y,rows.size()),T.px(T.SPEECH))
	Reading.typeset(body,T.px(T.SPEECH),Band.line())
	accessibility_description="小满。"+words
	if not paid:
		accessibility_description+=("回车收钱。" if _money() else "回车递带。")+"P 回听。退出拿回带子。"

func tick(dt:float)->void:
	if not active: return
	if not _valid():
		_return()
		return
	time+=dt
	if not paid: studio.f.advance(session,visit,dt)
	if _arrived() and not _arrival:
		_arrival=true
		_sound("sole")
	_pose(dt)
	_speech()
	queue_redraw()

func _card()->void:
	draw_set_transform(NOTES.get_center(),-.06)
	var slip:=Rect2(-106,-54,212,108)
	draw_texture_rect(CARD,Rect2(slip.position+Vector2(5,7),slip.size),false,Color("0807069a"))
	draw_texture_rect(CARD,slip,false,Color("d8ccac"))
	draw_string(T.story(),Vector2(-96,-5),"老纪",HORIZONTAL_ALIGNMENT_CENTER,192,26,Color("533327"))
	draw_string(T.story(),Vector2(-94,22),"旧街收货",HORIZONTAL_ALIGNMENT_CENTER,188,19,T.print_ink())
	draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if not active: return
	draw_texture_rect_region(SHOP,Rect2(0,0,1600,704),Rect2(79,475,523,221),Color("cfc8bf"))
	draw_texture(world.get_texture(),Vector2.ZERO)
	draw_texture_rect_region(WOOD,Rect2(0,545,1600,355),Rect2(0,230,1672,371),Color("ccc1b2"))
	draw_line(Vector2(0,545),Vector2(1600,545),Color("98816b"),3.)
	Props.grounded(self,"open" if _money() else "closed",TILL if _money() else Rect2(TILL.position+Vector2(0,35),Vector2(TILL.size.x,107)),Color("c5b9a9"))
	if paid: _card()
	if (not paid and visit.offered and visit.passed>Tape.Visit.REACH*.53 and (not T.reduced or _money())) or paid and placed<1.:
		var cash:=NOTES
		var set_down:=smoothstep(.53,1.,visit.passed/Tape.Visit.REACH)
		var held_size:=cash.size.lerp(cash.size*.44,1.-set_down)
		cash=Rect2(Vector2(621,483).lerp(NOTES.get_center(),set_down)-held_size*.5,held_size)
		if grip=="cash" and not held: cash.position+=pointer-origin
		elif paid: cash.position=(cash.position+pay_from).lerp(TILL.get_center()-cash.size*.5,smoothstep(0.,1.,placed))
		if not paid and set_down>.94: Props.shadow(self,cash.get_center()+Vector2(0,52),154.)
		Props.paint(self,"cash",cash,Color(1,1,1,(1.-placed)*minf(1.,set_down*6.)))
	if _caption!="": Band.paint(self,_speech_y-8.,T.deep)
	if _arrived() and not visit.offered and _tape_box().has_point(pointer) and T.hints:
		Props.caption(self,"递给小满",Vector2(960,497),187.,T.CAPTION)
	elif _money() and NOTES.has_point(pointer) and T.hints:
		Props.caption(self,"收钱",Vector2(656,496),151.,T.CAPTION)
	elif not _arrived() and studio.p.captions: Props.caption(self,"笃、笃、笃。",Vector2(336,683),246.,T.CAPTION)
	elif paid and NOTES.has_point(pointer): Props.caption(self,"老纪　旧街收货",Vector2(677,498),349.,T.CAPTION)
	T.text(self,"×",BACK.position.x,82,T.px(T.TITLE),T.FOCUS if BACK.has_point(pointer) else T.SOFT,BACK.size.x,1)
