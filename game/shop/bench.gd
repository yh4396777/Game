extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## The rack holds whole machines, each with a small private tray.
## Entries in the personal box and outside holders are the actual parts, not rewards.
const D = preload("res://shop/device.gd")
const RadioDeal=preload("res://shop/radio_deal.gd")
const RACK := 5
const BOX := 12
const CLIENTS := {"bar":"酒吧老板","keeper":"旅店掌柜","engineer":"退休工程师","porter":"仓库领班","collector":"收藏家"}
const OFFERS := {
	"radio":["scrap_radio",11,"original","旧磅房清出来的，收不到台。开盖用测试笔查一查，坏件能焊，也能换。"],
	"fan_a":["desk_fan",16,"quiet","南楼客房撤下的。马达轻声，少了个摆头轮。"],
	"fan_b":["desk_fan",14,"noisy","南楼洗衣房撤下的。能左右送风，高档时轴承有点响。"],
	"player":["turntable",33,"standard","原主换过音色板，留了两张试音片。听听《旧港纪念》，合唱还在吗？"],
	"box":["port_box",17,"empty","旧港系列，音色板让人拆走了。和海燕唱片机用的是同一款。"],
	"tone":["record",6,"standard","海燕唱片机和旧港八音盒都装得上。通用板只能奏出前半段弦音。"],
	"swing":["fan",5,"standard","给南风台扇装上这只轮子，风就能吹到两边了。"],
	"board":["radio",8,"standard","船厂留下的接收板。收音机能试音却收不到台，先查查这块板。"],
	"speaker":["radio",7,"standard","手摇收音机用的扬声器。试音时也没声，可以查查它。"],
	"plug":["radio",3,"standard","手摇收音机用的插头。指示灯都不亮，先查这里。"],
	"umbrella":["umbrella",5,"","伞骨折了。送到拆解分拣台，还能收回布料和发条。"],
	"cloth":["cloth",5,"","一小匹斜纹布。再找两块木板，能在木工台做一艘帆船模型。"],
	"kit":["kit",18,"","把坏零件拆到托盘上再焊。每焊好一件，用掉一个修理包。"]}
var rack:={}
var box:={}
var sold:={}
var outside:={}
var jobs:={}
var bought:={}
var trust:={}
var sample:={}
var playing:=""
var history:=[]
var last_intake:=0
var last_fan:=0
var serial:=0
var festival:={}
var handmade:=false
var radio_refused:=0
var antique:={"seen":0,"last":0,"goods":{},"loupe":false}
var generator:={}

func dump() -> Dictionary:
	return {"rack":rack,"box":box,"sold":sold,"outside":outside,"jobs":jobs,"bought":bought,
		"trust":trust,"sample":sample,"playing":playing,"history":history,
		"last_intake":last_intake,"last_fan":last_fan,"serial":serial,"festival":festival,"handmade":handmade,"radio_refused":radio_refused,
		"antique":antique,"generator":generator}.duplicate(true)

