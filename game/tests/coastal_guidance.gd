extends "res://tests/coastal.gd"

func _start(rank:int,large:bool)->void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	g.focus_lost=false
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=rank
	s.market.flags.shop_rank=rank
	s.flow.flags.sale_days=1
	s.inv.opening_kit=false
	s.day.cash=1200
	fresh(2)
	s.level=1
	s.feet=Vector2(674,615)
	g.panel.instant=true
	g._sync(true)
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"从理货台拿起运单")

func _flags(large:bool)->void:
	_start(7,large)
	var tail:="-large" if large else ""
	await shot("first"+tail)
	hit("voyage/load:T:0")
	await shot("no-goods"+tail)
	hit("voyage/stall:T")
	check(g.panel.page=="neighbours","旧街摊能找替代货")
	key(KEY_ESCAPE)
	check(g.panel.arg=="load:T:0","街摊返回剧场，不丢装船进度")
	key(KEY_ESCAPE)
	hit("voyage/flags")
	await shot("flag-goal"+tail)
	hit("voyage/flags:work")
	await shot("samples"+tail)
	for k in ["L","T"]:
		hit("voyage/source:"+k+":flags")
		await shot("find-"+k+tail)
		check(shown("手作台") and not g.panel._choices.any(func(b):return b.get_meta("intent","")=="voyage/machine:"+k),"货样只写明实物来处")
		g.command("voyage/machine:"+k)
		check(g.panel.arg=="source:"+k+":flags","旧跳转不会离开运单")
		key(KEY_ESCAPE)
	hit("voyage/source:R:flags")
	check(shown("牵个线"),"尚未合作，先认识邮局")
	await shot("post-office"+tail)
	s.inv.add("cloth","bag",65,"布市")
	hit("voyage/sample:R:0")
	var fabric:String=s.local_trade.stock(s,"R")[0].id
	hit("voyage/send:R:"+fabric)
	hit("voyage/deal:R")
	hit("voyage/gift:R")
	await shot("introduced"+tail)
	hit("voyage/flags")
	hit("voyage/flags:work")
	hit("voyage/source:R:flags")
	await shot("coat-short"+tail)
	var cord:String=s.inv.add("cord","bag",72,"线轴")
	s.inv.items[cord].cost=6
	hit("voyage/fabric:R")
	check(g.panel.page=="cart" and g.panel.get_meta("cart")==["oilskin"],"只买短缺材料")
	key(KEY_ESCAPE)
	check(g.panel.arg=="source:R:flags","清单撤销返回原目标")
	g.panel.set_meta("cart",[])
	var skin:String=s.inv.add("oilskin","shelf",72,"防雨")
	s.inv.items[skin].cost=12
	g.show_page("coast","source:R:flags")
	await shot("coat-ready"+tail)
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="voyage/walk:R"),"理货台上的运单不提供自动走路")
	g.command("voyage/walk:R")
	check(g.panel.arg=="source:R:flags" and s.local_trade.tailor_here(s) and not g.world.goal and not g.panel.has_meta("coast_till"),"在柜台查清用料，保留原单")
	hit("voyage/tailor:R:flags")
	await shot("coat-confirm"+tail)
	var cash:int=s.day.cash
	key(KEY_ENTER)
	check(s.day.cash==cash and s.inv.items.has(cord),"代缝默认放弃")
	hit("voyage/tailor:R:flags")
	s.inv.items[skin].personal=true
	hit("voyage/sewn")
	check(s.day.cash==cash and s.inv.items.has(cord) and s.inv.items.has(skin),"新增自留不扣料")
	s.inv.items[skin].erase("personal")
	g.show_page("coast","source:R:flags")
	hit("voyage/tailor:R:flags")
	hit("voyage/sewn")
	g.command("voyage/sewn")
	check(s.day.cash==cash-36 and not s.inv.items.has(cord) and not s.inv.items.has(skin),"按次一次付工钱并扣实物")
	var coats:Array=s.coast.stock(s,"R").filter(func(it):return it.kind=="raincoat")
	if coats.is_empty():
		check(false,"做成雨衣")
		return
	var coat:Dictionary=coats[0]
	check(coat.q==75 and coat.cost==54 and coat.loc=="bag" and s.inv.acquired_price(coat)<0,"成品成本和品质")
	await shot("coats"+tail)
	snapshot("代缝")
	hit("voyage/prepare:R")
	await shot("load-coat"+tail)
	hit("voyage/pick:R:"+coat.id)
	hit("voyage/cargo")
	check(shown("预计明天送到") and not shown("白塔礁") and not shown("潮声剧场") and not shown("日到"),"只核对所选港口并给航程估计")
	await shot("single-manifest"+tail)
	hit("voyage/account")
	check(shown("工艺") and shown("280 G"),"工艺印实价")
	await shot("coat-bill"+tail)
	key(KEY_ESCAPE)
	hit("voyage/sign")
	check(s.coast.voyage and s.day.cash==cash-51,"运费单独扣除")
	check(not shown("已收货款") and shown("签收后") and shown("还剩 1 件"),"首港前只交代付款条件和实物")
	await shot("underway"+tail)
	g.panel.clear()
	advance()
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"第二天重新到理货台查看回单")
	check(s.coast.seals.has("R") and s.coast.receipt.cost==54,"返港盖印")
	await shot("paid"+tail)
	hit("voyage/kit:R")
	hit("voyage/flags")
	hit("voyage/flags:work")
	await shot("stamped"+tail)
	g.panel.clear()

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for large in [false,true]: await _flags(large)
	print("Coastal guidance ",checks," checks, ",errors," failed")
	g.queue_free()
	await create_timer(.3).timeout
	quit(int(errors>0 or checks<68))
