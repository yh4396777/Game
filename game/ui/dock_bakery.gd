extends RefCounted
## 炉侧的伙房收货票。点几捆就是几捆，发车前仍可改量或退回。
const Bakery=preload("res://shop/dock_bakery.gd")
const Art=preload("res://world/bakery_art.gd")
const Access=preload("res://ui/business_access.gd")
const T=preload("res://ui/theme.gd")
const L=preload("res://ui/ledger.gd")
const Cast=preload("res://core/cast.gd")

class Wagon extends Node2D:
	var hub:=ShaderMaterial.new()

	func _init()->void:
		hub.shader=preload("res://ui/wagon_wheels.gdshader")
		material=hub

	func roll(home:float,travel:float)->void:
		position.x=home+travel
		hub.set_shader_parameter("roll",travel/46.)

	func _draw()->void:
		draw_texture_rect_region(Art.Ovens,Rect2(0,114,370,141),Art.CART)

# 签收后沿用店内脚夫。车轮着地点、手掌目标和步幅都按同一个车把算。
class Porter extends Node2D:
	const Guest=preload("res://world/keeper_3d.gd")
	const SPAN:=162.
	const HEIGHT:=284.
	const FOOT:=264.
	const DURATION:=1.15
	var worker:=Guest.new("buyer")
	var scene:=SubViewport.new()
	var time:=0.
	var rest:=0.

	func hitch(art:Node2D,still:bool)->void:
		name="Porter"
		art.add_child(self)
		rest=art.position.x
		position=Vector2(-164,249.-FOOT)
		scene.own_world_3d=true
		scene.transparent_bg=true
		scene.size=Vector2i(240,int(HEIGHT))
		scene.msaa_3d=Viewport.MSAA_2X
		add_child(scene)
		var camera:=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=2.06
		camera.position=Vector3(0,(FOOT-HEIGHT*.5)*2.06/HEIGHT,3.)
		scene.add_child(camera)
		scene.add_child(worker)
		worker.as_guest("buyer","porter")
		worker.lighting(Color("59626c"),Color("fcd49f"),.8)
		worker.set_stride(SPAN,235.)
		_process(DURATION if still else 0.)

	func _process(dt:float)->void:
		time=minf(DURATION,time+dt)
		var dist:=SPAN*smoothstep(0.,.95,time)
		get_parent().roll(rest,SPAN-dist)
		worker.perform("walk" if time<.95 else "idle",dist/SPAN,-1,0.,false,false,time)
		var arm:Node3D=worker.joints["Arm1"]
		var grip:=Vector3((164.-120.+15.)*2.06/HEIGHT,(249.-143.)*2.06/HEIGHT,arm.global_position.z)
		worker._rest_hand(arm.get_parent().to_local(grip),1.,1)
		queue_redraw()
		if time>=DURATION:
			scene.render_target_update_mode=SubViewport.UPDATE_ONCE
			set_process(false)

	func _draw()->void:
		preload("res://ui/counter_props.gd").shadow(self,Vector2(120,FOOT),115.)
		draw_texture(scene.get_texture(),Vector2.ZERO)

class Handle extends Control:
	var wagon:Wagon
	var command:Callable
	var home:float
	var held:=false
	var origin:=Vector2.ZERO

	func _release()->void:
		if not held: return
		held=false
		wagon.roll(home,0.)

	func _notification(what:int)->void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: _release()

	func _gui_input(event:InputEvent)->void:
		if event is InputEventMouseMotion and held:
			accept_event()
			if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):
				_release()
				return
			wagon.roll(home,clampf(event.position.x-origin.x,-126.,5.))
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			accept_event()
			if event.pressed:
				held=true
				origin=event.position
			elif held:
				var pull:Vector2=origin-event.position
				var depart:bool=home-wagon.position.x>=84. and pull.x>=84. and absf(pull.y)<63.
				_release()
				if depart: command.call()