func restore(data:Dictionary,s) -> bool:
	var sample_data:=dump()
	for k in sample_data:
		if not data.has(k): return false
		if sample_data[k] is int:
			var n=data[k]
			if not (n is int or n is float) or n<0 or n!=int(n): return false
			set(k,int(n))
		else:
			if typeof(sample_data[k])!=typeof(data[k]): return false
			set(k,data[k].duplicate(true) if data[k] is Dictionary or data[k] is Array else data[k])
	if rack.size()>RACK or box.size()>BOX: return false
	if generator:
		if generator.size()!=4 or generator.get("source")!=preload("res://shop/landed_goods.gd").SLUICE: return false
		if not generator.get("id") is String or not s.inv.issued(generator.id) or s.inv.items.has(generator.id): return false
		for key in ["installed","last"]:
			var value=generator.get(key)
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value!=int(value) or value<1 or value>s.day.day: return false
			generator[key]=int(value)
		if generator.last!=s.day.day or not s.harbor.trail.stamps.has(generator.source): return false
	if not preload("res://shop/till_antique.gd").valid_stock(s,self): return false
	if radio_refused>s.day.day or radio_refused>0 and bought.get("radio",0)==radio_refused: return false
	if not festival.is_empty():
		if not (festival.get("day") is int or festival.get("day") is float) or festival.day<1 or int(festival.day)!=festival.day: return false
		if festival.get("track") not in ["","choir","solo","waltz"]: return false
		for k in ["drinks","coat"]:
			if not festival.get(k) is String: return false
	var seen:={}
	for id in s.inv.items:
		var item:Dictionary=s.inv.items[id]
		if item.has("device"):
			if not D.valid(item.device,seen) or item.device.id!=id or item.device.owner!="" or item.kind!=D.actual_kind(item.device) or not D.saleable(item.device): return false
		elif seen.has(id): return false
		else: seen[id]=true
	for group in [rack,outside]:
		for id in group:
			if not D.valid(group[id],seen) or group[id].id!=id or not s.inv.issued(id): return false
			if group[id].owner!="" and not jobs.has(id) and rack.has(id): return false
	for id in box:
		if not D.valid_part(box[id],seen) or box[id].id!=id: return false
	for id in sold:
		var entry=sold[id]
		if not entry is Dictionary or not entry.get("buyer") is String or not D.valid_part(entry.get("part"),seen) or entry.part.id!=id: return false
		if entry.get("price")!=bid(entry.part): return false
	for pid in seen:
		if pid.begins_with("R"):
			var n:=str(pid).trim_prefix("R").to_int()
			if n<1 or n>serial or pid!="R%05d"%n: return false
		elif not s.inv.issued(pid.get_slice("-",0)): return false
	for id in jobs:
		var job=jobs[id]
		if not job is Dictionary or not CLIENTS.has(job.get("client")) or not job.get("terms") is String: return false
		if job.get("type") not in ["clean","spec","sample","bulk"] or not job.get("seen") is Dictionary or not job.get("required") is String: return false
		if job.type=="sample" and not _valid_sample(job.seen,s): return false
		if not job.get("reason","") is String: return false
		for k in ["fee","due","check"]:
			if not (job.get(k) is float or job.get(k) is int) or job[k]<0 or int(job[k])!=job[k]: return false
		if job.get("status") in ["open","rework"]:
			if not rack.has(id) or rack[id].owner!=job.client: return false
		elif job.get("status") not in ["away","claim","settled"] or not outside.has(id): return false
	for id in trust:
		if not CLIENTS.has(id) or not (trust[id] is float or trust[id] is int): return false
	for id in bought:
		if not OFFERS.has(id) or not (bought[id] is int or bought[id] is float): return false
	if not sample.is_empty() and not _valid_sample(sample,s): return false
	return playing=="" or rack.has(playing) and rack[playing].owner=="" and D.tuned(rack[playing])

func _valid_sample(data:Dictionary,s) -> bool:
	return data.get("id") is String and s.inv.issued(data.id) and data.get("quiet") is bool and data.get("swing") is bool

func _note(s,line:String) -> void:
	s.day.record(line)
	history.push_front("第 %d 日　%s"%[s.day.day,line])
	if history.size()>24: history.pop_back()

func available(s) -> bool:
	return not s.away() and s.day.shop!="open" and s.day.hour<22 and s.day.pressure<5

func _closed_reason(s) -> String:
	if s.away(): return "回到店里再动手。"
	if s.day.shop=="open": return "先把店门关上，再来忙手作台。"
	return "今天先歇歇，明早再来。"

func _work(s,d:Dictionary) -> String:
	if not available(s): return _closed_reason(s)
	if not rack.has(d.id): return "这台机器已经搬走了。"
	if not d.work:
		if s.day.hour>=18 and not s.flow.modern: return "明早再开工"
		d.work=true
		s.day.advance_hour()
		d.was_broken=not D.state(d).runs
	if playing==d.id: playing=""
	if d.id==s.neighbours.theatre.uid: s.neighbours.theatre.background=false
	return ""

func clean(s,id:String,cell:int) -> String:
	if not rack.has(id) or cell<0 or cell>=D.DUST: return "刷子挪到铭牌上再擦。"
	var d:Dictionary=rack[id]
	if cell in d.clean: return ""
	var err:=_work(s,d)
	if err=="": d.clean.append(cell)
	return err

