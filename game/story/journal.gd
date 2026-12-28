extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 从已保存的进度生成记录。没有场景树依赖，不写入会话。
const Chronicle = preload("res://story/chronicle.gd")
const CANTEEN:="从鱼行后街进轮渡餐厅。一楼配餐台左边有货时，帮小满交一箱。"
var records: Array[Dictionary] = []

func collect(s) -> Array[Dictionary]:
	records.clear()
	_collect(s)
	if not s.flow.modern: return records
	var ordered: Array[Dictionary] = []
	for group in Chronicle.Schema.GROUPS:
		for row in records:
			if row.group == group: ordered.append(row)
	return ordered

func _collect(s) -> void:
	var h = s.harbor
	var entries := Chronicle.entries(s)
	if s.flow.modern: _stories(s, entries)
	for row in entries:
		if row.get("field", false):
			records.append(row)
	if h.referral:
		var news:="转诊簿上夹着家属电话。末班船从一楼栈桥走。"
		if h.informed: news="家属已经接到电话。"
		if h.boarded: news="家人替病人提起行李。" if h.informed else "林岚一路将病人送到船上。"
		_add("末班船",news,"ferry","ledger")
	if s.lid_read():
		var kept: bool = s.inv.owned().any(func(i): return i.kind=="clue")
		var status:String=s.copy["story.kept" if kept else "story.gone"]
		if h.driver_found: status="饭盒还在手里。" if kept else "原件已经不在手里。"
		var note: String = s.copy["story.seen"]+"\n\n"+status
		if s.market.holders.has("clue"): note+="\n原件在%s手里。" % s.market.holders.clue
		_add("饭盒里的纸条",note,"ferry","clue")
	if s.market.flags.get("reunion",false):
		_add("靠窗那一桌","小满再也不用把那份饭收到打烊了。","ferry","meal")
	if s.foley.delivered or h.driver_found and not s.market.flags.get("reunion",false):
		_add("小满的录音" if s.foley.delivered else "老梁的口信",s.neighbours.family_news(s),"ferry","meal")
	if s.tao:
		var meal:String=s.copy["story.tao"]
		if s.market.flags.get("reunion",false): meal+="\n\n老梁已经能亲自来吃饭了。"
		elif s.market.flags.get("sent",false): meal+="\n\n我给食堂捎过口信，老梁平安。"
		_add("第二份饭",meal,"","meal")
	if s.broadcast: _add("港务台",s.copy["story.radio"],"apartment","receiver")
	if s.market.flags.get("morning_book",false):
		_add("照常营业","封航前夜，陶叔问明早开不开门。我在门上贴了「照常营业」。")
	for kind in s.market.holders:
		if kind=="clue" and s.lid_read(): continue
		_add(s.inv.info(kind).name,"原件在%s手里。" % s.market.holders[kind],"",kind)
	if records.is_empty(): _add("开门前",s.copy["shop.dawn"])
	if s.day.log.is_empty(): return
	var lines: PackedStringArray = []
	var date := ""
	for index in range(s.day.log.size()-1,-1,-1):
		var line:String=preload("res://core/stock_text.gd").source(s.day.log[index])
		var split := line.find(" · ")
		if split!=-1 and line.begins_with("第") and line.left(split).ends_with("日"):
			if line.left(split)!=date:
				date = line.left(split)
				lines.append(("\n" if not lines.is_empty() else "")+date)
			line = line.substr(split+3)
		lines.append(line)
	_add("近日随记" if s.flow.modern else "流水","\n".join(lines),"","","","城市")

