extends "res://world/item_models.gd"
## 赤铜引航灯。部件只供检视，光轴与钟轮都按检视时间取样。

const Copper=preload("res://world/pilot_copper.gdshader")
const Optic=preload("res://world/pilot_optic.gdshader")
const Wick=preload("res://world/pilot_wick.gdshader")
const CAST:="a54d2d"
const LIP:="db874f"
const GOLD:="d7a460"
const BURNT:="532a22"
const INK:="183534"
const HOME:=.48

var _rotor:Node3D
var _glass:ShaderMaterial

func _finish(tint:String,coat:int) -> ShaderMaterial:
	var m:=super(tint,coat)
	if coat==METAL and m.shader!=Copper:
		m.shader=Copper
		m.set_shader_parameter("patina",_patina)
		m.set_shader_parameter("pigment",Color(tint))
	return m

func build(_item:Dictionary) -> void:
	for child in get_children(): child.free()
	parts.clear()
	notes.clear()
	_finishes.clear()
	_foot()
	_burner()
	_lens()
	_guard()
	_cap_and_bail()
	animate(0.,true)

func animate(time:float,reduced:bool) -> void:
	if not _rotor: return
	var angle:=HOME if reduced else HOME+fposmod(time,6.)*TAU/6.
	_rotor.rotation.y=angle
	_glass.set_shader_parameter("bearing",Vector2(sin(angle),cos(angle)))

func _foot() -> void:
	var foot:=_part("灯座","铜座底下有三只矮脚，旧盐垢嵌在卷边里。")
	_turn(foot,[0,-1.445,.71,-1.445,.84,-1.48,.918,-1.475,.969,-1.441,.98,-1.4,
		.968,-1.373,.934,-1.349,.884,-1.333,.869,-1.296,.867,-1.219,.867,-1.015,
		.88,-.991,.927,-.949,.953,-.911,.95,-.883,.904,-.862,.883,-.831,.83,-.815,
		.758,-.788,.737,-.764,.71,-.758,0,-.758],_finish(CAST,METAL))
	_rim(foot,.965,-1.402,.024,LIP)
	_rim(foot,.914,-1.339,.013,BURNT)
	_rim(foot,.872,-1.274,.016,GOLD)
	_rim(foot,.872,-1.025,.014,BURNT)
	_rim(foot,.94,-.925,.021,LIP)
	_turn(foot,[.869,-1.245,.87,-1.237,.87,-1.078,.869,-1.069],_finish(INK,ENAMEL))
	for j in 3:
		var a:=j*TAU/3.
		var at:=Vector3(sin(a)*.755,-1.489,cos(a)*.755)
		var pad:=_pivot(foot,at)
		pad.rotation.y=a
		_block(pad,Vector3.ZERO,Vector3(.26,.09,.163),BURNT,.039,METAL)
		_block(pad,-Y*.039,Vector3(.239,.044,.142),"231e1d",.019)
	for j in 12:
		if j==0: continue
		var a:=j*TAU/12.
		_disc(foot,Vector3(.869*sin(a),-1.156,.869*cos(a)),.029,.024,GOLD).rotation.y=a
	# 弧形黄铜衬板上铆着深色珐琅章。锚冠、锚爪和锚链环都是实物。
	var badge:=_part("锚徽","蓝绿珐琅上嵌了一只黄铜锚，左右各钉着一枚铆钉。")
	badge.position=Vector3(0,-1.151,.882)
	_disc(badge,Vector3.ZERO,.211,.10,BURNT)
	_disc(badge,Z*.051,.196,.039,GOLD)
	_disc(badge,Z*.07,.169,.017,INK,ENAMEL)
	_disc(badge,Vector3(0,.093,.086),.03,.02,GOLD,METAL,.012)
	_rod(badge,Vector3(0,-.103,.087),Vector3(0,.072,.087),.012,GOLD)
	_rod(badge,Vector3(-.072,.039,.087),Vector3(.072,.039,.087),.012,GOLD)
	var anchor:=[]
	for i in 17:
		var a:=PI*i/16.
		anchor.append(Vector3(.109*cos(a),-.034-.067*sin(a),.087))
	_bend(badge,anchor,.011,.013,GOLD)
	for side in [-1.,1.]:
		_rod(badge,Vector3(side*.084,-.051,.087),Vector3(side*.11,-.027,.087),.012,GOLD)
		_rod(badge,Vector3(side*.119,-.062,.087),Vector3(side*.11,-.027,.087),.011,GOLD)
		_disc(badge,Vector3(side*.181,0,.073),.011,.011,BURNT)

