extends "res://world/item_models.gd"
## 柜台旧货。部件坐标随同一件模型转动，贴背面的接点必须翻过来摸。
const Radio=preload("res://shop/radio_deal.gd")
const GOLD:="c79554"
const RED:="7c3320"
const IRON:="363432"
const LEATHER:="522f22"
var radio
var fittings:={}
var wheel:Node3D
var needle:Node3D
var handle:Node3D
var light:Node3D
var cover:Node3D
var curtain:Node3D
var face:Node3D
var gears:Array[Node3D]=[]
var inner:Node3D
var size_y:=4.8
var mode:=""
var opened:=0.
var rotation_z:=0.

func _point(key:String,pos:Vector3,radius:float,direction:=Vector3.BACK)->void:
	fittings[key]=[pos,radius,direction]

func assemble(row:Dictionary)->void:
	mode=row.kind
	match mode:
		"scrap_radio": _receiver(row)
		"pocket_watch": _chronograph(row)
		"plate_camera": _camera(row)
		"lamp_oil": _oil()
		"crate": _case(row)

func _receiver(row:Dictionary)->void:
	radio=preload("res://world/bench_models.gd").new()
	add_child(radio)
	var device:=Radio.machine(row,"sample",row.ask)
	radio.build("radio",device.parts,"R-88")
	wheel=radio.pieces.knob
	# 旧磅房加装的外接插口，配弹簧护线圈。背板螺丝与手作台共用。
	var socket:=Vector3(-.55,-.565,-.80)
	_disc(self,socket,.219,.113,GOLD)
	_disc(self,socket-Z*.05,.177,.13,IRON)
	handle=_pivot(self,socket-Z*.139)
	_disc(handle,Vector3.ZERO,.134,.126,"d5bc89")
	_disc(handle,-Z*.068,.11,.028,"534638")
	for n in 4: _rod(handle,Vector3(-.065+n*.044,-.052,-.081),Vector3(-.071+n*.044,-.091,-.153),.017,GOLD)
	_bend(handle,[Vector3(0,-.07,-.1),Vector3(-.04,-.224,-.156),Vector3(-.18,-.339,-.119),Vector3(-.41,-.376,-.106),Vector3(-.508,-.27,-.06)],.052,.049,IRON)
	for n in 4: _disc(handle,Vector3(-.029,-.139-.037*n,-.144),.069,.019,GOLD).rotation.x=PI*.5
	_ink(self,Vector3(-.948,-.515,-.79),"DC",.099,PAPER,true)
	_ink(self,Vector3(.016,.426,-.79),"93.6  MHz",.118,PAPER,true)
	face=_pivot(self,Vector3(1.455,-.552,.895))
	_block(face,Vector3.ZERO,Vector3(.042,.231,.024),PAPER,.01)
	_point("power",face.position,.216)
	_point("dial",Vector3(.733,-.471,.97),.39)
	_point("contact",handle.position,.326,-Z)
	_point("back",Vector3(1.45,-.106,-.802),.23,-Z)

func _chronograph(row:Dictionary)->void:
	_disc(self,Vector3.ZERO,1.38,.31,GOLD)
	_disc(self,Z*.133,1.334,.13,IRON)
	_disc(self,Z*.213,1.262,.047,PAPER)
	_disc(self,Z*.222,1.311,.067,GOLD,METAL,.08)
	_disc(self,Z*.241,1.223,.03,LEATHER,METAL,.009)
	_ink(self,Vector3(0,.362,.255),"潮  汐",.133,LEATHER)
	_ink(self,Vector3(0,-.455,.255),"FOG   •   1903",.085,LEATHER)
	for i in 60:
		var angle:=i*TAU/60.
		var dir:=Vector3(sin(angle),cos(angle),0)
		_block(self,dir*1.149+Z*.256,Vector3(.019 if i%5 else .034,.119 if i%5==0 else .06,.009),LEATHER).rotation.z=-angle
		if i%5==0: _ink(self,dir*.949+Z*.258,str(12 if i==0 else i/5),.205,DARK)
	for v in [-.641,1.08]:
		var hand:=_pivot(self,Z*.291)
		hand.rotation.z=v
		var l:=.648 if v<0 else .812
		_block(hand,Y*l*.5,Vector3(.051,l,.025),BLUE,.017)
		_disc(hand,Y*(l-.142),.077,.034,BLUE,METAL,.026)
	needle=_pivot(self,Z*.338)
	_block(needle,Y*.343,Vector3(.016,1.205,.014),RED)
	_disc(needle,Vector3.ZERO,.083,.051,BRASS)
	_disc(self,Y*1.858,.283,.092,GOLD,METAL,.053)
	wheel=_pivot(self,Y*1.499)
	_rod(wheel,-Y*.188,Y*.125,.143,GOLD)
	for i in 18:
		var v:=TAU*i/18.
		var d:=Vector3(cos(v),0,sin(v))*.151
		_rod(wheel,d-Y*.068,d+Y*.09,.021,BRASS)
	_disc(self,-Z*.184,1.231,.10,IRON)
	_disc(self,-Z*.214,1.288,.092,GOLD,METAL,.076)
	for i in 5:
		var x:float=[-.50,.28,.06,.619,-.534][i]
		var y:float=[.05,.358,-.418,-.30,.72][i]
		var r:float=[.46,.331,.295,.208,.173][i]
		var hub:=_pivot(self,Vector3(x,y,-.288))
		gears.append(hub)
		var metal:=GOLD if row.extra else TIN
		_disc(hub,Vector3.ZERO,r,.035,metal,METAL,.05)
		_disc(hub,-Z*.042,.079,.063,RED)
		for j in 24:
			var a:=TAU*j/24.
			var ray:=Vector3(sin(a),cos(a),0)
			_block(hub,ray*r,Vector3(.037,.082,.035),metal).rotation.z=-a
			if j%4==0: _rod(hub,Vector3.ZERO,ray*(r-.017),.025,metal)
	_ink(self,Vector3(-.159,-.934,-.332),"M • 17" if row.extra else "04",.117,PAPER,true)
	_point("wind",wheel.position,.29,Vector3.ZERO)
	_point("beat",Z*.32,1.097)
	_point("gears",Vector3(0,0,-.32),1.16,-Z)

