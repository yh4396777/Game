extends Node2D
## 床头钉着查询处退回的纸，合照洗出后压在它上面。
const RELICS:=preload("res://art/west_lane/relics.png")
const Form=preload("res://ui/pickup_form.gd")
const VISIT=preload("res://art/pickup/visits.png")
const PHOTO_CROP:=Rect2(773,688,758,330)
const LIFE:=preload("res://art/west_lane/daily_life.png")
const WALL:=preload("res://art/facade.png")
const BASIN:=Rect2(17,174,460,209)
const CLOTHES:=Rect2(472,98,642,359)
const MEDICINE:=Rect2(1131,118,354,306)
const LIGHT:=Rect2(27,532,421,406)
const BOOTS:=Rect2(461,567,553,373)
const OIL:=Rect2(1024,552,494,413)
const BULB:=Vector2(256,358)
const GLASS:=[Rect2(292,335,13,31),Rect2(307,335,12,31),Rect2(322,335,12,31),Rect2(336,335,12,31)]
const LEAK:=Vector2(355,370)
const POOL:=Vector2(355,455.2)
const FALL:=.46
const PAUSES:=[1.77,2.52,1.03,2.92,2.15,1.14,3.27]
const APRON:=Rect2(164,11,274,616)
const SCALE:=Rect2(640,60,586,523)
const RACK:=Rect2(20,663,572,582)
const ROUTES:=Rect2(626,663,621,564)
const LINEN:=Color(1.01,1.24,1.19)
const PAPERS:=Rect2(232,372,56,39)
const PHOTO:=Vector2(260,391)
const STOOL:=[
	[Vector2(660,420),Vector2(679,418),Vector2(707,419),Vector2(712,420),
	Vector2(712,429),Vector2(660,429)],
	[Vector2(676,429),Vector2(694,429),Vector2(705,438),Vector2(712,467),
	Vector2(707,467),Vector2(702,440),Vector2(695,433),Vector2(690,433),
	Vector2(691,467),Vector2(681,467),Vector2(682,432),Vector2(675,435),
	Vector2(669,440),Vector2(665,467),Vector2(659,467),Vector2(666,438)],
	[Vector2(664,457),Vector2(707,457),Vector2(707,460),Vector2(664,460)]]
var photo_lifted:=false
var has_print:=false
var bare:=false
var tint:=Color.WHITE
var impacts:=0
var until_drop:=.96
var ripple:=1.
var _lamp:Texture2D
var _night:=false

func _ready() -> void:
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	_wall()
	upstairs(self,tint*Color("c6c8c3"),photo_lifted,has_print)
	downstairs(self,tint,bare)

func _pool(at:Vector2,r:Vector2,hue:Color) -> void:
	draw_texture_rect(_lamp,Rect2(at-r,r*2.),false,hue)

static func _prop(c:CanvasItem,crop:Rect2,at:Vector2,w:float,color:Color) -> void:
	var size:=crop.size*(w/crop.size.x)
	c.draw_texture_rect_region(LIFE,Rect2(at+Vector2(1.2,1.),size),crop,Color("08080599"))
	c.draw_texture_rect_region(LIFE,Rect2(at,size),crop,color)

