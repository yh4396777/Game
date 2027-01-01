extends "res://tests/trail_access.gd"
## 从同一个营业日分开走两种签字和三种托运，现场用视口输入，进度在内存中往返。
const Journal=preload("res://story/journal.gd")
const Street=preload("res://shop/street_contacts.gd")
const POINTS:=[["laundry",659,"bucket_tag"],["pump",349,"pump_copy"],["berth",1055,"jetty_scale"],["drydock",846,"carbon_leaf"]]

func _copy(s)->Dictionary:
	return JSON.parse_string(JSON.stringify(s.dump()))

func _roundtrip(s,label:String)->void:
	var other=Session.new()
	check(other.restore(_copy(s)) and other.water_book.dump()==s.water_book.dump(),"续玩 "+label+" "+other.restore_issue)

func _journal(s)->String:
	var lines:=PackedStringArray()
	var before:Dictionary=s.dump().duplicate(true)
	for r in Journal.new().collect(s):
		if r.title in ["旧港口·七号仓","七号仓的两份《回家》","探访船的号码","末班邮袋"]: lines.append(r.body)
	check(before==s.dump(),"翻手记不发信也不交货")
	return "\n".join(lines)

func _read_mail()->void:
	key(KEY_P)
	press("page/mail")
	check(g.panel.page=="mail" and g.panel.arg=="inbox","阿莫斯的新短信和旧对话并存")
	press("waybill/open")
	check(g.panel.arg=="water","读信")

func _close_mail()->void:
	key(KEY_ESCAPE)
	check(g.panel.arg=="inbox","返回信箱")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not g.panel.visible,"手机收起")

func _tomorrow(s)->void:
	if s.away(): s.finish(true)
	s.body.consume(100,1500)
	var today:int=s.day.day
	check(s.close_day()=="" and s.day.day==today+1 and not s.away(),"成功过夜")
	g._sync(true)
	settle(6)

func _examine(key_id:String)->void:
	var stories=g.s.harbor.trail.stories
	var view=g.panel.get_child(0)
	check(view.get_script()==preload("res://ui/archive_view.gd") and not stories.read.has(key_id),"只拿到手上 "+key_id)
	g.command("archive_seen/story_"+key_id)
	check(not stories.read.has(key_id),"不能跳过实物 "+key_id)
	match key_id:
		"bucket_tag","pump_copy": key(KEY_R)
		"jetty_scale":
			press("east")
			view._process(7.)
			check(not stories.read.has(key_id),"只放一盘不记第二盘")
			press("west")
			view._process(7.)
		"carbon_leaf":
			press("original")
			view._process(7.)
			check(not stories.read.has(key_id) and g.s.water_book.reel=="" and not button("field_choice/story_carbon_leaf"),"47 秒处看不到原片尾和拿取")
			view._process(8.)

