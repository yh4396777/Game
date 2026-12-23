extends RefCounted
## A small indexed set of turned parts. Each assembly is attached to one
## animated joint and takes the same lamplight and rain as the clothing.
const STEEL := Color(.26,.31,.32)
const DARK := Color(.052,.062,.068)
const WORN := Color(.48,.30,.145)
const LIGHT := Color(.63,.65,.58)
const AXLE := Vector3.BACK
const ROD := Vector3.UP
static var eyewear:ArrayMesh

static func _lens(a:float,side:float,radius:float) -> Vector3:
	var t:=cos(a)*radius
	return Vector3(-30.+3.5*t+1.6*t*t,35.6+6.9*sin(a)*radius+.56*t,(10.2+8.65*t)*side)

# A pair of curved lenses is necessary when the profile drawing is seen
# frontally. The bridge sits in front of the nose with arms at ear height.
static func _glasses(m) -> void:
	var piece:=MeshInstance3D.new()
	piece.name="Glasses"
	piece.position.x=-2.55
	m.head.add_child(piece)
	piece.material_override=m.complexion
	if eyewear:
		piece.mesh=eyewear
		return
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim:=Color(.14,.10,.058,0.)
	for side in [-1.,1.]:
		for i in 72:
			var a:=TAU*i/72.
			var b:=TAU*(i+1)/72.
			var p:=_lens(a,side,1.)
			var q:=_lens(b,side,1.)
			var r:=_lens(a,side,1.115)
			var s:=_lens(b,side,1.115)
			mesh.set_color(Color(.31,.27,.24,.0))
			for v:Vector3 in [_lens(0.,side,0.),p,q]:
				mesh.set_uv(Vector2(.236+(absf(v.z)-13.)*.0023,.355-(v.y-35.)*.0048))
				mesh.set_normal(Vector3(-1.,(v.y-35.)*.045,v.z*.027).normalized())
				mesh.add_vertex(v)
			mesh.set_color(rim)
			mesh.set_uv(Vector2(-1,0))
			for v:Vector3 in [p,q,r,r,q,s]:
				mesh.set_normal(Vector3(-.6,sin(a),side*cos(a)).normalized())
				mesh.add_vertex(v)
		# Anchor both ends in the annulus. Flat strips used to float in
		# front of the nose and disappear when the actor turned sideways.
		var bridge:=_lens(PI-.36,side,1.055)
		var hinge:=_lens(.27,side,1.055)
		_wire(mesh,Vector3(-32.18,38.1,0),bridge,.61)
		_wire(mesh,hinge,Vector3(-22,37.95,side*19.1),.72)
		_wire(mesh,Vector3(-22,37.95,side*19.1),Vector3(3,40,side*22.85),.62)
		_wire(mesh,Vector3(3,40,side*22.85),Vector3(7,35,side*20.7),.68)
	mesh.index()
	eyewear=mesh.commit()
	piece.mesh=eyewear

static func _wire(mesh:SurfaceTool,start:Vector3,end:Vector3,radius:float)->void:
	var axis:=(end-start).normalized()
	var lateral:=axis.cross(Vector3.UP).normalized()
	var height:=axis.cross(lateral)
	for i in 12:
		var a:=TAU*i/12.
		var b:=TAU*(i+1)/12.
		var p:=cos(a)*lateral+sin(a)*height
		var q:=cos(b)*lateral+sin(b)*height
		for j in [0,1,3,3,2,0]:
			var n:=p if j<2 else q
			mesh.set_normal(n)
			mesh.add_vertex((start-axis*.18 if j%2==0 else end+axis*.18)+n*radius)

static func _piece(parent: Node3D, m, parts: Array) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_uv(Vector2(-1.,0.))
	for part: Array in parts:
		var center: Vector3 = part[0]
		var axis: Vector3 = part[1]
		var height: float = part[2]
		var radius: float = part[3]
		var color: Color = part[4]
		var u := Vector3.RIGHT if absf(axis.x)<.5 else Vector3.UP
		u = (u-u.dot(axis)*axis).normalized()
		var v := axis.cross(u)
		var h := axis*height*.5
		var steps:=24 if radius>=8. else 16
		for i in steps:
			var a := TAU*i/steps
			var b := TAU*(i+1)/steps
			var p := radius*(cos(a)*u+sin(a)*v)
			var q := radius*(cos(b)*u+sin(b)*v)
			mesh.set_color(color)
			for j in [0,1,3,3,2,0]:
				var ring:=p if j<2 else q
				mesh.set_normal(ring.normalized())
				mesh.add_vertex(center+ring+(h if j%2 else -h))
			for side in [-1.,1.]:
				mesh.set_normal(axis*side)
				for pt in [Vector3.ZERO,p,q]: mesh.add_vertex(center+pt+h*side)
	mesh.index()
	var body := MeshInstance3D.new()
	body.mesh = mesh.commit()
	body.material_override = m.surface
	parent.add_child(body)

