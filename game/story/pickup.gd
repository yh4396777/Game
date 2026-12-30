extends RefCounted
## 剧本《等我来取》。一次来访只占柜台一位。过夜、回访和收款分别记。
const REEL_PRICE:=4800
const NUMBER:="3166042"
const NUMBER_PRINT:="316-6042"
const FOUND:="素秋 · 渡口寄存"
const VISITS:={
	"raincoat":["milo","船工","coffee","老丁说等车的檐下开了家铺子。老板，卖咖啡吗？"],
	"shipmates":["milo","米洛","coffee","过磅单带来了。"],
	"peaches":["suqiu","女船工","peach","老板，有水果罐头吗？"],
	"custody":["suqiu","素秋","lullaby","雷老板，能替我收件东西吗？"],
	"permit":["tape_dealer","旧货商","lullaby","收旧录音。有人往你这儿存过吗？"],
	"mother":["suqiu","素秋","peach","我把闺女带来了。"],
	"daughter":["daughter","年轻姑娘","lullaby","我来拿外婆那盘带子。"],
	"offer":["andre","采购员","archive_reel","老板，收一卷东西。"],
	"recovery":["patient","出院的年轻人","meal","总算能睡个整觉了。"],
	"ward":["andre","安德烈","cloth","想给病房里带点东西。"],
	"again":["andre","安德烈","cup","我来认认人。"],
	"photo":["milo","米洛","card","今天船上捎了封信。"],
	"return":["aunt_lan","老太太","meal","老板，打听个人。"],
	"meal":["aunt_lan","岚","meal","老板，有吃的吗？"]
}
const SALES:={
	"peaches":["suqiu","素秋","peach",95,"有拉环的黄桃吗？"],
	"ward":["andre","安德烈","cloth",120,"有软和的布吗？我想给病房缝几副耳罩。"],
	"meal":["aunt_lan","岚","meal",145,"老板，有吃的吗？"]
}
var news_on:=0
var broker_on:=0
var mother_on:=0
var milo_on:=0
var coffee:=""
var returned_on:=0
var sailor_on:=0
var trust_on:=0
var tape:=""
var tape_id:=""
var broker:=""
var daughter_on:=0
var call_on:=0
var learned:=false
var offer:=""
var offer_on:=0
var follow_on:=0
var photo_on:=0
var hello:=""
var arrived_on:=0
var fed:=false

func met_milo()->bool:
	return milo_on>0

func dump()->Dictionary:
	return {"news_on":news_on,"broker_on":broker_on,"mother_on":mother_on,"milo_on":milo_on,"coffee":coffee,"returned_on":returned_on,"sailor_on":sailor_on,
		"trust_on":trust_on,"tape":tape,"tape_id":tape_id,"broker":broker,"daughter_on":daughter_on,
		"call_on":call_on,"learned":learned,"offer":offer,"offer_on":offer_on,"follow_on":follow_on,
		"photo_on":photo_on,"hello":hello,"arrived_on":arrived_on,"fed":fed}

