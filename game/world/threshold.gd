extends RefCounted
const BOARD:=Rect2(360,466,32,61)
const WALK_OBJECTS:={
	"exit":Rect2(201,526,78,89), "well":Rect2(440,551,89,70),
	"stall":Rect2(621,520,99,95), "opening_box":Rect2(829,565,75,50),
}
const Stock=preload("res://shop/supplies.gd")
const Growth=preload("res://shop/growth.gd")
const Access=preload("res://ui/business_access.gd")
const Terminal=preload("res://art/terminal.png")
const STEPS=preload("res://art/gangway.png")
const TREAD=preload("res://art/pilot_wharf.png")
const Props=preload("res://art/opening_objects.png")
const Landmarks=preload("res://world/shop_landmarks.gd")
const Cart=preload("res://world/old_barrow.gd")
## 开业准备及夜间支线共用场景交互点，位置统一为脚下坐标。
static func places(m) -> void:
	var s=m.s
	var f=s.flow
	var a:Dictionary=m.places
	if s.away():
		if f.stage=="walk":
			a.clear()
			a.exit=[245,1,"回家"]
			match f.guide(s):
				"well": a.well=[460,1,"废井边的路障"]
				"stall": a.stall=[745,1,"街边水摊"]
				_: a.opening_box=[870,1,"旧食堂木箱"]
		elif s.harbor.area=="subway":
			a.broker=[760,0,"旧货商 · 买卖与回购"]
			if f.flags.has("lost") and s.inv.field.state("shades")=="market":
				a.shades=[653,1,"失物摊 · 铜缝镜腿"]
		elif s.harbor.area in ["depot","ferry"]:
			a.records=[602 if s.harbor.area=="depot" else 699,2,s.records.table_name(s)]
		return
	for id in a.keys():
		if not f.floor_open(s,a[id][1]): a.erase(id)
	var papers:="合照和住院单" if s.pickup.photo_on>0 else "床头的住院单"
	if f.stage=="intro":
		a.clear()
		a.family_print=[250,2,papers]
		match f.guide(s):
			"bedside": a.bedside=[343,2,"床头的手机"]
			"closet_home": a.closet_home=[403,2,"旧背包"]
			"door": a.door=[305,1,"临街门"]
		return
	if f.stage in ["setup","ready"]:
		for key in a.keys():
			if key not in ["door","bed","closet_home","till","shelf"]: a.erase(key)
	if f.floor_open(s,2): a.family_print=[250,2,papers]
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
		if s.neighbours.can_try_door(s): a.shutter_pull=[352,1,"卷闸拉环"]
		if s.neighbours.barrow(s): a.old_barrow=[s.neighbours.CART_X,1,"老纪的旧货摊"]
		if s.neighbours.catch_day and s.neighbours.closed_shop(s): a.eaves_jug=[s.neighbours.JUG_X,1,"檐下的雨水"]
		if Growth.allows(s,"records"): a.records=[820,2,"唱机工坊"]
		if not Access.allows(s,"build"): a.erase("build")
		if Access.allows(s,"desk","rack"): a.handbench=[s.neighbours.theatre.BENCH_X,2,"手作台"]
		a.erase("yard")
		if s.coast.dock_open(s): a.pilot=[1497,1,"登船"]
		if f.deliveries.any(func(row):return row.eta<=s.day.day): a.delivery=[Stock.DELIVERY_X,1,"配送箱"]
		if Growth.allows(s,"phone"): a.counter_phone=[569,1,"订购电话"]
		a.till[2]="收银台" if s.day.shop=="open" else "理货台"

static func guide(s) -> String:
	return s.flow.guide(s)

# 鼠标点的是实物，键盘只说眼前这一步。远处不显示会作用于另一件物品的 E。
const APPROACH := {
	"bedside":["走到床头","拿起手机"],"closet_home":["走到柜边","背上旧包"],
	"door":["走到临街门","去旧街"],"well":["走到废井边","查看路障"],
	"stall":["走到水摊","看看水价"],"opening_box":["走到木箱旁","翻开木箱"],
	"exit":["回到街灯下","带货回家"],"till":["走到柜台","装收银机"],
	"shelf":["走到柜台右侧","架起薄柜"],"sign":["走到门边","挂营业牌"],
	"bed":["走到床边","休息"]
}

