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
	return Vector3(-33.+3.8*t+1.4*t*t,35.1+7.8*sin(a)*radius+.45*t,(13.45+10.6*t)*side)

# A pair of curved lenses is necessary when the profile drawing is seen
# frontally. The bridge sits in front of the nose with arms at ear height.
static func _glasses(m) -> void:
	var piece:=MeshInstance3D.new()
	piece.name="Glasses"
	m.head.add_child(piece)
	piece.material_override=m.complexion
	if eyewear:
		piece.mesh=eyewear
		return
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim:=Color(.14,.10,.058,0.)
	for side in [-1.,1.]:
		for i in 24:
			var a:=TAU*i/24.
			var b:=TAU*(i+1)/24.
			var p:=_lens(a,side,1.)
			var q:=_lens(b,side,1.)
			var r:=_lens(a,side,1.115)
			var s:=_lens(b,side,1.115)
			mesh.set_color(Color(.72,.77,.82,.0))
			for v:Vector3 in [_lens(0.,side,0.),p,q]:
				mesh.set_uv(Vector2(.236+(absf(v.z)-13.)*.0023,.355-(v.y-35.)*.0048))
				mesh.set_normal(Vector3(-1.,(v.y-35.)*.045,v.z*.027).normalized())
				mesh.add_vertex(v)
			mesh.set_color(rim)
			mesh.set_uv(Vector2(-1,0))
			for v:Vector3 in [p,q,r,r,q,s]:
				mesh.set_normal(Vector3(-.6,sin(a),side*cos(a)).normalized())
				mesh.add_vertex(v)
		for segment in [[Vector3(-36,37,0),Vector3(-35,37,side*4.)],
				[Vector3(-29,38,side*24.),Vector3(4,40,side*28.)]]:
			var d:=Vector3.UP*.72
			var p:Vector3=segment[0]
			var q:Vector3=segment[1]
			mesh.set_normal(Vector3(-.6,.5,side).normalized())
			for v in [p-d,p+d,q+d,q+d,q-d,p-d]: mesh.add_vertex(v)
	mesh.index()
	eyewear=mesh.commit()
	piece.mesh=eyewear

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
		for i in 16:
			var a := TAU*i/16.
			var b := TAU*(i+1)/16.
			var p := radius*(cos(a)*u+sin(a)*v)
			var q := radius*(cos(b)*u+sin(b)*v)
			mesh.set_color(color)
			mesh.set_normal((p+q).normalized())
			for pt in [p-h,p+h,q+h,q+h,q-h,p-h]: mesh.add_vertex(center+pt)
			for side in [-1.,1.]:
				mesh.set_normal(axis*side)
				for pt in [Vector3.ZERO,p,q]: mesh.add_vertex(center+pt+h*side)
	mesh.index()
	var body := MeshInstance3D.new()
	body.mesh = mesh.commit()
	body.material_override = m.surface
	parent.add_child(body)

static func attach(m) -> void:
	_glasses(m)
	var arm := [
		[Vector3(0,0,17),AXLE,5,14,DARK],
		[Vector3(0,0,20),AXLE,3,11,STEEL],
		[Vector3(0,0,22),AXLE,3,6,WORN],
		[Vector3(-1,-16,0),ROD,7,19,STEEL],
		[Vector3(-2,-18,0),ROD,3,19.6,DARK],
		[Vector3(-2,-38,13),ROD,37,4,STEEL],
		[Vector3(-11,-36,9),Vector3(-.09,1,0).normalized(),34,3,WORN],
		[Vector3(7,-36,9),Vector3(.09,1,0).normalized(),34,3,LIGHT],
		[Vector3(-2,-56,0),ROD,10,16,STEEL],
		[Vector3(-2,-57,0),ROD,4,16.5,DARK],
		[Vector3(-2,-67,0),ROD,10,11,WORN]
	]
	_piece(m.joints.Sleeve1,m,arm)
	var fingers := [[Vector3(-1,-13,8),AXLE,4,10,STEEL]]
	for n in 4:
		fingers.append([Vector3(-9+n*5,-24,6),AXLE,3,2.3,WORN])
		_piece(m.joints["Finger1_"+str(n)],m,[[Vector3(0,-11,4),ROD,9,1.9,STEEL]])
	_piece(m.joints.Hand1,m,fingers)
	# The hands of the stopped watch are part of its case, never the game clock.
	_piece(m.joints["Sleeve-1"],m,[
		[Vector3(-2,-65,0),ROD,10,16,DARK],
		[Vector3(-2,-65,-17),AXLE,5,10,WORN],
		[Vector3(-2,-65,-20),AXLE,2,8,LIGHT],
		[Vector3(-2,-65,-21.5),AXLE,1,6,DARK],
		[Vector3(-4,-63,-22),Vector3(.7,-.7,0).normalized(),6,1,LIGHT],
		[Vector3(.5,-63.6,-22),Vector3(.82,.55,0).normalized(),6,.7,LIGHT]
	])
	var lighter := []
	for x in 5:
		lighter.append([Vector3(-24+x*2,-1,42),ROD,17,2.4,WORN if x<4 else STEEL])
		lighter.append([Vector3(-24+x*2,2,42),ROD,1,2.6,DARK])
	_piece(m.hips,m,lighter)
