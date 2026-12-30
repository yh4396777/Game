extends RefCounted
## Atlas crops are the actual objects, shared between stock, receipts and the shop.
const ATLAS := preload("res://art/fixtures.png")
const ECHO := preload("res://art/echo.png")
const Grid := preload("res://pack/grid.gd")
const Charcoal:=preload("res://ui/charcoal.gd")
const GOODS=preload("res://art/pack_goods.png")
const Parts=preload("res://art/loose_parts.gd")
const RENDERS=preload("res://art/pack_goods.gd").CROPS
const MASTER=preload("res://art/pack_goods_reel.png")
const BRASS := preload("res://art/brass.png")
const POCKET=preload("res://art/pocket.png")
const WET_GOODS=preload("res://art/wet_goods.png")
const PICK_ROLL=preload("res://art/lockpick.svg")
const ANTIQUES:={
	"scrap_radio":preload("res://art/antique_radio.png"),
	"pocket_watch":preload("res://art/antique_pocket_watch.png"),
	"plate_camera":preload("res://art/antique_plate_camera.png"),
	"lamp_oil":preload("res://art/antique_lamp_oil.png")}
const UMBRELLA:=Rect2(21,7,253,1241)
const CARRIED := {"beef":Rect2(5,99,622,424),"cigar":Rect2(666,30,570,586),"flashlight":Rect2(195,614,240,636),"watch":Rect2(702,619,472,630)}
const PROVISIONS=preload("res://art/provisions.png")
const FOOD_ICONS:={
	"fish":Rect2(24,88,313,136),"meat":Rect2(341,54,267,210),
	"soup":Rect2(624,46,285,238),"dinner":Rect2(929,59,301,210),
	"bread":Rect2(26,353,294,212),"cracker":Rect2(339,329,269,251),
	"apple":Rect2(646,325,245,262),"vegetable":Rect2(925,316,292,272),
	"juice":Rect2(97,605,140,302),"milk":Rect2(394,603,150,304),
	"nutrition":Rect2(697,603,150,304),"paste":Rect2(969,601,217,305),
	"soda":Rect2(84,936,175,285),"coffee":Rect2(342,930,248,291),
	"synthetic":Rect2(633,925,261,291),"packaging":Rect2(922,953,311,254)
}
const COUNTER:=preload("res://art/counter_goods.png")
const CARVING:=preload("res://art/harbor_furniture.png")
const SUNDRIES:={
	"raincoat":Rect2(36,0,239,314),"lamp":Rect2(336,18,272,291),
	"scrap_radio":Rect2(633,0,302,310),"chime":Rect2(1020,0,152,317),
	"slug_pistol":Rect2(10,357,305,259),"pellet":Rect2(347,367,244,219),
	"custom":Rect2(964,318,266,314),
	"electronic":Rect2(2,648,301,264),"chem":Rect2(356,637,222,298),
	"tester":Rect2(678,621,212,315),"grain_seed":Rect2(970,636,254,292),
	"seal":Rect2(10,958,294,287),"tin":Rect2(318,993,306,210),
	"card":Rect2(626,943,313,294),"document":Rect2(952,942,295,303),
	"sailboat":Rect2(38,682,422,330)
}
const CROPS := {
	"meal": Rect2(16,101,340,228), "water": Rect2(474,19,135,343),
	"raw": Rect2(765,45,276,303), "screw": Rect2(1166,94,234,227),
	"wood": Rect2(8,482,354,138), "metal": Rect2(379,418,311,267),
	"cloth": Rect2(729,429,345,245), "cup": Rect2(1133,428,302,249),
	"clue": Rect2(26,789,334,237), "waterworks": Rect2(380,742,344,326),
	"store": Rect2(731,757,349,308), "sign": Rect2(1100,735,340,304)
}

## Preserve the exact quarter turn, including the orientation of square items.
## An L-shaped object's empty corner always belongs to a different cell.
static func draw_pack(c: CanvasItem,kind: String,origin: Vector2,shape: String,rot: int,step: int,tone: Color,lift:=0.) -> void:
	var bounds:=Grid.bounds(shape,rot)
	var quarter:=posmod(rot,4)
	var reflected:bool=bool(rot & 4)
	var center:=origin+Vector2(bounds)*step*0.5
	var cells:=Grid.cells(shape)
	var size:=Grid.bounds(shape)
	# 刻痕只落在真实占格内。台扇两侧可以搁小件，凹口不能被纸纹盖住。
	if tone.r>.2:
		var grade:=Charcoal.rarity(kind)
		var dust:=Color(Charcoal.INK,(.22 if cells.size()>1 else .13)*tone.a)
		for cell in Grid.cells(shape,rot):
			Charcoal.grain(c,Rect2(origin+Vector2(cell)*step,Vector2.ONE*step).grow(-4),grade,dust)
	if model_key(kind)=="raw" and shape=="10/11":
		stock(c,kind,Rect2(origin,Vector2(bounds)*step).grow(-5),tone,reflected,quarter,lift)
		return
	var block:=Rect2i(Vector2i.ZERO,size)
	if cells.size()<size.x*size.y:
		block=Rect2i(cells[0],Vector2i.ONE)
		for cell in cells:
			for h in range(1,size.y-cell.y+1):
				for w in range(1,size.x-cell.x+1):
					if w*h<=block.get_area(): continue
					var trial:=Rect2i(cell,Vector2i(w,h))
					if cells.filter(func(v):return trial.has_point(v)).size()==w*h: block=trial
		if kind=="desk_fan" and shape=="111/010/111":
			block=Rect2i(1,0,1,3)
		if reflected: block.position.x=size.x-block.end.x
		center+=(Vector2(block.position)+Vector2(block.size)*0.5-Vector2(size)*0.5).rotated(PI*0.5*quarter)*step
	var extent:=Vector2(block.size)*step-Vector2.ONE*8
	stock(c,kind,Rect2(center-extent*0.5,extent),tone,reflected,quarter,lift)

# 反复使用的壶和瓶保留容器。未检测的水不根据来源或水质换颜色。
static func model_key(kind:String)->String:
	if kind in ["distilled","rainwater"]: return "water"
	if kind=="empty_jug" or kind.ends_with("@empty_jug"): return "raw"
	if kind.ends_with("@flask"): return "flask"
	if kind=="scrap_radio": return "receiver"
	return kind

# 两层阴影都沿用实物轮廓。提起时投影变浅、偏远，接触影随之松开。
static func stock(c:CanvasItem,kind:String,area:Rect2,tone:=Color.WHITE,mirror:=false,quarter:=0,lift:=0.)->void:
	if not area.has_area(): return
	var key:=model_key(kind)
	if tone.r>.2:
		var scale:=clampf(minf(area.size.x,area.size.y)/55.,.53,3.2)
		var offset:=Vector2(3.7+.39*lift,5.2+lift*1.41)*scale
		var shade:=Rect2(area.position+offset,area.size)
		_figure(c,key,shade,Color(.025,.044,.071,(.45-.025*lift)*tone.a),mirror,quarter)
		shade.position=area.position+offset*.47
		_figure(c,key,shade,Color(.012,.021,.028,(.72-.078*lift)*tone.a),mirror,quarter)
	_figure(c,key,area,tone,mirror,quarter)