func _stories(s, entries: Array[Dictionary]) -> void:
	entries.append_array(s.harbor.trail.stories.entries(s))
	var f:Dictionary=s.flow.flags
	var t=s.trade
	var counter=s.records.counter
	if f.has("lost"):
		var story:="第一天出门，那副跟了我十几年的墨镜掉进了废井。"
		var location:="subway"
		if f.has("glasses_lost"):
			story+="\n\n这回是真丢了。"
			if s.market.flags.get("glasses_witness",false):
				location=""
				story+="拾得人已经替我作了证。"
			else: story+="废线夜市地下一层，收旧货的那位能帮我作证。"
		elif f.has("bought_glasses"):
			location=""
			story+="\n\n我把它买回来了。镜腿上的铜缝还在。"
		elif f.has("seen_glasses"):
			story+="\n\n一楼失物摊，镜腿有块铜补丁。就是它，开价 3,000 G。楼下还收旧货。"
		elif t.rain_reply>=0 or counter.visited: story+="\n\n去一楼失物摊问问。镜腿上那道铜缝，我一眼就认得。"
		else: story+="\n\n兴许有人拿去地下黑市卖了。"
		if location!="" and (t.rain_reply>=0 or counter.visited or s.harbor.visited.has("subway") or f.has("seen_glasses")):
			story+="\n\n"+counter.ROUTE
		if t.clues.has("recognized"): story+="\n\n%s一眼认出了我的墨镜。"%t.clues.recognized
		_add("丢失的墨镜",story,location,"shades","","主线")
	if counter.visited or counter.lots:
		var receipts:String=counter.receipts(s)
		var note:String=counter.ROUTE+"\n\n地下一层，唱片箱旁的旧货商。包里的货可以当面问价。"
		if receipts!="": note=receipts+"\n\n"+note
		_add("旧货商的回条" if receipts!="" else "夜市旧货商",note,"subway","","","城市")
	var record_note:String=s.records.journal_note(s)
	if record_note!="":
		var place:String=s.records.journal_place(s)
		var r=s.records
		if r.route!="" and place=="depot" and r.booked_for!="bar" and not r.flags.has("rack"):
			if not s.market.flags.get("canteen",false):
				record_note+="\n\n食堂想来取餐。"+CANTEEN
				if not r.flags.has("license"): place="ferry"
			else:
				record_note+="\n\n下回去旧磅房，包里带上两份品质至少 60 的餐食，交给食堂。"
		_add("唱片匣",record_note,place,"","","支线")
	if s.flow.stage!="trading":
		_add("开张之前",s.flow.objective(s),"","","","主线")
	elif f.has("sign"):
		var shop:="我和阿莫斯从下城出来，他跑货，我当佣兵，替他押过车。如今这条腿，迈个井沿都费劲。"
		shop+="\n\n井水生锈，西巷下夜班的人得去旧街买水。我差点卖掉的房子就在他们回家的路上。"
		shop+="\n\n楼上留张床，楼下卖吃喝。只要这扇门开得下去，我就不用再替人扛枪了。"
		_add("临街的小店",shop,"","open_plate","","主线")
		var shift:Dictionary=t.memories.get("first",{})
		if shift.get("asked",false) or t.serving and t.current().get("id","")=="first" and t.current().get("heard",false):
			_add("夜班的路",s.flow.FIRST_SHIFT+"\n\n"+s.flow.FOG_ROUTE,"","meal","","主线")
	if t.rain_reply>=0:
		var reply:String=t.RAIN_REPLIES[t.rain_reply]
		var story:="穿黑雨衣的家伙认得我。\n\n我说「%s」\n\n他知道那副墨镜的下落，还提到地下黑市的失物摊。\n\n%s"%[reply,counter.ROUTE]
		if t.memories.has("rain_return"):
			story+="\n\n他又来过一趟，问我有没有搪瓷杯。"
			if t.memories.rain_return.get("asked",false): story+="说是把自己的杯子卖给了楼下收旧货的。"
		_add("黑雨衣",story,"subway","","","人物")
	if t.worker_heard or t.memories.has("dockworker"):
		var worker:="码头那个失了业的工人说，女儿已经两天没吃东西了。"
		if s.market.orders.has("worker"): worker+="\n\n我答应给他留份口粮，%s来拿。"%Relative.when(s.market.orders.worker.due,s.day.day)
		elif s.market.flags.get("result:worker")=="broken": worker+="\n\n没能把口粮给他。他说去食堂看看。"
		elif s.market.flags.get("result:worker")=="kept" or t.memories.get("dockworker",{}).get("last")=="sold":
			worker+="\n\n他把口粮塞进外套带走了。"
		if t.memories.has("dockreturn"):
			worker+="\n\n又见到他了。他想给女儿买个搪瓷杯。"
			if t.memories.dockreturn.get("asked",false): worker+="说是重新上了夜班。"
		_add("留下的口粮",worker,"","meal","","支线")
	if f.has("reply"):
		var words:String="听说我开店，阿莫斯问我会不会跟顾客说话。\n\n我回他「%s」"%s.flow.AMOS[int(f.reply)]
		if f.get("asked_port",false): words+="\n\n他给了个号码，573-0914。"
		_add("阿莫斯",words,"","","","人物")
	if f.has("port"):
		var details:="573-0914。我拨过了。"
		if s.flow.rank<2: details+="小店先从旧街摊补货，升到 Lv.2 再走港口批发。"
		else: details+="打烊后能找他订货，几家的货可以凑一箱。"
		if s.facilities.source(s,"packer")!="": details+="\n\n他还留了一份食品包装台蓝图，去设施商城领。"
		_add("港口供货人",details,"","","","人物")
	if t.clues.has("number"):
		_add("小贩的名片","挑担小贩给我看了张名片。我抄下了港口供货人的号码，573-0914。","","","","人物")
	if t.clues.has("dealer"):
		_add("旧货买家","他在废线夜市收旧机器，拆开再拼。倒是跟我以前那份活儿有点像。\n\n"+counter.ROUTE,"subway","","","人物")
	if s.market.flags.has("bad_drink"):
		_add("喝坏了肚子","第 %d 天。　那口水下去，肚子就不对劲了。"%s.market.flags.bad_drink,"","","","支线")
	for row in entries:
		if not row.get("field", false):
			records.append(row)
	var notices:=PackedStringArray()
	for event in s.market.events(s.day.day).values():
		var date:="%s的消息"%Relative.when(event.start,s.day.day)
		notices.append(date+"\n"+event.text)
	if notices: _add("港区消息","\n\n".join(notices),"","","","城市")

func _add(name_id: String, body: String, place := "", art := "", where := "", group:="支线") -> void:
	records.append({"title":name_id,"body":body,"place":place,"art":art,"where":where,"group":group})
