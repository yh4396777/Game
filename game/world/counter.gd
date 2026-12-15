extends Node2D
## A fixed walking line projected into an independent perspective set.
## Every point is expressed in the neutral 1600x900 camera, then placed
## at its own physical depth. Click targets are projected back by Camera3D.
const ROOM = preload("res://art/grocer.png")
const PORT = preload("res://art/far.png")
const DESK = preload("res://art/till.png")
const CAST = preload("res://art/people.png")
const GESTURE = preload("res://art/gesture.png")
const LENS = preload("res://world/counter_light.gdshader")
const HUMAN_LIGHT = preload("res://world/portrait_light.gdshader")
const Keeper = preload("res://world/keeper_3d.gd")
const FRONT = preload("res://art/fixtures.png")
# Planted shoe centres measured in the full image. The extended fingers
# cross the regular cell boundary, so the last crop starts a little earlier.
const ROOTS := [181,522,904,1284]
const Poses = preload("res://world/poses.gd")
const T = preload("res://ui/theme.gd")
const Icons = preload("res://ui/icons.gd")
const MID := Vector2(800,450)
var _glazing: Sprite3D
const V_ANGLE := 44.0
const GLASS := 14.0
const AISLE := 11.6
const TABLE := 10.9
const STREET := 10.4
const DOOR := 13.95
const FIRST_KEY := Vector2(1010,445)
const REGISTER_Z := 10.83
var view: SubViewport
var camera: Camera3D
var set3: Node3D
var caster: Keeper
var visitor: Sprite3D
var merchant_shadow: Sprite3D
var customer_shadow: Sprite3D
var _reflection: Sprite3D
var aperture: Node3D
var spray: Node2D
var signage: Node2D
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
var _prev_x := 470.0
var _person := ""
var _leaving := false
var _exchange := 0.0
var _incoming := false
var _arm := 0.0
var _ticket := 0.0
var _crease := 1.0
var _offering := false
var _exterior: Sprite3D
var _overlay: Node2D
var _shade: GradientTexture2D
var _stock: Node2D
var _shown: Array = []
var _till_light: Sprite3D
var _lens := ShaderMaterial.new()
var _pane: Sprite3D
var _lamp: Sprite3D
var _approach := 0.0
var _payment := 0.0
var _pulse := 0.0
var register_pressed := false
var _life = preload("res://world/counter_life.gd").new()
var _receipts := 0
var _seals := -1
var _tins := -1
var _keepsakes: Node2D
var _canteen := false
var _reunion := false
var _coupons: Node2D
var _paper_stack: Sprite3D
var _paper_count := 0
var _paper_spread := 0.0
var _pins := {}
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
	painter.draw.connect(render)
	return surface.get_texture()

func _wall(rect: Rect2, z: float, order: int) -> Sprite3D:
	var rate := ROOM.get_size() / (MID*2)
	return _plane(ROOM,rect,z,order,Rect2(rect.position*rate,rect.size*rate))

func _floor() -> void:
	# Real ground plane. Subdivide depth so the painted wet threshold projects
	# continuously onto the cement while the camera travels.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ROOM
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	var corners := [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]
	for n in 40:
		for i in 36:
			for v: Vector2 in corners:
				var y: float = 619.0 + (n + v.y)*7.05
				var u := (i+v.x)/36.0
				var depth := GLASS * (620-450.0)/(y-450.0)
				mesh.set_uv(Vector2(u,y/900))
				mesh.add_vertex(_point(1600*u,y,depth))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = mesh.commit()
	floor_mesh.name = "WetThreshold"
	set3.add_child(floor_mesh)

func _shopfront() -> void:
	# Cut actual apertures in the back wall. Rain lives behind these panes.
	_floor()
	for rect in [Rect2(0,0,1600,174),Rect2(549,173,1051,449),Rect2(0,548,362,74),
		Rect2(0,233,550,24),Rect2(351,172,17,449),
		Rect2(179,172,18,379),Rect2(364,250,20,362),Rect2(535,251,15,369),Rect2(360,607,192,15)]:
		_wall(rect,GLASS,3)
	_exterior = _plane(PORT,Rect2(-430,-74,1270,724),26,0)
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