func restore(data:Dictionary,s)->bool:
	var keys:=dump()
	if data.size()!=keys.size() or not data.has_all(keys.keys()): return false
	for key in keys:
		var v=data[key]
		if keys[key] is int:
			if not s.flow.whole(v) or v<0 or v==1 or v>s.day.day: return false
			set(key,int(v))
		elif typeof(v)==typeof(keys[key]): set(key,v)
		else: return false
	if coffee not in ["","declined","ordered","kept","broken"] or met_milo()!=(coffee!=""): return false
	if not met_milo() and dump().values().any(func(entry):return entry not in [0,false,""]): return false
	if (coffee in ["ordered","kept","broken"])!=s.market.flags.get("signed:milo",false): return false
	if s.market.flags.get("result:milo","")!=(coffee if coffee in ["kept","broken"] else ""): return false
	if coffee=="ordered":
		var o:Dictionary=s.market.orders.get("milo",{})
		if o.is_empty() or o.get("name")!="米洛" or o.get("min_q")!=1 or o.get("kind")!="coffee" or o.get("qty")!=3 or o.get("deposit")!=100 or o.get("total")!=360 or o.get("due")!=milo_on+1 or not s.market.flags.get("signed:milo",false): return false
	elif s.market.orders.has("milo"): return false
	if returned_on and (returned_on<=milo_on or coffee=="ordered"): return false
	if sailor_on and sailor_on<=milo_on: return false
	if trust_on and (not sailor_on or trust_on<=sailor_on): return false
	if tape not in ["","refused","stored","lost","returned"] or (trust_on>0)!=(tape!=""): return false
	if (tape in ["stored","returned","lost"])!=(tape_id!=""): return false
	if tape_id!="" and not s.inv.issued(tape_id): return false
	if tape_id!="" and s.inv.items.has(tape_id) and (tape!="stored" or s.inv.items[tape_id].kind!="lullaby"): return false
	if broker not in ["","told","refused"] or (broker!="" and tape_id==""): return false
	if (broker!="")!=(broker_on>0) or (broker_on and broker_on<=trust_on): return false
	if mother_on and (broker!="refused" or mother_on<=broker_on): return false
	if daughter_on and (broker=="" or daughter_on<=broker_on or (broker=="refused" and not mother_on) or tape not in ["lost","returned"]): return false
	if (tape in ["lost","returned"])!=(daughter_on>0): return false
	if news_on and news_on<milo_on: return false
	if trust_on and (not news_on or news_on>trust_on): return false
	if call_on and (not returned_on or call_on<returned_on or not news_on or call_on<news_on): return false
	if call_on and call_on<news_on+3 and (broker!="told" or broker_on>call_on): return false
	if learned and not call_on: return false
	if offer not in ["","sold","kept","absent"] or (offer!="")!=(offer_on>0): return false
	if offer_on and (not learned or offer_on<=call_on): return false
	if follow_on and (not offer_on or follow_on<=offer_on): return false
	if photo_on and (not follow_on or photo_on<=follow_on): return false
	if hello not in ["","mom","aunt","shop"] or (hello!="")!=(arrived_on>0): return false
	if arrived_on and (not photo_on or arrived_on<photo_on+2): return false
	return not fed or arrived_on>0

func learn_address(s)->void:
	if not news_on: news_on=s.day.day

func can_call(s)->bool:
	return news_on>0 and returned_on>0 and (broker=="told" or s.day.day>=news_on+3) and not s.away() and s.day.shop!="open" and not s.flow.report and not s.ending

func connected(s,translated:bool)->bool:
	if not can_call(s) or (translated and not s.water_book.complete(s)): return false
	if not call_on: call_on=s.day.day
	learned=learned or translated
	return true

func _eligible(s,scene:String)->bool:
	var today:int=s.day.day
	match scene:
		"raincoat": return not met_milo() and s.flow.acknowledged>=2 and s.trade.memories.has("first")
		"shipmates": return milo_on>0 and today>milo_on and not returned_on and coffee!="ordered"
		"peaches": return milo_on>0 and today>milo_on and not sailor_on
		"custody": return sailor_on>0 and today>sailor_on and not trust_on
		"permit": return tape=="stored" and today>trust_on and broker==""
		"mother": return broker=="refused" and not mother_on and today>broker_on
		"daughter": return broker!="" and not daughter_on and today>broker_on and tape=="stored"
		"offer": return learned and s.flow.rank>=7 and today>call_on and (offer=="" or (offer=="absent" and not follow_on and s.water_book.has_reel(s)))
		"recovery": return offer=="sold" and not follow_on and today>offer_on
		"ward": return offer=="kept" and not follow_on and today>offer_on
		"again": return offer=="absent" and not follow_on and today>offer_on and s.water_book.filing=="cover"
		"photo": return follow_on>0 and not photo_on and today>follow_on and s.weather_name()=="晴天"
		"return": return photo_on>0 and not arrived_on and today>=photo_on+2
		"meal": return arrived_on>0 and not fed and today>arrived_on
	return false

func _guest(scene:String)->Dictionary:
	var row:Array=VISITS[scene]
	return {"id":row[0],"name":row[1],"kind":row[2],"line":row[3],"more":row[3],"scene_id":scene,"path":[],
		"important":true,"priority":1,"story":true,"seller":false,"offers":[],"budget":0}

