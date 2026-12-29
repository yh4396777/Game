extends RefCounted
## 到店的旧物。客人只带一件，试过仍归本人；同一单只能交割一次。
const Cast=preload("res://core/cast.gd")
const Radio=preload("res://shop/radio_deal.gd")
const Inventory=preload("res://pack/inventory.gd")
const Growth=preload("res://shop/growth.gd")
const Goods=preload("res://shop/handcraft.gd")
const ORDER:=["scrap_radio","pocket_watch","plate_camera","lamp_oil","crate"]
const SELLERS:=["porter","keeper","clerk","tailor","baker","family","engineer","office","bar"]
const NAMES:=["旧收音机","航海怀表","座式老相机","煤油灯","封存货箱"]
const ASKS:=[80,62,85,46,66]
const INTRO:=[
	"老雷，昨晚还响着呢，今早就没声了。八十块你收不收？",
	"这块怀表走走停停的。老雷，六十二块，能收吗？",
	"从老照相馆盘来的，快门有些涩。八十五块，怎么样？",
	"老雷，换下来的煤油灯，四十六块钱。你看看还中不中用。",
	"这箱子是我买下的尾货，钥匙没了。你能打开的话，六十六块，连里头的东西一块儿卖。"]
const DETAIL:=[
	"我平时听港务台，九十三点六。响过两声，才报船号。",
	"拧几下顶上的小轮。遇上好机芯，那声儿和淌水一样匀。",
	"暗盒没开过，冲洗房早拆了，里头有东西也归你。",
	"有人说是芯子短了。试的时候离火远点，别漏油了。",
	"铅封上是码头的印子。开锁随你，看过咱们再谈价。"]
const MATERIAL:={"pocket_watch":"spring","plate_camera":"lens","lamp_oil":"cloth"}
const SPLIT:={"pocket_watch":"spring","plate_camera":"lens","lamp_oil":"tin"}
const SOURCE:="柜台收进 · "
const SPACE:=5

static func content(row:Dictionary)->String:
	if row.kind!="crate": return row.kind
	if row.extra: return "pocket_watch"
	return "plate_camera" if row.fault=="speaker" else "lamp_oil"

static func _whole(n,limit:int)->bool:
	return (n is int or n is float) and n==int(n) and n>=0 and n<=limit

static func valid_stock(s,b)->bool:
	var a:Dictionary=b.antique
	if not a.has_all(["seen","last","goods","loupe"]) or a.size()!=4 or not a.loupe is bool: return false
	if not _whole(a.last,s.day.day) or not _whole(a.seen,a.last) or (a.last==0)!=(a.seen==0): return false
	if not a.goods is Dictionary or a.goods.size()>mini(a.seen,SPACE): return false
	a.last=int(a.last)
	a.seen=int(a.seen)
	var dates:={}
	for id in a.goods:
		if not id is String or not s.inv.issued(id) or s.inv.items.has(id) or b.rack.has(id) or b.outside.has(id): return false
		if b.box.has(id) or b.sold.has(id) or b.generator.get("id")==id: return false
		var row=a.goods[id]
		if not row is Dictionary or row.size()!=5 or not row.has_all(["kind","q","cost","day","extra"]): return false
		if not row.kind in MATERIAL or not _whole(row.q,100) or row.q<1 or not _whole(row.cost,200) or row.cost<1: return false
		if not row.extra is bool or not _whole(row.day,a.last) or row.day==0 or dates.has(int(row.day)): return false
		if int(row.q) not in [44,65,68,95,96] or row.extra!=(row.q>=95): return false
		for key in ["q","cost","day"]: row[key]=int(row[key])
		dates[row.day]=true
	return true

static func current(s)->bool:
	return s.trade.serving and s.trade.current().has("antique")

static func take_loupe(s)->void:
	if not s.bench.antique.loupe:
		s.bench.antique.loupe=true
		s.changed()

static func valid_queue(s)->bool:
	var active:=false
	for guest in s.trade.queue:
		if not guest.has("antique"): continue
		if active or not guest.antique in ORDER or not guest.id in SELLERS: return false
		if guest.kind!=guest.antique or not guest.seller or guest.offers or not guest.get("shop_visit",false): return false
		if guest.get("reconsidered") not in [true,false] or guest.get("case_open") not in [true,false]: return false
		if guest.case_open and guest.antique!="crate": return false
		if not s.bench.antique.loupe and not s.bench.bought.has("radio"): return false
		if s.bench.antique.last>=s.day.day or guest.antique!=ORDER[s.bench.antique.seen%ORDER.size()] and not (s.bench.antique.seen%ORDER.size()==4 and guest.antique=="scrap_radio"): return false
		active=true
	return true