func turn(s,id:String,amount:float) -> String:
	if not rack.has(id) or not rack[id].parts.has("screw"): return "螺钉已经取下来了。"
	var d:Dictionary=rack[id]
	var angle:=clampf(d.turn+amount,0,D.TURNS)
	if is_equal_approx(float(d.turn),angle): return ""
	var err:=_work(s,d)
	if err=="": d.turn=angle
	return err

func detach(s,id:String,slot:String) -> String:
	if not rack.has(id): return "机身已移走"
	var d:Dictionary=rack[id]
	var reason:=D.blocked(d,slot)
	if reason!="": return reason
	if d.tray.size()>=10: return "托盘满了，先挪几件到零件盒。"
	var err:=_work(s,d)
	if err!="": return err
	var p:Dictionary=d.parts[slot]
	d.parts.erase(slot)
	d.tray[p.id]=p
	d.tests.clear()
	d.probed.erase(slot)
	return ""

func locate(d:Dictionary,pid:String) -> Dictionary:
	return d.tray.get(pid,box.get(pid,{}))

func transfer(s,id:String,pid:String,to_box:bool) -> String:
	if not available(s): return _closed_reason(s)
	if not rack.has(id): return "这台机器已经搬走了。"
	var d:Dictionary=rack[id]
	var src:Dictionary=d.tray if to_box else box
	var dest:Dictionary=box if to_box else d.tray
	if not src.has(pid): return "托盘里没这件了。" if to_box else "零件盒里没这件了。"
	if dest.size()>=(BOX if to_box else 10): return "零件盒满了。" if to_box else "托盘满了。"
	if not to_box and not D.fits(d,src[pid]): return "这台机器用不了这件零件。"
	dest[pid]=src[pid]
	src.erase(pid)
	return ""

func install(s,id:String,pid:String,slot:String) -> String:
	if not rack.has(id): return "机身已移走"
	var d:Dictionary=rack[id]
	var p:=locate(d,pid)
	if p.is_empty() or slot!=p.slot or not D.fits(d,p): return "这件零件装不到这里。"
	if p.flip: return "拿反了，翻过来再装。"
	var reason:=D.blocked(d,slot,true)
	if reason!="": return reason
	var err:=_work(s,d)
	if err!="": return err
	d.tray.erase(pid)
	box.erase(pid)
	d.parts[slot]=p
	if slot=="screw": d.turn=D.TURNS
	d.tests.clear()
	d.probed.erase(slot)
	return ""

func repair_kit(s) -> String:
	for item in s.skills.available(s,["kit"]):
		if s.trade.held_for(item.id)=="": return item.id
	return ""

func missing_kit(s) -> String:
	if bought.get("kit",0)==s.day.day: return "还缺一个修理包，旧货行明天才补货。"
	return "还缺一个修理包，旧货行卖 %d G。"%OFFERS.kit[1]

func mend(s,id:String,pid:String,kit:String) -> String:
	if not rack.has(id) or not rack[id].tray.has(pid): return "先把坏零件拆到托盘上。"
	var d:Dictionary=rack[id]
	var p:Dictionary=d.tray[pid]
	if not p.broken: return "这件没坏，省下修理包吧。"
	var material:Dictionary=s.inv.items.get(kit,{})
	if material.get("kind")!="kit" or not s.skills._free(material) or s.trade.held_for(kit)!="": return missing_kit(s)
	var err:=_work(s,d)
	if err!="": return err
	p.broken=false
	p.repair=kit
	p.cost+=material.get("cost",0)
	s.inv.remove(kit)
	return ""

func receive(s,id:String) -> String:
	var item:Dictionary=s.inv.items.get(id,{})
	if not available(s): return _closed_reason(s)
	if not s.inv.is_owned_location(item.get("loc")) or item.home!="": return "把东西带回店里再拆。"
	if item.get("order","")!="" or s.trade.held_for(id)!="": return "这件给客人留着，换一件吧。"
	if item.kind=="port_tone":
		if box.size()>=BOX: return "零件盒已满"
		box[id]=D.part(id,"record","tone","original","")
		box[id].cost=item.get("cost",0)
	elif item.kind in D.MODELS:
		if rack.size()>=RACK: return "工位满了，先把合好的货收回"
		rack[id]=item.device if item.has("device") else D.make(item)
	else: return "没有合适的夹具"
	s.inv.remove(id)
	return ""

