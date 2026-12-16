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
	return Vector3(-32.+3.5*t+1.6*t*t,35.6+6.9*sin(a)*radius+.56*t,(13.1+10.5*t)*side)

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
		for segment in [[Vector3(-35,37,0),Vector3(-34,37,side*4.)],
				[Vector3(-27,38,side*23.),Vector3(4,40,side*28.)]]:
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
	_finish_vic(m)
	preload("res://world/garment_layers.gd").fit(m,"vic")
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

# The waistband rides the pelvis while the jacket rolls with the shoulders.
static var waistband:ArrayMesh
static var fringe:ArrayMesh
static func _finish_vic(m) -> void:
	var belt:=MeshInstance3D.new()
	belt.name="Waistband"
	belt.material_override=m.finish
	m.hips.add_child(belt)
	var hair:=MeshInstance3D.new()
	hair.name="Fringe"
	hair.material_override=m.complexion
	m.head.add_child(hair)
	if not waistband:
		var layers:=preload("res://world/garment_layers.gd")
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for band in [[8.,21.,Color(.48,.36,.28)],[18.,20.,Color(.73,.59,.43)]]:
			var pairs:=[]
			for i in 37:
				var a:=TAU*i/36.
				var r:float=1. if band[0]>10. else 0.
				var p:=Vector3(-5.-(43.+r)*cos(a),1.5*sin(a), (49.+r)*sin(a))
				pairs.append([p+Vector3.UP*band[0],p+Vector3.UP*band[1]])
			layers._strip(st,pairs,band[2])
		for side in [-1.,1.]:
			layers._strip(st,[[Vector3(-51,10,8.*side),Vector3(-51,10,6.*side)],
				[Vector3(-51,19,8.*side),Vector3(-51,19,6.*side)]],WORN,true)
			layers._strip(st,[[Vector3(-51,10,0),Vector3(-51,19,0)],
				[Vector3(-51,10,6.*side),Vector3(-51,19,6.*side)]],DARK,true)
		st.index()
		waistband=st.commit()
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for points in [
			[Vector3(13,66,1),Vector3(-8,69,3),Vector3(-25,61,5),Vector3(-34,50,6),Vector3(-35,41,5)],
			[Vector3(8,65,8),Vector3(-9,66,11),Vector3(-23,57,17),Vector3(-30,48,15),Vector3(-29,40,15)],
			[Vector3(-5,63,9),Vector3(-15,61,16),Vector3(-17,55,22),Vector3(-12,47,25),Vector3(-7,37,29)],
			[Vector3(-17,57,16),Vector3(-9,57,20),Vector3(3,54,27),Vector3(21,50,24),Vector3(33,43,18)],
			[Vector3(9,61,17),Vector3(23,58,16),Vector3(32,48,17),Vector3(37,37,8),Vector3(36,24,6)]]:
			for i in range(1,points.size()):
				for j in [0,1,2,2,1,3]:
					var k:int=i-1+j/2
					var p:Vector3=points[k]
					var w:=3.5*(1.-k/4.)
					var n:=Vector3(p.x,p.y-37.,p.z).normalized()
					var axis:Vector3=(points[i]-points[i-1]).normalized().cross(n)
					st.set_normal(n)
					st.set_color(Color(.72,.74,.77,0))
					st.set_uv(Vector2(.28+.115*k,.067+.064*(j%2)))
					st.add_vertex(p+axis*w*(-1. if j%2 else 1.))
		st.index()
		fringe=st.commit()
	belt.mesh=waistband
	hair.mesh=fringe
