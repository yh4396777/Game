extends RefCounted
## 一条通路的两侧共用建筑构件。内侧从门缝看到街景，楼梯间露出实际上下方向。
const Faces=preload("res://art/thresholds.png")
const Signs=preload("res://world/passage_signs.gd")
const Mark=preload("res://world/waymarks.gd")
const Depth=preload("res://world/harbor_depth.gd")
const Exterior=preload("res://art/opening.png")
const Harbor=preload("res://art/port.png")
const Hull=preload("res://art/below_deck.png")
const Cloth=preload("res://art/wardrobe.png")
const Wood=preload("res://art/harbor_props.png")
const IRON:=Color("10191d")
const COPPER:=Color("be9559")
const SKY:=Color("8ed7df")
const FRONTS:={
	"apartment":[preload("res://art/street.png"),Rect2(193,461,163,284),67],
	"ferry":[preload("res://art/street.png"),Rect2(746,448,230,294),90],
	"depot":[Hull,Rect2(394,248,368,242),101],
	"factory":[Faces,Rect2(2,117,128,367),52],
	"office":[Faces,Rect2(560,61,413,419),110],
	"club":[Faces,Rect2(1080,529,407,449),99],
	"subway":[Faces,Rect2(1032,58,304,427),91],
	"scrapyard":[Faces,Rect2(80,641,417,343),103],
	"fringe":[Faces,Rect2(550,528,415,473),98]
}

static func site(c:CanvasItem,at:Vector2,id:String,opened:bool,inside:bool) -> void:
	c.draw_set_transform(at)
	var width:=90.
	if FRONTS.has(id):
		var face:Array=FRONTS[id]
		width=face[2]
		c.draw_rect(Rect2(-width*.5-3,-115,width+6,115),IRON)
		c.draw_texture_rect_region(face[0],Rect2(-width*.5,-113,width,113),face[1],
			Color("c8c7bb") if opened else Color("6d7679"))
		if id in ["depot","factory"]:
			var metal:=Rect2(928,810,239,440)
			c.draw_texture_rect_region(Wood,Rect2(-24,-102,50,102),metal,Color("b7b8aa"))
	else:
		# 停渡也能透过灯架看见原来的对岸，海面与拖轮不随木柱一起运动。
		var tar:=Color("b0a79a") if opened else Color("8a939b")
		Mark._glow(c,Vector2(1,2),Vector2(174,21),Color("060b0ff2"))
		Depth.joist(c,-52,-4,104,16,tar.darkened(.28))
		c.draw_texture_rect_region(Depth.Frame,Rect2(-56,-129,112,130),Depth.FERRY,tar)
		c.draw_texture_rect_region(Mark.Quay,Rect2(-69,-93,47,89),Rect2(691,444,311,578),tar)
		if opened:
			Mark._glow(c,Vector2(-40,-114),Vector2(66,64),Color("edb3579f"))
			Mark._glow(c,Vector2(-40,-114),Vector2(16,24),Color("fff3bfcd"))
	if opened:
		if inside:
			c.draw_texture_rect_region(Harbor,Rect2(-12,-97,30,95),Rect2(617,360,132,361),Color("8ec2d4"))
			c.draw_line(Vector2(-13,-96),Vector2(-13,0),IRON,3.)
			c.draw_line(Vector2(18,-96),Vector2(18,0),SKY,1.1)
		else:
			c.draw_line(Vector2(-27,-2),Vector2(29,-2),Color("eaba7e"),1.4)
		_spill(c,SKY if inside else Color("ffc780"))
	else:
		# 停航或夜间封门时，只在门前挂一条带锁的链。
		for side in [-width*.5,width*.5]:
			c.draw_arc(Vector2(side,-65),3.4,0,TAU,10,COPPER,1.4,true)
		c.draw_texture_rect_region(Mark.Quay,Rect2(-width*.5,-67,width,20),Rect2(373,168,813,242),Color("d6c298"))
		c.draw_arc(Vector2(2,-48),3.5,PI,TAU,12,COPPER,1.8,true)
		c.draw_texture_rect_region(Hull,Rect2(-4,-49,12,11),Rect2(1077,275,59,54),Color("dfa578"))
		c.draw_circle(Vector2(2,-45),1.45,IRON,true,-1,true)
	if Signs.PLAQUES.has(id):
		var plaque:Rect2=Signs.PLAQUES[id]
		var w:=minf(91.,42.*plaque.size.x/plaque.size.y)
		Signs.fixture(c,id,Vector2(0,-118),w,.70 if opened else .29)
	c.draw_set_transform(Vector2.ZERO)

