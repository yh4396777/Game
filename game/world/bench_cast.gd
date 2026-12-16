extends Node3D
## Bevelled solid and open castings. A rim has an actual return and inner
## wall; the open centre remains accessible to both the eye and picking.
enum { MATTE, METAL, WOOD, CLOTH, VINYL, ENAMEL, SCALE }
const Z := Vector3.BACK
const X := Vector3.RIGHT
const Y := Vector3.UP
const SKIN = preload("res://world/bench_finish.gdshader")
const FACE = preload("res://fonts/HarborSC.ttf")
static var _dies := {}
static var _patina: ImageTexture
var _finishes := {}

func _finish(tint: String, coat: int) -> ShaderMaterial:
	var key := tint+str(coat)
	if _finishes.has(key): return _finishes[key]
	if not _patina:
		var noise := FastNoiseLite.new()
		noise.seed=1986
		noise.frequency=.049
		noise.noise_type=FastNoiseLite.TYPE_SIMPLEX
		noise.fractal_octaves=5
		noise.fractal_gain=.61
		var img:=noise.get_seamless_image(256,256)
		img.generate_mipmaps()
		_patina=ImageTexture.create_from_image(img)
	var m:=ShaderMaterial.new()
	m.shader=SKIN
	m.set_shader_parameter("pigment",Color(tint))
	m.set_shader_parameter("patina",_patina)
	m.set_shader_parameter("finish",coat)
	_finishes[key]=m
	return m

static func _section(size: Vector2, r: float, steps: int) -> PackedVector2Array:
	var out:=PackedVector2Array()
	var mid:=size*.5-Vector2.ONE*r
	for c in 4:
		var p:=Vector2(mid.x if c in [0,3] else -mid.x,mid.y if c<2 else -mid.y)
		for i in steps+1:
			out.append(p+Vector2.from_angle((c+float(i)/steps)*PI*.5)*r)
	return out

static func _edge(st: SurfaceTool, path: PackedVector2Array, a: Vector4, b: Vector4, steps: int) -> void:
	# Profiles contain: inset, Z position, normal angle and exposed metal.
	# The last vertex on each corner joins the next one along a flat edge.
	for i in path.size():
		var k:=(i+1)%path.size()
		if path[i].is_equal_approx(path[k]): continue
		for n in [0,1,2,2,1,3]:
			var v:=i if n<2 else k
			var j:=a if n%2==0 else b
			var along:=Vector2.from_angle((floorf(float(v)/(steps+1))+(v%(steps+1))/float(steps))*PI*.5)
			var p:=path[v]-along*j.x
			st.set_normal(Vector3(along.x*cos(j.z),along.y*cos(j.z),sin(j.z)))
			st.set_uv(Vector2(j.w,0.))
			st.add_vertex(Vector3(p.x,p.y,j.y))

static func _casting(size: Vector3, radius: float, wall: float, bevel: float) -> ArrayMesh:
	var key:=[size,radius,wall,bevel]
	if _dies.has(key): return _dies[key]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h:=size.z*.5
	var r:=clampf(radius,.00001,minf(size.x,size.y)*.5)
	var b:=minf(bevel,minf(r*.75,h*.87))
	if wall>0.: b=minf(b,wall*.4)
	var steps:=14 if r>.2 else 5
	var path:=_section(Vector2(size.x,size.y),r,steps)
	var q:=PI*.5
	var profiles:=[
		Vector4(b,-h,-q,.05),
		Vector4(b*.29,-h+b*.29,-q*.5,1.),
		Vector4(0.,-h+b,0.,.08),
		Vector4(0.,h-b,0.,.08),
		Vector4(b*.29,h-b*.29,q*.5,1.),
		Vector4(b,h,q,.05)]
	for i in profiles.size()-1:
		_edge(st,path,profiles[i],profiles[i+1],steps)
	if wall>0.:
		# Hold the flat faces square when wall thickness exceeds corner radius.
		var inner:=_section(Vector2(size.x,size.y)-2.*wall*Vector2.ONE,maxf(.001,r-wall),steps)
		var outer:=_section(Vector2(size.x,size.y)-2.*b*Vector2.ONE,r-b,steps)
		for i in path.size():
			var k:=(i+1)%path.size()
			for side in [-1.,1.]:
				st.set_normal(Z*side)
				st.set_uv(Vector2.ZERO)
				var flat:=[outer[i],inner[i],outer[k],outer[k],inner[i],inner[k]]
				if side<0.: flat.reverse()
				for p: Vector2 in flat: st.add_vertex(Vector3(p.x,p.y,side*h))
		_edge(st,inner,Vector4(0.,h,PI,.1),Vector4(0.,-h,PI,.1),steps)
	else:
		for side in [-1.,1.]:
			st.set_normal(side*Z)
			st.set_uv(Vector2.ZERO)
			for i in path.size():
				var k:=(i+1)%path.size()
				if path[i].is_equal_approx(path[k]): continue
				for v: int in [i,-1,k] if side>0. else [k,-1,i]:
					var p:=Vector2.ZERO
					if v>=0:
						var u:=floorf(float(v)/(steps+1))+(v%(steps+1))/float(steps)
						p=path[v]-b*Vector2.from_angle(u*q)
					st.add_vertex(Vector3(p.x,p.y,h*side))
	st.index()
	_dies[key]=st.commit()
	return _dies[key]

func _shape(parent: Node3D, at: Vector3, mesh: Mesh, tint: String, coat: int) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=_finish(tint,coat)
	node.position=at
	parent.add_child(node)
	return node

func _block(parent: Node3D, at: Vector3, size: Vector3, tint: String, r:=.008, coat:=MATTE, wall:=0., bevel:=.035) -> MeshInstance3D:
	return _shape(parent,at,_casting(size,r,wall,bevel),tint,coat)

func _disc(parent: Node3D, at: Vector3, r: float, depth: float, tint: String, coat:=METAL, wall:=0.) -> MeshInstance3D:
	return _block(parent,at,Vector3(r*2,r*2,depth),tint,r,coat,wall,.023)

func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, tint: String, coat:=METAL) -> MeshInstance3D:
	var node:=_disc(parent,(a+b)*.5,r,a.distance_to(b),tint,coat)
	node.quaternion=Quaternion(Z,a.direction_to(b))
	return node

func _ink(parent: Node3D, at: Vector3, caption: String, size: float, tint: String, back:=false) -> Label3D:
	var ink:=Label3D.new()
	ink.text=caption
	ink.font=FACE
	ink.font_size=54
	ink.pixel_size=size/54.
	ink.modulate=Color(tint)
	ink.position=at
	ink.outline_size=0
	ink.double_sided=false
	ink.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	ink.alpha_scissor_threshold=.32
	ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if back: ink.rotation.y=PI
	parent.add_child(ink)
	return ink

func _pivot(parent: Node3D, where: Vector3) -> Node3D:
	var joint:=Node3D.new()
	joint.position=where
	parent.add_child(joint)
	return joint
