extends Node2D
## A fixed walking line projected into an independent perspective set.
## Every point is expressed in the neutral 1600x900 camera, then placed
## at its own physical depth. Click targets are projected back by Camera3D.
const ROOM = preload("res://art/grocer.png")
const PORT = preload("res://art/pier.png")
const DESK = preload("res://art/till.png")
const LENS = preload("res://world/counter_light.gdshader")
const Keeper = preload("res://world/keeper_3d.gd")
const Locomotion = preload("res://world/locomotion.gd")
const FRONT = preload("res://art/fixtures.png")
const T = preload("res://ui/theme.gd")
const Icons = preload("res://ui/icons.gd")
const MID := Vector2(800,450)
signal rolling
var _shutter:Sprite3D
var _lift:=-1.
const Chain=preload("res://world/door_chain.gd")
var chain:=Chain.new()
var _rolling:=false
const SHUTTER:=Rect2(236,535,94,178)
var _glazing: Sprite3D
# At the 14 m back wall the lintel-to-floor span is 3.49 m. The lens
# also sets the pixel scale of both actors, the desk and the glass.
const V_ANGLE := 28.0
const GLASS := 14.0
const ROOM_EDGES:=Rect2(168,170,1124,450)
const ROOM_DEPTH:=4.0
const FLOOR_OFFSET:=(ROOM_EDGES.end.y-MID.y)*GLASS
const KEEPER_HEIGHT:=291.
const AISLE_SCALE:=2.04
const WALK_CYCLE:=Locomotion.CYCLE*KEEPER_HEIGHT/(108.*AISLE_SCALE)
const PLATE_AREA:=Rect2(216,233,96,72)
const PLATE_DEPTH:=13.81
const CASE_FACE:=Rect2(662,264,548,310)
const CASE_Z:=GLASS-.30
const AISLE := 11.6
const TABLE := 10.9
const STREET := 10.4
const DOOR := 13.95
const FIRST_KEY := Vector2(1010,445)
const REGISTER_Z := 10.83
const DRAWER_Z := 10.84
const DRAWER_FACE := Rect2(785,527,342,86)
var view: SubViewport
var camera: Camera3D
var set3: Node3D
var caster: Keeper
var visitor: Keeper
var merchant_shadow: Sprite3D
var customer_shadow: Sprite3D
var _waiting: Array[Keeper] = []
var aperture: Node3D
var spray: Node2D
var signage: Node2D
var window_plate:Node2D
var plate_mesh:Sprite3D
var plate_state:=-1
var _turn_plate:=0.
var layer: Sprite2D
var item: Sprite3D
var light: Sprite3D
var guest_x := 300.0
var clock := 0.0
var wind := 0.28
var openness := 0.0
var exposure := 0.0
var chosen := ""
var held_kind := ""
var _person := ""
var _visit := -1
var _visit_day := -1
var _picture_id:=""
var _leaving := false
var _exterior: Sprite3D
var _overlay: Node2D
var _shade: GradientTexture2D
var _phone:Sprite3D
var _notice_board:Sprite3D
var _doorstep=preload("res://world/old_barrow.gd").new()
const NOTICE_RECT:=Rect2(578,304,63,121)
const NOTICE_Z:=13.46
const PHONE_ZONE:=Rect2(1111,424,54,67)
var _bays:=[]
var _stock: Node2D
var _drawers: Node2D
var _drawer_mesh: Sprite3D
var _drawer_state: Dictionary={}
var _decor: Node2D
var _display: Sprite3D
var _shown: Array = []
var _lens := ShaderMaterial.new()
var _pane: Sprite3D
var _lamp: Sprite3D
var _approach := 0.0
var _life = preload("res://world/counter_life.gd").new()
var _receipts := 0
var _seals := -1
var _tins := -1
var _keepsakes: Node2D
var _steamer
var _bench_display
var _canteen := false
var _reunion := false
var _pins := {}
var _column_shift:=0.
var _column_goal:=0.
const TillView=preload("res://world/till_view.gd")
var desk_view:TillView
var next_visit:=""
var finishing:=false

func leave_desk()->void:
	next_visit=""
	finishing=false
	if desk_view and desk_view.visible:
		desk_view.leave()
		layer.show()
		_overlay.show()
		_column_shift=0.
		_column_goal=0.
		_approach=0.

func _reverse_angle(delta:float)->void:
	if finishing and not visitor.visible: finishing=false
	if not _s.flow.modern or not (_s.trade.serving or finishing or next_visit!=""):
		leave_desk()
		return
	if not desk_view:
		desk_view=TillView.new()
		add_child(desk_view)
	layer.hide()
	_overlay.hide()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	spray.get_viewport().render_target_update_mode=SubViewport.UPDATE_DISABLED
	desk_view.update(self,delta)

# 只在让出货盘、收回货盘时移机。问答、回看和字号一律不动机位。
func frame_tray(retail:bool,instant:bool)->void:
	if desk_view and desk_view.visible:
		desk_view.frame(retail,instant)
		return
	_column_goal=-183. if retail else 0.
	if (instant or retail or _column_shift<0.) and visible and camera:
		camera.position.x+=_rail(_column_goal-_column_shift)
		_column_shift=_column_goal

func _rail(pixels:float) -> float:
	return pixels*(AISLE+camera.position.z)*tan(deg_to_rad(camera.fov)*.5)/450.

var _shop
var _s
var _init_done := false

func _unit(depth: float) -> float:
	return tan(deg_to_rad(V_ANGLE)*0.5)*depth/450.0

func _point(x: float, y: float, depth: float) -> Vector3:
	return Vector3((x-800)*_unit(depth),(450-y)*_unit(depth),-depth)

func _plane(tex: Texture2D, rect: Rect2, depth: float, order: int, crop := Rect2()) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = tex
	var dims := tex.get_size()
	if crop.has_area():
		sprite.region_enabled = true
		sprite.region_rect = crop
		dims = crop.size
	sprite.scale = Vector3(rect.size.x/dims.x,rect.size.y/dims.y,1)
	sprite.pixel_size = _unit(depth)
	sprite.position = _point(rect.get_center().x,rect.get_center().y,depth)
	sprite.render_priority = order
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	set3.add_child(sprite)
	return sprite

func _solid(x: float,y: float,w: float,h: float,depth: float,color: Color,thick := 0.04, parent: Node3D = null) -> void:
	var bar := MeshInstance3D.new()
	var prism := BoxMesh.new()
	var unit := _unit(depth)
	prism.size = Vector3(unit*w,unit*h,thick)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	prism.material = material
	bar.mesh = prism
	if parent:
		parent.add_child(bar)
		bar.position = Vector3((x+w/2)*unit,-(y+h/2)*unit,0)
	else:
		set3.add_child(bar)
		bar.position = _point(x+w/2,y+h/2,depth)