static func _figure(c:CanvasItem,key:String,area:Rect2,tone:Color,mirror:bool,quarter:int)->void:
	if Parts.CUTS.has(key):
		Parts.draw(c,key,area,tone,mirror,quarter)
	elif RENDERS.has(key):
		_render(c,key,area,tone,mirror,quarter)
	elif CROPS.has(key) or CARRIED.has(key) or FOOD_ICONS.has(key) or SUNDRIES.has(key) or ANTIQUES.has(key) or key in ["old_print","open_plate","umbrella","field_dynamo","dynamo"]:
		draw_item(c,key,area,tone,mirror,quarter)
	else:
		Charcoal.stock_sample(c,key,area,tone,mirror,quarter)

static func _render(c:CanvasItem,key:String,area:Rect2,tone:Color,mirror:bool,quarter:int,shelf:=false)->void:
	var source:Rect2=RENDERS[key]
	var size:=source.size*minf(area.size.x/source.size.x,area.size.y/source.size.y)
	var center:=area.get_center()
	if shelf: center.y=area.end.y-size.y*.5
	c.draw_set_transform(center,quarter*PI*.5,Vector2(-1 if mirror else 1,1))
	c.draw_texture_rect_region(GOODS,Rect2(-size*.5,size),source,tone)
	c.draw_set_transform(Vector2.ZERO)

# 提带留在竖边，右上方的空格仍可放进另一件。
static func draw_jug(c:CanvasItem,area:Rect2,tone:Color,mirror:bool,quarter:int) -> void:
	_render(c,"raw",area,tone,mirror,quarter)

static func draw_item(canvas: CanvasItem, kind: String, rect: Rect2, tone:=Color.WHITE, mirror:=false, quarter:=0, on_shelf:=false) -> void:
	if not rect.has_area(): return
	var key:=model_key(kind)
	if Parts.CUTS.has(key):
		Parts.draw(canvas,key,rect,tone,mirror,quarter,on_shelf)
		return
	if RENDERS.has(key) and kind not in ["scrap_radio","lockpick"]:
		_render(canvas,key,rect,tone,mirror,quarter,on_shelf)
		return
	kind=kind.get_slice("@",0)
	if kind in ANTIQUES or kind=="old_print":
		var ratio:=maxf(.0,minf(rect.size.x/(.49 if kind=="lamp_oil" else 1.),rect.size.y))
		var center:=rect.get_center()
		if on_shelf: center.y=rect.end.y-ratio*float({"plate_camera":.292,"scrap_radio":.303,"old_print":.346}.get(kind,.47))
		canvas.draw_set_transform(center,quarter*PI*.5,Vector2(-1 if mirror else 1,1)*ratio)
		if kind=="old_print":
			var port:=preload("res://art/behind_till.png")
			var photo:=Rect2(-.477,-.35,.954,.7)
			var sample:=Rect2(port.get_size()*Vector2(.54,.245),port.get_size()*Vector2(.186,.25))
			canvas.draw_rect(photo,Color("d8cda8")*tone)
			canvas.draw_texture_rect_region(port,photo.grow(-.057),sample,Color("e4cdac")*tone)
		else:
			canvas.draw_texture_rect(ANTIQUES[kind],Rect2(-.5,-.5,1,1),false,tone)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	if kind=="lockpick":
		var side:=minf(rect.size.x,rect.size.y)
		var at:=rect.get_center()
		if on_shelf: at.y=rect.end.y-side*.44
		canvas.draw_set_transform(at,quarter*PI*.5,Vector2(-1 if mirror else 1,1))
		canvas.draw_texture_rect(PICK_ROLL,Rect2(Vector2.ONE*(-side*.5),Vector2.ONE*side),false,tone)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	if kind in ["rainwater","distilled","water_small","water_large","raw"]: kind="water"
	if kind in ["dynamo","field_dynamo"]:
		if on_shelf:
			var w:=minf(rect.size.x,rect.size.y)
			rect=Rect2(rect.get_center().x-w*.5,rect.end.y-w,w,w)
		preload("res://ui/dynamo_draw.gd").show(canvas,rect,tone,kind=="field_dynamo",false,quarter,mirror)
		return
	var sundry:=SUNDRIES.has(kind)
	var carried:=CARRIED.has(kind)
	var provisions:=FOOD_ICONS.has(kind)
	if not sundry and not carried and not provisions and not CROPS.has(kind):
		_goods(canvas,kind,rect,tone,mirror,quarter)
		return
	var source: Rect2 = SUNDRIES[kind] if sundry else FOOD_ICONS[kind] if provisions else CARRIED[kind] if carried else CROPS[kind]
	var turn := (kind in ["wood","clue","meal"] and rect.size.y>rect.size.x*1.4) or (
		kind in ["water","flashlight"] and rect.size.x>rect.size.y*1.4)
	var bounds := Vector2(rect.size.y,rect.size.x) if turn else rect.size
	var dims := source.size*minf(bounds.x/source.size.x,bounds.y/source.size.y)
	if kind=="wood" and bounds.x>bounds.y*3: dims.x=bounds.x
	var origin:=rect.get_center()
	if on_shelf:
		# Anchor the painted base to the board. Do not carry shelf offsets into the bag.
		var pad:=float({"cup":.06,"fish":.035,"wood":.02,"tin":.025,"meal":.032}.get(kind,.025))
		origin.y=rect.end.y-dims.y*(.5-pad)
	canvas.draw_set_transform(origin,PI*0.5*(quarter+int(turn)),Vector2(-1 if mirror else 1,1))
	var tex:Texture2D=PROVISIONS if provisions else POCKET if carried else ATLAS
	if sundry: tex=CARVING if kind=="sailboat" else COUNTER
	canvas.draw_texture_rect_region(tex,Rect2(-dims*0.5,dims),source,tone)
	canvas.draw_set_transform(Vector2.ZERO,0)

static func archive_reel(c:CanvasItem,tone:=Color.WHITE)->void:
	var size:=MASTER.get_size()*(204./MASTER.get_width())
	c.draw_texture_rect(MASTER,Rect2(-size*.5,size),false,tone)

# Catalogue additions share the shop's worn paint, grain and tin textures.
# Local coordinates use a 100-unit pitch, also on the small exchange sprite.
const INK := Color("211f1a")
const GOLD := Color("d3a666")
const PAPER := Color("e2d0a3")

