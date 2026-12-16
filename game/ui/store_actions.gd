extends RefCounted
const Store=preload("res://ui/storefront.gd")
const Stock=preload("res://shop/supplies.gd")

static func done(g,reply:="",reset:=false) -> void:
	g.panel.clear()
	g.s.changed()
	g._sync(reset)
	if not g.s.flow.report.is_empty(): g.show_page("report")
	if reply!="": g.toast(reply)
	g.checkpoint()

static func interact(g,id:String) -> bool:
	var s=g.s
	var f=s.flow
	var d=s.day
	if s.away():
		match id:
			"exit":
				if f.stage=="walk":
					var msg:String=f.return_home(s)
					if msg!="": g.toast(msg)
					else: done(g,f.objective(s),true)
				else:
					g.world.quiet=false
					done(g,s.finish(true),true)
				return true
			"well","stall":
				var response:String=f.do_step(s,id)
				if id=="well": g.world.player.travel("reach",0.)
				done(g,response)
				return true
			"opening_box": g.show_page("pack",id)
			"shades": g.show_page("shades")
			"records": g.command("records")
			_: return false
		return true
	match id:
		"door":
			var error:String=f.can_leave(s)
			if error!="": g.toast(error)
			elif f.stage=="intro": g.command("depart/street")
			else: g.show_page("night")
		"closet_home":
			if f.stage=="intro":
				f.flags.cabinet=true
				g.show_page("pack","kitchen")
			else: g.command("bag")
		"sign":
			if f.stage=="setup": done(g,f.do_step(s,"sign"))
			elif f.stage!="trading": g.toast(f.objective(s))
			elif d.shop=="fresh": g.show_page("gate")
			elif d.shop=="open": g.show_page("shutter")
			else: g.toast("已经打烊。")
		"shelf","till":
			if f.stage=="setup" and not f.flags.has(id):
				if f.flags.has("prints"): g.show_page("tutorial_build",id)
				else: g.toast(f.objective(s))
			elif id=="till" and d.shop!="open":
				if f.stage=="trading": g.show_page("counter_stock")
				else: g.toast(f.objective(s))
			else: return false
		"bed":
			var why:String=f.sleep_error(s)
			if why!="": g.toast(why)
			else: g.show_page("sleep")
		"clock": g.command("clock")
		"board": g.show_page("market","counter")
		"delivery": g.show_page("delivery")
		"records": g.command("records")
		"build":
			if f.stage=="trading": g.show_page("build")
			else: g.toast(f.objective(s))
		_:
			if f.stage!="trading":
				g.toast(f.objective(s))
				return true
			return false
	return true

static func back(g) -> bool:
	var page:String=g.panel.page
	if page=="report": return true
	if g.panel.get_meta("from_manager",false) and page in ["industry","skills","desk","build"] and (page!="industry" or g.panel.arg in ["staff","queue"]):
		g.panel.set_meta("from_manager",false)
		g.show_page("management")
		return true
	if page=="retail":
		g.panel.sale_ids.clear()
		g.show_page("dialog")
		return true
	if page=="phone" and g.panel.arg!="":
		g.show_page("phone")
		return true
	if page=="market" and g.panel.arg=="counter":
		g.panel.clear()
		return true
	if page=="shutter" and g.s.trade.serving:
		g.show_page("dialog")
		return true
	if page=="mail" and g.panel.arg=="notices":
		g.show_page("mail")
		return true
	if page=="supply" or page=="supply_log" and g.s.flow.stage=="trading":
		g.show_page("suppliers")
		return true
	if page=="cart":
		g.show_page("supply",str(g.panel.get_meta("catalog_page",0)))
		return true
	if page=="bulletin" and g.panel.get_meta("journal_phone",false):
		g.show_page("mobile")
		return true
	if page=="management":
		g.show_page("shop_rank")
		return true
	if page in ["suppliers","supply_log","shop_rank","mail"] or (page=="phone" and g.panel.arg==""):
		g.show_page("mobile")
		return true
	if page in Store.PAGES:
		g.panel.clear()
		g.checkpoint()
		return true
	return false