func _camera(row:Dictionary)->void:
	_block(self,Vector3.ZERO,Vector3(3.392,2.15,1.116),IRON,.16,MATTE)
	_block(self,Vector3(0,0,.025),Vector3(3.451,1.689,1.131),LEATHER,.164,CLOTH)
	for y in [-.984,.943]:
		_block(self,Y*y,Vector3(3.424,.258,1.144),TIN,.098,METAL)
		_block(self,Y*(y-.046),Vector3(3.447,.036,1.159),GOLD,.011,METAL)
	_ink(self,Vector3(.836,.949,.585),"东  岸   ·   12",.149,DARK)
	_block(self,Vector3(-.946,.959,.625),Vector3(.659,.283,.128),GOLD,.04)
	_block(self,Vector3(-.946,.96,.715),Vector3(.545,.211,.084),"142332",.039,ENAMEL)
	for n in 9:
		_disc(self,Z*(.578+n*.057),.734-n*.023,.081,IRON if n%2 else TIN,METAL)
	wheel=_pivot(self,Z*1.078)
	_disc(wheel,Vector3.ZERO,.558,.132,GOLD)
	_disc(wheel,Z*.11,.474,.119,IRON)
	_disc(wheel,Z*.181,.415,.038,"132e3a",ENAMEL)
	for n in 29:
		var a:=TAU*n/29.
		_block(wheel,Vector3(sin(a)*.51,cos(a)*.51,.082),Vector3(.023,.059,.049),TIN).rotation.z=-a
	_disc(wheel,Vector3(-.109,.146,.208),.095,.013,"5f7c81",ENAMEL)
	_glass()
	face=_pivot(self,Vector3(1.2,1.136,0))
	_rod(face,-Y*.037,Y*.13,.177,GOLD)
	_rod(face,Y*.123,Y*.168,.144,RED)
	cover=_pivot(self,Vector3(-1.56,.001,-.623))
	_block(cover,X*1.55,Vector3(3.106,1.802,.122),IRON,.1)
	_block(cover,X*1.55-Z*.051,Vector3(2.938,1.61,.081),LEATHER,.106,CLOTH)
	_block(cover,X*2.974-Z*.132,Vector3(.152,.504,.099),GOLD,.042,METAL)
	_block(self,-Z*.595,Vector3(1.751,1.255,.072),DARK,.062)
	for v in [-1.,1.]:
		_rod(self,Vector3(v*1.122,-.698,-.659),Vector3(v*1.122,.698,-.659),.112,TIN)
	if row.extra:
		_block(self,-Z*.685,Vector3(1.572,1.049,.04),"d2b689")
		_ink(self,-Z*.727,"卸盐十三班",.153,LEATHER,true)
	_point("lens",Z*1.25,.603)
	_point("snap",face.position,.308,Vector3.ZERO)
	_point("film",Vector3(1.39,0,-.743),.406,-Z)

func _glass()->void:
	for n in 6:
		_disc(self,Z*(1.279+n*.001),.294-n*.04,.008,"112634",ENAMEL,.011)
	curtain=_pivot(self,Z*1.324)
	_disc(curtain,Vector3.ZERO,.246,.009,"7d847b",MATTE)