static func approach(m,id:String) -> Array:
	var s=m.s
	if not APPROACH.has(id) or not m.places.has(id) or id!=guide(s): return ["",0]
	var spot:Array=m.places[id]
	if spot[1]>s.level: return ["上楼",KEY_W]
	if spot[1]<s.level: return ["下楼",KEY_S]
	if m.nearby()!=id:
		return [APPROACH[id][0],KEY_A if spot[0]<m.player.position.x else KEY_D]
	if id=="shelf" and s.flow.flags.has("shelf"):
		return ["摆第一件货" if s.inv.owned().any(s.flow.opening_product) else "查看薄柜",KEY_E]
	if s.flow.stage=="trading":
		if id=="till": return ["接待",KEY_E]
		if id=="sign": return ["翻牌",KEY_E]
	return [APPROACH[id][1],KEY_E]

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
			var width:=52.*cos(m.hand_pull*1.51) if m.hand_at=="sign" else 52.
			c.draw_texture_rect_region(SIGNS,Rect2(249-width*.5,498,width,45.4),face)
	const Chain=preload("res://world/door_chain.gd")
	if m.places.has("sign") and Chain.hangs(s):
		var tension:float=m.hand_pull if m.hand_at=="shutter_pull" else 0.
		Chain.draw(c,Vector2(352,483),.42,tension,0.,m.places.has("shutter_pull"))
	if m.places.has("board"):
		var paper:=Rect2(734,126,507,973)
		c.draw_texture_rect_region(SIGNS,Rect2(BOARD.position+Vector2(1.8,2),BOARD.size),paper,Color("080c0eb5"))
		c.draw_texture_rect_region(SIGNS,BOARD,paper,Color.WHITE if m._hover_id=="board" else Color("d4c9b5"))
	if m.places.has("old_barrow"): Cart.stall(c,m)
	if m.places.has("eaves_jug"): Cart.jug(c,m)
	if m.places.has("records") and s.harbor.area=="depot" and s.away(): s.records.scene(c,s)
	if not s.away() and Growth.allows(s,"workshop"):
		Landmarks.bench(c,m._bloom,m.places.has("handbench"),not s.bench.generator.is_empty(),s.power.energy>0)
	Landmarks.delivery(c,m._bloom,s)
	if m.places.has("pilot"):
		_gangway(c,m.house.HATCH,m._bloom)
	if m.places.has("counter_phone"):
		c.draw_texture_rect_region(Terminal,Rect2(552,505,34,49),Rect2(323,57,649,804))
		if s.facilities.fixed_levels.till>=2:
			c.draw_rect(Rect2(598,525,28,16),Color("232621"))
			c.draw_rect(Rect2(600,527,24,11),Color("95bcb0"))
		if s.facilities.fixed_levels.shelf>=2:
			c.draw_rect(Rect2(713,523,101,4),Color("b99464"))
	if s.flow.stage=="walk":
		_prop(c,WALK_OBJECTS.well,Rect2(36,120,560,449),Color("908986"))
		_closed_case(c)
	if m.places.has("broker"): s.records.counter.scene(c,m.places.has("shades"),s)

static func _gangway(c:CanvasItem,hatch:Vector2,pool:Texture2D)->void:
	# 甲板在种植槽后，上船的铁梯从槽前落到脚边。人物仍在扶手前景。
	var origin:=hatch+Vector2(11,-16)
	var old_steps:=Rect2(433,403,693,609)
	c.draw_texture_rect(pool,Rect2(origin+Vector2(-90,60),Vector2(70,13)),false,Color("06090bbb"))
	c.draw_set_transform(origin,0.,Vector2(-1,1))
	c.draw_texture_rect_region(STEPS,Rect2(-2,2,70,75),old_steps,Color("03070ae4"))
	c.draw_texture_rect_region(STEPS,Rect2(0,0,70,75),old_steps,Color(1.9,1.69,1.39))
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(pool,Rect2(origin+Vector2(-46,2),Vector2(60,59)),false,Color("efb16932"))
	# 磨亮的踏边与外港跳板同料，灯下露出一条旧漆。
	c.draw_texture_rect_region(TREAD,Rect2(origin+Vector2(-73,66),Vector2(21,3)),Rect2(821,618,195,29),Color("e5d1b0"))

# 和近景使用同一块搭扣，木盖落在箱沿上。清仓单钉在盖板上方。
static func _closed_case(c:Node2D)->void:
	const TICKET=preload("res://art/freight_slip.png")
	var r:Rect2=WALK_OBJECTS.opening_box
	var tint:=Color("948c81")
	c.draw_set_transform(Vector2(r.get_center().x,r.end.y-2.),0.,Vector2(1,.105))
	c.draw_circle(Vector2.ZERO,42.,Color("0b111798"),true,-1.,true)
	c.draw_set_transform(r.position,0.,r.size/Vector2(610.,413.))
	c.draw_texture_rect_region(Props,Rect2(0,132,610,281),Rect2(8,903,610,281),tint)
	c.draw_texture_rect_region(Props,Rect2(0,65,610,109),Rect2(8,771,610,109),tint)
	c.draw_texture_rect_region(Props,Rect2(288,151,85,118),Rect2(296,922,85,118),Color("b7a186"))
	c.draw_texture_rect_region(TICKET,Rect2(203,84,165,37),Rect2(0,0,1122,789),Color("bbb2a1"))
	c.draw_set_transform(Vector2.ZERO)

static func _prop(c:Node2D,target:Rect2,source:Rect2,tint:Color) -> void:
	var foot:=Vector2(target.get_center().x,target.end.y-2.)
	c.draw_set_transform(foot,0,Vector2(1,.105))
	c.draw_circle(Vector2.ZERO,target.size.x*.56,Color("0b11177a"),true,-1,true)
	c.draw_circle(Vector2.ZERO,target.size.x*.44,Color("090c11a3"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(Props,target,source,tint)