func _credit(s,d:Dictionary) -> void:
	if d.fixed or not d.get("was_broken",false) or not D.state(d).runs: return
	d.fixed=true
	s.skills.practice("assembly")
	if d.model=="radio": s.market.flags.radio_craft=true
	_note(s,s.inv.info(D.actual_kind(d)).name+"又响了。")

func pack(s,id:String) -> String:
	if not available(s): return _closed_reason(s)
	if not rack.has(id): return "工位上已经没这台了。"
	if rack[id].owner!="": return "客人寄修的机器，得还给本人。"
	var d:Dictionary=rack[id]
	if not D.saleable(d): return D.closure_hint(d)
	if not D.state(d).runs and d.model!="radio": return "机器还没转起来，先查查哪件没装好。"
	var kind:=D.actual_kind(d)
	var entry:={"id":id,"kind":kind,"origin":d.origin,"home":"","loc":"shelf","q":int(d.q),
		"rot":0,"cost":D.basis(d),"device":d}
	if not s.inv.reclaim(entry): return "柜子和背包都放不下，机器还在工位上。"
	if id==s.neighbours.theatre.uid: s.neighbours.theatre.background=false
	_credit(s,d)
	d.kind=kind
	d.work=false
	rack.erase(id)
	if playing==id: playing=""
	return ""

func offer_name(s,key:String) -> String:
	var row:Array=OFFERS[key]
	return D.label(row[0],key) if row[0] in D.SLOTS else s.inv.info(row[0]).name

func offer_price(s,key:String)->int:
	return RadioDeal.lot(s).ask if s.flow.modern and key=="radio" else OFFERS[key][1]

func in_stock(s,key:String)->bool:
	if s.flow.modern and key=="radio": return RadioDeal.available(s)
	return bought.get(key,0)!=s.day.day

func buy(s,key:String,received:Array=[]) -> String:
	if s.flow.modern and key=="radio": return RadioDeal.buy(s)
	if not available(s): return _closed_reason(s)
	if not OFFERS.has(key) or bought.get(key,0)==s.day.day: return "今天这件卖完了，明天再来看看。"
	var row:Array=OFFERS[key]
	var price:int=row[1]
	if s.day.cash<price: return "还差 %d G"%(price-s.day.cash)
	var kind:String=row[0]
	var title:=offer_name(s,key)
	if kind in D.SLOTS:
		if box.size()>=BOX: return "零件盒已满"
		serial+=1
		var pid:="R%05d"%serial
		box[pid]=D.part(pid,kind,key,row[2],"")
		box[pid].cost=price
		kind=""
	elif kind in D.MODELS:
		if rack.size()>=RACK: return "工位满了，先收起一台装好的机器。"
		var id:String=s.inv.issue()
		rack[id]=D.make({"id":id,"kind":kind,"cost":price,"origin":"城南旧货行 · "+key,"q":80 if key=="radio" else 58},"",row[2])
	else:
		var ref:=""
		for loc in ["shelf","store","bag"]:
			ref=s.inv.add(kind,loc,52,"旧货行尾货")
			if ref!="": break
		if ref=="": return "陈列柜和背包都放不下，先腾个位置。"
		s.inv.items[ref].cost=price
		received.append(ref)
	s.day.post(-price,"采购",title,kind,1)
	bought[key]=s.day.day
	return ""

func bid(p:Dictionary) -> int:
	if p.broken: return 0
	if p.variant=="standard": return 1
	match p.slot:
		"tone": return 40
		"swing": return 3
		"board": return 6 if p.variant=="quiet" else 2
		"speaker": return 2
	return 0