static func _goods(c: CanvasItem, k: String, r: Rect2, tint: Color, mirror: bool,quarter: int) -> void:
	var tall := k in ["beer","spirits","wine","ledger","lantern","flask","flashlight","pilot_lantern"]
	var turn := r.size.x > r.size.y*1.45 if tall else r.size.y > r.size.x*1.45
	var size := Vector2(r.size.y,r.size.x) if turn else r.size
	var nominal := Vector2(100,100)
	if k=="umbrella": nominal=Vector2(100,20.4)
	if tall: nominal = Vector2(66,100)
	if k in ["shades","plank","open_plate","industrial_part","beef","craft","medicine","grain","grape","custom","satchel","glass_ship","oilskin","musicbox","kit"]: nominal = Vector2(100,60)
	var scale := minf(size.x/nominal.x,size.y/nominal.y)
	c.draw_set_transform(r.get_center(),PI*0.5*(quarter+int(turn)),Vector2(-scale if mirror else scale,scale))
	match k:
		"tide_chronometer":
			_surface(c,Rect2(-32,-39,64,78),Color("88412c")*tint)
			for y in [-42,36]:
				_surface(c,Rect2(-40,y,80,9),Color("a45c39")*tint)
				c.draw_line(Vector2(-34,y+4),Vector2(34,y+4),GOLD*tint,3)
			c.draw_rect(Rect2(-19,8,38,26),INK*tint)
			c.draw_line(Vector2(0,5),Vector2(-5,25),GOLD*tint,3,true)
			c.draw_circle(Vector2(-5,25),7,GOLD*tint)
			var center:=Vector2(0,-12)
			c.draw_circle(center,26,INK*tint)
			c.draw_circle(center,23,GOLD*tint)
			c.draw_circle(center,19,PAPER*tint)
			c.draw_polyline([center+Vector2(-10,-7),center,center+Vector2(10,-12)],INK*tint,4.,true)
		"harbor_compass":
			c.draw_circle(Vector2.ZERO,46,INK*tint)
			c.draw_circle(Vector2.ZERO,42,Color("a06d3a")*tint)
			c.draw_circle(Vector2.ZERO,39,GOLD*tint)
			c.draw_circle(Vector2.ZERO,34,Color("112d37")*tint)
			for i in 12:
				var v:=Vector2.UP.rotated(i*TAU/12.)
				c.draw_line(v*(21 if i%3==0 else 27),v*32,Color("a7ebe3")*tint,3,true)
			for d in [-1,1]:
				c.draw_colored_polygon([Vector2(-9,-5),Vector2(9,5),Vector2(15,-29)*d],(Color("f65c40") if d==1 else PAPER)*tint)
			c.draw_circle(Vector2.ZERO,5,GOLD*tint)
		"pilot_lantern":
			c.draw_arc(Vector2(0,-25),21,PI,TAU,24,GOLD*tint,4,true)
			_surface(c,Rect2(-25,-26,50,58),Color("8a4126")*tint)
			c.draw_rect(Rect2(-20,-17,40,37),Color("f69b44")*tint)
			c.draw_circle(Vector2.ZERO,14,Color("ffedb2")*tint)
			for y in [-31,-22,19,32]: _surface(c,Rect2(-29,y,58,10),Color("be6436")*tint)
			for x in [-24,-13,13,24]:
				c.draw_line(Vector2(x,-20),Vector2(x,33),INK*tint,4)
				c.draw_line(Vector2(x-1,-20),Vector2(x-1,33),GOLD*tint,2)
		"open_plate":
			# Flipping the enamel plate exposes its reverse, with legible lettering.
			var face:=Rect2(42,618 if mirror else 10,690,602)
			c.draw_set_transform(r.get_center(),PI*.5*(quarter+int(turn)),Vector2(scale,scale))
			c.draw_texture_rect_region(preload("res://art/shop_signs.png"),Rect2(-34.4,-30,68.8,60),face,tint)
		"umbrella":
			# The source is upright. Its two-cell footprint starts horizontally.
			c.draw_set_transform(r.get_center(),PI*.5*(quarter+int(turn)-1),Vector2(scale,-scale if mirror else scale))
			c.draw_texture_rect_region(WET_GOODS,Rect2(-10.2,-50,20.4,100),UMBRELLA,tint)
		"soap":
			_surface(c,Rect2(-40,-24,80,51),Color("8c6548")*tint)
			_surface(c,Rect2(-40,-29,80,46),Color("deb778")*tint)
			c.draw_rect(Rect2(-19,-29,38,54),PAPER*tint)
			c.draw_circle(Vector2(0,-5),14,Color("458181")*tint)
			for i in [-6,0,6]: c.draw_line(Vector2(-8,i-3),Vector2(8,i-7),PAPER*tint,2.,true)
		"old_lcd":
			_surface(c,Rect2(-16,-48,32,96),Color("524238")*tint)
			for y in [-41,-31,31,41]: c.draw_line(Vector2(-13,y),Vector2(13,y),INK*tint,3)
			_surface(c,Rect2(-37,-26,74,52),GOLD*tint)
			c.draw_rect(Rect2(-29,-17,58,34),Color("a3ad85")*tint)
			for x in [-22,-7,11]:
				c.draw_rect(Rect2(x,-10,11,20),INK*tint,false,3.)
			c.draw_line(Vector2(-7,0),Vector2(4,0),INK*tint,3)
		"dock_badge":
			c.draw_arc(Vector2(0,-23),21,PI,TAU,16,GOLD*tint,6.,true)
			_surface(c,Rect2(-33,-28,66,72),Color("43857d")*tint)
			c.draw_rect(Rect2(-14,-23,28,7),INK*tint)
			c.draw_circle(Vector2(0,-5),6,PAPER*tint,false,3.,true)
			c.draw_line(Vector2.ZERO,Vector2(0,28),PAPER*tint,5,true)
			c.draw_line(Vector2(-12,8),Vector2(12,8),PAPER*tint,4)
			c.draw_arc(Vector2(0,8),21,.19,PI-.19,18,PAPER*tint,5.,true)
		"pocket_radio":
			c.draw_line(Vector2(18,2),Vector2(38,-45),PAPER*tint,4.,true)
			_surface(c,Rect2(-34,-28,68,71),Color("99513a")*tint)
			c.draw_rect(Rect2(-27,-21,54,17),PAPER*tint)
			c.draw_line(Vector2(-7,-21),Vector2(-7,-4),INK*tint,4)
			for y in [6,13,20,27]: c.draw_line(Vector2(-25,y),Vector2(1,y),INK*tint,4)
			c.draw_circle(Vector2(16,18),10,GOLD*tint)
		"memory_ring":
			c.draw_arc(Vector2(0,7),31,0,TAU,32,Color("8a5229")*tint,15.,true)
			c.draw_arc(Vector2(0,3),31,0,TAU,32,GOLD*tint,9.,true)
			c.draw_arc(Vector2(0,3),31,PI*.65,PI*1.13,12,PAPER*tint,4.,true)
			c.draw_circle(Vector2(0,-30),14,GOLD*tint)
			c.draw_circle(Vector2(0,-30),9,Color("ab4636")*tint)
		"company_pin":
			c.draw_line(Vector2(-36,36),Vector2(36,-36),PAPER*tint,5.,true)
			_surface(c,Rect2(-40,-29,80,57),GOLD*tint)
			c.draw_rect(Rect2(-34,-23,68,45),Color("32596e")*tint)
			for i in 3: c.draw_rect(Rect2(-22+i*16,1-i*8,11,12+i*8),PAPER*tint)
		"watch":
			c.draw_rect(Rect2(-12,-49,24,98),Color("764732")*tint)
			for i in [-9,9]: c.draw_line(Vector2(i,-46),Vector2(i,46),GOLD*tint,1.5)
			c.draw_circle(Vector2.ZERO,32,INK*tint)
			c.draw_circle(Vector2.ZERO,28,GOLD*tint)
			c.draw_circle(Vector2.ZERO,24,PAPER*tint)
			for i in 12: c.draw_line(Vector2.from_angle(i*PI/6)*20,Vector2.from_angle(i*PI/6)*24,INK*tint,1.8)
			c.draw_polyline(PackedVector2Array([Vector2(-14,-10),Vector2.ZERO,Vector2(16,-8)]),INK*tint,3,true)
			c.draw_arc(Vector2.ZERO,26,PI,PI*1.52,12,Color.WHITE*tint,2,true)
		"bird_neon":
			bird(c,Vector2.ZERO,1.,tint)
		"bottle":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-7,-47),Vector2(7,-47),Vector2(7,-19),Vector2(19,-7),Vector2(19,42),Vector2(14,47),Vector2(-14,47),Vector2(-19,42),Vector2(-19,-7),Vector2(-7,-19)]),Color("57857b")*tint)
			c.draw_rect(Rect2(-18,5,36,24),PAPER*tint)
			c.draw_rect(Rect2(-9,-47,18,6),GOLD*tint)
			c.draw_line(Vector2(-14,-5),Vector2(-14,39),Color("c4eee1")*tint,3,true)
		"crate":
			c.draw_rect(Rect2(-46,-37,92,74),INK*tint)
			for j in 4: c.draw_rect(Rect2(-44,-35+18*j,88,16),Color("916440")*tint)
			c.draw_line(Vector2(-39,30),Vector2(39,-30),GOLD*tint,9)
			for i in [-38,38]:
				c.draw_line(Vector2(i,-34),Vector2(i,34),PAPER*tint,8)
				for j in [-28,28]: c.draw_circle(Vector2(i,j),2.5,INK*tint)
		"brass": c.draw_texture_rect(BRASS,Rect2(-50,-25,100,50),false,tint)
		"receiver": _radio(c,tint)
		"port_tone":
			_surface(c,Rect2(-42,-30,84,60),Color("486556")*tint)
			for i in 9:
				c.draw_rect(Rect2(-34+i*8,18,5,15),GOLD*tint)
				c.draw_line(Vector2(-32+i*8,18),Vector2(-26+i*7,-17),GOLD*tint)
			c.draw_rect(Rect2(-22,-13,40,19),INK*tint)
		"turntable","port_box":
			_surface(c,Rect2(-48,-35,96,70),Color("924a30")*tint)
			_disk(c,Vector2(-10,0),29,INK*tint,GOLD*tint)
			_disk(c,Vector2(-10,0),10,Color("c79863")*tint,INK*tint)
			c.draw_line(Vector2(31,-26),Vector2(10,17),PAPER*tint,4,true)
		"desk_fan":
			c.draw_line(Vector2(0,0),Vector2(0,38),GOLD*tint,10)
			_surface(c,Rect2(-29,35,58,10),Color("628476")*tint)
			_disk(c,Vector2(0,-10),36,Color("24433f")*tint,GOLD*tint)
			for n in 16:
				c.draw_line(Vector2(0,-10),Vector2(0,-10)+Vector2.from_angle(n*PI/8)*36,PAPER*tint,1.4,true)
			c.draw_circle(Vector2(0,-10),9,GOLD*tint)
		"ledger","old_map","lab_record":
			var cover: Color = {"ledger":Color("6f9289"),"old_map":Color("c49a69"),"lab_record":Color("778aa5")}[k]
			c.draw_rect(Rect2(-30,-44,60,90),INK*tint)
			c.draw_rect(Rect2(-28,-44,56,86),PAPER*tint)
			_surface(c,Rect2(-31,-46,59,84),cover*tint)
			c.draw_rect(Rect2(-28,-46,4,84),Color("bfa784")*tint)
			c.draw_rect(Rect2(-15,-31,34,20),PAPER*tint)
			for j in 3: c.draw_line(Vector2(-11,-26+j*5),Vector2(14,-26+j*5),INK*tint,1.2)
			c.draw_rect(Rect2(9,-45,4,91),Color("7b3626")*tint)
			if k=="ledger": c.draw_arc(Vector2(-1,14),11,0,TAU,18,GOLD*tint,2,true)
			else: _mark(c,"relic" if k=="old_map" else "design",Vector2(-2,13),PAPER*tint)
		"grain_seed","leaf_seed","grape_seed","tobacco":
			var crop := "leaf" if k=="tobacco" else k.trim_suffix("_seed")
			var ink: Color = {"grain":Color("734b26"),"leaf":Color("294934"),"grape":Color("58334f")}[crop]
			_surface(c,Rect2(-33,-44,66,89),(Color("ab7750") if k=="tobacco" else Color("ffedcc"))*tint)
			c.draw_rect(Rect2(-30,-41,60,10),ink*tint)
			c.draw_rect(Rect2(-26,-24,52,52),PAPER*tint)
			_crop(c,crop,ink*tint,0.55)
			for y in [32,38]: c.draw_line(Vector2(-31,y),Vector2(31,y),ink*tint,2)
			if k=="tobacco": c.draw_rect(Rect2(-38,-21,76,8),GOLD*tint)
		"grain","grape","leaf":
			_crop(c,k,tint,1.0)
		"chem","relic","design":
			var ink: Color = {"chem":Color("8d4336"),"relic":Color("946126"),"design":Color("255469")}[k]
			_surface(c,Rect2(-42,-29,85,68),ink*tint)
			_surface(c,Rect2(-46,-37,86,63),Color("f7eac3")*tint)
			c.draw_rect(Rect2(-44,-36,13,60),ink*tint)
			c.draw_circle(Vector2(-38,0),4,INK*tint)
			c.draw_arc(Vector2(4,-9),21,0,TAU,24,ink*tint,2,true)
			_mark(c,k,Vector2(4,-9),ink*tint)
			for n in 10: c.draw_rect(Rect2(-24+5*n,15,2+n%2,6),ink*tint)
		"beer","spirits","wine":
			_bottle(c,k,tint)
		"medicine":
			c.draw_texture_rect_region(ATLAS,Rect2(-47,-27,94,54),CROPS.meal,Color("c4fbdc")*tint)
			c.draw_rect(Rect2(-19,-22,38,34),PAPER*tint)
			_mark(c,"chem",Vector2(0,-5),Color("913b31")*tint)
		"craft":
			_surface(c,Rect2(-48,-19,96,38),Color("b37850")*tint)
			c.draw_rect(Rect2(-44,-15,88,30),GOLD*tint,false,1.5)
			for x in [-36,33]: c.draw_rect(Rect2(x,-19,4,38),GOLD*tint)
			_mark(c,"relic",Vector2.ZERO,GOLD*tint)
		"star_tide","star_legacy","star_night":
			var face: Color = {"star_tide":Color("588574"),"star_legacy":Color("a86535"),"star_night":Color("355e8e")}[k]
			_surface(c,Rect2(-44,-37,88,78),face*tint)
			c.draw_rect(Rect2(-37,-30,74,63),GOLD*tint,false,2)
			_disk(c,Vector2.ZERO,25,face.darkened(0.23)*tint,GOLD*tint)
			_mark(c,"design" if k=="star_legacy" else "relic",Vector2.ZERO,PAPER*tint)
			for x in [-30,30]:
				c.draw_circle(Vector2(x,-23),3,GOLD*tint)
				c.draw_circle(Vector2(x,26),3,GOLD*tint)
			if k=="star_night": c.draw_circle(Vector2(0,-11),5,Color("bddaff")*tint)
		"custom":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-38,-17),Vector2(38,-17),Vector2(31,0),Vector2(38,17),Vector2(-38,17),Vector2(-31,0)]),Color("994739")*tint)
			c.draw_circle(Vector2.ZERO,27,GOLD*tint)
			c.draw_circle(Vector2.ZERO,23,Color("254a54")*tint)
			c.draw_arc(Vector2.ZERO,20,0,TAU,28,PAPER*tint,1.5,true)
			_mark(c,"design",Vector2.ZERO,PAPER*tint)
		_: _bench(c,k,tint)
	c.draw_set_transform(Vector2.ZERO,0)

