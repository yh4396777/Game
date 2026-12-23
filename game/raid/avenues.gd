extends RefCounted
## 仅驻留当前街面。局部脚点在浮点稳定的范围内移动，跨块时镜头和人物一起换原点。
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
static var BINS:=_index()

static func _index() -> Dictionary:
	var bins:={}
	for line in LINKS.size():
		for block in 16:
			for offset in [7,27,46]:
				bins["waybox_%d_%d"%[line,block*SPAN+offset]]=line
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
		var x:=450+posmod(box.hash(),730)
		points[box]=[x,level,""]
	if road.index%SPAN==PLATFORM: points.road_stop=[827,level,"乘车回店 · 结束今夜"]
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
	s.feet=Vector2(827 if station else (BASE+2 if forward else BASE+WIDTH-2),765-150*s.level)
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

static func move(m,dt:float,axis:int,sneak:bool) -> void:
	var s=m.s
	var t=s.harbor.trail
	var r:Dictionary=t.road
	if m.stair or (m.destination>=0 and m.destination!=s.level and not axis):
		s.harbor.TrailRun.Decks.flight(m,dt,sneak)
		return
	var p:Vector2=m.player.position
	var old:=p.x
	var id:=""
	var stride:float=(138. if sneak else 332.)*dt*s.body.pace()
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
		m.goal=""
		m.destination=-1
		p.x+=axis*stride
	elif m.goal!="":
		var x:float=m.places[m.goal][0]
		p.x=move_toward(old,x,stride)
		if p.x==x:
			id=m.goal
			m.goal=""
			m.destination=-1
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
	if id!="": m.arrived.emit(id)