func _burner() -> void:
	var fixed:=_part("灯芯","两片铜叶夹着灯芯转，扫过玻璃的亮纹也跟着走。")
	_turn(fixed,[0,-.755,.55,-.755,.581,-.721,.566,-.701,.443,-.682,.393,-.62,
		.344,-.582,.295,-.572,.254,-.546,.247,-.502,0,-.502],_finish(BURNT,METAL))
	_rim(fixed,.564,-.707,.022,GOLD)
	_rim(fixed,.383,-.612,.017,LIP)
	_turn(fixed,[.27,-.559,.337,-.549,.339,-.483,.31,-.477],_finish(GOLD,METAL),42,.008)
	_rotor=_pivot(fixed,Vector3.ZERO)
	for side in [-1.,1.]:
		var root:=_pivot(_rotor,Vector3.ZERO)
		if side>0: root.rotation.x=PI
		_turn(root,[0,-.73,.119,-.73,.122,-.502,.298,-.487,.313,-.467,
			.315,-.441,.284,-.423,.196,-.421,.166,-.38,0,-.38],_finish(LIP,METAL))
		_rim(root,.296,-.441,.015,GOLD)
		_rim(root,.171,-.383,.018,BURNT)
		var cheek:=_pivot(_rotor,Vector3.ZERO)
		cheek.rotation.y=side*PI*.5
		_rod(cheek,Vector3(0,-.45,.304),Vector3(0,.452,.304),.017,GOLD)
		var points:=[]
		for j in 25:
			var u:=j/24.
			points.append(Vector3(.309+.14*sin(PI*u),lerpf(-.449,.449,u),0))
		var blade:=_bend(cheek,points,.021,.089,LIP)
		blade.rotation.y=-PI*.5
		for h in [-.363,.363]:
			_disc(cheek,Vector3(0,h,.36),.026,.042,GOLD)
	var embers:=ShaderMaterial.new()
	embers.shader=Wick
	_turn(_rotor,[0,-.384,.109,-.384,.132,-.354,.151,-.283,.181,-.155,.185,-.061,
		.18,.113,.16,.258,.132,.339,.106,.383,0,.383],embers,14,.006).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 光源与棱镜共轴。窄光束掠过护笼，散光只够映亮灯芯两端的铜圈。
	var ember:=OmniLight3D.new()
	ember.light_color=Color("ff9d41")
	ember.light_energy=1.22
	ember.omni_range=1.38
	ember.omni_attenuation=1.42
	fixed.add_child(ember)
	var beam:=SpotLight3D.new()
	beam.rotation.y=PI
	beam.light_color=Color("ffbd60")
	beam.light_energy=4.6
	beam.spot_angle=37.
	beam.spot_angle_attenuation=1.55
	beam.spot_range=1.85
	_rotor.add_child(beam)

