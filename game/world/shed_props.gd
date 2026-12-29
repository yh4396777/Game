extends RefCounted
## 验货棚的道具按米制作。金属包边和正面的彩绘共用轮廓。
const BRASS=preload("res://art/pickup/steel.gdshader")
const GRAIN=preload("res://art/anatomy/oiled_hide.png")
const DIAL=preload("res://art/pickup/dial.png")
const ORBIT=preload("res://art/pickup/orbit.png")

static func paint(tone:String,shine:=false)->Material:
	if shine:
		var light:=StandardMaterial3D.new()
		light.albedo_color=Color(tone)
		light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		return light
	var skin:=ShaderMaterial.new()
	skin.shader=BRASS
	skin.set_shader_parameter("hide",GRAIN)
	skin.set_shader_parameter("tone",Color(tone))
	return skin

static func ink(sheet:Texture2D)->ShaderMaterial:
	var coat:=paint("ffffff") as ShaderMaterial
	coat.set_shader_parameter("cover",sheet)
	coat.set_shader_parameter("painted",true)
	return coat

static func mount(parent:Node,at:Vector3,shape:Mesh,mat:Material)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=shape
	part.material_override=mat
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position=at
	parent.add_child(part)
	return part

static func block(parent:Node,at:Vector3,d:Vector3,mat:Material)->MeshInstance3D:
	var shape:=BoxMesh.new()
	shape.size=d
	return mount(parent,at,shape,mat)

static func collar(parent:Node,at:Vector3,top:float,height:float,bottom:float,mat:Material)->MeshInstance3D:
	var shape:=CylinderMesh.new()
	shape.radial_segments=24
	shape.top_radius=top
	shape.bottom_radius=bottom
	shape.height=height
	return mount(parent,at,shape,mat)

static func span(parent:Node,a:Vector3,b:Vector3,r:float,end:float,mat:Material)->MeshInstance3D:
	var part:=collar(parent,(a+b)*.5,end,a.distance_to(b),r,mat)
	part.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	return part

static func oval(parent:Node,at:Vector3,d:Vector3,mat:Material)->MeshInstance3D:
	var shape:=SphereMesh.new()
	shape.radius=.5
	shape.height=1.
	shape.radial_segments=20
	shape.rings=10
	var part:=mount(parent,at,shape,mat)
	part.scale=d
	return part

static func _triangle(b:SurfaceTool,a:Vector3,c:Vector3,d:Vector3,sign_z:float,uv0:=Vector2.ZERO,uv1:=Vector2.ZERO,uv2:=Vector2.ZERO)->void:
	var normal:=(c-a).cross(d-a).normalized()
	if sign_z*normal.z<0.: normal=-normal
	b.set_normal(normal)
	b.set_uv(uv0)
	b.add_vertex(a)
	b.set_uv(uv1)
	b.add_vertex(c)
	b.set_uv(uv2)
	b.add_vertex(d)

## 图面取局部 XY，向下挤出。倒角按相邻边的法线算，不缩放整件道具。
static func shell(parent:Node,outline:PackedVector2Array,depth:float,bevel:float,metal:Material,face:Material=null,tex:=PackedVector2Array())->MeshInstance3D:
	var b:=SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=outline.size()
	var clockwise:=Geometry2D.is_polygon_clockwise(outline)
	var signum:=-1. if clockwise else 1.
	var rim:=PackedVector2Array()
	for i in n:
		var a:=outline[i-1].direction_to(outline[i]).orthogonal()
		var c:=outline[i].direction_to(outline[(i+1)%n]).orthogonal()
		rim.append(outline[i]+(a+c)*signum*bevel/maxf(.7,1.+a.dot(c)))
	var v:=PackedVector3Array()
	for k in 4:
		var z:float=[depth,depth-bevel,bevel,0.][k]
		for i in n:
			var at:=outline[i] if k==0 or k==3 else rim[i]
			v.append(Vector3(at.x,at.y,z))
	for i in n:
		var j:=(i+1)%n
		var left:=j if clockwise else i
		var right:=i if clockwise else j
		for layer in 3:
			_triangle(b,v[left],v[left+n],v[right],0.)
			_triangle(b,v[right],v[left+n],v[right+n],0.)
			left+=n
			right+=n
	var indices:=Geometry2D.triangulate_polygon(outline)
	for i in range(0,indices.size(),3):
		_triangle(b,v[indices[i]+n*3],v[indices[i+1]+n*3],v[indices[i+2]+n*3],-1.)
	var shape:ArrayMesh
	if face:
		shape=b.commit()
		b=SurfaceTool.new()
		b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var c:=indices[i+1]
		var d:=indices[i+2]
		if face:
			_triangle(b,v[a],v[c],v[d],1.,tex[a],tex[c],tex[d])
		else:
			_triangle(b,v[a],v[c],v[d],1.)
	shape=b.commit(shape)
	var part:=mount(parent,Vector3.ZERO,shape,null)
	part.set_surface_override_material(0,metal)
	if face: part.set_surface_override_material(1,face)
	return part

