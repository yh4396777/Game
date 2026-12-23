extends RefCounted
## Presentation only. Inventory and the original's registry have already
## advanced together. Skipping or reloading cannot issue a second pair.
var scene:=""
var seconds:=0.
var _ash:Node3D
var _cigar:Node3D
var _glasses:MeshInstance3D
var _start:=Transform3D.IDENTITY
var _fallen:=false
var gear=preload("res://world/opening_gear.gd").new()

func begin(id:String)->void:
	stop()
	scene=id
	seconds=0.
	_fallen=false

func stop()->void:
	scene=""
	for item in [_ash,_cigar,_glasses]:
		if is_instance_valid(item): item.hide()

func tick(m,delta:float)->void:
	if scene=="": return
	seconds+=delta
	if scene in gear.SPAN and (m.s.flow.stage!="intro" or m.goal!="" or seconds>=gear.SPAN[scene]):
		stop()
		return
	if m.T.reduced or (scene=="intro" and (m.s.flow.stage!="intro" or m.goal!="" or seconds>2.75)) or (scene=="well" and (m.s.flow.stage!="walk" or m.goal!="" or seconds>2.12)):
		stop()

func _stick(parent:Node,length:float,radius:float,hue:Color)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.height=length
	mesh.top_radius=radius
	mesh.bottom_radius=radius*.93
	mesh.radial_segments=12
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=hue
	mesh.material=mat
	node.mesh=mesh
	parent.add_child(node)
	return node

func prepare(b)->void:
	var k=b.keeper
	gear.restore(k)
	k.seated=1.-smoothstep(1.92,2.72,seconds) if scene=="intro" else 0.
	k.vault=sin(PI*clampf((seconds-.26)/.74,0.,1.)) if scene=="well" else 0.
	if scene=="well":
		k.wear_glasses(seconds<.66)
		b.player_body.position.y+=b.UNIT*18.*k.vault
		b.player_body.position.x+=b.UNIT*lerpf(-17.,15.,smoothstep(.24,1.07,seconds))*(1.-smoothstep(1.85,2.12,seconds))
	if k.seated>0.: b.player_body.position.x-=b.UNIT*12.*k.seated

func pose(b,m)->void:
	gear.apply(b,m,scene,seconds)
	if scene=="": return
	var k=b.keeper
	var t:=seconds
	if scene=="intro":
		var pick:=smoothstep(.13,.72,t)
		var tap:=sin(PI*clampf((t-.83)/.19,0.,1.))
		var w:=1.-smoothstep(1.6,2.33,t)
		k._rest_hand((k.head.transform*Vector3(-41.,7.,-12.)).lerp(Vector3(-103.,52.-16.*tap,-25.),pick),w)
		if not _cigar:
			_cigar=_stick(k.joints["Hand-1"],27.,3.8,Color("804a2e"))
			_cigar.position=Vector3(-15.,-13.,-5.)
			_cigar.rotation.z=1.42
			var coal:=_stick(_cigar,3.2,3.7,Color("ff903f"))
			coal.position.y=14.
			_ash=_stick(b.view,.024,.008,Color("cdc3b0"))
		_cigar.visible=w>.18
		_ash.visible=t>.941 and t<1.46
		if t<=.96 or not _fallen:
			_ash.global_position=_cigar.to_global(Vector3(0.,15.,0.))
			_start=_ash.global_transform
			_fallen=true
		if _ash.visible:
			var d:=maxf(t-.96,0.)
			_ash.global_position=_start.origin+Vector3(d*.19,-2.2*d*d,0.)
			_ash.rotation.z=d*6.
		return
	if scene=="well":
		var look:=smoothstep(.72,1.12,t)*(1.-smoothstep(1.68,2.12,t))
		k.head.rotation.z=k.glance+.52*look
		if not _glasses:
			_glasses=k._frames.duplicate()
			b.view.add_child(_glasses)
		_glasses.visible=t>=.66 and t<1.13
		if t<.66 or not _fallen:
			_start=k._frames.global_transform
			_fallen=true
		else:
			var d:=t-.66
			_glasses.global_transform=Transform3D(Basis(Vector3.FORWARD,d*7.)*_start.basis,_start.origin+Vector3(.19*d,-4.6*d*d,.065))

func foreground(c,m)->void:
	if m.s.flow.stage!="walk" or not m.street.visible: return
	var over:=preload("res://world/threshold.gd")
	over._prop(c,Rect2(621,520,99,95),Rect2(644,15,604,578),Color("bdaf95"))
	if scene=="well" and seconds>1.08 and seconds<1.6:
		var progress:=clampf((seconds-1.08)*2.,0.,1.)
		c.draw_set_transform(Vector2(497,599),.035,Vector2(1.,.17))
		c.draw_arc(Vector2.ZERO,3.+progress*16.,0.,TAU,29,Color("d1dacf",1.-progress),1.6,true)
		c.draw_set_transform(Vector2.ZERO)