func part_deal(s,pid:String,buyback:bool) -> String:
	if not available(s): return _closed_reason(s)
	if buyback:
		if not sold.has(pid): return "对方手里没这件了。"
		if box.size()>=BOX: return "零件盒满了，先腾个位置。"
		var deal:Dictionary=sold[pid]
		if not s.day.post(-int(deal.price)-7,"采购",deal.buyer+" · "+D.label(deal.part.model,deal.part.slot)): return "买回来还差 %d G。"%(int(deal.price)+7-s.day.cash)
		box[pid]=deal.part
		sold.erase(pid)
		_note(s,"从"+deal.buyer+"购回"+D.label(deal.part.model,deal.part.slot))
	else:
		if not box.has(pid) or bid(box[pid])<=0: return "这件暂时没人要"
		var p:Dictionary=box[pid]
		var price:=bid(p)
		var who:="旧港乐队" if p.slot=="tone" else "城南回收行"
		sold[pid]={"part":p,"buyer":who,"price":price}
		box.erase(pid)
		s.day.post(price,"零售",who+" · "+D.label(p.model,p.slot))
		s.market.day_sales+=1
		_note(s,D.label(p.model,p.slot)+"交给"+who)
	return ""

func recycle(s,id:String) -> String:
	if not available(s): return _closed_reason(s)
	if not box.has(id): return "零件盒里没这件了。"
	if box[id].owner!="": return "这是客人寄放的零件，得留着。"
	if bid(box[id])!=0: return "这件还能卖 %d G，别当废件扔了。"%bid(box[id])
	var label:=D.label(box[id].model,box[id].slot)
	box.erase(id)
	_note(s,"废件回收 · "+label)
	return ""

func salvage_list(d:Dictionary) -> Array:
	var result:=[]
	for key in ["board","speaker"]:
		if D.good(d,key): result.append("coil" if key=="board" else "wire")
	if D.good(d,"screw"): result.append("screw")
	return result

func strip_block(s,id:String) -> String:
	if id==s.neighbours.theatre.uid: return "戏院只留下这一台。可以拆修，或交给下一位主人。"
	if not available(s): return _closed_reason(s)
	if not rack.has(id): return "工位上已经没这台了。"
	if rack[id].owner!="": return "客人的机器得原样奉还，不能拆料。"
	var d:Dictionary=rack[id]
	if not d.tray.is_empty(): return "托盘上还有散件，装回机器或收进零件盒。"
	for p in d.parts.values():
		if p.owner!="": return "先拆下客人寄放的"+D.label(p.model,p.slot)+"。"
	return ""

func strip(s,id:String,received:Array=[]) -> String:
	var reason:=strip_block(s,id)
	if reason!="": return reason
	var d:Dictionary=rack[id]
	var before:Dictionary=s.inv.dump()
	var recovered:=[]
	for kind in salvage_list(d):
		var ref:=""
		for dest in ["shelf","bag","store","kitchen"]:
			ref=s.inv.add(kind,dest,maxi(1,int(d.q)-8),"拆料 · "+s.inv.info(d.kind).name)
			if ref!="": break
		if ref=="":
			s.inv.restore(before)
			return "收不下拆出的"+s.inv.info(kind).name+"，机器还没拆。"
		recovered.append(ref)
	var err:=_work(s,d)
	if err!="":
		s.inv.restore(before)
		return err
	rack.erase(id)
	received.append_array(recovered)
	_note(s,s.inv.info(d.kind).name+"已拆成散料")
	return ""

func request(day:int) -> Dictionary:
	var key:String=["bar","keeper","engineer"][(day-1)%3]
	var prompt:String={"bar":"酒吧里等着用，帮我把灰清了。那张旧港纪念片我还留着，里头的原件也别换。",
		"keeper":"前台天天放《白帆》。擦干净就好。","engineer":"擦擦铭牌。里面是我的题字，交还时得开盖看看。"}[key]
	return {"client":key,"type":"clean","fee":12,"terms":prompt,"due":day+2}

func pending(s) -> bool:
	var client:String=request(s.day.day).client
	if trust.get(client,0)<0 or last_intake==s.day.day: return false
	for other in jobs.values():
		if other.client==client and other.status!="settled": return false
	return true

func visiting(s) -> bool:
	var g:Dictionary=s.trade.current()
	return s.trade.serving and not g.get("story",true) and g.id==request(s.day.day).client and pending(s)