func _surface(dims: Vector2i, painter: Node2D, render: Callable, continuous := true) -> ViewportTexture:
	var surface := SubViewport.new()
	add_child(surface)
	surface.size = dims
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS if continuous else SubViewport.UPDATE_ONCE
	surface.add_child(painter)
	if render.is_valid(): painter.draw.connect(render)
	return surface.get_texture()

func _wall(rect: Rect2, z: float, order: int) -> Sprite3D:
	var rate := ROOM.get_size() / (MID*2)
	return _plane(ROOM,rect,z,order,Rect2(rect.position*rate,rect.size*rate))

func _slab(mesh:SurfaceTool,lo:Vector3,hi:Vector3,rows:int) -> void:
	# The mural is a perspective painting. Reproject it onto the concrete
	# at the neutral camera angle so the ceiling and floor survive a dolly.
	var corners := [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]
	var cols:=ceili((hi.x-lo.x)/.36)
	for n in rows:
		for i in cols:
			for v:Vector2 in corners:
				var p:=Vector3(lerpf(lo.x,hi.x,(i+v.x)/cols),lo.y,lerpf(lo.z,hi.z,(n+v.y)/rows))
				var plane:=MID+Vector2(p.x,-p.y)/_unit(-p.z)
				mesh.set_uv(plane/(MID*2.))
				mesh.add_vertex(p)

func _room_mesh() -> SurfaceTool:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ROOM
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	return mesh

func _floor() -> void:
	var left:=_point(ROOM_EDGES.position.x,ROOM_EDGES.end.y,GLASS)
	var right:=_point(ROOM_EDGES.end.x,ROOM_EDGES.end.y,GLASS)
	var ceiling:=Vector3.UP*(ROOM_EDGES.size.y*_unit(GLASS))
	var near:=Vector3.BACK*ROOM_DEPTH
	var mesh:=_room_mesh()
	_slab(mesh,left,right+near,24)
	_slab(mesh,left+ceiling,right+ceiling+near,24)
	var room:=MeshInstance3D.new()
	room.name="SalesRoom"
	room.mesh=mesh.commit()
	set3.add_child(room)
	# Continue through the two side passages and into the foreground.
	mesh=_room_mesh()
	var width:=MID.x*_unit(GLASS)
	_slab(mesh,Vector3(-width,left.y,left.z),left+near,24)
	_slab(mesh,right,Vector3(width,right.y,right.z)+near,24)
	_slab(mesh,Vector3(-width,left.y,left.z)+near,Vector3(width,left.y,-5.3),40)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = mesh.commit()
	floor_mesh.name = "WetThreshold"
	set3.add_child(floor_mesh)

func _cabinet(shelf:Texture2D) -> void:
	# Recess the walnut carcass all the way to the rear wall. Its open
	# face is the live inventory projection, including the closed bottom.
	var extent:=CASE_FACE.size*_unit(CASE_Z)
	var block:=BoxMesh.new()
	block.size=Vector3(extent.x,extent.y,GLASS-CASE_Z)
	var wood:=StandardMaterial3D.new()
	wood.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	wood.albedo_texture=preload("res://art/walnut_case.png")
	wood.uv1_scale=Vector3(.16,.066,1.)
	wood.uv1_offset=Vector3(.055,.875,0.)
	wood.albedo_color=Color("817368")
	block.material=wood
	var frame:=MeshInstance3D.new()
	frame.mesh=block
	frame.name="DisplayCase"
	var center:=CASE_FACE.get_center()
	frame.position=_point(center.x,center.y,CASE_Z)+Vector3.FORWARD*(block.size.z*.5)
	set3.add_child(frame)
	var front:=_plane(shelf,CASE_FACE,CASE_Z,5)
	front.position.z+=.003
	front.name="DisplayBays"

var window_film:Node2D
var window_layer:Sprite3D
var last_window:=""
func _film_image()->void:
	if not _s: return
	var window=_s.display
	var area:=Rect2(0,0,480,248)
	window_film.draw_rect(area,Color("ceac7b88") if _s.neighbours.flags.has("night") else Color("81725577"))
	preload("res://shop/window_optics.gd").draw(window_film,area,window.placements,window.light,1.,Color("14191ced"))
	window_film.draw_line(Vector2(0,245),Vector2(480,245),Color("080b0c"),5.)

func _shopfront() -> void:
	# Cut actual apertures in the back wall. Rain lives behind these panes.
	_floor()
	for rect in [Rect2(0,0,1600,174),Rect2(549,173,1051,449),Rect2(0,548,362,74),
		Rect2(0,233,550,24),Rect2(351,172,17,449),
		Rect2(179,172,18,379),Rect2(364,250,20,362),Rect2(535,251,15,369),Rect2(360,607,192,15)]:
		_wall(rect,GLASS,3)
	_exterior = _plane(PORT,Rect2(-169,149,874,492),40,-4)
	_life.quay(self)
	_shutter=_plane(preload("res://art/thresholds.png"),Rect2(361,252,190,361),15.,1,SHUTTER)
	_shutter.modulate=Color("a1b5bf")
	# Leave some of the filmed texture of the windows over the moving harbor.
	_glazing = _wall(Rect2(0,173,353,376),14.65,1)
	_glazing.modulate=Color(1,1,1,0.81)
	var transom := _wall(Rect2(366,168,184,89),14.3,1)
	transom.modulate=Color(.76,.82,.93,.65)
	var rain := _surface(Vector2i(553,450),spray,_rain)
	_plane(rain,Rect2(0,172,553,450),14.36,2)
	_solid(0,170,550,4,13.89,Color("111418"))
	_solid(180,170,5,381,13.89,Color("1a2024"))
	_solid(349,170,5,452,13.89,Color("121416"))
	# The center of rotation is at the right-hand hinge.
	aperture = Node3D.new()
	aperture.name = "StreetDoor"
	set3.add_child(aperture)
	aperture.position = _point(541,254,DOOR)
	for pair in [[Rect2(367,254,175,356),0.53],[Rect2(367,469,175,141),1.0],
		[Rect2(367,254,20,356),1.0],[Rect2(530,254,12,356),1.0],[Rect2(370,438,42,31),1.0]]:
		var part := _wall(pair[0],DOOR,4)
		part.modulate.a = pair[1]
		if pair[1]<1: _pane = part
		part.reparent(aperture)
	_solid(-174,0,5,356,DOOR,Color("16191b"),0.05,aperture)
	_solid(-165,193,25,4,DOOR,Color("645e56"),0.06,aperture)
	_solid(549,170,9,449,13.87,Color("1c2022"))
	# The hook stays on the fixed pane to the left of the door, within arm’s reach.
	window_plate=Node2D.new()
	var tex:=_surface(Vector2i(320,240),window_plate,_paint_plate,false)
	plate_mesh=_plane(tex,PLATE_AREA,PLATE_DEPTH,4)
	plate_mesh.rotation.z=.036
	plate_mesh.hide()
	window_film=Node2D.new()
	var film:=_surface(Vector2i(480,248),window_film,_film_image,false)
	window_layer=_plane(film,Rect2(10,409,330,143),14.17,2)
	window_layer.hide()