func _resize_view() -> void:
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
	caster.scale=Vector3.ONE*282.*_unit(AISLE)/1.7
	visitor = _plane(CAST,Rect2(0,0,1536,1024),STREET,9)
	_reflection = _plane(CAST,Rect2(0,0,1536,1024),10.0,5)
	for person: Sprite3D in [visitor,_reflection]:
		var cloth := ShaderMaterial.new()
		cloth.shader = HUMAN_LIGHT
		cloth.render_priority = person.render_priority
		cloth.set_shader_parameter("floor_image",person==_reflection)
		cloth.set_shader_parameter("sheet",CAST)
		person.material_override = cloth
	_solid(781,505,494,141,11.16,Color("15191a"),0.30)
	_worktop(soft)
	_stock = Node2D.new()
	var shelf := _surface(Vector2i(912,534),_stock,_restock,false)
	_stock.scale=Vector2.ONE*3
	_plane(shelf,Rect2(770,288,304,178),13.65,5)
	var umbrella := Node2D.new()
	var wet := _surface(Vector2i(206,406),umbrella,_umbrella.bind(umbrella),false)
	_plane(wet,Rect2(539,428,103,203),13.3,5)
	_keepsakes = Node2D.new()
	var objects := _surface(Vector2i(400,148),_keepsakes,_on_counter,false)
	_plane(objects,Rect2(1080,422,200,74),10.80,8)
	_coupons = Node2D.new()
	var cash := _surface(Vector2i(366,98),_coupons,_tickets)
	_paper_stack = _plane(cash,Rect2(0,0,112,19),10.75,8)
	var im := _surface(Vector2i(112,112),signage,_product)
	item = _plane(im,Rect2(0,0,53,53),10.78,8)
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
	_till_light = _plane(soft,Rect2(1026,418,58,53),10.79,10)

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
	# A tucked umbrella against the column, handle above the rail. The last
	# few drops on the slab pick up the same cold reflection as the threshold.
	for i in 9:
		var at := Vector2(43+sin(i*2.63)*36,387+i%4*4)
		c.draw_line(at,at+Vector2(18+i%5,0),Color("9bb4bf46"),1.2,true)
	c.draw_line(Vector2(126,31),Vector2(56,386),Color("0c1114"),8,true)
	c.draw_line(Vector2(129,31),Vector2(59,386),Color("695442"),3,true)
	c.draw_arc(Vector2(103,27),23,PI,TAU+0.21,28,Color("100f0f"),12,true)
	c.draw_arc(Vector2(103,27),25,PI,TAU,28,Color("705946"),5,true)
	c.draw_arc(Vector2(103,27),27,PI,PI*1.67,16,Color("b5976a"),2,true)
	var folds := [Vector2(71,103),Vector2(78,91),Vector2(91,99),Vector2(101,83),
			Vector2(119,92),Vector2(137,104),Vector2(143,91),Vector2(150,108)]
	for j in folds.size()-1:
		var p := Vector2(51+j*2,359)
		var q: Vector2 = folds[j]
		var r: Vector2 = folds[j+1]
		c.draw_colored_polygon(PackedVector2Array([q,r,p+Vector2(2,0),p]),Color("151b1d") if j%2 else Color("263034"))
		c.draw_line(q,p,Color("4f606284"),1.6,true)
	c.draw_line(Vector2(65,208),Vector2(116,218),Color("0e1315"),16,true)
	c.draw_line(Vector2(65,201),Vector2(116,211),Color("48565b"),2,true)
	c.draw_circle(Vector2(88,214),4.5,Color("766a51"))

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

