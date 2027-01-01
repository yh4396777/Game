extends RefCounted
const Sites = preload("res://shop/placement.gd")
const City = preload("res://raid/districts.gd")
## Coordinates are foot positions. Both pointer and keyboard use the same targets.
const SHOP := {
	"till":[524,1,"收银台"], "door":[305,1,"临街门"], "shelf":[773,1,"货架"],
	"clock":[670,1,"墙钟"],
	"kitchen":[899,1,"后厨"], "yard":[1430,1,"后院"], "bed":[473,3,"卧室"],
	"book":[744,3,"港区日志"], "closet_home":[403,2,"装备柜"],
	"stairs_down":[903,3,"下楼"],
	"build":[656,2,"工坊"], "store":[534,0,"地下室"]
}
const RAID := {
	"exit":[320,1,"撤离"], "fridge":[496,1,"冰箱"], "relief":[808,1,"救济箱"],
	"pantry":[564,1,"碗橱"],
	"tools":[469,0,"工具箱"], "tank":[764,0,"水箱"], "closet":[411,2,"衣柜"],
	"locker":[725,2,"铁柜"], "radio":[576,2,"收音机"], "trunk":[1365,1,"旧车后备箱"]
}
const FERRY := {"exit":[1216,1,"撤离 · 栈桥"], "cold":[478,0,"冷藏室"],
	"office":[623,2,"办公室"], "galley":[651,1,"配餐台"],
	"phone":[326,2,"值班电话"],"referral":[564,3,"转诊簿"],"boarding":[1110,1,"末班渡船"]}
const DEPOT := {"exit":[298,0,"撤离 · 货梯"], "unload":[527,1,"卸货区"],
	"sealed":[669,0,"封存区"], "manifest":[522,2,"旧磅房"],
	"shelter":[714,3,"安置点"], "shipment":[797,1,"补给船"]}

# 图上的对象、圆标与点击共用同一块投影区域。工作面和操作时的站位分开。
const OBJECTS := {
	"till":Rect2(448,502,264,112), "clock":Rect2(649,481,42,43),
	"door":Rect2(266,482,72,131), "shelf":Rect2(714,503,101,110),
	"kitchen":Rect2(824,502,127,110), "yard":Rect2(1324,552,210,63),
	"bed":Rect2(362,247,212,66), "book":Rect2(659,235,171,78),
	"stairs_down":Rect2(850,169,89,145),
	"closet_home":Rect2(346,335,116,129), "build":Rect2(511,334,300,129),
	"store":Rect2(457,677,145,88), "fridge":Rect2(460,504,67,108),
	"pantry":Rect2(534,560,61,48),
	"relief":Rect2(755,549,108,60), "tank":Rect2(660,646,200,108),
	"tools":Rect2(430,704,79,57), "closet":Rect2(356,349,110,113),
	"locker":Rect2(697,365,58,97), "radio":Rect2(551,379,50,41),
	"trunk":Rect2(1363,505,115,99),
	"cold":Rect2(403,644,155,118), "office":Rect2(513,389,206,69),
	"referral":Rect2(516,228,117,84),"phone":Rect2(283,361,76,78),"boarding":Rect2(1087,508,85,96),
	"galley":Rect2(527,528,261,84), "unload":Rect2(415,520,235,94),
	"sealed":Rect2(608,645,135,118), "manifest":Rect2(425,376,177,83),
	"shelter":Rect2(606,208,186,102), "shipment":Rect2(744,544,103,70)
}