func _paint_plate() -> void:
	const SIGNS:=preload("res://art/shop_signs.png")
	if plate_state<=0:
		# Leave both anchor studs in the jamb before the player hangs the sign.
		for x in [70,223]:
			window_plate.draw_texture_rect_region(SIGNS,Rect2(x,4,28,28),Rect2(159,17,71,70))
		return
	var face:=Rect2(42,10 if plate_state>=2 else 618,690,602)
	window_plate.draw_texture_rect_region(SIGNS,Rect2(24,1,272,238),face)

func _resize_view() -> void:
	# 夜探中退出时，主窗口会在柜台离树后恢复比例。
	if not is_inside_tree(): return
	var pixels := get_viewport().get_final_transform().get_scale().abs()
	var factor := minf(pixels.x,pixels.y)
	if get_viewport() is Window:
		var extent := Vector2(get_viewport().size)/(MID*2.0)
		factor = minf(extent.x,extent.y)
	# Retain one logical unit for input, render the actual drawable area.
	view.size = Vector2i(16,9)*maxi(120,ceili(factor*100.0))
	layer.scale = MID*2.0/Vector2(view.size)

func projected(pos: Vector3) -> Vector2:
	return camera.unproject_position(pos)*layer.scale

func prewarm() -> void:
	if _init_done: return
	initialize()
	# Allocate the depth buffer and compile materials while the player is upstairs.
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func initialize() -> void:
	if _init_done: return
	_init_done = true
	view = SubViewport.new()
	camera = Camera3D.new()
	set3 = Node3D.new()
	spray = Node2D.new()
	signage = Node2D.new()
	_overlay = Node2D.new()
	_shade = GradientTexture2D.new()
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.48,0.54)
	_shade.fill_to = Vector2(1.18,0.54)
	_shade.width = 192
	_shade.height = 108
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color("04081100"),Color("06091305"),Color("0b11152c"),Color("090d12b6")])
	_shade.gradient.offsets = PackedFloat32Array([0,0.32,0.72,1])
	add_child(view)
	view.own_world_3d = true
	view.size = Vector2i(1600,900)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(set3)
	set3.add_child(camera)
	camera.fov = V_ANGLE
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("050709")
	layer = Sprite2D.new()
	layer.texture = view.get_texture()
	_lens.shader = LENS
	layer.material = _lens
	layer.centered = false
	add_child(layer)
	_resize_view()
	get_viewport().size_changed.connect(_resize_view)
	add_child(_overlay)
	_overlay.draw.connect(_prompt)
	# Stop scenery leaking beyond the cut wall with a wide lens.
	_solid(-410,-230,422,1360,13.76,Color("06090d"))
	_solid(1594,-230,460,1360,13.76,Color("06090d"))
	_solid(-20,-254,1640,258,13.77,Color("06090d"))
	_solid(-20,896,1640,254,13.77,Color("06090d"))
	_shopfront()
	preload("res://world/west_lane_home.gd").behind_counter(self)
	_decor=preload("res://world/collectibles.gd").new()
	_decor.scope="counter"
	var backdrop := _surface(Vector2i(600,675),_decor,Callable(),false)
	_decor.scale=Vector2.ONE*3.
	_display=_plane(backdrop,Rect2(544,292,308,346.5),13.81,4)
	_display.hide()
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5,0.5)
	soft.fill_to = Vector2(1,0.5)
	soft.width = 128
	soft.height = 96
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	light = _plane(soft,Rect2(543,152,686,433),13.7,4)
	_lamp = _plane(soft,Rect2(733,199,336,79),13.7,4)
	var under := _plane(soft,Rect2(620,610,922,119),12.5,5)
	under.modulate = Color("000000eb")
	merchant_shadow = _plane(soft,Rect2(0,0,214,34),12.4,5)
	customer_shadow = _plane(soft,Rect2(0,0,202,33),12.3,5)
	merchant_shadow.modulate = Color("070709e0")
	customer_shadow.modulate = Color("070709e0")
	caster = Keeper.new()
	caster.name="Keeper"
	set3.add_child(caster)
	caster.scale=Vector3.ONE*KEEPER_HEIGHT*_unit(AISLE)/1.7
	visitor = Keeper.new("tao")
	visitor.visible = false
	set3.add_child(visitor)
	for n in 3:
		var walker := Keeper.new(["buyer","vendor","patrol"][n])
		walker.visible = false
		_waiting.append(walker)
		set3.add_child(walker)
	_solid(781,505,494,141,11.16,Color("15191a"),0.30)
	_worktop(soft)
	_stock = Node2D.new()
	var shelf := _surface(Vector2i(912,534),_stock,_restock,false)
	_stock.scale=Vector2.ONE*3
	_cabinet(shelf)
	_drawers=Node2D.new()
	_drawers.scale=Vector2.ONE*2.
	var drawers:=_surface(Vector2i(DRAWER_FACE.size*2.),_drawers,_draw_cabinets,false)
	_drawer_mesh=_plane(drawers,DRAWER_FACE,DRAWER_Z,8)
	_drawer_mesh.hide()
	var umbrella := Node2D.new()
	var wet := _surface(Vector2i(206,406),umbrella,_umbrella.bind(umbrella),false)
	_plane(wet,Rect2(539,428,103,203),13.3,5)
	_keepsakes = Node2D.new()
	var objects := _surface(Vector2i(400,148),_keepsakes,_on_counter,false)
	_plane(objects,Rect2(1080,422,200,74),10.80,8)
	var im := _surface(Vector2i(112,112),signage,_product)
	item = _plane(im,Rect2(0,0,53,53),10.78,8)
	_notice_board=_plane(preload("res://art/shop_signs.png"),NOTICE_RECT,NOTICE_Z,5,Rect2(734,126,507,973))
	_notice_board.hide()
	_doorstep.mount(self,soft)
	_phone=_plane(preload("res://art/terminal.png"),PHONE_ZONE,10.76,9,Rect2(323,57,649,804))
	_phone.rotation.y=-.34
	_phone.rotation.x=-.17
	_phone.modulate=Color("bba78e")
	var contact:=_plane(soft,Rect2(1097,481,95,16),10.79,8)
	contact.modulate=Color("070706b9")
	_phone.visibility_changed.connect(func(): contact.visible=_phone.visible)
	_phone.hide()
	_foreground()