func accept(s,at_till:=false) -> String:
	if at_till and not visiting(s) or not at_till and not available(s): return "打烊后再收客人的机器。"
	if last_intake==s.day.day: return "今天的寄件已签收"
	if rack.size()>=RACK: return "工位已满"
	var j:=request(s.day.day)
	if trust.get(j.client,0)<0: return "对方还没同意再寄件"
	for other in jobs.values():
		if other.client==j.client and other.status!="settled": return "上次的委托还没结清"
	var id:String=s.inv.issue()
	var variant:="standard" if j.client=="keeper" and s.day.day%2==0 else "original"
	var d:=D.make({"id":id,"kind":"turntable","q":78,"origin":CLIENTS[j.client]},j.client,variant)
	rack[id]=d
	j.merge({"status":"open","check":0,"seen":{},"required":d.original.tone if j.client!="keeper" else ""})
	jobs[id]=j
	last_intake=s.day.day
	if j.client=="bar": announce(s)
	_note(s,CLIENTS[j.client]+" · 寄存海燕唱片机")
	return ""

func _claim_reason(j:Dictionary,d:Dictionary) -> String:
	var f:=D.state(d)
	match j.type:
		"clean":
			if not f.runs: return "唱针落下去，没声。"
			if j.client=="bar" and not f.voice: return "轮到那段合唱，台下的人都站起来了。唱机却没出声。"
			if j.client=="engineer" and d.parts.get("tone",{}).get("id","")!=j.required: return "我当年签名的那块板呢？"
		"sample":
			if j.seen.id!=d.id: return "我试过的那台，底座上的磨痕可不在这儿。"
			if j.seen.quiet and not f.quiet or j.seen.swing and not f.swing: return "这台开起来和我试过的不一样。"
		"spec":
			if not f.quiet or not f.swing: return "住客说高档太响，或是风吹不到靠窗的床。"
	return ""

func deliver(s,id:String) -> String:
	if not available(s): return _closed_reason(s)
	if not rack.has(id) or not jobs.has(id): return "寄修簿上没这台机器。"
	var d:Dictionary=rack[id]
	var j:Dictionary=jobs[id]
	if not D.saleable(d): return D.closure_hint(d)
	var f:=D.state(d)
	if j.type=="clean" and not f.clean: return "铭牌上还有灰"
	if not f.runs: return "当面一试，机器没动静。"
	var again:bool=j.status=="rework"
	if again or j.client=="engineer":
		var reason:=_claim_reason(j,d)
		if reason!="": return reason
	_credit(s,d)
	if not again:
		var price:int=j.fee if s.day.day<=j.due else int(j.fee)/2
		s.day.post(price,"工钱",CLIENTS[j.client]+" · "+s.inv.info(d.kind).name)
		s.market.day_sales+=1
		j.paid=price
		j.seen={"id":id,"mode":0,"runs":true,"day":s.day.day,"checked":j.client=="engineer"}
	j.status="away"
	j.check=s.day.day+(1 if j.client!="bar" else 1+posmod(4-s.day.day,7))
	if again:
		j.status="settled"
		trust[j.client]=maxi(0,int(trust.get(j.client,0)))
	outside[id]=d
	rack.erase(id)
	_note(s, "交还"+s.inv.info(d.kind).name+" · "+CLIENTS[j.client])
	return ""

func display(s,id:String) -> String:
	if not available(s): return _closed_reason(s)
	if not rack.has(id) or rack[id].owner!="": return "挑一台自家的机器摆上柜台。"
	var d:Dictionary=rack[id]
	if not D.saleable(d): return D.closure_hint(d)
	if not D.state(d).runs: return "机器没动静，拿测试笔查一查。"
	match d.model:
		"fan":
			if not d.tests.has("1"): return "先试一下高档"
			var f:=D.state(d)
			sample={"id":id,"quiet":f.quiet,"swing":f.swing,"when":s.day.day}
			_note(s,"旅店掌柜试了台扇的高档")
		"radio":
			if not D.tuned(d): return "先调到港务台"
			playing="" if playing==id else id
			_credit(s,d)
			if playing!="": announce(s)
			_note(s,"柜台停播" if playing=="" else "柜台广播 · 港务台")
		_: return "没有空展位"
	return ""

