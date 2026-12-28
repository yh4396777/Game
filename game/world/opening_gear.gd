extends RefCounted
## 柜上的背包与肩上的背包共用衣料、方向和拎环原点。动作仅负责两处之间的交接。
const Fittings=preload("res://world/keeper_fittings.gd")
const Props=preload("res://world/hand_props.gd")
const Seams=preload("res://world/keeper_seams.gd")
const SPAN={"bag":1.55,"mobile":1.35}
const LEATHER=Color(.19,.091,.046)
const PIPING=Color(.38,.235,.12)
const BACK=Vector3(64,114,0)
const HANGER=Vector2(430,383)
const SHELF=Vector2(318,378)
var bag:Node3D
var mobile:Node3D
var fixtures:Node3D
var signal_glow:Sprite3D
var screen_material:StandardMaterial3D
var grip=preload("res://world/station_pose.gd").new()
static var harness:ArrayMesh
static var binding:ArrayMesh

# The loaded canvas sways around the carry handle. Buckles and straps bear
# against the jacket and stay with the spine while the bag swings beneath.
class WornPack extends Node3D:
	var straps:MeshInstance3D

	func _notification(what:int)->void:
		if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED and straps:
			straps.rotation.z=-rotation.z

static func _band(parts:Array,a:Vector3,b:Vector3,r:float,tint:Color)->void:
	parts.append([(a+b)*.5,a.direction_to(b),a.distance_to(b)+.9,r,tint])

static func pack(k,worn:bool)->Node3D:
	var body:=WornPack.new()
	body.name="CanvasPack"
	if k.Profile.field(k):
		k.Profile.Field.fit(k,body,worn)
		if worn:
			body.straps=body.get_node("Straps")
			body.set_notify_local_transform(true)
		return body
	var canvas:MeshInstance3D=k.satchel.get_child(0).duplicate()
	body.add_child(canvas)
	canvas.position=Vector3(-5,-16,-2)
	canvas.scale=Vector3(1.16,1.85,2.32)
	if not binding:
		var seams:=SurfaceTool.new()
		seams.begin(Mesh.PRIMITIVE_TRIANGLES)
		_binding(seams,0)
		_binding(seams,1)
		_binding(seams,-1)
		seams.index()
		binding=seams.commit()
	var trim:=MeshInstance3D.new()
	trim.name="CarryLoop"
	trim.material_override=k.surface
	trim.mesh=binding
	body.add_child(trim)
	if worn:
		if not harness:
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_strap(st,1.)
			_strap(st,-1.)
			st.index()
			harness=st.commit()
		body.straps=MeshInstance3D.new()
		body.straps.name="Straps"
		body.straps.mesh=harness
		body.straps.material_override=k.surface
		body.add_child(body.straps)
		body.set_notify_local_transform(true)
	return body

# The top grip passes through the local origin in both the shelf and hand
# poses. Side wraps follow the canvas, starting and ending inside the gusset.
static func _binding(st:SurfaceTool,side:int)->void:
	var loop:=side==0
	var path:=[Vector2(-20,-27),Vector2(-19,-14),Vector2(-17.8,-7),Vector2(-15.4,-3),
		Vector2(-11,-.8),Vector2(0,0),Vector2(11,-.8),Vector2(15.4,-3),
		Vector2(17.8,-7),Vector2(19,-14),Vector2(20,-27)]
	if not loop:
		path=[Vector2(6,-18),Vector2(15,-17.8),Vector2(21.7,-21.8),Vector2(25,-28),
			Vector2(28.6,-36),Vector2(28.9,-44),Vector2(29.8,-54),Vector2(30.5,-63),
			Vector2(31.3,-77),Vector2(30,-86),Vector2(23,-91)]
	var curve:=PackedVector3Array()
	for i in 41:
		var j:=mini(i>>2,9)
		var start:Vector2=path[j]
		var v:=start.cubic_interpolate(path[j+1],path[maxi(0,j-1)],path[mini(j+2,10)],i*.25-j)
		curve.append(Vector3(0,v.y,v.x) if loop else Vector3(v.x,v.y,16.5*side))
	var across:=Vector3.RIGHT if loop else Vector3.BACK
	var face:=1. if loop else -1.
	var rows:=[]
	for i in curve.size():
		var tangent:=curve[maxi(0,i-1)].direction_to(curve[mini(40,i+1)])
		var out:=tangent.cross(across)*face
		var row:=[]
		for j in 20:
			var a:=j*TAU/20.
			var x:=signf(cos(a))*pow(absf(cos(a)),.74)
			var y:=signf(sin(a))*pow(absf(sin(a)),.74)
			var p:Vector3=curve[i]+across*x*(3.97 if loop else 4.7)+out*y*(3.18 if loop else 2.)
			var scuff:=.32+.19*y+.05*sin(.68*i+a)
			var color:=LEATHER.lerp(PIPING,scuff*.48)*(.56+.56*scuff)
			color.a=0.
			row.append([p,color,Vector2(4,scuff),Vector2(-1,0)])
		rows.append(row)
	var normals:=Seams.sew(st,rows,face,true)
	for track in [2,8]:
		Seams.stitch(st,rows,normals,track,Color(.26,.155,.082),2.11)
	if not loop:
		Seams.snap(st,rows[28][5][0],normals[28*20+5],3.2)
		Seams.snap(st,Vector3(2,-58,40.4*side),Vector3.BACK*side,5.84)

