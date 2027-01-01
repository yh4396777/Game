extends RefCounted
## 仅驻留当前街面。局部脚点在浮点稳定的范围内移动，跨块时镜头和人物一起换原点。
const Locomotion = preload("res://world/locomotion.gd")
const Vertical = preload("res://raid/vertical_routes.gd")
const LINKS := [["pump","berth"],["silo","turntable"],["crane","booth"],["vent","plaza"],["annex","trestle"]]
const NAMES := ["卸盐路","铁驳道","旧货线","上城坡","海岬堤"]
const STOPS := [
	"印花作坊 伞骨街 邮袋棚 雨脚巷 麦芽库 渔筏厂 贝壳堤 红砖渠 井台 网铺 蓝帆口 鱼油厂 盐仓 沙船埠 海关旧址 领航所",
	"清点棚 轮班室 干船台 压舱石 灰窑 白铁市 车床厂 双水塔 渣场 汽笛岗 滑轮巷 旧道班 拖车库 煤栈 铜匠铺 西调车场",
	"铸模厂 水箱街 坯料库 信号所 试车线 驼峰桥 路轨厂 七号煤场 南机务段 旧站台 机修棚 车票巷 风琴坊 灯泡街 零件市 废线北口",
	"旧裁缝铺 织补街 麻包市 地磅巷 菜车行 戏园后门 书报亭 洗印房 青瓦坡 画廊 橱窗街 旧影院 广播台 回廊 宾馆西门 钟楼下",
	"西侧天桥 晾台 停机坪 风廊 机房北门 天线群 白楼 钢索桥 观海台 海鸟架 风向标 盐雾站 断桩坡 雾笛台 海堤哨口 晒网场"
]
const STOCK := [
	["water","cloth","cord","wax"],["metal","screw","spring","wire"],
	["cell","wire","tin","screw"],["cloth","soap","bread","cup"],["lens","bulb","cord","oilskin"]
]
const SPAN := 58
const COUNT := 16*SPAN
# 让连续四块成为区际直街。旧街的坐标留给侧巷，物资、守卫与存档沿用原编号。
const HUBS := [0,2,3,5,5]
const SPUR_STOPS := [7,7,9,11,13]
const WEST := 27
const EAST := 30
const SHORT_COUNT := EAST-WEST+1
const JUNCTION := 28
const SPURS := ["road_spur_w","road_spur_e","road_spur_back"]
const PORTALS := [514,1136]
const RETURN_X := 462
# 两端各收掉 60，原街块、车站、箱号和机关脚点继续沿用。
const WIDTH := 1040
const BASE := 305
const PLATFORM := 29
const BOARD := 340
const STOP_X := 827
const MANHOLES := [
	"waybox_0_28","waybox_0_207","waybox_0_432","waybox_1_144",
	"waybox_1_432","waybox_2_91","waybox_3_149","waybox_4_664"
]
# 三个绞盘货位之外的沿街实物。按站名记街块和脚点，留出站台、门、阀和梯脚。
# 每条街前八站靠西区，后八站靠东区；直行经过本站的 27—30 块。
const CURBS := {
	# 西巷，民居只在排水口和邮袋棚有散件。
	"印花作坊":{28:720},"邮袋棚":{29:1085},"雨脚巷":{33:454},"红砖渠":{26:1142},
	# 码头，在装卸、清点和修船的地方成批落货。
	"网铺":{6:474},"蓝帆口":{29:466},"鱼油厂":{31:1188},
	"盐仓":{5:1146,26:485,32:1164},"沙船埠":{29:1064,35:470},"海关旧址":{26:489},
	"清点棚":{26:1157,29:456},"干船台":{28:720,29:1092},"白铁市":{33:496},
	"车床厂":{26:471},"双水塔":{26:1168},
	# 厂区，铁路沿线留空，零件集中在库房、修理和交班处。
	"旧道班":{29:486},"拖车库":{32:1143},"煤栈":{6:471,26:1148},
	"铜匠铺":{3:1174},"铸模厂":{26:469,32:1166},"水箱街":{33:477},
	"坯料库":{6:1194,31:453},"信号所":{29:485},
	# 商街，沿铺面和车站成簇。戏园后门两侧都有寄存物。
	"南机务段":{26:1157},"旧站台":{29:481,32:1155},"机修棚":{6:446},
	"车票巷":{26:1174,29:488},"风琴坊":{31:474},"灯泡街":{6:1139,29:471},
	"零件市":{5:479,26:1175,32:485},"旧裁缝铺":{6:1163,29:472},
	"织补街":{32:1170},"麻包市":{26:1154,33:456},"菜车行":{29:493},
	"戏园后门":{28:929,29:471,30:1141},"书报亭":{26:453},
	# 银厦集中于服务入口，离岸后只剩维护和哨口两处。
	"旧影院":{26:1156},"宾馆西门":{6:477,29:1079},"机房北门":{26:489},"白楼":{29:469},
	"盐雾站":{26:1160},"海堤哨口":{32:488}
}
static var _curbs:={}
static var BINS:=_index()

