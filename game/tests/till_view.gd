extends "res://tests/phone_016.gd"
## 只替换开门前的名单。问话、选货、收钱和交接都走店内正常路径。
const WalkIns=preload("res://shop/walk_ins.gd")
const SaleGrid=preload("res://ui/sale_grid.gd")
const Goods=preload("res://ui/till_goods.gd")

func _sizes()->void:
	for id in preload("res://core/content.gd").table("items"):
		var size:=Goods.size_for(id)
		check(Goods.CM.has(id) and size.x<=SaleGrid.TRAY.size.x and size.y<345,"实物在柜面内 "+id)
	check(is_equal_approx(Goods.size_for("plank").length(),66.*Goods.PX_CM),"斜放木板保留长度")
	for vessel in ["empty_bottle","empty_tall","empty_jug","bottle","flask"]:
		check(Goods.size_for("water@"+vessel)==Goods.size_for(vessel),"倒入水后外形不变 "+vessel)
	var previous:=0.
	for kind in ["water_small","water","water_large"]:
		var size:=Goods.size_for(kind)
		check(size.y>previous and size.y>size.x,"水瓶尺寸 "+kind)
		previous=size.y
	var mixed:=Goods.place([{"kind":"apple"},{"kind":"cup"},{"kind":"cloth"},{"kind":"kit"}],SaleGrid.TRAY)
	check(mixed.size()==4 and mixed[0].size.x<mixed[1].size.x and mixed[1].size.x<mixed[2].size.x and mixed[2].size.x<mixed[3].size.x,"苹果、杯子、叠布、修理包依次变宽")
	var kits:=Goods.place([{"kind":"kit"},{"kind":"kit"},{"kind":"kit"},{"kind":"kit"}],SaleGrid.TRAY)
	check(kits.size()==3 and kits[0].size==mixed[3].size and not kits[0].intersects(kits[1]),"多一件不缩小已有的三件")

func _frames(count:int)->void:
	for i in count: g.step(1./60.)

func _capture(label:String)->void:
	var leak:=preload("res://tests/visible_copy.gd").leak(g.overlay)
	check(leak.is_empty(),label+" 显示内部信息 "+leak)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../build/till-view/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,"截图 "+label)

func _standing(who:String)->bool:
	var t=g.s.trade
	var view=g.world.closeup.desk_view
	var present:bool=g.panel.page=="dialog" and t.serving and t.current().get("id")==who
	check(present,"轮到 "+who+"，当前页面 "+g.panel.page)
	check(is_instance_valid(view) and view.visible,"柜台第一人称 "+who)
	if not present or not is_instance_valid(view): return false
	check(view.waiting_count()==mini(2,t.queue.size()-1),"等候人数 "+who)
	check(g.panel.sale_ids.is_empty() and g.panel.get_meta("sale_versions",{}).is_empty(),"不沿用前一笔报价")
	for i in 12:
		if g.panel._responses and not g.panel._flow.reading: return true
		key(KEY_ENTER)
	check(false,"没有出现回应 "+who)
	return false

func _goods():
	key(KEY_1)
	_frames(24)
	var grid=root.gui_get_focus_owner()
	check(g.panel.page=="retail" and grid is SaleGrid,"选货获得键盘焦点")
	return grid if grid is SaleGrid else null