# Both ends are buried inside the canvas, even at the narrow lower gusset.
# The second vector guides the leather face from shoulder to chest to flank.
static func _strap(st:SurfaceTool,side:float)->void:
	var guide:=[
		[Vector3(63,84,21),Vector3(.7,.7,.16)],
		[Vector3(46,94,24),Vector3(.7,.7,.19)],
		[Vector3(30,109,27),Vector3(.61,.85,.22)],
		[Vector3(15,117.6,30),Vector3(.29,1,.23)],
		[Vector3(0,119.4,33),Vector3(0,1,.26)],
		[Vector3(-16,118.,33),Vector3(-.32,1,.29)],
		[Vector3(-29,112,32),Vector3(-.65,.78,.52)],
		[Vector3(-39,103,30),Vector3(-.83,.64,.49)],
		[Vector3(-42.4,94,29),Vector3(-1,.30,.41)],
		[Vector3(-44,82,29),Vector3(-1,.1,.37)],
		[Vector3(-44,69,28),Vector3(-1,0,.32)],
		[Vector3(-43,54,29),Vector3(-1,0,.37)],
		[Vector3(-37,44,32),Vector3(-.92,0,.6)],
		[Vector3(-30,37,37),Vector3(-.71,0,.83)],
		[Vector3(-20,33,44),Vector3(-.46,0,1)],
		[Vector3(-5,30,49),Vector3(-.1,0,1)],
		[Vector3(10,29,47),Vector3(.27,0,1)],
		[Vector3(25,28,41),Vector3(.59,0,.87)],
		[Vector3(44,28,32),Vector3(.62,0,.8)],
		[Vector3(67,30,22),Vector3(.69,0,.8)]]
	var curve:Array[Vector3]=[]
	var faces:Array[Vector3]=[]
	for i in guide.size()-1:
		var a:Array=guide[maxi(i-1,0)]
		var b:Array=guide[i]
		var c:Array=guide[i+1]
		var d:Array=guide[mini(i+2,guide.size()-1)]
		for j in 5:
			for k in 2:
				var start:Vector3=b[k]
				var v:=start.cubic_interpolate(c[k],a[k],d[k],j/5.)
				if k==0: curve.append(v)
				else: faces.append(v)
	curve.append(guide.back()[0])
	faces.append(guide.back()[1])
	# Folded piping, recessed stitching channel and a softly crowned hide face.
	var profile:=[[-5.62,-.18,.54],[-5.63,.63,.65],[-5.5,1.15,.68],[-5.21,1.45,.89],
		[-4.86,1.52,.98],[-4.5,1.45,.76],[-4.13,1.26,.39],[-3.79,1.43,.62],
		[-3.42,1.52,.83],[-2.55,1.64,.80],[-1.21,1.735,.76],[0.,1.77,.75]]
	for j in range(10,-1,-1):
		profile.append([-profile[j][0],profile[j][1],profile[j][2]])
	profile.append_array([[5.48,-.91,.48],[5.,-1.29,.44],[3.8,-1.47,.41],
		[0.,-1.55,.49],[-3.8,-1.47,.41],[-5.,-1.29,.44],[-5.48,-.91,.48]])
	var rows:=[]
	for i in curve.size():
		var tangent:=curve[maxi(i-1,0)].direction_to(curve[mini(i+1,curve.size()-1)])
		var across:=faces[i].cross(tangent).normalized()
		var out:=tangent.cross(across)
		var row:=[]
		for edge in profile:
			var crease:=.125*sin(.28*curve[i].y+.23*curve[i].x+.41*edge[0])
			var p:Vector3=curve[i]+across*edge[0]+out*(edge[1]+crease)
			p.z*=side
			var rub:=.06*sin(.31*p.y+.17*p.z)+.04*sin(.23*p.x+.87*p.z)
			var tint:Color=LEATHER*(edge[2]+rub)*.76
			tint.a=0.
			row.append([p-BACK,tint,Vector2(4,edge[2]*.58+rub),Vector2(-1,0)])
		rows.append(row)
	var normals:=Seams.sew(st,rows,-side,true)
	Seams.stitch(st,rows,normals,6,Color(.28,.158,.069),2.22)
	Seams.stitch(st,rows,normals,16,Color(.28,.158,.069),2.22)
	Seams.snap(st,rows[50][11][0],normals[50*profile.size()+11],3.28)