# 小气窗取自同栋楼的北窗。窗台的铁皮翘起来，水沿右角往下滴。
func _wall() -> void:
	var cool:=Color("899baa") if _night else Color("d2e0e1")
	_pool(Vector2(319,353),Vector2(101,61),Color("1118208b"))
	draw_texture_rect_region(WALL,Rect2(288,331,65,40),Rect2(475,12,185,149),cool*tint)
	draw_texture_rect_region(WALL,Rect2(286,367,70,4),Rect2(589,145,106,10),Color("abb7bd")*tint)
	draw_texture_rect_region(WALL,Rect2(348,332,4,37),Rect2(922,35,11,115),cool*tint)
	# 同一道锈水印分成干透的外缘和还在渗水的近墙一侧。
	for i in 17:
		var x:=350.+sin(i*4.37)*4.8
		var p:=Vector2(x,371.)
		var run:=Vector2(1.+cos(i)*1.3,7.+30.*pow(.5+.5*cos(i*3.7),2.))
		draw_line(p,p+run,Color("3e281d25"),.9+(i%4)*.36,true)
		draw_line(p+Vector2.RIGHT,p+run*.64,Color("0a161c26"),.77,true)
	_pool(Vector2(346,418),Vector2(51,58),Color("18253267"))
	_pool(Vector2(255,383),Vector2(61,83),Color("ffb05154"))
	_pool(Vector2(297,459),Vector2(98,29),Color("0e100eea"))
	_pool(Vector2(404,460),Vector2(66,19),Color("0b1116b9"))
	for x in [237,261,311,322,379,387,396,533,536,681]:
		_pool(Vector2(x,463.4),Vector2(11,2.7),Color("07090bec"))
	# 靴底带砂，脚跟在同一段楼板上蹭掉了漆。
	for i in 68:
		var x:=242.+fposmod(i*43.71,168.)
		var at:=Vector2(x,461.2+sin(i*17.)*2.25)
		var width:=.6+fposmod(i*3.41,8.)
		var strength:=.11+.18*(1.-smoothstep(14.,65.,absf(x-364.)))
		draw_line(at,at+Vector2(width,-.31*sin(i)),Color("d0a579",strength),.43,true)
	_prop(self,LIGHT,Vector2(238,338),29.,Color("faddb5"))
	_pool(BULB,Vector2(14,13),Color("ffb342b4"))
	_pool(BULB+Vector2(0,2),Vector2(4.3,5.),Color("ffebbaca"))
	# 凳脚左边有空隙，伸腿时不碰盆。湿印能在雨停后留下。
	_pool(POOL+Vector2(-1,7.3),Vector2(23,3.4),Color("0a1017ed"))
	_prop(self,BASIN,Vector2(339.5,450.6),28.8,tint*Color("afd0dc"))
	# 保养用油总在台钳左边，沿桌板端面向下渗。
	_pool(Vector2(573,422),Vector2(35,4.4),Color("1a1817c9"))
	for i in 14:
		var p:=Vector2(562.+sin(i*5.1)*9.,420.)
		draw_line(p,p+Vector2(0,2.5+fposmod(3.6*i,5.)),Color("23140b5a"),1.,true)
	_prop(self,OIL,Vector2(553,397),29.,tint*Color("c6b8a4"))

# 这一层在折叠床和床头搁板画完之后、老雷之前。
static func bedside(c:CanvasItem,dim:Color) -> void:
	_prop(c,BOOTS,Vector2(263,442),32.,dim*Color("c2b8a5"))
	_prop(c,CLOTHES,Vector2(296,412.5),42.,dim*Color("dacabd"))
	_prop(c,MEDICINE,Vector2(329,367.3),15.5,dim*Color("e8d8c2"))

# 滴水和搪瓷声认同一次落水。涨雨只缩短等候，落下的水珠不在半空变速。
func advance(delta:float,rain:float) -> void:
	ripple+=delta
	if rain<.02 and until_drop>FALL: return
	var wait:=maxf(0.,until_drop-FALL)
	var rate:=.55+rain*.94
	var held:=minf(delta,wait/rate)
	until_drop-=held*rate+(delta-held)
	if until_drop<=0.:
		ripple=-until_drop
		impacts+=1
		until_drop+=PAUSES[impacts%PAUSES.size()]

func air(c:CanvasItem,t:float,rain:float,wetness:float,reduced:bool) -> void:
	var blue:=Color("b6ddf5")
	if wetness>.02:
		c.draw_texture_rect(_lamp,Rect2(333,459,49,5),false,Color(blue,.26*wetness))
	if reduced: return
	if until_drop<FALL:
		var f:=1.-until_drop/FALL
		var p:=LEAK.lerp(POOL,f*f)
		c.draw_line(p-Vector2(0,.35+f*2.25),p,Color(blue,.77),.63,true)
		c.draw_circle(p,.47,Color("dcf6ff"),true,-1.,true)
	elif rain>.02:
		c.draw_circle(LEAK,.64-.49*smoothstep(.54,1.96,until_drop),Color(blue,.8),true,-1.,true)
	if ripple<.49:
		var f:=ripple/.49
		c.draw_set_transform(POOL,0,Vector2(1,.14))
		c.draw_arc(Vector2.ZERO,1.+7.7*sqrt(f),0,TAU,23,Color(blue,.92*(1.-f)),1.53,true)
		c.draw_set_transform(Vector2.ZERO)
		for sign_x in [-1.,1.]:
			var p:=POOL+Vector2(4.*sign_x*f,-8.*f*(1.-f*1.9))
			if p.y<POOL.y: c.draw_circle(p,.38,Color(blue,.65),true,-1.,true)
	# 灰尘只在灯罩下方的暖光里出现。
	for j in 29:
		var v:=fposmod(j*.732+t*(.033+.007*(j%4)),1.)
		var x:=sin(j*41.81+t*.48)*(.24+v)*28.
		var at:=BULB+Vector2(x,5.+v*58.)
		c.draw_circle(at,.24+.11*(j%2),Color("ffdfab",.47*sin(v*PI)),true,-1.,true)