static func _surface(c: CanvasItem,r: Rect2,tone: Color) -> void:
	c.draw_rect(r,INK)
	c.draw_rect(r.grow(-1),tone)
	c.draw_texture_rect_region(ATLAS,r.grow(-1),Rect2(457,498,152,98),Color(tone*1.48,0.7))
	for i in 5:
		var x := r.end.x - (i+1)*r.size.x/6
		var cut := r.end-Vector2(r.end.x-x,4+sin(3*i))
		c.draw_line(cut,cut+Vector2(-4,2.5),Color("efd6a946"),1,true)
	c.draw_line(r.position,r.position+Vector2(r.size.x,0),Color("fff2c690"),1.45)
	c.draw_line(r.position+Vector2(1,0),Vector2(r.position.x+1,r.end.y-2),Color("fff2c674"),1.3)
	c.draw_line(Vector2(r.end.x-2,r.position.y+1),r.end-Vector2(2,0),Color("2219037e"),3)
	c.draw_line(r.position+Vector2(0,r.size.y-3),r.end-Vector2(0,3),Color("140f0e8a"),3)

static func _mark(c: CanvasItem,k: String,p: Vector2,col: Color) -> void:
	match k:
		"chem":
			c.draw_rect(Rect2(p-Vector2(4,13),Vector2(8,26)),col)
			c.draw_rect(Rect2(p-Vector2(13,4),Vector2(26,8)),col)
		"relic":
			for y in [0,8]:
				c.draw_polyline(PackedVector2Array([p+Vector2(-14,y),p+Vector2(-7,y-6),p+Vector2(0,y),p+Vector2(7,y-6),p+Vector2(14,y)]),col,2.5,true)
		"design":
			c.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,11),p+Vector2(-3,-6),p+Vector2(3,-6),p+Vector2(7,11)]),col)
			c.draw_circle(p+Vector2(0,-11),3,col)
			c.draw_line(p+Vector2(-11,-6),p+Vector2(11,-6),col,2)

