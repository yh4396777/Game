extends RefCounted
## 整街坐标固定。先留出箱盖、转身、梯脚和机关占地，再落沿街生活痕迹。
const Roads=preload("res://raid/avenues.gd")
const Yards=preload("res://raid/yards.gd")
const Passage=preload("res://raid/service_passages.gd")
const Chain=preload("res://raid/chain_ladder.gd")
const Device=preload("res://shop/device.gd")
const KINDS:=[
	["line","rack","trolley","loom","net","mending"],
	["lathe","boiler","chain","rack","trolley","bench"],
	["trolley","bench","chain","lathe","line","boiler"],
	["mending","bench","loom","line","rack","garden"],
	["net","chain","garden","boiler","line","rack"]]
const LABEL:={"supply":"配电闸","steam":"排汽阀","bell":"牵索铃","lamp":"工作灯","glass":"观测镜","tally":"值班簿","wind":"风向袋","sound":"传声管","haul":"货运绞盘"}
# 三条货索通向本站原有货位。每条线上只有一件容器，货物、退还地址和日戳共用。
const CABLES:={2:7,34:27,41:46,21:27}
const BERTHS:=[7,27,46]
const ACTIONS:=["lamp","glass","tally","wind","sound"]
const NAME:="street_fixture"

static func key(line:int,index:int) -> String:
	return "%d/%d"%[line,floori(index/float(Roads.SPAN))]

static func valid(data:Variant,seen:Dictionary) -> bool:
	if not data is Dictionary or data.size()>80: return false
	var count:=0
	for line in Roads.LINKS.size():
		var ends:Array=Roads.LINKS[line]
		if not seen.has(ends[0]) and not seen.has(ends[1]): continue
		for zone in 16:
			var id:="%d/%d"%[line,zone]
			if data.has(id) and data[id] is bool and data[id]: count+=1
	return count==data.size()

static func dark(t,index:int) -> bool:
	var n:=index%Roads.SPAN
	return n>=30 and n<=37 and not t.power.has(key(t.road.line,index))

static func _circuit(line:int,index:int) -> String:
	return Chain.circuit(line,index)

static func steaming(t,index:int) -> bool:
	return not t.road.is_empty() and t.local_steam.has(_circuit(t.road.line,index))

static func obscured(t) -> bool:
	return not t.road.is_empty() and t.road.index%Roads.SPAN in [17,49] and steaming(t,t.road.index)

static func _job(line:int,index:int,alt:bool) -> String:
	var n:=index%Roads.SPAN
	var zone:=floori(index/float(Roads.SPAN))
	if (not alt and n in [2,34,41]) or (alt and n==21): return "haul"
	if n in [30,37] and not alt: return "supply"
	# 各岗两侧有一对旁通阀，既能从反方向靠近，也能在穿过后放回原位。
	if not alt and n in [8,25,44,56]: return "steam"
	if alt and n in [15,44]: return "steam"
	if alt and n in [17,49]: return "bell"
	if not alt and n in [7,17,27,29,46,49]: return ""
	var stride:=1+posmod(line+zone+int(alt),ACTIONS.size()-1)
	var offset:=posmod(n*stride+zone*3+line+int(alt)*2,ACTIONS.size())
	return ACTIONS[offset]

# 检修阶的卷筒也带着一根回程索。西岗衔三号维修料，东岗衔一号本站旧货。
# 只在正常复位的末道机器旁接合，砍断卡扣仍能走梯，不能靠断轴带动卷筒。
static func _return_drum(work:Dictionary,index:int,t)->Dictionary:
	if not work or work.id!=Yards.SITES[work.key].work.size()-1: return {}
	var site:Dictionary=Yards.SITES[work.key]
	var coupled:bool=work.open and not work.broken
	var line:int=46 if site.watch==17 else 7
	var offset:=198 if work.x>site.shaft else -198
	var loc:=Roads.bin_id({"line":site.line,"index":site.stop*Roads.SPAN+line})
	return {"level":work.level,"x":work.x+offset,"width":103,"kind":"haul" if coupled else "idler",
		"variant":site.line,"active":coupled and t.power.has(key(site.line,index)),"index":index,
		"berth":line,"axle":-offset,"broken":work.broken,"source":loc}