# 沿街散货跟着站点的旧用途。每组依次为站点、箱体范例与本地物品。
# 三个绞盘货位仍从原来的港务单抽货，检修井不走港务单。
const NEIGHBORS:=[
	[["邮袋棚","书报亭"],"kite",["cloth","cord","wax"]],
	[["网铺","蓝帆口","沙船埠"],"fish",["cord","oilskin","cloth","seal"]],
	[["鱼油厂","煤栈","麻包市"],"turntable",["tin","empty_can","metal","cloth"]],
	[["盐仓","清点棚"],"silo",["plank","cord","wax","cup"]],
	[["干船台","拖车库","坯料库","铸模厂"],"turbine",["metal","fitting","screw","seal"]],
	[["白铁市","铜匠铺","车床厂","机修棚","零件市"],"crane",["spring","screw","wire","tin"]],
	[["旧道班","南机务段","信号所","机房北门"],"pump",["cell","wire","coil","bulb"]],
	[["风琴坊","旧影院","灯泡街"],"relay",["lens","wire","bulb","spring"]],
	[["海关旧址"],"relay",["cloth","tin","cord","coffee"]],
	[["旧站台","车票巷","白楼","宾馆西门"],"plaza",["soap","cup","cloth","coffee"]],
	[["旧裁缝铺","织补街"],"loom",["cloth","cord","wax"]],
	[["菜车行"],"silo",["vegetable","apple","cup"]],
	[["戏园后门"],"drain",["empty_can","empty_bottle","cloth","tin"]],
	[["海堤哨口"],"beacon",["lens","cell","cord","oilskin"]]
]

static func curb(loc:String) -> Array:
	if not _curbs.has(loc) or loc in MANHOLES: return []
	var stop:=name_of({"line":BINS[loc],"index":loc.get_slice("_",2).to_int()})
	for row in NEIGHBORS:
		if stop in row[0]: return row
	return []

static func _index() -> Dictionary:
	var bins:={}
	for line in LINKS.size():
		var stops:PackedStringArray=STOPS[line].split(" ")
		for block in stops.size():
			for offset in [7,27,46]:
				bins["waybox_%d_%d"%[line,block*SPAN+offset]]=line
			var extra:Dictionary=CURBS.get(stops[block],{})
			for offset in extra:
				var id:="waybox_%d_%d"%[line,block*SPAN+offset]
				bins[id]=line
				_curbs[id]=extra[offset]
	return bins

static func name_of(road:Dictionary) -> String:
	return STOPS[road.line].split(" ")[floori(road.index/float(SPAN))]

static func valid(road,seen:Dictionary,station:=false) -> bool:
	if not road is Dictionary: return false
	if road.is_empty(): return true
	if road.size()!=2: return false
	for key in ["line","index"]:
		var val=road.get(key)
		if not (val is float or val is int) or val!=int(val) or val<0 or val>=(LINKS.size() if key=="line" else COUNT): return false
	if station and int(road.index)%SPAN!=PLATFORM: return false
	return seen.has(LINKS[int(road.line)][0]) or seen.has(LINKS[int(road.line)][1])

static func from_save(data:Dictionary) -> Dictionary:
	if data.is_empty(): return {}
	return {"line":int(data.line),"index":int(data.index)}

static func between(a:String,b:String) -> int:
	for i in LINKS.size():
		if a!=b and a in LINKS[i] and b in LINKS[i]: return i
	return -1

static func bin_id(road:Dictionary) -> String:
	var id:="waybox_%d_%d"%[road.line,road.index]
	return id if BINS.has(id) else ""

static func hub(line:int,offset:int) -> int:
	return HUBS[line]*SPAN+offset

static func spur(line:int,east:bool) -> int:
	return SPUR_STOPS[line]*SPAN+47 if east else hub(line,15)

static func end_at(road:Dictionary,dir:int) -> bool:
	if dir<0: return road.index==0 or road.index==hub(road.line,WEST)
	return road.index==COUNT-1 or road.index==hub(road.line,EAST)

# 旧站的值守人身边有原路返回的门，走远后也可从任一站台前的侧巷返回。
static func portals(line:int,index:int) -> Dictionary:
	if index==hub(line,JUNCTION):
		return {"road_spur_w":PORTALS[0],"road_spur_e":PORTALS[1]}
	if index==spur(line,false) or index==spur(line,true) or index%SPAN==JUNCTION:
		return {"road_spur_back":RETURN_X}
	return {}

static func spots(road:Dictionary,level:int) -> Dictionary:
	var points:={}
	var box:=bin_id(road)
	if box!="":
		var x:int=_curbs.get(box,450+posmod(box.hash(),730))
		points[box]=[x,level,""]
	if road.index%SPAN==PLATFORM: points.road_stop=[STOP_X,level,"乘车回店 · 结束今夜"]
	if end_at(road,-1): points.road_west=[BASE,level,"离开"+NAMES[road.line]]
	if end_at(road,1): points.road_east=[BASE+WIDTH,level,"离开"+NAMES[road.line]]
	var doors:=portals(road.line,road.index)
	for id in doors:
		var target:=name_of({"line":road.line,"index":spur(road.line,id=="road_spur_e")})
		points[id]=[doors[id],level,NAMES[road.line] if id=="road_spur_back" else target]
	return points