static func can_pick(s)->bool:
	return s.skills.knows("pick") and not s.carried("lockpick").is_empty()

static func _append(s,g:Dictionary)->void:
	var t=s.trade
	t.queue.append(g)
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

static func collector(s)->void:
	var t=s.trade
	if t.queue.size()>=10 or t.queue.any(func(g):return g.id=="collector"): return
	for it in s.inv.list_at("shelf"):
		if it.kind not in ["pocket_watch","plate_camera","lamp_oil","old_print","receiver"]: continue
		if not it.origin.begins_with(SOURCE) or t.held_for(it.id)!="" or t.queue.any(func(g):return g.kind==it.kind): continue
		if it.get("personal",false) or it.get("marked",false) or it.get("order_tags",[]) or it.get("order","")!="": continue
		if it.kind=="receiver" and (not it.has("device") or not Radio.Device.tuned(it.device)): continue
		# 磨穿的镀层翻新后仍有痕迹。照开价收这类旧件，工料未必挣得回来。
		var rate:=136 if it.q>=95 else (96 if it.q>=60 else 54)
		var g:={"id":"collector","name":Cast.person("collector").name,"kind":it.kind,"seller":false,
			"qty":1,"min_q":int(it.q),"priority":5,"story":false,"offers":[],"shop_visit":true,"no_booking":true,
			"line":"你柜里那件%s，能拿来给我看看吗？"%s.inv.info(it.kind).name,
			"more":"我收的是咱们港里用过的东西。翻新可以，老记号别磨掉。","rate":rate,"budget":610}
		if t.price_for(s.inv,it.id,g)>0:
			_append(s,g)
			return

static func add_visitor(s)->void:
	if not s.flow.modern or s.flow.stage!="trading" or s.day.shop!="fresh" or s.flow.report or s.ending: return
	var t=s.trade
	var a:Dictionary=s.bench.antique
	collector(s)
	if not a.loupe and not s.bench.bought.has("radio"): return
	if Growth.sale_days(s)<2 or not Growth.allows(s,"workshop") or s.flow.acknowledged<1: return
	if t.queue.size()>=10 or a.last>=s.day.day or t.queue.any(func(g):return g.has("antique")): return
	var index:int=a.seen%ORDER.size()
	if index==4 and not can_pick(s): index=0
	for id in SELLERS:
		if t.queue.any(func(g):return g.id==id): continue
		var hello:String=INTRO[index]
		if a.loupe and a.seen==0: hello="瞧你窗边摆了放大镜，还收旧货吧？"+hello
		_append(s,{"id":id,"name":Cast.person(id).name,"kind":ORDER[index],"seller":true,"offers":[],"priority":6,
			"budget":0,"story":false,"line":hello,"more":DETAIL[index],"offer_label":"搁这儿，我瞧瞧。",
			"shop_visit":true,"no_booking":true,"antique":ORDER[index],"reconsidered":false,"case_open":false})
		return

static func offer(s)->Dictionary:
	if not current(s) or s.day.shop!="open" or s.flow.report or s.ending or s.bench.antique.last>=s.day.day: return {}
	var g:Dictionary=s.trade.current()
	var index:=ORDER.find(g.antique)
	if index<0: return {}
	var roll:=posmod(hash([s.draw_seed,s.day.day,g.antique,g.id]),60)
	var rare:=roll<15
	var fault:=roll%3
	if s.bench.antique.seen==0:
		fault=0
		rare=true
	var ask:int=ASKS[index]+(9 if g.reconsidered else 0)
	var q:=96 if rare else (68 if roll%2==0 else 44)
	if index==4: q=95 if rare else 65
	var cuts:=[13,24,36]
	var floor_price:int=ask-cuts[fault] if index==0 else ask-(7 if rare else (18 if q>60 else 27))
	return {"kind":g.antique,"name":NAMES[index],"visit":s.trade.visit_key(),"day":s.day.day,
		"q":q,"fault":Radio.PARTS[fault],"extra":rare,"ask":ask,"minimum":floor_price,
		"raised":g.reconsidered,"open":g.case_open,"seller":g.name}

# 货主也能听见机子重新发声。再进柜台、读档后仍照新价谈。
static func reveal(s,row:Dictionary)->bool:
	if row.is_empty() or row!=offer(s) or row.raised: return false
	s.trade.queue[0].reconsidered=true
	s.trade.queue[0].line="老雷，这件我想再加九块。%d 块，咱们再商量商量。"%(row.ask+9)
	s.changed()
	return true