static func groups(s,index:int) -> Array:
	var t=s.harbor.trail
	if index<0 or index>=Roads.COUNT or t.road.is_empty(): return []
	var line:int=t.road.line
	var r:={"line":line,"index":index}
	var deck:Dictionary=s.harbor.TrailRun.Decks.live(s,index)
	var street:int=s.harbor.TrailRun.Decks.street(s)
	var n:=index%Roads.SPAN
	var machine:=Yards.station(s,index)
	var local:=Yards.find_site(line,index)
	var neighbor:bool=local!="" and Yards.SITES[local].watch-2==n
	var chain:bool=local!="" and Yards.SITES[local].watch==n
	var inlet:bool=local!="" and Chain.inlet(Yards.SITES[local])==n
	var box:=Roads.bin_id(r)
	var out:=[]
	for layer in (2 if deck else 1):
		var level:int=street+(deck.offset if layer else 0)
		var mechanism:bool=not machine.is_empty() and machine.level==level
		var reserve:=[]
		if not layer:
			if n in [17,29,49]: reserve.append(827)
			if neighbor: reserve.append(preload("res://raid/road_folk.gd").PEOPLE[line].x)
		if deck.get("stairs",false) and not chain: reserve.append(deck.x)
		if mechanism:
			reserve.append(machine.x)
			var drum:=_return_drum(machine,index,t)
			if drum:
				reserve.append(drum.x)
				if drum.kind=="haul": drum.empty=not t.due(drum.source,s.day.day) and not s.inv.list_at(drum.source)
				out.append(drum)
		var seed_value:=hash([line,index,layer,0x660])&0xffffff
		var job:=_job(line,index,layer==1) if reserve.is_empty() else ""
		if inlet and layer and job in ACTIONS: job="steam"
		# 街边小件不撤去原有操作。双巷门之间的两个位置一边放箱，一边留给原设施。
		var box_x:float=0.
		if not layer:
			if box!="":
				box_x=Roads.spots(r,street)[box][0]
				reserve.append(box_x)
			for x in Roads.portals(line,index).values(): reserve.append(x)
			var door:=Passage.spot(s,index)
			if door:
				reserve.append(door.x)
				out.append(door)
		for j in 3:
			var spread:=121 if j==1 else 71
			var x:int=Roads.BASE+roundi((j+.5)*Roads.WIDTH/3.)+posmod(seed_value>>(j*6),spread*2+1)-spread
			if j==1 and box_x and n==Roads.JUNCTION: x=930 if box_x<Roads.STOP_X else 720
			# 工场绳架悬在两道导轮之间，拉响后在原机位能看到对侧哪一根梯落下。
			if chain and layer and j==1: x=(Chain.WEST+Chain.EAST)>>1
			if layer and ((deck.head and x<deck.x-85) or (deck.tail and x>deck.x+85)): continue
			var blocked:=false
			for focus in reserve:
				if absf(focus-x)<(249. if mechanism else 172.): blocked=true
			if not layer and n in [17,49] and (absf(x-500.)<89 or absf(x-1120.)<89): blocked=true
			if chain and j!=1 and (absi(x-Chain.WEST)<128 or absi(x-Chain.EAST)<128): blocked=true
			var pick:=posmod(seed_value+j*5+index,6)
			var kind:String=KINDS[line][pick]
			if job!="" and j==1 and not blocked: kind=job
			if blocked: kind="drain"
			var width:=97 if kind=="drain" else (103 if kind=="haul" else (59 if LABEL.has(kind) else 93+seed_value%42))
			out.append({"level":level,"x":x,"width":width,"kind":kind,"variant":(seed_value+j)%5,
				"active":steaming(t,index) if kind=="steam" else t.power.has(key(line,index)),"index":index})
			if chain and kind=="bell" and index==t.road.index: out.back().rig=true
			if layer and inlet and kind=="steam": out.back().toward=signi(int(Yards.SITES[local].watch)-n)
	return out

static func fixture(s) -> Dictionary:
	var t=s.harbor.trail
	if not s.harbor.roaming or s.harbor.area!="street" or t.road.is_empty(): return {}
	for row in groups(s,t.road.index):
		if row.level==s.level and LABEL.has(row.kind): return row
	return {}

static func point(s) -> Array:
	var row:=fixture(s)
	if not row: return []
	if row.has("berth"):
		var rope:="三号索" if row.berth==46 else "一号索"
		return [row.x,row.level,rope+" · 空" if row.empty else "拉"+rope]
	return [row.x,row.level,LABEL[row.kind]]

# 收音机不脱离背包。只认收好、试收过港务台的那台实物，柜上播放和手持调谐不替代它。
static func receiver(s) -> String:
	for item in s.inv.list_at("bag"):
		if item.kind!="receiver" or item.home!="" or not item.has("device"): continue
		var d:Dictionary=item.device
		if d.id==item.id and d.owner=="" and Device.tuned(d): return item.id
	return ""

