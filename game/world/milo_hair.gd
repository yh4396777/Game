extends MeshInstance3D
## 湿头发贴着同一个头模，额前发尖沿着弧线散开，发根埋进原来的头壳。
static var locks:ArrayMesh
static var _next:=0
var comb:=ShaderMaterial.new()

func _init()->void:
	name="WetLocks"
	if not locks: locks=_shape()
	mesh=locks
	comb.shader=preload("res://art/pickup/oil_hair.gdshader")
	material_override=comb
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func pose(t:float,light:float)->void:
	comb.set_shader_parameter("wind",.33*sin(t*3.5)+.23*cos(t*2.36))
	comb.set_shader_parameter("light",light)

static func _shape()->ArrayMesh:
	_next=0
	var pen:=SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rnd:=RandomNumberGenerator.new()
	rnd.seed=132
	# 一侧头发被耳机压过，额前留出两条分缝。
	for i in 19:
		var z:float=[-18.9,-17.,-14.1,-13.4,-12.,-11.4,-7.,-6.,-4.2,-1.,1.3,3.,4.,8.2,10.5,12.,14.7,17.2,19.3][i]
		var rim:=absf(z/20.)
		var edge:=rim*rim*11.
		var tail:float=[34.,31.,40.,39.,45.,43.,42.,36.,39.,38.,42.,40.,37.,41.,45.,42.,35.,34.,34.][i]
		var a:=Vector3(-2.+edge,66.-.95*edge,z*.76)
		var b:=Vector3(-24.+.43*edge,80.-edge,z*.56+3.)
		var c:=Vector3(-36.+edge,58.-edge,z*1.15-9.+rnd.randf_range(-5.,6.))
		var d:=Vector3(-28.2+.87*edge,tail+1.337*cos(i*2.33),z*1.08+rnd.randf_range(-4.,4.))
		_tuft(pen,rnd,a,b,c,d,rnd.randf_range(1.68,3.48))
	for side:float in [-1.,1.]:
		for i in 9:
			var t:=i/9.
			var a:=Vector3(8.-20.*t,64.-13.*t,side*(11.+3.*t))
			var b:=Vector3(2.-25.*t,69.-13.*t,side*(22.+2.*t))
			var c:=Vector3(-3.-18.*t,48.-8.*t,side*25.)
			var d:=Vector3(-7.-9.*t,27.+rnd.randf_range(-2.,12.),side*(20.6+.8*t))
			_tuft(pen,rnd,a,b,c,d,2.36)
		for i in 13:
			var t:=i/12.
			_tuft(pen,rnd,Vector3(1.,60.,side*8.),Vector3(24.,64.-12.*t,side*(23.-15.*t)),Vector3(22.+12.*t,36.,side*(21.-17.*t)),Vector3(15.+9.*t,18.+rnd.randf_range(-7.,8.),side*(17.-16.*t)),3.11)
	return pen.commit()

static func _tuft(pen:SurfaceTool,rng:RandomNumberGenerator,a:Vector3,b:Vector3,c:Vector3,d:Vector3,width:float)->void:
	for j in 5:
		var base:=Vector3.ZERO if j==0 else Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.8,.8),rng.randf_range(-1.,1.))
		var end:=base*rng.randf_range(1.81,4.42)
		var shade:=rng.randf_range(.23,.89)
		var col:=Color(rng.randf(),shade,rng.randf())
		var size:=width if j==0 else rng.randf_range(.10,.49)
		var angle:=rng.randf_range(-.73,.73)
		var n:=Vector3.FORWARD.rotated(Vector3.UP,angle)
		var start:=_next
		_next+=17*6
		for k in 17:
			var t:=k/16.
			var h:=1.-t
			var p:=a*h*h*h+3.*b*h*h*t+3.*c*h*t*t+d*t*t*t+base*h+end*t
			var axis:=((b-a)*h*h+2.*(c-b)*t*h+(d-c)*t*t).normalized()
			var r:=size*maxf(.012,pow(1.-t,.66)*(.81+sin(t*PI)*.75))
			n=n.slide(axis).normalized()
			var bin:=axis.cross(n)
			for facet in 6:
				var phi:=facet*TAU/6.
				var normal:=(n*cos(phi)+bin*1.54*sin(phi)).normalized()
				pen.set_normal(normal)
				pen.set_uv(Vector2(facet/6.,t))
				pen.set_color(col)
				pen.add_vertex(p+r*(n*cos(phi)+.59*bin*sin(phi)))
				if k==0: continue
				var x:=start+(k-1)*6+facet
				var y:=x+1 if facet<5 else x-5
				for v in [x,x+6,y,y,x+6,y+6]: pen.add_index(v)
