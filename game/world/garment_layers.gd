extends RefCounted
## Turned collars, scarves and plackets in the tailor's coordinate system.
## One mesh per costume, following the spine and sharing its cloth material.
## Collar cut, lining colour, collar rise, fastening, fastening colour.
const CUT := {
	"milo":["high",Color(.33,.44,.53),11,"stud",Color(.46,.34,.17)],
	"patient":["coat",Color(.62,.49,.35),2,"",Color.BLACK],
	"suqiu":["coat",Color(.43,.53,.65),3,"apron",Color(.45,.29,.19)],
	"daughter":["coat",Color(.89,.63,.33),3,"",Color.BLACK],
	"andre":["suit",Color(.90,.78,.62),4,"tie",Color(.20,.09,.07)],
	"tape_dealer":["high",Color(.43,.41,.37),8,"",Color.BLACK],
	"aunt_lan":["scarf",Color(.74,.69,.64),5,"knot",Color(.57,.52,.46)],
	"coffee_rush":["suit",Color(.73,.78,.81),2,"stud",Color(.41,.4,.28)],
	"vic":["leather",Color(.89,.35,.32),7,"stud",Color(.46,.33,.18)],
	"tao":["scarf",Color(.51,.57,.63),6,"knot",Color(.45,.33,.23)],
	"first":["coat",Color(.49,.49,.45),3,"stud",Color(.35,.29,.19)],
	"rain":["high",Color(.38,.44,.46),9,"tab",Color(.41,.35,.24)],
	"buyer":["coat",Color(.52,.56,.56),3,"stud",Color(.22,.21,.17)],
	"vendor":["wrap",Color(.76,.62,.37),8,"pin",Color(.23,.15,.08)],
	"porter":["leather",Color(.89,.61,.42),4,"stud",Color(.47,.34,.21)],
	"john":["rib",Color(.84,.27,.33),9,"",Color.BLACK],
	"bar":["coat",Color(.53,.73,.69),3,"pin",Color(.46,.28,.17)],
	"office":["suit",Color(.57,.58,.69),1,"tie",Color(.16,.04,.03)],
	"broker":["high",Color(.36,.46,.47),11,"stud",Color(.23,.23,.19)],
	"engineer":["coat",Color(.67,.65,.48),6,"tab",Color(.26,.19,.09)],
	"collector":["wrap",Color(.62,.34,.49),5,"pin",Color(.58,.45,.22)],
	"dockworker":["rib",Color(.51,.52,.54),2,"",Color.BLACK],
	"notice":["high",Color(.66,.64,.79),4,"tab",Color(.52,.40,.23)],
	"cen":["scarf",Color(.67,.37,.25),1,"",Color.BLACK],
	"liang":["scarf",Color(.47,.59,.58),7,"knot",Color(.71,.65,.48)],
	"lan":["wrap",Color(.50,.62,.74),2,"",Color.BLACK],
	"steward":["suit",Color(.44,.56,.59),5,"tie",Color(.045,.051,.047)],
	"baker":["coat",Color(.82,.84,.68),1,"apron",Color(.49,.37,.26)],
	"tailor":["high",Color(.52,.56,.75),7,"pin",Color(.35,.37,.34)],
	"clerk":["coat",Color(.53,.62,.79),3,"tab",Color(.33,.25,.15)],
	"keeper":["leather",Color(.60,.51,.47),1,"tab",Color(.51,.38,.26)],
	"family":["wrap",Color(.83,.59,.33),9,"knot",Color(.53,.33,.17)],
	"dealer":["rib",Color(.38,.57,.53),2,"pin",Color(.52,.31,.19)],
	"patrol1":["high",Color(.42,.55,.72),9,"tab",Color(.41,.48,.53)],
	"patrol2":["scarf",Color(.38,.44,.52),6,"",Color.BLACK],
	"xiaoman":["scarf",Color(.92,.42,.29),4,"knot",Color(.86,.68,.49)],
	"announcer":["coat",Color(.46,.58,.52),3,"tie",Color(.07,.08,.12)]
}
static var garments:Dictionary={}

