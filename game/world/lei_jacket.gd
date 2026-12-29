extends RefCounted
## 老雷的旧押车夹克。所有裁片在脊柱关节的局部坐标里，前襟朝 -X。
const Sew=preload("res://world/keeper_seams.gd")
const Collar=preload("res://world/keeper_collar.gd")
const OXBLOOD:=Color(.30,.052,.064,0.)
const INK:=Color(.072,.028,.031,0.)
const THREAD:=Color(.49,.235,.116,0.)
static var _cut:ArrayMesh
static var _shoulders:={}

# 抬臂时袖山绕着背带压住的内侧折起，搭片、车线和铜扣一起走。
class Shoulder extends MeshInstance3D:
	var arm:Node3D
	var side:float
	var _last:=0.

	func _process(_delta:float)->void:
		var angle:=arm.rotation.z
		var pull:=smoothstep(.36,1.74,absf(angle))*signf(angle)
		if is_equal_approx(_last,pull): return
		_last=pull
		var pivot:=Vector3(0,115.,33.*side)
		var lift:=Basis(Vector3.RIGHT,-side*.49*absf(pull))*Basis(Vector3.BACK,.41*pull)
		transform=Transform3D(lift,pivot-lift*pivot)

static func fit(m) -> void:
	# 仅换原有的领片、驳头和肩搭片。仍用角色的皮革材质，跟随窗光和雨水。
	var panel:MeshInstance3D=m.spine.get_node("Layers")
	if panel.mesh==_cut: return
	if not _cut:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Collar._rib(st)
		_stand(st)
		_yoke(st,m.spine.get_node("Panel1").mesh)
		for side:float in [-1.,1.]:
			_front(st,side)
			var shoulder:=SurfaceTool.new()
			shoulder.begin(Mesh.PRIMITIVE_TRIANGLES)
			_sleeve_cap(shoulder,side)
			_epaulet(shoulder,side)
			shoulder.index()
			_shoulders[side]=shoulder.commit()
		st.index()
		_cut=st.commit()
	panel.mesh=_cut
	for side:float in [-1.,1.]:
		var sleeve:=Shoulder.new()
		sleeve.name="Shoulder"+str(int(side))
		sleeve.arm=m.joints["Arm"+str(int(side))]
		sleeve.side=side
		sleeve.mesh=_shoulders[side]
		sleeve.material_override=panel.material_override
		panel.add_child(sleeve)

static func _hide(p:Vector3,dye:Color,wear:float,inside:=false)->Array:
	dye.a=0.
	return [p,dye,Vector2(2 if inside else 1,wear),Vector2(-1.,-1.)]

# 从下巴前的领尖，到耳后再到颈背中缝。上沿比下沿向外翻，给低头和转脸留量。
const NECK:=[
	[Vector3(-37.5,123.5,10.9), Vector3(-34.5,107.,14.8)],
	[Vector3(-36.4,124.2,14.6), Vector3(-34.5,107.,17.4)],
	[Vector3(-31.5,126.2,20.), Vector3(-31.,108.,22.)],
	[Vector3(-22.5,130.4,24.), Vector3(-23.,109.,26.2)],
	[Vector3(-10.,136.7,26.4), Vector3(-11.,110.,28.5)],
	[Vector3(3.5,142.7,26.8), Vector3(3.,109.,29.)],
	[Vector3(17.,147.1,24.), Vector3(16.,108.,26.5)],
	[Vector3(27.,149.,18.5), Vector3(26.,107.,20.5)],
	[Vector3(33.,149.3,9.), Vector3(31.7,106.,10.)],
	[Vector3(34.,149.4,0.), Vector3(33.,106.,0.)]]
# 横截面依次为底部翻褶、外侧折痕、车线槽、卷边、旧绒布内衬。
const STAND:=[
	[0.,-.35,.37,.12],[.14,.8,.51,.20],[.21,1.21,.83,.37],[.26,.48,.63,.19],
	[.30,-.95,.25,.09],[.37,-.65,.39,.18],[.55,.65,1.04,.39],[.76,.83,1.07,.43],
	[.87,.8,1.11,.42],[.91,.65,.59,.16],[.94,1.,1.2,.56],[.977,1.2,1.32,.62],
	[.996,.88,.97,.46],[1.,.25,.72,.25],[.993,-.56,.55,.17],[.967,-1.,.37,.09],
	[.87,-1.2,.31,.1],[.56,-1.75,.29,.09],[.21,-2.7,.21,.04],[0.,-3.,.17,.03]]

