extends SceneTree
## 复用同一位排队演员，检查委托、取货与回访之间有没有借错脸或遗留头发。
const Keeper=preload("res://world/keeper_3d.gd")
const Faces=preload("res://world/cast_faces.gd")
const Story=preload("res://story/pickup.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func _initialize()->void:
	var story:=Story.new()
	var actor:=Keeper.new()
	root.add_child(actor)
	var prior:={}
	var skulls:={}
	var coats:={}
	var arrivals:Array=[
		story._guest("raincoat"),{"id":"dockworker"},story._guest("recovery"),
		story._guest("mother"),story._guest("daughter"),story._guest("offer"),
		story._guest("permit"),story._guest("return"),{"id":"coffee_rush"},
		{"id":"family"},{"id":"office"},{"id":"lan"},
		{"id":"pickup-milo","pickup":"milo"},{"id":"pickup-worker","pickup":"worker"}
	]
	for scene in Story.VISITS: arrivals.append(story._guest(scene))
	for code in Story.SALES: arrivals.append({"id":Story.SALES[code][0]})
	for guest:Dictionary in arrivals:
		var look:=Faces.key(guest)
		var expected:String=guest.id
		if guest.has("pickup"): expected="milo" if guest.pickup=="milo" else "dockworker"
		check(look==expected,guest.id+" 造型随本人")
		actor.as_guest("buyer",guest.id,look)
		var skull:Mesh=actor.head.get_node("Skull").mesh
		var coat:Mesh=actor.spine.get_node("Coat").mesh
		var layers:Mesh=actor.spine.get_node("Layers").mesh
		var identity:=[skull,coat,layers,actor.weave,actor.complexion.get_shader_parameter("features")]
		check(actor.head.has_node("CounterLocks")==(look=="milo"),look+" 发型不串到下一人")
		if prior.has(look):
			check(prior[look]==identity,look+" 取货或回访仍是同一人")
			continue
		check(not coats.has(coat),look+" 领肩独立裁剪")
		coats[coat]=look
		if look=="dockworker":
			check(identity[4].y>prior.milo[4].y+.4 and identity[4].x>prior.milo[4].x+.4,"工人保留鬓霜和胡茬")
		else:
			check(not skulls.has(skull),look+" 五官与发型独立")
			skulls[skull]=look
		var mesh:=skull.surface_get_arrays(0)
		var points:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=mesh[Mesh.ARRAY_INDEX]
		var clean:=not indices.is_empty() and indices.size()%3==0
		for i in indices:
			if i<0 or i>=points.size() or not points[i].is_finite():
				clean=false
				break
		check(clean,look+" 轮廓与分件索引")
		prior[look]=identity
	actor.free()
	print("Visitor profiles · ",checks," checks, ",failures," failed")
	quit(int(failures>0))
