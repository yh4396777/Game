extends MeshInstance3D
## A desk-sized coastal steamer in cutting-sheet pixels. The cabinet lamps
## illuminate the actual hull; the route log remains the sole save data.
const WALNUT:=Color("573729")
const LACQUER:=Color("325152")
const KEEL:=Color("873e30")
const GLASS:=Color("163139")
const IVORY:=Color("dbcba6")
const BRASS:=Color("c89755")
const BUNTING:=[Color("c24b39"),Color("d4963d"),Color("498790"),Color("e4c290"),Color("c97b44"),Color("9a5b51")]
const DEPTH:=10.72
var _stamp:=Vector3i(-1,-1,-1)
var _service:=""
var _st:SurfaceTool

func setup(counter,soft:Texture2D) -> void:
	name="CoastalSteamer"
	var u:float=counter._unit(DEPTH)
	position=counter._point(939.,490.,DEPTH)
	scale=Vector3.ONE*u
	rotation.y=.18
	layers=preload("res://world/bench_display.gd").DISPLAY_LAYER
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.71
	material.albedo_texture=_varnish()
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material_override=material
	var shade:=Sprite3D.new()
	shade.name="Contact"
	shade.texture=soft
	shade.pixel_size=1.
	shade.position=Vector3(1.5,-.4,-9.)
	shade.rotation.y=-rotation.y
	shade.scale=Vector3(90./soft.get_width(),15./soft.get_height(),1.)
	shade.modulate=Color("070608e2")
	shade.render_priority=9
	add_child(shade)
	hide()

func sync(coast) -> void:
	visible=coast.trips>0
	if not visible: return
	var stage:=Vector3i(mini(coast.trips,3),coast.pennants.size(),coast.seals.size())
	if stage==_stamp and coast.mode==_service: return
	_stamp=stage
	_service=coast.mode
	_st=SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hull(stage.z)
	_bridge(stage.x,stage.y)
	_rig(stage.y)
	_st.index()
	mesh=_st.commit()
	_st=null

static var _grain:Texture2D

# Pigment wears along the grain. One small swatch shared by all views.
static func _varnish() -> Texture2D:
	if _grain: return _grain
	var grain:=Image.create(96,96,false,Image.FORMAT_L8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=3732
	for y in 96:
		var shade:=rng.randf_range(.78,.93)
		for x in 96:
			var tone:=shade+rng.randf_range(-.14,.07)
			grain.set_pixel(x,y,Color(tone,tone,tone))
	grain.generate_mipmaps()
	_grain=ImageTexture.create_from_image(grain)
	return _grain

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,paint:Color) -> void:
	var normal:=(b-a).cross(c-a).normalized()
	_st.set_normal(normal)
	_st.set_color(paint)
	for p in [a,c,b,c,a,d]:
		_st.set_uv(Vector2(p.x+p.z*.58,p.y+p.z*.69)/54.)
		_st.add_vertex(p)

func _block(x:float,y:float,z:float,w:float,h:float,d:float,paint:Color) -> void:
	var low:=Vector3(x-w*.5,y,z-d*.5)
	var high:=Vector3(x+w*.5,y,z+d*.5)
	var right:=Vector3.RIGHT*w
	var back:=Vector3.BACK*d
	var up:=Vector3.UP*h
	var corners:=[low,low+back,high,low+right]
	for i in 4:
		var a:Vector3=corners[i]
		var b:Vector3=corners[(i+1)%4]
		_face(a,b,b+up,a+up,paint)
	_face(low+up,low+back+up,high+up,low+right+up,paint.lightened(.07))
	_face(low,low+right,high,low+back,paint.darkened(.22))