static func _crop(c: CanvasItem,k: String,tint: Color,scale: float) -> void:
	if k=="grape":
		var col := Color("856887")*tint if scale==1 else tint
		c.draw_line(Vector2(-27,-12)*scale,Vector2(25,-26)*scale,Color("9a9f6d")*tint,4*scale,true)
		for j in 3:
			for n in 4-j:
				var p := Vector2(-26+16*n+j*10,-12+j*15)*scale
				c.draw_circle(p,10*scale,col.darkened(0.54),true,-1,true)
				for layer in 4:
					c.draw_circle(p-Vector2(0.85,1.0)*scale*layer,(9-layer*1.45)*scale,col.darkened(0.4-0.18*layer),true,-1,true)
				c.draw_arc(p-Vector2(2,2)*scale,4*scale,3.7,4.8,6,col.lightened(0.5),1.5*scale,true)
	elif k=="grain":
		var col := GOLD*tint if scale==1 else tint
		for j in 3:
			var root := Vector2(-33,13+5*j)*scale
			var tip := Vector2(21+9*j,-21+11*j)*scale
			c.draw_line(root,tip,col.darkened(0.2),1.6*scale,true)
			for n in 5:
				var p := root.lerp(tip,0.4+n*0.12)
				for side in [-1,1]:
					var grain := p+Vector2(4+side*3,side*6-2)*scale
					c.draw_line(p,grain,col.darkened(0.4),4.6*scale,true)
					c.draw_line(p,grain,col,2.7*scale,true)
					c.draw_line(grain,grain+Vector2(5,side*4)*scale,col.lightened(0.18),0.95*scale,true)
	else:
		var col := Color("8f9c60")*tint if scale==1 else tint
		for n in 3:
			var root := Vector2(-17,33)*scale
			var tip := Vector2(-27+n*29,-30+(n-1)*9)*scale
			var mid := root.lerp(tip,0.58)
			var side := Vector2(10,4)*scale
			c.draw_colored_polygon(PackedVector2Array([root,mid-side,tip,mid+side]),col.lightened(n*0.1))
			c.draw_line(root,tip,col.darkened(0.38),2*scale,true)

static func _bottle(c: CanvasItem,k: String,tint: Color) -> void:
	var glass: Color = {"beer":Color("83502d"),"spirits":Color("799383"),"wine":Color("45432b")}[k]
	var ink: Color = {"beer":Color("ac7237"),"spirits":Color("305a67"),"wine":Color("7f3438")}[k]
	var neck := 11 if k=="spirits" else 7
	var w := 24 if k=="spirits" else 17
	var y := -18 if k=="beer" else -9
	c.draw_colored_polygon(PackedVector2Array([Vector2(-w+3,46),Vector2(-w,42),Vector2(-w,y+6),
		Vector2(-neck-1,y),Vector2(-neck,-40),Vector2(neck,-40),Vector2(neck+1,y),
		Vector2(w,y+6),Vector2(w,42),Vector2(w-3,46)]),glass*tint)
	c.draw_texture_rect_region(ATLAS,Rect2(-w,y+7,2*w,35-y),Rect2(506,218,73,103),Color(glass*1.38*tint,0.78))
	c.draw_texture_rect_region(ATLAS,Rect2(-neck,-40,2*neck,40+y),Rect2(516,94,52,47),Color(glass*1.35*tint,0.86))
	c.draw_line(Vector2(-w+3,y+11),Vector2(-w+3,39),glass.lightened(0.18)*tint,2,true)
	c.draw_rect(Rect2(-neck-2,-45,neck*2+4,8),ink.lightened(0.28)*tint)
	c.draw_texture_rect_region(ATLAS,Rect2(-neck-2,-45,neck*2+4,8),Rect2(520,33,47,19),Color(ink.lightened(0.54)*tint,0.66))
	c.draw_line(Vector2(-neck+3,-35),Vector2(-neck+3,y),Color("fff5d166")*tint,3)
	c.draw_rect(Rect2(-w+2,3,2*w-4,28),PAPER*tint)
	c.draw_texture_rect_region(ATLAS,Rect2(-w+2,3,2*w-4,28),Rect2(210,921,42,42),Color(PAPER*tint,0.56))
	c.draw_rect(Rect2(-w+2,4,2*w-4,26),ink*tint,false,1)
	c.draw_arc(Vector2(0,17),10,0,TAU,18,ink*tint,3,true)
	c.draw_circle(Vector2(0,17),5,ink*tint)
	c.draw_rect(Rect2(-w+2,y+7,3,34-y),Color("fff6df4a")*tint)
	c.draw_rect(Rect2(w-6,y+7,5,34-y),Color("0f14124a")*tint)
	c.draw_line(Vector2(-w+3,44),Vector2(w-3,44),INK*tint,2)

static func _radio(c: CanvasItem,tint: Color) -> void:
	c.draw_line(Vector2(17,-17),Vector2(42,-45),PAPER*tint,2,true)
	c.draw_rect(Rect2(-27,-34,51,20),Color("6f6153")*tint,false,5)
	_surface(c,Rect2(-46,-23,92,61),Color("bf8d5d")*tint)
	c.draw_rect(Rect2(-40,-17,80,45),INK*tint)
	c.draw_rect(Rect2(-36,-13,39,37),Color("74634c")*tint)
	c.draw_texture_rect_region(ATLAS,Rect2(-36,-13,39,37),Rect2(829,476,100,92),Color(tint,0.65))
	for i in 7:
		c.draw_line(Vector2(-34,-10+5*i),Vector2(1,-10+5*i),INK*tint,2)
	c.draw_rect(Rect2(8,-12,27,11),PAPER*tint)
	c.draw_rect(Rect2(23,-12,2,11),Color("a94837")*tint)
	for x in [14,29]:
		c.draw_circle(Vector2(x,15),6,GOLD*tint,true,-1,true)
		c.draw_line(Vector2(x,15),Vector2(x+2,10),INK*tint,2)