static func unlock(s,row:Dictionary)->bool:
	if row.is_empty() or row!=offer(s) or row.kind!="crate" or row.open or not can_pick(s): return false
	s.trade.queue[0].case_open=true
	s.trade.queue[0].line="箱盖松了，货还在里头。老雷，这箱货你收不收？"
	s.changed()
	return true

static func bids(row:Dictionary)->Array:
	if row.kind=="scrap_radio": return [row.ask,row.ask-13,row.ask-24,row.ask-36]
	return [row.ask,row.ask-7,row.ask-18,row.ask-27]

static func _finish(s)->void:
	s.bench.antique.last=s.day.day
	s.bench.antique.seen+=1
	s.changed()

static func settle(s,row:Dictionary,pay:int)->String:
	if not row or row!=offer(s): return "货主已经换了，再问问价。"
	if pay==-1:
		_finish(s)
		return "pass"
	if pay not in bids(row): return "价改了，重新问问。"
	if row.kind=="crate" and not row.open: return "先试开这把锁。"
	if pay>s.day.cash: return "还差 %d G。"%(pay-s.day.cash)
	var b=s.bench
	if pay<row.minimum:
		b._note(s,"%s没答应 %d G，把%s带走了。"%[row.seller,pay,row.name])
		_finish(s)
		return "refused"
	var kind:=content(row)
	if kind=="scrap_radio" and b.rack.size()>=b.RACK or kind!="scrap_radio" and b.antique.goods.size()>=SPACE:
		return "工位满了，这件先放回去吧。"
	if not s.day.post(-pay,"采购",row.seller,kind,1): return "钱没点齐。"
	s.trade.paid+=pay
	var id:String=s.inv.issue()
	if kind=="scrap_radio":
		b.rack[id]=Radio.machine(row,id,pay)
		b.rack[id].origin=SOURCE+row.seller
	else:
		b.antique.goods[id]={"kind":kind,"day":s.day.day,"q":row.q,"cost":pay,"extra":row.extra}
	b._note(s,"%s的%s，%d G 收下，放在手作台上。"%[row.seller,s.inv.info(kind).name,pay])
	_finish(s)
	return "bought"

static func work(s,id:String,split:bool)->Dictionary:
	if not s.bench.antique.goods.has(id) or not s.bench.available(s) or s.flow.report or s.ending: return {}
	var row:Dictionary=s.bench.antique.goods[id]
	var part:Dictionary={} if split else Goods.spare(s,MATERIAL[row.kind])
	return {"id":id,"row":row.duplicate(),"part":part.duplicate(true),"split":split,"day":s.day.day,"hour":s.day.hour}

static func restore_piece(s,quote:Dictionary,received:Array)->String:
	if not quote or quote!=work(s,quote.id,quote.split): return "工位上的东西换过了，重新看一眼吧。"
	var row:Dictionary=quote.row
	var kind:String=row.kind
	if not quote.split and not quote.part: return "背包里还缺"+s.inv.info(MATERIAL[kind]).name+"。"
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "先把背包理一理吧。"
	var additions:=[]
	var cost:int=row.cost
	if quote.split:
		additions.append(SPLIT[kind])
		if row.extra: additions.append("electronic" if kind!="lamp_oil" else "wire")
	else:
		cost+=int(quote.part.get("cost",0))
		trial.remove(quote.part.id)
		if kind=="plate_camera" and row.extra: additions.append("old_print")
	var ids:=[]
	if not quote.split:
		var entry:={"id":quote.id,"kind":kind,"origin":SOURCE+"翻新","home":"","loc":"shelf","q":row.q,"rot":0,"cost":cost}
		if not trial.reclaim(entry): return "腾个放成品的地方，旧件还在工位。"
		ids.append(quote.id)
	for extra in additions:
		var uid:String=trial.add(extra,"bag",row.q,SOURCE+s.inv.info(kind).name)
		if uid=="": return "背包里还得腾个空，旧件留在工位。"
		trial.items[uid].cost=cost if quote.split and ids.is_empty() else 0
		ids.append(uid)
	if not s.inv.restore(trial.dump()): return "东西还在工位，等会儿再来。"
	s.bench.antique.goods.erase(quote.id)
	s.bench._note(s,("拆开了" if quote.split else "翻新了")+s.inv.info(kind).name+"。")
	s.day.advance_hour()
	s.skills.practice("assembly")
	received.append_array(ids)
	s.changed()
	return ""