func _hull(seals:int) -> void:
	_block(0,0,0,55,3,13,WALNUT)
	_block(0,3,0,51,1.2,11,BRASS.darkened(.18))
	for x in [-16,16]: _block(x,4,0,3,4,6,BRASS)
	for i in seals: _block((i-1)*7,.6,6.7,4,1.9,.6,IVORY)
	# Each deck is lofted around the same asymmetric ribs, with a raked bow.
	var ribs:=[[-1.,.48],[-.80,.94],[-.55,1.],[.37,1.],[.69,.78],[.92,.35],[1.,.02]]
	var decks:=[[7.,26.,4.,KEEL],[11.,32.,6.,LACQUER],[16.,36.,7.5,IVORY],[17.5,37.,7.7,WALNUT],[19.,37.5,8.,WALNUT]]
	var prior:=[]
	for row in decks:
		var deck:=[]
		for rib in ribs:
			var rake:=pow(absf(rib[0]),4.)*(float(row[0])-7.)*.27
			deck.append(Vector3(rib[0]*row[1],row[0]+rake,rib[1]*row[2]))
		for i in range(1,ribs.size()):
			var a:Vector3=deck[i-1]
			var b:Vector3=deck[i]
			var flip:=Vector3(1,1,-1)
			if prior:
				_face(prior[i-1],prior[i],b,a,prior[-1])
				_face(prior[i]*flip,prior[i-1]*flip,a*flip,b*flip,prior[-1])
			if row==decks.back(): _face(a,b,b*flip,a*flip,WALNUT)
		deck.append(row[3])
		prior=deck

func _bridge(trips:int,flags:int) -> void:
	_block(-1,19,0,30,7.5,12,IVORY)
	for i in 6: _block(-13.+4.65*i,21.,6.,3.,3.6,.65,GLASS)
	_block(-1,26,0,33,1.6,14,LACQUER)
	if trips>1 or flags>0:
		_block(7,27,0,13,6.4,10,IVORY)
		_block(7,29,5.,11,3.4,.45,GLASS)
		_block(7,29,5.2,1,3.5,.55,IVORY)
		_block(7,33,0,16,1.6,12,LACQUER)
	if trips>2 or flags>0:
		_block(-7,27,0,6,11,5,KEEL)
		_block(-7,34,0,6.3,1.4,5.5,IVORY)
		_block(-7,37,0,7,2,6,GLASS)
	if _service=="mail":
		_block(-23,19,0,11,6,8,KEEL)
		_block(-23,24,0,12,1.6,9,BRASS)
		_block(-23,21,4,6,1.6,.7,IVORY)
	elif _service=="fair":
		for x in [-29,-19]: _block(x,19,2,1,7,1,BRASS)
		for i in 5: _block(-30.+i*3,25,0,3,2,10,IVORY if i%2 else KEEL)
	if flags>=3:
		for i in 4: _block(17.+i*4.,19.,5.,.84,4.,.84,IVORY)
		_block(23.,22.5,5.,14.,.92,1.,BRASS)
	if flags==6:
		_block(0,.4,6.8,45,.6,.6,BRASS)
		_block(7,34.6,0,4,2.5,4,BRASS)
		_block(-7,39,0,5,1.,4,BRASS)

func _rig(count:int) -> void:
	if count==0: return
	_block(-29,20,0,1.2,23,1.3,WALNUT)
	_block(20.,19,0,1.4,34,1.4,WALNUT)
	_block(20.,52,0,2.6,2.1,2.8,BRASS)
	var a:=Vector3(-29.,42.,1.)
	for i in 8:
		var f:float=(i+1)/8.
		var b:=Vector3(-29.+49.*f,42.+10.*f-3.2*sin(PI*f),1.)
		_face(a,b,b+Vector3.UP*.75,a+Vector3.UP*.75,IVORY)
		if i<count:
			var c:=b.lerp(a,.30)
			_face(a,b,c+Vector3(0,-6,1),c+Vector3(-1,-5.5,1),BUNTING[i])
		a=b
	if count==6:
		_face(Vector3(20,52,0),Vector3(31,52,1),Vector3(28,48,1),Vector3(20,47,0),KEEL if _service=="mail" else BRASS)
