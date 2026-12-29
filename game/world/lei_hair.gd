extends RefCounted
## 老雷的发束沿头骨局部曲线生长，面向 -X。复用原 Salt 节点的转头和走动惯性。
static var _cut:ArrayMesh

static func fit(m) -> void:
	var salt:MeshInstance3D=m.head.get_node("Salt")
	if not _cut: _cut=new()._comb()
	salt.mesh=_cut
	salt.material_override=m.surface

var _points:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _pigment:=PackedColorArray()
var _uv:=PackedVector2Array()
var _uv2:=PackedVector2Array()
var _indices:=PackedInt32Array()
var _stroke:=0

func _comb() -> ArrayMesh:
	_nape()
	_crown()
	for side in [-1,1]: _temple(side)
	_brow()
	_tuck()
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_points
	arrays[Mesh.ARRAY_NORMAL]=_normals
	arrays[Mesh.ARRAY_COLOR]=_pigment
	arrays[Mesh.ARRAY_TEX_UV]=_uv
	arrays[Mesh.ARRAY_TEX_UV2]=_uv2
	arrays[Mesh.ARRAY_INDEX]=_indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# 沿两根镜腿把短鬓梳进耳轮内侧，左耳另给接头和软线留出一条弯槽。
# 压住最外层，余下的厚度仍能看出前后关系。
func _tuck() -> void:
	for i in _points.size():
		var v:=_points[i]
		if v.y>46. or absf(v.z)<5.: continue
		if v.x>=-20. and v.x<8.:
			var bend:=maxf(0.,v.x-1.)
			var frame:=39.65+.067*v.x-1.16*bend
			var temple:=smoothstep(-12.2,-10.5,v.x)*(1.-smoothstep(-7.,-4.,v.x))
			var inset:=20.9+.207*v.x-.74*bend+1.12*temple
			var pressure:=1.-smoothstep(2.5-1.35*temple,4.8-1.9*temple,absf(v.y-frame))
			v.z-=signf(v.z)*maxf(0.,absf(v.z)-inset)*pressure*.95
		if v.z>0. and v.x>4. and v.x<29.:
			var cable:=30.-1.51*maxf(0.,v.x-11.)
			var inset:=maxf(5.,20.62-.43*maxf(0.,v.x-14.)-.99*maxf(0.,21.-v.y))
			var pressure:=(1.-smoothstep(5.,10.,absf(v.y-cable)))*(1.-smoothstep(24.,29.,v.x))
			v.z-=maxf(0.,v.z-inset)*pressure*.95
		_points[i]=v

# 每个断面是有厚度的扁椭圆，亮面留两条宽窄不一的银灰笔锋。阴面收进下一束。
const SECTION:=[-1.57,-1.18,-.87,-.69,-.54,-.45,-.29,-.08,.18,.32,.39,.60,.94,1.23,1.57,2.35,3.14,3.93]
const SILVER:=[.01,.17,.24,.61,.75,.36,.08,.46,.26,.52,.31,.39,.08,.17,.01,.02,.02,.02]
const SIMPLE:=[-1.57,-.84,-.3,.34,.85,1.57,2.65,3.65]
const FINE:=[-1.57,-.66,.2,1.57,2.65,3.65]

