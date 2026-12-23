extends SceneTree
## Developer map of the continuous night route. No session, savegame or player map is modified.
const Trail=preload("res://raid/trail.gd")
const Route=preload("res://raid/trail_run.gd")
const Roads=Route.Roads
const Content=preload("res://core/content.gd")

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Provide an output directory after --")
		quit(2)
		return
	var dir:=args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var file:=FileAccess.open(dir.path_join("atlas.json"),FileAccess.WRITE)
	if not file:
		quit(2)
		return
	var nodes:={}
	var sites:=Content.table("night").places as Dictionary
	var main_width:=0
	for id in Trail.SEGMENTS:
		var row:Dictionary=Trail.SEGMENTS[id]
		var section:Dictionary=Route.Layout.sections[id]
		var site:String=row.site
		var pos:Array=row.map
		nodes[id]=[row.name,pos[0],pos[1],section.base,section.top,section.get("climb",""),section.has("drop"),sites[site].name if site!="" else "",section.scene,row.zone,
			row.get("wing",""),row.get("role",""),row.get("floor"),row.get("building",""),row.left,row.right]
		if not row.has("wing") and pos[1]==1:
			main_width+=row.right-(Trail.HOME_X if id==Trail.HOME else row.left)
	var edges:=[]
	for edge in Trail.EDGES: edges.append([edge.a,edge.b,edge.kind,edge.name,edge.latch])
	var roads:=[]
	var climbs:={}
	var cells:=0
	var levels:={}
	var lifts:=0
	var locks:=0
	for line in Roads.LINKS.size():
		var base:int=Route.Layout.sections[Roads.LINKS[line][0]].east
		var stops:=[]
		for zone in Roads.COUNT/Roads.SPAN:
			var deck:=[]
			var bins:=[]
			var key:String=Route.Yards.find_site(line,zone*Roads.SPAN)
			var machine:Dictionary=Route.Yards.SITES.get(key,{})
			for step in Roads.SPAN:
				var index:int=zone*Roads.SPAN+step
				var r:={"line":line,"index":index}
				if Roads.bin_id(r)!="": bins.append(step)
				var row:=Route.Decks.profile(r,index)
				if row.is_empty(): continue
				cells+=1
				levels[base+row.offset]=levels.get(base+row.offset,0)+1
				if row.stairs:
					climbs[row.climb]=climbs.get(row.climb,0)+1
				if row.head: deck.append([step,0,row.offset,row.climb,""])
				if row.tail:
					deck.back()[1]=step
					deck.back()[4]=row.climb
				if not row.stairs and step in [19,45]: lifts+=1
			var job:=[]
			if machine:
				locks+=1
				job=[key,machine.via,machine.work.back()[0],machine.work.size(),Route.Yards.Puzzles.CONFIG.has(key)]
			stops.append([Roads.name_of({"line":line,"index":zone*Roads.SPAN}),deck,bins,job])
		roads.append([Roads.NAMES[line],Roads.LINKS[line],base,stops])
	var bypass:=[]
	for id in Route.Access.DOORS:
		var door:Dictionary=Route.Access.DOORS[id]
		for way in ["pipe","drain"]:
			if door.has(way): bypass.append([id,door.to,way])
	var result:={"nodes":nodes,"roads":roads,"edges":edges,"zones":Trail.ZONES,"bypass":bypass,
		"span":Roads.SPAN,"width":Roads.WIDTH,"lineWidth":Roads.COUNT*Roads.WIDTH,"platform":Roads.PLATFORM,
		"inside":Trail.Routes.PAIRS,
		"hubs":Roads.HUBS,"spurs":Roads.SPUR_STOPS,"direct":Roads.SHORT_COUNT*Roads.WIDTH,
		"mainWidth":main_width+Roads.SHORT_COUNT*Roads.WIDTH*roads.size(),"levels":levels,"cells":cells,"lifts":lifts,"locks":locks,"climbs":climbs}
	file.store_string(JSON.stringify(result))
	file.close()
	print("Atlas ",nodes.size()," areas, ",edges.size()," links, ",cells," deck cells, ",lifts," lifts, ",locks," machinery, ",levels," ",climbs)
	quit()
