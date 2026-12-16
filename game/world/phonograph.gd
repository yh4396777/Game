extends "res://world/bench_models.gd"

const TRACKS=preload("res://raid/record_beats.gd")
const CASE:=Vector3(-3.34,-.96,.33)
const DISC:=Vector3(-.487,.641,0)
const TINT:={"night":"aa472c","boat":"28736e","seat":"916635"}
var lid:Node3D
var sleeve:Node3D
var disk:Node3D
var dirt:Node3D
var grid:Node3D
var weight:Node3D
var item:Node3D
var title:Label3D
var labels:=[]
var opened:=false
var lifted:=false
var flipped:=false
var stacked:=false
var locked:=false
var aligned:=0
var playing:=false
var orbit:=.05
var pitch:=.61
var camera:Camera3D
var targets:={}
var dial_turn:=0.
var grip:=0.

func mount() -> void:
	build("record",{})
	_spin.get_child(0).hide()
	_block(self,Vector3(-1,-1.25,0),Vector3(10,.31,5.4),"48312a",.066,WOOD)
	lid=_pivot(self,Vector3(0,.54,-1.34))
	_block(lid,Vector3(0,.58,1.35),Vector3(4,.084,2.72),"754534",.034,WOOD)
	_block(lid,Vector3(0,.27,2.658),Vector3(4,.60,.10),WOOD_DARK,.043,WOOD)
	for side in [-1,1]:
		_block(lid,Vector3(side*1.94,.27,1.31),Vector3(.12,.6,2.64),WOOD_DARK,.036,WOOD)
		_block(lid,Vector3(side*1.22,0,0),Vector3(.27,.13,.10),BRASS,.038,METAL)
	_block(lid,Vector3(0,.512,1.33),Vector3(3.73,.04,2.36),"374749",.025,CLOTH)
	_ink(lid,Vector3(0,.48,1.31),"海   燕     ·    HY 2",.248,CREAM).rotation.x=PI/2.
	sleeve=_pivot(self,CASE-Y*.065)
	sleeve.rotation.x=-PI/2.
	_block(sleeve,Vector3.ZERO,Vector3(2.39,2.39,.058),"bfa377",.018,CLOTH)
	_block(sleeve,Vector3(0,.87,.036),Vector3(2.32,.54,.012),"864535")
	title=_ink(sleeve,Vector3(0,.88,.055),"",.26,CREAM)
	_disc(sleeve,Z*.055,.54,.022,"8a7050")
	_disc(sleeve,Z*.071,.47,.009,"ac987c")
	_ink(sleeve,Vector3(0,-.93,.053),"雾港    ·    33 ⅓",.105,INK)
	disk=_pivot(self,CASE)
	_disc(disk,Vector3.ZERO,1.11,.029,"101217",VINYL,1.065)
	for sign in [-1,1]:
		for r:float in [1.067,.89,.855,.67,.45]:
			_disc(disk,Z*.017*sign,r,.005,"474147",METAL,.007)
		var face:=_disc(disk,Z*.021*sign,.402,.01,SEA,MATTE,.358)
		var text:=_ink(disk,Z*.032*sign+Y*.17,"",.11,CREAM,sign<0)
		labels.append([face,text])
		_ink(disk,Z*.032*sign-Y*.21,"A" if sign>0 else "B",.15,CREAM,sign<0)
		_block(disk,Z*.026*sign+X*.57,Vector3(.35,.048,.014),BRASS)
	dirt=_pivot(disk,Z*.039)
	for i in 17:
		_disc(dirt,Vector3(.27*sin(2.5*i),.23*cos(.5*i),.0009*i),.07+.015*(i%3),.003,"827462",CLOTH)
	grid=_pivot(self,Vector3(2.014,-.99,.28))
	grid.rotation.x=-PI/2.
	var sheet:=_disc(grid,Vector3.ZERO,.976,.022,"85bcc1",MATTE,.93)
	var acetate:=StandardMaterial3D.new()
	acetate.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	acetate.albedo_color=Color(.30,.7,.72,.25)
	acetate.roughness=.25
	sheet.material_override=acetate
	_disc(grid,Z*.012,.946,.009,"afbaad",METAL,.009)
	for i in 16:
		var tick:=_pivot(grid,Z*.016)
		tick.rotation.z=i*TAU/16
		_block(tick,X*.89,Vector3(.096,.009,.006),STEEL)
	_block(grid,X*.84+Z*.02,Vector3(.212,.048,.012),"69cfbf")
	weight=_pivot(self,Vector3(-2.44,-1.,1.86))
	weight.rotation.x=-PI/2.
	_disc(weight,Vector3.ZERO,.21,.145,BRONZE,METAL)
	_disc(weight,Z*.092,.172,.074,BRASS,METAL)
	_disc(weight,Z*.133,.137,.02,BAKELITE)
	item=_pivot(self,Vector3(-3.46,-.814,1.965))
	targets={"lid":lid.get_child(1),"disc":disk,"cover":sleeve,"grid":grid,"weight":weight,"gear":item}
	camera=Camera3D.new()
	add_child(camera)
	camera.fov=32
	camera.current=true
	angle(0.,0.)
	equipment(false,false)
	reset("boat")