static func lines_at_winch(s) -> Array:
	var row:=fixture(s)
	if row.get("kind")!="haul" or not s.run.active(s) or s.run.carrying() or s.run.shaken>0. or s.run.slip>0.: return []
	if not s.harbor._close(s,row.x,row.level): return []
	var road:Dictionary=s.harbor.trail.road
	var n:int=road.index%Roads.SPAN
	var radio:=receiver(s)
	var lines:=[]
	for slot in BERTHS.size():
		var direct:bool=BERTHS[slot]==row.get("berth",CABLES.get(n,-1))
		if not direct and radio=="": continue
		# 箱号从脚下的站点开始算，不能从面板传入任意街道或站号。
		var dest:int=road.index-n+BERTHS[slot]
		var loc:=Roads.bin_id({"line":road.line,"index":dest})
		if loc=="": continue
		lines.append({"loc":loc,"origin":road.index,"level":row.level,"east":dest>road.index,"powered":row.active,
			"slot":slot,"direct":direct,"radio":radio,"day":s.day.day})
	return lines

static func cable(s,slot:=-1) -> Dictionary:
	for line in lines_at_winch(s):
		if line.slot==slot or (slot==-1 and line.direct): return line
	return {}

static func use(s,facing:=1) -> String:
	var row:=fixture(s)
	if not row or not s.run.active(s) or s.run.carrying() or s.run.shaken>0. or s.run.slip>0. or absf(s.feet.x-row.x)>47: return ""
	var t=s.harbor.trail
	var r:Dictionary=t.road
	var n:int=r.index%Roads.SPAN
	var id:=key(r.line,r.index)
	match row.kind:
		"bell": return preload("res://raid/pull_bell.gd").use(s,facing)
		"steam":
			var circuit:=_circuit(r.line,r.index)
			if row.active: t.local_steam.erase(circuit)
			else: t.local_steam[circuit]=0
			return "嗒。"
		"supply":
			if row.active: t.power.erase(id)
			else: t.power[id]=true
			return "嗒。"
		"lamp":
			var light:="lamp/%d/%d/%d"%[r.line,r.index,s.level]
			if t.local_lamps.has(light): t.local_lamps.erase(light)
			else: t.local_lamps[light]=true
			return "嗒。"
		"tally":
			var loc:="waybox_%d_%d"%[r.line,r.index-n+BERTHS[0 if n<18 else (1 if n<37 else 2)]]
			if not t.due(loc,s.day.day) and not s.inv.list_at(loc): return "今天的提货单已经划掉了。"
			return ["印泥未干，收货的是卸盐班。","领料栏还空着，铁件归机修班。","今天进站的电料没签收。","针线和干粮寄存在沿街铺面。","值守班留了灯具配件。"][r.line]
		"glass":
			var base:int=s.harbor.TrailRun.Decks.street(s)
			var dir:=1 if n<=Roads.PLATFORM else -1
			for distance in range(1,19):
				var index:int=r.index+distance*dir
				if index<0 or index>=Roads.COUNT: break
				var route:Dictionary=s.harbor.TrailRun.Decks.live(s,index)
				var side:="东" if dir>0 else "西"
				if route.get("stairs",false):
					return side+"边有一道"+("往上" if (route.offset>0)==(base==s.level) else "往下")+"的"+["台阶","管道","吊笼","扶梯","废料坡","旋梯"][["steps","pipe","lift","escalator","heap","spiral"].find(route.climb)]+"。"
				if index%Roads.SPAN==Roads.PLATFORM: return side+"边能看见车站的顶灯。"
			return "岸上起雾了，水天连成一片。"
		"wind":
			var direction:="往东" if n<29 else "往西"
			return "回程车停在"+Roads.name_of(r)+"，"+direction+"走。"
		"sound":
			var watch:int=r.index-n+(17 if n<33 else 49)
			if not s.harbor.trail.People.road_watch(s,r.line,watch): return "管子里只剩水滴声。"
			var patrols:Array=s.harbor.patrols.get("way:%d/%d"%[r.line,watch],[])
			if patrols and patrols[0].get("gone",false): return "管子里只剩水滴声。"
			s.run.forewarn=true
			return ("西" if watch<r.index else "东")+"头传来"+["潮水撞闸的响声。","缆绳绷紧的吱呀声。","铁轨的回响。","断断续续的放映声。","风穿过铁塔的声音。"][r.line]
	return ""

static func lamp(t,row:Dictionary) -> bool:
	return t.local_lamps.has("lamp/%d/%d/%d"%[t.road.line,row.index,row.level])