func _tickets() -> void:
	var c := _coupons
	for i in _paper_count:
		var spread := (float(i)-(_paper_count-1)*0.5)*_paper_spread
		c.draw_set_transform(Vector2(183+spread*25,51+absf(spread)*1.15),spread*0.043)
		c.draw_rect(Rect2(-69,-17,140,44),Color("15161789"))
		c.draw_rect(Rect2(-70,-20,140,41),Color("948870") if i%2==0 else Color("baab90"))
		c.draw_texture_rect_region(DESK,Rect2(-70,-20,140,41),Rect2(265+i*38,337,145,54),Color("eed6ae40"))
		c.draw_rect(Rect2(-64,-15,128,30),Color("575c51"),false,1.7)
		c.draw_line(Vector2(-45,-14),Vector2(-45,15),Color("635445"),2)
		c.draw_string(T.FONT,Vector2(-62,10),"壹" if _paper_count==8 else "券",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("4d473d"))
		c.draw_circle(Vector2(39,0),11,Color("80493d"),false,3,true)
		c.draw_line(Vector2(-37,-6),Vector2(15,-6),Color("4b4c46"),2)
		c.draw_line(Vector2(-37,4),Vector2(7,4),Color("666253"),2)
		if i==_paper_count-1 and _crease<.67:
			# A fold straightens as the hand moves across the last coupon.
			var fold := 1.-smoothstep(.28,.67,_crease)
			c.draw_line(Vector2(18,-18),Vector2(10,20),Color("50432e",fold*.75),3,true)
			c.draw_line(Vector2(21,-18),Vector2(13,20),Color("f1db9e",fold*.62),2,true)
	c.draw_set_transform(Vector2.ZERO,0)

func _exchange_money(delta: float) -> void:
	var count := 8 if _offering else 0
	if _exchange>0: count = 1 if _incoming else maxi(_paper_count,1)
	var previous := _paper_spread
	_paper_spread = smoothstep(.15,.65,_crease) if _offering else move_toward(_paper_spread,0.,delta*4)
	if _paper_count!=count or previous!=_paper_spread:
		_paper_count = count
		_coupons.queue_redraw()
	_paper_stack.visible = count>0
	if count==0: return
	var at := lerpf(796.,818.,smoothstep(.18,.55,_crease))
	if _exchange>0:
		var progress := smoothstep(0.06,0.42,_exchange)
		at = lerpf(818,963,progress if _incoming else 1.0-progress)
	_paper_stack.modulate = Color("b8b5ab")
	_paper_stack.position = _point(at,486.5-2*sin(_exchange*PI/0.55),10.75)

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
			var u := fposmod(n*17.139+h*wind,552)
			var at := Vector2(u,h)
			lines.append(at)
			lines.append(at + Vector2(wind,1)*(8+n%9+j*7))
		spray.draw_multiline(lines,Color(0.89,0.96,1.0,0.09+j*0.072),0.83)
	for i in roundi(133*_life.rain):
		var x := fposmod(128.88*i,548)
		if x>367 and x<541 and openness>0.2: continue
		var y := fposmod(i*55.3+clock*(12+i%17),329)
		spray.draw_line(Vector2(x,y),Vector2(x-x_speed*0.5,y-8-i%16),Color("d2e5ed31"),1.0)
		spray.draw_circle(Vector2(x,y),0.9,Color("dbe9ed89"))

func _restock() -> void:
	# Every visible bottle and ration comes from the store. Empty bays retain
	# the plaster and the wooden shelf in the original background.
	for i in range(mini(2,_seals),2):
		_stock.draw_set_transform(Vector2(21+i*28,57),0.,Vector2(1.,.18))
		_stock.draw_arc(Vector2.ZERO,10.0,.11,5.5,24,Color("b7b19985"),1.4,true)
		_stock.draw_set_transform(Vector2.ZERO,0.)
	for i in mini(5,_seals):
		_contact_shadow(_stock,Vector2(21+i*28,57),16)
		Icons.draw_item(_stock,"water",Rect2(6+i*28,10,30,49),Color("90968f"))
	for i in mini(6,_tins):
		var x := i%3*51+2
		var y := 117-floori(i/3.0)*20
		_contact_shadow(_stock,Vector2(x+21,y),24)
		_stock.draw_set_transform(Vector2(x+21,y-9),.12)
		_stock.draw_texture_rect_region(FRONT,Rect2(-19,-12,38,24),Icons.CROPS.meal,Color("968e7c"))
		_stock.draw_set_transform(Vector2.ZERO,0)
	for n in _shown.size():
		var x := (n%3)*47+160
		var y := 16+floori(n/3.0)*60
		_contact_shadow(_stock,Vector2(x+21,y+41),21)
		Icons.draw_item(_stock,_shown[n],Rect2(x,y,42,42),Color("c3c5c4"))