static func fit(m,id:String,shape:Array=[]) -> void:
	var piece:MeshInstance3D=m.spine.get_node_or_null("Layers")
	if piece==null:
		piece=MeshInstance3D.new()
		piece.name="Layers"
		m.spine.add_child(piece)
		piece.material_override=m.finish
	if not garments.has(id):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cut:Array=CUT[id]
		var style:String=cut[0]
		var paint:Color=cut[1]
		var thick:float=0. if shape.is_empty() else shape[0]
		var stretch:float=0. if shape.is_empty() else m.finish.get_shader_parameter("pattern").w
		var ease:=thick*.5+stretch*33.
		if id=="vic":
			preload("res://world/keeper_collar.gd").cut(st,paint)
		else:
			var shell:Array=m.spine.get_node("Coat").mesh.get_meta("front")
			_collar(st,style,paint,cut[2],ease)
			if style in ["leather","coat","suit","high"]:
				_lapels(st,style,paint,shell,cut[2],cut[3]=="stud")
			_closure(st,cut[3],cut[4],shell)
		st.index()
		garments[id]=st.commit()
	piece.mesh=garments[id]

# 老雷的腰带仍逐片折出硬边。
static func _strip(st:SurfaceTool,pairs:Array,tint:Color,metal:=false) -> void:
	for i in range(1,pairs.size()):
		var prev:Array=pairs[i-1]
		var next:Array=pairs[i]
		var n:Vector3=(next[0]-prev[0]).cross(prev[1]-prev[0]).normalized()
		if n.is_zero_approx(): continue
		for k in [0,1,2,2,1,3]:
			var p:Vector3=(next if k>=2 else prev)[k%2]
			st.set_normal(n)
			st.set_uv(Vector2(-1,0) if metal else Vector2(.637+.0019*p.z,.31-.0016*p.y+.0004*p.x))
			var c:=tint if k%2 else tint*.91
			c.a=0.
			st.set_color(c)
			st.add_vertex(p)

const Seams=preload("res://world/keeper_seams.gd")

# 同一条衣边共用顶点和法线。衣领、扣子和缝线分件，不把领角磨到一起。
static func _cloth(p:Vector3,dye:Color)->Array:
	dye.a=0.
	# 从这位客人自己的料子裁翻领。取远离原画扣眼、拉链和下摆的素面。
	var uv:=Vector2(.72+.0041*p.z,.16+.0032*(129.-p.y)+.002*p.x)
	return [p,dye,Vector2(4.,0.),uv]

static func _collar(st:SurfaceTool,style:String,tint:Color,rise:float,ease:float)->void:
	var wrapped:=style in ["rib","wrap","scarf"]
	var gap:=0. if wrapped else .43
	var size:=2. if style in ["scarf","wrap"] else 0.
	var rows:=[]
	# 下口埋进肩线，领顶回折，内衬压暗。围巾的起伏连续跨过折口。
	for band in [[31.,106.,.57],[28.,114.,.83],[24.6,118.+rise,.95],
			[23.8,123.+rise,1.11],[22.7,124.5+rise,1.23],[20.,124.6+rise,.79],[15.2,118.+rise,.39]]:
		var row:=[]
		for i in (20 if wrapped else 21):
			var a:=gap+(TAU-2.*gap)*i/20.
			var fall:=cos(a)*4.1
			if wrapped: fall+=3.8*sin(a+.3)+1.4*sin(2.*a+.5)
			var r:float=band[0]+size+.36*ease+.45*sin(3.*a+.8)
			if style=="rib": r+=.58*(i%2)
			var p:=Vector3(1.-r*cos(a),band[1]-fall,r*sin(a))
			row.append(_cloth(p,(Color.WHITE.lerp(tint,.34) if not wrapped else tint)*band[2]))
		rows.append(row)
	Seams.sew(st,rows,1.,wrapped)

# 以客人实际的肩宽和腰省为准。先沿同一圈插到横向缝位，再沿衣长插至所求高度。
static func _crossing(ring:PackedVector3Array,z:float)->Vector3:
	if z>=ring[0].z: return ring[0]
	for i in range(1,ring.size()):
		var a:=ring[i-1]
		var b:=ring[i]
		if z>=b.z: return a.lerp(b,inverse_lerp(a.z,b.z,z))
	return ring[-1]

static func _front(shell:Array,y:float,z:float)->float:
	var above:=_crossing(shell[0],z)
	if y>=above.y: return above.x
	for i in range(1,shell.size()):
		var ring:PackedVector3Array=shell[i]
		if ring[0].y>y+4.: continue
		var below:=_crossing(ring,z)
		if y>=below.y:
			above=_crossing(shell[i-1],z)
			return lerpf(above.x,below.x,inverse_lerp(above.y,below.y,y))
	return _crossing(shell.back(),z).x