# 路径为 x、y、z 和半宽，side 为 0 时沿头顶向后卷，为 ±1 时从耳侧绕向脑后。
func _lock(path:Array,side:int,grey:float,depth:=.58) -> void:
	var guide:=PackedVector4Array()
	for p in path: guide.append(Vector4(p[0],p[1],p[2]*(-1 if side<0 else 1),p[3]))
	var fine:bool=path[1][3]<1.
	var inner:bool=grey<=.085 or depth>.7 or fine
	var steps:=3 if inner or grey<.13 else 4
	if fine and path.size()<=5: steps=2
	var count:=(guide.size()-1)*steps
	var samples:=PackedVector4Array()
	for i in guide.size()-1:
		for k in steps:
			samples.append(guide[i].cubic_interpolate(guide[i+1],guide[maxi(i-1,0)],guide[mini(i+2,guide.size()-1)],float(k)/steps))
	samples.append(guide[-1])
	var phase:=_stroke*2.39996
	var section:=FINE if fine else (SIMPLE if inner else SECTION)
	var size:=section.size()
	var fans:=PackedVector3Array()
	var ridges:=PackedVector3Array()
	_stroke+=1
	for i in count+1:
		var t:=float(i)/count
		var p:=samples[i]
		var delta:=samples[mini(count,i+1)]-samples[maxi(0,i-1)]
		var along:=Vector3(delta.x,delta.y,delta.z).normalized()
		var wide:=along.cross(Vector3(0,0,side)).normalized() if side else Vector3.BACK.slide(along).normalized()
		var out:=wide.cross(along)
		var width:=maxf(.009,p.w)
		var thickness:=depth*(1.+.11*sin(t*15.+phase))
		var paint:=grey*(.83+.22*cos(t*14.+phase))*(.46+.54*smoothstep(0.,.18,t))
		if not inner:
			fans.append(wide)
			ridges.append(out)
		for j in size:
			var angle:float=section[j]+.33*sin(7.*t+phase)+.11*cos(14.*t+phase)
			var a:=sin(angle)
			var b:=cos(angle)
			var stripe:float=SILVER[j] if not inner else .31
			var volume:=1.+stripe*.076
			var v:=Vector3(p.x,p.y,p.z)+(wide*a+out*b*thickness)*width*volume
			var tone:=.052+.064*maxf(0.,b)+stripe*paint*1.55
			_points.append(v)
			_normals.append((wide*(a*thickness)+out*b).normalized())
			_pigment.append(Color(tone,tone*.96,tone*.935,0))
			_uv.append(Vector2(-1.,t))
			_uv2.append(Vector2(6.,.5+.5*a))
			if i>0: _join(j,size)
	if inner: return
	for j in (3 if grey>.145 else 2):
		_wisp(samples,fans,ridges,phase+1.91*j,depth,grey,j)

func _join(j:int,size:int) -> void:
	var u:=_points.size()-1
	var next:=u+1 if j<size-1 else u+1-size
	_indices.append(u-size)
	_indices.append(u)
	_indices.append(next)
	_indices.append(next)
	_indices.append(next-size)
	_indices.append(u-size)

# 小束沿主束表面斜行。前端埋入发根，发梢独立弯曲，局部破开轮廓。
func _wisp(samples:PackedVector4Array,fans:PackedVector3Array,ridges:PackedVector3Array,
	phase:float,depth:float,grey:float,layer:int) -> void:
	var start:=int((samples.size()-1)*(.08+.08*sin(phase)))
	var end:=samples.size()-1
	if layer==2: end-=int(end*(.1+.3*absf(sin(phase))))
	var light:=grey*(.77+.62*cos(phase))
	var lift_range:=minf(1.,samples[end/2].w*.17)
	for i in range(start,end+1):
		var p:=samples[i]
		var t:=float(i-start)/(end-start)
		var wave:=sin(t*7.+phase)
		var angle:float=[-.8,.14,.84][layer]+.37*wave+.12*cos(12.*t+phase)
		var lift:=smoothstep(.16,.74,t)*lift_range
		var reach:=(.88+.18*smoothstep(.0,.3,t)+.078*cos(phase+16.*t))*p.w
		var centre:=Vector3(p.x,p.y,p.z)
		centre+=fans[i]*(sin(angle)*reach+lift*wave*1.55)
		centre+=ridges[i]*(cos(angle)*reach*depth+lift*(.72+1.21*sin(t*7.+phase)))
		var width:=.015+(.115+.063*p.w)*pow(sin(PI*t),.74)
		var tone:=.065+light*(.84+.3*wave)
		for j in 4:
			var phi:float=TAU*j/4.
			var normal:=ridges[i]*cos(phi)+fans[i]*sin(phi)
			_points.append(centre+(ridges[i]*cos(phi)*.42+fans[i]*sin(phi))*width)
			_normals.append(normal.normalized())
			var value:=tone*(1. if j==0 else .54)
			_pigment.append(Color(value,value*.96,value*.94,0))
			_uv.append(Vector2(-1.,t))
			_uv2.append(Vector2(6.,.5+.5*sin(phi)))
			if i>start: _join(j,4)

