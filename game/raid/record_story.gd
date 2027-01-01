extends RefCounted
## 盘号只指向库存中的实物。转交他人时，回条保管同一件物品直到取回。
const Beat=preload("res://raid/record_beats.gd")
const Relative=preload("res://core/relative_time.gd")
const Growth=preload("res://shop/growth.gd")
const PRICE=preload("res://raid/record_counter.gd").RECORD_PRICE
const CLAIM:={"receipt":"带红印的旧回条","witness":"小满的证言","contest":"双方签名的节目单","gift":"报幕人手书的证词","voices":"老梁的口供","invite":"三人的试听约定","seal":"封存授权书"}
const BROADCAST:=["receipt","contest"]
const FLAGS:=["date","seal","heard","stubs","lost","bar","license","rack","turned","replay","private","request","filled","asked","trim","challenged","hearing","invited","joined","bell","canteen_call","meal_terms"]
var counter=preload("res://raid/record_counter.gd").new()
var flags:={}
var trip:=0
var evidence_on:=-1
var settled_on:=-1
var booked:=-1
var hosted:=""
var route:=""
var custody:="desk"
var serial:=""
var deposit:={}
var found:={}
var heard:={}
var current:=[]
var presets:=[]
var contract:=-1
var selected:=""
var used:={}
var editor:=""
var collection:={}
var booked_for:=""

func dump() -> Dictionary:
	return {"counter":counter.dump(),"flags":flags,"trip":trip,"evidence_on":evidence_on,"settled_on":settled_on,"booked":booked,"hosted":hosted,
		"route":route,"custody":custody,"serial":serial,"deposit":deposit,"found":found,"heard":heard,
		"current":current,"presets":presets,"contract":contract,"selected":selected,"used":used,
		"editor":editor,"collection":collection,"booked_for":booked_for}.duplicate(true)

func restore(data:Dictionary,s=null) -> bool:
	var state:=dump()
	state.erase("counter")
	for key in state:
		var v=data.get(key)
		if state[key] is int:
			if not (v is int or v is float) or v< -1 or v>10000000 or v!=int(v): return false
			state[key]=int(v)
		elif typeof(v)!=typeof(state[key]): return false
		else: state[key]=v
	if state.trip<0 or state.custody not in ["desk","shop","bar","loan","announcer","lost"]: return false
	if (state.custody in ["bar","announcer"])!=not state.deposit.is_empty(): return false
	if not state.deposit.is_empty():
		var item:Dictionary=state.deposit
		if item.get("id")!=state.serial or item.get("kind")!="disc_seat" or item.get("home")!="": return false
		if state.custody=="bar":
			if item.get("loc")!="bag" or not state.flags.has("bar"): return false
			for tag in ["order","order_tags","marked","personal","lock"]:
				if item.has(tag): return false
		if not preload("res://pack/inventory.gd").owned_address(item.get("loc")) or not item.get("origin") is String: return false
		var rot=item.get("rot")
		if not (rot is float or rot is int) or rot!=int(rot) or int(rot) not in [0,1,2,3] or item.get("q")!=78: return false
	if state.route!="" and not CLAIM.has(state.route): return false
	if state.flags.has("heard")!=state.heard.has("seatB"): return false
	if state.flags.has("stubs") and (state.custody!="lost" or state.flags.has("heard")): return false
	var proof:bool=state.flags.has("heard") or state.flags.has("stubs")
	if proof!=(state.evidence_on>=0) or state.evidence_on>state.trip: return false
	if state.route!="" and not proof: return false
	if state.custody=="lost" and state.flags.has("invited") and not state.flags.has("joined"): return false
	# 唱片的所有权、作证和准播是三件事。只认签过的回条或节目单。
	if state.flags.has("license")!=(state.route in BROADCAST): return false
	if (state.booked_for=="bar" or state.flags.has("replay") or state.flags.has("asked")) and not state.flags.has("license"): return false
	if state.booked_for not in ["","bar","rack"] or state.hosted not in ["","bar","rack"]: return false
	if (state.booked==-1)!=(state.hosted=="") or state.booked>state.trip: return false
	if state.hosted!="" and (state.route=="" or state.settled_on<0 or state.booked<=state.settled_on): return false
	if state.hosted=="rack" and not state.flags.has("rack"): return false
	if state.hosted=="bar" and not (state.flags.has("replay") and state.flags.has("license")): return false
	if state.hosted=="" and (state.flags.has("rack") or state.flags.has("replay")): return false
	if not state.current.is_empty() and not Beat.valid(state.current): return false
	for p in state.presets:
		if not p is Array or not Beat.valid(p): return false
	for k in state.flags:
		if k not in FLAGS or state.flags[k]!=true: return false
	if state.flags.has("meal_terms") or state.flags.has("canteen_call"):
		if state.route=="" or state.trip<=state.settled_on or state.settled_on<0: return false
		if state.flags.has("meal_terms") and s and not s.market.flags.get("canteen",false): return false
	for k in state.found:
		if not Beat.TITLE.has(k) or not state.found[k] is String: return false
	if state.custody!="desk" and state.serial=="": return false
	if state.serial!="" and state.found.get("seat")!=state.serial: return false
	if state.flags.has("bell") and (state.serial=="" or not state.flags.has("seal") or state.custody=="desk"): return false
	if (state.custody in ["bar","loan"] or state.used.has("engineer") or state.flags.has("bar")) and not state.flags.has("bell"): return false
	if state.custody=="loan" and not state.flags.has("bar"): return false
	for person in state.used:
		var stamp=state.used[person]
		if person!="engineer" or not (stamp is int or stamp is float) or stamp!=int(stamp) or stamp<1 or (s and stamp>s.day.day): return false
	if s:
		if state.serial!="" and not s.inv.issued(state.serial): return false
		if state.serial!="" and (state.deposit.is_empty() and state.custody!="lost")!=s.inv.items.has(state.serial): return false
		if state.custody=="lost" and (s.inv.field.state("disc_seat")!="lost" or s.inv.field.originals.disc_seat.id!=state.serial): return false
		for unit in s.inv.items.values():
			if unit.kind=="disc_seat" and unit.id!=state.serial: return false
	if not data.get("counter") is Dictionary or not counter.restore(data.counter,s): return false
	for key in state: set(key,state[key])
	return true

