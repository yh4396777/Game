extends RefCounted
const BOARD:=Rect2(360,466,32,61)
const WALK_OBJECTS:={
	"exit":Rect2(201,526,78,89), "well":Rect2(440,551,89,70),
	"stall":Rect2(622,508,96,107), "opening_box":Rect2(829,565,75,50),
}
const Stock=preload("res://shop/supplies.gd")
const Growth=preload("res://shop/growth.gd")
const Access=preload("res://ui/business_access.gd")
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
		elif s.harbor.area=="subway":
			a.broker=[760,0,"旧货商 · 买卖与回购"]
			if f.flags.has("lost") and s.inv.field.state("shades")=="market":
				a.shades=[653,1,"失物摊 · 铜缝镜腿"]
		elif s.harbor.area in ["depot","ferry"]:
			a.records=[602 if s.harbor.area=="depot" else 699,2,"唱片匣"]
		return
	for id in a.keys():
		if not f.floor_open(s,a[id][1]): a.erase(id)
	if f.stage=="intro":
		a.clear()
		if not f.flags.has("mobile"): a.bedside=[343,2,"床头的手机"]
		elif not f.flags.has("read_tip"): return
		elif not f.flags.has("bag"): a.closet_home=[403,2,"旧背包"]
		else: a.door=[305,1,"临街门"]
		return
	if f.stage in ["setup","ready"]:
		for key in a.keys():
			if key not in ["door","bed","closet_home","till","shelf"]: a.erase(key)
	a.sign=[249,1,"营业牌"]
	if f.stage=="setup":
		a.erase("bed")
		if not f.flags.has("till"): a.till[2]="收银台底座"
		if not f.flags.has("shelf"): a.shelf[2]="薄柜墙钉"
		if not f.flags.has("prints"): a.erase("till")
		if not f.flags.has("till"): a.erase("shelf")
		if not f.flags.has("shelf") or not f.displayed(s): a.erase("sign")
	elif f.stage=="trading":
		a.kitchen[2]=s.inv.bin_name("kitchen")
		a.shelf[2]="主陈列柜"
		if f.guiding(s) and s.day.shop=="fresh": a.erase("bed")
		if s.market.orders or s.market.debt or s.market.partner_count(s)>0 or s.market.offer(s):
			a.board=[422,1,"订单板"]
		if Growth.allows(s,"records"): a.records=[820,2,"唱机工坊"]
		if not Access.allows(s,"build"): a.erase("build")
		if Access.allows(s,"desk","rack"): a.handbench=[578,2,"手作台"]
		a.erase("yard")
		if f.deliveries.any(func(row):return row.eta<=s.day.day): a.delivery=[Stock.DELIVERY_X,1,"配送箱"]
		if Growth.allows(s,"phone"): a.counter_phone=[569,1,"订购电话"]
		a.till[2]="收银台" if s.day.shop=="open" else "理货台"

static func guide(s) -> String:
	var f=s.flow
	match f.stage:
		"intro":
			if not f.flags.has("mobile"): return "bedside"
			if not f.flags.has("read_tip"): return ""
			return "closet_home" if not f.flags.has("bag") else "door"
		"walk":
			if not f.flags.has("lost"): return "well"
			if not f.flags.has("plan"): return "stall"
			return "exit" if f.complete(s) else "opening_box"
		"setup":
			if not f.flags.has("prints"): return ""
			if not f.flags.has("till"): return "till"
			return "sign" if f.displayed(s) and f.flags.has("shelf") else "shelf"
		"ready": return "bed"
	if s.day.shop=="fresh": return "sign"
	if s.day.shop=="open": return "till"
	return ""

static func draw(c:Node2D,m) -> void:
	const SIGNS:=preload("res://art/shop_signs.png")
	var s=m.s
	if not s.flow.modern: return
	if m.street.visible and s.flow.stage=="trading" and (not s.harbor.roaming or s.harbor.trail.at==s.harbor.trail.HOME): preload("res://world/line_bells.gd").draw(c,m)
	if m.places.has("sign"):
		if s.flow.stage=="setup":
			# 玻璃上只留下两截挂链，装好后与同一对铆钉对齐。
			for x in [159,548]:
				c.draw_texture_rect_region(SIGNS,Rect2(223+(x-42)*.0754,498,5.4,16),Rect2(x,17,71,212),Color(1.65,1.42,1.13))
		else:
			var face:=Rect2(42,10 if s.day.shop=="open" else 618,690,602)
			c.draw_texture_rect_region(SIGNS,Rect2(223,498,52,45.4),face)
	if m.places.has("board"):
		var paper:=Rect2(734,126,507,973)
		c.draw_texture_rect_region(SIGNS,Rect2(BOARD.position+Vector2(1.8,2),BOARD.size),paper,Color("080c0eb5"))
		c.draw_texture_rect_region(SIGNS,BOARD,paper,Color.WHITE if m._hover_id=="board" else Color("d4c9b5"))
	if m.places.has("records") and s.harbor.area=="depot" and s.away(): s.records.scene(c,s)
	if not s.away() and Growth.allows(s,"workshop"):
		const Decor=preload("res://world/district_decor.gd")
		var on:bool=m.places.has("handbench")
		if on:
			c.draw_texture_rect(m._bloom,Rect2(571,357,106,81),false,Color("ffca7b73"))
			c.draw_texture_rect(m._bloom,Rect2(552,399,109,19),false,Color("ffda9368"))
		c.draw_texture_rect(m._bloom,Rect2(606,406,36,6),false,Color("0b1117a6"))
		c.draw_texture_rect_region(Decor.PROPS,Rect2(612,380,24,30),Decor.SAMPLES.lamp,Color.WHITE if on else Color("4f535b"))
	if m.places.has("delivery"):
		var orders:={}
		for row in s.flow.deliveries:
			if row.eta<=s.day.day: orders[row.order]=true
		for i in range(mini(orders.size(),3)-1,-1,-1):
			_prop(c,Rect2(Stock.DELIVERY_X-28+i*5,553-i*11,56,62),Rect2(674,628,557,612),Color("b2a896").darkened(i*.16))
	if m.places.has("counter_phone"):
		c.draw_texture_rect_region(Terminal,Rect2(552,505,34,49),Rect2(323,57,649,804))
		if s.facilities.fixed_levels.till>=2:
			c.draw_rect(Rect2(598,525,28,16),Color("232621"))
			c.draw_rect(Rect2(600,527,24,11),Color("95bcb0"))
		if s.facilities.fixed_levels.shelf>=2:
			c.draw_rect(Rect2(713,523,101,4),Color("b99464"))
	if s.flow.stage=="walk":
		_prop(c,WALK_OBJECTS.well,Rect2(36,120,560,449),Color("908986"))
		_prop(c,WALK_OBJECTS.opening_box,Rect2(8,771,610,413),Color("948c81"))
	if m.places.has("broker"): s.records.counter.scene(c,m.places.has("shades"))

static func _prop(c:Node2D,target:Rect2,source:Rect2,tint:Color) -> void:
	var foot:=Vector2(target.get_center().x,target.end.y-2.)
	c.draw_set_transform(foot,0,Vector2(1,.105))
	c.draw_circle(Vector2.ZERO,target.size.x*.56,Color("0b11177a"),true,-1,true)
	c.draw_circle(Vector2.ZERO,target.size.x*.44,Color("090c11a3"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(Props,target,source,tint)