static func _stand(st:SurfaceTool)->void:
	var top:=PackedVector3Array()
	var foot:=PackedVector3Array()
	var guide:=NECK.duplicate()
	for i in range(NECK.size()-2,-1,-1):
		var flip:=Vector3(1,1,-1)
		guide.append([NECK[i][0]*flip,NECK[i][1]*flip])
	for i in guide.size()-1:
		var a:Array=guide[maxi(0,i-1)]
		var b:Array=guide[i]
		var c:Array=guide[i+1]
		var d:Array=guide[mini(guide.size()-1,i+2)]
		for j in 4:
			top.append(b[0].cubic_interpolate(c[0],a[0],d[0],j*.25))
			foot.append(b[1].cubic_interpolate(c[1],a[1],d[1],j*.25))
	top.append(guide[-1][0])
	foot.append(guide[-1][1])
	var rows:=[]
	for i in top.size():
		var row:=[]
		var along:=top[maxi(0,i-1)].direction_to(top[mini(i+1,top.size()-1)])
		var out:=along.cross(top[i]-foot[i]).normalized()
		var join:=exp(-.23*pow(i-(top.size()-1)*.5,2.))
		var roll:=smoothstep(.0,16.,top[i].x+37.5)
		for j in STAND.size():
			var band:Array=STAND[j]
			var h:float=band[0]
			var p:=foot[i].lerp(top[i],h)
			var drift:=sin(p.x*.217+.37*p.z+h*1.5)
			var crease:=sin(PI*h)*(.70*sin(p.x*.31-9.*h)+.25*drift)
			var pull:=sin(PI*h)*smoothstep(.39,.97,sin(p.x*.24-7.*h+.014*p.z))
			var ridge:=smoothstep(.18,.65,h)*(1.-smoothstep(.65,.96,h))
			p+=out*(band[1]+roll*(crease-.58*join-.92*pull))
			var lift:=sin(PI*h)*smoothstep(-30.,-8.,p.x)*(1.-smoothstep(14.,34.,p.x))
			p.y+=roll*(drift*.33+2.7*ridge*sin(p.x*.21+p.z*.17))+3.5*lift
			var fade:float=band[2]*(1.-.48*join+.12*drift-.55*pull+.13*sin(i*2.95+h))
			var dye:=OXBLOOD.lerp(INK,.80 if j>14 else .02)
			row.append(_hide(p,dye*fade,band[3],j>13))
		rows.append(row)
	var n:=Sew.sew(st,rows,-1.,true)
	Sew.stitch(st,rows,n,9,THREAD,1.85)
	_tip(st,rows.front(),1.)
	_tip(st,rows.back(),-1.)

# 领尖的切口包进内衬，正面能看见收口的厚度。
static func _tip(st:SurfaceTool,edge:Array,side:float)->void:
	var rows:=[]
	var k:=19
	var inward:=Vector3(0,0,-side)
	for i in 14:
		var h:float=STAND[i][0]*STAND[14][0]
		while k>15 and h>STAND[k-1][0]: k-=1
		var t:=clampf(inverse_lerp(STAND[k][0],STAND[k-1][0],h),0.,1.)
		var a:Vector3=edge[i][0]
		var b:Vector3=edge[k][0].lerp(edge[k-1][0],t)
		var r:float=clampf(a.distance_to(b)*.35,.09,.47)
		rows.append([edge[i],_hide(a.lerp(b,.20)+inward*r,OXBLOOD,.55),
			_hide(a.lerp(b,.73)+inward*r,OXBLOOD*.36,.14),_hide(b,INK,.06,true)])
	Sew.sew(st,rows,-side)