# Pistol grip, stepped reflector, two brass ferrules and inset glass.
# Only the glass uses the lamp's emissive channel.
static func lamp(m,body:Node3D,side:int) -> void:
	var z:=6.*side
	var metal:=Color(.17,.19,.185,0.)
	var leather:=Color(.115,.086,.061,0.)
	var brass:=Color(.44,.31,.184,0.)
	var seam:=Color(.05,.055,.053,0.)
	var parts:=[
		[Vector3(19,0,z),Vector3.RIGHT,34,4.6,leather],
		[Vector3(34,0,z),Vector3.RIGHT,3,5.1,brass],
		[Vector3(6.,0,z),Vector3.RIGHT,7,5.1,metal]
	]
	for ring in [[7.,36.,5.7,metal],[24.,3.,6.3,seam],[21.,1.3,6.,brass],
			[-11.,4.,6.7,metal],[-14.,2.,7.5,brass],[-18.,7.,8.4,seam],
			[-26.,11.,10.4,metal],[-32.,2.,10.9,brass],[-34.,3.,10.4,seam],
			[-35.7,1.,8.4,Color(.87,.79,.56,.96)]]:
		parts.append([Vector3(2,ring[0],z),Vector3.UP,ring[1],ring[2],ring[3]])
	for row in 3:
		parts.append([Vector3(2,16.-row*3.,z),Vector3.UP,1.,6.,seam])
	_piece(body,m,parts)

static func attach(m) -> void:
	_glasses(m)
	_finish_vic(m)
	preload("res://world/garment_layers.gd").fit(m,"vic")
	var arm := [
		[Vector3(0,0,15),AXLE,4,12,DARK],
		[Vector3(0,0,17),AXLE,2,9,STEEL],
		[Vector3(0,0,18),AXLE,1.5,4,WORN],
		[Vector3(-1,-16,0),ROD,7,19,STEEL],
		[Vector3(-2,-18,0),ROD,3,19.6,DARK],
		[Vector3(-2,-38,13),ROD,37,4,STEEL],
		[Vector3(-11,-36,9),Vector3(-.09,1,0).normalized(),34,3,WORN],
		[Vector3(7,-36,9),Vector3(.09,1,0).normalized(),34,3,LIGHT],
		[Vector3(-2,-56,0),ROD,10,16,STEEL],
		[Vector3(-2,-57,0),ROD,4,16.5,DARK],
		[Vector3(-2,-67,0),ROD,10,11,WORN],
		[Vector3(-2,-65,0),ROD,1.25,11.5,DARK],
		[Vector3(-2,-70,0),ROD,1.4,11.3,STEEL],
		[Vector3(-2,-72,0),ROD,3,9,DARK]
	]
	_piece(m.joints.Sleeve1,m,arm)
	# The hands of the stopped watch are part of its case, never the game clock.
	_piece(m.joints["Sleeve-1"],m,[
		[Vector3(-2,-65,0),ROD,7,14.5,DARK],
		[Vector3(-2,-62,0),ROD,.75,14.6,WORN],
		[Vector3(-2,-68,0),ROD,.75,14.6,WORN],
		[Vector3(-2,-70,0),ROD,3,12.5,DARK],
		[Vector3(-2,-65,-16),AXLE,5,8.6,WORN],
		[Vector3(-2,-65,-19),AXLE,2,7,LIGHT],
		[Vector3(-2,-65,-20.5),AXLE,1,5.6,DARK],
		[Vector3(-4,-63,-21),Vector3(.7,-.7,0).normalized(),6,1,LIGHT],
		[Vector3(.5,-63.6,-21),Vector3(.82,.55,0).normalized(),6,.7,LIGHT]
	])
	var lighter := []
	for x in 5:
		lighter.append([Vector3(-24+x*2,-1,42),ROD,17,2.4,WORN if x<4 else STEEL])
		lighter.append([Vector3(-24+x*2,2,42),ROD,1,2.6,DARK])
	_piece(m.hips,m,lighter)

# The waistband rides the pelvis while the jacket rolls with the shoulders.
static var waistband:ArrayMesh
static func _finish_vic(m) -> void:
	var belt:=MeshInstance3D.new()
	belt.name="Waistband"
	belt.material_override=m.finish
	m.hips.add_child(belt)
	if not waistband:
		var layers:=preload("res://world/garment_layers.gd")
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for band in [[5.,15.,Color(.71,.52,.38)],[12.,14.,Color(1.,.86,.72)]]:
			var pairs:=[]
			for i in 37:
				var a:=TAU*i/36.
				var r:float=1. if band[0]>10. else 0.
				var p:=Vector3(-5.-(43.+r)*cos(a),2.7*sin(a+.85)-1.8*cos(a), (48.+r)*sin(a))
				pairs.append([p+Vector3.UP*band[0],p+Vector3.UP*band[1]])
			layers._strip(st,pairs,band[2])
		for side in [-1.,1.]:
			layers._strip(st,[[Vector3(-51,10,8.*side),Vector3(-51,10,6.*side)],
				[Vector3(-51,19,8.*side),Vector3(-51,19,6.*side)]],WORN,true)
			layers._strip(st,[[Vector3(-51,10,0),Vector3(-51,19,0)],
				[Vector3(-51,10,6.*side),Vector3(-51,19,6.*side)]],DARK,true)
		st.index()
		waistband=st.commit()
	belt.mesh=waistband