func _handset(k,m)->Node3D:
	var body:=Node3D.new()
	body.name="Handset"
	var pieces:=[[Vector3.ZERO,Vector3(24,44,7),Props.DARK],
		[Vector3(0,0,3),Vector3(21,42,3),Props.STEEL],
		[Vector3(0,0,4),Vector3(20,39,3),Props.DARK],
		[Vector3(0,17,6),Vector3(7,1.6,1),Props.PAPER],
		[Vector3(0,-16,6),Vector3(5,2,1),Props.BRASS]]
	Props._boxes(body,k,pieces)
	var screen:=MeshInstance3D.new()
	var glass:=BoxMesh.new()
	glass.size=Vector3(18,26,1)
	screen_material=StandardMaterial3D.new()
	screen_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.material=screen_material
	screen.mesh=glass
	screen.position=Vector3(0,1,6)
	body.add_child(screen)
	var lines:=[]
	for side in [-1.,1.]:
		_band(lines,Vector3(0,0,7),Vector3(7*side,5,7),.97,Props.ENAMEL)
		_band(lines,Vector3(7*side,5,7),Vector3(7*side,-4,7),.97,Props.ENAMEL)
		_band(lines,Vector3(-7,side*4.5+.5,7),Vector3(7,side*4.5+.5,7),.97,Props.ENAMEL)
	Fittings._piece(body,k,lines)
	signal_glow=Sprite3D.new()
	signal_glow.texture=m._pool([Color("92ffe2ac"),Color("7fe1d336"),Color("78d5c000")])
	signal_glow.pixel_size=.32
	signal_glow.position.z=8.
	body.add_child(signal_glow)
	return body

func _fixtures(b,k)->void:
	fixtures=Node3D.new()
	b.view.add_child(fixtures)
	fixtures.position=b.point(SHELF.x,SHELF.y,0)
	fixtures.scale=Vector3.ONE*b.UNIT
	var peg:=Vector3(HANGER.x-SHELF.x,SHELF.y-HANGER.y,-1.)
	Props._boxes(fixtures,k,[
		[Vector3(0,-5.9,1),Vector3(9,1.4,4),Props.DARK],
		[Vector3(0,-5,2.4),Vector3(8,.7,.7),Props.STEEL],
		[Vector3(-23,-13,-1),Vector3(6,8,2),Props.STEEL],
		[peg+Vector3.UP*2.,Vector3(4,7,1),Props.DARK]])
	var parts:=[[Vector3(-23,-13,1),Vector3.BACK,3.,1.9,Props.DARK],
		[peg+Vector3.UP*4.,Vector3.BACK,2.,.9,Props.BRASS],
		[peg+Vector3.DOWN,Vector3.BACK,5.,.8,Props.BRASS],
		[peg+Vector3.BACK*2.,Vector3.UP,3.,.8,Props.BRASS]]
	var lead:=[Vector3(-3,-6,2),Vector3(-6,-8,2),Vector3(-8,-16,2),Vector3(-11,-20,2),
		Vector3(-15,-21,2),Vector3(-19,-20,2),Vector3(-22,-17,2),Vector3(-23,-13,2)]
	for i in lead.size()-1:
		_band(parts,lead[i],lead[i+1],.51,Props.DARK)
	Fittings._piece(fixtures,k,parts)