func equipment(star:bool,trim:bool) -> void:
	for old in item.get_children(): old.free()
	var shade:=SEA if trim else IRON
	if star:
		_block(item,Vector3.ZERO,Vector3(1.55,.52,.58),shade,.099,ENAMEL)
		_block(item,Z*.302,Vector3(1.37,.39,.042),WOOD_DARK,.046,WOOD)
		_disc(item,Z*.36,.255,.16,BRASS)
		_disc(item,Z*.445,.205,.045,INK)
		_disc(item,Z*.47,.157,.02,SEA)
		_block(item,Vector3(-.47,.295,.08),Vector3(.28,.105,.27),STEEL)
	else:
		item.rotation.y=-.42
		_rod(item,-X*.7,X*.52,.205,shade,ENAMEL)
		for i in 9:
			_rod(item,X*(-.66+i*.076),X*(-.64+i*.076),.213,BAKELITE)
		_rod(item,X*.385,X*.704,.285,BRONZE)
		_rod(item,X*.69,X*.725,.24,CREAM,ENAMEL)
		_block(item,X*.197+Y*.19,Vector3(.18,.085,.17),RED,.035)

func reset(key:String) -> void:
	title.text=TRACKS.TITLE[key]
	for i in 2:
		labels[i][0].material_override=_finish(TINT[key],MATTE)
		labels[i][1].text=title.text
	lifted=false
	playing=false
	stacked=false
	locked=false
	flipped=false
	aligned=2
	dirt.visible=true

func angle(dx:float,dy:float) -> void:
	orbit=wrapf(orbit+dx,-PI,PI)
	pitch=clampf(pitch+dy,.24,1.42)
	var focus:=Vector3(-1.06,.42,.16)
	camera.position=focus+Vector3(sin(orbit)*cos(pitch),sin(pitch),cos(orbit)*cos(pitch))*11.35
	camera.look_at(focus)

func pick(at:Vector2) -> String:
	var best:=""
	var dist:=INF
	for key:String in targets:
		if not opened and key in ["weight","disc","grid"]: continue
		var p:=camera.unproject_position(targets[key].global_position)
		var radius:float={"lid":89.,"disc":99.,"cover":92.,"grid":85.,"weight":32.,"gear":60.}[key]
		var score:=p.distance_to(at)/radius
		if score<=1. and score<dist:
			best=key
			dist=score
	return best

func _process(dt:float) -> void:
	if not camera: return
	animate(dt,playing,0,playing)
	lid.rotation.x=move_toward(lid.rotation.x,-1.76 if opened else 0.,dt*4.)
	sleeve.position=CASE-Y*.065+X*(.18 if lifted else 0.)
	grip=move_toward(grip,1. if lifted else 0.,dt*1.55)
	var progress:=smoothstep(0.,1.,grip)
	disk.position=CASE.lerp(DISC,progress)+Y*(sin(PI*grip)*1.58+.035)
	disk.rotation.x=-PI*.5
	var turn:=PI if flipped else 0.
	dial_turn=move_toward(dial_turn,turn,dt*5.1)
	disk.position.y+=sin(dial_turn)*1.19
	disk.quaternion=Quaternion(Y,_angle)*Quaternion(X,-PI*.5)*Quaternion(Y,dial_turn)
	var t:=1.-exp(-dt*10.)
	grid.position=grid.position.lerp(DISC+Y*.118 if stacked else Vector3(1.17,-1.025,2.02),t)
	grid.quaternion=Quaternion(Y,_angle+aligned*PI/4.-(PI if flipped else 0.))*Quaternion(X,-PI*.5)
	weight.position=weight.position.lerp(DISC+Y*.213 if locked else Vector3(-2.37,-1.,1.96),t)
