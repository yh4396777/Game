extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 委托人的原件只存在于本单。店货在摆放时记编号，不挪动库存，封口前复核并只扣一次。
const Grid=preload("res://pack/grid.gd")
const SIZE:=Vector2i(5,5)
const GOODS:={
	# 名称、格形、自备库存（空串为客供）、收件人拆到这里时的反应
	"lunch":["海苔饭盒","11/10/10","","筷子还套着那根红皮筋。"],
	"ticket":["船票","11","","回程。她替我把票都买好了。"],
	"family":["全家福","11/11","","照片背面，妈写了新家的门牌。"],
	"card":["生日卡","111","","二十七岁。他总算记对了一次。"],
	"lining":["布料","11/01","cloth","裙子上那种布，洗得很软。"],
	"box":["八音盒","11","","第一声响，我就猜到是谁了。"],
	"slip":["启封条","111","","封条没有返潮。"],
	"foam":["软木托","111/001","","木头还带着船厂的味道。"],
	"ship":["瓶中船","111","","三根桅杆，一根也没断。"],
	"seal":["密封材料","1","seal","回寄的封口也备好了。"],
	"map":["展签","111","","最底下有行铅笔字。"],
	"tide":["潮纹藏品","111","craft","看，灯一照就能看见潮线。"],
	"base":["木座","11/01","","榫眼还是从前的尺寸。"],
	"tag":["铜名牌","1","","做它的人，原来姓许。"]
}
const CASES:=[
	{"title":"到岸再看","from":"母亲","dir":Vector2i.UP,"price":45,
	"order":["lunch","ticket","family"],
	"brief":"“先让他吃饱。等他看见回程票，再让他找到全家福。”",
	"letter":"妈，饭吃光了。回程票收好了。照片我压在铺位上头，每天睁眼就能看见你们。"},
	{"title":"楼上的生日","from":"旧街琴师","dir":Vector2i.RIGHT,"price":56,
	"intro":"那位母亲给了我这儿的地址。听说她儿子吃完饭才翻到照片。我也想让女儿慢一点拆开生日礼物。",
	"order":["card","lining","box"],
	"brief":"“先让她看完卡片，再揭开布。那段曲子，我练了整整一年。”",
	"letter":"她一听就跟着哼起来了。楼下卖面包的说，那天夜里他听了足足七遍。"},
	{"title":"寄往南堤","from":"玻璃匠","dir":Vector2i.LEFT,"price":72,
	"intro":"琴师说，那只八音盒连发条都没磕着。我这儿有条瓶中船，桅杆比牙签还细。能试着装一回吗？",
	"order":["slip","foam","ship","seal"],
	"brief":"“先撕封条、掀木托。船拿出来以后，留份材料给他封回件。”",
	"letter":"船到了，桅杆无损。他用剩下的封料寄回了港口的沙，说是压舱用。"},
	{"title":"缺席的展品","from":"街区收藏家","dir":Vector2i.DOWN,"price":138,
	"intro":"玻璃匠给我看过那封报平安的信。展柜就快到了，我还差件潮纹藏品，想连木座一起寄去。",
	"order":["map","tide","base","tag"],
	"brief":"“展签要摆在最前面。看够了潮纹，再装木座、安名牌。”",
	"letter":"展品入柜了。名牌上的许师傅也到了。原来他一直以为没人记得他的手艺。"}
]
var accepted:=false
var count:=0
var due:=0
var unread:=false
var offered:=false
var layout:={}

func current() -> Dictionary:
	return CASES[0 if count==0 else 1+(count-1)%(CASES.size()-1)]

func status(s) -> String:
	if not accepted: return "等待委托"
	if offered: return current().from+"来信"
	if due>0: return "预计%s送到"%Relative.when(due,s.day.day)
	if unread: return "收到回信"
	return current().title

func introduction() -> String:
	if count>=CASES.size(): return "上回寄的那件到了。听说你还在替人包东西，这回也想请你先看看。"
	return current().get("intro","")

func materials(s) -> String:
	for id in current().order:
		var kind:String=GOODS[id][2]
		if kind!="": return "店里出一件"+s.inv.info(kind).name+("，目前缺货。" if stock(s,id).is_empty() else "，封口时扣除。")
	return "寄件人备齐了东西。"

func start_next() -> bool:
	if not offered: return false
	offered=false
	return true

func stock(s,id:String) -> Array:
	var rows:=[]
	var kind:String=GOODS[id][2]
	if kind=="": return rows
	for item in s.inv.owned():
		if item.kind!=kind or not s.inv.stockable(item): continue
		if s.inv.held==item.id or s.trade.held_for(item.id)!="": continue
		rows.append(item)
	rows.sort_custom(func(a,b): return a.q<b.q if a.q!=b.q else a.id<b.id)
	return rows

func cells(id:String,pose:Dictionary) -> Array[Vector2i]:
	var offsets:=Grid.cells(GOODS[id][1],pose.rot)
	for i in offsets.size(): offsets[i]+=Vector2i(pose.x,pose.y)
	return offsets

func occupied(except:="") -> Dictionary:
	var result:={}
	for id in layout:
		if id!=except:
			for cell in cells(id,layout[id]): result[cell]=id
	return result

