extends RefCounted
## A date can pass without loading any map. Process all due bins in chronological
## order so generated unique goods cannot reappear after a skipped round.
const Field=preload("res://raid/field_stock.gd")
const Goods=preload("res://pack/consumables.gd")
const FIXED := {
	"fridge":["bread","milk","apple","soup"],
	"tools":["tester_basic","test_cell"],
	"tank":["water_small","water_large"],
	"cold":["fish","meat","juice"],"galley":["bread","milk"],
	"circuit":["tester","test_cell"],"lathe":["pellet","pellet"],
	"sealed":["test_cell","pellet"],"barter":["test_cell"],
}
const LOCAL := {
	"fridge":["meal","water"],"tools":["screw","wood","metal"],
	"tank":["raw","water"],"closet":["cup","cloth","umbrella"],
	"locker":["tin","spring"],"trunk":["cloth","raw","screw","grain_seed"],
	"relief":["water","meal"],"shore":["water","wood","screw","lens","wax"],
	"shipment":["meal","water","meal","water","meal","water","cell","wax","cord"]
}
const CHANCE := {
	"sealed":["tester_pro","slug_pistol","design"],"circuit":["tester_pro","test_cell"],
	"lathe":["slug_pistol","coil"],"cold":["soup","juice","meat"],
	"barter":["tester_pro","slug_pistol"],"locker":["tester","test_cell"],
	"counterfeit":["raincoat","satchel","flask"],"tools":["tester","wire"],"office":["test_cell","tester"]
}

static func put(s,kind:String,room:String,rng:RandomNumberGenerator,source:String) -> String:
	if s.inv.field.state(kind)!="": return ""
	var grade:int=s.harbor.quality(rng,Field.ROOMS[room])
	var id:String=s.inv.add(kind,room,grade,source)
	if id!="":
		var item:Dictionary=s.inv.items[id]
		if item.get("liquid","")=="water":
			item.quality=rng.randi_range(0,10000)/100.
			item.proof=0
	return id

static func _extra(s,room:String,date:int,rng:RandomNumberGenerator,source:String) -> void:
	for kind in FIXED.get(room,[]):
		if _fits(s,room,kind): put(s,kind,room,rng,source)
	if CHANCE.has(room) and rng.randf()<0.45:
		var pool:Array=CHANCE[room]
		var kind:String=pool[rng.randi_range(0,pool.size()-1)]
		if date>=int(s.inv.info(kind).get("earliest",1)) and _fits(s,room,kind): put(s,kind,room,rng,source)

# Preserve the one free slot left by Harbor._stock for the machine output.
static func _fits(s,room:String,kind:String) -> bool:
	if room not in ["lathe","circuit"]: return true
	return s.inv.info(kind).shape.count("1")<s.inv.capacity(room)-s.inv.occupied(room).size()

static func first_visit(s,area:String) -> void:
	for room in Field.ROOMS:
		if Field.ROOMS[room]!=area or s.inv.field.cycles.has(room): continue
		_extra(s,room,s.day.day,s.harbor._rng(s,"散货/"+room),s.harbor.title()+" · 搜寻")

static func _lost(s,kind:String,id:String) -> void:
	s.inv.field.mark(kind,id,"lost")
	if kind=="shades":
		s.flow.flags.glasses_lost=true
		s.day.record("墨镜连同旧货一起被清走了。废线夜市的拾得人还记得我。")
	elif kind=="disc_seat":
		s.records.custody="lost"
		s.day.record("《空座》原件被清走了。旧磅房那叠票里还留下了七个人的名字。")
	else:
		s.day.record("没能带回%s，原件已经找不回来了。"%s.inv.info(kind).name)

static func _clear(s,room:String,date:int) -> void:
	var lost:=[]
	var removed:=[]
	for loc in [room,Field.GROUND+room]:
		for it in s.inv.list_at(loc):
			var key:=Field.original(it.kind)
			removed.append(it.id)
			if it.has("battery"): removed.append(it.battery.id)
			if it.has("inlay"): removed.append(it.inlay.id)
			s.inv.remove(it.id)
			if key!="":
				lost.append(key)
				_lost(s,it.kind,it.id)
	s.inv.field.last_clear[room]={"date":date,"ids":removed,"originals":lost}
	# The car's first unlock grants a key. Clearing it may not rerun that scene.
	if room!="trunk": s.harbor.searched.erase(room)

static func _generate(s,room:String,date:int) -> void:
	var h=s.harbor
	var site:String=Field.ROOMS[room]
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("换货/%s/%s/%s"%[s.draw_seed,room,date])
	var source:="%s · 第 %d 日"%[h.ROUTES[site].name,date]
	if room=="manifest" and date>=8 and s.inv.field.state("star_tide")=="":
		if put(s,"star_tide",room,rng,source)!="": h.searched["placed:star_tide"]=true
	if room=="relief" and date>7: return
	var events:Dictionary=s.market.events(date)
	# A pulley request gets one ordinary slot, never a second refill or a new due date.
	for row in h.SUPPLIES.get(site,[]):
		if row[0]!=room: continue
		var kind:String=h.lines.requested.get(room,row[rng.randi_range(1,row.size()-1)])
		put(s,kind,room,rng,source+"补货")
		h.lines.requested.erase(room)
	for key in LOCAL.get(room,[]):
		if key=="water" and events.has("water") and room in ["shipment","fridge"]: continue
		if room=="shipment" and events.has("strike") and key in ["cell","wax","cord"]: continue
		put(s,key,room,rng,source)
	if h.POOLS.get(site,{}).has(room): h._stock(s,room,h.POOLS[site][room],date)
	_extra(s,room,date,rng,source)
	if room=="shipment": h.shipment=date
	if room=="shore": h.shore_day=date

static func advance(s) -> void:
	var cycles:Dictionary=s.inv.field.cycles
	var changed:=false
	while true:
		var earliest:int=s.day.day+1
		for row in cycles.values(): earliest=mini(earliest,int(row.due))
		if earliest>s.day.day: break
		var due:=[]
		for key in Field.ROOMS:
			if cycles.has(key) and cycles[key].due==earliest:
				due.append(key)
				_clear(s,key,earliest)
		# Remove invalid hand, selection and customer references before reading
		# demand for the next batch. A refill must not inherit an old claim.
		s.changed()
		for room in due:
			_generate(s,room,earliest)
			# Catch-up can create several generations without visiting the room.
			# Only this bin needs time advanced. The normal daily tick already
			# aged everything that existed before the refresh.
			if earliest<s.day.day:
				var batch:={"items":{}}
				for item in s.inv.items.values():
					if item.loc==room: batch.items[item.id]=item
				for night in range(earliest,mini(s.day.day,earliest+Field.DAYS)):
					Goods.overnight(batch,night)
			cycles[room].round+=1
			cycles[room].due+=Field.DAYS
		changed=true
	if changed: s.changed()
