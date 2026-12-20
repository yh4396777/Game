extends RefCounted
const BOARD:=Rect2(360,466,32,61)
const Stock=preload("res://shop/supplies.gd")
const Terminal=preload("res://art/terminal.png")
const Props=preload("res://art/opening_objects.png")
## 开业准备及夜间支线共用场景交互点，位置统一为脚下坐标。
static func places(m) -> void:
	var s=m.s
	var f=s.flow
	var a:Dictionary=m.places
	if s.away():
		if f.stage=="walk":
			a.clear()
			a.exit=[245,1,"回家"]
			if not f.flags.has("lost"): a.well=[486,1,"废井边的路障"]
			elif not f.flags.has("plan"): a.stall=[694,1,"街边小店"]
			else: a.opening_box=[870,1,"旧街木箱"]
		elif s.harbor.area=="subway" and f.flags.has("lost") and not f.flags.has("bought_glasses"):
			a.shades=[653,1,"铜缝镜腿"]
		elif s.harbor.area in ["depot","ferry"]:
			a.records=[602 if s.harbor.area=="depot" else 699,2,"唱片匣"]
		return
	for id in a.keys():
		if not f.floor_open(s,a[id][1]): a.erase(id)
	if f.stage=="intro":
		for id in a.keys():
			if not id in ["door","closet_home","bed"]: a.erase(id)
		a.closet_home[2]="老旧储物柜"
		return
	if f.stage in ["setup","ready"]:
		for key in a.keys():
			if key not in ["door","bed","closet_home","till","shelf"]: a.erase(key)
	a.sign=[249,1,"营业牌"]
	if f.stage=="setup":
		if not f.flags.has("till"): a.till[2]="收银台底座"
		if not f.flags.has("shelf"): a.shelf[2]="薄柜墙钉"
	elif f.stage=="trading":
		var tutorial:bool=s.trade.queue.any(func(g):return g.id=="first")
		if s.market.orders or s.market.partners or (not tutorial and s.market.offer(s)):
			a.board=[422,1,"订单板"]
		a.records=[820,2,"唱机工坊"]
		if f.deliveries.any(func(row):return row.eta<=s.day.day): a.delivery=[Stock.DELIVERY_X,1,"配送箱"]
		a.counter_phone=[569,1,"订购电话"]
		a.till[2]="收银台" if s.day.shop=="open" else "理货台"

static func guide(s) -> String:
	var f=s.flow
	match f.stage:
		"intro": return "closet_home" if not f.flags.has("cabinet") else "door"
		"walk":
			if not f.flags.has("lost"): return "well"
			if not f.flags.has("plan"): return "stall"
			return "exit" if f.complete(s) else "opening_box"
		"setup":
			if not f.flags.has("till"): return "till"
			return "sign" if f.displayed(s) and f.flags.has("shelf") else "shelf"
		"ready": return "bed"
	if s.day.shop=="fresh": return "sign"
	return ""

static func draw(c:Node2D,m) -> void:
	const SIGNS:=preload("res://art/shop_signs.png")
	var s=m.s
	if not s.flow.modern: return
	if m.street.visible and s.flow.stage=="trading": preload("res://world/line_bells.gd").draw(c,m)
	if m.places.has("sign") and s.flow.stage!="setup":
		var face:=Rect2(42,10 if s.day.shop=="open" else 618,690,602)
		c.draw_texture_rect_region(SIGNS,Rect2(223,498,52,45.4),face)
	if m.places.has("board"):
		var paper:=Rect2(734,126,507,973)
		c.draw_texture_rect_region(SIGNS,Rect2(BOARD.position+Vector2(1.8,2),BOARD.size),paper,Color("080c0eb5"))
		c.draw_texture_rect_region(SIGNS,BOARD,paper,Color.WHITE if m._hover_id=="board" else Color("d4c9b5"))
	if m.places.has("records") and s.harbor.area=="depot" and s.away(): s.records.scene(c,s)
	if m.places.has("delivery"):
		var orders:={}
		for row in s.flow.deliveries:
			if row.eta<=s.day.day: orders[row.get("order",row.uid)]=true
		for i in range(mini(orders.size(),3)-1,-1,-1):
			_prop(c,Rect2(Stock.DELIVERY_X-28+i*5,553-i*11,56,62),Rect2(674,628,557,612),Color("b2a896").darkened(i*.16))
	if m.places.has("counter_phone"):
		c.draw_texture_rect_region(Terminal,Rect2(552,505,34,49),Rect2(323,57,649,804))
		if s.facilities.fixed_levels.till>=2:
			c.draw_rect(Rect2(598,525,28,16),Color("232621"))
			c.draw_rect(Rect2(600,527,24,11),Color("95bcb0"))
		if s.facilities.fixed_levels.shelf>=2:
			c.draw_rect(Rect2(713,523,101,4),Color("b99464"))
	if s.flow.stage=="intro":
		c.draw_texture_rect_region(preload("res://art/apron.png"),Rect2(364,395,46,70),Rect2(509,602,231,371),Color("b1a49c"))
	if s.flow.stage=="walk":
		_prop(c,Rect2(440,551,89,70),Rect2(36,120,560,449),Color("908986"))
		_prop(c,Rect2(829,565,75,50),Rect2(8,771,610,413),Color("948c81"))
	if m.places.has("shades"):
		for x in [641,656]: c.draw_circle(Vector2(x,571),7,Color("131516"))
		c.draw_line(Vector2(633,567),Vector2(664,567),Color("b09067"),1.5)

static func _prop(c:Node2D,target:Rect2,source:Rect2,tint:Color) -> void:
	var foot:=Vector2(target.get_center().x,target.end.y-2.)
	c.draw_set_transform(foot,0,Vector2(1,.105))
	c.draw_circle(Vector2.ZERO,target.size.x*.56,Color("0b11177a"),true,-1,true)
	c.draw_circle(Vector2.ZERO,target.size.x*.44,Color("090c11a3"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(Props,target,source,tint)