# 前襟上端藏进领尖。大折痕沿肩窝斜走，外侧留在背带下。
const LAPEL:=[
	[121.,-35.8,12.,16.,4.],[116.,-36.1,12.4,22.,7.],
	[111.,-37.2,13.4,30.,10.],[105.,-41.5,15.,35.,12.],
	[99.,-44.,16.,39.,12.],[93.,-45.7,17.,40.,11.2],
	[89.,-46.3,18.,37.,8.],[83.,-45.,19.,36.,9.],
	[74.,-45.,20.,33.,7.],[56.,-43.6,20.6,28.,4.],
	[42.,-43.7,20.3,25.,3.],[32.,-41.,20.3,22.,1.]]

static func _front(st:SurfaceTool,side:float)->void:
	var rows:=[]
	for i in (LAPEL.size()-1)*2+1:
		var at:=mini(floori(i*.5),LAPEL.size()-2)
		var band:=Collar._interpolate(LAPEL,at,i*.5-at)
		var row:=[]
		for edge in Collar.ROLL:
			var u:float=edge[0]
			var z:float=lerpf(band[2],band[3],u)*side
			var y:float=band[0]-2.5*smoothstep(1.,7.8,edge[1])
			var fold:=sin(PI*u)*(.47*sin(y*.29-.17*z)+.34*sin(y*.49+.11*z))
			var x:float=band[1]+band[4]*u+edge[1]+fold
			var rub:=.09*sin(y*.62-z*.48)+.08*cos(.84*y+z*.61)
			row.append(_hide(Vector3(x,y,z),OXBLOOD*edge[2]*(.88+rub),edge[3]+rub))
		rows.append(row)
	var n:=Sew.sew(st,rows,-side)
	Sew.stitch(st,rows,n,7,THREAD,2.05)
	Sew.snap(st,rows[10][13][0],n[10*Collar.ROLL.size()+13],2.16)
	_zip(st,side,rows)

# 拉链布带压在前襟下，旧铜齿间隔半齿错开，转身时只有受光的边缘发亮。
static func _zip(st:SurfaceTool,side:float,lapel:Array)->void:
	var tape:=[]
	var path:=PackedVector3Array()
	var to_center:=Vector3(0,0,-side)
	var length:=PackedFloat32Array()
	for part:Array in lapel:
		var p:Vector3=part[3][0]+Vector3(.24,0,0)
		length.append(0. if path.is_empty() else length[-1]+path[-1].distance_to(p))
		path.append(p)
		tape.append([_hide(p+.38*Vector3.RIGHT+1.82*to_center,INK,.1,true),
			_hide(p+1.55*to_center,INK,.08,true),_hide(p-to_center,INK,.12,true)])
	Sew.sew(st,tape,-side)
	var k:=1
	var dist:=.95 if side>0. else 2.08
	while dist<length[-1]-.70:
		while dist>length[k]: k+=1
		var along:=path[k-1].direction_to(path[k])
		var p:=path[k-1]+along*(dist-length[k-1])
		var tooth:=[]
		var brass:=Color(.29,.158,.073,0.)*(1.+.22*sin(dist*.9))
		for f:float in [-1.,0.,1.]:
			var u:=p+along*f*.55+Vector3(.31*absf(f),0,0)
			tooth.append([[u+to_center*2.00,brass*.40,Vector2(5,.21),Vector2(-1.,0.)],
				[u+to_center*1.69+Vector3.LEFT*.40,brass,Vector2(5,.33),Vector2(-1.,0.)],
				[u+to_center*.34+Vector3.LEFT*.33,brass*.64,Vector2(5,.20),Vector2(-1.,0.)]])
		Sew.sew(st,tooth,-side)
		dist+=2.26

# 后背拼缝沿肩胛弯到两侧袖窿，循原来衣身上的褶皱走一圈。
static func _yoke(st:SurfaceTool,back:Mesh)->void:
	var surface:=back.generate_triangle_mesh()
	var rows:=[]
	for z in range(-46,47,2):
		var y:=95.-13.*pow(z/46.,2.)+.24*sin(z*.33)
		var row:=[]
		for hem in [[-2.,-.58,.21],[-1.1,.59,.13],[-.65,1.08,.27],[-.14,1.16,.84],
				[.36,.77,.39],[1.,.85,.69],[2.,-.3,.78]]:
			var hit:=surface.intersect_ray(Vector3(60.,y+hem[0],z),Vector3.LEFT)
			if hit.is_empty(): return
			var rise:float=hem[1]-1.35*smoothstep(42.,46.,absf(z))
			row.append(_hide(hit.position+Vector3.RIGHT*rise,OXBLOOD*hem[2],.27))
		rows.append(row)
	var n:=Sew.sew(st,rows,1.)
	Sew.stitch(st,rows,n,4,THREAD*.72,2.05)

