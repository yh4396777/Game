extends RefCounted
## 货已在世界格里。翻找只改变能认出哪些实物，不重抽、不搬货。
const Grid=preload("res://pack/grid.gd")
const Shift=preload("res://raid/gantry_shift.gd")
const Air=preload("res://raid/air.gd")
const Grade=preload("res://raid/find_grade.gd")
# 箱内辨认取当下较亮的一处光源。试车灯和手电不会把同一件东西加速两遍。
const TORCH_GAIN:=.24
const OIL_GAIN:=.14
const TIMES:={"parcel":1.35,"bin":1.7,"crate":1.85,"locker":2.1,"safe":2.5}
const SOUND:={"parcel":185.,"bin":365.,"crate":320.,"locker":445.,"safe":410.}
const Lids=preload("res://raid/receptacles.gd")
# 第一栏为单件摸索的秒数，第二栏为声音传播距离。井盖、铁柜更响，浸水的挂网费时。
const HANDLING:={"manhole":[2.95,535.],"hanging_net":[2.65,195.],"catch_basket":[2.85,340.],
	"fridge":[1.6,260.],"cold":[2.15,370.],"wardrobe":[1.65,220.],"cupboard":[1.5,285.],
	"drinks":[1.95,375.],"greenhouse":[1.85,250.],"pair":[2.35,480.],"band":[2.32,420.]}
var handling:Array=[]
var pending:Array[String]=[]
var kind:String
var loc:String
var _heard:=""
var latest:=""
var highlight:=0.
var next_sound:=.84
var holding_lid:=false

func begin(s,place:String,style:String) -> bool:
	var field=s.inv.field
	if not Air.active(s) or not field.departed: return false
	# 散落物和已经拉到面前的吊篮无需重新辨认，人在现场仍耗气。
	if field.ground(place) or place=="freight": return true
	if not field.is_box(place) or not TIMES.has(style): return false
	loc=place
	kind=style
	handling=HANDLING.get(Lids.style(loc),[TIMES[kind],SOUND[kind]])
	var stock:Array=s.inv.list_at(loc)
	stock.sort_custom(func(a,b): return a.y<b.y if a.y!=b.y else a.x<b.x)
	for item in stock:
		var id:String=item.id
		if field.sources.has(id) or field.protected.has(id): continue
		if not field.examined.has(id): field.examined[id]=0.
		if field.concealed(id): pending.append(id)
	return true

func current(inv) -> String:
	while not pending.is_empty():
		var id:=pending[0]
		if inv.field.concealed(id) and inv.items.get(id,{}).get("loc")==loc: return id
		pending.pop_front()
	return ""

func rustle(s,quiet:bool) -> void:
	if holding_lid: return
	var id:=current(s.inv)
	if id=="" or _heard==id: return
	_heard=id
	var motor:=Shift.at_case(s,loc)
	s.run.noise(s.feet.x,s.level,handling[1]*(.42 if quiet else 1.)*lerpf(1.,Shift.RADIUS,motor))

func duration_for(inv,item:Dictionary) -> float:
	var cells:int=Grid.cells(inv.info(item.kind).shape,Grid.orientation(item)).size()
	var base:float=handling[0] if handling else TIMES[kind]
	return base+minf(.9,.22*(cells-1))+Grade.EXTRA[Grade.rank_of(item)]

func light_gain(s)->float:
	var beam:=0.
	if s.lit():
		beam=TORCH_GAIN if s.inv.items[s.torch].kind=="flashlight" else OIL_GAIN
	return maxf(beam,Shift.LIGHT_GAIN*Shift.at_case(s,loc))

func advance(s,delta:float,quiet:bool) -> bool:
	if holding_lid: return false
	var found:=false
	highlight=maxf(0.,highlight-delta)
	var left:=delta*(1.+light_gain(s))/(1.38 if quiet else 1.)
	var inv=s.inv
	while left>0.:
		var id:=current(inv)
		if id=="": break
		rustle(s,quiet)
		var item:Dictionary=inv.items[id]
		var duration:=duration_for(inv,item)
		var progress:float=inv.field.examined[id]
		var needed:float=(1.-progress)*duration
		if left+.000001<needed:
			inv.field.examined[id]=progress+left/duration
			break
		for uid in inv.stack(id):
			if inv.field.concealed(uid): inv.field.examined[uid]=1.
		latest=id
		highlight=1.9 if Grade.rank_of(item)>=3 else .55
		left-=needed
		found=true
	return found
