extends "res://tests/street_salvage.gd"
## 同一块篷布先看委托门槛，再经手势、撤回或带回和次日分料核对实物。
const Landed=preload("res://shop/landed_goods.gd")
const Sort=preload("res://shop/sorting.gd")

func _line(text:String) -> bool:
	for label in g.panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and text in label.text:
			check(label.get_minimum_size().y<=label.size.y+1 and label.get_line_count()==1,"完整单行 "+label.text)
			return true
	return false

func _visit(mode:String) -> void:
	g.command("new")
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"mobile":true,"bag":true,"read_tip":true,"sale_days":1,"last_sale":2}
	s.inv.opening_kit=false
	s.day.day=3
	s.day.cash=179
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=3
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	settle()
	key(KEY_P)
	press("page/shop_rank")
	check(not button("review_upgrade/pack:0") and not button("upgrade_pack/0") and _line("换包防潮") and _line("帆布背包"),"差一枚时可看防潮收益和价格")
	await shot("short-"+mode)
	s.day.cash=180
	g.command("upgrade_pack/0")
	check(s.inv.bag_tier==0 and s.day.receipts.is_empty(),"旧页面没有可买的报价，延迟输入不能扣款")
	press("back")
	check(g.panel.page=="mobile" and s.inv.bag_tier==0 and s.day.cash==180,"退回桌面不换包")
	press("page/shop_rank")
	var buy:=button("review_upgrade/pack:0")
	check(buy!=null and "180" in buy.text and "防潮" in buy.accessibility_description,"显示真价格并朗读效果")
	if not buy: return
	buy.grab_focus()
	await shot("price-"+mode)
	if mode=="normal": press("review_upgrade/pack:0")
	else: key(KEY_ENTER)
	check(s.day.cash==180 and root.gui_get_focus_owner()==button("back"),"仅看换包报价，默认取消")
	await shot("confirm-"+mode)
	key(KEY_ESCAPE)
	g.command("upgrade_pack/0")
	check(g.panel.page=="shop_rank" and s.day.cash==180 and s.inv.bag_tier==0,"收起报价，旧付款无效")
	press("review_upgrade/pack:0")
	if mode=="normal": press("upgrade_pack/0")
	else:
		key(KEY_RIGHT)
		key(KEY_ENTER)
	g.command("upgrade_pack/0")
	check(s.day.cash==0 and s.day.receipts.size()==1 and s.inv.bag_tier==1 and s.inv.limit()==35000,"重复操作只扣一笔 180 G")
	check(_line("防潮内衬"),"换包后能确认防潮")
	await shot("lined-"+mode)
	press("phone_close")
	check(not g.panel.visible,"收起手机")
	check(s.enter("trail")=="","沿街出发")
	var row:Dictionary=s.harbor.trail.current()
	place("shop",row.box,1)
	var stock:Array=s.inv.list_at(row.bin)
	check(stock.size()==1 and stock[0].kind=="cloth","铺门口的篷布")
	if stock.size()!=1: return
	var uid:String=stock[0].id
	s.inv.items[uid].q=60
	var original:Dictionary=s.inv.items[uid].duplicate(true)
	check(Landed.kept_quality(original)==54,"旧挎包折一成")
	for tier in range(1,5): check(Landed.kept_quality(original,tier)==60,"防潮持续到后续背包")
	var order:={"id":"cloth","name":"裁缝","kind":"cloth","min_q":60,"qty":1,"due":4}
	s.market.orders[order.id]=order
	key(KEY_E)
	check(on_item(row.bin) and _line("带回后 60 分") and _line("裁缝的订单"),"现场按真实品相判断能否交单")
	await shot("cloth-"+mode)
	s.market.orders.clear()
	use_key(true)
	settle(90)
	use_key(false)
	check(s.inv.items[uid].home==row.bin,"拆下后仍在途中")
	check_return(original)
	s.finish(true)
	check(s.inv.items[uid].q==60 and s.inv.items[uid].landed_from==row.bin and Landed.stock(s).size()==1,"过门后不掉分且可以分料")
	check(s.day.log.any(func(line):return "防潮内衬" in line) and not s.day.log.any(func(line):return "受潮" in line),"归来记录与实物一致")
	s.market.orders[order.id]=order
	check(s.market.order_short(s,"cloth").is_empty(),"实际能抵一件订单")
	s.market.orders.clear()
	check(s.close_day()=="","过夜")
	var saved:=Session.new()
	check(saved.restore(JSON.parse_string(JSON.stringify(s.dump()))) and saved.inv.bag_tier==1,"续玩保留防潮包 "+saved.restore_issue)
	var plan:=Sort.quote(saved,uid,"pack")
	check(plan.get("q")==60 and Sort.commit(saved,plan)=="" and saved.inv.count_kind("patch")==1,"原料按保住的品相制作布贴")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for mode in ["normal","large","ink"]: await _visit(mode)
	g.queue_free()
	await create_timer(.2).timeout
	print("Dry bag ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<60))