func _product() -> void:
	if held_kind != "":
		if held_kind=="water": _contact_shadow(signage,Vector2(56,106),30)
		Icons.draw_item(signage,held_kind,Rect2(0,0,112,112))

func _keeper(phase: String, x: float, facing: int, stride: float) -> void:
	var dx := 898.-x
	var depth := AISLE
	var glow := (1.-smoothstep(64,410,absf(dx)))*.73
	var sky := Color(.73,.80,.90).lerp(Color(.60,.73,.88),smoothstep(14,20,_s.day.hour))
	var lamp := Color(glow,glow*.84,glow*.64)
	caster.position = _point(x,642,depth)
	caster.lighting(sky,lamp,clampf(dx/119.,-1,1))
	caster.perform(phase,stride,facing,_arm,false,x<516 and openness>.12)
	if _payment>0: _ring_up()
	merchant_shadow.position = _point(x,645,depth+.05)

func _ring_up() -> void:
	# After passing the goods to the left the keeper pivots, presses one key
	# on the right and returns to face the queue. The hand follows the keys,
	# not the centre of the register. The elbow folds in the shoulder plane.
	var t := 1.23-_payment
	var turn := smoothstep(.31,.62,t)*(1.-smoothstep(.94,1.23,t))
	caster.root.rotation.y=PI*turn
	caster.facing_goal=PI*turn
	var reach := smoothstep(.51,.75,t)*(1.-smoothstep(.82,1.02,t))
	if reach<=0: return
	var press := smoothstep(.69,.76,t)*(1.-smoothstep(.782,.84,t))
	var key := _point(FIRST_KEY.x,FIRST_KEY.y-11.*(1.-press),REGISTER_Z)
	_touch("-1",key,reach)

func _touch(side: String,key: Vector3,reach: float) -> void:
	var shoulder: Node3D = caster.joints["Arm"+side]
	var fore: Node3D = caster.joints["Sleeve"+side]
	# Intersect the view ray through the first key with the arm's plane.
	# Under the close lens the hand is further back than the painted keys.
	var parent: Node3D = shoulder.get_parent()
	var eye := parent.to_local(camera.global_position)-shoulder.position
	var ray := parent.to_local(key)-shoulder.position-eye
	if absf(ray.z)<.001: return
	var goal := eye-ray*(eye.z/ray.z)
	var a := 77.0
	var b := 70.0+38.0 # Wrist and fingertip
	var d := clampf(Vector2(goal.x,goal.y).length(),b-a+.01,a+b-.01)
	var flex := acos(clampf((d*d-a*a-b*b)/(2.*a*b),-1.,1.))
	var angle := atan2(goal.x,-goal.y)+atan2(b*sin(flex),a+b*cos(flex))
	shoulder.rotation.z=lerp_angle(shoulder.rotation.z,angle,reach)
	fore.rotation.z=lerp_angle(fore.rotation.z,-flex,reach)