func _nape() -> void:
	# 枕骨下层收进衣领，外层末梢离开颈部再回钩。
	for i in range(-3,4):
		var z:=i*5.2
		var inset:=i*i*.9
		var twist:=sin(i*5.2)
		_lock([[2,59,z*.69,4],[16-inset,58,z,8],[24-inset,48,z,8],[25-inset,36,z,9],
			[21-inset,24,z,8],[21-inset,16+twist,z*.8,5.2],[15-inset,8+twist*2,z*.64,.02]],0,.035,.87)
	for i in range(-3,4):
		var z:=i*5.1
		var inset:=i*i*1.3
		var twist:=cos(i*4.2)
		_lock([[10-inset,57,z,4],[25-inset,57,z+3,6],[29-inset,46,z+1,7],
			[28-inset,38,z-1,7],[32-inset,28,z+twist*3,6],[29-inset,19,z+twist*4,3],
			[29-inset+twist*3,11+twist*4,z+twist,.03]],0,.085,.63)
	for s in [-1,1]:
		_lock([[4,62,11*s,2],[15,65,12*s,6],[26,61,11*s,7],[32,52,8*s,8],[33,44,9*s,7],
			[31,38,6*s,4],[35,29,5*s,.02]],0,.102)
		_lock([[18,54,10*s,1],[28,52,12*s,4],[31,45,13*s,5],[30,37,14*s,4],
			[32,31,13*s,3],[34,27,12*s,.01]],0,.112)
	_lock([[8,67,-2,3],[18,68,0,7],[26,62,2,8],[31,56,-1,7],
		[34,49,-3,5],[33,41,-1,3],[36,37,3,.01]],0,.098)

func _crown() -> void:
	# 偏分的底层，向后压出大弯，前额和头顶之间有明显的逆梳。
	for i in range(-2,3):
		var z:=i*6.
		var dip:=i*i*1.65
		_lock([[-24+dip*.65,53,z*.83,2],[-25+dip*.6,61-dip*.4,z,6],
			[-15,68-dip,z,8],[2,69-dip,z,9],[15,66-dip,z,9],
			[24,57-dip,z,6],[28,46-dip,z*.9,.04]],0,.064,.87)
	_lock([[-23,54,-4,.6],[-29,60,-5,4],[-27,67,-10,6],[-20,72,-13,7],[-6,74,-11,7],
		[8,71,-12,6],[21,70,-11,5],[30,64,-9,3],[37,58,-6,.02]],0,.19,.69)
	_lock([[-23,55,-1,.4],[-31,60,-2,4],[-28,71,-6,7],[-19,77,-6,7],[-8,77,-1,6],
		[5,74,3,7],[19,71,5,6],[29,66,7,3],[39,64,6,.03]],0,.21)
	_lock([[-22,56,4,.6],[-27,62,6,4],[-22,70,9,6],[-12,74,7,8],[0,73,10,6],
		[15,69,11,7],[28,60,11,4],[33,51,8,.02]],0,.16,.62)
	_lock([[-23,53,11,1],[-23,60,13,4],[-17,68,15,6],[-7,70,15,6],[7,67,16,6],
		[18,66,16,4],[28,60,14,2],[33,58,12,.01]],0,.135)
	_lock([[-22,54,-11,1],[-24,60,-15,5],[-19,67,-16,7],[-9,70,-16,6],[7,66,-17,7],
		[21,62,-16,5],[29,59,-14,2],[33,54,-12,.03]],0,.124)
	_lock([[-24,55,2,.7],[-31,62,1,3],[-30,70,1,5.1],[-22,77,5,4.4],[-9,80,3,3.5],
		[6,77,-4,3.2],[16,76,-8,1.7],[22,78,-8,.02]],0,.235)