static func _hang(c:CanvasItem,src:Rect2,at:Vector2,w:float,light:Color) -> void:
	var r:=Rect2(at,src.size*(w/src.size.x))
	c.draw_texture_rect_region(RELICS,Rect2(at+Vector2(1.3,1.3),r.size),src,Color("080a0b99"))
	c.draw_texture_rect_region(RELICS,r,src,light)

# 墙上和手里共用同一张留白的冲印，裁掉相邻镜头的分隔线。
static func photograph(c:CanvasItem,area:Rect2,light:=Color.WHITE)->void:
	var rim:=area.size.x*.014
	var paper:=Rect2(169,373,413,272)
	c.draw_texture_rect_region(Form.ROOM,area,paper,light*Color("eee8da"))
	c.draw_texture_rect_region(VISIT,area.grow_individual(-rim,-rim,-rim,-rim*1.8),PHOTO_CROP,light)
	c.draw_rect(area.grow(-rim*.32),light*Color("6e54312d"),false,rim*.09,true)

static func upstairs(c:CanvasItem,light:Color,lifted:=false,portrait:=false) -> void:
	var sheet:=PAPERS.grow(-2.)
	var pin:=Vector2(PHOTO.x-1.,sheet.position.y+1.8)
	c.draw_rect(sheet.grow(.7),Color("534b413e"))
	if not lifted:
		c.draw_rect(Rect2(sheet.position+Vector2(1.1,1.6),sheet.size),Color("08090394"))
		Form.draw_sheet(c,true,sheet,false,false)
		c.draw_rect(sheet,Color(light*Color("efd7ac"),.20))
		if portrait:
			c.draw_set_transform(PHOTO+Vector2(0.,3.1),-.067)
			var frame:=Rect2(-27.,-12.7,54.,25.4)
			c.draw_rect(frame.grow(.39),Color("101820aa"))
			photograph(c,frame,light*Color("ffefe6"))
			c.draw_set_transform(Vector2.ZERO)
	c.draw_circle(pin+Vector2(.4,.6),1.35,Color("221912cf"),true,-1.,true)
	c.draw_circle(pin,.88,Color("765b39"),true,-1.,true)
	c.draw_circle(pin-Vector2(.26,.31),.45,Color("ffe5a5"),true,-1.,true)
	# 床脚的矮凳从工台那只取样。凳脚踩在楼板上，座沿对齐起身前的髋部。
	for part in STOOL:
		var pos:Vector2=Vector2(372,438.5)+(part[0]-STOOL[0][0])*.57
		preload("res://world/district_decor.gd")._cutout(c,preload("res://art/facade.png"),
			pos,.57,PackedVector2Array(part),light)
	# 旧枪套已空。修过的膝托留在包旁，路线单压在修理台后。
	_hang(c,RACK,Vector2(458,346),51.,light)
	_hang(c,ROUTES,Vector2(638,337),73.,light*Color("dcc8ab"))

static func downstairs(c:CanvasItem,light:Color,unfinished:bool) -> void:
	# 装台前后不挪钩子。装好台面，秤盘和布面才吃到灯下的反光。
	var bounce:=light*(Color("948e87") if unfinished else Color("ded1b8"))
	_hang(c,SCALE,Vector2(591,501),48.,bounce)
	_hang(c,APRON,Vector2(688,491),25.,bounce*LINEN)

static func behind_counter(shop) -> void:
	# 交易近景里两件旧物仍在柜台后，避开货架各格、电话和订单板。
	for row in [[APRON,Rect2(1214,238,72,162),LINEN],[SCALE,Rect2(1090,166,104,93),Color.WHITE]]:
		var area:Rect2=row[1]
		var shadow:=Rect2(area.position+Vector2(4,4),area.size)
		shop._plane(RELICS,shadow,13.96,4,row[0]).modulate=Color("080a0bad")
		var figure:Sprite3D=shop._plane(RELICS,area,13.89,4,row[0])
		figure.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		figure.modulate=Color("d2c5ac")*row[2]
