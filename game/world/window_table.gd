extends SubViewport
## 同一张木桌只共用机位、印纸的分辨率和材质。现场道具由各场景自己摆。
const P=preload("res://world/shed_props.gd")
var camera:=Camera3D.new()
var table:=ShaderMaterial.new()
var sheet:=Node3D.new()
var pages:Array[Sprite3D]=[]
var prints:Array[SubViewport]=[]
var large:=false
var deep:=false

func _init()->void:
	size=Vector2i(1600,660)
	own_world_3d=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=UPDATE_DISABLED
	add_child(camera)
	camera.near=.012
	camera.fov=23.
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("14232b")

func _table(texture:Texture2D)->void:
	_wood(table,texture,Vector3(.402,1.006,0.),Vector2(1.49,1.07),true)
	table.set_shader_parameter("wood",true)
	var edge:=P.paint("151d21")
	for j in 5:
		P.block(self,Vector3(.402,1.0065,-.345+j*.18),Vector3(1.49,.001,.002),edge)

func _wood(mat:ShaderMaterial,tex:Texture2D,at:Vector3,span:Vector2,flat:=false)->void:
	mat.shader=preload("res://art/pickup/rain_glass.gdshader")
	mat.set_shader_parameter("still",tex)
	var plane:=QuadMesh.new()
	plane.size=span
	var part:=P.mount(self,at,plane,mat)
	if flat: part.rotation.x=-PI*.5

func _draw_side(_c:Node2D,_front:bool)->void:
	pass

func _paper()->void:
	add_child(sheet)
	for side in 2:
		var ink:=SubViewport.new()
		ink.size=Vector2i(1652,1088)
		ink.disable_3d=true
		ink.render_target_update_mode=UPDATE_ONCE
		ink.gui_disable_input=true
		add_child(ink)
		var face:=Node2D.new()
		face.scale=Vector2.ONE*2.
		ink.add_child(face)
		face.draw.connect(_draw_side.bind(face,side==0))
		var page:=Sprite3D.new()
		page.texture=ink.get_texture()
		page.pixel_size=.000169
		page.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		page.rotation.y=PI*side
		page.position.z=.00039 if side==0 else -.00039
		sheet.add_child(page)
		pages.append(page)
		prints.append(ink)

func typography(big:bool,ink:bool)->void:
	large=big
	deep=ink
	for face in prints:
		face.render_target_update_mode=UPDATE_ONCE
		face.get_child(0).queue_redraw()