func owns(s,key:String) -> bool:
	for it in s.inv.owned():
		if it.kind=="disc_"+key and it.home=="" and it.get("order","")=="":
			if key!="seat" or (it.id==serial and custody in ["shop","loan"]): return true
	return false

func at_desk(s)->bool:
	return not s.away() and s.day.shop!="open" and s.coast.landing=="" and s.harbor._close(s,820,2) and Growth.allows(s,"records")

func in_hand(s)->bool:
	return owns(s,"seat") and s.inv.items[serial].loc=="bag" and s.inv.held!=serial

func ring(s)->bool:
	if not at_desk(s) or not in_hand(s) or not flags.has("seal") or flags.has("bell"): return false
	flags.bell=true
	s.day.record("修理签上的七号铃通酒吧。修海燕的师傅也在那里接活。")
	return true

func machine(s) -> bool:
	for it in s.inv.owned():
		if it.kind=="turntable" and it.home=="" and it.get("order","")=="": return true
	for d in s.bench.rack.values():
		if d.model=="record" and d.owner=="" and s.bench.D.tuned(d): return true
	return false

func room(s) -> bool:
	return not s.inv.info("disc_seat").is_empty() and s.inv._find_slot("disc_seat","bag","",0).x>=0

func changed(s) -> void:
	if not current.is_empty() and (not owns(s,current[0]) or not owns(s,current[1])):
		current.clear()
		s.day.record("少了一张，海燕上配好的那一对拆开了。")
	for key:String in Beat.TITLE:
		if owns(s,key): collection[key]=true

func pair(s) -> Array:
	changed(s)
	return current.duplicate()