func _worktop(soft: Texture2D) -> void:
	# Split the register from the original counter painting at its feet.
	# The strip of wood behind it is restored from the same slab.
	var unit := Vector2(528./1960.,249./638.)
	for source: Rect2 in [Rect2(15,300,1960,422),Rect2(15,270,1566,30),
			Rect2(1862,270,113,30),Rect2(1581,270,281,30)]:
		var at := Vector2(763,409)+(source.position-Vector2(15,84))*unit
		var target := Rect2(at,source.size*unit+Vector2(.21,.13))
		if source.position.x==1581: source.position.x=1130
		_plane(DESK,target,TABLE,7,source)
	var contact := _plane(soft,Rect2(969,478,122,22),10.87,8)
	contact.modulate=Color("09070ade")
	var register := _plane(DESK,Rect2(989,407,81,84),REGISTER_Z,9,Rect2(1583,87,275,212))
	register.name="Register"
	_bench_display=preload("res://world/bench_display.gd").new()
	set3.add_child(_bench_display)
	_bench_display.setup(soft)
	_steamer=preload("res://world/coastal_model.gd").new()
	set3.add_child(_steamer)
	_steamer.setup(self,soft)

func _foreground() -> void:
	# Front rack, bottles and crates, at the near end of the aisle. They cross
	# the picture edge so a slight dolly reveals the sides of the shelves.
	for x in [-70,86,125]:
		_solid(x,-124,18,1180,7.5,Color("0c1012"),0.21)
		_solid(x+16,-124,2,1180,7.49,Color("1c2327"))
	for y in [51,252,446,650,826]:
		_solid(-157,y,299,20,7.4,Color("090c10"),0.20)
		_solid(-157,y,299,3,7.36,Color("222528"))
		for j in 3:
			var h: int = 94 + ((y+j)%3)*22
			var x: int = j*46-45
			var src := Rect2(474,19,135,343) if j==2 else Rect2(765,45,276,303)
			var bottle := _plane(FRONT,Rect2(x,y-h,45 if j==2 else 55,h),7.61,10,src)
			bottle.modulate = Color("1e2226") if j==2 else Color("171b1f")
	for data in [[-255,644,555,519,5.2],[1410,591,505,418,5.91],[1290,743,435,371,5.05]]:
		var crate := _plane(FRONT,Rect2(data[0],data[1],data[2],data[3]),
				data[4],11,Rect2(741,769,264,272))
		crate.modulate = Color("404448")

func _umbrella(c: Node2D) -> void:
	# The brass ferrule is the pivot. The handle leans against the door jamb.
	var foot:=Vector2(60,390)
	var art:=Rect2(Vector2(-151,-1234)*.302,Icons.UMBRELLA.size*.302)
	_contact_shadow(c,foot,32)
	c.draw_set_transform(foot,.191)
	c.draw_texture_rect_region(Icons.WET_GOODS,art,Icons.UMBRELLA,Color("03080bc2"))
	c.draw_set_transform(foot,.167)
	c.draw_texture_rect_region(Icons.WET_GOODS,art,Icons.UMBRELLA,Color("b6c0be"))
	c.draw_set_transform(Vector2.ZERO,0.)

func _on_counter() -> void:
	var c := _keepsakes
	if _receipts>0:
		var x := 275 if not _canteen else 43
		if _canteen and _reunion: x=199
		_contact_shadow(c,Vector2(x,141),62)
		for i in mini(8,1+floori(_receipts/9.0)):
			c.draw_set_transform(Vector2(x+i%2*5,137-i*3),sin(i*3.87)*.035)
			c.draw_rect(Rect2(-55,-8,110,15),Color("31271f"))
			c.draw_rect(Rect2(-54,-8,108,11),Color("b7a57f") if i%2==0 else Color("a69679"))
			c.draw_rect(Rect2(18,-7,8,6),Color("8f5237"))
		c.draw_set_transform(Vector2.ZERO,0)
	if _canteen:
		_contact_shadow(c,Vector2(335,134),62)
		Icons.draw_item(c,"clue",Rect2(265,50,131,90),Color("999994"))
	if not _reunion: return
	# The second place stays empty until the reunion is actually witnessed.
	for n in 2:
		var x := 85+108*n
		_contact_shadow(c,Vector2(x+2,135),40)
		c.draw_rect(Rect2(x-20,126,40,10),Color("574f40"))
		for i in 25:
			var r := float(i)/24
			var w := 43.0-21.0*pow(r,2)
			var a := Vector2(x-w,87+r*40)
			var b := Vector2(x+w,87+r*40)
			var shade := Color("b5b19e").lerp(Color("635d50"),r)
			c.draw_line(a,b,shade,2.5)
			c.draw_line(a+Vector2(3,0),a+Vector2(14,0),Color("dfddbe55"),2.5)
		c.draw_set_transform(Vector2(x,87),0,Vector2(1,0.18))
		c.draw_circle(Vector2.ZERO,45,Color("313f49"))
		c.draw_circle(Vector2.ZERO,41,Color("9c998a"))
		c.draw_circle(Vector2(2,6),37,Color("454544"))
		c.draw_set_transform(Vector2.ZERO,0)
		for j in 2:
			# Rest the pair across the rim.
			var a := Vector2(x-59,89+j*5)
			var b := Vector2(x+52,75+j*5)
			c.draw_line(a,b,Color("452d21"),5,true)
			c.draw_line(a,b,Color("b19268"),2,true)

func _contact_shadow(c: Node2D, center: Vector2, radius: float) -> void:
	c.draw_set_transform(center,0,Vector2(1,0.15))
	for i in 5:
		c.draw_circle(Vector2.ZERO,radius*(1.17-i*0.16),Color("070b0f42"))
	c.draw_set_transform(Vector2.ZERO,0)

func _rain() -> void:
	# Separate wind field and slow trails on the inside face of the glazing.
	if not _s: return
	_life.waiting_window(self)
	var x_speed := 1.0 if wind>0 else -1.0
	for j in 2:
		var lines := PackedVector2Array()
		var v := 380+j*145
		for n in roundi(390*_life.rain):
			var h := fposmod(n*72.381+clock*v,458)
			var u := fposmod(n*17.139+_life.drift*v,552)
			var at := Vector2(u,h)
			lines.append(at)
			lines.append(at + Vector2(wind,1)*(8+n%9+j*7))
		if not lines.is_empty(): spray.draw_multiline(lines,Color(0.89,0.96,1.0,0.09+j*0.072),0.83)
	for i in roundi(133*_life.film):
		var x := fposmod(128.88*i,548)
		if x>367 and x<541 and openness>0.2: continue
		var y := fposmod(i*55.3+clock*(12+i%17),329)
		spray.draw_line(Vector2(x,y),Vector2(x-x_speed*0.5,y-8-i%16),Color("d2e5ed31"),1.0)
		spray.draw_circle(Vector2(x,y),0.9,Color("dbe9ed89"))

