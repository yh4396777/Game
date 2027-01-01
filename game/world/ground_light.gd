extends Node2D
## 与角色视口分开画地面，避免把倒影再反射回去。所有投影都通过当前偏轴相机。
const SEGMENTS := [["Boot-1","Leg-1"],["Leg-1","Thigh-1"],["Boot1","Leg1"],["Leg1","Thigh1"],
	["Pelvis","Spine"],["Spine","Head"],["Head","Head"],["Arm1","Sleeve1"],
	["Sleeve1","Hand1"],["Arm-1","Sleeve-1"],["Sleeve-1","Hand-1"]]
var ink:=ShaderMaterial.new()
var band:=Rect2()
var sweep:=0.
var film:=0.
var strength:=0.
var soles:=PackedVector4Array()

func _sole(b,boot:Node3D,x:float,floor_y:float,base:Vector2,pixel:float,size:float)->Vector4:
	var pt:=boot.to_global(Vector3(x,-20.,0.))
	var lift:=maxf(0.,(pt.y-floor_y)/(.01*size))
	pt.y=floor_y
	var uv:Vector2=b.camera.unproject_position(pt)*pixel-base
	return Vector4(uv.x,uv.y,1.-smoothstep(1.,9.,lift),0.)

func _init() -> void:
	ink.shader=preload("res://world/ground_light.gdshader")
	material=ink

func sync(m,actor,k,depth:float) -> void:
	visible=k.visible and actor.visible and depth<.65
	if actor==m.player and m.vertical_kind in ["drop","pipe"]:
		visible=m.vertical_progress<.055 or m.vertical_progress>.97
	if not visible: return
	var b=m.building
	var image=b._image
	var size:float=k.global_basis.y.length()*1.7/1.08
	var alpha:float=actor.modulate.a*(1.-smoothstep(0.,.65,depth))
	var spill:Vector4=k.get_meta(&"glow",Vector4.ZERO)
	var flare:=minf(1.,Vector3(spill.x,spill.y,spill.z).length())
	var source:Vector3=k.surface.get_shader_parameter("source_point") if flare>.0 else Vector3.ZERO
	var away:=clampf((k.global_position.x-source.x)*1.8,-1.,1.)
	sweep=lerpf(actor._cast,away*68.,flare)*size
	strength=alpha*clampf(actor._power*.34+actor._window_power*.16+flare*.45,0.,.61)
	# 栈道上层为镂空钢格。候船室、栈桥雨棚和后院不会凭空积出与露天地面等深的水。
	film=actor._film if actor._mirror else 0.
	if m.street.visible and m.street.trail_stage.visible and m.vertical_kind=="":
		# 檐下仍有天空散射，接地投影不跟随直射灯一起完全消失。
		strength=maxf(strength,.23*alpha)
	if strength<=.018: strength=0.
	var pixel:float=image.scale.x
	var viewport_size:=Vector2(b.view.size)
	var top_left:Vector2=image.position-viewport_size*.5*pixel
	# 同一台相机下，把落脚点、鞋底印和倒影都放到演员所在的那一排。
	var base:Vector2=top_left+b.camera.unproject_position(k.global_position)*pixel
	var points:={}
	var lines:=PackedVector4Array()
	# 脚跟离地的瞬间鞋尖仍承重。按两端高度独立衰减，而非整只靴子一起消隐。
	soles.clear()
	for tag in ["Boot-1","Boot1"]:
		for x in [-37.,10.]:
			soles.append(_sole(b,k.joints[tag],x,k.global_position.y,base-top_left,pixel,size))
	ink.set_shader_parameter("soles",soles)
	ink.set_shader_parameter("weight",alpha)
	var plane:=lerpf(.109 if m.lens.in_room else .059,.163,smoothstep(.01,.65,film))
	for pair in SEGMENTS:
		for tag in pair:
			if points.has(tag): continue
			var bone:Node3D=k.joints[tag]
			var local:=Vector3.ZERO
			if tag=="Head": local.y=36.
			elif tag.begins_with("Boot"): local=Vector3(-13,-20,0)
			var p:Vector2=top_left+b.camera.unproject_position(bone.to_global(local))*pixel-base
			var h:=clampf(-p.y/(108.*size),0.,1.07)
			points[tag]=Vector2(p.x+sweep*h,h*108.*size*plane)
		var a:Vector2=points[pair[0]]
		var z:Vector2=points[pair[1]]
		lines.append(Vector4(a.x,a.y,z.x,z.y))
	var extent:=48.*size+absf(sweep)
	var surface:=1 if m.pier.visible else (2 if m.street.visible else 0)
	var length:=47. if surface==2 else (25. if surface==1 else 13.)
	var shadow_length:=(108.*plane+5.)*size
	if film<=.012: length=0.
	position=base
	var bounds:=Rect2(-extent,-7.*size,extent*2.,maxf(shadow_length,length)+7.*size)
	if bounds!=band:
		band=bounds
		queue_redraw()
	ink.set_shader_parameter("bones",lines)
	ink.set_shader_parameter("shade",Vector4(size,plane,strength,shadow_length))
	ink.set_shader_parameter("surface",surface)
	ink.set_shader_parameter("film",film*alpha)
	ink.set_shader_parameter("origin",base)
	if film>.012:
		ink.set_shader_parameter("reach",length)
		ink.set_shader_parameter("people",b.view.get_texture())
		ink.set_shader_parameter("sample_uv",Vector4(base.x-top_left.x,base.y-top_left.y,1./(viewport_size.x*pixel),1./(viewport_size.y*pixel)))
		ink.set_shader_parameter("weather",Vector3(m.phase,m.weather.wind,actor._damp))

func _draw() -> void:
	draw_rect(band,Color.WHITE)