func restore(k)->void:
	if grip.saved: grip.restore(k)
	grip.contact=false

func apply(b,m,scene:String,t:float)->void:
	var k=b.keeper
	var intro:bool=m.s.flow.stage=="intro" and not m.s.away()
	if intro and not bag:
		bag=pack(k,false)
		mobile=_handset(k,m)
		_fixtures(b,k)
		b.view.add_child(bag)
		b.view.add_child(mobile)
	if not bag: return
	fixtures.visible=intro
	var lifting:=scene=="bag" and t<1.19
	var reading:=scene=="mobile" and t<1.09
	bag.visible=intro and (lifting or not m.s.flow.flags.has("bag"))
	mobile.visible=intro and (reading or not m.s.flow.flags.has("mobile"))
	if not intro: return
	var scale:float=108.*b.UNIT/461.
	if bag.visible: bag.transform=Transform3D(Basis(Vector3.UP,-1.13).scaled(Vector3.ONE*scale),b.point(HANGER.x,HANGER.y,0))
	if mobile.visible:
		mobile.transform=Transform3D(Basis(Vector3.RIGHT,-.22).scaled(Vector3.ONE*scale),b.point(SHELF.x,SHELF.y,0))
		var lit:=smoothstep(1.67,1.92,t) if scene=="intro" else 1.
		var pulse:float=0. if m.T.reduced or reading else .18*sin(m.phase*3.)
		signal_glow.modulate.a=lit*(.57+pulse)
		screen_material.albedo_color=Color("163030").lerp(Color("affbed"),lit)
	if scene not in SPAN: return
	var phone:=scene=="mobile"
	var release:=1.09 if phone else 1.19
	var reach:=smoothstep(.06,.41,t)*(1.-smoothstep(release,SPAN[scene],t))
	var side:=1 if phone else -1
	grip.facing=-side
	grip.t=lerpf(.24,.55,smoothstep(.30,.48,t))+.36*smoothstep(release-.06,release+.13,t)
	grip.contact=t>=.41 and t<=release
	grip.pixel=scale/b.UNIT
	grip.error_px=0.
	for joint:Node3D in k.joints.values(): grip.saved[joint]=joint.transform
	var goal:Vector3
	if phone:
		var lift:=smoothstep(.43,.74,t)
		var pocket:=smoothstep(.88,1.09,t)
		goal=mobile.global_position.lerp(k.spine.to_global(Vector3(-112,94,38)),lift)
		goal=goal.lerp(k.spine.to_global(Vector3(-46,43,31)),pocket)
		mobile.global_position=goal
		mobile.rotation=Vector3(-.22-.32*lift,1.1*lift,-.19*lift-.36*pocket)
		k.head.rotation.z+=.14*reach
	else:
		if k.rucksack: k.rucksack.visible=not lifting
		k.satchel.visible=not lifting
		var swing:=smoothstep(.43,1.19,t)
		var arc:=sin(PI*swing)
		var end:Transform3D=k.spine.global_transform*Transform3D(Basis.IDENTITY,BACK)
		# 拉向身前，再从近肩绕到背后；包身的转动稍迟于拎环。
		bag.global_transform=bag.global_transform.interpolate_with(end,smoothstep(.52,1.19,t))
		goal=b.point(HANGER.x,HANGER.y,0).lerp(end.origin,swing)+Vector3(.04,.092,.31)*arc
		bag.global_position=goal
		bag.rotate_object_local(Vector3.BACK,-.29*arc)
		k.head.rotation.z-=.09*arc
		k.joints.Arm1.rotation.z-=.54*arc
		k.joints.Sleeve1.rotation.z-=.64*arc
	grip._grip(k,side,k.to_local(goal)/k.UNIT,reach)
	var hands:Vector2=k.grasp
	hands[0 if side>0 else 1]=lerpf(.19,.94,smoothstep(.31,.43,grip.t)*(1.-smoothstep(.68,.80,grip.t)))
	k.complexion.set_shader_parameter("grip",hands)