# 袖山收进弧形的肩缝。袖子抬起时，袖缝下的余量藏进腋窝。
static func _sleeve_cap(st:SurfaceTool,side:float)->void:
	var rows:=[]
	for i in range(-14,15):
		var u:=i/14.
		var x:=.8+u*23.
		var z:=56.5-16.*u*u+2.2*u
		var y:=109.8-10.*u*u-12.*pow(u,6.)+3.7*u-2.7*smoothstep(.19,.67,-u)
		var row:=[]
		for hem in [[26.,116.2,.66],[32.,116.6,.91],[38.,115.,1.06],[43.,113.6,.92],[49.,111.6,.87],
				[53.,110.8,1.],[55.,110.2,.68],[55.6,110.1,1.12],[56.5,109.8,1.15],
				[57.,109.4,.68],[57.6,108.3,.46],[57.8,106.8,.54],[57.7,104.,.69],[56.,100.,.77],[46.,97.,.52]]:
			var t:=smoothstep(26.,56.5,hem[0]) if hem[1]>107. else 1.
			var p:=Vector3(x,lerpf(hem[1]-.0108*x*x,y+hem[1]-109.8,t),side*lerpf(hem[0],z+hem[0]-56.5,t))
			if hem[1]<107.:
				p.x+=smoothstep(0.,10.,107.-hem[1])*(3.-p.x)*.25
			p.y-=.7*smoothstep(44.,56.,hem[0])*smoothstep(.2,.65,absf(u))
			p.z-=side*5.5*smoothstep(.71,1.,absf(u))
			var rub:=.11*sin(x*.71+.31*p.z)+.09*cos(x*.43-p.z*.71)
			row.append(_hide(p,OXBLOOD*hem[2]*(.83+rub),.31+rub))
		rows.append(row)
	var n:=Sew.sew(st,rows,side)
	Sew.stitch(st,rows,n,6,THREAD)

# 肩片嵌进袖山上沿。铜扣位于背带外侧，背包上肩时仍露出扣帽。
const SHOULDER:=[
	[25.,114.,-8.,3.],[29.,116.,-7.,6.],[33.,116.5,-6.,8.],
	[39.,115.4,-4.,9.],[44.,113.9,-3.,9.5],[49.,112.7,-2.,9.7],
	[54.,110.8,-1.,9.45],[57.,109.5,0.,9.],[59.,106.6,.5,8.],
	[59.7,104.,1.,7.],[58.,101.,1.,6.]]

static func _epaulet(st:SurfaceTool,side:float)->void:
	var rows:=[]
	for i in 21:
		var at:=mini(floori(i*.5),9)
		var band:=Collar._interpolate(SHOULDER,at,i*.5-at)
		var prev:Array=SHOULDER[maxi(0,at-1)]
		var next:Array=SHOULDER[mini(10,at+2)]
		var out:=Vector3(0,next[0]-prev[0],side*(prev[1]-next[1])).normalized()
		var row:=[]
		for edge in Collar.ROLL:
			var x:float=band[2]+band[3]*(edge[0]*2.-1.)
			var drop:=.009*x*x+2.6*smoothstep(3.,12.,-x)*smoothstep(34.,52.,band[0])
			var p:Vector3=Vector3(x,band[1]-drop,band[0]*side)-out*.74*edge[1]
			var rub:=.10*sin(x*.85-p.z*.4)+.07*cos(1.6*x+p.z*.96)
			row.append(_hide(p,OXBLOOD*edge[2]*(.92+rub),edge[3]+rub))
		rows.append(row)
	var n:=Sew.sew(st,rows,-side)
	Sew.stitch(st,rows,n,7,THREAD)
	Sew.stitch(st,rows,n,16,THREAD)
	Sew.snap(st,rows[11][12][0],n[11*Collar.ROLL.size()+12],3.37)
