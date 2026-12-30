extends RefCounted
## 非行走用例的起点：把夹具放在牌前，仍通过真实的按下、松开和确认输入。
static func by_sign(g)->void:
	g.panel.clear()
	g.s.level=1
	g.s.feet=Vector2(249,615)
	g.world.cancel_walk()
	g._sync(true)
	g.grip.attend(g,"sign")

# 其他测试建立已走到实物前的起点；首日、手机和委托用例另走实际路线。
static func stand(g,id:String)->bool:
	g.panel.clear()
	g.world.cancel_walk()
	g._sync(true)
	if not g.world.places.has(id): return false
	var place:Array=g.world.places[id]
	g.s.level=place[1]
	g.s.feet=Vector2(place[0],765-150*g.s.level)
	g._sync(true)
	g.step(1./60.)
	return g.world.nearby()==id

# 同层全程用移动轴，楼梯按上下键。途中一旦有人替玩家指定目标或自动打开界面就失败。
static func walk(g,id:String)->bool:
	if not g.world.places.has(id) or g.panel.visible: return false
	var place:Array=g.world.places[id]
	for i in 1600:
		if g.panel.visible or g.world.goal!="": return false
		if g.world.stair or g.world.destination>=0: g.step(1./60.)
		elif g.s.level!=place[1]:
			tap(g,KEY_W if g.s.level<place[1] else KEY_S)
			g.step(1./60.)
		else:
			var dx:float=place[0]-g.s.feet.x
			if absf(dx)<3.:
				g.step(1./60.)
				return g.world.nearby()==id
			g.step(1./60.,signi(roundi(dx)))
	return false

static func open_book(g,key:int)->bool:
	if not stand(g,"till"): return false
	tap(g,KEY_E)
	if g.panel.page!="counter_stock" or not g.panel.counter_tools: return false
	tap(g,key)
	return g.panel.page==("coast" if key==KEY_V else "neighbours")

static func button(g,code:int,down:bool)->void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.keycode=code
	ev.pressed=down
	g.get_viewport().push_input(ev,true)

static func tap(g,code:int)->void:
	button(g,code,true)
	button(g,code,false)

static func hold(g,steps:=44)->void:
	button(g,KEY_E,true)
	for i in steps: g.step(1./60.)
	button(g,KEY_E,false)

static func open(g)->void:
	by_sign(g)
	tap(g,KEY_E)
	tap(g,KEY_ENTER)

static func mouse(g,point:Vector2,down:bool)->void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=point
	ev.global_position=point
	ev.pressed=down
	g.get_viewport().push_input(ev,true)

static func move(g,point:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=point
	ev.global_position=point
	g.get_viewport().push_input(ev,true)
