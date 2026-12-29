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
			_collar(st,style,paint,cut[2],ease)
			if style in ["leather","coat","suit","high"]:
				_lapels(st,style,paint,ease,cut[2],cut[3]=="stud")
			_closure(st,cut[3],cut[4],ease)
		st.index()
		garments[id]=st.commit()
	piece.mesh=garments[id]

# Each pair runs from the inside seam to the outer edge. Slight roll at
# the free edge gives the seam its own light as the actor changes angle.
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

static func _collar(st:SurfaceTool,style:String,tint:Color,rise:float,ease:float) -> void:
	var wrapped:=style in ["rib","wrap","scarf"]
	var gap:=0. if wrapped else .30
	var size:=2. if style in ["scarf","wrap"] else 0.
	var bands:=[[9.,-17.],[10.,-9.],[5.,-4.],[3.,rise],[1.,rise+1.],[-7.,rise-6.]]
	for j in range(1,bands.size()):
		var pairs:=[]
		for i in 33:
			var a:=gap+(TAU-2.*gap)*i/32.
			var fall:=cos(a)*4.1
			if wrapped: fall+=3.8*sin(a+.3*j)+1.4*sin(2.*a+.5*j)
			var pair:=[]
			for k in [j-1,j]:
				var r:float=bands[k][0]+size+.45*ease
				if style=="rib": r+=.64*(i%2)
				pair.append(Vector3(1.-(20.+r)*cos(a),124.+bands[k][1]-fall,(20.+r)*sin(a)))
			pairs.append(pair)
		_strip(st,pairs,tint*(.58 if j==5 else 1. if j!=4 else 1.36))

static func _lapels(st:SurfaceTool,style:String,tint:Color,ease:float,rise:float,stud:bool) -> void:
	var slim:=style=="suit"
	for side in [-1.,1.]:
		var seam:=[]
		var edge:=[]
		var flap:=[]
		var trim:=[]
		# The crease overlaps the coat front at shoulder and sternum.
		for row in [[120.+rise,-17,15,24],[109,-34,16,34],[98,-41,17,41],[89,-46,15,24]]:
			var w:float=row[3]-(4. if slim else 0.)
			var x:float=row[1]-ease-2.
			var outer:=Vector3(x+w*w*.007, row[0],w*side)
			var inner:=Vector3(x-1.,row[0]-1.,row[2]*side)
			flap.append([inner,outer])
			trim.append([outer.lerp(inner,.095)+Vector3.LEFT*.6,outer])
		_strip(st,flap,tint*1.28)
		_strip(st,trim,tint*1.7)
		var opened:=style=="leather"
		for row in [[97,-42,18,30],[89,-46,15,39],[78,-48,13,34],[54,-48,6,17],[42,-47,2,6]]:
			var u:float=row[2]+(maxf(0.,97.-row[0])*.35 if opened else 0.)
			var w:float=maxf(u+3.,row[3]-(4. if slim else 0.))
			var x:float=row[1]-ease-2.
			var a:=Vector3(x+u*u*.007,row[0],side*u)
			var b:=Vector3(x+w*w*.007,row[0],side*w)
			seam.append([a,b])
			edge.append([a,a.lerp(b,.085)+Vector3.LEFT*.42])
		_strip(st,seam,tint*.88)
		_strip(st,edge,tint*1.50)
		if stud: _button(st,Vector3(-41.-ease,98.,31.*side),2.45,Color(.39,.28,.18))

static func _button(st:SurfaceTool,p:Vector3,r:float,paint:Color) -> void:
	var ring:=[]
	for i in 13:
		var a:=TAU*i/12.
		var d:=Vector3(.36*signf(p.z)*cos(a),sin(a),cos(a))*r
		ring.append([p+d,p+Vector3.LEFT*1.1+d*.19])
	_strip(st,ring,paint,true)

static func _closure(st:SurfaceTool,kind:String,paint:Color,ease:float) -> void:
	match kind:
		"tie","knot":
			var band:=[]
			var tie:=kind=="tie"
			for row in [[114,-30,8],[105,-38,5],[97,-43,3],[74,-47,6],[57,-47,7],[51,-47,1]]:
				var p:=Vector3(row[1]-ease,row[0],0)
				if not tie: p+=Vector3(-3.,4.,(82.-row[0])*.28-12.)
				var d:Vector3=Vector3.BACK*row[2]*(1. if tie else 1.55)
				band.append([p-d,p+d])
			_strip(st,band,paint*1.42)
		"tab","apron":
			for side in [-1.,1.]:
				var band:=[]
				for row in [[112,-6,40],[108,-23,39],[102,-34,35],[92,-42,32],[80,-44,29]]:
					var p:=Vector3(row[1]-ease-3.,row[0],row[2]*side)
					var d:=Vector3(1.8,0,5.*side)
					band.append([p-d,p+d])
					if kind=="tab" and row[0]==102: break
				_strip(st,band,paint*1.35)
				var end:Vector3=band.back()[0].lerp(band.back()[1],.50)
				_button(st,end+Vector3.LEFT*.65,2.45,paint)
		"pin":
			var p:=Vector3(-42.-ease,86,-34)
			_button(st,p,4.,paint)
			_button(st,p+Vector3.LEFT,2.,paint*.45)