static func _poly(c: CanvasItem,points: Array,col: Color) -> void:
	var pts := PackedVector2Array()
	for n in range(0,points.size(),2): pts.append(Vector2(points[n],points[n+1]))
	c.draw_colored_polygon(pts,col)
	pts.append(pts[0])
	c.draw_polyline(pts,col.darkened(0.5),1.6,true)

static func _disk(c: CanvasItem,p: Vector2,r: float,face: Color,rim: Color) -> void:
	c.draw_circle(p,r,INK,true,-1,true)
	c.draw_circle(p,r-1,rim,true,-1,true)
	c.draw_circle(p,r-5,face,true,-1,true)
	c.draw_arc(p,r-3,3.6,5.65,20,rim.lightened(0.38),2,true)
	c.draw_arc(p,r-6,0.2,2.2,20,rim.darkened(0.35),2,true)

## 木柄沿木板纹理取样，刃口和漆面共用货架金属板的锈蚀细节。
static func _fire_axe(c:CanvasItem,t:Color) -> void:
	var pose:=Transform2D(.41,Vector2(2,1))
	var atlas:=ATLAS.get_size()
	var grip:=PackedVector2Array([Vector2(-6,-34),Vector2(6,-34),Vector2(4,27),Vector2(6,42),
		Vector2(4,46),Vector2(-5,46),Vector2(-7,43),Vector2(-5,29)])
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	for p in grip:
		var along:=(p.y+34.)*3.5
		uv.append(Vector2(37+along,548-along*.089+p.x*2.)/atlas)
		colors.append((Color(1.46,1.19,.94) if p.x<0 else Color(.62,.43,.32))*t)
	c.draw_polygon(pose*grip,colors,uv,ATLAS)
	c.draw_polyline(pose*grip,Color("281d16")*t,1.1,true)
	c.draw_line(pose*Vector2(-4,-19),pose*Vector2(-3.2,22),Color("e9ac7990")*t,1.1,true)
	for i in 8:
		var y:=17.+i*2.9
		var span:=5.2+maxf(0.,y-29.)*.12
		var a:=pose*Vector2(-span,y)
		var b:=pose*Vector2(span,y+1.6)
		c.draw_line(a,b,Color("261b14")*t,3.,true)
		c.draw_line(a,b,Color("795237")*t,1.45,true)
		c.draw_line(a,a.lerp(b,.34),Color("c99f6c")*t,.66,true)
	for y in [-17.,-14.,-11.,39.]:
		c.draw_line(pose*Vector2(-5.6,y),pose*Vector2(5.6,y),Color("291b13")*t,3.,true)
		c.draw_line(pose*Vector2(-5.4,y),pose*Vector2(4.,y),Color("ac6636")*t,1.65,true)
		c.draw_line(pose*Vector2(-4.,y-.3),pose*Vector2(-1.,y-.3),Color("e9c797")*t,.86,true)
	var head:=PackedVector2Array([Vector2(-34,-36),Vector2(-15,-34),Vector2(-8,-35),Vector2(7,-35),
		Vector2(18,-32),Vector2(30,-25),Vector2(34,-20),Vector2(18,-23),Vector2(7,-21),
		Vector2(-8,-21),Vector2(-17,-19),Vector2(-29,-8),Vector2(-35,-3),Vector2(-37,-18)])
	uv.clear()
	colors.clear()
	for p in head:
		uv.append(Vector2(534+p.x*2.2,584+p.y*3.)/atlas)
		colors.append(Color(1.8,.63,.41).darkened(clampf((p.y+36.)*.024,0.,.55))*t)
	c.draw_polygon(pose*head,colors,uv,ATLAS)
	c.draw_polyline(pose*head,Color("291c15")*t,1.35,true)
	c.draw_polyline(pose*head.slice(0,6),Color("eead759a")*t,1.15,true)
	var edge:=PackedVector2Array([Vector2(-34,-36),Vector2(-29,-35),Vector2(-31,-19),
		Vector2(-29,-8),Vector2(-35,-3),Vector2(-37,-18)])
	uv.clear()
	for p in edge: uv.append(Vector2(575+p.x*2.,584+p.y*3.)/atlas)
	c.draw_colored_polygon(pose*edge,Color(1.92,2.06,2.15)*t,uv,ATLAS)
	c.draw_polyline(pose*PackedVector2Array([edge[4],edge[5],edge[0]]),Color("f9e9d0")*t,1.05,true)
	c.draw_line(pose*Vector2(19,-31),pose*Vector2(34,-20),Color("d4bab1")*t,1.2,true)
	for x in [-8.,7.]:
		c.draw_line(pose*Vector2(x,-34),pose*Vector2(x,-21),Color("43271e")*t,1.25,true)
		c.draw_line(pose*Vector2(x+.9,-34),pose*Vector2(x+.9,-21),Color("c5906499")*t,.75,true)
	for y in [-28.,43.]:
		var hub:=pose*Vector2(0,y)
		var radius:=3. if y<0 else 1.6
		c.draw_circle(hub,radius,Color("201919")*t,true,-1,true)
		c.draw_circle(hub-Vector2(.6,.5),radius*.61,Color("af987a")*t,true,-1,true)
		c.draw_circle(hub-Vector2(.9,1.),radius*.28,Color("f2e1b9")*t,true,-1,true)