static func command(g,op:String,param:String) -> bool:
	var s=g.s
	var f=s.flow
	var d=s.day
	var p=g.panel
	var arg:String=p.arg
	var page:String=p.page
	var error:=""
	var to:=page
	if page=="report" and op!="ack": return true
	match op:
		"industry","skills","desk","build":
			if page=="management":
				if s.away() or d.shop=="open": g.toast("歇业时可管理。"); return true
				p.set_meta("from_manager",true)
			return false
		"phone_close":
			if page in preload("res://ui/handset.gd").PAGES: p.clear(); g.checkpoint()
			return true
		"sell_group":
			if page!="retail" or not s.trade.serving: return true
			error=s.trade.sell_group(s,p.sale_ids)
			if error=="":
				p.sale_ids.clear()
				g.audio.cue("coin")
				g._next_guest()
				done(g)
				return true
		"goods","offer_water":
			if not s.trade.serving or s.trade.current().get("seller",false): return false
			p.sale_ids.clear()
			g.show_page("retail")
			return true
		"mobile","bulletin":
			if op=="bulletin": p.set_meta("journal_phone",false)
			if not g.paused: g.show_page(op)
			return true
		"page":
			to=param.get_slice(":",0)
			if to=="bulletin" and page=="mobile": p.set_meta("journal_phone",true)
			if page=="supply" and to=="cart": p.set_meta("catalog_page",int(arg))
			if to=="supply" and f.rank<2: to="suppliers"
			if to in Store.PAGES: g.show_page(to,param.get_slice(":",1))
			return true
		"shop":
			if page in ["supply","supply_log","mobile","shop_rank"] and not s.away() and d.shop!="open": g.show_page("facilities",param)
			else: g.toast("歇业时可施工。")
			return true
		"clock":
			if g.world.nearby()=="bed" and not s.away(): interact(g,"bed")
			else: g.toast("%02d:00    %s"%[d.hour,f.objective(s)])
			return true
		"wait","confirm": return true
		"browse":
			if page=="counter_stock" and param=="shelf": g.show_page("pack",param)
			return true
		"records":
			if d.shop=="open": g.toast("打烊再听。")
			elif s.away() and not s.records.near(s,s.harbor.area): g.toast("靠近唱片匣。")
			else:
				p.clear()
				g.record_desk.open()
			return true
		"lesson":
			if (param=="prints" and page=="supply_log") or (page=="tutorial_build" and arg==param):
				g.audio.cue("build")
				done(g,f.do_step(s,param))
			return true
		"ack":
			if page=="report" and f.ack(s): done(g,"临街门可以出发，也可以直接上床。")
			return true
		"close_early": g.show_page("shutter"); return true
		"shut":
			if page!="shutter": return true
			error=s.trade.early_close(d)
			if error=="":
				g._next_guest()
				done(g)
				return true
		"collect_order","dismiss","reject":
			var current:Dictionary=s.trade.current()
			if not current.has("pickup"): return false
			if not s.trade.serving: return true
			var order:Dictionary=s.market.orders.get(current.pickup,{})
			if not order.is_empty():
				if s.market.resolve_due(s,order): s.trade.received+=current.budget
			s.trade.dismiss(d)
			g._next_guest()
			done(g)
			return true
		"return_now":
			if s.away() and f.stage=="trading" and page=="retreat":
				g.world.quiet=false
				done(g,s.finish(false),true)
			return true
		"redeem":
			if page!="shades": return true
			error=s.buy_back()
			if error=="": done(g,"世界总算暗回了原来的样子。"); return true
		"sms":
			if page!="mail" or d.day<2 or f.flags.has("reply") or int(param) not in [0,1,2]: return true
			f.flags.reply=int(param)
			d.record("阿莫斯 · 港口供货人 5730914")
		"register_port":
			if page not in ["phone","mail"] or not f.flags.has("reply") or s.away(): return true
			if not f.flags.has("port"): d.record("港口供货人已存入通讯录。")
			f.flags.port=true
			to="suppliers"
			arg=""
		"supplier":
			if page!="suppliers" or f.rank<2: return true
			var index:=-1 if param=="all" else int(param)
			if index < -1 or index>=preload("res://ui/handset.gd").SOURCES.size(): return true
			p.set_meta("supplier_index",index)
			g.show_page("supply")
			return true
		"add_cart","remove_cart":
			if not Stock.STOCK.has(param): return true
			var basket:Array=p.get_meta("cart",[])
			if op=="add_cart" and page=="supply" and f.rank>=2:
				if basket.size()+f.deliveries.size()>=Stock.LIMIT:
					g.toast("配送箱上限 %d 件。"%Stock.LIMIT)
					return true
				basket.append(param)
			elif op=="remove_cart" and page=="cart": basket.erase(param)
			else: return true
			p.set_meta("cart",basket)
			g.show_page(page,arg)
			return true
		"checkout":
			if page!="cart": return true
			error=Stock.checkout(s,p.get_meta("cart",[]),int(param))
			if error=="":
				p.set_meta("cart",[])
				to="supply_log"
				arg=""
		"receive","receive_stock":
			if page!="delivery": return true
			error=Stock.collect(s,int(param),op=="receive_stock")
		"upgrade_shop","upgrade_pack":
			if page!="shop_rank" or d.shop=="open" or s.away():
				g.toast("歇业时可升级。")
				return true
			if op=="upgrade_shop":
				if f.rank!=int(param): return true
				error=f.upgrade(s)
			else:
				if s.inv.bag_tier!=int(param): return true
				var offer:Dictionary=s.inv.bag_offer()
				if offer.is_empty() or d.cash<offer.price: error="金币不足。"
				else:
					error=s.inv.upgrade_bag()
					if error=="": d.post(-offer.price,"升级",offer.name)
		_: return false
	if error!="": g.toast(error)
	else:
		s.changed()
		g._sync()
		g.show_page(to,arg)
		g.audio.cue("paper" if op=="sms" else "coin")
		g.checkpoint()
	return true