func fan_order(day:int) -> Dictionary:
	var style:String=["sample","spec","bulk"][(day-1)%3]
	var term:String={"sample":"要白天试过的那台","spec":"高档要安静，还能摆头","bulk":"给仓库送风，能转就行"}[style]
	return {"type":style,"terms":term,"client":"porter" if style=="bulk" else "keeper",
		"fee":{"sample":39,"spec":52,"bulk":18}[style],"check":day+1,"status":"away","due":day,
		"seen":sample.duplicate(),"required":""}

func quote(s,d:Dictionary) -> int:
	if not D.saleable(d) or d.owner!="": return 0
	var f:=D.state(d)
	if not f.runs: return 6
	match d.model:
		"fan":
			var j:=fan_order(s.day.day)
			if last_fan==s.day.day or j.type=="sample" and sample.is_empty(): return 0
			if trust.get(j.client,0)<0 and j.type!="bulk": return 0
			return j.fee
		"radio": return 64 if d.q>=80 and f.clean and D.tuned(d) else 38
		"record": return 76 if f.voice and d.tests.has("1") else 26
		"box": return 70 if f.voice and d.tests.has("1") else 13
	return 0

func sell(s,id:String) -> String:
	if not available(s) or not rack.has(id): return "货物已移走"
	var d:Dictionary=rack[id]
	var price:=quote(s,d)
	if price<=0: return "还没谈妥"
	var who:="城南旧货行"
	if D.state(d).runs:
		who="退休工程师" if d.model=="radio" else "旧港乐队"
		if d.model=="fan":
			var j:=fan_order(s.day.day)
			who=CLIENTS[j.client]
			last_fan=s.day.day
			jobs[id]=j
			j.paid=price
			d.owner=j.client
			sample.clear()
	_credit(s,d)
	if id==s.neighbours.theatre.uid:
		s.neighbours.theatre.buyer=who
		s.neighbours.theatre.background=false
	d.holder=who
	outside[id]=d
	rack.erase(id)
	if playing==id: playing=""
	s.day.post(price,"零售",who+" · "+s.inv.info(D.actual_kind(d)).name,D.actual_kind(d),1,D.basis(d),price)
	s.market.day_sales+=1
	if who=="退休工程师": s.market.introduce(s,"engineer","收音机")
	_note(s,s.inv.info(D.actual_kind(d)).name+"交给"+who)
	return ""

func resolve(s,id:String,how:String) -> String:
	if not available(s): return _closed_reason(s)
	if not jobs.has(id) or jobs[id].status!="claim": return "客人没把这台送回来。"
	var j:Dictionary=jobs[id]
	var title:String=s.inv.info(outside[id].kind).name
	if how=="rework":
		if rack.size()>=RACK: return "工位已满"
		if j.type=="sample" and j.seen.id!=id: return "客人试的是另一台，得按约赔付 50 G。"
		rack[id]=outside[id]
		rack[id].work=false
		outside.erase(id)
		j.status="rework"
	elif how=="pay":
		if not s.day.post(-50,"赔付",CLIENTS[j.client]+" · "+title): return "还差 %d G"%(50-s.day.cash)
		j.status="settled"
		trust[j.client]=maxi(0,int(trust.get(j.client,0)))
	else: return "这台要接回来修，还是赔给客人？"
	_note(s,("赔付 " if how=="pay" else "返工 ")+title)
	return ""

# 当日换班前先充一格，续做与冷藏才能使用当夜的电。重进页面和读档都不触发。
func charge(s) -> void:
	if not generator or generator.last>=s.day.day: return
	generator.last=s.day.day
	s.power.energy+=1