func _oil()->void:
	_lantern()
	parts["灯芯"].hide()
	needle=_pivot(self,Vector3(0,-.784,0))
	_rod(needle,Vector3.ZERO,Y*.34,.119,"c4a66b",CLOTH)
	_rod(self,Vector3(0,-.927,0),Vector3(0,-.503,0),.178,GOLD)
	for i in 4: _rim(self,.184,-.79+i*.06,.018,BRASS)
	wheel=_pivot(self,Vector3(0,-1.215,.807))
	_disc(wheel,Vector3.ZERO,.156,.082,BRASS)
	_block(wheel,Z*.046,Vector3(.218,.03,.016),DARK)
	_disc(self,Vector3(.025,-1.17,-.724),.179,.096,GOLD)
	_ink(self,Vector3(.025,-1.175,-.803),"油",.13,LEATHER,true)
	_point("wick",wheel.position,.274)
	_point("glass",Vector3(0,-.217,.509),.479)
	_point("seal",Vector3(0,-1.175,-.783),.302,-Z)

func _case(row:Dictionary)->void:
	size_y=5.98
	position.y=-.56
	var width:=3.794
	for n in 4:
		var y:=-.926+n*.407
		_block(self,Vector3(0,y,0),Vector3(width,.403,1.862),LEATHER,.044,WOOD)
	for side in [-1.,1.]:
		_block(self,Vector3(1.399*side,-.316,0),Vector3(.231,1.641,1.963),IRON,.015,METAL)
		for h in [-.933,.333]:
			_disc(self,Vector3(1.399*side,h,.995),.052,.031,TIN)
		_rod(self,Vector3(1.929*side,-.17,-.52),Vector3(1.929*side,-.17,.52),.088,GOLD)
	cover=_pivot(self,Vector3(0,.509,-.962))
	_block(cover,Vector3(0,.22,.964),Vector3(3.877,.434,1.937),BRASS,.046,WOOD)
	for side in [-1.,1.]:
		_block(cover,Vector3(1.399*side,.22,.964),Vector3(.232,.469,2.037),IRON,.024,METAL)
	_block(cover,Vector3(0,-.103,1.97),Vector3(.385,.659,.085),GOLD,.035,METAL)
	_disc(cover,Vector3(0,-.202,2.03),.184,.148,IRON)
	_block(cover,Vector3(0,-.203,2.11),Vector3(.058,.182,.025),DARK)
	_ink(self,Vector3(.815,-.455,.951),"南 堤",.187,"d4bc89")
	_disc(self,Vector3(-.749,.001,.955),.208,.117,RED)
	_ink(self,Vector3(-.745,.006,1.023),"关",.174,"d8b485")
	_block(self,Y*.544,Vector3(3.352,.111,1.61),DARK,.042)
	inner=get_script().new()
	add_child(inner)
	var piece:Dictionary=row.duplicate()
	piece.kind=preload("res://shop/till_antique.gd").content(row)
	inner.assemble(piece)
	inner.scale=Vector3.ONE*(.36 if row.extra else .445)
	inner.rotation.y=-.24
	inner.hide()
	_point("stamp",Vector3(-.749,.001,.963),.289)
	_point("weigh",Vector3(1.414,-.48,.963),.507)
	_point("lock",Vector3(0,.276,1.106),.326)

func motion(dt:float,active:bool,ratio:float,pressed:bool,hinge:bool)->void:
	opened=move_toward(opened,1. if hinge else 0.,dt*5.4)
	match mode:
		"scrap_radio":
			radio.animate(dt,false,0,active)
			radio.set_tuning(ratio)
			wheel.rotation.z=1.812-4.37*ratio
			handle.rotation.z=.217 if pressed else -.052
			face.rotation.z=-.814 if active else .104
		"pocket_watch":
			if active:
				rotation_z-=TAU*dt/60.
				for i in gears.size(): gears[i].rotation.z=rotation_z*(6. if i%2 else -8.)
			needle.rotation.z=floorf(rotation_z*18.)/18.
			wheel.rotation.y=ratio*TAU
		"plate_camera":
			wheel.rotation.z=-ratio*2.84
			cover.rotation.y=opened*1.456
			curtain.visible=not pressed
			face.position.y=1.126 if pressed else 1.18
		"lamp_oil":
			wheel.rotation.z=-ratio*4.17
			needle.position.y=-.768+ratio*.213
		"crate":
			cover.rotation.x=-opened*1.47
			inner.visible=opened>.57
			inner.position.y=.55+.76*smoothstep(.54,1.,opened)