static func _spill(c:CanvasItem,hue:Color) -> void:
	Mark._glow(c,Vector2(10,6),Vector2(93,31),Color(hue,.24))
	Mark._glow(c,Vector2(4,1),Vector2(108,12),Color(hue,.26))

static func outside(a:Dictionary,b:Dictionary) -> bool:
	return a.has("wing")!=b.has("wing")

# 门闩两侧各自留着原来使用这条捷径的器械。
static func shortcut(c:CanvasItem,at:Vector2,latch:String) -> void:
	c.draw_set_transform(at)
	match latch:
		"tram":
			for x in [-52,31]:
				c.draw_rect(Rect2(x-2,-116,25,116),IRON)
				c.draw_texture_rect_region(Mark.Windows,Rect2(x,-112,21,47),Rect2(357,526,87,177),Color("c89f73"))
				c.draw_rect(Rect2(x,-56,21,7),Color("963e2a"))
			Mark._panel(c,Hull,Mark.OXIDE,[-50,-137,49,-137,61,-114,-62,-114],Color("8395a3"))
		"hoist":
			Mark.Hoist.service(c)
		"beacon":
			for y in [-144,-140]: c.draw_line(Vector2(-116,y),Vector2(116,y),IRON,2.)
			for x in [-25,25]:
				Mark._bar(c,Vector2(x,-109),Vector2(x,-132),6.)
				c.draw_circle(Vector2(x,-132),10.,IRON,true,-1,true)
				c.draw_circle(Vector2(x,-132),6.,COPPER,false,2.,true)
			c.draw_texture_rect_region(Hull,Rect2(-43,-117,86,11),Mark.PAINT,Color("c16948"))
	c.draw_set_transform(Vector2.ZERO)