static func key(t) -> String:
	return "trail:"+t.at if t.road.is_empty() else "way:%d/%d"%[t.road.line,t.road.index]

static func _leave(s) -> void:
	var h=s.harbor
	h.TrailRun.StreetLife.Chain.release(h.trail)
	if not s.run.patrols.is_empty(): h.patrols[key(h.trail)]=s.run.patrols.duplicate(true)

static func _arrive(s) -> void:
	var h=s.harbor
	var t=h.trail
	var r:Dictionary=t.road
	var patrol:=[h.TrailRun.Decks.street(s)] if t.People.road_watch(s,r.line,r.index) else []
	if not s.run.patrols.is_empty() or patrol:
		var time:float=s.run.remaining
		var cleared:int=s.run.cleared
		s.run.prepare(480,[780,1],patrol,h.patrols.get(key(t),[]),true)
		s.run.link(s)
		s.run.remaining=time
		s.run.cleared=cleared
		s.run.land(s)
	if bin_id(r)!="" and s.level==h.TrailRun.Decks.street(s): h.TrailRun.populate(s)

static func enter(s,line:int,forward:bool,station:=false) -> void:
	var h=s.harbor
	var t=h.trail
	_leave(s)
	t.road=t.platform.duplicate() if station else {"line":line,"index":hub(line,WEST if forward else EAST)}
	s.level=h.TrailRun.Layout.sections[LINKS[line][0]].east
	s.feet=Vector2(STOP_X if station else (BASE+2 if forward else BASE+WIDTH-2),765-150*s.level)
	_arrive(s)

static func take_spur(s,id:String) -> void:
	var t=s.harbor.trail
	var line:int=t.road.line
	var back:=id=="road_spur_back"
	var east:bool=t.road.index>hub(line,JUNCTION) if back else id=="road_spur_e"
	_leave(s)
	t.road={"line":line,"index":hub(line,JUNCTION) if back else spur(line,east)}
	var x:int=PORTALS[int(east)] if back else RETURN_X
	# 留出门口，不把玩家落在街坊身上或让下一次按键原路折返。
	s.feet.x=x+(-65 if back and east else 65)
	_arrive(s)

static func exit_to(s,dir:int) -> void:
	var h=s.harbor
	var t=h.trail
	_leave(s)
	var line:int=t.road.line
	t.road={}
	t.arrive(LINKS[line][1 if dir>0 else 0])
	s.feet=Vector2(t.LEFT+t.INSET if dir>0 else t.RIGHT-t.INSET,765-150*s.level)
	h.TrailRun._land(s)

static func move(m,dt:float,axis:int,sneak:bool,mode:=Locomotion.RUN) -> void:
	var s=m.s
	var t=s.harbor.trail
	var r:Dictionary=t.road
	if m.stair or (m.destination>=0 and m.destination!=s.level and not axis):
		Vertical.flight(m,dt,sneak,mode)
		return
	var p:Vector2=m.player.position
	var old:=p.x
	var id:=""
	var stride:float=Locomotion.travel_speed(s,mode,sneak)*dt*preload("res://pack/return_load.gd").pace(s)
	var motion:="walk"
	if s.run.shaken>0:
		m.player.pose(m.facing,false)
		m._moving=false
		return
	if s.run.slip>0:
		motion="evade"
		axis=s.run.sway
		stride=520.*minf(dt,s.run.slip)
	if axis:
		m.cancel_walk()
		p.x+=axis*stride
	elif m.goal!="":
		var x:float=m.places[m.goal][0]
		p.x=move_toward(old,x,stride)
		if p.x==x:
			id=m.goal
	var seam:=0
	if s.level!=s.harbor.TrailRun.Decks.street(s):
		var ledge:Dictionary=s.harbor.TrailRun.Decks.profile(r,r.index)
		if ledge.head: p.x=maxf(ledge.x-96,p.x)
		if ledge.tail: p.x=minf(ledge.x+96,p.x)
	if p.x<BASE or p.x>BASE+WIDTH:
		var dir:=1 if p.x>old else -1
		if not end_at(r,dir) and not s.run.carrying() and s.run.slip<=0.:
			seam=dir
		else: p.x=clampf(p.x,BASE,BASE+WIDTH)
	var delta:=p.x-old
	m._moving=not is_zero_approx(delta)
	if m._moving: m.facing=1 if delta>0 else -1
	m.player.pose(m.facing,m._moving)
	if m._moving: m.player.travel(motion,absf(delta))
	if seam:
		_leave(s)
		r.index+=seam
		p.x-=seam*WIDTH
		m.lens.shift(m,seam*WIDTH)
	m.player.position=p
	s.feet=p
	if seam:
		_arrive(s)
		m.refresh()
		m.road_seam=true
	if id!="": m.arrive(id)