static func object_rect(s, id: String) -> Rect2:
	if id=="old_barrow": return preload("res://world/old_barrow.gd").STALL
	if id=="eaves_jug": return preload("res://world/old_barrow.gd").EAVES
	if s.flow.stage=="walk": return preload("res://world/threshold.gd").WALK_OBJECTS.get(id,Rect2())
	if id=="handover": return Rect2(582,498,52,111) if s.harbor.area=="ferry" else Rect2(699,508,48,48)
	if id=="roof_access": return s.facilities.Catalog.LADDER
	if s.away() and s.harbor.roaming and s.harbor.area=="street":
		var tr = s.harbor.trail
		var levels = s.harbor.TrailRun.Layout
		if id in s.harbor.TrailRun.Yards.Puzzles.LEVERS:
			var spot:=preload("res://raid/yards.gd").station(s,tr.road.index)
			if not spot or spot.done or spot.level!=s.level: return Rect2()
			var controls:Dictionary=s.harbor.TrailRun.Yards.Puzzles.points(spot)
			if not controls.has(id): return Rect2()
			return Rect2(controls[id][0]-38,665-150*s.level,76,100)
		if id=="street_fixture":
			var fixture:Dictionary=s.harbor.TrailRun.StreetLife.fixture(s)
			if fixture.get("kind")=="haul": return Rect2(fixture.x-52,653-150*s.level,104,112)
			if fixture: return Rect2(fixture.x-30,668-150*s.level,60,97)
			return Rect2()
		if id=="road_folk":
			var person:=preload("res://raid/road_folk.gd").point(s)
			if not person: return Rect2()
			return Rect2(person[0]+12,660-150*s.level,70,105)
		if id=="road_device": return Rect2(777,629-150*s.level,78,136)
		if id in ["level_up","level_down","level_drop","road_steps"]:
			var dir:int=s.harbor.TrailRun.Decks.change(s) if id=="road_steps" else (1 if id=="level_up" else -1)
			var path:Dictionary=s.harbor.TrailRun.Vertical.point(s,dir,"drop" if id=="level_drop" else "normal")
			if not path: return Rect2()
			var floor_y:float=765-150*s.level
			if path.kind=="drop": return Rect2(path.entry-14,floor_y-24,88,69)
			var span:float=absf(path.entry-path.exit)
			var width:=maxf(51.,span*.74)
			var center:float=lerpf(path.entry,path.x,.58)
			return Rect2(center-width*.5,floor_y-(124 if dir>0 else 45),width,128)
		if id=="exit": return Rect2(tr.HOME_X-47,496,94,119)
		if id.begins_with("street_contact_"):
			return Rect2(preload("res://shop/street_contacts.gd").places(s)[id][0]-34,500,68,115)
		if id.begins_with("waybox_"):
			var at:float=tr.Roads.spots(tr.road,s.level)[id][0]
			return preload("res://raid/receptacles.gd").reach(s.inv,id,Vector2(at,765-150*s.level))
		if id=="return_crates" and s.level==s.harbor.TrailRun.Crates.FLOOR and s.harbor.TrailRun.Crates.waiting(s): return preload("res://world/bakery_art.gd").PARKED
		if id in ["road_board","road_stop"]:
			# 站篷的乘车圆牌、站名和长凳。晾衣巷上层梯口不归站棚接手。
			var platform:int=tr.Roads.BOARD if id=="road_board" else tr.Roads.STOP_X
			return Rect2(platform-120,619-150*s.level,249,146)
		if id==s.harbor.TrailRun.Passage.NAME:
			var door:Array=s.harbor.TrailRun.Passage.place(s)
			return Rect2(door[0]-49,643-150*door[1],98,122) if door else Rect2()
		if id in tr.Roads.SPURS and tr.road:
			var portal:Dictionary=tr.Roads.portals(tr.road.line,tr.road.index)
			if portal.has(id): return Rect2(portal[id]-38,633-150*s.level,76,132)
		if id.begins_with("bypass_"):
			var route:Dictionary=s.harbor.TrailRun.Access.routes(s)[id]
			var height:=136 if id=="bypass_pipe" else 51
			return Rect2(route.x-39,765-150*route.level-height,78,height)
		if id=="wing_person":
			var p:Dictionary=tr.People.resident(s)
			return Rect2(p.x-34,652-150*p.level,68,113) if p else Rect2()
		if id.begins_with("case_"):
			var point:Array=tr.Cases.points(s).get(id,[])
			if not point: return Rect2()
			return Rect2(point[0]-51,765-150*point[1]-123,102,123)
		if id.begins_with("story_"): return tr.stories.bounds(s,id)
		if id=="path_site": return Rect2(tr.current().door-46,624-150*levels.base(tr.at),92,141)
		if id.begins_with("trail_box_"):
			return preload("res://raid/receptacles.gd").reach(s.inv,id,Vector2(tr.current().box,765-150*levels.sections[tr.at].box))
		if id.begins_with("trail_"):
			var gate: Dictionary=tr.gates()[id]
			var y:float=765.-150.*levels.floor_at(tr.at,gate)
			if gate.latch=="anchor": return Rect2(gate.x-53,y-134,106,134)
			if gate.latch=="sewer_inside": return Rect2(gate.x-48,y-93,96,93)
			return Rect2(gate.x-42,652-150*levels.floor_at(tr.at,gate),84,113)
	if id.begins_with("unit_"): return s.facilities.bounds(id)
	if id=="till" and s.inv.sale_locations(true).size()>3: return Rect2(448,502,264,61)
	if not s.away() and s.flow.modern:
		if id=="bed": return Rect2(225,401,119,64)
		if id=="book": return Rect2(304,360,42,33)
	if id=="exit" and s.harbor.area=="street": return Rect2(s.run.exit_x-47,496,94,119)
	if id=="exit": return Rect2(s.run.exit_x-35,765-150*s.run.exit_level-112,70,112)
	if id=="sail": return Rect2(1117,369,209,246)
	if id=="to_street" and s.harbor.area=="pier": return Rect2(501,441,148,174)
	if id=="boat": return Rect2(s.harbor.LANDING-37,355,74,110)
	if id.begins_with("rope_"):
		var site:=id.trim_prefix("rope_")
		return Rect2(s.harbor.lines.SITES[site].x+s.harbor.lines.REACH-33,479,66,114)
	if id=="shore": return Rect2(s.harbor.FORESHORE-45,554,90,61)
	if id.begins_with("via_"):
		var gate:Dictionary=s.harbor.Passages.gates(s).get(id,{})
		if gate.is_empty(): return Rect2()
		return Rect2(gate.pos[0]-38,765-gate.pos[1]*150-120,76,120)
	if id=="shortcut_home": return Rect2(s.harbor.BRIDGES[s.harbor.area]-37,525,74,90)
	if id=="to_street": return Rect2(s.harbor.BACK_DOORS[s.harbor.area]-32,512,64,103)
	if id.begins_with("to_"):
		var dest := id.trim_prefix("to_")
		var point:Array=s.harbor.Passages.entrance(s,dest)
		return Rect2(point[0]-45,645-point[1]*150,90,120)
	if id.begins_with("fix_"): return Rect2(s.harbor.BRIDGES[s.harbor.area]-37,537,74,78)
	if id.begins_with("vertical_"): return s.harbor.Vertical.bounds(s,id)
	if s.away() and City.SITES.has(s.harbor.area): return City.bounds(s.harbor.area,id)
	var kind := "waterworks" if id=="yard" and s.day.waterworks and Sites.site(s,"waterworks")=="pier" else id
	if kind in ["waterworks","store"] and Sites.built(s,kind):
		return preload("res://world/machines.gd").area(kind,Sites.site(s,kind))
	return OBJECTS.get(id,Rect2())

