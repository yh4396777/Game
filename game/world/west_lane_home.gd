extends Node2D
## 床头钉着查询处退回的纸，合照洗出后压在它上面。
const RELICS:=preload("res://art/west_lane/relics.png")
const Form=preload("res://ui/ward_sheet.gd")
const VISIT=preload("res://art/pickup/visits.png")
const PHOTO_CROP:=Rect2(773,688,758,330)
const LIFE:=preload("res://art/west_lane/daily_life.png")
const WALL:=preload("res://art/facade.png")
const Art=preload("res://ui/icons.gd")
const Gear=preload("res://world/opening_gear.gd")
const LORRY=preload("res://art/bakery_truck.png")
# 下排玻璃在原画里的净宽，留出门框、把手、横梁及窗外的系缆桩。
const FRONT_PANES:=[Vector2(20,49),Vector2(53,81),Vector2(89,113),Vector2(134,154),
	Vector2(174,239),Vector2(245,320),Vector2(328,391),Vector2(398,461)]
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
var _charging:=false
var _hung:=false
var _performance
var handset_light:float:
	get: return _at_hook(_charging,"mobile",.74)
var pack_shadow:float:
	get: return _at_hook(_hung,"bag",.98)
static var _cot:ArrayMesh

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

# 多年侧睡压松了枕下的帆布。只让布面和缝边受力，支杆和四个脚点保留原画的位置。
static func _canvas_bed(src:Rect2,atlas:Vector2)->ArrayMesh:
	var verts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	var order:=PackedInt32Array()
	const DIVISIONS:=24
	var size:=src.size*(122./src.size.x)
	for v:float in [0.,.25,.33,.405,1.]:
		for i in DIVISIONS+1:
			var u:=float(i)/DIVISIONS
			var slack:=exp(-pow((u-.365)/.183,2.))
			var down:=slack*(1.-smoothstep(.225,.405,v))
			var p:=Vector2(u,v)
			verts.append(Vector2(225.,465.-size.y)+size*p+Vector2(0.,4.25*down))
			uv.append((src.position+src.size*p)/atlas)
			var side:=Color("f2dec1").lerp(Color("a7b8c1"),smoothstep(.1,.86,u))
			colors.append(side.darkened(.24*down+.12*smoothstep(.3,.55,v)))
			if v==0. or i==0: continue
			var k:=verts.size()-1
			var top:=k-DIVISIONS-1
			order.append_array(PackedInt32Array([top-1,top,k,k,k-1,top-1]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_INDEX]=order
	var model:=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return model

static func berth(c:CanvasItem,texture:Texture2D,src:Rect2,dim:Color) -> void:
	if not _cot: _cot=_canvas_bed(src,texture.get_size())
	c.draw_mesh(_cot,texture,Transform2D(0.,Vector2(1.7,1.1)),Color("08070a8e"))
	c.draw_mesh(_cot,texture,Transform2D.IDENTITY,dim)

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
	_pool(Vector2(350,419),Vector2(48,50),Color("16253494"))
	_pool(Vector2(260,395),Vector2(62,68),Color("ffb05164"))
	_pool(Vector2(226,412),Vector2(18,58),Color("0a0b0ca3"))
	_pool(Vector2(371,419),Vector2(18,52),Color("111a23a4"))
	_pool(Vector2(297,459),Vector2(98,29),Color("0e100eea"))
	_pool(Vector2(404,460),Vector2(66,19),Color("0b1116b9"))
	# 起身换靴、站定取物、转身离开，三处磨白的木纹沿走向逐渐稀疏。
	for scuff:Vector3 in [Vector3(306,24,1.),Vector3(391,31,.82),Vector3(423,23,.66),Vector3(469,20,.35)]:
		_pool(Vector2(scuff.x,463.),Vector2(scuff.y+7.,3.9),Color("b38b5d",.33*scuff.z))
		for i in int(scuff.z*14.):
			var p:=Vector2(scuff.x+sin(i*2.35+scuff.x)*scuff.y*.67,462.5+sin(i*17.)*1.32)
			var w:=.6+fposmod(i*3.41,9.)
			draw_line(p-Vector2(w*.29,0),p+Vector2(w,-.27*sin(i)),Color("d0ac88",.33*scuff.z),.49,true)
	for x in [235,259,294,320,374,386,399,536,664,685,709]:
		_pool(Vector2(x,463.4),Vector2(8,2.35),Color("07090bf1"))
	_pool(Vector2(279,462.9),Vector2(21,3.4),Color("07090bfe"))
	_pool(Vector2(448,456),Vector2(13,12),Color("0d131987"))
	# 旧套摘走后，晒不到光的漆还留在柜门上。钩子脱落处能看到两处铜底。
	var mark:=Rect2(373,344,31,26.3)
	draw_texture_rect_region(Art.COUNTER,mark,Art.SUNDRIES.slug_pistol,Color("ded7b443"))
	for p in [Vector2(380,349),Vector2(399,361)]:
		draw_circle(p+Vector2(.2,.49),.93,Color("f0cd7a78"),true,-1.,true)
		draw_circle(p,.76,Color("16110fce"),true,-1.,true)
	_prop(self,LIGHT,Vector2(238,338),29.,Color("faddb5"))
	_pool(BULB,Vector2(14,13),Color("ffb342b4"))
	_pool(BULB+Vector2(0,2),Vector2(4.3,5.),Color("ffebbaca"))
	# 凳脚左边有空隙，伸腿时不碰盆。湿印能在雨停后留下。
	_pool(POOL+Vector2(-1,7.3),Vector2(23,3.4),Color("0a1017ed"))
	_prop(self,BASIN,Vector2(339.5,450.6),28.8,tint*Color("afd0dc"))
	# 油罐留在左手边。右手从台面抬起时，擦过木沿的油比罐底一圈薄。
	_pool(Vector2(582,421),Vector2(56,6.5),Color("302113d0"))
	_pool(Vector2(566,420),Vector2(14,2.7),Color("120d0df3"))
	_pool(Vector2(598,421),Vector2(34,2.7),Color("191819ce"))
	for p:Vector2 in [Vector2(562,5.8),Vector2(568,2.9),Vector2(581,3.7),Vector2(603,2.)]:
		_pool(Vector2(p.x,420.+p.y*.44),Vector2(1.8,p.y),Color("2a1608d4"))
		draw_line(Vector2(p.x+.35,420.),Vector2(p.x,420.+p.y),Color("2d1f12a9"),.69,true)
	draw_polyline(PackedVector2Array([Vector2(581,419.9),Vector2(598,420.1),Vector2(608,419.6),Vector2(617,419.7)]),Color("e9cfa579"),.71,true)
	_prop(self,OIL,Vector2(552,397),29.,tint*Color("d2bfab"))

# 这一层在折叠床和床头搁板画完之后、老雷之前。
static func bedside(c:CanvasItem,dim:Color) -> void:
	_prop(c,BOOTS,Vector2(263,442),32.,dim*Color("c2b8a5"))
	_prop(c,CLOTHES,Vector2(296,412.5),42.,dim*Color("dacabd"))
	_prop(c,MEDICINE,Vector2(329,367.3),15.5,dim*Color("e8d8c2"))

# 拿起时物品已进包，手还没伸到。反光与阴影跟随 opening_gear 的同一次伸手。
func hooks(flow,performance)->void:
	var intro:bool=flow.stage=="intro"
	_performance=performance if intro else null
	_charging=intro and not flow.flags.has("mobile")
	_hung=intro and not flow.flags.has("bag")

func _at_hook(present:bool,id:String,away:float)->float:
	if _performance and _performance.scene==id:
		return 1.-smoothstep(.43,away,_performance.seconds)
	return float(present)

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
	var screen:=float(_charging) if reduced else handset_light
	var shadow:=float(_hung) if reduced else pack_shadow
	if screen>0.:
		var pulse:=1. if reduced else .95+.16*sin(t*3.)
		c.draw_texture_rect(_lamp,Rect2(Gear.SHELF-Vector2(25,17),Vector2(50,26)),false,Color("84f2db",screen*pulse*.51))
		c.draw_texture_rect(_lamp,Rect2(Gear.SHELF-Vector2(10,5),Vector2(20,10)),false,Color("bdffe9",screen*pulse*.58))
	if shadow>0.:
		c.draw_texture_rect(_lamp,Rect2(Gear.HANGER-Vector2(13,4),Vector2(32,40)),false,Color("0a0c0e",shadow*.96))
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

# 远处的纸只有三栏、五行、四次勾记和斜盖的蓝章。拿到眼前才排完整的住院记录。
static func _pinned(c:CanvasItem,light:Color,pin:Vector2,sheet:Rect2)->void:
	c.draw_set_transform(pin,-.034)
	var r:=Rect2(sheet.position-pin,sheet.size)
	var paper:=Color("fff2da")*light
	var ink:=Color(Form.BLUE,.49)*light
	c.draw_rect(Rect2(r.position+Vector2(1.3,1.5),r.size),Color("08090394"))
	c.draw_texture_rect_region(Form.ROOM,r,Rect2(169,373,413,272),paper)
	c.draw_line(Vector2(-22,6.3),Vector2(24,6.3),ink,.73,true)
	c.draw_line(Vector2(-22,10.6),Vector2(24,10.6),ink,.5,true)
	for j in 5:
		var y:=13.5+j*2.73
		c.draw_line(Vector2(-22,y),Vector2(24,y),Color(ink,.23),.38,true)
		if j>0:
			var p:=Vector2(6.2+sin(j)*.72,y-1.15)
			c.draw_polyline(PackedVector2Array([p,p+Vector2(.74,.53),p+Vector2(2.6,-1.08)]),ink,.54,true)
	for x in [-12.4,3.9]: c.draw_line(Vector2(x,10.6),Vector2(x,24.5),ink,.41,true)
	c.draw_set_transform(pin+Vector2(16.6,2.98),-.109)
	c.draw_rect(Rect2(-6,-2.29,12,4.58),Color(ink,.09))
	c.draw_rect(Rect2(-6,-2.29,12,4.58),ink,false,.75,true)
	c.draw_set_transform(Vector2.ZERO)

static func upstairs(c:CanvasItem,light:Color,lifted:=false,portrait:=false) -> void:
	var sheet:=PAPERS.grow(-2.)
	var pin:=Vector2(PHOTO.x-1.,sheet.position.y+1.8)
	c.draw_rect(sheet.grow(.7),Color("534b413e"))
	if not lifted:
		_pinned(c,light,pin,sheet)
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

# 顾客放钱的左端与掌柜支肘的内沿最亮。沿下是积灰的背光面。
func worn_edge(c:CanvasItem)->void:
	var hue:=Color("ecb67e")*tint
	c.draw_texture_rect(_lamp,Rect2(459,555,252,10),false,Color("141414ca"))
	c.draw_texture_rect(_lamp,Rect2(445,549,129,11),false,Color(hue,.38))
	c.draw_texture_rect(_lamp,Rect2(562,548,113,12),false,Color(hue,.31))
	c.draw_texture_rect(_lamp,Rect2(454,601,262,13),false,Color("0a1116e2"))
	for r:Vector2 in [Vector2(466,478),Vector2(479,511),Vector2(515,532),Vector2(594,610),Vector2(611,631)]:
		c.draw_line(Vector2(r.x,554.2),Vector2(r.y,554.2),Color(hue,.64 if r.y==511 else .35),.79,true)
	c.draw_line(Vector2(471.2,555),Vector2(472,568),Color("b78d6184"),.81,true)

# 夜雨里远处的货车从右往左。柜台机位另有自己的近景，切过去时整栋楼停止绘制。
static func crossing(t:float,night:bool,rain:float,reduced:bool)->float:
	if not night or reduced or rain<.02: return -1.
	var elapsed:=fposmod(t,91.)
	for start:float in [20.,58.3]:
		if elapsed>=start and elapsed<start+3.8: return (elapsed-start)/3.8
	return -1.

func road(c:CanvasItem,t:float,rain:float,wetness:float,reduced:bool)->void:
	var pass_at:=crossing(t,_night,rain,reduced)
	if pass_at<0.: return
	var span:=154.
	var h:=span*LORRY.get_height()/LORRY.get_width()
	# 车轮低于石窗台。只看得见车厢和驾驶室，不能让整辆车浮在河面上。
	var box:=Rect2(lerpf(528.,74.,pass_at),592.-h,span,h)
	var head:=box.position+box.size*Vector2(.04,.60)
	var film:=sin(PI*pass_at)*smoothstep(.02,.56,rain)
	var beam:=Rect2(head-Vector2(47,18),Vector2(68,36))
	var wash:=Color("ffd59c")
	for gap:Vector2 in FRONT_PANES:
		var opening:=Rect2(220.+gap.x*1090./1672.,504.,(gap.y-gap.x)*1090./1672.,65.)
		_through(c,opening,box,LORRY,Color("999fab",film*.82))
		_through(c,opening,beam,_lamp,Color(wash,film*.84))
		_through(c,opening,Rect2(head-Vector2(7,6),Vector2(14,12)),_lamp,Color("fff1ca",film))
		# 窗棂也截断投到墙裙与地板上的光。上缘紧贴窗台，下缘止于柜脚。
		var left:=opening.position.x-9.
		var right:=minf(opening.end.x-9.,462.)
		if right<=left: continue
		var patch:=Rect2(left,569.,right-left,41.)
		_through(c,patch,Rect2(head.x-80.,556.,106.,53.),_lamp,Color(wash,film*.43))
		_through(c,patch,Rect2(head.x-77.,601.,101.,10.),_lamp,Color(wash,film*wetness*.68))

static func _through(c:CanvasItem,opening:Rect2,box:Rect2,art:Texture2D,hue:Color)->void:
	if not opening.intersects(box): return
	var overlap:=opening.intersection(box)
	var scale_px:=art.get_size()/box.size
	var source:=Rect2((overlap.position-box.position)*scale_px,overlap.size*scale_px)
	c.draw_texture_rect_region(art,overlap,source,hue)

static func behind_counter(shop) -> void:
	# 交易近景里两件旧物仍在柜台后，避开货架各格、电话和订单板。
	for row in [[APRON,Rect2(1214,238,72,162),LINEN],[SCALE,Rect2(1090,166,104,93),Color.WHITE]]:
		var area:Rect2=row[1]
		var shadow:=Rect2(area.position+Vector2(4,4),area.size)
		shop._plane(RELICS,shadow,13.96,4,row[0]).modulate=Color("080a0bad")
		var figure:Sprite3D=shop._plane(RELICS,area,13.89,4,row[0])
		figure.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		figure.modulate=Color("d2c5ac")*row[2]
