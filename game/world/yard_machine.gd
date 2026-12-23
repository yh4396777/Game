extends Node3D
## 只驻留当前机关。人物与机件共用偏轴视锥，轮轴在表演层后方，地脚与街面同高。
const Shading=preload("res://world/yard_machine.gdshader")
const ThemeArt=preload("res://ui/theme.gd")
const IRON:="374249"
const LIP:="879495"
const RUST:="985236"
const BRASS:="c88e49"
const BELT:="161e22"
var _materials:={}
var _pivot:Node3D
var _key:=""
var _stage:=""
var _time:=0.
var _angle:=0.
var _done:=false
const Puzzles=preload("res://raid/yard_puzzles.gd")
var _aux:Array[Node3D]=[]
var _active:Node3D
var _origin:=0.
var _grasp_side:=0
var _hand:=preload("res://world/station_pose.gd").new()
var grip_error:=-1.
const CRANK:=Vector3(14,-7,18)

func _part(parent:Node3D,mesh:PrimitiveMesh,at:Vector3,tint:String,angle:=0.) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.position=at
	node.rotation.z=angle
	if not _materials.has(tint):
		var mat:=ShaderMaterial.new()
		mat.shader=Shading
		mat.set_shader_parameter("plate",preload("res://art/salvage.png"))
		mat.set_shader_parameter("cloth",preload("res://art/wardrobe.png"))
		mat.set_shader_parameter("paint",Color(tint))
		mat.set_shader_parameter("lit",float(tint=="ffffff"))
		mat.set_shader_parameter("metal",0. if tint in ["702f37","6f9e9f"] else 1.)
		_materials[tint]=mat
	node.material_override=_materials[tint]
	parent.add_child(node)
	return node

func _box(parent:Node3D,at:Vector3,dims:Vector3,tint:String,angle:=0.) -> void:
	var mesh:=BoxMesh.new()
	mesh.size=dims
	_part(parent,mesh,at,tint,angle)

func _hub(parent:Node3D,at:Vector3,r:float,depth:float,tint:String) -> void:
	var mesh:=CylinderMesh.new()
	mesh.radial_segments=24
	mesh.rings=1
	mesh.height=depth
	mesh.top_radius=r
	mesh.bottom_radius=r
	_part(parent,mesh,at,tint).rotation.x=PI*.5

func _ring(parent:Node3D,at:Vector3,r:float,tint:String) -> void:
	var mesh:=TorusMesh.new()
	mesh.outer_radius=r
	mesh.inner_radius=r-3.
	mesh.rings=36
	mesh.ring_segments=8
	_part(parent,mesh,at,tint).rotation.x=PI*.5

func _build(shape:String) -> void:
	for old in get_children():
		remove_child(old)
		old.free()
	_aux.clear()
	for offset in [-1,1]:
		var bar:=Node3D.new()
		add_child(bar)
		bar.position=Vector3(offset*Puzzles.GAP,69,6)
		_hub(bar,Vector3(0,0,6),6,7,LIP)
		_box(bar,Vector3(7,-3.5,14),Vector3(17,4,4),BRASS,-.48)
		_hub(bar,CRANK,4,9,RUST)
		_aux.append(bar)
	_pivot=Node3D.new()
	add_child(_pivot)
	_pivot.position=Vector3(0,70,6)
	_angle=PI*.65
	for side in [-1,1]:
		_box(self,Vector3(32*side,38,-3),Vector3(6,76,9),IRON)
		_box(self,Vector3(32*side,4,0),Vector3(19,5,12),BELT)
		_box(self,Vector3(32*side,7,0),Vector3(17,2,14),LIP)
		for y in [14,69]: _hub(self,Vector3(32*side,y,2),2,3,BRASS)
	_box(self,Vector3(0,49,-6),Vector3(68,40,9),IRON)
	_box(self,Vector3(0,77,-3),Vector3(79,5,12),LIP)
	for side in [-1,1]:
		_box(self,Vector3(29*side,48,2),Vector3(1.6,37,2),BELT)
		for y in [33,61,75]:
			_hub(self,Vector3(29*side,y,4),1.45,2,LIP)
		_box(self,Vector3(23*side,25,-4),Vector3(3,30,6),IRON,-.74*side)
	for j in 4:
		_box(self,Vector3(-19+j*12,30,0),Vector3(10,2,2),BELT)
	_box(self,Vector3(0,15,0),Vector3(70,5,8),IRON)
	match shape:
		"valve":
			_box(self,Vector3(-45,58,-5),Vector3(116,15,15),IRON)
			for x in [-89,-82,-61]: _box(self,Vector3(x,58,-4),Vector3(4,20,20),LIP)
			_ring(_pivot,Vector3.ZERO,27,RUST)
			for j in 3: _box(_pivot,Vector3.ZERO,Vector3(49,3,3),RUST,j*PI/3.)
		"roller":
			_box(self,Vector3(0,48,-12),Vector3(50,83,1),"6f9e9f")
			for y in [14,84]:
				_box(self,Vector3(0,y,-7),Vector3(56,5,5),BRASS)
			_hub(_pivot,Vector3.ZERO,29,10,BELT)
			_ring(_pivot,Vector3(0,0,6),30,LIP)
			for j in 6:
				var p:=Vector2.from_angle(j*TAU/6.)*18.
				_hub(_pivot,Vector3(p.x,p.y,6),6,2,IRON)
		"block","curtain":
			var theater:=shape=="curtain"
			for side in [-1,1]:
				_box(self,Vector3(side*52,65,-11),Vector3(5,130,7),IRON)
				if theater:
					for i in 5: _box(self,Vector3(side*(47+i*7),74,-9+i%2*3),Vector3(8,105-i*6,4),"702f37",side*.09)
			_box(self,Vector3(0,128,-10),Vector3(121,8,9),BRASS if theater else IRON)
			for x in [-18,18]:
				_box(self,Vector3(x,91,-4),Vector3(2,63,2),BRASS)
				_hub(self,Vector3(x,118,-3),7,7,LIP)
			_hub(_pivot,Vector3.ZERO,23,9,IRON)
			_ring(_pivot,Vector3(0,0,5),19,BRASS)
		"signal":
			_angle=-PI*.31
			_pivot.position.y=87
			_box(self,Vector3(0,60,-4),Vector3(10,120,10),IRON)
			_box(_pivot,Vector3(29,0,0),Vector3(82,14,5),RUST)
			for x in [9,58]: _box(_pivot,Vector3(x,0,3),Vector3(8,13,1),"ddd1aa")
			_box(_pivot,Vector3(0,-20,1),Vector3(3,47,3),LIP)
		"dish":
			_angle=-1.17
			_pivot.position.y=69
			var bell:=CylinderMesh.new()
			bell.top_radius=31.
			bell.bottom_radius=7.
			bell.height=58.
			_part(_pivot,bell,Vector3(0,20,0),IRON).rotation.z=-.46
			_ring(_pivot,Vector3(0,0,6),18,BRASS)
	_hub(_pivot,Vector3(0,0,8),8,8,LIP)
	_hub(_pivot,Vector3(0,0,13),4,4,BELT)
	_box(_pivot,Vector3(7,-3.5,14),Vector3(17,4,4),BRASS,-.54)
	_hub(_pivot,CRANK,3,9,RUST)
	_box(self,Vector3(-27,95,0),Vector3(4,36,4),IRON)
	_hub(self,Vector3(-27,108,4),6,10,BELT)
	_hub(self,Vector3(-27,108,10),3.6,3,"ffffff")