func confirm(s,candidate:Array,gear:String) -> String:
	if not at_desk(s) or not machine(s): return "请在店里的海燕上装片。"
	if not Beat.valid(candidate): return "一张唱片放不了两边。"
	if not owns(s,candidate[0]) or not owns(s,candidate[1]): return "两张片子没放齐。"
	var it:Dictionary=s.inv.items.get(gear,{})
	if it.get("kind","") not in ["flashlight","star_tide","star_legacy","star_night"] or not s.inv.is_owned_location(it.get("loc")) or it.get("order","")!="":
		return "手电或星辰饰物得是自己的，给人留的也不能用。"
	current=candidate.duplicate()
	if current not in presets: presets.append(current.duplicate())
	editor=gear
	return "已装好。海燕留在店里就行。"

func daily(s) -> void:
	counter.daily(s)
	changed(s)

func depart(s) -> void:
	trip+=1
	arrive(s)

func arrive(s) -> void:
	# 在旧容器及剧情物品布置完成后才加入一件旧藏。往返不刷新。
	if not s.away(): return
	var area:String=s.harbor.area
	if area not in ["apartment","ferry"]: return
	var key:="night" if area=="apartment" else "boat"
	if found.has(key): return
	var id:String=s.inv.add("disc_"+key,"closet" if area=="apartment" else "office",68,"衣袋里的旧片" if key=="night" else "轮渡旧节目")
	if id!="": found[key]=id

func finish(s,success:bool) -> void:
	if flags.has("challenged") and not flags.has("hearing"):
		if not success: flags.lost=true
		flags.erase("challenged")
	var seat:Dictionary=s.inv.items.get(serial,{})
	if success and custody=="desk" and seat.get("kind")=="disc_seat" and s.inv.is_owned_location(seat.loc) and seat.home=="":
		custody="shop"
		s.day.record("《空座》带回了店。片套背面还挂着张小签。")
	changed(s)

func near(s,area:String) -> bool:
	return area in ["depot","ferry"] and s.away() and s.harbor.area==area and s.level==2 and absf(s.feet.x-(662 if area=="ferry" else 562))<125

func has_evidence()->bool:
	return flags.has("heard") or flags.has("stubs")

func can_invite()->bool:
	return heard.has("seatB") and custody in ["shop","bar","loan"]

func lost_original(s)->void:
	custody="lost"
	changed(s)
	if flags.has("invited") and not flags.has("joined"):
		flags.erase("invited")
		# 已摆过的饭桌和之后约好的饭钱仍然有效。
		if booked<0:
			route=""
			settled_on=-1
			flags.erase("meal_terms")
			flags.erase("canteen_call")
		s.day.record("原片没了，约好一起听《空座》的事只好作罢。")
	s.day.record("《空座》原件被清走了。旧磅房那叠餐票还在。")

func table_name(s)->String:
	if s.harbor.area=="ferry": return "值班簿"
	if has_evidence() and trip>evidence_on:
		return "报幕人" if route=="" else "旧磅房"
	if custody=="desk" and serial!="" and s.inv.items.get(serial,{}).get("loc")=="manifest": return "《空座》"
	return "餐票"

func journal_place(s) -> String:
	if serial=="": return "depot" if flags.has("date") or flags.has("seal") else ""
	if custody=="desk": return "" if s.inv.items.get(serial,{}).get("loc")=="bag" else "depot"
	if flags.has("invited") and not flags.has("joined"): return ""
	if flags.has("request") and not flags.has("filled"): return ""
	return "depot" if custody=="lost" or flags.has("heard") else ""