func _lens() -> void:
	var lens:=_part("菲涅耳透镜","玻璃一圈圈起棱，正中间那一道最厚。")
	_glass=ShaderMaterial.new()
	_glass.shader=Optic
	_glass.set_shader_parameter("patina",_patina)
	var profile:=[.694,-.756,.73,-.736,.738,-.697]
	# 上下各四道环棱，中间的弧面保留一条能看清灯芯的窗口。
	for i in 4:
		var y:=-.695+i*.12
		profile.append_array([.741,y,.749,y+.026,.785,y+.083,.787,y+.096,.775,y+.107,.741,y+.115])
	profile.append_array([.751,-.213,.787,-.169,.802,-.123,.813,-.061,.817,0.])
	for i in range(profile.size()-4,-1,-2):
		profile.append_array([profile[i],-profile[i+1]])
	profile.append_array([.653,.754,.648,.698,.648,-.698,.653,-.754,.694,-.756])
	var glass:=_turn(lens,profile,_glass)
	glass.set_meta("inspect_glass",true)
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _guard() -> void:
	var frame:=_part("赤铜护笼","六根铜肋扣在上下两道圈箍里，外侧磨得发亮。")
	for sign_y in [-1.,1.]:
		var mount:=_pivot(frame,Vector3.ZERO)
		if sign_y>0: mount.rotation.x=PI
		_turn(mount,[.698,-.82,.823,-.833,.914,-.791,.926,-.751,.916,-.704,
			.896,-.673,.774,-.67,.726,-.705,.698,-.82],_finish(CAST,METAL))
		_rim(mount,.906,-.697,.019,GOLD)
		_rim(mount,.925,-.756,.014,BURNT)
		_rim(mount,.892,-.471,.015,LIP)
	var rib:=[]
	for i in 33:
		var t:=i/32.
		rib.append(Vector3(.86+.068*sin(t*PI),lerpf(-.75,.75,t),0))
	for j in 6:
		var rail:=_pivot(frame,Vector3.ZERO)
		rail.rotation.y=PI/2.+PI*(j+.5)/3.
		_bend(rail,rib,.041,.029,LIP)
		for side in [-1.,1.]:
			_block(rail,Vector3(.879,.678*side,0),Vector3(.105,.153,.102),CAST,.042,METAL)
			_disc(rail,Vector3(.936,.694*side,0),.036,.033,GOLD).rotation.y=PI*.5
			_block(rail,Vector3(.953,.694*side,0),Vector3(.009,.044,.007),BURNT,.003,MATTE)

func _cap_and_bail() -> void:
	var cap:=_part("通风帽","帽檐向外翻，雨水顺着外沿滴下，里面还留着一圈气孔。")
	_turn(cap,[0,.711,.823,.711,.918,.753,.969,.793,.995,.832,.99,.868,
		.954,.89,.823,.922,.735,.968,.551,1.042,.49,1.107,.462,1.123,
		.408,1.135,.39,1.164,.344,1.175,0,1.175],_finish(CAST,METAL))
	_rim(cap,.985,.852,.024,LIP)
	_rim(cap,.815,.925,.013,GOLD)
	_rim(cap,.49,1.103,.021,LIP)
	_plate(cap,1.257,.297,.235,"241d1a",MATTE)
	for j in 18:
		var a:=TAU*j/18.
		_block(cap,Vector3(.359*sin(a),1.244,.359*cos(a)),Vector3(.065,.193,.064),CAST,.027,METAL).rotation.y=a
	_turn(cap,[0,1.314,.411,1.314,.45,1.337,.46,1.361,.434,1.39,.312,1.416,
		.191,1.436,.154,1.472,.113,1.487,0,1.49],_finish(CAST,METAL))
	_rim(cap,.45,1.356,.018,GOLD)
	_plate(cap,1.508,.118,.059,BURNT)
	_plate(cap,1.544,.08,.027,GOLD)
	var handle:=_part("提梁","木柄套在弯铜梁上，两头各箍了一道黄铜。")
	for side in [-1.,1.]:
		var pin:=_pivot(handle,Vector3(side*.938,.786,0))
		pin.rotation.y=side*PI*.5
		_disc(pin,Z*.048,.133,.134,BURNT)
		_disc(pin,Z*.104,.106,.086,GOLD)
		_disc(pin,Z*.151,.066,.032,CAST)
		_block(pin,Z*.17,Vector3(.081,.013,.008),DARK,.005,MATTE).rotation.z=.54
	var arch:=[Vector3(-1.036,.78,0),Vector3(-1.036,1.142,0)]
	for j in 21:
		var a:=PI*j/40.
		arch.append(Vector3(-.468-.568*cos(a),1.317+.711*sin(a),0))
	for j in range(arch.size()-1,-1,-1):
		arch.append(arch[j]*Vector3(-1,1,1))
	_bend(handle,arch,.042,.047,CAST)
	var grip:=_pivot(handle,Y*2.028)
	grip.rotation.z=PI*.5
	_turn(grip,[0,-.431,.094,-.431,.104,-.408,.09,-.328,.086,-.259,
		.102,-.107,.104,0,.102,.107,.086,.259,.09,.328,.104,.408,.094,.431,0,.431],_finish("562e21",WOOD))
	for side in [-1.,1.]:
		_plate(grip,.417*side,.109,.052,GOLD)
		_rim(grip,.094,.366*side,.009,BURNT)