func morning(s) -> void:
	for id in jobs:
		var j:Dictionary=jobs[id]
		if j.status!="away" or j.check>s.day.day: continue
		var why:=_claim_reason(j,outside[id])
		j.status="claim" if why!="" else "settled"
		trust[j.client]=-1 if why!="" else int(trust.get(j.client,0))+1
		j.reason=why
		if why=="": s.market.introduce(s,j.client,"海燕唱片机" if j.type=="clean" else "南风台扇")
		var title:String=s.inv.info(outside[id].kind).name
		_note(s,CLIENTS[j.client]+" · "+title+(" 留话了" if why!="" else " 用得顺手"))
		# If the same customer already has a reason to come by, tell both stories.
		var found:=false
		for g in s.trade.queue:
			if g.id!=j.client or g.story: continue
			g.line=(why if why!="" else "上次的"+title+"，用着挺好。")+"\n"+g.line
			found=true
			break
		if found: continue
		var i:=_visit_slot(s,j.client)
		if i>=0:
			s.trade.queue[i]={"id":j.client,"name":CLIENTS[j.client],"line":why if why!="" else "上回那台"+title+"，用着挺好。",
				"more":"%s交的那台%s。单子在柜台，打烊后再细说。"%[Relative.when(int(j.seen.get("day",j.due)),s.day.day),title],
				"story":true,"priority":3,"seller":false,"offers":[],"budget":0,"kind":outside[id].kind,"bench_return":id}
	_program(s)

func announce(s) -> void:
	if not festival.is_empty() and festival.day>=s.day.day: return
	var day:int=s.day.day+1+posmod(4-s.day.day,7)
	festival={"day":day,"drinks":"","coat":"","track":""}
	_note(s,"旧港最后一场广播定在%s。"%Relative.when(day,s.day.day))

func radio_line(s) -> String:
	if not festival.is_empty() and festival.day>=s.day.day:
		return "%s　旧港最后一场广播"%Relative.when(festival.day,s.day.day)
	return s.harbor.shipping_text(s.day.day+1,s).get_slice("\n",0)

# Return visits and advance purchases use a real place in today's queue.
# Leave story, pickup, peddler and promised visits intact.
func _visit_slot(s,who:String) -> int:
	var ordinary:=-1
	var regular:=-1
	for i in range(s.trade.queue.size()-1,-1,-1):
		var g:Dictionary=s.trade.queue[i]
		if g.story or g.seller or g.get("concert",false): continue
		if g.get("priority",0)==6:
			if g.id==who: return i
			if ordinary<0: ordinary=i
		elif g.get("regular",false) and g.get("qty",1)==1 and g.id not in s.trade._holds.values():
			if g.id==who: return i
			if regular<0: regular=i
	return ordinary if ordinary>=0 else regular

func _program(s) -> void:
	if festival.is_empty(): return
	var left:int=int(festival.day)-s.day.day
	if left==0:
		festival.track="waltz"
		for id in jobs:
			var j:Dictionary=jobs[id]
			if j.client!="bar" or j.check!=s.day.day or not outside.has(id): continue
			festival.track="choir" if D.state(outside[id]).voice else "solo"
		_note(s,"酒吧重放了旧港的合唱。有人认出了失联的鼓手。" if festival.track=="choir" else "酒吧开了灯。广播里只剩器乐。")
		if festival.coat!="": s.market.introduce(s,"tailor","乐队旧绣样")
		if festival.drinks!="": s.market.introduce(s,"bar","旧港演出")
		if festival.track=="choir": s.market.introduce(s,"engineer","旧港合唱")
		return
	if left not in [1,2]: return
	var who:="bar" if left==1 else "tailor"
	var i:=_visit_slot(s,who)
	if i>=0:
		var invite:={"id":who,"name":"酒吧老板" if left==1 else "裁缝","priority":5,"story":false,
			"line":"明晚重播，吧台缺两瓶啤酒。别的酒我也看看。" if left==1 else "旧港乐队要上台了。他们还想穿当年绣着海鸟的雨衣。",
			"more":"唱片是找到了。只怕那台海燕扛不住。" if left==1 else "老伞上还能找到那一角。有人把它缝在胸前。",
			"kind":"beer" if left==1 else "raincoat","qty":2 if left==1 else 1,"min_q":1,"budget":130,
			"seller":false,"offers":[],"concert":true}
		if left==2: invite.purpose="旧绣样"
		s.trade.queue[i]=invite

func concert_sale(s,g:Dictionary,items:Array) -> void:
	if festival.is_empty() or festival.day<=s.day.day or not g.get("concert",false): return
	if g.id=="tailor": festival.coat=items[0].id
	if g.id=="bar": festival.drinks=items[0].id
	_note(s,"旧港演出 · "+s.inv.info(items[0].kind).name+" × %d"%items.size())