# 只在新营业日排一次。先留全已答应的预约，若当天满员就只替换无约散客。
func schedule(s)->void:
	var t=s.trade
	if not s.flow.modern or s.flow.stage!="trading" or not s.flow.flags.has("sign") or s.day.shop!="fresh": return
	if t.queue.any(func(g):return g.has("scene_id")): return
	var next:=""
	for key in VISITS:
		if _eligible(s,key):
			next=key
			break
	if next=="": return
	var visits:=[_guest(next)]
	if next=="mother": visits.append(_guest("daughter"))
	var free:=[]
	for i in range(t.queue.size()-1,-1,-1):
		var guest:Dictionary=t.queue[i]
		if guest.story or guest.seller or guest.get("regular",false) or guest.has("bench_return") or guest.has("concert") or guest.has("pickup") or guest.has("followup"): continue
		free.append(i)
	var needed:=maxi(0,t.queue.size()+visits.size()-10)
	if free.size()<needed: return
	for i in needed: t.queue.remove_at(free[i])
	var slot:=mini(1,t.queue.size())
	for guest in visits:
		t.queue.insert(slot,guest)
		slot+=1
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

func _retail(s,scene:String)->void:
	var row:Array=SALES[scene]
	# 托事和买货是同一位来客。保留柜台位置和已接待数，余款交给真实售货栏。
	var g:Dictionary={"id":row[0],"name":row[1],"kind":row[2],"budget":row[3],"line":row[4],"more":row[4],
		"story":true,"seller":false,"offers":[],"priority":1,"sale_visit":scene,"qty":1,"min_q":1,"greeted":true,"no_booking":true}
	if scene=="meal": g.food=true
	s.trade.queue[0]=g

func tape_present(s)->bool:
	var item:Dictionary=s.inv.items.get(tape_id,{})
	return tape_id!="" and item.get("kind")=="lullaby" and item.origin==FOUND and s.inv.is_owned_location(item.loc) and item.home==""

func ready(s,scene:String)->bool:
	if s.away() or not s.flow.modern or s.flow.stage!="trading" or s.ending or s.flow.report: return false
	var guest:Dictionary=s.trade.current()
	return s.day.shop=="open" and s.trade.serving and guest.get("scene_id")==scene and guest.get("important",false) and _eligible(s,scene)

# 画只留在手机上，住院单不离开床头。走到楼上以后才允许给这一趟会面补一张照片。
func at_counter(s)->Dictionary:
	if s.day.shop!="open" or s.trade.queue.is_empty() or not _eligible(s,"raincoat"): return {}
	var visitor:Dictionary=s.trade.queue.front()
	if visitor.get("scene_id")!="raincoat" or visitor.get("id")!="milo": return {}
	const Lines=preload("res://story/pickup_lines.gd")
	return Lines.locate(Lines.scene(s,"raincoat"),visitor.path)

func picture_waiting(s)->bool:
	return not s.away() and s.level==2 and not s.trade.serving and s.flow.flags.has("mobile") and at_counter(s).get("stage")=="fetch"

func photograph(s)->bool:
	if not picture_waiting(s): return false
	s.trade.queue.front().path.append(0)
	return true

