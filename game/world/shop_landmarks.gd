extends RefCounted
## 屋里同一盏灯和同一排副柜。只有订过整箱货，檐下才留下港口的铁箱。
## 这里只看已经存在的实物，不创建库存，不领取，也不改变交互范围。
const Art=preload("res://ui/icons.gd")
const Decor=preload("res://world/district_decor.gd")
const Studies=preload("res://ui/workbench_studies.gd")
const Stock=preload("res://shop/supplies.gd")
const Case=preload("res://art/walnut_case.png")
const BENCH_FOOT:=Vector2(624,421)
const DELIVERY_FOOT:=Vector2(Stock.DELIVERY_X,615)
const LEDGE_Y:=534.3
const ROW_SLOTS:=5
const ENAMEL:=Color("91877e")
const BRASS:=Color("ffd284")
const SHADE:=Color("080b0eaf")

static func _pool(c:CanvasItem,bloom:Texture2D,at:Vector2,size:Vector2,color:Color)->void:
	c.draw_texture_rect(bloom,Rect2(at-size*.5,size),false,color)

static func bench(c:CanvasItem,bloom:Texture2D,on:bool,generator:bool,powered:bool)->void:
	var base:=BENCH_FOOT
	if on:
		_pool(c,bloom,base-Vector2(15,19),Vector2(154,103),Color("ffca7b61"))
		_pool(c,bloom,base-Vector2(21,2),Vector2(103,17),Color("ffd39198"))
		_pool(c,bloom,base+Vector2(-6,41),Vector2(125,12),Color("e6aa5b38"))
	# 装好电机后，接线从灯座后面经过，线轴让出机脚的位置。
	if generator:
		preload("res://ui/dynamo_draw.gd").mount(c,powered)
	else:
		var hue:=Color("e3b77f") if on else Color("636773")
		var roll:=Rect2(589,406,14,16)
		_pool(c,bloom,roll.get_center()+Vector2(1.,7.),Vector2(23,5),Color("0b1014ed"))
		var wire:=PackedVector2Array([Vector2(597,412),Vector2(604,416),Vector2(607,421),Vector2(607,426),Vector2(605,430),Vector2(601,429),Vector2(600,427)])
		c.draw_polyline(wire,Color("221e1c"),1.45,true)
		c.draw_polyline(wire,hue.darkened(.24),.55,true)
		Studies.draw(c,"wire",roll,hue)
	_pool(c,bloom,base-Vector2(0,1),Vector2(36,7),Color("060b10ee"))
	var lamp:=Rect2(base-Vector2(15,36.5),Vector2(30,37))
	c.draw_texture_rect_region(Decor.PROPS,lamp,Decor.SAMPLES.lamp,Color.WHITE if on else Color("50565d"))
	if on:
		_pool(c,bloom,base-Vector2(0,15),Vector2(19,14),Color("ffac4692"))
		_pool(c,bloom,base-Vector2(0,15),Vector2(6,6),Color("fff4cf"))

static func sideboard_row(stock:Array)->Array:
	# 让不同来货先各露一件，再用余位补同种货。顺序不改柜内摆放与扣货顺序。
	var shown:=[]
	var rest:=[]
	var kinds:={}
	for item in stock:
		if kinds.has(item.kind):
			rest.append(item)
			continue
		kinds[item.kind]=true
		shown.append(item)
		if shown.size()==ROW_SLOTS: return shown
	shown.append_array(rest.slice(0,ROW_SLOTS-shown.size()))
	return shown

