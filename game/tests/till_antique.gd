extends "res://tests/till_view.gd"
const Antique=preload("res://shop/till_antique.gd")
const Session=preload("res://core/session.gd")
const ThemePrefs=preload("res://ui/theme.gd")

func _show_lot(s,index:int)->void:
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.acknowledged=8
	s.flow.flags={"mobile":true,"bag":true,"shelf":true,"till":true,"read_tip":true,"sale_days":3,"last_sale":8}
	s.day.day=9
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(509,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue.clear()
	s.trade.vendor=false
	s.trade.total=0
	s.bench.antique.seen=index
	s.bench.antique.last=index
	if index==4:
		s.skills.saw_lock=true
		check(s.skills.learn_pick(s)=="","从练习锁学会撬锁")
	Antique.add_visitor(s)
	check(s.trade.queue.is_empty(),"未摆放大镜不招旧货")
	Antique.take_loupe(s)
	Antique.add_visitor(s)
	Antique.add_visitor(s)
	check(s.trade.queue.size()==1,"重排一次只出现一名货主")
	var guest:=WalkIns._buyer(s,"tailor","cloth")
	WalkIns.Dialogue.prepare(guest,{},s.day.day,{},s.trade._catalog())
	s.trade.queue.append(guest)
	s.trade.buyers=s.trade.queue.size()
	check(s.trade.open(s.day,s.market.orders)=="","开门")
	s.market.opened(s)

func _copy(s):
	var dest:=Session.new()
	var good:bool=dest.restore(JSON.parse_string(JSON.stringify(s.dump())))
	check(good,"同版续玩 "+dest.restore_issue)
	return dest if good else s

func _stock()->void:
	for i in 4:
		var s=Session.new()
		s.new_game(91)
		_show_lot(s,i)
		check(s.trade.start_service()=="","接待")
		s.trade.greet(s)
		s=_copy(s)
		var row:=Antique.offer(s)
		check(row.kind==Antique.ORDER[i],"取这一件")
		var cash:int=s.day.cash
		check(Antique.reveal(s,row),"货主改价")
		check(Antique.settle(s,row,row.ask)!="bought" and s.day.cash==cash,"旧价不能提交")
		s=_copy(s)
		row=Antique.offer(s)
		check(row.raised,"读档保留改价")
		var refuse=_copy(s)
		var cut:int=row.minimum-1
		for amount in [0,-5,row.ask+1]:
			check(Antique.settle(s,row,amount)!="bought" and s.day.cash==cash and Antique.offer(s)==row,"不能用无效金额交货")
		var hand=_copy(s)
		check(Antique.settle(hand,row,row.ask-2)=="bought" and hand.day.cash==cash-row.ask+2,"按手写价收下，不限定旧档位")
		check(hand.trade.dismiss(hand.day)=="","手写价成交，送走货主")
		var resumed=_copy(hand)
		check(resumed!=hand and resumed.day.cash==hand.day.cash,"写入非预设价格后可读档")
		if cut<row.minimum:
			check(Antique.settle(refuse,row,cut)=="refused" and refuse.day.cash==cash,"压价过狠没有扣费")
		check(Antique.settle(s,row,row.ask)=="bought" and s.day.cash==cash-row.ask,"按价收下")
		check(Antique.settle(s,row,row.ask)!="bought" and s.day.cash==cash-row.ask,"重复输入无效")
		check(s.trade.dismiss(s.day)=="","货主离开")
		s=_copy(s)
		if i==0:
			check(s.bench.rack.size()==1 and s.bench.rack.values()[0].parts[row.fault].broken,"同一台收音机")
			continue
		var id:String=s.bench.antique.goods.keys()[0]
		s.trade.dismiss(s.day)
		var split=_copy(s)
		var received:=[]
		var quote:=Antique.work(split,id,true)
		check(Antique.restore_piece(split,quote,received)=="" and received.size()>=1,"拆开旧件")
		check(not split.bench.antique.goods.has(id) and not split.inv.items.has(id),"原件已拆")
		check(Antique.restore_piece(split,quote,received)!="","拆件不可重复")
		var mat:String=Antique.MATERIAL[row.kind]
		var spare:String=s.inv.add(mat,"bag",84,"手作台")
		check(spare!="","备料")
		quote=Antique.work(s,id,false)
		if not quote or not quote.part:
			check(false,"缺少材料 "+mat)
			continue
		var chosen:String=quote.part.id
		s.inv.items[chosen].q=31
		check(Antique.restore_piece(s,quote,[])!="","换料后不能按原单做")
		received.clear()
		var err:=Antique.restore_piece(s,Antique.work(s,id,false),received)
		check(err=="" and s.inv.items.has(id) and s.inv.items[id].kind==row.kind,"翻新仍是原件 "+err)
		check(not s.bench.antique.goods.has(id),"工位已腾出")
		_copy(s)
		var resale=_copy(s)
		resale.day.shop="fresh"
		resale.day.hour=8
		resale.trade.queue.clear()
		Antique.add_visitor(resale)
		check(resale.trade.queue.size()==1 and resale.trade.queue.front().id=="collector","主柜陈列引来收藏家")
		check(resale.trade.open(resale.day,resale.market.orders)=="" and resale.trade.start_service()=="","收藏家接洽")
		var before:int=resale.day.cash
		var sale:Dictionary=resale.trade.selection(resale.inv,[id])
		check(sale.error=="" and resale.trade.sell_group(resale,[id])=="","实际收款 "+sale.error)
		check(not resale.inv.items.has(id) and resale.day.cash==before+sale.price,"移交原件")
		var data:Dictionary=s.dump()
		data.bench.antique.erase("seen")
		check(not Session.new().restore(data),"缺少出货记录拒读")

func _rare_camera()->void:
	var s=Session.new()
	s.new_game(479)
	_show_lot(s,2)
	s.trade.start_service()
	while not Antique.offer(s).extra: s.draw_seed+=1
	var quote:=Antique.offer(s)
	check(Antique.settle(s,quote,quote.ask)=="bought","收下带底片的相机")
	s.trade.dismiss(s.day)
	s.trade.dismiss(s.day)
	var uid:String=s.bench.antique.goods.keys()[0]
	var results:=[]
	check(s.inv.add("lens","bag",70,"旧窗")!="","备好玻璃片")
	check(Antique.restore_piece(s,Antique.work(s,uid,false),results)=="" and results.size()==2,"冲洗旧照")
	check(s.inv.items[uid].kind=="plate_camera" and s.inv.items[results.back()].kind=="old_print","原机和旧照各有去处")
	_copy(s)

func _ui()->void:
	var s=g.s
	_show_lot(s,0)
	g._sync(true)
	g.world.markers=false
	_frames(100)
	click(g.world.closeup._pins.till)
	_frames(82)
	if not _standing("porter"): return
	await _capture("antique-01-visitor")
	key(KEY_1)
	_frames(35)
	check(g.panel.page=="antique","货主允许拿近看 "+g.panel.page)
	if g.panel.page!="antique": return
	var view=g.panel.antique
	await _capture("antique-02-receiver")
	var cash:int=s.day.cash
	var base:float=view.eye.size
	var dial:float=view.tuning
	click(view.CENTER,MOUSE_BUTTON_WHEEL_UP)
	check(view.eye.size<base and not view.power and view.tuning==dial,"滚轮拉近不拨开关、不动调频")
	key(KEY_MINUS)
	check(is_equal_approx(view.eye.size,base),"按键退回原距离")
	click(view._position("dial"),MOUSE_BUTTON_WHEEL_UP)
	check(view.tuning>dial and is_equal_approx(view.eye.size,base),"对准旋钮才调频")
	click(view._position("dial"),MOUSE_BUTTON_WHEEL_DOWN)
	click(view._position("power"))
	check(view.power,"拨开关")
	key(KEY_Q)
	await _capture("antique-03-plug")
	click(view._position("contact"))
	check(view.timed>0. and not view.row.raised,"插头松动，灯亮")
	click(view._position("contact"))
	check(view.row.raised and view.row.ask==89,"货主听见声音改价")
	key(KEY_E)
	click(view._buttons().quote.get_center())
	check(view.tag.writing and view.tag.value==89,"展开货签，不预报货主底价")
	check(not view._buttons().has("spin") and not view._buttons().has("bid1"),"没有转面动作条和零件价按钮")
	key(KEY_9)
	key(KEY_8)
	check(view.tag.value==98 and view.tag._error()!="" and s.day.cash==cash,"写得高过开价不付钱")
	click(view.tag.CASH.get_center())
	check(s.day.cash==cash and not s.bench.rack and view.tag.writing and view.tag.value==98,"错价触碰钞票不成交，也不丢草稿")
	click(view.tag.PAGE.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(view.tag.writing and view.tag.value==88 and s.day.cash==cash,"滚轮调价不交钱")
	await _capture("antique-04-bids")
	key(KEY_ESCAPE)
	check(not view.tag.writing and view.stage=="" and cash==s.day.cash,"撤销")
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and s.day.cash==cash,"放回柜台")
	if not _standing("porter"): return
	key(KEY_1)
	view=g.panel.antique
	if not view:
		check(false,"再次查看")
		return
	check(view.row.ask==89,"再进保留货主的新价")
	click(view._buttons().quote.get_center())
	check(view.tag.writing,"点击价签")
	if not view.tag.writing: return
	key(KEY_7)
	key(KEY_6)
	check(view.tag.value==76 and s.day.cash==cash,"直接输入 76，不能试探成交结果")
	await _capture("antique-05-pay")
	var button:Vector2=view.tag.CASH.get_center()
	_pointer(button,true)
	s.day.cash=cash+1
	_pointer(button,false)
	check(s.day.cash==cash+1 and s.bench.rack.is_empty(),"写下后现金变化，旧手势作废")
	s.day.cash=cash
	_pointer(button,true)
	view.interrupt()
	_pointer(button,false)
	check(s.day.cash==cash,"按下后失焦不扣")
	click(button)
	check(s.day.cash==cash-76 and s.bench.rack.size()==1 and not s.trade.serving,"交割一次")
	click(button)
	check(s.day.cash==cash-76 and s.bench.rack.size()==1,"连击不重复收")
	_frames(18)
	await _capture("antique-06-sold")

func _show_others(i:int)->void:
	g.command("new")
	g._apply_access({"instant":true,"large":true,"ink":true,"show_keys":false})
	var s=g.s
	_show_lot(s,i)
	g._sync(true)
	_frames(101)
	click(g.world.closeup._pins.till)
	_frames(86)
	if not _standing("porter"): return
	key(KEY_1)
	_frames(35)
	var view=g.panel.antique
	if not view:
		check(false,"再次看货 "+str(i))
		return
	await _capture("antique-1%d-front"%i)
	if i==4:
		var tool:Dictionary=s.carried("lockpick").duplicate(true)
		var cash:int=s.day.cash
		click(view._position("lock"))
		if not view.lock:
			check(false,"触摸箱锁")
			return
		await _capture("antique-14-lock")
		key(KEY_TAB)
		key(KEY_PLUS)
		check(not view.row.open and is_equal_approx(view.zoom,1.) and not view.tag.visible,"试锁时不挪到报价，不转机身")
		_pointer(view.CENTER,true)
		view._process(.3)
		view.interrupt()
		_pointer(view.CENTER,false)
		check(not view.row.open and not view.lock.pressure,"撬锁失焦")
		key(KEY_ESCAPE)
		check(not view.lock and not view.row.open and not view.back(),"松开工具锁仍在")
		click(view._position("lock"))
		click(view.CENTER+Vector2.UP.rotated(view.lock.seat)*193.)
		_pointer(view.CENTER,true)
		view._process(.81)
		_pointer(view.CENTER,false)
		check(view.row.open and s.day.cash==cash and s.carried("lockpick")==tool,"锁开不扣针，不自动付款")
		var current=_copy(s)
		check(Antique.offer(current).open,"读档认得开过的箱子")
		await _capture("antique-14-open")
	else:
		key(KEY_TAB)
		var first:String=view.hover
		key(KEY_SPACE)
		check(first in view.model.fittings and view.message!="","键盘选件动手")
		key(KEY_Q)
		var part:String=["","gears","film","seal"][i]
		click(view._position(part))
		check(view.message!="","点击背面部件 "+part)
		view._process(.44)
		await _capture("antique-1%d-back"%i)
	if i==2:
		var before:int=s.day.cash
		click(view._buttons().quote.get_center())
		await _capture("antique-12-ask-large")
		check(view.tag.writing and view.tag.value==view.row.ask,"照货主开价")
		key(KEY_ENTER)
		check(s.day.cash==before and view.tag.writing,"先核对金额")
		key(KEY_ENTER)
		_frames(12)
		if not s.bench.antique.goods:
			check(false,"柜台收进老相机")
			return
		var uid:String=s.bench.antique.goods.keys()[0]
		check(s.day.cash==before-Antique.ASKS[i],"相机按价收进")
		s.trade.dismiss(s.day)
		s.level=2
		var mat:String=s.inv.add("lens","bag",80,"公寓")
		g.show_page("desk","rack:0:"+uid)
		await _capture("antique-12-rack")
		hit("desk/rack:0:"+uid+":repair")
		await _capture("antique-12-repair")
		hit("desk_do/antique:"+uid)
		check(s.inv.items.has(uid) and not s.bench.antique.goods.has(uid) and not s.inv.items.has(mat),"翻新原件，实际扣料")
	else:
		click(view._buttons()["return"].get_center())
		click(view._buttons().leave.get_center())
		check(s.bench.antique.goods.is_empty() and s.day.cash==400,"退回不扣款")

func run()->void:
	_stock()
	_rare_camera()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	g.command("new")
	g._apply_access({"instant":true})
	await process_frame
	ThemePrefs.hints=false
	await _ui()
	for i in range(1,5):
		await _show_others(i)
	g.queue_free()
	await process_frame
	print("柜台旧物 ",checks," checks, ",errors," failed")
	quit(int(errors>0))
