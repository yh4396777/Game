extends RefCounted
const Store=preload("res://ui/storefront.gd")
const Handset=preload("res://ui/handset.gd")
const Stock=preload("res://shop/supplies.gd")
const Growth=preload("res://shop/growth.gd")
const Plan=preload("res://shop/order_planning.gd")
const Access=preload("res://ui/business_access.gd")

static func _objective(g)->String:
	return g.s.flow.objective(g.s)

static func done(g,reply:="",reset:=false,who:="") -> void:
	g.panel.clear()
	g.s.changed()
	g._sync(reset)
	if not g.s.flow.report.is_empty(): g.show_page("report")
	if who!="": g.farewell(who,reply)
	elif reply!="": g.toast(reply)
	g.checkpoint()

static func _at_stall(g)->bool:
	var s=g.s
	return not g.focus_lost and not g.paused and s.away() and s.harbor.area=="street" \
		and s.flow.guide(s)=="stall" and g.world.nearby()=="stall" \
		and absf(s.feet.x-g.world.places.stall[0])<=.1 and g.world.building.opening.scene==""

static func interact(g,id:String) -> bool:
	var s=g.s
	var f=s.flow
	var d=s.day
	if s.away():
		if id in ["listening","shades"] and not s.harbor.trail.People.can_talk(s): return true
		if id.begins_with("rope_"):
			s.harbor.lines.interact(g,id.trim_prefix("rope_"))
			return true
		match id:
			"handover":
				g.beat_hud.review()
				return true
			"return_crates":
				g.show_page("retreat","crates")
				return true
			"road_stop":
				if s.harbor.TrailRun.at_stop(s): g.show_page("retreat","station")
				return true
			"listening":
				if s.harbor.area!="ferry" or not s.harbor._close(s,794): return true
				var event:String=s.neighbours.table(s)
				if event=="listening":
					if not s.neighbours.father_day:
						s.neighbours.father_day=d.day
						s.day.record("靠窗那桌，老梁拿铅笔在磁带盒上画了条回家的航线。")
					g.show_page("listening")
					g.checkpoint()
				elif event!="": g.show_page("listening",event)
			"exit":
				if s.harbor.area!="street": return true
				if s.harbor.roaming:
					if not g.world.at_night_door(): return true
					if g.world.still_at_door:
						g.grip.attend(g,id)
						return true
				if f.stage=="walk":
					var msg:String=f.return_home(s)
					if msg!="": g.toast(msg)
					else: done(g,"牌子背后有个图号。用手机查查。",true)
				else:
					g.world.quiet=false
					done(g,s.finish(true),true)
				return true
			"well","stall":
				if not g.world.places.has(id) or g.world.building.opening.scene=="well": return true
				if absf(s.feet.x-g.world.places[id][0])>.1:
					g.world.request(id)
					return true
				g.world.facing=1 if id=="well" else -1
				if id=="stall":
					if not g.panel.visible and _at_stall(g):
						g.notice.hide()
						g.panel.set_meta("horn_sent",false)
						g.show_page("stall_talk")
					return true
				var response:String=f.do_step(s,id)
				if not g.panel.quiet_motion:
					g.notice.hide()
					g.world.building.opening.begin("well",g.toast.bind(response))
					done(g)
				else: done(g,response)
				return true
			"opening_box": g.show_page("pack",id)
			"broker":
				if s.records.counter.near(s): g.record_desk.open()
			"shades":
				if s.harbor.area!="subway" or not s.harbor._close(s,653) or s.inv.field.state("shades")!="market": return true
				if not f.flags.has("seen_glasses"):
					f.flags.seen_glasses=true
					d.record("黑市那副墨镜，镜腿上有我的铜缝。开价 3,000 G。")
					s.changed()
					g.checkpoint()
				g.show_page("shades")
			"records": g.command("records")
			_: return false
		return true
	match id:
		"door":
			if f.stage=="trading":
				g.show_page("night")
			else:
				var error:String=f.can_leave(s)
				if error!="": g.toast(error)
				elif f.stage=="intro": g.command("depart/street")
		"shutter_pull":
			g.grip.attend(g,id)
		"old_barrow","eaves_jug":
			if g.paused or g.focus_lost or g.panel.visible or g.world.stair or g.world.nearby()!=id: return true
			if not (s.neighbours.at_cart(s) if id=="old_barrow" else s.neighbours.at_jug(s)): return true
			g.world.facing=-1 if id=="old_barrow" else 1
			g.show_page("neighbours",id)
		"sign":
			if f.stage=="setup": done(g,f.do_step(s,"sign"))
			elif f.stage!="trading": g.toast(_objective(g))
			elif d.shop=="fresh": g.grip.attend(g,id)
			elif d.shop=="open": g.show_page("shutter")
			else: g.toast("已经打烊。")
		"shelf","till":
			if id=="shelf" and f.stage=="setup" and f.flags.has("shelf"):
				f.flags.view_shelf=true
				g.show_page("pack","shelf")
			elif f.stage=="setup" and not f.flags.has(id):
				if f.flags.has("prints"): g.grip.attend(g,id)
				else: g.toast(_objective(g))
			elif id=="till" and d.shop!="open":
				if f.stage=="trading": g.show_page("counter_stock")
				else: g.toast(_objective(g))
			else: return false
		"bed":
			var why:String=f.sleep_error(s)
			if why!="": g.toast(why)
			else: g.show_page("sleep")
		"clock": g.command("clock")
		"board": g.show_page("market","counter")
		"counter_phone":
			if Growth.allows(s,"phone"): g.show_page("phone")
		"pilot":
			if g.world.nearby()!=id or g.panel.visible: return true
			if s.coast.launch_ready(s): g.show_page("pilot")
		"delivery": g.show_page("delivery")
		"records": g.command("records")
		"handbench":
			if g.world.nearby()==id and Access.allows(s,"desk","rack"):
				g.panel.set_meta("desk_origin",["handbench",""])
				g.show_page("desk","rack")
		"build":
			if f.stage=="trading": g.show_page("build")
			else: g.toast(_objective(g))
		_:
			if f.stage!="trading":
				g.toast(_objective(g))
				return true
			return false
	return true

