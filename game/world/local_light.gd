extends RefCounted
## Actor normals are in view space. All transient sources share the same floor
## coordinates as navigation. Their lifetime belongs to the simulation clock.
# Project the emitting hand through the same off-axis lens as the character.
# Nothing is written to simulation or save data by this render pass.
static func _at(m, model, fallback: Vector2) -> Vector2:
	if model==null or not model.visible or not model.joints.has("Hand1"): return fallback
	var hand: Node3D=model.joints["Hand"+str(-model.direction if model.role!="" else 1)]
	var view=m.building.view
	if view.size.y==0: return fallback
	var tip:=hand.to_global(Vector3(-4,-33,6))
	var screen: Vector2=m.building.camera.unproject_position(tip)*(900./view.size.y)
	return m.stage.to_local(screen)

static func _patrol_position(m,guard: Dictionary) -> Vector2:
	var fallback:=Vector2(guard.get("flash_x",guard.x),765.-guard.floor*150.-68.)
	var index: int=m.s.run.patrols.find(guard)
	if index<0 or index>=m.watchers.size(): return fallback
	for row in m.building._actors:
		if row.actor==m.watchers[index]: return _at(m,row.model,fallback)
	return fallback

static func _strength(remaining: float) -> float:
	var t:=clampf(1.-remaining,0.,1.)
	return smoothstep(.035,.24,t)*(1.-smoothstep(.26,.93,t))

static func apply(model,m,feet: Vector2,depth := 0.0) -> void:
	var key := Vector3.ZERO
	var colour := Vector3.ZERO
	var run = m.s.run
	var floor_id := roundi((765.-feet.y)/150.)
	if m.s.away():
		if run.echo>0 and floor_id==m.s.level and m.building.keeper.playing_echo:
			var source: Vector2=m.player.position+Vector2(22*m.facing,-61.)
			key=m.building.point(source.x,source.y,7)
			colour=Vector3(.24,.56,.57)*_falloff(feet,source,run.echo/run.FADE)*.36
		if run.flare>0 and floor_id==run.pulse_floor:
			var at:=_at(m,m.building.keeper,run.flare_from)
			colour=Vector3(.54,.84,1.0)*_falloff(feet,at,_strength(run.flare/run.FLASH))
			key=m.building.point(at.x,at.y,6)
		for guard in run.patrols:
			var light := float(guard.get("flash",0.))
			if light<=0. or guard.floor!=floor_id: continue
			var at := _patrol_position(m,guard)
			var power := _falloff(feet,at,_strength(light/run.FLASH))
			if power>colour.length()*.65:
				colour=Vector3(1.,.51,.18)*power
				key=m.building.point(at.x,at.y,7)
	if colour==Vector3.ZERO and m.s.lit() and not m.stair and floor_id==m.s.level and not m.closeup.visible and m.building.keeper.emitter().visible:
		var x: float=(feet.x-m.player.position.x)*m.facing
		if x>=-18 and x<295:
			key=m.building.keeper.emitter_tip()
			var pitch: float=m.get_meta(&"beam_pitch",.09)
			var overlap:=1.-smoothstep(42.,67.+x*.12,absf(feet.y-m.player.position.y-x*pitch))
			var power:=lerpf(.19,.78*overlap,smoothstep(8.,49.,x))
			colour=Vector3(.58,.77,.93)*power*smoothstep(-18.,0.,x)*(1.-smoothstep(72.,295.,x))
	var damp: float = 1.-smoothstep(.04,.8,depth)
	# 单位高度由实际演员缩放恢复，允许后排、特写与不同身材共用同一片光。
	var origin:Vector3=model.global_position
	var frame:=Vector4(origin.x,origin.y,origin.z,1./maxf(.1,model.global_basis.y.length()*1.7))
	for mat in [model.surface,model.complexion,model.finish]:
		mat.set_shader_parameter("body_frame",frame)
		mat.set_shader_parameter("grounded",damp)
	var tint := colour*damp
	var value := Vector4(tint.x,tint.y,tint.z,1.0 if m.s.away() and feet.y>=613 and (m.street.visible or m.pier.visible or feet.x>1314) else 0.0)
	if model.get_meta(&"glow",Vector4(-1,0,0,0))==value and tint==Vector3.ZERO: return
	model.set_meta(&"glow",value)
	for mat in [model.surface,model.complexion,model.finish]:
		mat.set_shader_parameter("spill",value)
		if tint!=Vector3.ZERO: mat.set_shader_parameter("source_point",key)

static func _falloff(feet: Vector2,at: Vector2,fraction: float) -> float:
	return (1.-smoothstep(17.,205.,absf(feet.x-at.x)))*smoothstep(0.,.86,fraction)*1.24

static func draw(m) -> void:
	if not m.s.away(): return
	var run=m.s.run
	if run.flare>0: _glow(m,_at(m,m.building.keeper,run.flare_from),run.pulse_floor,run.flare/run.FLASH,Color("91e3ff"))
	for actor in run.patrols:
		if actor.get("flash",0.)>0:
			_glow(m,_patrol_position(m,actor),actor.floor,actor.flash/run.FLASH,Color("ffab58"))

static func _glow(m,at: Vector2,floor_id: int,fraction: float,colour: Color) -> void:
	var a := _strength(fraction)
	if a<=.001: return
	var floor_y := 765.-floor_id*150.
	var c=m.marks
	var wet: bool=m.street.visible or m.pier.visible or at.x>1314
	c.draw_texture_rect(m._bloom,Rect2(at-Vector2(128,68),Vector2(256,136)),false,Color(colour,a*.19))
	var radius:=13.+a*13.
	c.draw_texture_rect(m._bloom,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(colour,a*.92))
	c.draw_circle(at,3.1*a,Color(1.,.96,.88,a),true,-1.,true)
	c.draw_texture_rect(m._bloom,Rect2(at.x-104,floor_y-10,208,18),false,Color(colour,a*(.62 if wet else .29)))
	if wet:
		for j in 9:
			var x:=at.x+sin(j*71.)*(8+j)
			c.draw_line(Vector2(x-6,floor_y+j*2),Vector2(x+9,floor_y+j*2),Color(colour,a*.30*(1.-j*.1)),1.)