func journal_note(s) -> String:
	var depot:="从粮仓外沿进南堤仓库，二楼是旧磅房。"
	if serial=="":
		if flags.has("date"): return "轮渡值班簿被人刮过。那晚有七个人。\n\n"+depot
		if flags.has("seal"): return "旧磅房的票下还压着东西。\n\n"+depot
		if not collection.is_empty(): return "店里二楼能放旧唱片。"+("废线夜市地下一层，旧货商收售唱机。" if counter.visited else "")
		return ""
	if custody=="desk":
		var it:Dictionary=s.inv.items.get(serial,{})
		if it.get("loc")=="bag": return "《空座》在背包里。得带回店才算拿到，撤回会退还原处。"
		return "还没带回《空座》。\n\n"+depot
	var note:String={
		"lost":"《空座》被清走了。旧磅房的餐票还在。",
		"shop":"《空座》由我保管。",
		"loan":"《空座》是从酒吧借回来的。归还时带到店里二楼，当面交给老板。",
		"bar":"《空座》在酒吧。到店里二楼的唱机工坊约试听、借回，或花 260 G 买回。",
		"announcer":"《空座》已经交给报幕人。"
	}[custody]
	if route!="":
		if route=="invite" and custody=="lost" and not flags.has("joined"): note+="\n\n原片没了，大伙儿约好试听的事只好作罢。"
		else: note+="\n\n收到"+CLAIM[route]+"。"
		if booked_for!="": note+="下次先把场地留给"+("食堂" if booked_for=="rack" else "酒吧")+"。"
	elif has_evidence(): note+="\n\n餐票上少了一个座号。再去旧磅房找报幕人。"
	elif custody in ["shop","loan"]:
		note+="\n\n带着原件上店里二楼，能请退休工程师听听背面。" if flags.has("bell") else "\n\n把《空座》带到店里二楼，看看片套背面的修理签。"
	if flags.has("invited") and not flags.has("joined"):
		note+="\n\n店里二楼的唱机工坊，约好一起听完背面。"
	if flags.has("request") and not flags.has("filled"):
		note+="\n\n食堂还想要两份品质至少 60 的餐食，共 110 G。"
		if contract<0: note+="可以回店上二楼商量。"
		elif contract>s.day.day: note+=Relative.when(contract,s.day.day)+"起，在店里二楼交货。"
		else: note+="把两份装进背包，去店里二楼交给小满。"
	if journal_place(s)=="depot": note+="\n\n"+depot
	return note

func wipe(s) -> String:
	if near(s,"ferry"):
		flags.date=true
		return "背面留了七个名字。簿角盖着南堤仓库旧磅房的章。"
	if not near(s,"depot"): return "要靠近旧磅房里的餐票。"
	flags.seal=true
	if custody=="lost":
		if not has_evidence():
			evidence_on=trip
			flags.stubs=true
			s.day.record("七张票，六个座号。老梁在背面写着，司机也留一份。")
		return "七张票，六个座号。背面是老梁的字。"
	if serial=="":
		serial=s.inv.add("disc_seat","manifest",78,"空餐票下的酒吧首版")
		if serial=="": return "掌柜的印章。先带走桌上的旧物，腾个位子取盘。"
		found.seat=serial
	return "一摞空票，底下压着《空座》。盐灰下露出酒吧的旧印章。"

func take(s,id:String) -> String:
	if not near(s,"depot") or s.inv.items.get(id,{}).get("loc")!="manifest": return "东西没在桌上。"
	var error:String=s.inv.move(id,"bag")
	if error!="": return error
	s.changed()
	return "%s已放进背包。带回店才能留下，撤回会退回原处。"%s.inv.info(s.inv.items[id].kind).name

func transfer(s,action:String) -> String:
	if not at_desk(s) or not flags.has("bell"): return "等在唱机旁见到老板再说。"
	if action in ["sell","return"]:
		if not in_hand(s) or custody!=("shop" if action=="sell" else "loan"): return "原件没带来。"
		deposit=s.inv.items[serial].duplicate(true)
		for tag in ["order","order_tags","marked","personal","lock"]: deposit.erase(tag)
		s.inv.remove(serial)
		custody="bar"
		flags.bar=true
		if action=="sell":
			s.day.post(240,"零售","酒吧收购《空座》","disc_seat",1,0,240)
		s.changed()
		changed(s)
		var result:="卖出《空座》　+240 G。原件由酒吧保管，可借回或花 260 G 回购。" if action=="sell" else "《空座》已还给酒吧。想听背面，还能再约。"
		s.day.record(result)
		return result
	if action not in ["borrow","redeem"] or custody!="bar" or deposit.is_empty(): return "酒吧没有可取的原件。"
	if action=="redeem" and s.day.cash<260: return "还差 %d G。想听可以先借。"%(260-s.day.cash)
	if s.inv.room_for("disc_seat","bag")!="": return "包里先给唱片腾个位置。"
	if not s.inv.reclaim(deposit): return "先腾出一张唱片的位置。"
	deposit.clear()
	custody="loan" if action=="borrow" else "shop"
	if action=="redeem": s.day.post(-260,"采购","回购《空座》","disc_seat",1)
	s.changed()
	changed(s)
	var result:="原版《空座》已买回　−260 G。" if action=="redeem" else "原版《空座》已借回，所有权仍归酒吧。"
	s.day.record(result)
	return result

