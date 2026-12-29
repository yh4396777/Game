extends RefCounted
## 片头左耳后的快接头。电缆沿颅骨下行，末端沉进后颈，跟随头部转动。
static var _shell:ArrayMesh

static func fit(actor)->void:
	if not _shell:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var graphite:=Color("16171b")
		var steel:=Color("424d54")
		var brass:=Color("785332")
		var path:=Curve3D.new()
		path.bake_interval=.14
		path.add_point(Vector3(1.5,30.5,19.),Vector3.ZERO,Vector3(1.7,.2,3.5))
		path.add_point(Vector3(7.6,30.3,23.8),Vector3(-2.,.2,.05),Vector3(7.,-.6,.8))
		path.add_point(Vector3(17.,20.,21.8),Vector3(-2.,3.7,.1),Vector3(2.,-3.7,-2.1))
		path.add_point(Vector3(21.,13.,12.),Vector3(-1.,2.,3.),Vector3(1.,-3.,-3.))
		path.add_point(Vector3(11.,1.,4.),Vector3(5.,4.,1.))
		_sleeve(st,path,0.,path.get_baked_length(),1.12,graphite,12)
		_sleeve(st,path,0.,6.5,2.22,graphite)
		_sleeve(st,path,4.1,4.9,2.48,steel)
		_sleeve(st,path,5.,5.4,2.41,brass)
		_sleeve(st,path,5.9,10.1,2.18,steel,3)
		_sleeve(st,path,6.,6.45,2.34,graphite)
		_sleeve(st,path,9.25,9.96,2.32,graphite)
		_sleeve(st,path,10.2,14.,1.82,steel,3)
		_sleeve(st,path,13.,14.4,1.95,graphite)
		for i in 11:
			var s:=14.6+i*2.25
			_sleeve(st,path,s,s+1.78,1.36,Color("33363a"))
			_sleeve(st,path,s,s+.34,1.39,brass if i%3==0 else steel)
		_shell=st.commit()
	var link:=MeshInstance3D.new()
	link.name=&"EarLink"
	link.mesh=_shell
	link.material_override=actor.surface
	actor.head.add_child(link)

static func _sleeve(st:SurfaceTool,path:Curve3D,start:float,stop:float,r:float,ink:Color,n:=1)->void:
	var base:=int(st.get_meta(&"count",0))
	st.set_meta(&"count",base+10*(n+3))
	for i in n+3:
		var end:=i==0 or i==n+2
		var d:=lerpf(start,stop,clampf((i-1.)/n,0.,1.))
		var point:=path.sample_baked(d)
		var axis:=(path.sample_baked(d+.15)-path.sample_baked(d-.15)).normalized()
		var u:=axis.cross(Vector3(.05,.31,-1.)).normalized()
		var v:=axis.cross(u)
		for j in 10:
			var a:=TAU*j/10.
			var radial:=u*cos(a)+v*sin(a)
			st.set_uv(Vector2(-1.,0.))
			st.set_uv2(Vector2(5.,.78))
			st.set_color(Color(ink,0.))
			st.set_normal((axis*(-1. if i==0 else 1.)) if end else radial)
			st.add_vertex(point+radial*r*(.65 if end else 1.))
			if i==0: continue
			var k:=base+(i-1)*10
			var b:=k+(j+1)%10
			for idx in [k+j,k+j+10,b,b,k+j+10,b+10]: st.add_index(idx)
