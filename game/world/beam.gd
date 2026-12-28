extends Control
var refresh:=BackBufferCopy.new()
var field := ColorRect.new()
var material_light := ShaderMaterial.new()
var pitch := .09
var previous := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	field.size=size
	field.mouse_filter=MOUSE_FILTER_IGNORE
	material_light.shader=preload("res://world/beam.gdshader")
	field.material=material_light
	refresh.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	refresh.hide()
	add_child(refresh)
	add_child(field)
	field.hide()

func fit(frame: Rect2) -> void:
	field.position=frame.position
	field.size=frame.size
	material_light.set_shader_parameter("frame",Vector4(frame.position.x,frame.position.y,frame.size.x,frame.size.y))

func sync(m,delta: float,hidden: bool) -> void:
	var lamp: Node3D=m.building.keeper.emitter()
	field.visible=m.s.lit() and lamp.visible and not m.closeup.visible and m.follow and not m.stair
	refresh.visible=field.visible
	if field.visible:
		var f: Vector2 = m.stage.to_global(m.player.position)
		var z: float = m.stage.scale.x*(1.55 if m.lens.in_room else 1.0)
		var beam_tip: Vector3=m.building.keeper.emitter_tip()
		var pixel: Vector2=m.building.camera.unproject_position(beam_tip)
		var source: Vector2=m.building.screen_point(beam_tip)
		var foot_delta: float=(f.y-source.y)/z
		material_light.set_shader_parameter("floor_plane",foot_delta)
		var cursor := get_local_mouse_position()
		if cursor.distance_to(previous)>1.5 and not hidden:
			previous = cursor
		var target := clampf((previous.y-source.y)*.001,-.33,.32) if previous!=Vector2.ZERO else .09
		pitch = lerpf(pitch,target,1-exp(-delta*5))
		m.building.keeper.torch_pitch=pitch+.013*sin(m.phase*2.7)
		# 转向过程中光束跟着灯筒转。灯筒指向镜头时，缩短后的投影只留近处光晕。
		var rear: Vector2=m.building.camera.unproject_position(lamp.to_global(Vector3(2,-4,-6)))
		var direction: Vector2=(pixel-rear).normalized()
		var weight:=smoothstep(.17,.68,absf(direction.x))
		var power:=1.0 if m.s.away() or m.s.level==0 or m.s.day.hour>=18 else .43
		m.set_meta(&"beam_pitch",pitch)
		material_light.set_shader_parameter("source",source)
		material_light.set_shader_parameter("axis",direction)
		material_light.set_shader_parameter("unit",z)
		material_light.set_shader_parameter("air",float(m.street.visible or m.pier.visible))
		material_light.set_shader_parameter("power",power*weight)