static func entry(p,id:String,y:int)->void:
	var a=p.s.facilities.production.bakery
	var status:="码头伙房　·　收货票"
	if a.station!="": status="码头伙房　·　每天一车"
	if a.shipped==p.s.day.day: status="码头伙房　·　已收 %d 个"%a.count
	var b:Button=p._btn(status,"facility/dock_open:"+id,47,y,771,false,60,T.px(20))
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.draw.connect(func():
		b.draw_line(Vector2(0,-5),Vector2(766,-5),T.RULE,1.)
		if a.crate_at_home(p.s):
			b.draw_texture_rect_region(Art.TRUCK,Rect2(670,1,70,58),Art.NINE)
		elif not a.received_today(p.s):
			b.draw_texture_rect_region(Art.Loads,Rect2(658,-1,94,60),Art.CASE))

static func _cart(p,n:int,sent:bool,ready:bool,id:String)->void:
	var art:=Wagon.new()
	p.card.add_child(art)
	art.position=Vector2(L.col(p,222),258)
	var cargo:=Node2D.new()
	art.add_child(cargo)
	cargo.draw.connect(func():Art.cargo(cargo,n,sent))
	if ready:
		var handle:=Handle.new()
		handle.name="WagonHandle"
		handle.size=Vector2(92,57)
		handle.position=art.position+Vector2(0,105)
		handle.home=art.position.x
		handle.wagon=art
		handle.command=p.command.emit.bind("facility/dock_send:"+id)
		handle.mouse_default_cursor_shape=Control.CURSOR_DRAG
		p.card.add_child(handle)
	if not p.get_meta("dock_depart",false): return
	p.remove_meta("dock_depart")
	if sent: Porter.new().hitch(art,T.reduced)

static func _route(p,id:String,q:Dictionary)->void:
	var active:bool=q.station!=""
	var title:="码头早班车"
	var explain:="伙房每天收四个自烤面包，付 %d G。\n脚夫清晨来后厨装车，每趟收 %d G。\n留货不动，凑不齐就停一趟，不收钱。"%[Bakery.PRICE*Bakery.REGULAR,Bakery.WAGE]
	var call:="明早起每天送"
	if active:
		explain="明早起脚夫不再来，面包都留在后厨。\n伙房的收货票还在，以后能按天雇车。"
		call="停掉早班车"
	p._choice(title,explain,call,"facility/"+("dock_stop:" if active else "dock_start:")+id,"再想想")
	p.card.set_meta("cart_quote",q)

