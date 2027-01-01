extends Control
const Shell=preload("res://world/wing_shell.gd")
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
		var night:bool=m.s.away() and m.s.flow.stage!="walk"
		var outside:bool=m.street.visible or m.pier.visible
		if night:
			var origin:Vector2=m.stage.to_local(source)
			var limits:=Vector2(-9999.,9999.)
			var height:=240. if outside else 148.
			if m.house.visible:
				limits=Vector2(212.,1440. if m.s.harbor.area=="apartment" and m.s.level==1 else 1320.)
			elif m.street.visible and m.street.trail_stage.visible:
				var stage=m.street.trail_stage
				outside=not stage.inside
				var upper:float=m._night_exposure.floors.x
				if m.s.feet.y>upper+1.: height=148.
				elif not stage.avenue.visible:
					height=195. if stage.inside else 240.
				if not stage.avenue.visible and stage._row.has("wing"):
					outside=stage._row.id in Shell.OPEN_AIR
					limits=Shell.bounds(stage._row)
					if m.s.feet.y<=upper+1.: height=upper-Shell.ceiling(stage._row,upper)
			material_light.set_shader_parameter("walls",limits-Vector2.ONE*origin.x)
			material_light.set_shader_parameter("ceiling",foot_delta-height)
		material_light.set_shader_parameter("night",float(night))
		material_light.set_shader_parameter("air",float(outside))
		material_light.set_shader_parameter("power",power*weight)
