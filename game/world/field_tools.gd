extends RefCounted
## 右义臂负重，左手持灯。局部 -X 为角色正前，+Y 为上。
const Gear=preload("res://pack/field_gear.gd")
const Fittings=preload("res://world/keeper_fittings.gd")
const IRON:=Color(.19,.23,.245,0.)
const STEEL:=Color(.54,.56,.53,0.)
const GUM:=Color(.052,.051,.045,0.)
const COPPER:=Color(.54,.31,.12,0.)
const RED:=Color(.55,.089,.045,0.)
var kind:=""
var tune:=""
var lamp:=false
var beat:=""
var seconds:=0.

func observe(s) -> void:
	kind=""
	tune=""
	beat=""
	lamp=false
	if not s.away() or not s.run.active(s): return
	var held:Dictionary=s.inv.items.get(s.inv.held,{})
	lamp=held.get("kind") in ["flashlight","lamp_oil"] and held.get("loc")=="bag"
	var it:=Gear.worn(s.inv,"武器")
	if Gear.left(it)>0: kind=it.get("kind","")
	beat=s.run.encounter.cycle
	seconds=s.run.encounter.time
	# 即使最后一点耐久在起手时扣完，也要先演完这次动作。
	if beat=="shot": kind="slug_pistol"
	if beat=="chop": kind="fire_axe"
	if kind!="" and it.get("kind")==kind: tune=it.tune

func use(m,phase:String,lean:float) -> String:
	if m.role!="" or m.station or m.speaking or m.examining or m.transit!="" or m.impact>.01 or lean>0.: return ""
	if phase not in ["walk","idle","pulse"] or beat in ["carry","reply","echo"]: return ""
	return kind

# 返回上臂、前臂和道具相对水平面的目标角。以遭遇时钟驱动，读档后延续同一拍。
func pose(swing:float) -> Vector3:
	if kind=="fire_axe":
		var low:=Vector3(-.28+.07*swing,-.77,1.03+.08*swing)
		if beat!="chop": return low
		var lift:=smoothstep(0.,.19,seconds)
		var cut:=smoothstep(.19,.356,seconds)
		var follow:=smoothstep(.356,.47,seconds)
		var back:=smoothstep(.46,.76,seconds)
		var raised:=low.lerp(Vector3(-1.32,-1.43,-.72),lift)
		var contact:=raised.lerp(Vector3(-1.36,-.26,1.39),cut)
		return contact.lerp(Vector3(-.91,-.29,1.86),follow).lerp(low,back)
	var rest:=Vector3(-.18+.075*swing,-.72,.81+.06*swing)
	if beat=="hit":
		var bash:=smoothstep(.012,.158,seconds)*(1.-smoothstep(.2,.43,seconds))
		return rest.lerp(Vector3(-1.15,-.24,.58),bash)
	if beat!="shot": return rest
	var aim:=smoothstep(0.,.092,seconds)*(1.-smoothstep(.25,.62,seconds))
	var recoil:=smoothstep(.12,.156,seconds)*(1.-smoothstep(.16,.26,seconds))
	return rest.lerp(Vector3(-1.35+.13*recoil,-.25-.27*recoil,-.15*recoil),aim)

static func build(m,body:Node3D,tool:String) -> Array:
	var rods:=[]
	var boxes:=[]
	if tool=="fire_axe":
		var extra:=28 if m.tools.tune=="haft" else 0
		rods.append([Vector3(0,39+extra*.5,0),Vector3.UP,140+extra,5.5,Color(.41,.20,.076,0.)])
		for y in [-29,-24,-19,17,22,27,76+extra,81+extra]:
			rods.append([Vector3(0,y,0),Vector3.UP,3,6,GUM if y<35 else RED])
		if extra: rods.append([Vector3(0,72,0),Vector3.UP,15,6.5,COPPER])
		if m.tools.tune=="wrap":
			for i in 8: rods.append([Vector3(0,32+i*5,0),Vector3.UP,5,7,STEEL if i%3 else GUM])
		rods.append([Vector3(0,93+extra,0),Vector3.UP,22,8,RED])
		# 斧刃由厚背过渡到亮钢刃口。两侧各一圈斜面。
		var mesh:=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		mesh.set_uv(Vector2(-1.,0.))
		var rings:=[[23.,101.,94.,1.],[6.,105.,86.,8.],[-10.,105.,85.,7.],[-33.,109.,74.,3.5],[-40.,109.,73.,.8]]
		for i in rings.size():
			var r:Array=rings[i]
			var ring:=[Vector3(r[0],r[1],r[3]),Vector3(r[0],r[2],r[3]),Vector3(r[0],r[2],-r[3]),Vector3(r[0],r[1],-r[3])]
			mesh.set_color(STEEL if i==4 or i==1 else RED)
			if i==0 or i==4:
				for j in [0,1,2,2,3,0]: mesh.add_vertex(ring[j])
			if i:
				var last:Array=rings[i-1]
				for j in 4:
					for n in [j,j+1,j+5,j,j+5,j+4]:
						var p:Vector3=ring[n%4]
						if n<4: p=Vector3(last[0],last[1] if n%4 in [0,3] else last[2],signf(p.z)*last[3])
						mesh.add_vertex(p)
		mesh.generate_normals()
		var blade:=MeshInstance3D.new()
		blade.position.y=extra
		blade.mesh=mesh.commit()
		blade.material_override=m.surface
		body.add_child(blade)
	else:
		boxes.append([Vector3.ZERO,Vector3(13,36,11),GUM])
		boxes.append([Vector3(-16,21,0),Vector3(59,14,13),IRON])
		boxes.append([Vector3(-20,28,0),Vector3(50,2,10),STEEL])
		boxes.append([Vector3(-40,31,0),Vector3(3,4,3),COPPER])
		boxes.append([Vector3(-12,5,0),Vector3(15,2,4),COPPER])
		boxes.append([Vector3(-19,10,0),Vector3(2,10,4),COPPER])
		for x in [2,6,10]: boxes.append([Vector3(x,22,0),Vector3(1.5,10,14),GUM])
		for row in [-14,-7,0,7]: boxes.append([Vector3(0,row,0),Vector3(14,2,12),COPPER])
		rods.append([Vector3(-47,22,0),Vector3.RIGHT,5,5.8,GUM])
		rods.append([Vector3(-33,12,0),Vector3.RIGHT,24,4,COPPER])
		if m.tools.tune=="sight":
			boxes.append([Vector3(-14,32,0),Vector3(22,8,6),IRON])
			rods.append([Vector3(-14,39,0),Vector3.RIGHT,40,5,GUM])
			for x in [-31,3]: rods.append([Vector3(x,39,0),Vector3.RIGHT,7,6.8,COPPER])
		if m.tools.tune=="brace":
			boxes.append([Vector3(26,19,0),Vector3(37,8,10),COPPER])
			boxes.append([Vector3(46,14,0),Vector3(9,24,13),GUM])
	Fittings._piece(body,m,rods)
	return boxes