func _cast(node: Sprite3D, role: String, phase: String, x: float, y: float, depth: float, facing: int, progress: float) -> void:
	var f:=Poses.sample(role,phase,fposmod(progress,1.0),facing)
	if phase=="reach" and role=="tao":
		var step := clampi(ceili(_ticket*4)-1,0,3)
		f.tex=GESTURE
		f.crop=Rect2(step*384,512,384,512)
		f.foot=Vector2(ROOTS[step]-step*384,486)
		f.tint=Color(0.86,0.88,0.9)
	var crop: Rect2=f.crop
	var foot: Vector2=f.foot
	node.texture=f.tex
	node.region_enabled=true
	node.region_rect=crop
	node.centered=false
	node.flip_h=f.flip
	node.offset=Vector2(-(crop.size.x-foot.x if f.flip else foot.x),foot.y-crop.size.y)
	node.scale=Vector3.ONE*.68
	if phase=="idle": node.scale.y*=1.0+.0035*sin(clock*2.38+x)
	node.position=_point(x,y,depth)
	var cloth: ShaderMaterial = node.material_override
	var key := 1.0-smoothstep(72,425,absf(x-898))
	var sky := Color(.73,.80,.90).lerp(Color(.60,.73,.88),smoothstep(14,20,_s.day.hour))
	var damp := lerpf(.82,.31,key)
	var power := key*.63
	var dye: Color = f.tint
	cloth.set_shader_parameter("sheet",f.tex)
	cloth.set_shader_parameter("paint",Vector3(dye.r,dye.g,dye.b))
	cloth.set_shader_parameter("sky",Vector4(sky.r,sky.g,sky.b,damp))
	cloth.set_shader_parameter("source",Vector4(power,power*.84,power*.64,clampf((898-x)/119.0,-1,1)))
	if node==visitor:
		# The wet doormat is on the camera side of the contact point.
		var z := depth*.72
		_reflection.texture=f.tex
		_reflection.region_enabled=true
		_reflection.region_rect=crop
		_reflection.centered=false
		_reflection.flip_h=f.flip
		_reflection.flip_v=true
		_reflection.offset=Vector2(node.offset.x,-foot.y)
		_reflection.pixel_size=_unit(z)
		_reflection.scale=Vector3(.68,.177,1.0)
		_reflection.position=_point(x,y,z)
		_reflection.material_override.set_shader_parameter("sheet",f.tex)

func _guest_position() -> float:
	return lerpf(449,719,clampf((guest_x-300)/313.0,0,1))

func between_guests() -> bool:
	return _leaving or (visitor and visitor.visible and guest_x<610)

func departing() -> bool:
	return visible and _leaving

func handover(kind: String) -> void:
	held_kind = kind
	if signage: signage.queue_redraw()
	_exchange = 0.55
	_payment = 1.23
	_incoming = false
	_leaving = true

func receive(kind: String) -> void:
	# A vendor may still have two lots to show. Keep them at the counter.
	held_kind = kind
	if signage: signage.queue_redraw()
	_exchange = 0.55
	_incoming = true

func select_item(kind: String) -> void:
	chosen = kind

func _visitor_tick(delta: float) -> void:
	var g: Dictionary = _s.trade.current()
	var code := str(g.get("id",""))
	# Fast re-entry and reloading a conversation must show the actual speaker.
	if _s.trade.serving and (_person!=code or _leaving or guest_x<612):
		_person = code
		_leaving = false
		_exchange = 0
		guest_x = 613
	if _person != "" and code != _person: _leaving = true
	_exchange = maxf(0,_exchange-delta)
	if _leaving:
		if _exchange <= 0:
			guest_x = move_toward(guest_x,300,delta*378)
			if guest_x==300:
				_person = ""
				_leaving = false
	elif code!="":
		_person = code
		guest_x = move_toward(guest_x,613,delta*345)
	visitor.visible = _person!=""
	customer_shadow.visible = visitor.visible
	_reflection.visible = visitor.visible
	var moving := guest_x<612
	var first: bool = _s.trade.serving and code=="tao" and g.get("budget",0)==8
	if first and not _offering: _crease=0.
	_offering=first
	_crease=minf(1.,_crease+delta)
	if _offering and _crease<1.:
		_ticket=smoothstep(.03,.38,_crease)*(1.-smoothstep(.63,1.,_crease))
	else:
		_ticket = move_toward(_ticket,1.0 if _exchange>0.135 else 0.0,delta*5.5)
	if moving: _ticket=0.0
	var pose := "walk" if moving else ("reach" if _ticket>0.0 else "idle")
	var role := _person if _person in ["tao","vendor"] else "buyer"
	var cx:=_guest_position()
	var cy:=lerpf(620,677,smoothstep(425,626,cx))
	var z:=2380.0/(cy-450.0)
	visitor.pixel_size=_unit(z)
	_cast(visitor,role,pose,cx,cy-1,z,-1 if _leaving and moving else 1,(cx-449)/164.0)
	customer_shadow.position = _point(cx,cy-6,z)