func resolve(s,scene:String,answer:String)->String:
	if not ready(s,scene): return "门前已经换了人。"
	var t=s.trade
	var d=s.day
	var sell:=""
	var wrong:="这话得当面说。"
	match scene:
		"raincoat":
			if answer not in ["ordered","declined"]: return wrong
			var current:Dictionary=at_counter(s)
			if current.get("stage")!=("deposit" if answer=="ordered" else "pass"): return wrong
			if answer=="ordered":
				if s.market.orders.has("milo") or s.market.flags.has("signed:milo"): return "这单已经记过了。"
				var order:={"id":"milo","name":"米洛","kind":"coffee","qty":3,"min_q":1,"deposit":100,"total":360,"due":d.day+1}
				s.market.orders.milo=order
				s.market.flags["signed:milo"]=true
				d.post(100,"定金","米洛","coffee")
				d.record("米洛订了三袋烘焙咖啡。明天来，收了 100 G 定金。")
			milo_on=d.day
			coffee=answer
		"shipmates":
			if answer!="farewell": return wrong
			returned_on=d.day
		"peaches":
			if answer!="shop": return wrong
			sailor_on=d.day
			sell="peaches"
		"custody":
			if answer not in ["stored","refused"]: return wrong
			if answer=="stored":
				tape_id=s.inv.add("lullaby","bag",71,FOUND)
				if tape_id=="": return "包里没腾出一格。这卷带子还在素秋手里。"
				s.changed()
			tape=answer
			trust_on=d.day
			learn_address(s)
		"permit":
			if answer not in ["told","refused"]: return wrong
			broker=answer
			broker_on=d.day
		"mother":
			if answer!="introduce": return wrong
			mother_on=d.day
		"daughter":
			if broker=="refused" and not mother_on: return wrong
			if tape_present(s):
				if answer!="returned": return wrong
				s.inv.remove(tape_id)
				s.changed()
			elif answer!="lost": return wrong
			daughter_on=d.day
			tape=answer
		"offer":
			if answer=="later": return t.conclude(d)
			if answer=="sold":
				if not s.water_book.sell_reel(s): return "原带没在铺里，不能收这笔钱。"
				d.post(REEL_PRICE,"零售","安德烈","archive_reel",1,0,REEL_PRICE)
				t.received+=REEL_PRICE
			elif answer=="absent":
				if s.water_book.has_reel(s): return wrong
			elif answer!="kept": return wrong
			offer_on=d.day
			offer=answer
		"recovery","again","ward":
			if answer!="reply": return wrong
			follow_on=d.day
			if scene=="ward": sell=scene
		"photo":
			if answer!="print": return wrong
			photo_on=d.day
		"return":
			if answer not in ["mom","aunt","shop"]: return wrong
			hello=answer
			arrived_on=d.day
			sell="meal"
		"meal":
			if answer!="shop": return wrong
			sell="meal"
		_: return wrong
	if sell!="":
		_retail(s,sell)
		return ""
	return t.conclude(d)

func consistent(s,used:Dictionary)->bool:
	if s.water_book.sold!=(offer=="sold"): return false
	if (news_on>0)!=(trust_on>0 or s.water_book.asked): return false
	if learned and not s.water_book.complete(s): return false
	if offer_on and s.flow.rank<7: return false
	if photo_on and preload("res://world/climate.gd").forecast(photo_on,posmod(s.draw_seed,65521))!="晴天": return false
	if tape_id!="" and (used.has(tape_id) or tape_id==s.water_book.reel or tape_id==s.water_book.bottle): return false
	for item in s.inv.items.values():
		if item.kind=="lullaby" and (tape!="stored" or item.id!=tape_id or item.q!=71 or item.origin!=FOUND or item.get("order","")!=""): return false
	if tape=="stored" and s.inv.items.has(tape_id) and not tape_present(s): return false
	var seen:=[]
	for i in s.trade.queue.size():
		var g:Dictionary=s.trade.queue[i]
		if g.has("scene_id"):
			var scene=g.scene_id
			if not scene is String or not VISITS.has(scene) or not _eligible(s,scene) or scene in seen: return false
			if scene=="daughter" and broker=="refused" and not mother_on and not seen.has("mother"): return false
			if seen and (seen!=["mother"] or scene!="daughter"): return false
			var expected:=_guest(scene)
			if not g.get("path") is Array: return false
			if not g.path.is_empty():
				if i!=0: return false
				const Lines=preload("res://story/pickup_lines.gd")
				if Lines.locate(Lines.scene(s,scene),g.path).is_empty(): return false
			expected.erase("path")
			for key in expected:
				if not g.has(key) or g[key]!=expected[key]: return false
			if g.has("pickup") or g.has("sale_visit"): return false
			seen.append(scene)
		elif g.has("sale_visit"):
			var key=g.sale_visit
			if not key is String or not SALES.has(key) or i!=0 or g.get("important",false) or g.seller or g.has("pickup"): return false
			var row:Array=SALES[key]
			if [g.id,g.name,g.kind,int(g.budget)]!=row.slice(0,4): return false
			if key=="meal" and (not arrived_on or fed or not g.get("food",false)): return false
			if key=="ward" and (offer!="kept" or follow_on!=s.day.day): return false
			if key=="peaches" and sailor_on!=s.day.day: return false
		elif g.get("id","") in ["milo","suqiu","daughter","tape_dealer","aunt_lan","andre","patient"]: return false
	return true