func listening_problem(s,key:String,side:String,via:="deck") -> String:
	if not at_desk(s) or not Beat.TITLE.has(key) or side not in ["A","B"]: return "得回唱机旁听。"
	if via=="deck":
		if not machine(s) or not owns(s,key): return "唱片或海燕已不在这里。"
	elif via=="bar":
		if not flags.has("bell") or key!="seat" or custody!="bar" or deposit.get("id","")!=serial or serial=="": return "酒吧没留这张片。"
	elif via=="engineer":
		if not flags.has("bell") or key!="seat" or not in_hand(s): return "工程师得拿到原件。"
		if int(used.get("engineer",-1))==s.day.day: return "今天已经请他听过了。"
	else: return "没人接听。"
	return ""

# 只在唱针真正走完、同一张片还在手上时记下声音。落针、打断和换片都不占用来客的机会。
func listen(s,key:String,side:String,via:="deck") -> String:
	var reason:=listening_problem(s,key,side,via)
	if reason!="": return reason
	if via=="engineer": used.engineer=s.day.day
	heard[key+side]=true
	if key!="seat" or side!="B": return "《%s》　%s 面"%[Beat.TITLE[key],side]
	if not flags.has("heard"):
		evidence_on=trip
		flags.heard=true
		s.day.record("《空座》背面。数到六，有人问「司机那份呢？」得回旧磅房问问报幕人。")
	var voice:="是老梁的声音。" if s.harbor.driver_found else "唱片里有人在数饭盒。"
	return voice+"「一、二……六。」椅子挪了一下，又有人问「司机那份呢？」"

func intro(s) -> String:
	if near(s,"ferry"):
		return "七个名字，南堤仓库的章。去粮仓外沿，仓库二楼就是旧磅房。" if flags.has("date") else "值班簿边上钉过两次。新墨没盖住旧字。"
	if not has_evidence():
		if custody=="lost": return "那张唱片已经找不回来了。好在餐票上还有笔迹。"
		if custody=="bar": return "唱片在酒吧。回店上二楼，请老板放一下背面。"
		if custody in ["shop","loan"]:
			return "回店上二楼，请工程师听听背面。" if flags.has("bell") else "片套背后挂着张修理签。回店上二楼看看。"
		if serial!="" and s.inv.items.get(serial,{}).get("loc")=="bag": return "《空座》在包里了。回去上二楼找个懂唱片的听听。"
		if flags.has("seal"): return "红印上有个七。修理签还挂在片套背后。"
		if s.market.flags.get("reunion",false): return "桌上多摆了一双筷子。底下压着几张空票。"
		if s.harbor.registered: return "七个人都登过记。桌上怎么才六只饭盒？"
		if s.harbor.driver_found: return "饭盒上写着老梁的名字。底下那叠餐票还没拆。"
		return "六只饭盒。那叠餐票下面垫着什么。"
	if route=="" and trip<=evidence_on: return "把票收好，下一趟再来找报幕人。"
	if route=="": return "报幕人拿指头敲了六下。「第七个声音，我认得。%s」"%("酒吧有原件，咱们只谈授权。" if custody in ["bar","loan"] else "你拿什么证明？")
	if trip<=settled_on: return "收好%s。下回再来，看看他们怎么安排。"%CLAIM[route]
	if booked_for!="": return "说好了，今晚先让%s用场地。"%("酒吧" if booked_for=="bar" else "食堂")
	if not flags.has("license") and not s.market.flags.get("canteen",false):
		return "报幕人收起节目单。「说好了，不公开播。轮渡食堂倒是想在这儿摆张饭桌。」"
	return "你带着%s回来。今晚这地方只能排一场。"%CLAIM[route]

