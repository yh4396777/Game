extends RefCounted
## 盘号只指向库存中的实物。转交他人时，回条保管同一件物品直到取回。
const Beat=preload("res://raid/record_beats.gd")
const Relative=preload("res://core/relative_time.gd")
const PRICE:={"turntable":56,"disc_night":85,"disc_boat":95,"flashlight":18}
const CLAIM:={"receipt":"带红印的旧回条","witness":"小满的证言","contest":"双方签名的节目单","gift":"报幕人手书的证词","voices":"老梁的口供","invite":"三人的试听约定","seal":"封存授权书"}
const FLAGS:=["date","seal","heard","lost","bar","license","rack","turned","replay","private","request","filled","asked","trim","challenged","hearing","invited","joined"]
var counter=preload("res://raid/record_counter.gd").new()
var flags:={}
var trip:=0
var heard_on:=-1
var settled_on:=-1
var booked:=-1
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
	return {"counter":counter.dump(),"flags":flags,"trip":trip,"heard_on":heard_on,"settled_on":settled_on,"booked":booked,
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
		if not preload("res://pack/inventory.gd").owned_address(item.get("loc")) or not item.get("origin") is String: return false
		var rot=item.get("rot")
		if not (rot is float or rot is int) or rot!=int(rot) or int(rot) not in [0,1,2,3] or item.get("q")!=78: return false
	if state.route!="" and not CLAIM.has(state.route): return false
	if state.booked_for not in ["","bar","rack"]: return false
	if not state.current.is_empty() and not Beat.valid(state.current): return false
	for p in state.presets:
		if not p is Array or not Beat.valid(p): return false
	for k in state.flags:
		if k not in FLAGS or state.flags[k]!=true: return false
	for k in state.found:
		if not Beat.TITLE.has(k) or not state.found[k] is String: return false
	if state.custody!="desk" and state.serial=="": return false
	if state.serial!="" and state.found.get("seat")!=state.serial: return false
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
		s.day.record("唱片已离架，恢复原有拍点。")
	for key:String in Beat.TITLE:
		if owns(s,key): collection[key]=true

func pair(s) -> Array:
	changed(s)
	return current.duplicate()

func confirm(s,candidate:Array,gear:String) -> String:
	if s.away() or not machine(s): return "请在店里的海燕上装片。"
	if not Beat.valid(candidate): return "主副位需要两张不同的唱片。"
	if not owns(s,candidate[0]) or not owns(s,candidate[1]): return "先找齐两张实物。"
	var it:Dictionary=s.inv.items.get(gear,{})
	if it.get("kind","") not in ["flashlight","star_tide","star_legacy","star_night"] or not s.inv.is_owned_location(it.get("loc")) or it.get("order","")!="":
		return "先选一件自己的随身物。"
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
		s.day.record("《空座》带回了店。二楼唱机工坊有人能代听，酒吧老板也在找这个版。")
	changed(s)

func near(s,area:String) -> bool:
	return area in ["depot","ferry"] and s.away() and s.harbor.area==area and s.level==2 and absf(s.feet.x-(662 if area=="ferry" else 562))<125

func journal_place(s) -> String:
	if serial=="": return "depot" if flags.has("date") or flags.has("seal") else ""
	if custody=="desk": return "" if s.inv.items.get(serial,{}).get("loc")=="bag" else "depot"
	if flags.has("invited") and not flags.has("joined"): return ""
	if flags.has("request") and not flags.has("filled"): return ""
	return "depot" if custody=="lost" or flags.has("heard") else ""

func journal_note(s) -> String:
	var depot:="从粮仓外沿进南堤仓库，二楼旧磅房的餐桌上有个唱片匣。"
	if serial=="":
		if flags.has("date"): return "轮渡值班簿被人刮过。那晚有七个人。\n\n"+depot
		if flags.has("seal"): return "旧磅房的票下还压着东西。\n\n"+depot
		if not collection.is_empty(): return "旧唱片可以在店里二楼的唱机工坊试听。少了唱机，可以找港口旧货商。"
		return ""
	if custody=="desk":
		var it:Dictionary=s.inv.items.get(serial,{})
		if it.get("loc")=="bag": return "《空座》在背包里。得带回店才算拿到，撤回会退还原处。"
		return "还没带回《空座》。\n\n"+depot
	var note:String={
		"lost":"《空座》被清走了。旧磅房的餐票还在。",
		"shop":"《空座》由我保管。",
		"loan":"《空座》是从酒吧借回来的，归还得去店里二楼。",
		"bar":"《空座》在酒吧。到店里二楼的唱机工坊约试听、借回，或花 260 G 买回。",
		"announcer":"《空座》已经交给报幕人。"
	}[custody]
	if route!="":
		note+="\n\n收到"+CLAIM[route]+"。"
		if booked_for!="": note+="下次先把场地留给"+("食堂" if booked_for=="rack" else "酒吧")+"。"
	elif flags.has("heard"): note+="\n\n餐票上少了一个座号。再去旧磅房找报幕人。"
	elif custody in ["shop","loan"]: note+="\n\n店里二楼有唱机工坊，能请退休工程师听听背面。"
	if flags.has("invited") and not flags.has("joined"):
		note+="\n\n店里二楼的唱机工坊，约好一起听完背面。"
	if flags.has("request") and not flags.has("filled"):
		note+="\n\n食堂还想要两份品质至少 60 的餐食，共 110 G。"
		if contract<0: note+="可以回店上二楼商量。"
		elif contract>s.day.day: note+=Relative.when(contract,s.day.day)+"起，在店里二楼交货。"
		else: note+="现在能去店里二楼交货了。"
	if journal_place(s)=="depot": note+="\n\n"+depot
	return note

func wipe(s) -> String:
	if near(s,"ferry"):
		flags.date=true
		return "背面留了七个名字。簿角盖着南堤仓库旧磅房的章。"
	if not near(s,"depot"): return "要靠近旧磅房里的餐票。"
	flags.seal=true
	if custody=="lost":
		if not flags.has("heard"):
			heard_on=trip
			flags.heard=true
			flags.date=true
			s.day.record("七张票，六个座号。老梁在背面写着，司机也留一份。")
		return "《空座》已经不在了。下趟带着这七张票去找报幕人作证。"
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

func buy(s,kind:String) -> String:
	if s.away() or s.day.shop=="open" or not PRICE.has(kind): return "等回到店里再谈。"
	if s.day.cash<PRICE[kind]: return "还差 %d G。"%(PRICE[kind]-s.day.cash)
	var id:String=s.inv.add(kind,"bag",72,"港口旧货商")
	if id=="": return s.inv.room_for(kind,"bag")
	s.day.post(-PRICE[kind],"采购",s.inv.info(kind).name,kind,1)
	s.changed()
	changed(s)
	return "%s已放进背包　−%d G。"%[s.inv.info(kind).name,PRICE[kind]]

func transfer(s,action:String) -> String:
	if s.away() or s.day.shop=="open": return "歇业回店后交割。"
	if action in ["sell","return"]:
		if not owns(s,"seat") or custody!=("shop" if action=="sell" else "loan"): return "没有能交割的原件。"
		deposit=s.inv.items[serial].duplicate(true)
		s.inv.remove(serial)
		custody="bar"
		flags.bar=true
		if action=="sell":
			heard.seatA=true
			s.day.post(240,"零售","酒吧收购《空座》","disc_seat",1,0,240)
		s.changed()
		changed(s)
		var result:="卖出《空座》　+240 G。原件由酒吧保管，可借回或花 260 G 回购。" if action=="sell" else "《空座》已还给酒吧。想听背面，还能再约。"
		s.day.record(result)
		return result
	if action not in ["borrow","redeem"] or custody!="bar" or deposit.is_empty(): return "酒吧没有可取的原件。"
	if action=="redeem" and s.day.cash<260: return "还差 %d G。想听可以先借。"%(260-s.day.cash)
	if not s.inv.reclaim(deposit): return "先腾出一张唱片的位置。"
	deposit.clear()
	custody="loan" if action=="borrow" else "shop"
	if action=="redeem": s.day.post(-260,"采购","回购《空座》","disc_seat",1)
	s.changed()
	changed(s)
	var result:="原版《空座》已买回　−260 G。" if action=="redeem" else "原版《空座》已借回，所有权仍归酒吧。"
	s.day.record(result)
	return result

func listen(s,key:String,side:String,via:="deck") -> String:
	if s.away() or not Beat.TITLE.has(key) or side not in ["A","B"]: return "先回店。"
	if via=="deck":
		if not machine(s) or not owns(s,key): return "唱片或海燕已不在这里。"
	elif via=="bar":
		if key!="seat" or custody!="bar": return "酒吧没留这张片。"
	elif via=="engineer":
		if key!="seat" or not owns(s,key): return "工程师得拿到原件。"
		if int(used.get("engineer",-1))==s.day.day: return "今天已经请他听过了。"
		used.engineer=s.day.day
	else: return "没人接听。"
	heard[key+side]=true
	if key!="seat" or side!="B": return "《%s》 %s　%s"%[Beat.TITLE[key],side,Beat.A[key] if side=="A" else Beat.B[key]]
	if not flags.has("heard"):
		heard_on=trip
		flags.heard=true
		s.day.record("《空座》背面。数到六，有人问「司机那份呢？」得回旧磅房问问报幕人。")
	var voice:="是老梁的声音。" if s.harbor.driver_found else "唱片里有人在数饭盒。"
	return voice+"「一、二……六。」椅子挪了一下，又有人问「司机那份呢？」"

func intro(s) -> String:
	if near(s,"ferry"):
		return "七个名字，南堤仓库的章。去粮仓外沿，仓库二楼就是旧磅房。" if flags.has("date") else "值班簿边上钉过两次。新墨没盖住旧字。"
	if not flags.has("heard"):
		if custody=="lost": return "那张唱片已经找不回来了。好在餐票上还有笔迹。"
		if custody=="bar": return "唱片在酒吧。回店上二楼，请老板放一下背面。"
		if custody in ["shop","loan"]: return "纸套上有个 B。回店上二楼，请工程师听听背面。"
		if serial!="" and s.inv.items.get(serial,{}).get("loc")=="bag": return "《空座》在包里了。回去上二楼找个懂唱片的听听。"
		if flags.has("seal"): return "红印跟酒吧的火柴盒上一模一样。要留出片套的位置，还得背得动。"
		if s.market.flags.get("reunion",false): return "桌上多摆了一双筷子。底下压着几张空票。"
		if s.harbor.registered: return "七个人都登过记。桌上怎么才六只饭盒？"
		if s.harbor.driver_found: return "饭盒上写着老梁的名字。底下那叠餐票还没拆。"
		return "六只饭盒。那叠餐票下面垫着什么。"
	if route=="" and trip<=heard_on: return "把票收好，下一趟再来找报幕人。"
	if route=="": return "报幕人拿指头敲了六下。「第七个声音，我认得。%s」"%("酒吧有原件，咱们只谈授权。" if custody in ["bar","loan"] else "你拿什么证明？")
	if trip<=settled_on: return "收好%s。下回再来，看看他们怎么安排。"%CLAIM[route]
	if booked_for!="": return "说好了，今晚先让%s用场地。"%("酒吧" if booked_for=="bar" else "食堂")
	if not flags.has("license") and not s.market.flags.get("canteen",false):
		return "报幕人收起节目单。「说好了，不公开播。轮渡食堂倒是想在这儿摆张饭桌。」"
	return "你带着%s回来。今晚这地方只能排一场。"%CLAIM[route]

func can_claim(s) -> bool:
	return near(s,"depot") and flags.has("heard") and trip>heard_on and route==""

func claim(s,choice:String) -> String:
	if not can_claim(s) or not CLAIM.has(choice): return "等下一趟再来。"
	match choice:
		"receipt":
			if not (flags.has("date") or s.harbor.manifest_read or s.harbor.ledger_read): return "去轮渡翻翻改过日期的值班簿。"
		"witness":
			if not s.market.flags.get("sent",false): return "先给小满捎个平安信。"
		"contest":
			if not flags.has("hearing"): return "还没听到最后一句。"
		"seal":
			if not flags.has("hearing"): return "先让报幕人把话说完。"
		"invite":
			if not heard.has("seatB"): return "得先听过另一面。"
			flags.invited=true
		"gift":
			if custody!="shop" or not owns(s,"seat"): return "不能把别人的唱片送出去。"
			if s.inv.items[serial].loc!="bag": return "这趟没把《空座》原件带来。"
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
	if choice in ["receipt","contest"] or (choice not in ["seal","invite"] and custody in ["bar","loan"]): flags.license=true
	s.day.record("第七席 · "+CLAIM[choice])
	return "拿到了%s。%s"%[CLAIM[choice],"节目可以重播了。" if flags.has("license") else "第七份饭，记在老梁名下。"]

func announce(s) -> String:
	if not can_claim(s): return "报幕人还没到。"
	flags.challenged=true
	for actor in s.run.patrols:
		if actor.floor!=2 or actor.gone: continue
		actor.named=true
		return "在楼道里和他对证。"+("也可以回桌边找小满作证。" if s.market.flags.get("sent",false) else "想换个办法，回桌边谈。")
	flags.hearing=true
	return "报幕人指着餐票。「这句是我说的。要播，得让我也签名。」"

func invite(s) -> String:
	if s.away() or not flags.has("invited") or flags.has("joined"): return "约定已经兑现。"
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
		if not s.market.flags.get("canteen",false): return "先去帮食堂。"
		var meals:=_meals(s,true)
		if meals.size()<2: return "带回两份品质至少 60 的餐食。"
		for id in meals: s.inv.remove(id)
		flags.rack=true
		flags.request=true
		s.changed()
	elif place=="bar":
		if not flags.has("license"): return "先谈妥重播权。"
		flags.replay=true
		flags.asked=true
	else: return ""
	booked=trip
	booked_for=""
	flags.trim=true
	if place=="bar": return "旧节目从岸边响起。散场时有人来问首版的价钱。"
	var who:="小满" if s.trade.clues.has("met:foley") or s.market.flags.get("sent",false) else "轮渡食堂的小满"
	return who+"把碗一只只摆上架。「下个船日，能再送两份吗？两份算 110 G。」"

func _meals(s,bag_only:bool) -> Array:
	var ids:=[]
	for it in s.inv.owned():
		if it.kind=="meal" and it.q>=60 and it.home=="" and it.get("order","")=="" and (not bag_only or it.loc=="bag"):
			ids.append(it.id)
			if ids.size()==2: break
	return ids

func contract_step(s) -> String:
	if s.away() or not flags.has("request") or flags.has("filled"): return "没有待签的团购。"
	if contract<0:
		contract=s.day.day+1
		while not s.harbor.boat(contract): contract+=1
		return "小满订了两份餐食，%s起交货。"%Relative.when(contract,s.day.day)
	if s.day.day<contract: return Relative.when(contract,s.day.day)+"就能交货了。"
	var meals:=_meals(s,false)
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
	if not flags.has("rack") or flags.has("turned") or not flags.has("heard"): return ""
	if not s.away() or s.harbor.area!="depot" or s.level!=2: return ""
	if absf(s.feet.x-704)>31: return ""
	flags.turned=true
	return "七个。以后别让我再数了。"

func scene(c:CanvasItem,s) -> void:
	if not flags.has("rack"):
		if custody=="desk" and (serial=="" or s.inv.items.get(serial,{}).get("loc")=="manifest"):
			c.draw_rect(Rect2(593,393,30,26),Color("907855"))
			c.draw_circle(Vector2(608,406),10,Color("262123"))
			c.draw_circle(Vector2(608,406),4,Color("904739"))
		for i in 4: c.draw_rect(Rect2(583+i%3*2,413-i*2,27,2),Color("bcaa86"))
		return
	for x in [592,729]: c.draw_rect(Rect2(x,373,4,46),Color("574232"))
	for y in [405,415]: c.draw_rect(Rect2(588,y,151,4),Color("826346"))
	var trims:=["416575","974338","425166","a8834d","396156","4f6391","9e4335"]
	for i in 7:
		var pos:=Vector2(603+i*20,398+i%2)
		var sign:=-1 if i==6 and not flags.has("turned") else 1
		var r:=7.+(i%3)
		c.draw_colored_polygon(PackedVector2Array([pos+Vector2(-r,-5*sign),pos+Vector2(r,-5*sign),pos+Vector2(5,5*sign),pos+Vector2(-5,5*sign)]),Color("ded1ab").darkened(i*.027))
		c.draw_line(pos+Vector2(-r,-5*sign),pos+Vector2(r,-5*sign),Color(trims[i]),2)