func _sync_cabinets() -> void:
	# Each installed cabinet retains its physical space irrespective of its
	# sales priority. A private cabinet can still be opened by the keeper.
	var next:={}
	for id in _s.inv.sale_locations(true).slice(2):
		if id==_s.inv.SALES_BIN: continue
		var u:Dictionary=_s.facilities.units[id]
		var column:=preload("res://shop/facility_catalog.gd").drawer_index(u.x)
		if column<0: continue
		var rect:=Rect2(DRAWER_FACE.position+Vector2(column*118,0),Vector2(106,86))
		next[id]={"rect":rect,"tier":u.tier,"dir":u.dir,"mirror":u.mirror,"plan":u.plan}
		if u.plan in _s.facilities.Catalog.COLD:
			var cold:Dictionary=_s.facilities.cold_display(_s,id)
			next[id].contents=cold.contents
			next[id].outage=cold.outage
	if _drawer_state==next: return
	_drawer_state=next
	_drawer_mesh.visible=not next.is_empty()
	if _drawer_mesh.visible:
		_drawers.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
		_drawers.queue_redraw()

func _draw_cabinets() -> void:
	for u in _drawer_state.values():
		var rect:Rect2=u.rect
		rect.position-=DRAWER_FACE.position
		preload("res://world/facilities.gd").paint(_drawers,u,rect,Color("c5c1b2"))

func _restock() -> void:
	var bays:=_bays
	if bays.is_empty():
		# A preview outside the campaign has no facility layout. Use the same
		# eight bays and timber as the live shop, even with no stock.
		var symbols:=[]
		for i in mini(_seals,5): symbols.append("饮水")
		for i in mini(_tins,6): symbols.append("加工")
		for kind in _shown: symbols.append(_s.inv.info(kind).tags.front())
		bays=[]
		for i in 8:
			var group:=symbols.slice(i*3,i*3+3)
			bays.append({"x":i%2,"y":i>>1,"cols":2,"symbols":group,"density":group.size(),
				"tag":group.front() if group else ""})
	# Keep lower stock in the sight lines on either side of the register.
	# Only this camera needs the offset. Never mutate the inventory view.
	bays=bays.duplicate(true)
	for b in bays:
		if b.y<1: continue
		if b.cols==3 and b.x==1:
			b.anchor=.24
			b.pitch=.7
		elif b.y>=2 and b.x==b.cols-1:
			b.anchor=.785 if b.cols==2 else .68
			b.pitch=.66
	# Reserve the part below the worktop for the closed drawer. All four
	# open shelves stay above the desk, even in the wide shot. Extend the
	# wood above and below the handles without stretching the brass grips.
	preload("res://world/facilities.gd").display_goods(_stock,bays,Rect2(0,0,304,146),.73)
	const WOOD:=preload("res://art/walnut_case.png")
	_stock.draw_texture_rect_region(WOOD,Rect2(0,124,304,21),Rect2(0,800,1672,45))
	_stock.draw_texture_rect_region(WOOD,Rect2(0,145,304,11),Rect2(0,845,1672,58))
	_stock.draw_texture_rect_region(WOOD,Rect2(0,156,304,22),Rect2(0,903,1672,38))

func _product() -> void:
	if held_kind != "":
		var slim:=held_kind in ["water","bottle","raw","water_small","water_large","rainwater","distilled"]
		_contact_shadow(signage,Vector2(56,105),24 if slim else 40)
		Icons.draw_item(signage,held_kind,Rect2(4,1,104,104),Color.WHITE,false,0,true)

func _keeper(phase: String, x: float, facing: int, stride: float) -> void:
	var dx := 898.-x
	var depth := AISLE
	var glow := (1.-smoothstep(64,410,absf(dx)))*.73
	var sky := Color(.73,.80,.90).lerp(Color(.60,.73,.88),smoothstep(14,20,_s.day.hour))
	var lamp := Color(glow,glow*.84,glow*.64)
	var foot:=MID.y+FLOOR_OFFSET/depth
	caster.position = _point(x,foot-1.,depth)
	caster.lighting(sky.darkened(openness*_life.rain*.09),lamp,clampf(dx/119.,-1,1))
	caster.examining=_shop.building.keeper.examining
	for mat in [caster.surface,caster.complexion,caster.finish]:
		mat.set_shader_parameter("window_light",Vector4(.09,.13,.17,-.92)*(1.-smoothstep(350.,879.,x)))
	var pace:float=_s.body.pace() if _s.flow.modern else 1.
	caster.steps.walking=_shop.building.keeper.steps.walking
	var cycle:float=caster.steps.walking_cycle(AISLE_SCALE*_shop.player.nominal_cycle,pace,_s.body.thirsty())
	caster.set_stride(cycle,KEEPER_HEIGHT)
	caster.condition(_s)
	caster.study_kind=_shop.building.keeper.study_kind
	caster.speaking=visitor.visible and _s.trade.serving
	caster.receiving=caster.speaking
	chain.restore(caster)
	caster.perform(phase,stride,facing,0.,false,x<516 and openness>.12,clock)
	merchant_shadow.position = _point(x,foot-4.,depth+.05)

func _cast(role: String, phase: String, x: float, y: float, depth: float, facing: int) -> void:
	if not visitor.visible: return
	visitor.as_guest(role,_person,_picture_id)
	visitor.position=_point(x,y,depth)
	visitor.scale=Vector3.ONE*285.*_unit(STREET)/1.7
	var lamp:=1.-smoothstep(72.,430.,absf(x-898.))
	var damp:=clampf(_life.rain*(1.-lamp*.71),.1,1.)
	var sky:=Color(.75,.82,.91).lerp(Color(.53,.66,.79),smoothstep(14.,20.,_s.day.hour))
	visitor.lighting(sky.darkened(damp*.11),Color(1.,.84,.64)*lamp*.70,clampf((898.-x)/120.,-1.,1.))
	# 来客从门槛走向柜台时越走越近。步相按画面位移算，腿长也要投到同一平面。
	visitor.steps.walk.perspective=true
	visitor.set_stride(180.,285.*STREET/depth)
	visitor.speaking=_s.trade.serving
	visitor.receiving=visitor.speaking
	var start:=449. if facing>0 else 719.
	visitor.perform(phase,Locomotion.start(facing)+(x-start)*facing/180.,facing,0.,false,damp>.33,clock)
	for mat in [visitor.surface,visitor.finish,visitor.complexion]:
		mat.set_shader_parameter("wet",damp)
		mat.set_shader_parameter("window_light",Vector4(.23,.31,.39,-.85)*(1.-smoothstep(327.,840.,x)))
		mat.set_shader_parameter("air",.045+.11*damp)
	customer_shadow.pixel_size=_unit(depth)
	customer_shadow.modulate.a=.62+.26*lamp