func check(id:String,anchor:Vector2i,rot:int) -> String:
	if id not in current().order or rot not in range(8): return "这件不在本单里。"
	return Grid.check(SIZE,occupied(id),Grid.cells(GOODS[id][1],rot),anchor)

func place(s,id:String,anchor:Vector2i,rot:int,uid:="") -> String:
	if not accepted or due or unread or offered: return "手边没有要寄的包裹。"
	var error:=check(id,anchor,rot)
	if error!="": return error
	if GOODS[id][2]!="":
		if stock(s,id).all(func(item): return item.id!=uid): return "店里的货动过了，得重新挑。"
	elif uid!="": return "请使用客人带来的原件。"
	layout[id]={"x":anchor.x,"y":anchor.y,"rot":rot,"uid":uid}
	return ""

func take_out(id:String) -> void:
	if due==0: layout.erase(id)

## 从包口向每条纵深扫入，只看该列最前的一件。打开时只能沿同一方向直取。
## 凹位、过宽和遮挡均按实格计算，已取出的物品不再挡住下一层。
func exposure(step:int) -> Dictionary:
	var job:=current()
	var outward:Vector2i=job.dir
	var front:={}
	var depth_by_lane:={}
	var visible:={}
	for i in range(step,job.order.size()):
		var id:String=job.order[i]
		if not layout.has(id): continue
		for cell in cells(id,layout[id]):
			var lane:=cell.x if outward.y else cell.y
			if lane not in range(1,4): continue
			var depth:=cell.x*outward.x+cell.y*outward.y
			if not front.has(lane) or depth>depth_by_lane[lane]:
				front[lane]=id
				depth_by_lane[lane]=depth
	for id in front.values(): visible[id]=true
	return visible

func trial(step:int) -> String:
	var job:=current()
	if step<0 or step>=job.order.size(): return "已经全部取出。"
	for id in job.order:
		if not layout.has(id): return "还没放入%s。"%GOODS[id][0]
	var id:String=job.order[step]
	for cell in cells(id,layout[id]):
		var lane:=cell.x if job.dir.y else cell.y
		if lane==0 or lane==4: return "%s卡在包沿，往中间挪。"%GOODS[id][0]
	var visible:=exposure(step)
	if not visible.has(id): return "%s被挡住了。"%GOODS[id][0]
	for other in visible:
		if other!=id: return "%s露出来了，要藏到后面。"%GOODS[other][0]
	return ""

func post(s) -> String:
	if not accepted or due or unread or offered or s.away() or s.day.shop=="open": return "请在歇业时办理寄件。"
	var job:=current()
	var consume:=[]
	for step in job.order.size():
		var error:=trial(step)
		if error!="": return error
		var id:String=job.order[step]
		if GOODS[id][2]=="": continue
		var uid:String=layout[id].uid
		if consume.has(uid) or stock(s,id).all(func(item): return item.id!=uid):
			return "%s跟刚才不一样了，得重新挑。"%GOODS[id][0]
		consume.append(uid)
	for uid in consume: s.inv.remove(uid)
	due=s.day.day+2
	s.day.record("寄出《%s》，等邮局回信。"%job.title)
	s.changed()
	return ""

func morning(s) -> void:
	if due<=0 or s.day.day<due: return
	var job:=current()
	s.day.post(job.price,"尾款","包裹 · "+job.title)
	s.day.record("《%s》已签收 · +%d G，打包台有回信。"%[job.title,job.price])
	layout.clear()
	due=0
	unread=true

func read_reply() -> void:
	if not unread: return
	count+=1
	unread=false
	offered=true

func dump() -> Dictionary:
	return {"accepted":accepted,"count":count,"due":due,"unread":unread,"offered":offered,"layout":layout.duplicate(true)}

static func _int_ok(value,maximum:=2147483647) -> bool:
	return (value is int or value is float) and value>=0 and value<=maximum and int(value)==value

func restore(data:Dictionary) -> bool:
	if not data.has_all(dump().keys()) or not data.layout is Dictionary: return false
	if not data.offered is bool: return false
	if not (data.accepted is bool and data.unread is bool and _int_ok(data.count) and _int_ok(data.due)): return false
	if not data.accepted and (data.count or data.due or data.unread or data.layout): return false
	if data.unread and (data.due or data.layout): return false
	count=int(data.count)
	due=int(data.due)
	unread=data.unread
	accepted=data.accepted
	offered=data.offered
	if offered and (count==0 or due or unread or data.layout): return false
	layout={}
	for id in data.layout:
		var pose=data.layout[id]
		if id not in current().order or not pose is Dictionary or not pose.has_all(["x","y","rot","uid"]): return false
		if not (_int_ok(pose.x,4) and _int_ok(pose.y,4) and _int_ok(pose.rot,7) and pose.uid is String): return false
		if (GOODS[id][2]=="")!=(pose.uid=="") or pose.uid.length()>64: return false
		if check(id,Vector2i(pose.x,pose.y),int(pose.rot))!="": return false
		layout[id]={"x":int(pose.x),"y":int(pose.y),"rot":int(pose.rot),"uid":pose.uid}
	if due>0:
		for step in current().order.size():
			if trial(step)!="": return false
	return true