static func back(g) -> bool:
	var page:String=g.panel.page
	if page=="quay":
		g.panel.card.back()
		return true
	if page=="pilot":
		if not g.panel.card.handing_off:
			if g.s.coast.landing!="": g.show_page("quay")
			else:
				g.panel.clear()
				g._sync()
		return true
	if page=="journal" and g.panel.has_meta("journal_source"):
		var from_page:String=g.panel.get_meta("journal_source")
		g.panel.remove_meta("journal_source")
		g.show_page("bulletin",from_page)
		return true
	if page=="retreat" and g.panel.arg=="" and g.panel.get_meta("retreat_phone",false):
		g.panel.remove_meta("retreat_phone")
		g.show_page("mobile")
		return true
	if page=="shop_rank" and g.panel.arg!="":
		g.show_page("shop_rank")
		return true
	if page=="night" and g.panel.arg=="filter":
		g.show_page("night")
		return true
	var order:String=g.panel.get_meta("sourcing_order","")
	if order!="" and page in ["supply","supply_log","cart"] and g.s.market.orders.has(order):
		if page=="cart" and g.panel.get_meta("sourcing_catalog",false):
			g.show_page("supply",str(g.panel.get_meta("catalog_page",0)))
		else: g.show_page("market","counter:"+order)
		return true
	if page in ["night","routes"] and g.panel.get_meta("map_phone",false):
		g.panel.set_meta("map_phone",false)
		g.show_page("mobile")
		return true
	if page=="report": return true
	if preload("res://ui/neighbourhood.gd").back(g): return true
	if page=="desk" and preload("res://ui/radio_deal.gd").back(g): return true
	if page=="desk" and preload("res://ui/handcraft.gd").close_book(g): return true
	if page=="desk" and g.panel.arg.begins_with("sort:") and g.panel.arg.count(":")==3:
		g.show_page("desk",g.panel.arg.rsplit(":",true,1)[0])
		return true
	if page=="desk" and g.panel.has_meta("desk_origin"):
		var source:Array=g.panel.get_meta("desk_origin")
		g.panel.remove_meta("desk_origin")
		if source[0]=="handbench": g.panel.clear()
		else: g.show_page(source[0],source[1])
		return true
	if page=="pack" and g.panel.get_meta("from_stock",false):
		g.panel.remove_meta("from_stock")
		if Stock.local_open(g.s) and g.s.level==1 and g.s.feet.x<=820:
			g.show_page("counter_stock")
			return true
	if page=="pack" and g.panel.get_meta("counter_return","")!="":
		var return_to:String=g.panel.get_meta("counter_return")
		g.panel.set_meta("counter_return","")
		var place:Dictionary=g.panel.get_meta("counter_speech",{})
		if g.panel.has_meta("counter_speech"): g.panel.remove_meta("counter_speech")
		if g.s.trade.serving and return_to==g.s.trade.visit_key():
			if not place.is_empty():
				g.panel.reopen_speech(place,g.show_page)
				return true
			g.panel._returning=g.panel.get_meta("counter_answered",false)
			g.show_page(g.panel.get_meta("counter_page","retail"),g.panel.get_meta("counter_arg",""))
			return true
	if page=="market" and g.panel.arg.begins_with("pickup:"):
		g.panel.set_meta("order_items",{})
		return g.panel.return_to_speaker(g.show_page)
	if page=="market" and g.panel.arg.begins_with("tags:"):
		g.show_page("market","counter")
		return true
	if page=="retail":
		g.panel.sale_ids.clear()
		g.panel.set_meta("sale_versions",{})
		return g.panel.return_to_speaker(g.show_page)
	if page=="phone" and g.panel.arg!="":
		g.show_page("phone")
		return true
	if page=="market" and g.panel.arg=="counter":
		g.panel.clear()
		return true
	if page=="shutter" and g.s.trade.serving:
		return g.panel.return_to_speaker(g.show_page)
	if page=="mail" and (g.panel.arg.begins_with("draft:") or g.panel.arg=="notices" or (g.panel.arg=="opening" and g.s.flow.stage=="trading")):
		g.show_page("mail")
		return true
	if page=="mail" and g.panel.arg.begins_with("letter:"):
		if g.panel.arg.ends_with(":reply"):
			g.show_page("mail",g.panel.arg.trim_suffix(":reply"))
			return true
		if g.panel.get_meta("letter_inbox",false): g.show_page("mail","inbox")
		else: g.show_page("mobile")
		return true
	if page=="mail" and g.panel.arg in ["water_cover","water_full","water_vic"]:
		g.show_page("mail","water")
		return true
	if page=="mail" and g.panel.arg=="water":
		g.show_page("mail","inbox" if g.panel.get_meta("letter_inbox",false) else "mobile")
		return true
	if page=="mail" and g.panel.arg=="" and (g.s.neighbours.letters(g.s) or g.s.water_book.available(g.s)):
		g.show_page("mail","inbox")
		return true
	if page=="local_stock":
		if order!="" and g.s.market.orders.has(order):
			g.show_page("market","counter:"+order)
			return true
		var source:String=g.panel.arg.get_slice(":",0)
		g.show_page(source if source!="" else "mobile",g.panel.arg.get_slice(":",1))
		return true
	if page in ["cart","supply_log"] and not g.panel.has_meta("facility_cart_back"):
		var via:Array=g.panel.get_meta("supply_origin",[])
		if via:
			g.show_page(via[0],via[1])
			return true
	if page=="supply" or page=="supply_log" and g.s.flow.stage=="trading" and g.s.flow.rank>=2:
		g.show_page("suppliers")
		return true
	if page=="cart":
		var origin:String=g.panel.get_meta("facility_cart_back","")
		if origin!="":
			g.show_page("facilities",origin)
			return true
		g.show_page("supply",str(g.panel.get_meta("catalog_page",0)))
		return true
	if page=="bulletin" and g.panel.get_meta("journal_phone",false):
		g.show_page("mobile")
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
	if op in ["coast","voyage"]: return true
	if page=="quay" or op=="quay":
		if page!="quay" or not p.visible or g.focus_lost or g.paused: return true
		if op=="back": return back(g)
		if op in ["pause","markers"]: return false
		if op=="quay" and param=="board" and p.card.at_boat(): g.show_page("pilot")
		elif op=="quay" and param=="changed": g.checkpoint()
		return true
	if page=="pilot" or op=="pilot":
		if page!="pilot" or not p.visible or g.focus_lost or g.paused: return true
		if op=="back": return back(g)
		if op!="pilot": return true
		var boat:Control=p.card
		if boat.origin!=s.coast.landing or not s.coast.launch_ready(s): return true
		if boat.origin=="" and g.world.nearby()!="pilot": return true
		if param=="hoist" and boat.can_hand_off():
			boat.transferred()
		elif param=="land" and boat.can_land() and s.coast.land(s,boat.origin,boat.destination()):
			if s.coast.landing!="": g.show_page("quay")
			else:
				p.clear()
				g.world.facing=-1
				g._sync(true)
			g.checkpoint()
		return true
	if page=="report" and op!="ack": return true
	if not preload("res://ui/business_access.gd").command(g,op,param): return true
	if preload("res://ui/neighbourhood.gd").act(g,op,param): return true
	match op:
		"filter_offer","filter_depart":
			if page!="night" or not p.visible or not s.Air.offered(s) or not preload("res://ui/business_access.gd").at_threshold(g): return true
			if not p.card or not p.card.has_method("ready_for") or not p.card.ready_for(op+"/"+param): return true
			if not preload("res://ui/business_access.gd").offered(p,op+"/"+param) or param!=str(d.day): return true
			if op=="filter_offer" and arg!="filter":
				g.show_page("night","filter")
			elif op=="filter_depart" and arg=="filter":
				error=s.enter("trail",d.day)
				if error!="": g.toast(error)
				else:
					g.notice.hide()
					done(g,"",true)
			return true
		"stall_ask","stall_trade","stall_lan","stall_case","stall_decide","stall_notice","stall_name","stall_price":
			if page!="stall_talk" or param!="" or not _at_stall(g): return true
			if not preload("res://ui/business_access.gd").offered(p,op): return true
			if op=="stall_ask" and arg=="": g.show_page("stall_talk","price")
			elif op=="stall_trade" and arg=="price": g.show_page("stall_talk","sailor")
			elif op=="stall_lan" and arg=="sailor": g.show_page("stall_talk","lan")
			elif op=="stall_case" and arg=="lan": g.show_page("stall_talk","crate")
			elif op=="stall_decide" and arg=="crate": done(g,f.do_step(s,"stall"))
			elif op=="stall_notice" and arg=="crate": g.show_page("stall_talk","notice")
			elif op=="stall_price" and arg=="notice": g.show_page("stall_talk","crate")
			elif op=="stall_name" and arg=="notice": done(g,f.do_step(s,"stall_name"))
			return true
		"desk":
			# 入口由二楼实物交给 interact。翻页只属于已经摊开的这本工位簿。
			if page!="desk" or g.paused or g.focus_lost: return true
			return false
		"industry","skills","build":
			# 电话只受理商号报价与来信。工位、陈设和现场工具各自有实体入口。
			if page in Handset.PAGES: return true
			return false
		"journal":
			if page=="bulletin":
				if g.paused or g.focus_lost or not Access.offered(p,op): return true
				p.set_meta("journal_source",arg)
			elif p.has_meta("journal_source"): p.remove_meta("journal_source")
			return false
		"phone_close":
			if p.has_meta("sourcing_order"): p.remove_meta("sourcing_order")
			if p.has_meta("facility_cart_back"): p.remove_meta("facility_cart_back")
			if page in preload("res://ui/handset.gd").PAGES: p.clear(); g.checkpoint()
			return true
		"trade_pack":
			var counter:bool=page in ["retail","dialog","more","talk"] or (page=="market" and arg.begins_with("pickup:"))
			if counter and s.trade.serving:
				p.set_meta("counter_arg",arg)
				p.set_meta("counter_page",page)
				p.set_meta("counter_speech",p.speech_position() if page in ["dialog","more","talk"] else {})
				p.set_meta("counter_answered",p._responses)
				if p._flow: p._preferred[page]=p._flow.focus
				p.set_meta("counter_return",s.trade.visit_key())
				g.show_page("pack","bag")
			return true
		"sell_group":
			if g.paused or g.focus_lost or not p.visible or page!="retail" or not s.trade.serving: return true
			var buyer:Dictionary=s.trade.current()
			var first_bell:bool=buyer.get("id","")=="first" and not s.harbor.lines.bells.has("apartment")
			var versions:Dictionary=p.get_meta("sale_versions",{})
			if p.sale_ids.any(func(id):return not versions.has(id)):
				g.toast("这件货没法交给客人，再挑一件吧。")
				return true
			var parcel:=PackedStringArray()
			for uid in p.sale_ids: parcel.append(s.inv.items.get(uid,{}).get("kind",""))
			var before:int=s.day.cash
			error=s.trade.sell_group(s,p.sale_ids,versions)
			if error=="":
				var paid:int=s.day.cash-before
				var desk=g.world.closeup.desk_view
				if desk and desk.visible and paid>0:
					desk.exchange(Array(parcel),paid,preload("res://ui/counter_props.gd").tender(paid,buyer.get("budget",paid)))
				p.sale_ids.clear()
				p.set_meta("sale_versions",{})
				g.audio.cue("coin")
				g._next_guest()
				var quote:=""
				if first_bell and s.harbor.lines.bells.has("apartment") and f.report.is_empty():
					quote="省得绕去旧街了。空罐我挂雨巷口，听见两声，照着敲，我给你放吊篮。"
				elif f.report.is_empty():
					quote=preload("res://shop/visitor_dialogue.gd").thanks(buyer)
				done(g,quote,false,buyer.name)
				return true
		"neighbour_gift","neighbour_sew","neighbour_leave": return preload("res://ui/neighbour_sale.gd").action(g,op)
		"goods","offer_water":
			if not s.trade.serving or s.trade.current().get("seller",false): return false
			p.sale_ids.clear()
			p.set_meta("sale_versions",{})
			if p._last_hit.is_finite() and not p.has_meta("prefer_rack"): p.set_meta("shelf_turn",true)
			g.show_page("retail")
			return true
		"mobile","bulletin":
			if not f.pocket("mobile") or op=="bulletin" and f.stage=="intro": return true
			if op=="bulletin": p.set_meta("journal_phone",false)
			if not g.paused: g.show_page(op)
			return true
		"phone":
			return param=="06" or not Growth.allows(s,"phone")
		"post":
			preload("res://ui/street_talk.gd").post_action(g,param)
			return true
		"waybill":
			var w=s.water_book
			if g.paused or g.focus_lost or not w.available(s) or not preload("res://ui/business_access.gd").offered(p,op+"/"+param): return true
			if param=="open":
				if page!="mobile" and not (page=="mail" and arg=="inbox"): return true
				p.set_meta("letter_inbox",page=="mail")
				var unread:bool=w.unread(s)
				w.open_letter(s)
				g.show_page("mail","water")
				if unread: g.checkpoint()
				return true
			if page!="mail": return true
			if param=="vic":
				if arg!="water" or not w.read_result: return true
				var fresh:bool=not w.remembered
				w.remembered=true
				g.show_page("mail","water_vic")
				if fresh: g.checkpoint()
				return true
			if param in ["check_full","check_cover"]:
				if arg=="water" and w.heard and not w.filed_on: g.show_page("mail","water_"+param.trim_prefix("check_"))
				return true
			if arg!=("water_"+param if param in ["full","cover"] else "water"): return true
			if w.reply(s,param):
				g.audio.cue("paper")
				g.show_page("mail","water")
				g.checkpoint()
			return true
		"draft_letter","send_letter":
			if page!="mail" or g.paused or g.focus_lost or not Stock.local_open(s): return true
			if not Access.offered(p,op+"/"+param) or not Access.allows(s,"mail",arg): return true
			var letter:="letter:"+param
			if arg==letter and op=="draft_letter" and s.neighbours.can_accept(s,param):
				g.show_page("mail",letter+":reply")
			elif arg==letter+":reply" and op=="send_letter" and s.neighbours.accept(s,param):
				s.changed()
				g._sync()
				g.show_page("mail",letter)
				g.checkpoint()
			return true
		"letter":
			if f.stage!="trading" or not (page=="mobile" or (page=="mail" and arg=="inbox")) or param not in s.neighbours.letters(s): return true
			p.set_meta("letter_inbox",page=="mail")
			var first:bool=s.neighbours.unread(s,param)
			if first:
				s.trade.clues["read:"+param]=d.day
				g._sync()
			g.show_page("mail","letter:"+param)
			if first: g.checkpoint()
			return true
		"page":
			to=param.get_slice(":",0)
			if not f.pocket("mobile"): return true
			if param=="mail:opening":
				if page!=("mail" if f.stage=="trading" else "mobile"): return true
				var first_read:bool=not f.flags.has("read_tip")
				if first_read:
					f.flags.read_tip=true
					g._sync()
				g.show_page("mail","opening")
				if first_read: g.checkpoint()
				return true
			if f.stage=="intro" and to!="mobile": return true
			if f.stage=="trading" and param in ["mail","mail:amos"]:
				if param=="mail" and (s.neighbours.letters(s) or s.water_book.available(s)):
					g.show_page("mail","inbox")
					return true
				if param=="mail:amos" and (page!="mail" or arg!="inbox"): return true
				var unread:bool=f.amos_unread(s)
				if unread: f.flags.read_shop_sms=true
				g.show_page("mail")
				if unread: g.checkpoint()
				return true
			if to=="mail" and param!="mail:notices": return true
			if to=="local_stock":
				p.set_meta("dock_stock",false)
				if not Stock.local_open(s) or page not in ["mobile","mail","phone","suppliers","cart"]: return true
				p.set_meta("local_item","")
				g.show_page(to,page+":"+arg)
				return true
			if to=="retreat":
				if page!="mobile" or g.paused or g.focus_lost or not s.away() or param!="retreat": return true
				p.set_meta("retreat_phone",true)
			if to=="bulletin" and page=="mobile": p.set_meta("journal_phone",true)
			if page=="supply" and to=="cart": p.set_meta("catalog_page",int(arg))
			if to in ["supply","suppliers","cart"] and (not Stock.local_open(s) or f.rank<2): return true
			if to in ["mail","shop_rank"] and f.stage!="trading": return true
			if to=="shop_rank" and (not Stock.local_open(s) or not Growth.allows(s,"upgrade")): return true
			if to=="supply_log" and not Handset.has_catalog(s): return true
			if to in Store.PAGES: g.show_page(to,param.get_slice(":",1) if ":" in param else "")
			return true
		"shop":
			if not Growth.allows(s,"facilities") or (param=="expand" and f.rank<2): return true
			if page in ["supply","supply_log","mobile","shop_rank","build"] and f.stage=="trading" and not s.away() and d.shop!="open":
				p.set_meta("facility_from",page)
				g.show_page("facilities",param)
			else: g.toast("歇业时可施工。")
			return true
		"clock":
			if s.facilities.at_bed(s,g.world.nearby()) and not s.away(): interact(g,"bed")
			else: g.toast(_objective(g))
			return true
		"wait","confirm": return true
		"browse":
			if page!="counter_stock" or not Stock.local_open(s) or s.level!=1 or s.feet.x>820: return true
			if param in s.inv.sale_locations() and (param in ["shelf","bag","kitchen"] or s.facilities.remote(s,param)):
				p.set_meta("from_stock",true)
				g.show_page("pack",param)
			return true
		"records":
			if page in Handset.PAGES or g.world.nearby()!="records": return true
			if d.shop=="open": g.toast("打烊再听。")
			elif s.away() and not s.records.near(s,s.harbor.area): g.toast("再走近些。")
			else:
				p.clear()
				g.record_desk.open()
			return true
		"lesson":
			if (param=="prints" and page=="supply_log") or (param in ["till","shelf"] and g.grip.committing==param and not p.visible and g.grip.applies(g,param)):
				var response:String=f.do_step(s,param)
				if f.flags.has(param): g.audio.cue("build")
				done(g,response)
			return true
		"ack":
			if page=="report" and f.ack(s):
				var thought:String=f.closing_thought(s)
				if thought!="": d.record(thought)
				done(g,thought)
			return true
		"close_early": return true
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
			if op!="collect_order" or not s.trade.serving or not p._responses or page not in ["dialog","more"]: return true
			if s.market.orders.has(current.pickup):
				p.set_meta("order_items",{})
				g.show_page("market","pickup:"+str(current.pickup)+":0:0")
			return true
		"order_source":
			var order_id:=param.trim_suffix(":alt")
			if page!="market" or arg.get_slice(":",0)!="counter" or not s.market.orders.has(order_id) or p.get_meta("order_row","")!=order_id: return true
			var link:=preload("res://ui/order_board.gd").source(p,s.market.orders[order_id],param.ends_with(":alt"))
			if not link.has("page"): return true
			p.set_meta("sourcing_order",order_id)
			p.set_meta("sourcing_catalog",link.page=="supply")
			p.set_meta("sourcing_kind",link.kind)
			if link.page=="supply":
				p.set_meta("supplier_index",-1)
				var rows:=Stock.STOCK.keys().filter(func(k):return Stock.allowed(s,k))
				g.show_page("supply",str(floori(rows.find(link.kind)/5.)))
			else:
				if link.page=="local_stock":
					p.set_meta("local_item","")
					p.set_meta("dock_stock",link.kind in Stock.DOCK_GOODS)
				g.show_page(link.page)
			return true
		"order_item","order_submit","order_decline":
			error=preload("res://ui/order_board.gd").act(g,op,param)
			if error!="":
				g.toast(error)
				if page=="market": g.show_page("market",arg)
			elif op=="order_item":
				g.show_page("market",arg)
				if arg.begins_with("tags:"): g.checkpoint()
			else:
				p.set_meta("order_items",{})
				g._next_guest()
				var goodbye:Dictionary=p.get_meta("pickup_reply",{})
				p.remove_meta("pickup_reply")
				done(g,goodbye.get("line",""),false,goodbye.get("who",""))
			return true
		"first_cash":
			if not g.focus_lost and not g.paused and p.visible and p.first_cash():
				g.show_page("dialog")
				g.audio.awning.speak(s,p,g.world.closeup.desk_view)
				g.checkpoint()
			return true
		"repeat_line":
			if s.trade.serving:
				g.show_page("more" if page=="more" and s.trade.current().id=="first" else "dialog")
				g.audio.awning.speak(s,p,g.world.closeup.desk_view)
			return true
		"no_stock":
			if s.trade.current().get("id")=="first" and s.trade.serving:
				s.trade.dismiss(d)
				g._next_guest()
				done(g,"那好，回头再来看看。",false,"老丁")
			return true
		"rain_answer":
			error=s.trade.answer_rain(d,int(param))
			if error=="":
				g.show_page("more")
				g.checkpoint()
				return true
		"worker_order":
			if page!="more" or not s.trade.serving or s.trade.current().get("id")!="dockworker" or not s.trade.worker_heard: return true
			if s.market.execute(s,"accept:worker")!="": return true
			s.trade.dismiss(d)
			g._next_guest()
			done(g,"好。下了工我来取。",false,"港口工人")
			return true
		"handover":
			g.beat_hud.confirm(param)
			return true
		"chain_cross","sewer_cross": return true
		"ride_crates":
			if not p.visible or page!="retreat" or arg!="crates" or param!="" or g.world.stair or g.paused or g.focus_lost: return true
			if not preload("res://ui/business_access.gd").offered(p,op): return true
			var reply:String=s.harbor.TrailRun.Crates.board(s,p.card.get_meta("truck_receipt",[]))
			if reply=="":
				done(g,"车门又合上了。")
				return true
			g.world.quiet=false
			done(g,reply,true)
			return true
		"board_home":
			if page=="retreat" and arg=="station" and not g.world.stair and s.harbor.TrailRun.at_stop(s):
				g.world.quiet=false
				done(g,s.harbor.TrailRun.cross(s,"road_stop","board"),true)
			return true
		"finish_at_door":
			if g.grip.committing=="exit" and not p.visible and g.grip.applies(g,"exit"):
				g.world.quiet=false
				done(g,s.finish(true),true)
			return true
		"return_now":
			if g.paused or g.focus_lost or param!="" or not Access.offered(p,"return_now"): return true
			if s.away() and f.stage=="trading" and page=="retreat" and arg=="":
				g.world.quiet=false
				done(g,s.finish(false),true)
			return true
		"redeem":
			if page!="shades": return true
			error=s.buy_back()
			if error=="": done(g,s.records.counter.shades_receipt(s)); return true
		"ask_print":
			if page!="mail" or arg!="opening" or param!="" or g.paused or g.focus_lost or not p.visible: return true
			if f.stage!="intro" or not f.flags.has_all(["mobile","read_tip"]) or s.water_book.asked_print: return true
			if not preload("res://ui/business_access.gd").offered(p,op): return true
			s.water_book.asked_print=true
		"draft_sms","sms":
			if page!="mail" or g.paused or g.focus_lost or d.day<2 or f.flags.has("reply") or param not in ["0","1","2"]: return true
			if not preload("res://ui/business_access.gd").offered(p,op+"/"+param): return true
			if op=="draft_sms":
				if arg=="": g.show_page("mail","draft:"+param)
				return true
			if arg!="draft:"+param: return true
			arg=""
			f.flags.reply=int(param)
			f.flags.asked_port=false
		"ask_port":
			if page!="mail" or arg!="" or not f.flags.has("reply") or Handset.has_port_message(f.flags): return true
			f.flags.asked_port=true
			d.record("阿莫斯 · 港口供货人 682-3017")
		"register_port":
			if page not in ["phone","mail"] or arg!="" or param!=Handset.PORT_NUMBER or s.away(): return true
			if page=="mail" and not Handset.has_port_message(f.flags): return true
			if not f.flags.has("port"): d.record("港口供货人已存入通讯录。")
			f.flags.port=true
			to="phone"
			arg=param
		"supplier":
			if page not in ["suppliers","phone"] or f.rank<2 or not Stock.local_open(s): return true
			if param!="all" and not param.is_valid_int(): return true
			var index:=-1 if param=="all" else int(param)
			if index>=Handset.SOURCES.size() or (index<0 and param!="all"): return true
			if index>=0 and not Stock.allowed(s,Handset.SOURCES.values()[index].front()): return true
			p.set_meta("supplier_index",index)
			g.show_page("supply")
			return true
		"dock_stock":
			if page=="local_stock" and Stock.local_open(s) and Stock.dock_stock(s) and preload("res://ui/business_access.gd").offered(p,op+"/"+param):
				p.set_meta("dock_stock",param=="next")
				p.set_meta("local_item","")
				g.show_page(page,arg)
			return true
		"local_buy":
			if page!="local_stock" or param.get_slice_count(":")!=3 or not preload("res://ui/business_access.gd").offered(p,op+"/"+param): return true
			var kind:=param.get_slice(":",0)
			error=Plan.buy_error(p,kind,true)
			var receipt:={}
			if error=="": error=Stock.local_buy(s,kind,int(param.get_slice(":",1)),int(param.get_slice(":",2)),receipt)
			if error=="":
				p.set_meta("local_item",kind)
				p.set_meta("local_uid",receipt.uid)
		"write_cart":
			if page not in ["supply","cart"] or g.paused or g.focus_lost or not Access.allows(s,page): return true
			if p.get_child_count()>0 and p.get_child(0) is Handset and p.get_child(0).apply_count():
				g.show_page(page,arg)
			return true
		"add_cart","remove_cart":
			if g.paused or g.focus_lost or not Stock.STOCK.has(param) or not Access.offered(p,op+"/"+param): return true
			if p.get_child_count()>0 and p.get_child(0) is Handset and p.get_child(0).writing_count(): return true
			var basket:Array=p.get_meta("cart",[])
			if op=="add_cart" and f.rank>=2 and page=="supply" and param not in basket:
				var why:String=Stock.add_error(s,basket,param)
				if why=="": why=Plan.buy_error(p,param,false)
				if why!="":
					g.toast(why)
					return true
				basket.append(param)
			elif op=="remove_cart" and page=="cart" and param in basket: basket=basket.filter(func(k):return k!=param)
			else: return true
			p.set_meta("cart",basket)
			if page=="cart":
				var kinds:={}
				for product in basket: kinds[product]=true
				arg=str(clampi(int(arg),0,maxi(0,ceili(kinds.size()/4.)-1)))
			g.show_page(page,arg)
			return true
		"checkout":
			if page!="cart" or g.paused or g.focus_lost or not Access.offered(p,"checkout/"+param): return true
			if p.get_child_count()>0 and p.get_child(0) is Handset and p.get_child(0).writing_count(): return true
			error=Stock.checkout(s,p.get_meta("cart",[]),int(param))
			if error=="":
				p.set_meta("cart",[])
				to="supply_log"
				arg="paid:"+str(int(param)+1)
		"receive","receive_stock":
			if page!="delivery": return true
			var window=p.get_node_or_null("DeliveryBox")
			if window: window.collect(g,param,op=="receive_stock")
			return true
		"review_upgrade","upgrade_shop","upgrade_pack":
			if page!="shop_rank" or g.paused or g.focus_lost or not Access.allows(s,"shop_rank"): return true
			if not Access.offered(p,op+"/"+param): return true
			if op=="review_upgrade":
				g.show_page("shop_rank",param)
				return true
			if arg!=op.trim_prefix("upgrade_")+":"+param: return true
			arg=""
			if op=="upgrade_shop":
				if str(f.rank)!=param: return true
				error=f.upgrade(s)
			else:
				if str(s.inv.bag_tier)!=param: return true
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
		if op=="upgrade_shop":
			if f.rank==2: g.toast("批发商送整箱，货放在一楼雨棚下。")
			elif f.rank==3: g.toast("后栈桥的船修好了。")
		g.audio.cue("paper" if op in ["ask_print","sms","ask_port","register_port"] else "coin")
		g.checkpoint()
	return true