func _line_up() -> void:
	var t = _s.trade
	for i in _waiting.size():
		var actor: Keeper=_waiting[i]
		actor.visible = not _s.flow.modern and _s.day.shop=="open" and i+1<t.queue.size()
		if not actor.visible: continue
		var g: Dictionary=t.queue[i+1]
		actor.as_guest("vendor" if g.seller else ("tao" if g.id=="tao" else "buyer"),g.id,preload("res://world/cast_faces.gd").key(g))
		var x := 306.-i*79.-smoothstep(0.,.66,_life._step)*56.
		var depth := 16.2+i*.68
		actor.position=_point(x,614.,depth)
		actor.scale=Vector3.ONE*218.*_unit(16.2)/1.7
		actor.lighting(Color(.31,.39,.46).darkened(.10*i+.08*_life.rain),Color(.13,.17,.23),.7)
		for mat in [actor.surface,actor.finish,actor.complexion]:
			mat.set_shader_parameter("air",.25+.085*i)
		actor.set_stride(112.,218.)
		actor.perform("walk" if _life._step>0 else "idle",(1.-smoothstep(0.,.66,_life._step))*.5,1,0.,false,true,clock)

func _guest_position() -> float:
	return lerpf(449,719,clampf((guest_x-300)/313.0,0,1))

func between_guests() -> bool:
	return _leaving or (visitor and visitor.visible and guest_x<613.)

func departing() -> bool:
	return visible and _leaving

# 实际收支、库存和来客交接由 Trade 提交。柜面只保留当前选中的静物。
func _clear_preview() -> void:
	chosen=""
	held_kind=""
	if item: item.visible=false
	if signage: signage.queue_redraw()

func handover(_kind: String) -> void:
	_clear_preview()
	_leaving=not _person.is_empty()

func receive(_kind: String) -> void:
	_clear_preview()

func select_item(kind: String) -> void:
	chosen = kind

func present_speaker(map) -> void:
	# 同一次输入回调中先让来客在柜前站好，再交给对话页。读档和从全景
	# 接待时也先建立近景，不依赖下一帧才设置的视口可见性。
	if not map.s.trade.serving: return
	map.at_desk = true
	if not visible or map._curtain.visible:
		map.lens._enable = false
		map.lens._dark = 0.
		map._fade = 0.
		map.lens.cut(map,0.,true)
	else:
		update_stage(map,0.,true)

func _enter(code: String) -> void:
	_person = code
	_picture_id=preload("res://world/cast_faces.gd").key(_s.trade.current())
	_visit = _s.trade.arrived
	_visit_day = _s.day.day
	guest_x = 300.
	visitor.initialized = false

func shutter_down()->bool:
	return not visible or (_lift==0. and not visitor.visible and openness<=.01 and (not plate_mesh.visible or (plate_state!=2 and _turn_plate<=.001)))

func test_shutter(by_hand:=false) -> void:
	chain.drop(by_hand)

func _roll(delta:float) -> void:
	# Start closing only after both heels and the swinging glass door have cleared.
	var opened:bool=not _s.flow.modern or _s.day.shop=="open" or _person!="" or openness>.01
	var target_lift:=float(opened)
	if _lift<0. or T.reduced or _s.trade.serving:
		_lift=target_lift
	if _lift!=target_lift and not _rolling:
		rolling.emit()
	_rolling=_lift!=target_lift
	_lift=move_toward(_lift,target_lift,delta*1.72)
	var shown:=clampf(_lift+(-1. if opened else 1.)*chain.advance(_shop,delta,T.reduced),0.,1.)
	_shutter.visible=shown<1.
	if _shutter.visible:
		var fraction:=1.-smoothstep(0.,1.,shown)
		var h:=SHUTTER.size.y*fraction
		_shutter.region_rect=Rect2(SHUTTER.position.x,SHUTTER.end.y-h,SHUTTER.size.x,h)
		_shutter.position=_point(456,252+180.5*fraction,15.)

func _visitor_tick(delta: float) -> void:
	_roll(delta)
	if _lift<.97 and _person=="":
		visitor.visible=false
		customer_shadow.visible=false
		return
	var g: Dictionary = _s.trade.current()
	var code := str(g.get("id",""))
	var changed: bool = _person!=code or _visit!=_s.trade.arrived or _visit_day!=_s.day.day
	# 同名顾客也按当天的到访次序分开。快速接待只快进表现，不改变交易。
	if _s.trade.serving and (changed or _leaving or guest_x<613.):
		_enter(code)
		_leaving = false
		guest_x = 613
		openness = 0.
	elif _person!="" and changed:
		_leaving = true
	var travel := delta
	if _leaving:
		if desk_view and desk_view.visible: travel=desk_view.handoff.advance(travel)
		var exit_time := (guest_x-300.)/378.
		if travel>=exit_time:
			travel -= exit_time
			guest_x = 300.
			_person = ""
			_leaving = false
		else:
			guest_x -= travel*378.
	if not _leaving and code!="":
		if _person=="": _enter(code)
		guest_x = move_toward(guest_x,613.,travel*345.)
	visitor.visible = _person!=""
	customer_shadow.visible = visitor.visible
	var moving := guest_x<613.
	var pose := "walk" if moving else "idle"
	var role := _person if _person in ["tao","vendor"] else "buyer"
	var cx:=_guest_position()
	# The inside edge of the sill is clear of the heel even on a long stride.
	var cy:=lerpf(628,677,smoothstep(425,626,cx))
	var z:=FLOOR_OFFSET/(cy-MID.y)
	_cast(role,pose,cx,cy-1,z,-1 if _leaving and moving else 1)
	customer_shadow.position = _point(cx,cy-6,z)