func _walk(large:bool)->void:
	var variant:="full" if large else "cover"
	start(8)
	var s=g.s
	g._apply_access({"large":large,"ink":large,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	var w=s.water_book
	s.flow.flags.merge({"sign":true,"mobile":true,"read_tip":true,"bag":true,"till":true,"shelf":true,"prints":true},true)
	s.inv.field.mark("open_plate",s.inv.issue(),"installed")
	check(not w.available(s) and not w.unread(s) and _journal(s)=="","单靠日期不寄信")
	s.flow.flags.reply=1
	place("laundry",659,1)
	check(g.world.nearby()!="story_bucket_tag" and s.harbor.trail.stories.interact(s,"story_bucket_tag")=="","不能提前拿移交签")
	s.pickup.milo_on=2
	s.pickup.coffee="declined"
	check(w.unread(s) and "移交签" not in _journal(s),"未读不预告")
	_read_mail()
	check(not w.asked and not w.unread(s) and "移交签" in _journal(s),"只有线索")
	g.command("waybill/full")
	check(w.filing=="","不许越过证词")
	await shot(variant+"-tip")
	_close_mail()
	var t=s.harbor.trail
	place("drydock",846,Sections.base("drydock"))
	check(t.stories.interact(s,"story_carbon_leaf")!="" and not w.complete(s),"早到拿不到结论")
	for pt in POINTS:
		var id:String="story_"+pt[2]
		place(pt[0],pt[1],int(Sections.base(pt[0])))
		for target in g.world.places:
			var pos:Array=g.world.places[target]
			if target!=id and pos[1]==s.level:
				check(absf(pos[0]-pt[1])>94.,"地面触点不得重叠 "+id+" / "+target)
		check(g.world.nearby()==id,"能在脚下找到 "+id+" 实际 "+g.world.nearby())
		if g.world.nearby()!=id: return
		key(KEY_E)
		_examine(pt[2])
		check(t.stories.read.has(pt[2]) and g.panel.page=="field_detail","亲自查 "+id)
		await shot(variant+"-"+pt[2])
		if pt[2]=="carbon_leaf":
			check(not w.has_reel(s) and s.inv.items[w.reel].loc==w.ARCHIVE,"看完放映不自动取件")
			var id0:String=w.reel
			press("field_choice/story_carbon_leaf")
			g.command("field_choice/story_carbon_leaf")
			check(s.inv.items[id0].home==w.ARCHIVE and not w.has_reel(s),"原件入包且连点不放回")
			_roundtrip(s,"原件在包")
			var withdrawal=Session.new()
			if withdrawal.restore(_copy(s)):
				withdrawal.finish(false)
				check(withdrawal.inv.items[id0].loc==w.ARCHIVE and not withdrawal.water_book.has_reel(withdrawal),"撤回原卷回放映台")
			key(KEY_ESCAPE)
			key(KEY_E)
			press("field_choice/story_carbon_leaf")
			check(s.inv.items[id0].loc==w.ARCHIVE,"放回原格")
			key(KEY_ESCAPE)
			key(KEY_E)
			press("field_choice/story_carbon_leaf")
		key(KEY_ESCAPE)
	check(w.complete(s) and not w.asked and "柜台底下没人" in _journal(s),"只查到原卷")
	s.finish(true)
	g._sync(true)
	check(w.has_reel(s),"带出才入账")
	_read_mail()
	press("waybill/ask")
	check(w.asked and not w.heard and "扣在西岸" in _journal(s),"追问才知道去处")
	press("waybill/listen")
	check(w.heard and w.filing=="" and "封存" in _journal(s),"听到条件并不算签收")
	await shot(variant+"-voices")
	press("waybill/check_full")
	key(KEY_ESCAPE)
	check(g.panel.arg=="water" and w.filing=="","撤回")
	press("waybill/check_"+variant)
	await shot(variant+"-confirm")
	g.command("waybill/"+("cover" if large else "full"))
	check(w.filing=="","旧回答无效")
	press("waybill/"+variant)
	g.command("waybill/"+variant)
	check(w.filing==variant and not w.unread(s) and not w.read_result,"只签一次，不先到回信")
	check(w.has_reel(s)==large and s.inv.items.has(w.reel)==large,"签收留实物，封存收走原件")
	var trial=Session.new()
	check(trial.restore(_copy(s)) and trial.water_book.sell_reel(trial)==large and not trial.water_book.sell_reel(trial),"无原件不能卖，不能重复卖")
	_close_mail()
	_roundtrip(s,"当夜")
	_tomorrow(s)
	check(w.unread(s) and w.result() not in _journal(s),"隔夜来信，未读不代读")
	_read_mail()
	check(w.read_result and w.result() in _journal(s) and not w.unread(s),"真实选择带来不同回信")
	await shot(variant+"-response")
	check(not w.remembered and w.APRON not in _journal(s),"不替老雷发问")
	if large:
		press("waybill/vic")
		check(w.remembered and w.APRON in _journal(s),"只记听过的往事")
		await shot(variant+"-vic")
		key(KEY_ESCAPE)
	_close_mail()
	var uid:String=s.inv.add("water","bag",73,"旧街摊")
	check(uid!="" and w.bottles(s).is_empty(),"未验水不可交")
	if uid=="": return
	s.inv.items[uid].proof=1
	s.inv.items[uid].personal=true
	check(w.bottles(s).is_empty(),"不动自留水")
	s.inv.items[uid].erase("personal")
	s.day.shop="closed"
	s.trade.queue.clear()
	s.day.hour=18
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")=="","另一次夜探")
	place("drydock",846,Sections.base("drydock"))
	check(("带回铺子" if large else "封条") in t.stories.interact(s,"story_carbon_leaf"),"原地重访看见后果")
	place("shop",769,1)
	key(KEY_E)
	check(not button("post/ask"),"第一次见邮差不托私事")
	press("street_accept")
	key(KEY_E)
	press("post/ask")
	check(w.met_on==s.day.day and not w.sent_on,"见过、问过才谈捎水")
	await shot(variant+"-post")
	press("post/keep")
	key(KEY_ESCAPE)
	check(not w.sent_on and s.inv.items.has(uid),"临走改主意")
	key(KEY_E)
	press("post/ask")
	check(not g.panel._flow.reading and button("post/pick").is_visible_in_tree(),"邮差说明来意后才有当面回答")
	press("post/pick")
	await shot(variant+"-pick")
	press("post/house:0")
	s.inv.items[uid].personal=true
	g.command("post/send_house")
	check(not w.sent_on and s.inv.items.has(uid),"旧报价作废")
	s.inv.items[uid].erase("personal")
	key(KEY_ESCAPE)
	key(KEY_E)
	press("post/ask")
	var other=Session.new()
	check(other.restore(_copy(s)),"另走保留一线")
	if not other.water_book.met_on: return
	check(other.water_book.deliver(other,"keep",{},false) and other.inv.items.has(uid),"不捎水不扣货")
	_roundtrip(other,"没有捎水")
	check(not g.panel._flow.reading and button("post/pick").is_visible_in_tree(),"邮差说明来意后才有当面回答")
	press("post/pick")
	var who:="bunk" if large else "house"
	press("post/"+who+":0")
	await shot(variant+"-give")
	var money:int=s.day.cash
	g.focus_lost=true
	g.command("post/send_"+who)
	g.focus_lost=false
	check(not w.sent_on,"切走不交出")
	press("post/send_"+who)
	g.command("post/send_"+who)
	check(w.recipient==who and w.bottle==uid and not s.inv.items.has(uid) and s.day.cash==money,"交同一瓶，不收钱")
	key(KEY_ESCAPE)
	_roundtrip(s,"邮袋")
	for bad in [{"public_name":true},{"public_name":1},{"sent_on":0},{"bottle":""},{"read_note":true},{"heard":false},{"filing":"other"},{"met_on":w.filed_on}]:
		var broken:=_copy(s)
		broken.water_book.merge(bad,true)
		check(not Session.new().restore(broken),"拒绝矛盾的回信 "+str(bad))
	var missing:=_copy(s)
	missing.erase("water_book")
	check(not Session.new().restore(missing),"拒绝缺页")
	_tomorrow(s)
	check(w.unread(s) and not w.read_note,"回执不抢在交货当晚出现")
	_read_mail()
	check(w.read_note and w.outcome() in _journal(s),"回信可重读")
	await shot(variant+"-note")
	_close_mail()
	_roundtrip(s,"回执")

func _follow_route()->void:
	# 实走一整段，检出位置表正确但被几个相邻门、层梯或地沟抢走输入的情况。
	start(8)
	g.s.pickup.milo_on=2
	g.s.pickup.coffee="declined"
	g._apply_access({"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	var t=g.s.harbor.trail
	cross_edge(1,"laundry")
	approach("story_bucket_tag")
	_examine("bucket_tag")
	check(g.panel.page=="field_detail" and t.stories.read.has("bucket_tag"),"在木架上看军衣移交签")
	key(KEY_ESCAPE)
	approach("bypass_drain")
	check(t.at=="pump","钻排水渠到老泵房")
	approach("story_pump_copy")
	_examine("pump_copy")
	check(t.stories.read.has("pump_copy"),"看底账，不误钻排水渠")
	key(KEY_ESCAPE)
	for i in 3600:
		g.step(1./30.,1)
		if t.at=="berth" and t.road.is_empty(): break
		if not g.s.away() or g.panel.visible: break
	check(t.at=="berth" and t.road.is_empty(),"沿卸盐路到引船桩")
	if t.at!="berth": return
	approach("story_jetty_scale")
	_examine("jetty_scale")
	check(t.stories.read.has("jetty_scale"),"两岸样片都放完")
	key(KEY_ESCAPE)
	approach("trail_sluice")
	if g.s.level>0:
		key(KEY_S)
		settle(200)
	cross_edge(1,"drydock")
	approach("story_carbon_leaf")
	_examine("carbon_leaf")
	check(g.s.water_book.complete(g.s),"沿实路取齐四处证词")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for large in [false,true]: await _walk(large)
	_follow_route()
	g.queue_free()
	await create_timer(.15).timeout
	print("Water book ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<110))