func _temple(s:int) -> void:
	# 鬓角让出镜腿、耳轮与耳后金属接头。两侧波峰故意错位。
	var bend:=1.4*s
	_lock([[-20,47,12,1],[-14,49,17,6],[-6,48,19,9],[8,48,18,10],
		[16,43,16,9],[21,30,12,8],[14,19,12,5],[19,11,8,.02]],s,.04,.66)
	_lock([[-18,44,14,1],[-14,42,17,3.4],[-11,38,19.5,2.4],[-10,33,20.8,2.6],
		[-10,28,20.8,1.7],[-8,24,20,.03]],s,.091,.31)
	_lock([[-14,41,17,1],[-12,36,20,2.3],[-13,30,20.7,1.6],[-11,24,20.7,.02]],s,.112,.29)
	for i in 4:
		var x:=-14.+i*1.54
		_lock([[x-6,46,15.5,.12],[x-4,43,18.6,.88],[x-1,37,19.4,.83],[x,33-i,21.1,.66],
			[x+1.1,29-i,21.6,.4],[x+2+i*.3,26-i,20.9,.02]],s,.128,.38)
		_lock([[x-6,49,15.5,.19],[x-3,45,18.8,.66],[x-2,42,19.8,.69],
			[x+3,40.5,20.3,.35],[x+6,41,21.3,.02]],s,.116)
	_lock([[-9,49,18,2],[0,46,21,5],[7,41,21,5],[12,33,19,4.4],
		[11,25,18,4],[12,19,15,2],[10,14+bend,12,.02]],s,.09)
	_lock([[2,55,17,2],[11,48,22,5],[16,38,21,6],[20,32+bend,20,5],
		[22,24,17,4],[21,18,15,2],[24,15,12,.01]],s,.08)
	_lock([[8,56,18,3],[17,48,22,6],[21,39,20,6],[29,32,16,4],[30,26,14,2.5],
		[34,23+bend,10,.02]],s,.097)
	_lock([[-20,48,14,1],[-14,46,19,3.4],[-6,44,22,3.5],[3,44,23,3.2],[12,40,23,4],
		[19,34+bend,22,3.6],[26,32,19,2],[31,29,15,.02]],s,.14)
	_lock([[-22,52,12,1],[-18,50,17,4],[-11,47,21,4.4],[-3,47,24,4.6],
		[6,49+bend,24,4],[15,47+bend,24,4.6],[22,41,22,4],[31,38,17,2],[37,34,13,.02]],s,.208)
	_lock([[-24,54,11,1],[-20,55,17,5],[-12,53,22,6],[-4,54+bend,24,5.3],
		[5,57+bend,24,5.3],[15,54,23,5.7],[24,49,21,4.7],[32,44,17,3.3],[37,43,11,.02]],s,.175)
	_lock([[-22,57,12,1],[-19,61,17,5],[-10,61,20,6],[0,61+bend,22,6.8],
		[10,62+bend,21,6],[22,57,20,5.2],[31,52,16,3],[36,47,9,.03]],s,.145)
	_lock([[-25,55,9,.4],[-22,62,15,3.8],[-15,66+bend,18,4.2],[-3,67+bend,19,4.5],
		[8,65,20,5.5],[19,65,18,4.3],[29,60,14,2.8],[36,59,9,.02]],s,.173)
	_lock([[-23,50,12,.1],[-17,49,19,1.45],[-11,47,23,1.4],[-3,46,26,1.25],
		[6,48+bend,26,1],[12,51+bend,25,.47],[17,50,25,.03]],s,.19,.44)
	_lock([[-25,57,11,.25],[-21,59,16,1.1],[-16,58,21,1.4],[-9,56,24,1.9],
		[-3,56,26,2.4],[4,59+bend,26.5,1.96],[11,61+bend,25,1.2],[18,61,23,.05]],s,.264,.41)
	_lock([[-21,47,14,.13],[-17,46,18,.64],[-11,43,21.6,.75],
		[-5,41.3,24,.43],[1,41.6,24.2,.18],[5,43,24,.02]],s,.22)
	_lock([[-5,62,20,.12],[5,65+bend,24,.85],[13,65+bend,23,.62],
		[20,63,21,.31],[24,63,19,.04]],s,.21)
	_lock([[8,41,19,.23],[10,35,21,.65],[10,30,20,.6],[8,25,18,.42],
		[9,20,17,.28],[8,16,15,.02]],s,.148)