# 人从哪儿来和今晚把东西交给谁用同一套条件。旧餐桌、货箱还有事时不把人挪过来。
func at_scales(s)->bool:
	if not s.flow.modern or s.flow.stage!="trading" or not s.away(): return false
	if s.neighbours.table(s)!="" or s.run.carrying() or not s.run.encounter.freight(s).is_empty(): return false
	if route=="": return has_evidence() and trip>evidence_on and s.market.flags.get("sent",false)
	if settled_on==trip: return route=="witness"
	if booked==trip: return hosted=="rack"
	return trip>settled_on and booked_for!="bar" and s.market.flags.get("canteen",false)

func bar_at_scales()->bool:
	if route not in BROADCAST or not flags.has("license") or trip<=settled_on: return false
	if booked==trip: return hosted=="bar"
	return booked_for!="rack"

func can_claim(s) -> bool:
	return near(s,"depot") and has_evidence() and trip>evidence_on and route==""

func claim(s,choice:String) -> String:
	if not can_claim(s) or not CLAIM.has(choice): return "等下一趟再来。"
	match choice:
		"receipt":
			if not (flags.has("date") or s.harbor.manifest_read or s.harbor.ledger_read): return "去轮渡翻翻改过日期的值班簿。"
		"witness":
			if not at_scales(s): return "小满不在这儿，等她亲口说吧。"
		"contest":
			if not flags.has("hearing"): return "还没听到最后一句。"
		"seal":
			if not flags.has("hearing"): return "先让报幕人把话说完。"
		"invite":
			if not can_invite(): return "得有《空座》的原片，也得先听过背面。"
			flags.invited=true
		"gift":
			if custody!="shop" or not owns(s,"seat"): return "不能把别人的唱片送出去。"
			if not in_hand(s): return "这趟没把《空座》原件带来。"
			deposit=s.inv.items[serial].duplicate(true)
			s.inv.remove(serial)
			custody="announcer"
			changed(s)
			s.changed()
		"voices":
			if not flags.has("lost") or not s.harbor.driver_found: return "等问过老梁再来。"
	route=choice
	settled_on=trip
	flags.erase("challenged")
	if choice in BROADCAST: flags.license=true
	s.day.record("第七席 · "+CLAIM[choice])
	return "拿到了%s。%s"%[CLAIM[choice],"节目可以重播了。" if flags.has("license") else "第七份饭，记在老梁名下。"]

func announce(s) -> String:
	if not can_claim(s): return "报幕人还没到。"
	flags.challenged=true
	for actor in s.run.patrols:
		if actor.floor!=2 or actor.gone: continue
		actor.named=true
		return "报幕人说：「咱俩去楼道里说。"+("小满在这儿，你也可以问她。」" if at_scales(s) else "」")
	flags.hearing=true
	return "报幕人指着餐票。「这句是我说的。要播，得让我也签名。」"

func invite(s) -> String:
	if not at_desk(s) or not flags.has("invited") or flags.has("joined") or not can_invite(): return "等大伙儿到了再听。"
	if not in_hand(s): return "得把原片带到唱机旁。"
	flags.joined=true
	flags.trim=true
	var line:="老梁按住唱针。「等等。」小满把饭递给他。" if s.market.flags.get("reunion",false) else "食堂的小满给父亲留了个空位。录音刚数到六，她就抬手叫了停。"
	line+="报幕人把名字签在了第七格。"
	s.day.record(line)
	return line