static func show(p,id:String,mode:String,n:int)->void:
	var a=p.s.facilities.production.bakery
	var q:Dictionary=a.quote(p.s,id,n)
	if not q or (mode=="route" and a.trips<2):
		p._card("回炉边看看收货票。",720,192)
		return
	if mode=="route":
		_route(p,id,q)
		return
	var active:bool=q.station!=""
	var closed:bool=p.s.day.shop!="fresh"
	var sent:bool=q.sent
	var complete:bool=closed or sent
	var net:int=Bakery.PRICE*(a.count if sent else n)-Bakery.WAGE
	var high:bool=a.trips>=2
	var size:=738 if high and not complete else (535 if complete and a.trips==0 else 631)
	L.open(p,"码头伙房　·　面包",909,size,1118,size)
	p.card.set_meta("cart_quote",q)
	var name:String=Cast.person(a.source).name
	var headline:="%s捎的票　·　今天最多收 %d 个"%[name,q.max]
	if closed and not sent: headline="今天的车走了，明早再看收货票。"
	elif sent: headline="伙房签收 %d 个　·　实收 %d G"%[a.count,net]
	L.label(p,headline,51,108,808,56,21,T.MINT if sent else T.PAPER)
	if complete:
		var note:="脚钱 %d G。今晚干船坞还箱，车上能捎一人。"%Bakery.WAGE if sent else "脚夫只在开门前来装货。"
		if sent and a.crate_at_home(p.s): note="脚钱 %d G。九号箱已经送回来了。"%Bakery.WAGE
		L.label(p,note,51,170,800,49,18,T.SOFT)
	else:
		L.label(p,"后厨和包里有 %d 个能装车，留货不动。"%q.available if q.available else "只收后厨和包里的自烤面包，留货不动。",51,171,791,47,18,T.SOFT)
		if q.reason=="":
			var terms:="今晚干船坞还箱，车上能捎一人。"
			if q.basis>0: terms="用料 %d G。"%q.basis+terms
			L.label(p,terms,51,225,804,46,18,T.SOFT)
	var loaded:int=a.count if sent else (0 if closed else mini(n,int(q.available/2)*2))
	if not complete:
		for j in int(q.max/2):
			var qty:=(j+1)*2
			var b:=L.button(p,"%d 个"%qty,"facility/dock_size:%s:%d"%[id,qty],48,289+j*74,146,false,59,20)
			L.mark(b,n==qty)
			b.accessibility_name="装 %d 个面包"%qty+("，已选" if n==qty else "")
			if n==qty: b.set_meta("entry",true)
		L.right(p,"货款  %d G"%(n*Bakery.PRICE),593,303,267,49,19)
		L.right(p,"脚钱  −%d G"%Bakery.WAGE,593,362,267,49,19,T.SOFT)
		L.right(p,"可收  %d G"%net,593,423,267,52,21,T.MINT)
	_cart(p,loaded,sent,q.reason=="",id)
	if not complete or a.trips>0: p._line(516)
	if not complete:
		var note:String=q.reason if q.reason!="" else "发车后不能取回。"
		L.label(p,note,51,536,491,59,18,T.SOFT if q.reason=="" else T.RUST)
		var go:=L.button(p,"雇脚夫送货","facility/dock_send:"+id,564,536,303,true,61,20)
		go.disabled=q.reason!=""
	elif a.trips==1:
		L.label(p,"伙房回票　「再送一车，咱们就能谈常供了。」",51,534,810,60,19)
	if complete: L.focus_close(p,"回炉边")
	if high:
		if not complete: p._line(613)
		var y:=536 if complete else 631
		var text:="伙房回票　「以后每天送四个，成吗？」"
		if active: text="脚夫每天清早到后厨收四个面包。"
		L.label(p,text,51,y,559,61,18,T.SOFT)
		L.button(p,"停早班车…" if active else "谈常供…","facility/dock_terms:%s:%d"%[id,n],612,y,252,false,61,20)

static func _ticket(id:String,n:int)->String:
	return "use:%s:cart:%d"%[id,n]

static func back(g,id:String,mode:String,n:int)->void:
	g.show_page("facilities",_ticket(id,n) if mode=="route" else "use:"+id)
	var key:="facility/"+("dock_terms:%s:%d"%[id,n] if mode=="route" else "dock_open:"+id)
	for b in g.panel._choices:
		if b.get_meta("intent","")==key: b.grab_focus()

static func act(g,param:String)->void:
	var p=g.panel
	var a=g.s.facilities.production.bakery
	var id:=param.get_slice(":",1)
	if not Access.offered(p,"facility/"+param) or not a.accessible(g.s,id) or p.arg.get_slice(":",1)!=id: return
	var op:=param.get_slice(":",0)
	var n:=int(param.get_slice(":",2))
	var offer:Dictionary=p.card.get_meta("cart_quote",{})
	var err:=""
	if op=="dock_open" and p.arg=="use:"+id:
		g.show_page("facilities",_ticket(id,2))
		return
	if not offer: return
	if op=="dock_size":
		g.show_page("facilities",_ticket(id,n))
		for b in p._choices:
			if b.get_meta("intent","")=="facility/"+param: b.grab_focus()
		return
	if op=="dock_terms":
		g.show_page("facilities","use:%s:route:%d"%[id,n])
		return
	if op=="dock_send":
		err=a.send(g.s,id,offer)
		if err=="": p.set_meta("dock_depart",true)
	elif op in ["dock_start","dock_stop"]:
		err=a.schedule(g.s,id,offer,op=="dock_start")
	else: return
	if err=="":
		g.notice.hide()
		g.s.changed()
		g._sync()
		g.checkpoint()
	g.show_page("facilities",_ticket(id,2))
	if err!="": g.toast(err)