func update_stage(map, delta: float, enabled: bool) -> void:
	visible = enabled
	if not enabled:
		leave_desk()
		exposure = 0
		_approach = 0.
		_column_shift=0.
		_column_goal=0.
		_person = ""
		_lift=-1.
		chain.reset()
		_rolling=false
		_visit = -1
		_visit_day = -1
		_leaving = false
		guest_x = 300
		if _init_done: spray.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not _init_done: initialize()
	view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	spray.get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shop = map
	_s = map.s
	_sync_cabinets()
	window_layer.visible=not _s.display.placements.is_empty()
	if window_layer.visible:
		var signature:=str(hash(_s.display.placements))+str(_s.display.light)+str(_s.neighbours.flags.has("night"))
		if last_window!=signature:
			last_window=signature
			window_film.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
			window_film.queue_redraw()
	plate_mesh.visible=_s.flow.modern and map.places.has("sign")
	if plate_mesh.visible:
		var lit:bool=map.opening_target=="sign" and map.active and map.markers
		plate_mesh.modulate=Color(1.52,1.39,1.19) if lit and map._hover_id=="sign" else (Color(1.25,1.16,1.04) if lit else Color.WHITE)
		var state:=0 if _s.flow.stage=="setup" else (2 if _s.day.shop=="open" or _lift>0. else 1)
		if plate_state!=state:
			if not T.reduced and plate_state>0: _turn_plate=.31
			plate_state=state
			window_plate.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
			window_plate.queue_redraw()
		_turn_plate=move_toward(_turn_plate,0.,delta)
		plate_mesh.rotation.y=1.46*smoothstep(0.,.31,_turn_plate)
		plate_mesh.rotation.z=.036+.08*sin(_turn_plate*22.)*_turn_plate/.31
		if map.hand_at=="sign" and state==1:
			plate_mesh.rotation.y=map.hand_pull*1.51
			plate_mesh.rotation.z=.036-.078*sin(map.hand_pull*PI)
	var prior: int=_decor.tick
	_decor.sync(map)
	_display.visible=_decor.visible
	if _display.visible and prior!=_decor.tick:
		_decor.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	var canteen := bool(_s.market.flags.get("canteen",false))
	var reunion := bool(_s.market.flags.get("reunion",false))
	var receipts: int = _s.trade.received
	if _canteen!=canteen or _reunion!=reunion or _receipts!=receipts:
		_canteen = canteen
		_reunion = reunion
		_receipts = receipts
		_keepsakes.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		_keepsakes.queue_redraw()
	_bench_display.sync(self,delta)
	_steamer.sync(_s.coast)
	var tins:=0
	var seals:=0
	var kinds:Array=[]
	for entry in _s.inv.list_at("shelf"):
		if entry.get("order","")!="": continue
		match entry.kind:
			"water": seals+=1
			"meal": tins+=1
			_:
				if kinds.size()<9: kinds.append(entry.kind)
	if not _s.flow.modern:
		tins=_s.inv.count_kind("meal")
		seals=_s.inv.count_kind("water")
	var next:=chosen if _s.trade.serving else ""
	var buyer:Dictionary=_s.trade.current()
	if not _s.flow.modern and next=="" and _s.trade.serving and buyer.get("id","")=="tao" and seals>0:
		next="water"
	if not buyer.get("seller",false):
		if next=="water": seals=maxi(0,seals-1)
		if next=="meal": tins=maxi(0,tins-1)
	var bays:Array=_s.facilities.sections(_s.inv) if _s.flow.modern else []
	if kinds != _shown or _tins!=tins or _seals!=seals or bays!=_bays:
		_bays=bays
		_tins = tins
		_seals = seals
		_shown = kinds
		_stock.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		_stock.queue_redraw()
	clock += delta
	# The dialogue shot shares one composition even for a stockroom click.
	# No floor movement or saved location change for same-zone service.
	var px: float = map.player.position.x-map.places.till[0]+470
	if _s.flow.modern and _s.trade.serving: px=470.
	var walking:bool=map.player._phase=="walk" and not _s.trade.serving
	var land := 936.0+(px-470)*AISLE_SCALE
	_visitor_tick(delta)
	var phase := "walk" if walking else "idle"
	var meeting:bool=visitor.visible and (map.goal=="till" or _s.trade.serving) and absf(px-470)<56.
	var facing := 1 if not meeting and not _s.trade.serving and map.facing>0 and absf(px-470)>5 else -1
	if walking: facing=map.player._direction
	elif map.hand_at=="shutter_pull": facing=-1
	_keeper(phase,land,facing,map.player.stride)
	if next!=held_kind:
		held_kind = next
		signage.queue_redraw()
	item.visible = held_kind!=""
	var tx := 794.0 if _person=="vendor" else 870.0
	item.position = _point(tx,467,10.78)
	var arriving: bool = (visitor.visible and guest_x<480) or (px<322 and _s.flow.report.is_empty() and _lift>=.97)
	openness = move_toward(openness,float(arriving),delta*3.2)
	# Swing out onto the landing. An inward swing sweeps straight across the guest's hips.
	aperture.rotation.y = -smoothstep(0,1,openness)*1.42
	exposure = clampf(openness*0.8+maxf(0.0,1.0-absf(px-260)/160)*0.2,0,1)
	wind = map.weather.wind
	_life.tick(self,delta,map.weather)
	_line_up()
	spray.queue_redraw()
	var dusk := smoothstep(14,18,map.weather.hour)
	var night := smoothstep(18,22,map.weather.hour)
	var daylight := smoothstep(7.,12.,map.weather.hour)
	_exterior.modulate = Color("a8bac8").lerp(Color("cad8e4"),daylight).lerp(Color("557598"),dusk).darkened(night*.27)
	var sky := Color.WHITE.lerp(Color("627c97"),dusk)
	var fog := clampf(.15+.21*_life.chill*map.weather.humidity+.17*(1.-map.weather.visibility),.15,.46)
	_glazing.modulate = Color(sky,fog)
	_pane.modulate = Color(sky,fog*(1.0-openness))
	light.modulate = Color(1,0.89,0.73,0.058*(1.0-night))
	_lamp.modulate = Color(1,0.94,0.83,0.045*(1.0-night))
	# Physically travel between the shelf and the crates. Keeping the two
	# walking lanes at different depths gives the exchange real parallax.
	var talking: bool = visitor.visible and _s.trade.serving
	_approach = move_toward(_approach,float(talking),delta*(2.5 if talking else 1.82)) if map.auto_zoom else 0.
	var progress := smoothstep(0.,1.,_approach)
	camera.position = Vector3(clampf((px-470)*.0031,-.265,.32),0,0).lerp(Vector3(.19,.019,-5.89),progress)
	camera.fov = V_ANGLE / lerpf(clampf(map.zoom,.8,1.30),clampf(map.zoom,.94,1.06),progress)
	_column_shift=lerpf(_column_shift,_column_goal,1.-exp(-19.*delta))
	camera.position.x+=_rail(_column_shift)
	_lens.set_shader_parameter("lamp",projected(_point(898,239,GLASS)))
	_lens.set_shader_parameter("rack",projected(_point(143,239,7.4)))
	_lens.set_shader_parameter("zoom",tan(deg_to_rad(V_ANGLE)*0.5)/tan(deg_to_rad(camera.fov)*0.5)*GLASS/(GLASS+camera.position.z))
	_lens.set_shader_parameter("speaker",progress)
	_lens.set_shader_parameter("dusk",dusk)
	_lens.set_shader_parameter("night",night)
	_pins = {"till":projected(_point(1025,403,TABLE)),
		"door":projected(_point(457,404,DOOR)),
		"shelf":projected(_point(CASE_FACE.end.x-47,CASE_FACE.position.y+72,CASE_Z))}
	_phone.visible=map.places.has("counter_phone")
	if _phone.visible:
		_pins.counter_phone=projected(_point(PHONE_ZONE.get_center().x,PHONE_ZONE.get_center().y,10.76))
	for id in _drawer_state:
		var centre:Vector2=_drawer_state[id].rect.get_center()
		_pins[id]=projected(_point(centre.x,centre.y,DRAWER_Z))
	_overlay.queue_redraw()

	if _s.flow.modern:
		_pins.sign=projected(plate_mesh.global_position)
	if Chain.hangs(_s):
		var ring:=chain.center(_chain_top(),_chain_scale())
		if map.places.has("shutter_pull"): _pins.shutter_pull=ring
		chain.pose(self,ring)
	_notice_board.visible=map.places.has("board")
	if _notice_board.visible:
		_notice_board.modulate=Color("fff3d4") if map._hover_id=="board" else Color("bfb5a3")
		_pins.board=projected(_notice_board.global_position)
	_doorstep.sync(self,map)
	_reverse_angle(delta)