func service(s,place:String) -> String:
	if not near(s,"depot") or route=="" or trip<=settled_on or booked==trip: return "今晚没有空档。"
	if booked_for!="" and place!=booked_for: return "先和原来约好的人改期。"
	if place=="rack":
		if not s.market.flags.get("canteen",false): return "小满还没托过饭，先留着。"
		var meals:=_meals(s,true)
		if meals.size()<2: return "带回两份品质至少 60 的餐食。"
		for id in meals: s.inv.remove(id)
		flags.rack=true
		flags.request=true
		s.changed()
	elif place=="bar":
		if not bar_at_scales(): return "先谈妥重播权。"
		flags.replay=true
		flags.asked=true
	else: return ""
	booked=trip
	hosted=place
	booked_for=""
	flags.trim=true
	if place=="bar":
		s.day.record("旧磅房重播了那段录音。酒吧老板说，有人想听首版。")
		return "「前排那位一直问我，首版能不能去你铺里听一回？」"
	if not at_scales(s): return "「轮渡食堂的小满托我问一句，下个船日两份饭，110 G，做吗？」"
	var who:="小满" if s.trade.clues.has("met:foley") or s.market.flags.get("sent",false) else "轮渡食堂的小满"
	return who+"把第七只饭盒摆上桌。「下个船日，能再送两份吗？两份算 110 G。」"

func _meals(s,bag_only:bool) -> Array:
	var ids:=[]
	for it in s.inv.owned():
		if it.kind=="meal" and it.q>=60 and it.home=="" and it.get("order","")=="" and (not bag_only or it.loc=="bag"):
			ids.append(it.id)
			if ids.size()==2: break
	return ids

func contract_step(s) -> String:
	if not at_desk(s) or not flags.has("request") or flags.has("filled"): return "先等小满来。"
	if contract<0:
		contract=s.day.day+1
		while not s.harbor.boat(contract): contract+=1
		return "小满订了两份餐食，%s起交货。"%Relative.when(contract,s.day.day)
	if s.day.day<contract: return Relative.when(contract,s.day.day)+"就能交货了。"
	var meals:=_meals(s,true)
	if meals.size()<2: return "还缺两份品质至少 60 的餐食。"
	for id in meals: s.inv.remove(id)
	s.day.post(110,"尾款","小满 · 船日团购","meal",2,0,110)
	flags.filled=true
	s.changed()
	return "小满领走两份，货款已清。"

func pass_by(s) -> String:
	if flags.has("challenged") and not flags.has("hearing") and s.away() and s.harbor.area=="depot":
		for actor in s.run.patrols:
			if actor.floor==2 and actor.gone:
				flags.hearing=true
				return "报幕人点点头。「这句是我说的。咱们回桌边谈授权。」"
	if not flags.has("rack") or flags.has("turned") or not has_evidence(): return ""
	if not s.away() or s.harbor.area!="depot" or s.level!=2: return ""
	if absf(s.feet.x-704)>31: return ""
	flags.turned=true
	return "七个。以后别让我再数了。"

func scene(c:CanvasItem,s) -> void:
	const Meals=preload("res://art/ferry_meal.png")
	const Icons=preload("res://ui/icons.gd")
	const Tin:=Rect2(5,728,622,441)
	const Card:=Rect2(9,181,605,261)
	# 和餐桌近景共用原物。头六只盒子的位置始终不动，最后一只的扣子朝外才算摆正。
	for i in (7 if flags.has("rack") else 6):
		var lid:=Rect2(615.+i*16.,406,15.6,12)
		if i==6 and not flags.has("turned"):
			lid=Rect2(714,407,16,11)
		c.draw_texture_rect_region(Meals,Rect2(lid.position+Vector2(1,1),lid.size),Tin,Color("050708ac"))
		if i==6 and not flags.has("turned"): lid.size.y=-lid.size.y
		c.draw_texture_rect_region(Meals,lid,Tin,Color("f0dfbb") if i==6 else Color("c3beb0"))
	if custody=="desk" and (serial=="" or s.inv.items.get(serial,{}).get("loc")=="manifest"):
		c.draw_texture_rect_region(Icons.JACKETS,Rect2(579,386,32,33),Icons.RECORDS.disc_seat,Color("0a0909be"))
		c.draw_texture_rect_region(Icons.JACKETS,Rect2(578,384,32,33),Icons.RECORDS.disc_seat,Color("dfd3bf"))
	for i in 7:
		var ticket:=Rect2(565.+i*2.4,403+(i%2)*.7,22.,12.)
		c.draw_texture_rect_region(Meals,Rect2(ticket.position+Vector2(.8,.8),ticket.size),Card,Color("14110daf"))
		c.draw_texture_rect_region(Meals,ticket,Card,Color("d0be9d"))