# 同一扇前门用同一套构件，后门由货闩和窄雨沿识别。无论从哪边看都不取决于角色朝向。
static func front(c:CanvasItem,at:Vector2,wing:String,inside:bool,service:bool,opened:bool) -> void:
	c.draw_set_transform(at)
	var tint:=Color("778a8d") if service else Color("c5bbb0")
	var trim:=COPPER if wing in ["villa","salon"] else Color("719092")
	var frame:=Rect2(-39,-119,78,119)
	var skin:=Rect2(513,5,230,406)
	c.draw_rect(frame.grow(2),IRON)
	c.draw_texture_rect_region(Wood,frame,skin,tint)
	if opened:
		# 错开的门扇背后，能看到檐下与街外不同的光。
		var view:=Rect2(-10,-103,41,101)
		var broad:bool=wing in ["villa","salon","dorm"]
		c.draw_texture_rect_region(Harbor if inside else Mark.Windows,view,
			Rect2(617,369,177,351) if inside else (Rect2(226,517,126,236) if broad else Rect2(610,16,113,212)),
			Color("a4cbd2") if inside else Color("cc9874"))
		c.draw_line(Vector2(-11,-105),Vector2(-11,0),IRON,3.)
		_spill(c,SKY if inside else COPPER)
	if service:
		c.draw_texture_rect_region(Faces,Rect2(-47,-130,94,32),Rect2(145,575,329,136),tint)
		Mark._bar(c,Vector2(-50,-99),Vector2(48,-99),5.,trim)
		Mark._bar(c,Vector2(-32,-60),Vector2(-32,-25) if opened else Vector2(35,-60),8.,COPPER)
	elif wing=="villa":
		# 修复师门框沿用画框的铜角与穿堂扇纹。
		c.draw_texture_rect_region(Wood,Rect2(-44,-133,88,24),Rect2(454,957,335,57),tint)
		c.draw_texture_rect_region(Wood,Rect2(-15,-132,30,24),Rect2(563,960,133,101),Color(1.48,1.34,1.08))
		for side in [-1,1]:
			Mark._bar(c,Vector2(side*41,0),Vector2(side*41,-114),9.,trim)
			Mark._bar(c,Vector2(side*42,-91),Vector2(side*23,-112),4.,trim)
			for dy in [-107,-22,-11]:
				c.draw_rect(Rect2(side*41-6,dy,12,4),trim)
	elif wing=="salon":
		c.draw_texture_rect_region(Faces,Rect2(-52,-133,104,27),Rect2(1096,526,368,108))
		for side in [-1,1]:
			var x:int=42*side
			Mark._panel(c,Cloth,Mark.FABRIC,[x-11,-106,x+11,-106,x+5,-46,x-5,-46],Color(1.46,.46,.52))
			Mark._panel(c,Cloth,Mark.FABRIC,[x-4,-46,x+4,-46,x+10,-1,x-10,-1],Color(1.18,.39,.44))
			c.draw_line(Vector2(x-7,-46),Vector2(x+7,-46),COPPER,3.)
	elif wing=="dorm":
		c.draw_texture_rect_region(Exterior,Rect2(-55,-130,110,24),Rect2(966,207,471,86),tint)
		c.draw_line(Vector2(-54,-106),Vector2(55,-106),IRON,3.)
		for i in 3:
			var x:=i*18-32
			c.draw_texture_rect_region(Cloth,Rect2(x,-106,15,17+i*6),Mark.FABRIC,[Color(1.13,1.21,1.29),Color(1.26,.78,.58),Color(.84,1.08,1.19)][i])
			c.draw_rect(Rect2(x+3,-110,2,8),COPPER)
	elif wing=="mill":
		c.draw_texture_rect_region(Faces,Rect2(-50,-132,100,39),Rect2(130,139,284,117),tint)
		Mark._bar(c,Vector2(-50,-96),Vector2(50,-96),9.)
		for x in range(-45,47,15): c.draw_line(Vector2(x,-99),Vector2(x+7,-93),Color("d89743"),5.,true)
		for x in [-42,42]:
			for i in 16: c.draw_arc(Vector2(x,-90+5*i),3.,0,TAU,10,trim,1.4,true)
	elif wing=="sewer":
		c.draw_texture_rect_region(Faces,Rect2(-46,-130,92,129),Rect2(1038,81,270,400),Color("7aacab"))
		for side in [-1,1]:
			Mark._bar(c,Vector2(side*44,0),Vector2(side*44,-79),9.,trim)
		c.draw_arc(Vector2(0,-78),44.,PI,2*PI,32,IRON,14.,true)
		c.draw_arc(Vector2(0,-78),45.,PI,2*PI,32,trim,3.,true)
		for j in 4:
			c.draw_line(Vector2(-45,-j*4),Vector2(38,-j*4),Color("63b7c554"),2.)
	else:
		c.draw_rect(Rect2(-46,-134,92,24),IRON)
		# 灯塔门楣是有护网的舱灯，玻璃反光集中在灯芯附近。
		var lamp:=Vector2(0,-116)
		c.draw_circle(lamp,17.,IRON,true,-1,true)
		c.draw_circle(lamp,14.,Color("485c5b"),true,-1,true)
		c.draw_arc(lamp,15.,-2.9,-.13,23,Color("869492"),1.8,true)
		Mark._glow(c,lamp,Vector2(30,30),Color("a6d8c3db"))
		c.draw_circle(lamp,4.2,Color("d6e7c9"),true,-1,true)
		for x in [-8,0,8]:
			var h:=sqrt(183.-x*x)
			c.draw_line(lamp+Vector2(x,-h),lamp+Vector2(x,h),IRON,1.7,true)
		c.draw_line(lamp-Vector2(13,0),lamp+Vector2(13,0),IRON,1.6,true)
		for x in [-46,46]: Mark._bar(c,Vector2(x,-118),Vector2(x,-3),8.,trim)
		Mark._glow(c,lamp,Vector2(94,72),Color("b8decf59"))
	c.draw_set_transform(Vector2.ZERO)

