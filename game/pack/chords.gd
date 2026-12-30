extends RefCounted
## 横向摆包，两件物品在接缝互撞。只看实格，空角、手持栏和原箱退货位不作碰撞体。
const METAL := ["cup","beef","metal","screw","brass","tin","fitting","cell","spring","flask","clue","chime","cigar","coil","watch","empty_beef","empty_jug","soda","empty_can","test_cell","raw"]
const BOTTLE := ["water","water_small","water_large","lens","bottle","beer","wine","spirits","bulb","distilled","rainwater","glass_ship","juice","milk","nutrition","empty_bottle","empty_tall"]
const WOOD := ["wood","plank","crate","clock","sailboat","musicbox"]
const PADS := ["cloth","cord","patch","oilskin","satchel","gloves","raincoat","cap"]
const VOICE := {"m":"铛","g":"叮","w":"笃"}
const SAMPLE := {"m":"enamel","g":"bottle","w":"timber"}
const Grid = preload("res://pack/grid.gd")

static func material(kind:String) -> String:
	if "@" in kind: kind=kind.get_slice("@",1)
	if kind in METAL: return "m"
	if kind in BOTTLE: return "g"
	if kind in WOOD: return "w"
	return ""

static func words(notes:String) -> String:
	return VOICE[notes[0]]+" · "+VOICE[notes[1]] if notes.length()==2 else "无声"

static func strike(inv,facing:int=1) -> Dictionary:
	return _contact(inv,inv.occupied("bag",inv.held),facing)

# 只把试放的实格盖到临时占位图。无效落点不出结果，合法但无声时 pair 为空。
static func trial(inv,id:String,anchor:Vector2i,turn:int,facing:int=1) -> Dictionary:
	if id==inv.held or not inv.items.has(id) or inv.items[id].loc!="bag": return {}
	if inv.placement_error(id,"bag",anchor.x,anchor.y,turn)!="": return {}
	var cells:Dictionary=inv.occupied("bag",id)
	if inv.held!="":
		for p in cells.keys():
			if cells[p]==inv.held: cells.erase(p)
	for offset in Grid.cells(inv.info(inv.items[id].kind).shape,turn):
		cells[anchor+offset]=id
	return {"pair":_contact(inv,cells,facing)}

static func _contact(inv,cells:Dictionary,facing:int) -> Dictionary:
	var padded:Dictionary={}
	var seams:Dictionary={}
	for p:Vector2i in cells:
		var id:String=cells[p]
		if inv.items[id].kind in PADS:
			for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if cells.has(p+side): padded[cells[p+side]]=true
			continue
		var other:String=cells.get(p+Vector2i.RIGHT,"")
		if other=="" or other==id: continue
		var pair:=[id,other]
		if not seams.has(pair): seams[pair]=[]
		seams[pair].append(p)
	var best:={}
	for pair:Array in seams:
		var a:Dictionary=inv.items[pair[0]]
		var b:Dictionary=inv.items[pair[1]]
		var notes:=material(a.kind)+material(b.kind)
		if notes.length()!=2: continue
		# 以相同摆速下的约化质量估算冲击。接触边加长的增益开方，贴布吸振。
		var ma:float=inv.grams_of(a)
		var mb:float=inv.grams_of(b)
		var power:=ma*mb/(ma+mb)*sqrt(seams[pair].size())
		for id in pair:
			if padded.has(id): power*=.12
		if power<40.: continue
		var edge:Vector2i=seams[pair].min()
		if not best.is_empty() and (best.power>power or (best.power==power and best.edge<edge)): continue
		best={"notes":notes if facing>=0 else notes.reverse(),"left":a.id,"right":b.id,"edge":edge,"power":power}
	return best