# 每条翻领的里缝、折脊、走线槽、滚边。扣脚沿裁片取点，随肩部转向。
const EDGE:=[[0.,-.25,.52],[.07,.48,1.12],[.22,.82,.87],[.60,1.13,1.],
	[.87,.47,.70],[.98,.73,1.19],[1.,-.43,.49]]
static func _lapels(st:SurfaceTool,style:String,tint:Color,shell:Array,rise:float,stud:bool)->void:
	var slim:=style=="suit"
	var spread:=style=="leather"
	var top:=[[120.+rise,10.,19.],[116.,11.,24.],[110.,13.,30.],[102.,15.,36.],
		[97.,15.,39.],[94.,15.,38.],[89.,14.,22.]]
	var lower:=[[95.,17.,25.],[89.,15.,37.],[84.,14.,37.],[78.,13.,34.],
		[68.,10.,28.],[54.,6.,17.],[42.,2.,6.]]
	for side:float in [-1.,1.]:
		for upper:bool in [false,true]:
			var rows:=[]
			for band in (top if upper else lower):
				var row:=[]
				var y:float=band[0]
				var opened:=maxf(0.,95.-y)*.35 if spread and not upper else 0.
				var inside:float=band[1]+opened
				var outside:=maxf(inside+3.,band[2]-(4. if slim else 0.)+opened*.84)
				for edge in EDGE:
					var z:=lerpf(inside,outside,edge[0])
					var x:=_front(shell,y,z)
					var lift:=.76+(.55 if upper else 0.)+float(edge[1])
					var p:=Vector3(x-lift,y,side*z)
					var dye:Color=Color.WHITE.lerp(tint,.32)*edge[2]*(1.04 if upper else .82)
					row.append(_cloth(p,dye))
				rows.append(row)
			var normals:=Seams.sew(st,rows,-side)
			if upper and stud:
				_button(st,rows[4][3][0],normals[4*EDGE.size()+3],2.35,Color(.39,.28,.18))

static func _button(st:SurfaceTool,p:Vector3,out:Vector3,r:float,paint:Color)->void:
	var u:=out.cross(Vector3.UP if absf(out.y)<.9 else Vector3.RIGHT).normalized()
	var v:=out.cross(u)
	var rows:=[]
	paint.a=0.
	for ring in [[1.,-.28,.48],[.99,.11,1.17],[.70,.29,.84],[.14,.35,.76]]:
		var row:=[]
		for i in 9:
			var a:=TAU*i/9.
			var tip:Vector3=p+r*(out*ring[1]+(u*cos(a)+v*sin(a))*ring[0])
			row.append([tip,paint*ring[2],Vector2(5.,.41),Vector2(-1.,0.)])
		rows.append(row)
	Seams.sew(st,rows,1.,true)

static func _closure(st:SurfaceTool,kind:String,paint:Color,shell:Array)->void:
	match kind:
		"tie","knot":
			var rows:=[]
			var tie:=kind=="tie"
			for band in [[119.,7.],[114.,8.],[105.,5.],[97.,3.],[74.,6.],[57.,7.],[51.,1.]]:
				var row:=[]
				var y:float=band[0]+(0. if tie else 4.)
				for edge in EDGE:
					var z:float=(2.*edge[0]-1.)*band[1]*(1. if tie else 1.55)
					if not tie: z+=(82.-y)*.28-12.
					var x:float=_front(shell,y,absf(z))-2.-edge[1]
					row.append(_cloth(Vector3(x,y,z),paint*edge[2]*1.34))
				rows.append(row)
			Seams.sew(st,rows,-1.)
		"tab","apron":
			for side:float in [-1.,1.]:
				var rows:=[]
				for band in [[112.,37.],[108.,37.],[102.,34.],[92.,32.],[80.,29.]]:
					var row:=[]
					for edge in [[-5.,0.],[-4.,.55],[0.,.73],[4.,.55],[5.,0.]]:
						var z:float=band[1]+edge[0]
						var x:float=_front(shell,band[0],z)-2.9-edge[1]
						row.append(_cloth(Vector3(x,band[0],side*z),paint*(.84+.72*edge[1])))
					rows.append(row)
					if kind=="tab" and band[0]==102.: break
				var normals:=Seams.sew(st,rows,-side)
				_button(st,rows[-1][2][0],normals[-3],2.45,paint)
		"pin":
			var p:=Vector3(_front(shell,86.,34.)-1.8,86.,-34.)
			var out:=Vector3(-.8,.2,-.46).normalized()
			_button(st,p,out,4.,paint)
			_button(st,p+out*1.1,out,2.,paint*.45)
