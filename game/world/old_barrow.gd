extends RefCounted
## 门左的货车和门右接水的瓶子各有落脚处，不盖住营业牌和拉环。
const GOODS=preload("res://ui/icons.gd")
const PLANK=preload("res://art/quay_goods.png")
const PLATTER=preload("res://art/quay_table.png")
const CART=preload("res://art/west_lane/frontage_objects.png")
const STALL:=Rect2(171,545,91,69)
const EAVES:=Rect2(370,561,42,52)
const CART_CUT:=Rect2(28,529,713,478)
const BOARD:=Rect2(0,144,1536,273)
const CASH:=Rect2(0,525,523,429)
const PAN:=Rect2(22,184,838,298)
const BOX:=Rect2(892,31,629,474)

static func stall(c:CanvasItem,m)->void:
	var tint:=Color("ecdfcc") if m._hover_id=="old_barrow" else Color("c4b9a7")
	c.draw_texture_rect_region(CART,Rect2(170,562,83,55),CART_CUT,tint)
	c.draw_texture_rect_region(PLANK,Rect2(166,556,99,15),BOARD,tint)
	var n=m.s.neighbours
	var x:=168.
	if m.s.foley.delivered and n.theatre.uid=="":
		GOODS.stock(c,"turntable",Rect2(x,535,35,27),tint,false,0,1.)
		x+=36.
	for k in ["desk_fan","lamp","receiver","tin","bird_neon","scrap_radio","bottle","cell","crate","cup","umbrella","watch","grain","bulb"]:
		if n.stock_day.get(k,0)==m.s.day.day: continue
		GOODS.stock(c,k,Rect2(x,536,23,25),tint,false,0,1.)
		x+=23.
		if x>242.: break

static func jug(c:CanvasItem,m)->void:
	var tint:=Color("fff4e3") if m._hover_id=="eaves_jug" else Color("d5c4ab")
	c.draw_texture_rect_region(PLATTER,Rect2(369,594,44,19),PAN,tint)
	GOODS.stock(c,"raw",Rect2(372,561,34,44),tint,false,0,1.)

# 一楼近景有独立镜头。把剖面里的同一批货投到窗边，收摊时把等候位还给来客。
const CART_ZONE:=Rect2(169,470,230,181)
const JUG_ZONE:=Rect2(682,539,93,103)
const DEPTH:=11.91
const BACK:=13.22
const LOCAL:={"old_barrow":Rect2(164,532,108,86),"eaves_jug":Rect2(368,559,46,55)}
var props:={}
var painters:={}
var shadows:={}
var guests:=[]
var last_stock:=""

func mount(room,soft:Texture2D)->void:
	for id in LOCAL:
		var paint:=Node2D.new()
		var zone:Rect2=CART_ZONE if id=="old_barrow" else JUG_ZONE
		var scale:Vector2=(zone.size*2.)/LOCAL[id].size
		paint.position=-LOCAL[id].position*scale
		paint.scale=scale
		var image:Texture2D=room._surface(Vector2i(zone.size*2.),paint,_paint.bind(room,id,paint),false)
		painters[id]=paint
		props[id]=room._plane(image,zone,DEPTH,7)
		props[id].hide()
		shadows[id]=room._plane(soft,Rect2(zone.position.x-19,zone.end.y-23,zone.size.x+38,32),DEPTH+.3,5)
		shadows[id].modulate=Color("030303ee")
		shadows[id].hide()

func _paint(room,id:String,paint:Node2D)->void:
	if not room._shop: return
	if id=="old_barrow": stall(paint,room._shop)
	else: jug(paint,room._shop)

func sync(room,m)->void:
	guests.clear()
	var has_cart:bool=m.places.has("old_barrow")
	var stamp:=str(hash([m.s.day.day,m.s.neighbours.stock_day,m.s.foley.delivered,m.s.neighbours.theatre.uid])) if has_cart else ""
	for id in props:
		var show:bool=m.places.has(id)
		var refresh:bool=show and (not props[id].visible or id=="old_barrow" and stamp!=last_stock)
		props[id].visible=show
		shadows[id].visible=show
		if not show: continue
		if refresh:
			painters[id].get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
			painters[id].queue_redraw()
		props[id].modulate=Color("ffeecf") if m._hover_id==id else Color("d9d9d4")
		room._pins[id]=room.projected(props[id].global_position)
	last_stock=stamp
	if not has_cart: return
	var buyer:String=m.s.neighbours.theatre.visitor(m.s)
	_place(room,"dealer",274. if buyer=="" else 242.)
	if buyer!="": _place(room,buyer,344.)

func _place(room,id:String,x:float)->void:
	var actor=room._waiting[guests.size()]
	var height:=264. if id=="dealer" else 275.
	var y:float=room.MID.y+room.FLOOR_OFFSET/BACK
	guests.append(Rect2(x-43.,y-height,86.,height))
	actor.visible=true
	actor.as_guest("vendor" if id=="dealer" else "buyer",id,id)
	actor.position=room._point(x,y,BACK)
	actor.scale=Vector3.ONE*height*room._unit(BACK)/1.7
	actor.lighting(Color(.61,.68,.77),Color(.28,.24,.19),.87)
	actor.set_stride(160.,height)
	actor.perform("idle",.0,1,.0,false,true,room.clock+.006*x)
	for material in [actor.surface,actor.finish,actor.complexion]:
		material.set_shader_parameter("air",.06)
		material.set_shader_parameter("window_light",Vector4(.16,.19,.24,-.9))

func target(room,screen:Vector2)->String:
	var point:Vector2=room._local_point(screen,DEPTH)
	if room._pins.has("eaves_jug") and JUG_ZONE.has_point(point): return "eaves_jug"
	if room._pins.has("old_barrow"):
		if CART_ZONE.has_point(point): return "old_barrow"
		for seat:Rect2 in guests:
			if seat.has_point(room._local_point(screen,BACK)): return "old_barrow"
	return ""