static func _bench(c: CanvasItem,k: String,t: Color) -> void:
	var tin := Color("899290")*t
	var red := Color("bb5240")*t
	var sea := Color("47757b")*t
	var brass := GOLD*t
	var ivory := PAPER*t
	var dark := INK*t
	match k:
		"tester_basic","tester","tester_pro":
			var accent:Color={"tester_basic":tin,"tester":sea,"tester_pro":brass}[k]
			_surface(c,Rect2(-22,-44,44,64),accent)
			_surface(c,Rect2(-16,-37,32,21),dark)
			for i in (["tester_basic","tester","tester_pro"].find(k)+1):
				c.draw_rect(Rect2(-12+9*i,-31,5,11),ivory)
			_disk(c,Vector2(0,3),9,red,dark)
			for x in [-10,10]: c.draw_line(Vector2(x,21),Vector2(x,46),tin,5)
		"empty_bottle","empty_tall","empty_jug":
			_surface(c,Rect2(-18,-32,36,72),tin)
			_surface(c,Rect2(-12,-41,24,12),brass)
			var colour:Color=dark
			_surface(c,Rect2(-16,-14,32,50),colour)
			c.draw_line(Vector2(-10,-24),Vector2(-10,23),ivory,2)
		"empty_can","empty_beef":
			var w:=35 if k=="empty_beef" else 20
			_surface(c,Rect2(-w,-31,w*2,65),tin)
			_surface(c,Rect2(-w+2,-30,w*2-4,9),dark)
			_surface(c,Rect2(-w,-14,w*2,36),tin.darkened(.27))
		"fire_axe": _fire_axe(c,t)
		"slug_pistol":
			_surface(c,Rect2(-43,-22,87,20),tin)
			_poly(c,[-36,-2,-12,-2,-21,32,-44,32],brass)
			c.draw_arc(Vector2(-8,-1),13,0,PI,10,tin,4,true)
		"pellet":
			for p in [Vector2(-19,9),Vector2(18,9),Vector2(0,-19)]: _disk(c,p,17,tin,ivory)
		"card","document":
			_surface(c,Rect2(-40,-30,80,60),ivory)
			_surface(c,Rect2(-39,-25,78,12),sea if k=="card" else red)
			for y in [-4,6,16]: c.draw_line(Vector2(-27,y),Vector2(16,y),tin,3)
		"electronic":
			_surface(c,Rect2(-38,-35,73,70),sea.darkened(.36))
			for x in [-29,-18,-7,4,15,26]:
				c.draw_line(Vector2(x,-33),Vector2(x,32),brass,2)
			_surface(c,Rect2(-24,-21,32,36),dark)
			_surface(c,Rect2(14,2,22,36),tin)
			_disk(c,Vector2(22,-18),8,red,brass)
		"pipe":
			for y in [-13,14]:
				_surface(c,Rect2(-39,y-12,76,24),tin)
				c.draw_line(Vector2(-33,y-6),Vector2(30,y-6),ivory,3)
				_disk(c,Vector2(-36,y),12,dark,tin)
		"seal":
			_surface(c,Rect2(-28,-26,60,62),tin)
			_surface(c,Rect2(-25,-35,56,16),dark)
			_surface(c,Rect2(-22,-11,48,33),brass)
			for y in [-4,4,12]: c.draw_line(Vector2(-15,y),Vector2(12,y),dark,2)
		"filter":
			_surface(c,Rect2(-20,-42,40,84),ivory)
			for x in range(-15,20,6): c.draw_line(Vector2(x,-35),Vector2(x,34),tin,2)
			for y in [-40,30]: _surface(c,Rect2(-23,y,46,12),sea)
		"spare_filter":
			_surface(c,Rect2(-17,-44,34,19),brass)
			for y in [-40,-34]: c.draw_line(Vector2(-19,y),Vector2(20,y),dark,3)
			_surface(c,Rect2(-35,-26,70,63),sea.darkened(.24))
			for x in range(-29,32,8): c.draw_line(Vector2(x,-20),Vector2(x,27),tin,3)
			for y in [-29,27]: _surface(c,Rect2(-39,y,78,11),brass)
			_surface(c,Rect2(-36,-8,72,27),ivory)
			_disk(c,Vector2(0,5),13,red,dark)
			for x in [-5,0,5]: c.draw_line(Vector2(x,-2),Vector2(x,12),dark,2)
		"disc_night","disc_boat","disc_seat":
			var label:Color={"disc_night":sea,"disc_boat":red,"disc_seat":brass}[k]
			_surface(c,Rect2(-45,-42,83,86),label.darkened(.26))
			_disk(c,Vector2(8,0),39,dark,ivory)
			for rad in [20,24,29,34]: c.draw_arc(Vector2(8,0),rad,2.3,5.4,33,tin.darkened(.45),1.4,true)
			_disk(c,Vector2(8,0),14,label,ivory)
			c.draw_circle(Vector2(8,0),3,dark)
		"cap":
			_poly(c,[-33,12,-32,-12,-19,-29,0,-34,22,-30,34,-13,37,9,8,14],sea)
			_poly(c,[-33,10,24,8,17,19,-24,29,-46,23],sea.lightened(.15))
			c.draw_line(Vector2(-12,-28),Vector2(-19,8),dark,2)
			_disk(c,Vector2(8,-8),9,brass,ivory)
		"shades":
			for x in [-22,22]:
				c.draw_line(Vector2(x*1.88,-9),Vector2(x*.28,-26),brass,3)
				_disk(c,Vector2(x,4),20,Color("181920")*t,brass)
				c.draw_arc(Vector2(x,4),15,3.6,5.,12,sea,3,true)
			c.draw_line(Vector2(-6,0),Vector2(6,0),brass,3)
		"boots":
			for v in [Vector2(-13,-9),Vector2(13,8)]:
				_surface(c,Rect2(v+Vector2(-18,-35),Vector2(31,58)),sea)
				_surface(c,Rect2(v+Vector2(-20,-36),Vector2(34,9)),brass)
				_surface(c,Rect2(v+Vector2(-19,9),Vector2(51,22)),sea.darkened(.2))
				c.draw_line(v+Vector2(-20,29),v+Vector2(31,29),tin,4)
		"gloves":
			for side in [-1,1]:
				var p:=Vector2(side*23,4)
				for i in 4:
					c.draw_line(p+Vector2(-13+8*i,0),p+Vector2(-13+i*8,-37+abs(i-1)*5),ivory,7,true)
				c.draw_line(p+Vector2(0,-12),p+Vector2(0,30),ivory,31)
				c.draw_line(p+Vector2(0,14),p+Vector2(-20*side,-9),ivory,9,true)
				c.draw_line(p+Vector2(-15,29),p+Vector2(15,29),red,7)
		"plank":
			_surface(c,Rect2(-47,-15,94,31),brass.darkened(.21))
			for y in [-9,-3,5]:
				c.draw_line(Vector2(-41,y),Vector2(32,y+3),dark,1)
			_disk(c,Vector2(22,0),5,dark,brass)
		"fitting":
			_poly(c,[-32,-37,-8,-37,-8,9,35,9,35,34,-32,34],tin)
			for p in [Vector2(-20,-22),Vector2(-20,17),Vector2(20,21)]: _disk(c,p,6,dark,ivory)
		"industrial_part":
			_surface(c,Rect2(-46,-10,92,20),tin)
			for x in [-33,22]:
				_surface(c,Rect2(x,-22,11,44),brass)
			_surface(c,Rect2(-22,-18,44,36),sea.darkened(.28))
			for x in [-14,-5,4,13]:
				c.draw_line(Vector2(x,-13),Vector2(x,13),tin,4)
			c.draw_line(Vector2(-45,-6),Vector2(-34,-6),ivory,2)
		"insulation":
			_poly(c,[-4,-32,35,-32,47,-16,4,-16],brass)
			_disk(c,Vector2(-6,2),38,brass.darkened(.12),ivory)
			_disk(c,Vector2(-6,2),19,dark,red)
			for i in 8:
				c.draw_arc(Vector2(-6,2),27,i*PI/4,i*PI/4+.34,6,dark,7,true)
		"sealed_container":
			_surface(c,Rect2(-34,-24,68,56),tin)
			_surface(c,Rect2(-39,-34,78,16),sea)
			_surface(c,Rect2(-25,-9,50,29),ivory)
			for x in [-17,-10,0,4,14]:
				c.draw_line(Vector2(x,-4),Vector2(x,13),dark,3)
			c.draw_rect(Rect2(15,-29,9,17),brass)
		"energy":
			_surface(c,Rect2(-44,-28,88,56),ivory)
			_poly(c,[-2,-21,12,-21,2,-4,16,-4,-9,24,-4,6,-17,6],red)
			c.draw_line(Vector2(30,-27),Vector2(30,27),dark,2)
		"wire","cord","spring":
			var col := {"wire":Color("cc7442"),"cord":PAPER,"spring":Color("98a4ad")}[k] as Color
			var w := 5 if k=="spring" else 8
			for n in 4:
				var r := 36-n*8
				var p := Vector2(-3+n%2,-1+n%2)
				c.draw_arc(p,r,0.8,7.4,44,col.darkened(0.6)*t,w+2,true)
				c.draw_arc(p,r,0.8,7.4,44,col*t,w-1,true)
				c.draw_arc(p,r+1,3.7,4.8,18,col.lightened(0.3)*t,2,true)
			c.draw_line(Vector2(19,24),Vector2(45,35),col*t,w-2,true)
			if k=="cord":
				for x in [-11,7]: c.draw_line(Vector2(x,-34),Vector2(x+6,-4),red,6,true)
		"lens":
			_disk(c,Vector2.ZERO,36,Color("55939cbb")*t,tin)
			for x in [-13,0]:
				c.draw_line(Vector2(x-6,11),Vector2(x+15,-17),Color("e1ffffb5")*t,6,true)
		"cell","test_cell":
			_surface(c,Rect2(-16,-33,32,71),sea if k=="test_cell" else red)
			_surface(c,Rect2(-16,26,32,14),dark)
			_surface(c,Rect2(-7,-40,14,8),tin)
			_surface(c,Rect2(-16,-32,32,19),brass)
			c.draw_line(Vector2(-8,-2),Vector2(8,-2),ivory,4)
			c.draw_line(Vector2(0,-10),Vector2(0,6),ivory,4)
		"wax":
			_surface(c,Rect2(-37,-18,65,46),brass)
			_poly(c,[-37,-18,-23,-30,43,-30,28,-18],ivory)
			_poly(c,[28,-18,43,-30,43,16,28,28],brass.darkened(0.35))
			c.draw_circle(Vector2(-4,4),11,brass.darkened(0.28))
		"echo":
			c.draw_rect(Rect2(-49,-28,98,56),Color("32261a")*t)
			c.draw_texture_rect_region(ECHO,Rect2(-48,-26,96,52),Rect2(260,166,1172,604),t)
			for x in [-30,-3]: c.draw_line(Vector2(x,-29),Vector2(x+8,-29),brass,2,true)
		"tin","kit","musicbox","scrap_radio":
			if k=="scrap_radio":
				_radio(c,t.darkened(0.28))
				c.draw_polyline(PackedVector2Array([Vector2(-28,-20),Vector2(-8,-4),Vector2(-17,4),Vector2(-2,32)]),dark,5,true)
				return
			if k=="musicbox": _surface(c,Rect2(-34,-44,68,39),brass)
			if k=="kit": c.draw_rect(Rect2(-19,-34,38,17),tin,false,5)
			var col := tin if k=="tin" else (red if k=="kit" else sea)
			_surface(c,Rect2(-44,-23,88,52),col)
			_surface(c,Rect2(-44,-26,88,19),col.lightened(0.12))
			if k=="musicbox":
				_surface(c,Rect2(-37,-18,74,22),dark)
				for x in range(-29,8,6): c.draw_line(Vector2(x,-13),Vector2(x,1),ivory,3)
				_disk(c,Vector2(22,-7),11,red,brass)
			else:
				_surface(c,Rect2(-9,-14,18,16),brass)
				if k=="kit": c.draw_texture_rect_region(ATLAS,Rect2(-37,-3,25,25),CROPS.screw,t)
		"clock","compass":
			if k=="clock": _surface(c,Rect2(-43,-30,86,64),Color("98603f")*t)
			else: c.draw_arc(Vector2(0,-40),8,0,TAU,20,brass,3,true)
			_disk(c,Vector2.ZERO,32,ivory,brass)
			for j in 12:
				var v := Vector2.UP.rotated(j*TAU/12)
				c.draw_line(v*20,v*25,dark,2,true)
			if k=="clock":
				for v in [Vector2(0,-21),Vector2(15,-8)]: c.draw_line(Vector2.ZERO,v,dark,3,true)
			else:
				_poly(c,[9,-24,5,3,-4,0],red)
				_poly(c,[-9,24,5,3,-4,0],dark)
		"coil":
			for y in [-29,21]: _surface(c,Rect2(-39,y,78,11),tin)
			_surface(c,Rect2(-30,-19,60,40),red)
			for i in 10:
				c.draw_line(Vector2(-30,-18+4*i),Vector2(29,-16+4*i),brass,2)
		"bulb","lamp","lantern":
			if k=="bulb":
				_disk(c,Vector2(0,-12),28,ivory,tin)
				_surface(c,Rect2(-13,12,26,28),tin)
				for y in [19,26,33]: c.draw_line(Vector2(-13,y),Vector2(13,y),dark,2)
			elif k=="lamp":
				_surface(c,Rect2(-5,-9,10,50),brass)
				_surface(c,Rect2(-33,31,66,12),sea)
				c.draw_circle(Vector2(0,-1),13,ivory)
				_poly(c,[-23,-38,20,-38,42,-1,-40,-1],sea)
				c.draw_line(Vector2(-37,-4),Vector2(39,-4),brass,4)
			else:
				c.draw_arc(Vector2(0,-22),20,PI,TAU,24,tin,3,true)
				_surface(c,Rect2(-24,-22,48,58),ivory)
				for x in [-19,19]: c.draw_line(Vector2(x,-22),Vector2(x,35),dark,3)
				for y in [-29,29]: _surface(c,Rect2(-29,y,58,13),red)
		"oilskin","patch","satchel","travel_set":
			var bag := k in ["satchel","travel_set"]
			if bag: c.draw_rect(Rect2(-20,-39,40,22),brass,false,6)
			var col := sea if k in ["oilskin","satchel"] else red
			_surface(c,Rect2(-40,-24,80,55),col)
			_surface(c,Rect2(-40,-24,80,28),col.lightened(0.1))
			if bag:
				_surface(c,Rect2(-7,-8,14,20),brass)
				if k=="travel_set": _disk(c,Vector2(24,13),13,ivory,brass)
			else:
				for x in range(-34,33,9): c.draw_line(Vector2(x,21),Vector2(x+4,21),ivory,2)
				if k=="oilskin": c.draw_line(Vector2(18,-24),Vector2(18,30),ivory,6)
		"raincoat":
			c.draw_circle(Vector2(0,-26),18,brass)
			c.draw_circle(Vector2(0,-25),13,dark)
			_poly(c,[-27,-20,26,-20,46,16,33,24,19,5,29,43,-28,43,-19,6,-33,24,-46,16],brass)
			c.draw_line(Vector2(0,-19),Vector2(0,41),brass.darkened(0.5),2)
			for y in [-10,2,14,26]: c.draw_circle(Vector2(5,y),2,dark)
		"flask":
			_surface(c,Rect2(-23,-28,46,70),sea)
			_surface(c,Rect2(-21,-44,42,20),tin)
			_surface(c,Rect2(-24,33,48,10),brass)
			c.draw_rect(Rect2(17,-14,13,38),tin,false,4)
		"chime":
			_poly(c,[-13,-37,13,-37,28,-10,-28,-10],brass)
			for x in [-18,0,18]:
				c.draw_line(Vector2(x,-10),Vector2(x,30),ivory,2)
				_surface(c,Rect2(x-4,0,8,32+x*0.5),sea)
		"sailboat","glass_ship":
			if k=="glass_ship":
				_surface(c,Rect2(-47,-26,94,53),sea)
				c.draw_rect(Rect2(-42,-22,84,43),ivory,false,2)
			_poly(c,[-35,6,36,6,23,20,-21,20],red)
			_poly(c,[-6,-21,-6,3,-29,3],ivory)
			_poly(c,[-2,-21,24,3,-2,3],brass)

static func bird(c:CanvasItem,center:Vector2,factor:float,tint:=Color.WHITE)->void:
	var line:=PackedVector2Array()
	for v in [Vector2(-44,15),Vector2(-14,5),Vector2(-31,-24),Vector2(-2,-12),Vector2(7,0),Vector2(21,-8),Vector2(43,-4),Vector2(24,0),Vector2(12,13),Vector2(-9,17),Vector2(-41,23)]:
		line.append(center+v*factor)
	c.draw_polyline(line,Color("a5393388")*tint,absf(factor)*12,true)
	c.draw_polyline(line,Color("ff7561")*tint,absf(factor)*4,true)
