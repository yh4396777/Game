extends Node3D
## Articulated solid volumes in metres. The pattern coordinates are measured
## in the wardrobe study, and provide UVs only. No camera-facing surfaces.
const PAINT = preload("res://art/keeper_study.png")
const UNIT := 1.7/461.0
const Profile = preload("res://world/tailor.gd")
var finish := ShaderMaterial.new()
var complexion := ShaderMaterial.new()
var surface := ShaderMaterial.new()
var joints := {}
var root: Node3D
var hips: Node3D
var spine: Node3D
var head: Node3D
var satchel: Node3D
var clock := 0.0
var facing_goal := 0.0
var initialized := false
var last_phase := ""
var direction := -1
var bend := 0.0
var pace := 0.0
var lift := 0.0

func _init() -> void:
	surface.shader = preload("res://world/keeper.gdshader")
	surface.set_shader_parameter("canvas",PAINT)
	finish.shader=surface.shader
	finish.set_shader_parameter("canvas",preload("res://art/wardrobe.png"))
	complexion.shader=surface.shader
	complexion.set_shader_parameter("canvas",preload("res://art/keeper_face.png"))
	root = Node3D.new()
	add_child(root)
	root.scale = Vector3.ONE*UNIT
	Profile.dress(self)
	perform("idle",0,-1,0,false,false)
	initialized=false

func joint(parent: Node3D,id: String,x: float,y: float,z: float) -> Node3D:
	var node := Node3D.new()
	node.name=id
	parent.add_child(node)
	var p := Vector3(x-193,487-y,z)
	node.position = p-parent.get_meta("pivot",Vector3.ZERO)
	node.set_meta("pivot",p)
	joints[id]=node
	return node

func lighting(ambient: Color,key: Color,offset: float) -> void:
	surface.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b))
	surface.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b))
	surface.set_shader_parameter("offset",offset)
	complexion.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b)*1.09)
	complexion.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b)*.77)
	complexion.set_shader_parameter("offset",offset)
	finish.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b))
	finish.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b))
	finish.set_shader_parameter("offset",offset)

func _process(delta: float) -> void:
	clock+=delta
	root.rotation.y=lerp_angle(root.rotation.y,facing_goal,1.-exp(-delta*23.0))
	var breath := sin(clock*2.25)*.008
	head.rotation.z = bend*.42+breath+sin(clock*.84)*.016
	spine.rotation.z = bend+breath

func perform(phase: String,stride: float,facing: int,reach: float,lit: bool,wet: bool) -> void:
	direction = facing
	facing_goal = PI if facing>0 else 0.0
	if phase=="in": facing_goal = -PI*.5
	elif phase=="out": facing_goal = PI*.5
	if not initialized:
		root.rotation.y=facing_goal
		initialized=true
	var walking := phase in ["walk","up","down","in","out","evade"]
	var stairs := phase in ["up","down"]
	var t := stride*TAU
	var swing := sin(t) if walking else 0.
	var lean := clampf(reach,0,1)
	bend = .034 + lean*.32 + (.092 if phase=="up" else (.055 if walking else 0.))
	spine.rotation.z=bend
	hips.position.y = 240.-(3.7*absf(swing) if walking else 0.)
	hips.rotation.y = swing*.094
	spine.rotation.y = -.20*swing
	satchel.rotation.z = swing*.086
	var torch_on:=lit and not stairs and lean<=.0
	finish.set_shader_parameter("step_phase",swing)
	finish.set_shader_parameter("wet",float(wet))
	complexion.set_shader_parameter("wet",float(wet)*.45)
	complexion.set_shader_parameter("torch",float(torch_on))
	surface.set_shader_parameter("wet",float(wet))
	surface.set_shader_parameter("torch",float(torch_on))
	for sign_id: int in [-1,1]:
		var tag := str(sign_id)
		var a := swing*sign_id
		var step := maxf(0.,cos(t)*sign_id) if walking else 0.
		var raise := step*(38. if stairs else 18.)
		var dx := -a*(29. if stairs else 24.)+3.*sign_id
		var dy := hips.position.y-22.-raise
		var len := clampf(sqrt(dx*dx+dy*dy),30.,220.)
		var flex := acos(len/220.)
		var angle := atan2(dx,dy)-flex
		joints["Thigh"+tag].rotation.z = angle
		joints["Leg"+tag].rotation.z = flex*2.
		joints["Boot"+tag].rotation.z = -angle-2.*flex+step*.24
		var active := sign_id==(-facing if torch_on else 1)
		joints["Light"+tag].visible=active and torch_on
		var arm := a*.39+.045-bend*.67
		var elbow := -.13-.14*step
		if active and torch_on:
			arm = -.13
			elbow = -1.55-bend
		elif active and lean>0.:
			arm = lerpf(arm,-1.38-bend,lean)
			elbow = -.14-sin(PI*lean)*.54
		joints["Arm"+tag].rotation.z=arm
		joints["Sleeve"+tag].rotation.z=elbow
		joints["Hand"+tag].rotation.z = -.12 if active else .02
	last_phase=phase

func emitter() -> Node3D:
	return joints["Light"+str(-direction)]