func update_stage(map, delta: float, enabled: bool) -> void:
	visible = enabled
	if not enabled:
		exposure = 0
		_approach = 0.
		_person = ""
		_leaving = false
		_exchange = 0
		_payment = 0.
		_pulse = 0.
		register_pressed = false
		guest_x = 300
		_arm = 0.0
		_ticket = 0.0
		_offering = false
		_crease = 1.
		if _init_done: spray.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not _init_done: initialize()
	view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	spray.get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shop = map
	_s = map.s
	var canteen := bool(_s.market.flags.get("canteen",false))
	var reunion := bool(_s.market.flags.get("reunion",false))
	var receipts: int = _s.trade.received
	if _canteen!=canteen or _reunion!=reunion or _receipts!=receipts:
		_canteen = canteen
		_reunion = reunion
		_receipts = receipts
		_keepsakes.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		_keepsakes.queue_redraw()
	var tins: int = _s.inv.count_kind("meal")
	var seals: int = _s.inv.count_kind("water")
	var next := chosen if _s.trade.serving else ""
	var buyer: Dictionary = _s.trade.current()
	if next=="" and _s.trade.serving and buyer.get("id","")=="tao" and seals>0:
		next="water"
	# One physical stock unit can be on the counter or on the shelf.
	if not buyer.get("seller",false):
		if next=="water": seals=maxi(0,seals-1)
		if next=="meal": tins=maxi(0,tins-1)
	var kinds: Array = []
	for entry in _s.inv.list_at("shelf"):
		if entry.kind in ["water","meal"] or entry.get("order","")!="": continue
		kinds.append(entry.kind)
		if kinds.size()==9: break
	if kinds != _shown or _tins!=tins or _seals!=seals:
		_tins = tins
		_seals = seals
		_shown = kinds
		_stock.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		_stock.queue_redraw()
	clock += delta
	var px: float = map.player.position.x-map.places.till[0]+470
	var walking := absf(px-_prev_x)>0.01
	_prev_x = px
	var land := 936.0+(px-470)*2.04
	_visitor_tick(delta)
	_exchange_money(delta)
	_pulse=maxf(0.,_pulse-delta)
	if _payment>0:
		if walking or _s.trade.serving: _payment=0.
		elif _payment>.47 and _payment-delta<=.47:
			_pulse=.31
			register_pressed=true
		_payment=maxf(0.,_payment-delta)
	var gesture := 0.46 if _s.trade.serving and next!="" else 0.0
	if _offering: gesture=lerpf(.43,.34,smoothstep(.44,1.,_crease))
	if gesture==0 and _s.trade.serving and absf(px-470)<5: gesture=0.35
	if _exchange>0.135: gesture=0.56
	_arm=move_toward(_arm,gesture,delta*5.8) if not walking and guest_x>=612 else 0.0
	var trading := _arm>0.0
	var phase := "walk" if walking else ("reach" if trading else "idle")
	var facing := 1 if not trading and map.facing>0 and absf(px-470)>5 else -1
	_keeper(phase,land,facing,map.player.stride)
	if _exchange <= 0 and next!=held_kind:
		held_kind = next
		signage.queue_redraw()
	item.visible = held_kind!=""
	var tx := 794.0 if _person=="vendor" else 870.0
	if _exchange>0:
		var along := smoothstep(0.105,0.49,_exchange)
		tx = lerpf(794,870,1.0-along if _incoming else along)
	item.position = _point(tx,467-5*sin(_exchange*PI/0.55),10.78)
	var arriving: bool = (visitor.visible and guest_x<480) or px<322
	openness = move_toward(openness,float(arriving),delta*3.2)
	aperture.rotation.y = smoothstep(0,1,openness)*1.42
	exposure = clampf(openness*0.8+maxf(0.0,1.0-absf(px-260)/160)*0.2,0,1)
	wind = map.weather.wind
	_life.tick(self,delta)
	spray.queue_redraw()
	var dusk := smoothstep(14,18,_s.day.hour)
	var night := smoothstep(18,22,_s.day.hour)
	var daylight := smoothstep(7.,12.,_s.day.hour)
	_exterior.modulate = Color("a8bac8").lerp(Color("cad8e4"),daylight).lerp(Color("557598"),dusk).darkened(night*.27)
	var sky := Color.WHITE.lerp(Color("627c97"),dusk)
	var fog := clampf(.26+.31*_life.chill+.12*_life.rain,.23,.62)
	_glazing.modulate = Color(sky,fog)
	_pane.modulate = Color(sky,fog*(1.0-openness))
	light.modulate = Color(1,0.89,0.73,0.058*(1.0-night))
	_lamp.modulate = Color(1,0.94,0.83,0.045*(1.0-night))
	_till_light.modulate = Color(1,0.24,0.06,.79*smoothstep(0.,.24,_pulse))
	# Physically travel between the shelf and the crates. Keeping the two
	# walking lanes at different depths gives the exchange real parallax.
	var talking: bool = (visitor.visible and (_s.trade.serving or _exchange>0)) or _payment>.30
	_approach = move_toward(_approach,float(talking),delta*(2.5 if talking else 1.82)) if map.auto_zoom else 0.
	var progress := smoothstep(0.,1.,_approach)
	camera.position = Vector3(clampf((px-470)*.005,-.43,.52),0,0).lerp(Vector3(.31,.03,-5.89),progress)
	camera.fov = V_ANGLE / lerpf(clampf(map.zoom,.8,1.30),clampf(map.zoom,.94,1.06),progress)
	if _offering and held_kind=="water" and not walking:
		var rest := smoothstep(.47,1.,_crease)
		_touch("1",_point(tx+4.,467.+16.*rest,10.78),smoothstep(.05,.35,_arm))
	_lens.set_shader_parameter("lamp",projected(_point(898,239,GLASS)))
	_lens.set_shader_parameter("rack",projected(_point(143,239,7.4)))
	_lens.set_shader_parameter("zoom",tan(deg_to_rad(V_ANGLE)*0.5)/tan(deg_to_rad(camera.fov)*0.5)*GLASS/(GLASS+camera.position.z))
	_lens.set_shader_parameter("speaker",progress)
	_lens.set_shader_parameter("dusk",dusk)
	_lens.set_shader_parameter("night",night)
	_pins = {"till":projected(_point(1025,403,TABLE)),
		"door":projected(_point(457,404,DOOR)),
		"shelf":projected(_point(1115,365,GLASS))}
	_overlay.queue_redraw()