static func sideboard(c:CanvasItem,bloom:Texture2D,stock:Array,tint:Color,for_sale:bool)->void:
	# 副柜钉在水槽上方。和主柜同木，但只一层，货品不会挡住灶台和右侧楼梯。
	var bay:=Rect2(827,501,123,36)
	_pool(c,bloom,Vector2(888,536),Vector2(157,22),SHADE)
	c.draw_texture_rect_region(Case,Rect2(829,503,123,36),Rect2(0,0,836,232),SHADE)
	c.draw_texture_rect_region(Case,bay,Rect2(0,0,836,232),tint*Color("dad3c8"))
	c.draw_texture_rect_region(Case,Rect2(947,501,3,36),Rect2(1649,0,23,232),tint)
	if for_sale:
		_pool(c,bloom,Vector2(887,519),Vector2(143,46),Color("ffbc601f"))
	var shown:=sideboard_row(stock)
	for i in shown.size():
		var kind:String=shown[i].kind
		var width:=19. if kind=="cup" else 21.
		var x:=841.+23.5*i
		_pool(c,bloom,Vector2(x,LEDGE_Y-.5),Vector2(25,4.5),Color("080a0ef0"))
		var bay_item:=Rect2(x-width*.5,LEDGE_Y-26,width,26)
		var lamp:=tint*(Color("dec9ac") if for_sale else Color("999daa"))
		if kind=="cup":
			c.draw_texture_rect_region(Art.ATLAS,Rect2(x-width*.5,LEDGE_Y-15.7,width,16),Art.CROPS.cup,lamp)
		else:
			Art.draw_item(c,kind,Rect2(bay_item.position+Vector2(1,.8),bay_item.size),SHADE,false,0,true)
			Art.draw_item(c,kind,bay_item,lamp,false,0,true)
	# 停卖时把木挡板提到半高。没有清空的货物还能从上缘看到。
	if not for_sale:
		c.draw_texture_rect_region(Case,Rect2(827,518,123,19),Rect2(0,795,836,146),tint)

static func has_box(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and not s.away() and s.flow.supply_serial>0

static func replaces_trough(s)->bool:
	# 首笔整箱货到来前腾开墙根的空土槽。栽过东西的槽、支撑上层的脚架都留在原处。
	var rows:Array=s.industry.fields
	return has_box(s) and rows.size()<=2 and not rows.is_empty() and rows[0].is_empty()

static func arrived(s)->int:
	var count:=0
	for row in s.flow.deliveries:
		if row.eta<=s.day.day: count+=1
	return count

static func delivery(c:CanvasItem,bloom:Texture2D,s)->void:
	if not has_box(s): return
	var count:=arrived(s)
	var foot:=DELIVERY_FOOT
	var metal:=Color(1.18,1.07,.9) if count else ENAMEL
	_pool(c,bloom,foot,Vector2(100,12),Color("090d10d4"))
	_pool(c,bloom,foot+Vector2(0,1),Vector2(61,6),Color("030809f7"))
	if count:
		_pool(c,bloom,foot-Vector2(0,40),Vector2(107,103),Color("ffc77332"))
	box(c,foot,.10,count,metal)
	if count:
		_pool(c,bloom,foot-Vector2(8,41),Vector2(36,26),Color(BRASS,.29))
		_pool(c,bloom,foot+Vector2(0,3),Vector2(73,8),Color(BRASS,.12))

static func box(c:CanvasItem,foot:Vector2,scale_px:float,count:int,metal:Color)->void:
	# 开盖与合盖用同一铁皮、燕子印和四个脚点。源坐标从铁箱所在的图块左上起算。
	c.draw_set_transform(foot-Vector2(283.5,608.)*scale_px,0.,Vector2.ONE*scale_px)
	if count:
		c.draw_texture_rect_region(Decor.OPENING,Rect2(0,0,567,618),Rect2(670,625,567,618),metal)
		# 送货签别在口沿；一包和多包分别留一角和两角，绝不按订单数复制整只箱。
		for j in mini(2,count):
			var dst:=Rect2(102+j*81,188+j*28,140,135)
			c.draw_texture_rect_region(Art.COUNTER,Rect2(dst.position+Vector2(7,6),dst.size),Art.SUNDRIES.card,SHADE)
			c.draw_texture_rect_region(Art.COUNTER,dst,Art.SUNDRIES.card,Color(1.12,1.07,.93) if j else Color(1.25,1.18,1.04))
	else:
		c.draw_texture_rect_region(Decor.OPENING,Rect2(0,202,567,416),Rect2(670,827,567,416),metal)
		# 把撑开的盖内面翻回箱口，映出窗框的窄亮边。
		var lid:=PackedVector2Array([Vector2(32,197),Vector2(427,179),Vector2(532,226),Vector2(111,248)])
		var uv:=PackedVector2Array([Vector2(83,34),Vector2(482,19),Vector2(429,172),Vector2(38,187)])
		for i in uv.size(): uv[i]=(uv[i]+Vector2(670,625))/Decor.OPENING.get_size()
		c.draw_polygon(lid,PackedColorArray([Color("bcb6ab")]),uv,Decor.OPENING)
		c.draw_line(lid[3],lid[2],ENAMEL,8.,true)
	c.draw_set_transform(Vector2.ZERO)
