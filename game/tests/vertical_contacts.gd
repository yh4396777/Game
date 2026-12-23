extends "res://tests/trail_access.gd"
## 从实际人物视口量取接触误差。不读 IK 的目标、缓存或求解结果字段。
const Routes=preload("res://raid/vertical_routes.gd")
const Props=preload("res://world/vertical_props.gd")
var samples:={}
var rims:={}
var offset:=Vector2.ZERO

func projected(part:Node3D,local:Vector3) -> Vector2:
	var b=g.world.building
	var px:Vector2=b.camera.unproject_position(part.to_global(local))
	return b._image.position+(px-Vector2(b.view.size)*.5)*b._image.scale-offset

func bottom(boot:Node3D) -> float:
	# 实际裁片的底缘是圆弧，中心点命中不能保证鞋尖和鞋跟没有穿进地面。
	var part:MeshInstance3D=boot.get_child(0)
	if not rims.has(part.mesh):
		var rim:=PackedVector3Array()
		for v:Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y<=-17.8: rim.append(v)
		check(rim.size()>=24,"取得靴底网格")
		rims[part.mesh]=rim
	var y:=-INF
	for v in rims[part.mesh]: y=maxf(y,projected(part,v).y)
	return y

func measure(label:String,distance:float) -> void:
	var pair:Vector2=samples.get(label,Vector2.ZERO)
	samples[label]=Vector2(pair.x+1,maxf(pair.y,absf(distance)))

func probe(kind:String,dir:int,visited:Dictionary) -> void:
	var m=g.world
	var k=m.building.keeper
	var p:float=m.vertical_progress
	var feet:Vector2=m.player.position-offset
	if kind=="drop" and m.stair:
		if p>.28 and p<.7:
			for side in [-1,1]:
				var sole:=bottom(k.joints["Boot"+str(side)])
				check(sole<feet.y-2.,"跳落中段收腿")
		return
	# 入口用于转身握住，出口用于松手。只对实际承重区间要求锁定。
	if kind!="drop" and (p<.12 or p>.88): return
	var nearest_hand:=INF
	var nearest_sole:=INF
	var surface:=INF
	for side:int in [-1,1]:
		var hand:Node3D=k.joints["Hand"+str(side)].get_node("Palm")
		var boot:Node3D=k.joints["Boot"+str(side)]
		# 握轴由 anatomy.gdshaderinc 内的指节卷曲定义，位于掌心内侧。
		var palm:=projected(hand,Vector3(-1,-18,-11*side))
		var shoe:=projected(boot,Vector3(-13,-20,0))
		if kind in ["lift","escalator","drop"]:
			var deck:=Props.MAT
			if kind=="lift": deck=Props.cab(p)
			if kind=="escalator": deck=Props.incline(p)
			check(absf(shoe.x-deck.x)<10.,kind+" 双脚在踏板范围内")
			measure(kind+" sole",shoe.y-deck.y)
			measure(kind+" mesh",bottom(boot)-deck.y)
			if side==-m.facing and kind!="drop":
				var goal:=Props.handle(m.facing,p)
				if kind=="escalator":
					goal=Geometry2D.get_closest_point_to_segment(palm,Props.incline(0.)+Props.BELT,Props.incline(1.)+Props.BELT)
				nearest_hand=palm.distance_to(goal)
			continue
		if kind=="pipe":
			for i in range(3,10):
				var distance:=palm.distance_to(Props.rung(i))
				if distance<.02: visited[i]=side
				nearest_hand=minf(nearest_hand,distance)
		elif kind=="spiral" and side==dir:
			for i in 30:
				var near:=Geometry2D.get_closest_point_to_segment(palm,Props.banister(i),Props.banister(i+1))
				nearest_hand=minf(nearest_hand,palm.distance_to(near))
		var count:int={"pipe":5,"steps":12,"heap":6,"spiral":30}[kind]
		for i in count+1:
			var tread:=Props.incline(float(i)/count)
			if kind=="spiral": tread=Props.spiral(float(i)/count)
			if kind=="pipe": tread=Props.footrest(i)
			elif absf(shoe.x-tread.x)>5.: continue
			var d:=shoe.distance_to(tread) if kind=="pipe" else absf(shoe.y-tread.y)
			if d<nearest_sole:
				nearest_sole=d
				surface=bottom(boot)-tread.y
	if kind in ["pipe","lift","escalator","spiral"]: measure(kind+" grip",nearest_hand)
	if kind in ["steps","heap","spiral","pipe"]:
		measure(kind+" sole",nearest_sole)
		measure(kind+" mesh",surface)
	if kind=="spiral":
		var forward:Vector3=k.root.basis.orthonormalized()*Vector3.LEFT
		var tangent:=Vector3(-sin(TAU*1.5*p),0,cos(TAU*1.5*p))*dir
		check(forward.dot(tangent)>.75,"旋梯身体朝行进切线")

func ride(id:String,dir:int,drop:bool,close:bool) -> void:
	var m=g.world
	var row:Dictionary=Sections.sections[id]
	var kind:String="drop" if drop else row.climb
	offset=Vector2(row.drop if drop else row.stair,765-150*row.base)
	place(id,roundi(offset.x)+dir*Routes.SPAN[kind],row.base if dir>0 else row.top)
	g.s.run.patrols.clear()
	m.facing=-dir
	m.zoom=1.3 if close else .8
	m.stairs(dir,"drop" if drop else "normal")
	var visited:={}
	var dt:=1./60. if close else 1./30.
	for i in 320:
		m.navigate(dt,0,close)
		m.update_view(dt,true)
		if m.stair or drop: probe(kind,dir,visited)
		if not m.stair: break
	check(not m.stair and g.s.level==(row.top if dir>0 else row.base),id+" 走完通道")
	if kind=="pipe":
		check(visited.size()>=5 and -1 in visited.values() and 1 in visited.values(),"双手交替换箍")
	if drop:
		for i in 5:
			m.update_view(.02,true)
			probe(kind,dir,visited)
	m.update_view(.31,true)
	check(m.building._vertical.saved.is_empty(),id+" 离开通道已释放")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	for id in ["pump","chain","rooftank","silo","annex","lobby","rail","plaza","laundry","kite","beacon","underlight"]:
		for dir in [-1,1]: ride(id,dir,false,dir>0)
	for id in ["chain","photo","court"]: ride(id,-1,true,id=="photo")
	for key:String in samples:
		var measurement:Vector2=samples[key]
		print(key,"  n=",int(measurement.x),"  max=",measurement.y)
		check(measurement.x>15 and measurement.y<(.95 if key.ends_with("mesh") else .025),key+" 接触误差")
	check(samples.size()==18,"七类通路和四组握持")
	print("Vertical contacts ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)