func _local_point(screen: Vector2, depth: float) -> Vector2:
	# Camera3D takes the distance from the current lens. The painted
	# surfaces keep their original world Z throughout the dolly.
	var pos := camera.project_position(screen/layer.scale,depth+camera.position.z)
	return MID + Vector2(pos.x,-pos.y)/_unit(depth)

func target(screen: Vector2) -> String:
	for k in _pins:
		if screen.distance_to(_pins[k])<38: return k
	if visitor.visible and not _leaving and Rect2(_guest_position()-59,368,118,316).has_point(_local_point(screen,STREET)): return "till"
	if Rect2(986,401,92,97).has_point(_local_point(screen,REGISTER_Z)): return "till"
	if Rect2(777,484,514,173).has_point(_local_point(screen,TABLE)): return "till"
	if Rect2(359,244,197,377).has_point(_local_point(screen,DOOR)): return "door"
	if Rect2(900,292,314,182).has_point(_local_point(screen,GLASS)): return "shelf"
	return ""

func _prompt() -> void:
	if visible and _s: _life.foreground(self)
	_overlay.draw_texture_rect(_shade,Rect2(0,0,1600,900),false)
	if not visible or not _shop or not _shop.active or not _shop.markers: return
	var hot: String = _shop._hover_id
	if not _pins.has(hot) or (hot=="till" and between_guests()): return
	var p: Vector2 = _pins[hot]
	var name_id: String = _shop.places[hot][2]
	if hot==_shop.nearby(): name_id = "E   "+name_id
	var w := T.FONT.get_string_size(name_id,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+30
	_overlay.draw_circle(p,13,Color("0e111493"))
	_overlay.draw_arc(p,10,0,TAU,32,T.PAPER,1.5,true)
	_overlay.draw_circle(p,3.0,T.PAPER)
	var x := p.x+20 if p.x+20+w<1580 else p.x-20-w
	T.carbon(_overlay,Rect2(x,p.y-19,w,38))
	T.text(_overlay,name_id,x+15,p.y+7,20)