func _brow() -> void:
	# 迎风散开的两绺，镜片前缘在 x=-35 左右。
	_lock([[-24,54,3,.8],[-30,59,0,3.1],[-37,56,-6,2.7],[-40,50,-10,1.8],
		[-40,44,-12,1.2],[-39,40,-11,.6],[-37.4,38,-7,.03]],1,.215,.52)
	_lock([[-25,56,4,1],[-32,58,6,2.2],[-36,55,9,1.4],[-37,49,10,1.1],
		[-36,45,10,.6],[-33,42,11,.03]],1,.178,.58)
	_lock([[-23,56,10,.6],[-27,60,11,1.4],[-29,59,14,1.1],[-29,54,16,.7],
		[-27,49,16,.3],[-25,47,17,.02]],1,.181)
	_lock([[-27,58,1,.3],[-34,58,3,.78],[-40,54,5,.54],[-43,47,6,.3],
		[-43,42,8,.17],[-41,38,10,.01]],1,.238)
	_lock([[-27,58,1,.4],[-32,63,3,1.1],[-34,69,1,.67],[-32,74,-3,.28],
		[-29,77,-6,.01]],1,.218)
	_lock([[-26,56,-3,.4],[-33,59,-8,1.5],[-38,55,-11,1.1],[-39,48,-12,.57],
		[-36,44,-12,.19],[-32,43,-11,.02]],-1,.135)
	_lock([[-28,59,-2,.3],[-36,60,-4,.54],[-41,56,-3,.36],[-43,49,-5,.21],
		[-42,43,-6,.13],[-44,40,-8,.01]],-1,.22)
	_lock([[-29,57,3,.3],[-34,60,2,.44],[-39,59,1,.26],[-44,56,1,.14],
		[-48,51,2,.02]],1,.19)
	_lock([[-26,56,-2,.4],[-33,62,-2,.86],[-38,66,-4,.47],[-40,71,-5,.23],
		[-39,76,-7,.01]],-1,.22)
	_lock([[-27,56,6,.25],[-31,63,8,.88],[-30,70,11,.71],[-25,76,14,.29],
		[-17,79,17,.02]],1,.247)
	_lock([[-25,56,9,.3],[-28,61,12,.82],[-26,66,16,.44],[-20,70,18,.21],
		[-11,71,20,.01]],1,.248)
	_lock([[-29,56,-5,.2],[-37,53,-9,.54],[-40,47,-10,.32],[-41,42,-12,.22],
		[-40,39,-14,.13],[-37.5,38,-16,.02]],-1,.247)
	# 发根从偏左的发旋分开，短碎发逐渐融入额角和太阳穴。
	_lock([[-26,53,-3,.18],[-29,55,0,1.4],[-31,60,4,2.75],[-31,65,8,2.65],
		[-26,70,12,2.1],[-19,72,14,1.4],[-13,74,15,.04]],0,.135,.47)
	_lock([[-25,55,-2,.3],[-30,59,-1,1.8],[-33,64,-4,2.9],
		[-31,70,-10,2.5],[-25,74,-13,1],[-21,76,-15,.02]],0,.152,.54)
	for i in range(-11,12):
		var z:=i*.91
		var drift:=sin(i*4.37)
		var y:=51.4+.62*drift+.2*absf(z+3.)
		var x:=-28.2+z*z*.032
		var flick:=cos(i*3.8)
		_lock([[x+1.8,y-.5,z,.014],[x+.5,y+.58,z+flick*.29,.045],
			[x-.4,y+1.8,z*1.2+flick*.59,.21],[-29+z*z*.052,58+drift,z*1.4+flick,.68],
			[-27+z*z*.08,62+drift,z*1.52+1.5,.02]],0,.11+.04*drift,.45)