func _local_point(screen: Vector2, depth: float) -> Vector2:
	# Camera3D takes the distance from the current lens. The painted
	# surfaces keep their original world Z throughout the dolly.
	var pos := camera.project_position(screen/layer.scale,depth+camera.position.z)
	return MID + Vector2(pos.x,-pos.y)/_unit(depth)

func target(screen: Vector2) -> String:
	if desk_view and desk_view.visible: return ""
	if plate_mesh.visible and PLATE_AREA.has_point(_local_point(screen,PLATE_DEPTH)): return "sign"
	if _notice_board.visible and NOTICE_RECT.has_point(_local_point(screen,NOTICE_Z)): return "board"
	var outside:String=_doorstep.target(self,screen)
	if outside!="": return outside
	if _pins.has("counter_phone") and PHONE_ZONE.has_point(_local_point(screen,10.76)): return "counter_phone"
	if _drawer_state:
		var local:=_local_point(screen,DRAWER_Z)
		for id in _drawer_state:
			if _drawer_state[id].rect.has_point(local): return id
	for k in _pins:
		if not _drawer_state.has(k) and screen.distance_to(_pins[k])<38: return k
	if visitor.visible and not _leaving and Rect2(_guest_position()-59,368,118,316).has_point(_local_point(screen,STREET)): return "till"
	if Rect2(986,401,92,97).has_point(_local_point(screen,REGISTER_Z)): return "till"
	if Rect2(777,484,514,173).has_point(_local_point(screen,TABLE)): return "till"
	if Rect2(359,244,197,377).has_point(_local_point(screen,DOOR)): return "door"
	if CASE_FACE.has_point(_local_point(screen,CASE_Z)): return "shelf"
	# The original painted cupboards on either side also open shelf stock.
	if Rect2(664,267,579,198).has_point(_local_point(screen,GLASS)): return "shelf"
	return ""


func _chain_top()->Vector2:
	return projected(_point(Chain.WALL_X,Chain.WALL_Y,DOOR))

func _chain_scale()->float:
	return (projected(_point(Chain.WALL_X,Chain.WALL_Y+Chain.LENGTH,DOOR))-_chain_top()).length()/Chain.LENGTH

func _prompt() -> void:
	if visible and _s:
		if Chain.hangs(_s):
			Chain.draw(_overlay,_chain_top(),_chain_scale(),chain.pull,chain.sway,_pins.has("shutter_pull") or chain.pull>0.)
		_life.foreground(self)
	_overlay.draw_texture_rect(_shade,Rect2(0,0,1600,900),false)
	if not visible or not _shop or not _shop.active or not _shop.markers: return
	var hot: String = _shop._hover_id
	var near:String=_shop.nearby()
	if _shop.night_door_lit() and _shop.goal=="":
		var grip:=projected(_point(391,453,DOOR))
		_shop.door_light(_overlay,grip,projected(_point(455,611,DOOR)),178.,hot!="door" and near!="door")
		if hot=="" and near=="sign": return
	if _shop.opening_target=="sign" and plate_mesh.visible and _shop.goal=="":
		var sign_at:Vector2=_pins.sign
		_overlay.draw_texture_rect(_shop._bloom,Rect2(sign_at-Vector2(94,69),Vector2(188,138)),false,Color("ffdb98",.35 if hot=="sign" else .21))
		if hot=="" and near!="sign":
			var stud:=projected(_point(264,247,PLATE_DEPTH))
			_overlay.draw_arc(stud,7,-1.85,3.45,32,Color("040608aa"),4.5,true)
			_overlay.draw_arc(stud,7,-1.85,3.45,32,T.FOCUS,1.65,true)
			return
	if _s.flow.modern and not _pins.has(hot) and _shop.goal=="":
		if near=="door" and _s.day.raid!="fresh": return
		hot=near
	if not _shop.places.has(hot) or not _pins.has(hot) or (hot=="till" and between_guests()): return
	var p: Vector2 = _pins[hot]
	if hot==_shop.grip_label: return
	if hot=="sign": p+=Vector2(63.,1.)
	if hot=="board": p+=Vector2(42.,-36.)
	var name_id: String = _shop.places[hot][2]
	if _drawer_state.has(hot): name_id=_s.inv.bin_name(hot)
	if hot==near:
		if _s.flow.modern and hot in ["sign","till","door"]: name_id=_shop._verb(hot,false,false)
		name_id=preload("res://ui/keymap.gd").hint(KEY_E,name_id,_shop.show_keys)
	var px:=T.px(20)
	var w := T.FONT.get_string_size(name_id,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+30
	_overlay.draw_circle(p,13,Color("0e111493"))
	_overlay.draw_arc(p,10,0,TAU,32,T.PAPER,1.5,true)
	_overlay.draw_circle(p,3.0,T.PAPER)
	var x := p.x+20 if p.x+20+w<1580 else p.x-20-w
	T.carbon(_overlay,Rect2(x,p.y-px*.5-9,w,px+18))
	T.text(_overlay,name_id,x+15,p.y+px*.35,px)