static func get_map(s) -> Dictionary:
	var map: Dictionary = (RAID if s.away() else SHOP).duplicate(true)
	if s.away():
		if s.harbor.roaming and s.harbor.area=="street": return s.harbor.TrailRun.places(s)
		match s.harbor.area:
			"pier":
				return {"to_street":[s.harbor.BACK_DOORS.pier,1,"返回港湾街"],"sail":[s.harbor.BOW,1,"登船　→　南堤仓库"]}
			"street":
				map = {"exit":[s.run.exit_x,1,"回店"]}
				for key: String in s.harbor.STREET_DOORS:
					if not s.harbor.Passages.street(s,key): continue
					var point:Array=s.harbor.Passages.entrance(s,key)
					map["to_"+key] = [point[0],point[1],s.harbor.Passages.NAMES[key] if s.flow.modern else s.harbor.ROUTES[key].name]
				if s.flow.stage=="trading":
					for site in s.harbor.lines.bells:
						map["rope_"+site]=[s.harbor.lines.SITES[site].x,1,"吊篮"]
				if s.harbor.boat(s.day.day): map.boat = [s.harbor.LANDING,2,"临时渡船　→　南堤仓库"]
				if s.harbor.tide(s.day.day)=="low": map.shore = [s.harbor.FORESHORE,1,"潮滩货箱"]
			"ferry":
				map = FERRY.duplicate(true)
				var table:String=s.neighbours.table(s)
				if table!="": map.listening=[794,1,{"message":"给食堂捎口信","supper":"靠窗那桌 · 晚饭","listening":"老梁 · 末班船"}[table]]
			"depot":
				map = DEPOT.duplicate(true)
				if s.day.day<3 and s.inv.list_at("shipment").is_empty(): map.erase("shipment")
				if s.harbor.registered: map.shelter[2] = "安置点 · 已登记"
			_:
				if City.SITES.has(s.harbor.area): map = City.places(s)
				elif s.day.day>7: map.erase("relief")
		var area: String = s.harbor.area
		var offer:Dictionary=s.run.encounter.handover(s)
		if offer: map.handover=[offer.x,1,offer.name]
		if area!="street":
			if s.flow.modern:
				map.erase("exit")
				map.merge(s.harbor.Vertical.places(s))
			if s.harbor.roaming:
				map.to_street = [s.harbor.BACK_DOORS[area],1,"返回"+s.harbor.trail.current().name]
				return map
			if s.harbor.Passages.street(s,area):
				map.to_street = [s.harbor.BACK_DOORS[area],1,"回到港湾街"]
			var gates:Dictionary=s.harbor.Passages.gates(s)
			for key in gates:
				var gate:Dictionary=gates[key]
				if not gate.usable: continue
				var word:String=s.harbor.Passages.name_of(area,gate.dest)
				if not gate.open: word="开闩 · "+word
				map[key]=[gate.pos[0],gate.pos[1],word]
			if not s.harbor.can_start(area):
				map["fix_"+area] = [s.harbor.BRIDGES[area],1,"修近路 · 木板 1　螺丝 1"]
			elif s.flow.modern:
				map.shortcut_home=[s.harbor.BRIDGES[area],1,"近路回店"]
	else:
		map.clock[2] = "第 %d 日   %02d:00" % [s.day.day,s.day.hour]
		if s.inv.built:
			map.store = [Sites.approach(Sites.site(s,"store"),Sites.facing(s,"store")),0,"仓库"]
		if s.day.waterworks:
			var loc := Sites.site(s,"waterworks")
			var x := Sites.approach(loc,Sites.facing(s,"waterworks"))
			if loc=="pier":
				map.yard=[x,1,"后院 · 供水台"]
			else:
				map.waterworks=[x,0,"供水台"]
				if not s.inv.built and absi(x-map.store[0])<=94:
					map.store[0]=370 if x>510 else 704
		if s.day.hour == 22:
			map.bed[2] = "夜结"
		if s.day.shop == "open":
			map.till[2] = s.trade.current().get("name","收银台")
		if s.flow.modern:
			map.bed=[284,2,map.bed[2]]
			map.book=[343,2,"港区日志"]
			if not s.facilities.expansions.has("third"): map.erase("stairs_down")
			if not s.facilities.expansions.has("base"): map.erase("store")
		if s.facilities.expansions.has("roof"): map.roof_access=[1284,2,"外梯 · 上屋顶"]
		for id in s.facilities.units:
			var u:Dictionary=s.facilities.units[id]
			if u.level not in range(4): continue
			map[id]=[s.facilities.approach(u),u.level,u.name+" · "+s.facilities.state(id,s)]
			if s.inv.is_bin(id): map[id][2]=s.inv.bin_name(id)
			if u.level==1 and u.x>1380: map.yard[0]=1480
	return map
