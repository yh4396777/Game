extends "res://tests/coastal.gd"
## 交出当前所选实物，对于其他渠道的约定会产生什么实际影响。
const Advice=preload("res://shop/transfer_advice.gd")

func _picture(label:String)->void:
	var dest:=OS.get_environment("FOG_HANDCRAFT_SCREEN")
	if dest=="" or not live: return
	for n in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dest.path_join("transfer-"+label+".png"))==OK,"实机截图")

func _mixed()->void:
	var water:String=s.inv.add("water","bag",70,"合格")
	s.inv.items[water].proof=2
	var dry:String=s.inv.add("screw","bag",40,"样货")
	var second:String=s.inv.add("screw","shelf",50,"样货")
	var low:String=s.inv.add("screw","shelf",10,"不合格")
	s.market.orders={"mixed":{"name":"工房","lines":[{"kind":"screw","qty":1,"min_q":40},{"kind":"water","qty":1,"min_q":1,"ml":750}]}}
	check(Advice.gaps(s,[dry,low,dry]).is_empty(),"替补足够，重复 UID 不多扣")
	var changes:=Advice.gaps(s,[dry,second,water])
	check(changes.size()==2 and "工房的螺丝还差 1 件" in changes and "工房的水还差 750 mL" in changes,"混单附加项和既有水量缺口")
	s.market.orders.mixed.lines[0].original=second
	check(Advice.gaps(s,[dry]).is_empty() and Advice.gaps(s,[second]).size()==1,"原件不可用同款顶替")
	s.market.orders={"a":{"name":"维修班","kind":"screw","qty":1,"min_q":40},"b":{"name":"工房","kind":"screw","qty":1,"min_q":50}}
	check(Advice.gaps(s,[dry])==PackedStringArray(["维修班的螺丝还差 1 件"]),"高规格原料不能同时顶两张单")
	check(Advice.gaps(s,[second])==PackedStringArray(["工房的螺丝还差 1 件"]),"低规格不能顶替工房要的货")
	var craft=preload("res://shop/handcraft.gd")
	check(craft._promised(s,s.inv.items[second]) and craft._promised(s,s.inv.items[dry]),"两张订单都能交时不能拿去做修理包")
	var new_id:String=s.inv.add("screw","shelf",41,"第二批")
	check(not craft._promised(s,s.inv.items[dry]) and craft._promised(s,s.inv.items[second]),"多一颗普通螺丝时只放行普通料")
	var keep:=preload("res://shop/production_flow.gd")._reserve(s,"kitchen",{"screw":1})
	check(keep.size()==2 and keep.has(second) and (keep.has(dry) or keep.has(new_id)),"机器也只保留两份合格料")
	s.market.orders.clear()

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	s=g.s
	g.panel.quiet_motion=true
	g.panel.instant=true
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags.sale_days=4
	s.flow.acknowledged=11
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.day.cash=2000
	s.level=1
	s.feet=Vector2(624,615)
	fresh(12)
	_mixed()
	s.market.partners.clerk={"source":"布料","count":0,"misses":0,"next":12}
	var o:Dictionary=s.market.partner_offer(s,"clerk")
	check(s.market.execute(s,"accept:"+o.id)=="","实接邮局两件雨衣")
	var first:String=s.inv.add("raincoat","bag",65,"夜探")
	s.inv.add("raincoat","bag",65,"夜探")
	var cargo:=[{"port":"R","uid":first}]
	var expected:Array=s.coast.quote(s,cargo)
	check(Advice.shipping(s,expected)==PackedStringArray(["发船后，雨巷邮局的雨衣还差 1 件"]),"两件无标记仍需留货")
	var spare:String=s.inv.add("raincoat","shelf",60,"补货")
	var cash:int=s.day.cash
	check(s.coast.sail(s,cargo,expected,s.day.day)!="" and s.day.cash==cash and s.inv.items.has(first),"报价后变动不发船")
	check(s.market.toggle_tag(s,o.id,first)=="","盖邮局戳")
	check(Advice.shipping(s,cargo)==PackedStringArray(["雨衣　清除订单标记"]),"三件余两件，只清标记")
	s.local_trade.progress.R=2
	s.local_trade.claimed.R=true
	g._sync(true)
	await process_frame
	g.show_page("coast","local")
	hit("voyage/sample:R")
	hit("voyage/send:R:"+first)
	check(shown("清除订单标记") and not shown("还差"),"送样前核对实物")
	s.inv.remove(spare)
	hit("voyage/deal:R")
	check(s.inv.items.has(first) and s.day.cash==cash and s.local_trade.remaining(s)==1,"撤去替补后不能继续用旧报价送样")
	check(s.market.toggle_tag(s,o.id,first)=="","去掉邮局戳")
	g.show_page("coast","sea")
	hit("voyage/load:R:0")
	hit("voyage/pick:R:"+first)
	hit("voyage/cargo")
	check(shown("雨巷邮局的雨衣还差 1 件"),"发船前显示无标记的真实缺口")
	await _picture("warning")
	s.inv.add("raincoat","shelf",60,"补货")
	hit("voyage/sign")
	check(s.inv.items.has(first) and not s.coast.voyage and s.day.cash==cash,"船单变更后不重复签收")
	g.queue_free()
	await process_frame
	print("Transfer advice ",checks," checks, ",errors," failed")
	quit(int(errors>0))
