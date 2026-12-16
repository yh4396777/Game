extends RefCounted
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
			if not id in ["door","closet_home","bed","build"]: a.erase(id)
		a.closet_home[2]="老旧储物柜"
		a.build[2]="简易工作台"
		return
	a.sign=[363,1,"营业牌"]
	if f.stage=="setup":
		if not f.flags.has("till"): a.till[2]="收银台底座"
		if not f.flags.has("shelf"): a.shelf[2]="薄柜墙钉"
	elif f.stage=="trading":
		a.board=[422,1,"订单板"]
		a.records=[820,2,"唱机工坊"]
		a.delivery=[977,1,"配送箱"]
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
			return "shelf" if s.inv.list_at("shelf").is_empty() else "sign"
		"ready": return "bed"
	if s.day.shop=="fresh": return "sign"
	return ""

static func draw(c:Node2D,m) -> void:
	var s=m.s
	if not s.flow.modern: return
	if m.street.visible and s.flow.stage=="trading": preload("res://world/line_bells.gd").draw(c,m)
	if m.places.has("board"):
		c.draw_rect(Rect2(404,491,37,45),Color("45372c"))
		for i in 3:
			c.draw_set_transform(Vector2(410+i*7,495+i*6),.12-.09*i)
			c.draw_rect(Rect2(0,0,17,22),Color("b6a488"))
			c.draw_circle(Vector2(9,2),1.35,Color("742d21"))
			for j in 3: c.draw_line(Vector2(3,6+4*j),Vector2(11+j,6+4*j),Color("675845"),.6)
		c.draw_set_transform(Vector2.ZERO)
	if m.places.has("records") and s.harbor.area=="depot" and s.away(): s.records.scene(c,s)
	if m.places.has("delivery"):
		_prop(c,Rect2(948,548,59,67),Rect2(674,628,557,612),Color("b2a896"))
	if s.flow.stage=="walk":
		_prop(c,Rect2(440,551,89,70),Rect2(36,120,560,449),Color("908986"))
		_prop(c,Rect2(636,517,103,98),Rect2(644,15,604,578),Color("bbab91"))
		# 挂在瓶架前沿，老雷走到摊前时手和肩都不会遮住价格。
		c.draw_set_transform(Vector2(658,558),-.06,Vector2(.5,.5))
		c.draw_rect(Rect2(-34,-14,71,35),Color("1a1110c4"))
		c.draw_rect(Rect2(-36,-17,71,35),Color("bca377"))
		c.draw_circle(Vector2(-30,-11),2.3,Color("6c472b"))
		c.draw_string(preload("res://ui/theme.gd").FONT,Vector2(-30,10),"80 G",HORIZONTAL_ALIGNMENT_CENTER,62,24,Color("352619"))
		c.draw_set_transform(Vector2.ZERO)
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