static func octagon(w:float,h:float,cut:float)->PackedVector2Array:
	var x:=w*.5
	var y:=h*.5
	return PackedVector2Array([Vector2(-x+cut,y),Vector2(x-cut,y),Vector2(x,y-cut),Vector2(x,-y+cut),Vector2(x-cut,-y),Vector2(-x+cut,-y),Vector2(-x,-y+cut),Vector2(-x,y-cut)])

static func pad(parent:Node,at:Vector3,d:Vector3,corner:float,bevel:float,metal:Material)->MeshInstance3D:
	var part:=shell(parent,octagon(d.x,d.z,corner),d.y,bevel,metal)
	part.position=at
	part.rotation.x=-PI*.5
	return part

static func _rail_coat(parent:Node,raw:Array,depth:float,outer:Material,face:Material)->void:
	var p:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in range(0,raw.size(),2):
		var sample:=Vector2(raw[i],raw[i+1])
		uv.append(sample/Vector2(1536.,1024.))
		p.append((sample-Vector2(567,184))*Vector2(.00068,-.00068))
	var part:=shell(parent,p,depth,.0025,outer,face,uv)
	part.position.z=-depth*.5

static func cannon(rail:Node3D,cell:Material,ready:Material)->void:
	var ferrite:=paint("273638")
	var aged:=paint("8a806b")
	var grip:=paint("192026")
	var face:=ink(ORBIT)
	# 后套在手腕里，两个长导轨从线圈上下穿出。
	for z in [-.026,.026]:
		span(rail,Vector3(-.035,.002,z),Vector3(.096,.002,z),.011,.011,grip)
	for i in 7:
		var r:=.046-.0025*i
		span(rail,Vector3(-.01+i*.015,0,0),Vector3(.004+i*.015,0,0),r,r+.003,aged if i in [1,5] else ferrite)
	_rail_coat(rail,[511,118,564,119,579,161,627,125,643,153,638,191,597,223,573,249,512,245,505,221],.078,ferrite,face)
	_rail_coat(rail,[285,129,310,118,401,101,506,114,526,130,531,158,516,174,512,216,484,252,428,270,276,251,242,232,296,234,328,211,394,211,445,131,488,131,484,120,412,118,389,139,330,143,305,157],.094,aged,face)
	_rail_coat(rail,[60,175,79,146,298,122,330,133,306,175],.063,ferrite,face)
	_rail_coat(rail,[59,190,303,193,321,211,296,234,238,231,72,217],.063,ferrite,face)
	for side in [-1.,1.]:
		span(rail,Vector3(-.327,.011*side,0.),Vector3(-.122,.011*side,0.),.007,.008,grip)
		span(rail,Vector3(-.333,.004*side,.021),Vector3(-.123,.004*side,.021),.0014,.0024,cell)
		span(rail,Vector3(-.09,.039*side,0.),Vector3(.079,.026*side,0.),.009,.006,aged)
	for i in 13:
		var a:=-.184+i*.0065
		var r:=.021+.013*smoothstep(-.184,-.113,a)
		span(rail,Vector3(a,0,0),Vector3(a+.0065,0,0),r,r+.001,ferrite if i%3 else cell)
	for i in 3:
		var x:=-.072+i*.0114
		pad(rail,Vector3(x,-.002,.046),Vector3(.006,.002,.009),.001,.0008,ready).rotation.x=0.