func _open_shop()->String:
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.acknowledged=3
	s.flow.flags={"mobile":true,"bag":true,"shelf":true,"till":true,"read_tip":true,"sale_days":2,"last_sale":3}
	s.day.day=4
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(509,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	var uid:String=s.inv.add("cloth","shelf",68,"晾衣巷公寓")
	for kind in ["apple","gloves","bread","screw","soap","cup","milk","juice","raincoat"]:
		s.inv.add(kind,"shelf",62,"旧街")
	s.trade.queue.clear()
	s.trade.vendor=false
	for pair in [["tailor","cloth"],["baker","apple"],["porter","gloves"]]:
		var guest:=WalkIns._buyer(s,pair[0],pair[1])
		if pair[0]=="baker": guest.food_or_drink=true
		WalkIns.Dialogue.prepare(guest,{},s.day.day,{},s.trade._catalog())
		s.trade.queue.append(guest)
	s.trade.buyers=s.trade.queue.size()
	check(uid!="" and s.trade.open(s.day,s.market.orders)=="","三位顾客开门")
	s.market.opened(s)
	g._sync(true)
	_frames(100)
	return uid

func _exercise()->void:
	var uid:=_open_shop()
	var s=g.s
	var t=s.trade
	var cash:int=s.day.cash
	var anchor:Vector2=s.feet
	g.world.markers=false
	click(g.world.closeup._pins.till)
	_frames(9)
	await _capture("01-transition")
	_frames(70)
	await _capture("02-queue")
	if not _standing("tailor"): return
	await _capture("03-replies")
	var grid=_goods()
	if not grid: return
	for i in grid._stock.size():
		key(KEY_RIGHT)
		if grid._cursor==uid: break
	key(KEY_SPACE)
	check(g.panel.sale_ids==[uid] and s.inv.items.has(uid) and s.day.cash==cash,"选布不收钱")
	await _capture("04-selection")
	key(KEY_BACKSPACE)
	check(g.panel.sale_ids.is_empty() and s.day.cash==cash and s.inv.items.has(uid),"键盘放回原件")
	key(KEY_SPACE)
	g._background(true)
	g.step(5.)
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(g.panel.page=="retail" and g.panel.sale_ids==[uid] and s.day.cash==cash,"失焦后仍是同一笔选货")
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and g.panel.sale_ids.is_empty() and s.inv.items.has(uid) and s.day.cash==cash,"撤单退回原回答")
	var visit:String=t.visit_key()
	key(KEY_ESCAPE)
	_frames(90)
	var desk=g.world.closeup.desk_view
	check(not t.serving and not g.panel.visible and (not is_instance_valid(desk) or not desk.visible),"取消离柜")
	check(t.visit_key()==visit and s.feet==anchor and t.served==1,"离柜不换人不挪脚")
	await _capture("05-away")
	g.world.markers=false
	g._apply_access({"show_keys":false,"instant":true,"large":true,"ink":true})
	click(g.world.closeup._pins.till)
	_frames(72)
	if not _standing("tailor"): return
	check(t.served==1 and t.visit_key()==visit,"重新接待不重记")
	await _capture("06-large-ink")
	grid=_goods()
	if not grid: return
	var point:Vector2=grid._clip.position+grid._grid_point(s.inv.items[uid])+Vector2.ONE*grid._grids.shelf.step*.5-Vector2(0,grid._scroll)
	click(point)
	click(point,MOUSE_BUTTON_RIGHT)
	check(g.panel.sale_ids.is_empty() and s.day.cash==cash,"右键撤下实物")
	click(point)
	var total:int=grid._quote.price
	check(g.panel.sale_ids==[uid] and total>0,"重选同一块布")
	await _capture("07-sale-large-ink")
	click(grid._tray[0].get_center())
	check(g.panel.sale_ids.is_empty() and s.inv.items.has(uid) and s.day.cash==cash,"台面点回原件不入账")
	click(point)
	var till:=SaleGrid.KEYS.get_center()
	_pointer(till,true)
	_pointer(till+Vector2(0,184),false)
	check(g.panel.page=="retail" and g.panel.sale_ids==[uid] and s.day.cash==cash,"滑出收银键取消")
	_pointer(till,true)
	grid.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_pointer(till,false)
	check(g.panel.page=="retail" and g.panel.sale_ids==[uid] and s.day.cash==cash,"收银中断不成交")
	_pointer(till,true)
	await _capture("07-pressed")
	_pointer(till,false)
	check(s.day.cash==cash+total and not s.inv.items.has(uid),"鼠标确认时成交")
	g.command("sell_group")
	check(not t.serving and t.served==1 and t.queue.size()==2,"成交后不立刻接下一位")
	check(s.day.cash==cash+total and not s.inv.items.has(uid) and t.received==total,"一次收款交一件货")
	_frames(20)
	key(KEY_ENTER)
	click(till)
	check(not t.serving and t.queue.size()==2 and t.served==1,"上一笔的回车和点击不跨人")
	check(desk._paid==total,"交接时机窗显示实际入账")
	await _capture("08-departure")
	_frames(60)
	await _capture("09-approach")
	_frames(180)
	if not _standing("baker"): return
	check(desk._paid==0,"下一位站好时机窗清为空白")
	await _capture("10-second")
	grid=_goods()
	if not grid: return
	for kind in ["apple","bread","milk"]:
		for item in grid._stock:
			if item.kind==kind:
				grid._click(item.id,false)
				break
	check(grid._tray.size()==3 and s.day.cash==cash+total,"苹果、面包和瓶装饮品同台核对")
	await _capture("10-mixed")
	key(KEY_ESCAPE)
	key(KEY_SPACE)
	check(not t.serving,"键盘送客")
	g.command("dismiss")
	check(not t.serving and t.served==2 and t.queue.size()==1,"送客只出队一次")
	_frames(260)
	if not _standing("porter"): return
	await _capture("11-last")
	key(KEY_SPACE)
	_frames(260)
	check(g.panel.page=="report" and t.queue.is_empty() and t.served==3,"最后一位离开后打烊")
	check(s.feet==anchor and s.day.cash==cash+total and t.received==total,"全程未挪脚，账款只收一次")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	g.command("new")
	g._apply_access({"instant":true})
	await process_frame
	_sizes()
	await _exercise()
	g.queue_free()
	await process_frame
	print("Till view · ",checks," checks, ",errors," failed")
	quit(int(errors>0))
