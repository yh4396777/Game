extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 委托人的原件只存在于本单。店货在摆放时记编号，不挪动库存，封口前复核并只扣一次。
const Grid=preload("res://pack/grid.gd")
const SIZE:=Vector2i(5,5)
const GOODS:={
	# 名称、格形、自备库存（空串为客供）
	"lunch":["海苔饭盒","11/10/10",""],
	"ticket":["船票","11",""],
	"family":["全家福","11/11",""],
	"card":["生日卡","111",""],
	"lining":["布料","11/01","cloth"],
	"box":["八音盒","11",""],
	"slip":["启封条","111",""],
	"foam":["软木托","111/001",""],
	"ship":["瓶中船","111",""],
	"seal":["密封材料","1","seal"],
	"map":["展签","111",""],
	"tide":["潮纹藏品","111","craft"],
	"base":["木座","11/01",""],
	"tag":["铜名牌","1",""]
}
const CASES:=[
	{"title":"到岸再看","from":"母亲","dir":Vector2i.UP,"price":45,
	"order":["lunch","ticket","family"],
	"brief":"饭盒放在袋口。\n他拿了回程票，再让他看见咱们仨。",
	"turn":"family",
	"letter":"妈，饭吃光了，回程票收好了。咱仨那张照片，我贴在铺位上头了。每天一睁眼，就看见你俩在码头等我。",
	"reverse":"妈，饭吃光了，回程票收好了。十六号，我记住了。翻过来才看见，你们俩还穿着那两件旧外套。"},
	{"title":"楼上的生日","from":"旧街琴师","dir":Vector2i.RIGHT,"price":56,
	"intro":"我给闺女买了个八音盒当生日礼物，能帮我包一下吗？上回寄饭盒的那位大姐让我来找你。",
	"returning":"上回那只八音盒，闺女喜欢得很。这回我又挑了首她小时候爱唱的歌，还想请你包。",
	"order":["card","lining","box"],
	"brief":"卡片搁最上面，半句留给她唱。\n布要裹紧，别叫八音盒先出声。",
	"turn":"card","against":[["lining","box","布和八音盒之间还空着。"]],
	"reverse":"她来电话了，说卡片拿反了。翻过来一看是我那半句，她就跟着八音盒唱完了。",
	"letter":"她打电话来，开口就唱了下半句。我问她喜欢不喜欢，听筒里那八音盒还响着呢。"},
	{"title":"寄往南堤","from":"玻璃匠","dir":Vector2i.LEFT,"price":72,
	"intro":"旧街那位琴师说，给他闺女寄的八音盒是你包的。我想寄条瓶中船去南堤，桅杆比牙签还细。你看怎么包稳妥？",
	"returning":"南堤又订了一条瓶中船。上回的木托挺管用，这回还照老样子包，行吗？",
	"order":["slip","foam","ship","seal"],
	"brief":"封条贴着木托，木托抵住船身。\n底下留点封料，他还要回寄。",
	"turn":"slip","against":[["slip","foam","封条没贴上木托。"],["foam","ship","船身还没靠稳木托。"]],
	"reverse":"他一眼认出了封条背面那枚旧戳。船平安到了。他用剩下的封料寄回了半把南堤的沙。",
	"letter":"船到了，桅杆无损。他用剩下的封料寄回了港口的沙，说是压舱用。"},
	{"title":"缺席的展品","from":"街区收藏家","dir":Vector2i.DOWN,"price":138,
	"intro":"听玻璃匠说，他那瓶中船寄到南堤，一根桅杆都没断。我这儿办展还缺件潮纹藏品。你要是有，能连木座一块儿寄来吗？",
	"returning":"展馆想再收一件潮纹藏品，跟上回那件摆一块儿。你手头还有吗？",
	"order":["map","tide","base","tag"],
	"brief":"展签搁最上头，下面是潮纹。\n铜牌挨着木座放，别磕花了展品。",
	"turn":"tag","against":[["tag","base","铜牌跟木座还隔着一截。"]],
	"reverse":"摆好木座，我才把铜牌翻过来。一个许字，倒教我认出了老熟人。开馆那天他也来了。",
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
	if count>=CASES.size(): return current().returning
	return current().get("intro","")

func materials(s) -> String:
	for id in current().order:
		var kind:String=GOODS[id][2]
		if kind!="":
			var name:String=s.inv.info(kind).name
			return "店里还缺"+name+" × 1" if stock(s,id).is_empty() else "封口时用掉"+name+" × 1"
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
	if accepted and not due and not unread and not offered: layout.erase(id)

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

func _layer(step:int) -> Dictionary:
	var job:=current()
	if step<0 or step>=job.order.size(): return {"id":"","why":"已经全部取出。"}
	for id in job.order:
		if not layout.has(id): return {"id":id,"why":"还没放入%s。"%GOODS[id][0]}
	var id:String=job.order[step]
	for cell in cells(id,layout[id]):
		var lane:=cell.x if job.dir.y else cell.y
		if lane==0 or lane==4: return {"id":id,"why":"%s卡在包沿。"%GOODS[id][0]}
	var visible:=exposure(step)
	if not visible.has(id): return {"id":id,"why":"%s被挡住了。"%GOODS[id][0]}
	for other in visible:
		if other!=id: return {"id":other,"why":"%s从%s旁边露出来了。"%[GOODS[other][0],GOODS[id][0]]}
	return {}

func trial(step:int) -> String:
	return _layer(step).get("why","")

func _touches(a:String,b:String)->bool:
	var edges:=cells(b,layout[b])
	for cell in cells(a,layout[a]):
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if cell+delta in edges: return true
	return false

# 手上的袋口、交寄时与续玩时检查同一摆法。先报眼前卡住的那一件。
func snag()->Dictionary:
	var job:=current()
	for i in job.order.size():
		var problem:=_layer(i)
		if problem: return problem
	for pair in job.get("against",[]):
		if not _touches(pair[0],pair[1]): return {"id":pair[0],"other":pair[1],"why":pair[2]}
	return {}

func charge(s)->Dictionary:
	var consume:=[]
	for id in current().order:
		if GOODS[id][2]=="": continue
		if not layout.has(id): return {"why":"还缺%s。"%GOODS[id][0]}
		var uid:String=layout[id].uid
		if consume.has(uid) or stock(s,id).all(func(item): return item.id!=uid):
			return {"why":"%s跟刚才不一样了，得重新挑。"%GOODS[id][0]}
		consume.append(uid)
	return {"items":consume}

func post(s) -> String:
	if not accepted or due or unread or offered or s.away() or s.day.shop=="open": return "请在歇业时办理寄件。"
	var job:=current()
	var problem:=snag()
	if problem: return problem.why
	var quoted:=charge(s)
	if quoted.has("why"): return quoted.why
	var consume:Array=quoted.items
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
	due=0
	unread=true

func reply()->String:
	if not unread: return ""
	var job:=current()
	return job.reverse if int(layout[job.turn].rot)&4 else job.letter

func read_reply() -> void:
	if not unread: return
	layout.clear()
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
	if data.unread and data.due: return false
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
	if (due>0 or unread) and not snag().is_empty(): return false
	return true