# 手直接追三维曲柄轴心。松开后可以立即行走，不把走动中的肩膀拉回去。
func restore(model) -> void:
	_hand.restore(model)

func pull(m,id:String) -> void:
	if not visible: return
	_origin=m.player.position.x
	_grasp_side=0
	_time=m.phase
	_active=_pivot if id=="road_work" else _aux[0 if id=="work_west" else 1]

func hold(m) -> void:
	grip_error=-1.
	var k=m.building.keeper
	var age:float=m.phase-_time
	if not visible or not _active or ThemeArt.reduced or age<0. or age>=.76: return
	if m.stair or m.player._phase!="idle" or k.station or m.s.run.shaken>0.: return
	var row:Dictionary=m.street.trail_stage.machine
	if absf(m.player.position.x-_origin)>2. or m.s.level!=row.level: return
	var grip:=smoothstep(0.,.18,age)*(1.-smoothstep(.53,.76,age))
	var target:Vector3=k.to_local(_active.to_global(CRANK))/k.UNIT
	var side:=1 if _hand._where(k,k.joints.Arm1).distance_squared_to(target)<_hand._where(k,k.joints["Arm-1"]).distance_squared_to(target) else -1
	if _grasp_side==0: _grasp_side=side
	side=_grasp_side
	_hand.facing=k.direction
	_hand.t=.56
	for joint:Node3D in k.joints.values(): _hand.saved[joint]=joint.transform
	_hand._grip(k,side,target,grip)
	var fingers:Vector2=k.grasp
	fingers[0 if side>0 else 1]=grip
	k.complexion.set_shader_parameter("grip",fingers)
	if grip>.999:
		grip_error=target.distance_to(_hand.grip_points[side])*k.UNIT*k.global_basis.y.length()/m.building.UNIT

func sync(m) -> void:
	var stage=m.street.trail_stage
	var row:Dictionary=stage.machine
	visible=m.street.visible and stage.visible and stage.avenue.visible and not row.is_empty()
	if not visible:
		_key=""
		return
	var id:String=row.key+str(row.id)
	if id!=_key:
		if _stage!=row.shape:
			_build(row.shape)
			_stage=row.shape
		_key=id
		_active=null
		_done=row.done
		_time=m.phase-1.
	if row.done!=_done:
		_time=m.phase
		_done=row.done
	var t:=1. if ThemeArt.reduced else smoothstep(.18,.53,m.phase-_time)
	var stroke:=0. if ThemeArt.reduced else sin(PI*t)
	for bar in _aux:
		bar.visible=Puzzles.at(row) and (row.ready or row.done)
		bar.rotation.z=1.75*stroke if bar==_active else 0.
	_pivot.rotation.z=_angle*t if _done else (1.4*stroke if _active==_pivot else 0.)
	if row.broken:
		_pivot.rotation.z=-2.5
		_pivot.rotation.x=-.5
	else: _pivot.rotation.x=0.
	var b=m.building
	var foot:=Vector2(row.x,765.-150.*row.level)
	var p:Vector3=b.point(foot.x,foot.y,0.)
	# 沿相机到地脚的射线后退，机座在移动和缩放时仍与落影对齐。
	position=p+(p-b.camera.position)*(27./b.FOCAL)
	scale=Vector3.ONE*b.UNIT
	var source:Vector3=b.point(foot.x-27.,foot.y-108.,12.)
	var lamp:Vector3=b.camera.to_local(source)
	var hue:Color=Color("da6036") if row.broken else stage.lights[0].tint
	for mat in _materials.values():
		mat.set_shader_parameter("ambient",Vector3(stage.scheme.ambient.r,stage.scheme.ambient.g,stage.scheme.ambient.b))
		mat.set_shader_parameter("lamp",lamp)
		mat.set_shader_parameter("key",Vector3(hue.r,hue.g,hue.b)*stage.scheme.light)
