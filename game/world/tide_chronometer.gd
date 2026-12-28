extends "res://world/item_models.gd"
## 独立的检视机构。摆杆、秒针和两只啮合齿轮共用一只局部时钟。
const GILT:="edb764"
const OXIDE:="64422a"
const CASE:="7a3120"
const LACQUER:="102f39"
const FACE_INK:="1c3440"
const DIAL:=Vector3(0,.31,.352)
var _swing:Node3D
var _hand:Node3D
var _wheels:Array[Node3D]=[]

func build(_item:Dictionary) -> void:
	for child in get_children(): child.free()
	parts.clear()
	notes.clear()
	_wheels.clear()
	var wood:=_part("红木钟壳","两侧鎏金包角已经磨薄，背板还留着老船厂的烙印。")
	_block(wood,Vector3.ZERO,Vector3(1.56,2.04,.62),CASE,.12,WOOD)
	_block(wood,Z*.31,Vector3(1.48,1.96,.06),"481f17",.095,WOOD)
	_block(wood,Z*.33,Vector3(1.445,1.936,.028),BRASS,.098,METAL,.021)
	for sign_x in [-1,1]:
		var base:Vector3=X*.665*sign_x
		_rod(wood,base+Vector3(0,-.92,.33),base+Vector3(0,.92,.33),.046,OXIDE)
		for j in [-1,1]:
			_block(wood,base+Vector3(0,j*.87,.33),Vector3(.112,.128,.125),BRASS,.02,METAL)
			_disc(wood,base+Vector3(0,j*.87,.401),.025,.018,GILT)
			_block(wood,Vector3(0,j*.986,0),Vector3(1.67,.088,.69),OXIDE,.028,METAL)
			_block(wood,Vector3(0,j*1.046,0),Vector3(1.73,.10,.75),CASE,.025,WOOD)
			_block(wood,Vector3(0,j*1.11,0),Vector3(1.78,.04,.79),BRASS,.012,METAL)
			_rod(wood,base+Vector3(0,-1.13,j*.236),base+Vector3(0,-1.204,j*.236),.072,BRASS)
		for i in 3:
			_rod(wood,base+Vector3(0,-.805,.37)+X*(i-1)*.022,base+Vector3(0,.805,.37)+X*(i-1)*.022,.008,GILT)
	_block(wood,-Z*.315,Vector3(1.32,1.79,.035),"58291e",.074,WOOD)
	_block(wood,-Z*.339,Vector3(.94,.42,.024),BRASS,.028,METAL)
	_ink(wood,Vector3(0,.05,-.356),"雾港造船厂",.118,DARK,true)
	_ink(wood,Vector3(0,-.095,-.356),"Nº   027   ·   IV",.066,DARK,true)
	var escapement:=_part("走时轮","一大一小两只铜轮咬着转，齿槽里还挂着黑油。")
	_block(escapement,Vector3(0,-.586,.353),Vector3(1.172,.636,.036),BRASS,.118,METAL)
	_block(escapement,Vector3(0,-.586,.375),Vector3(1.12,.572,.025),"122126",.10,ENAMEL)
	_gear(escapement,Vector3(-.301,-.579,.406),.197,24)
	_gear(escapement,Vector3(.021,-.579,.406),.125,16)
	for i in 4:
		_disc(escapement,Vector3(.32+i*.044,-.575,.403),.09-i*.013,.032,OXIDE if i%2 else BRASS)
	var bob:=_part("黄铜摆锤","钟摆的背面有道浅凹，摆过铜轮时刚好错开。")
	_swing=_pivot(bob,Vector3(0,-.194,.475))
	_rod(_swing,Vector3.ZERO,-Y*.505,.022,GILT)
	_disc(_swing,-Y*.508,.146,.059,BRASS)
	_disc(_swing,-Y*.508+Z*.032,.114,.015,GILT)
	_disc(_swing,-Y*.508+Z*.042,.085,.015,OXIDE,METAL,.008)
	_disc(_swing,-Y*.508+Z*.053,.025,.015,BRASS)
	_face()
	animate(0.,false)

func _gear(parent:Node3D,at:Vector3,r:float,teeth:int) -> void:
	var wheel:=_pivot(parent,at)
	_wheels.append(wheel)
	_disc(wheel,Vector3.ZERO,r-.009,.026,BRASS,METAL,.032)
	for i in teeth:
		var a:=i*TAU/teeth
		var tooth:=_block(wheel,Y.rotated(Z,a)*r,Vector3(.022,.043,.026),GILT,.004,METAL)
		tooth.rotation.z=a
	for i in 3:
		_block(wheel,Vector3.ZERO,Vector3(.026,2*r-.069,.024),BRASS,.003,METAL).rotation.z=PI*i/3.
	_disc(wheel,Vector3.ZERO,.042,.049,OXIDE)
	_disc(wheel,.028*Z,.015,.012,GILT)

func _face() -> void:
	var dial:=_part("潮位盘","十二点旁刻着红线。船上的人用它记下满潮时刻。")
	for row in [[.615,.053,OXIDE],[.592,.082,GILT],[.563,.096,LACQUER],[.536,.11,BRASS],[.517,.12,"ead6aa"]]:
		_disc(dial,DIAL,row[0],row[1],row[2])
	for r in [.446,.301,.296]:
		_disc(dial,DIAL+Z*.062,r,.005,OXIDE,METAL,.004)
	for i in 60:
		var angle:float=-TAU*i/60.
		var major:bool=i%5==0
		var at:=DIAL+Z*.064+Y.rotated(Z,angle)*(.478 if major else .49)
		var mark:=_block(dial,at,Vector3(.015 if major else .007,.059 if major else .025,.005),"b32c1b" if i==1 else FACE_INK,.002,ENAMEL)
		mark.rotation.z=angle
		if major:
			_ink(dial,DIAL+Y.rotated(Z,angle)*.376+Z*.068,str(i/5 if i else 12),.105,FACE_INK)
	_ink(dial,DIAL+Y*.145+Z*.068,"回   潮",.068,FACE_INK)
	_ink(dial,DIAL-Y*.157+Z*.068,"FOG   HARBOUR",.036,FACE_INK)
	var hands:=_part("蓝钢指针","短针和长针都淬成了深蓝色。细红针还在一格格地走。")
	for i in 2:
		var pivot:=_pivot(hands,DIAL+Z*(.082+.018*i))
		pivot.rotation.z=1.01 if i==0 else -.83
		var length:=.283 if i==0 else .414
		_block(pivot,Y*(length*.42),Vector3(.031 if i==0 else .021,length*1.14,.012),FACE_INK,.007,ENAMEL)
		_disc(pivot,Y*length*.71,.039,.016,FACE_INK,ENAMEL,.012)
	_hand=_pivot(hands,DIAL+Z*.118)
	_block(_hand,Y*.164,Vector3(.009,.601,.009),"b52c1b",.003,ENAMEL)
	_disc(_hand,-Y*.11,.032,.013,"a32a18",ENAMEL,.009)
	_disc(hands,DIAL+Z*.132,.047,.028,OXIDE)
	_disc(hands,DIAL+Z*.149,.026,.01,GILT)

func animate(time:float,reduced:bool) -> void:
	var t:=0. if reduced else time
	_swing.rotation.z=.38*cos(PI*t)
	_hand.rotation.z=-TAU*(33.+floorf(t)+smoothstep(.93,1.,fmod(t,1.)))/60.
	_wheels[0].rotation.z=t*TAU/15.
	_wheels[1].rotation.z=PI/16.-t*TAU/10.
