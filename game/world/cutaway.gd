extends Node2D
## Painted surfaces are registered to actual floor heights. The light pass
## sits behind actors and the lead silhouettes move on a nearer optical plane.
const WHARF=preload("res://art/cutaways.png")
const HALLS=preload("res://art/galleries.png")
const BELOW=preload("res://art/below_deck.png")
const FRONT=preload("res://art/apron.png")
const PLATES:={
	"factory":[WHARF,0,2], "ferry":[WHARF,1,0], "apartment":[WHARF,2,4],
	"depot":[WHARF,3,3], "office":[HALLS,0,4], "subway":[HALLS,1,3],
	"scrapyard":[HALLS,2,2], "fringe":[HALLS,2,3], "club":[HALLS,3,0]}
const PARTS:=[Rect2(12,78,473,406),Rect2(489,196,534,290),Rect2(1024,76,509,407),
	Rect2(6,570,494,405),Rect2(509,523,481,455),Rect2(999,529,528,448)]
const FOCUS:={"factory":376.,"apartment":557.,"depot":479.,"office":594.,"club":636.,
	"subway":528.,"fringe":499.,"scrapyard":451.,"ferry":518.}
var wash:=ShaderMaterial.new()

func _init()->void:
	wash.shader=preload("res://world/printed_light.gdshader")
	material=wash

static func backdrop(c:Node2D,area:String,night:float,rain:float)->void:
	if not PLATES.has(area): return
	var plate:Array=PLATES[area]
	var n:int=plate[1]
	# Preserve appliances, service hatches and the cold room. The apartment
	# play lane keeps the kitchen and the fridge; its lit window is upstairs.
	var floor_id:=2 if area=="apartment" else 1
	var source:=Rect2(3,n*256+4,1529,245)
	var split:=651. if area!="ferry" else 649.
	var target:=Rect2(221,765-150*floor_id-141,split,142)
	var sky:=Color("efeae3").lerp(Color("b7ccdf"),night*.77+rain*.19)
	# 旧窗透进冷天光，保留前面的柜台灯，别把墙画里的白天带进夜里。
	if area=="office": sky=sky.lerp(Color("7b95ac"),night*.79)
	if area=="subway": sky=Color("d9c5c7").lerp(Color("8f96a3"),night*.72)
	if area=="scrapyard":
		source=Rect2(322,518,1194,243)
		sky=sky.lerp(Color("a8c5b8"),.44)
	if area=="apartment":
		target=Rect2(222,324,321,141)
		source=Rect2(4,516,576,244)
	c.draw_texture_rect_region(plate[0],target,source,sky)
	if area in ["ferry","depot","factory","fringe"]:
		var bottom:=0 if area=="ferry" else (3 if area=="depot" else 2)
		c.draw_texture_rect_region(BELOW,Rect2(218,623,654,142),Rect2(7,bottom*256+3,1522,248),Color("98aeb7") if bottom==0 else Color("958980"))
	if area=="factory":
		c.draw_texture_rect_region(WHARF,Rect2(221,323,651,142),Rect2(6,771,1518,240),sky)
	if area in ["factory","depot","office","club","fringe","subway"]:
		var upper:=3 if area!="subway" else 2
		var row:=1 if area=="subway" else (0 if area in ["office","club"] else 2)
		c.draw_texture_rect_region(HALLS,Rect2(221,765-150*upper-141,651,142),Rect2(4,256*row+4,1526,245),sky.darkened(.28))

func sync(m)->void:
	visible=m.stage.visible and not m.lens.in_room
	if not visible: return
	var area:String=m.house._area
	var air=m.weather
	wash.set_shader_parameter("open_air",not m.house.visible)
	wash.set_shader_parameter("day",1.-smoothstep(13.,21.,air.hour))
	wash.set_shader_parameter("squall",air.intensity)
	wash.set_shader_parameter("shaft",FOCUS.get(area,585.))
	wash.set_shader_parameter("lamp",float(m.s.lit()))
	wash.set_shader_parameter("focus",m.player.position)
	wash.set_shader_parameter("clock",m.phase if not m.T.reduced else 0.)

func _draw()->void:
	draw_rect(Rect2(-840,-430,3480,1730),Color.WHITE)

static func _near(c:Node2D,m,p:Vector2,w:float,part:int,hanging:=false)->void:
	var src:Rect2=PARTS[part]
	var shift:float=(p.x-m.stage.to_local(Vector2(800,450)).x)*.086
	var size:=Vector2(w,w*src.size.y/src.size.x)
	var rect:=Rect2(p+Vector2(shift-w*.5,-size.y if not hanging else 0.),size)
	var view:Rect2=m.stage.get_global_transform().affine_inverse()*preload("res://world/night_frame.gd").rect(m)
	if not view.intersects(rect): return
	# Never hide contact, an enemy or a floor-level pickup behind a prop.
	var overlap:=0.
	for person in [m.player,m.guest]+m.watchers:
		if not person.visible: continue
		var b:Vector2=person.position
		var hit:=rect.grow(17.).intersection(Rect2(b-Vector2(29,105),Vector2(58,103)))
		if hit.has_area(): overlap=maxf(overlap,smoothstep(0.,1400.,hit.get_area()))
	var alpha:=lerpf(.98,.22,overlap)
	c.draw_texture_rect_region(FRONT,rect,src,Color(.23,.245,.26,alpha))

static func foreground(c:Node2D,m)->void:
	if not m.follow or m.lens.in_room or m.stage.scale.x<1.2: return
	if m.street.visible or m.pier.visible:
		if m.street.visible and m.s.harbor.roaming: return
		for x in [278.,940.,1440.]:
			_near(c,m,Vector2(x,627),101.,1)
		return
	var area:String=m.house._area
	if m.house.visible and PLATES.has(area):
		var part:=int(PLATES[area][2]) if PLATES.has(area) else 3
		_near(c,m,Vector2(268,620),68.,part)
		_near(c,m,Vector2(825,620),80.,1 if area in ["ferry","depot"] else 3)
		_near(c,m,Vector2(639 if area=="ferry" else 455,768),59.,3)
		_near(c,m,Vector2(840,470),66.,4 if part in [4,0] else 2)
		if area in ["depot","factory","scrapyard"]:
			_near(c,m,Vector2(283,469),79.,2)
			_near(c,m,Vector2(591,470),68.,3)
			_near(c,m,Vector2(680,469),77.,5,true)