static func stairs(c:CanvasItem,at:Vector2,higher:bool,wing:String) -> void:
	c.draw_set_transform(at)
	var brass:=wing in ["villa","salon"]
	var trim:=Color("91714f") if brass else Color("687678")
	var light:=Color("dbb176") if higher else Color("839fa9")
	# 楼梯在纵深里转弯。仰视露出踏步立面，俯视露出下行扶手的端头。
	var wall:=Rect2(-35,-112,70,112)
	c.draw_rect(wall.grow(4),IRON)
	c.draw_texture_rect_region(Hull,wall,Rect2(765,259,214,243),Color("504e4b"))
	c.draw_texture_rect_region(Hull,Rect2(-28,-102,56,102),Rect2(336,523,289,226),Color("525960"))
	c.draw_rect(Rect2(-28,-102,56,102),Color("080e1390"))
	for side in [-1,1]:
		c.draw_texture_rect_region(Hull,Rect2(-37 if side<0 else 28,-110,9,110),Rect2(952,262,40,244),trim)
		Mark._bar(c,Vector2(side*29,-105),Vector2(side*29,-1),3.,trim)
	var lamp:=Vector2(10,-91) if higher else Vector2(-12,-34)
	Mark._glow(c,lamp,Vector2(60,53),Color(light,.38))
	c.draw_circle(lamp,3.6,IRON,true,-1,true)
	c.draw_circle(lamp,2.2,light,true,-1,true)
	# 踏步在纵深处变窄。上行亮度来自顶端壁灯，下行则在近处留住门槛反光。
	var height:=68. if higher else 29.
	for i in 8:
		var u:=pow(i/8.,1.32)
		var v:=pow((i+1.)/8.,1.32)
		var y:=height*(u-1.)
		var h:=height*(v-u)
		var width:=lerpf(13.,28.,v)
		var shade:=lerpf(.71,.44,v) if higher else lerpf(.23,.68,v)
		var step:=Rect2(-width,y,2.*width,h+.35)
		c.draw_texture_rect_region(Hull,step,Rect2(925,534+i*16,203,15),trim*Color(shade,shade,shade))
		c.draw_line(Vector2(-width,y),Vector2(width,y),Color(light,shade*.77),1.15)
		c.draw_line(Vector2(-width,y+h-.5),Vector2(width,y+h-.5),Color("081118ce"),1.)
	for side in [-1,1]:
		var x:int=side*31
		Mark._bar(c,Vector2(x,0),Vector2(x,-48),4.,trim)
		Mark._bar(c,Vector2(x,-48),Vector2(side*14,-86 if higher else -25),3.4,trim)
		c.draw_circle(Vector2(x,-49),3.3,trim,true,-1,true)
		c.draw_circle(Vector2(x-.6,-50),1.3,trim.lightened(.26),true,-1,true)
	c.draw_texture_rect_region(Hull,Rect2(-40,-115,80,10),Rect2(526,262,337,42),Color("998c81"))
	c.draw_line(Vector2(-38,-107),Vector2(38,-107),trim,1.2)
	c.draw_set_transform(Vector2.ZERO)
