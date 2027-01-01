extends "res://tests/coastal.gd"
## 同一只背包在下船前后不换货。柜台仅接触眼前的一件，拿现金才成交。
const Step=preload("res://tests/shop_gesture.gd")
const Keys=preload("res://ui/keymap.gd")
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Read=preload("res://ui/reading.gd")

func _tap(at:Vector2)->void:
	Step.mouse(g,at,true)
	Step.mouse(g,at,false)

func _drag(a:Vector2,b:Vector2)->void:
	Step.mouse(g,a,true)
	Step.move(g,b)
	Step.mouse(g,b,false)

func _pass(n:=20)->void:
	for i in n:
		if g.panel.page=="quay": g.panel.card.advance(.04)

func _check_type(scene,stamp:String)->void:
	var table=scene.trade
	var rows:=Read.speech(table._talk,T.px(T.SPEECH))
	for line in rows:
		check(T.story().get_string_size(line,0,-1,T.px(T.SPEECH)).x<=Band.WIDTH,stamp+" 不越出对白")
		check(not line[0] in "。！？；，」）",stamp+" 不把标点抛到下一行")
	var notes:=Read.rows(table._warning,Band.WIDTH,T.px(T.BODY))
	for line in notes: check(T.FONT.get_string_size(line,0,-1,T.px(T.BODY)).x<=Band.WIDTH,stamp+" 后果完整")
	var top:=Band.top(maxi(2,rows.size()+notes.size()))
	if table.quote:
		check(table.box("cash").end.y<top and table.box("return").end.y<top,stamp+" 钱货位置与对白不重叠")
		check(not table.box("cash").intersects(table.box("return")),stamp+" 钱货不混触")
	check(T.story().get_string_size(table.buyer,0,-1,T.px(T.TAB)).x<197,stamp+" 人名与对白不重叠")
	check(g.panel._choices.is_empty() and not g.panel.has_meta("voyage_draft"),stamp+" 无页签、无遥控操作")

func _check_scene(mode:String)->bool:
	start_sea(12,7,mode.begins_with("large"),mode.ends_with("ink"))
	g._apply_access({"show_keys":false,"quiet_motion":false,"large":mode.begins_with("large"),"ink":mode.ends_with("ink")})
	g.focus_lost=false
	g.world.markers=false
	var c=s.coast
	var uid:String=s.inv.add("wine","bag",69,"酒庄")
	var wrong:String=s.inv.add("bulb","bag",70,"店内")
	var spare:String=s.inv.add("wine","shelf",96,"店里")
	check(not uid.is_empty() and wrong!="" and spare!="","备好手边的货和店内同款")
	if not _visit("R"): return false
	var scene=g.panel.card
	var table=scene.trade
	check(not g.panel.show_keys and not g.world.markers,"关掉交互标记和按键")
	_pass(16)
	await shot(mode+"-shore")
	var aim:Vector2=scene._scale()*Shore.CUSTOMER.get_center()
	_tap(aim)
	_pass(33)
	check(scene.target==c.MEET and c.foot>c.BOARD and not table.visible,"远点人要先走到面前")
	g._background(true)
	_pass(60)
	g._background(false)
	check(scene.target<0. and not table.visible and not c.by_customer(s),"切窗停下，不替玩家继续走")
	snapshot("中途停步")
	_tap(scene._scale()*Shore.CUSTOMER.get_center())
	for i in 400:
		if table.visible: break
		scene.advance(.035)
		if i%15==0: check(not s.coast.voyage and s.day.cash==4000,"走路不卖货")
	if not table.visible: return false
	for i in 20:
		scene.advance(.025)
		var pt:Vector2=scene._scale()*Vector2(c.foot,Shore.FEET)
		var face:Vector2=scene._scale()*Vector2(Shore.BUYER,Shore.FEET-180.)
		check(pt.y<695. and pt.y>=655. and face.x>770. and face.x<1538.,mode+" 推镜两人不出框")
		if i==2 and mode=="normal": await shot(mode+"-push")
	check(table.items.has(uid) and table.items.has(wrong) and not table.items.has(spare),"只看袋内实物")
	check(table._tip=="" and not table.quote,"开口不预选报价")
	_check_type(scene,mode)
	await shot(mode+"-browse")
	var tray:Vector2=table.box("place").get_center()
	var source:Vector2=table.box(uid).get_center()
	var before:Dictionary=s.inv.dump().duplicate(true)
	_drag(source,Vector2(-180,877))
	check(not table.quote and not table.held and s.inv.dump()==before,"窗口外松手回原位")
	_drag(table.box(wrong).get_center(),tray)
	check(not table.quote and not table.held and "用不" in table._talk and s.inv.dump()==before,"买家会婉拒，原货不动")
	await shot(mode+"-decline")
	Step.mouse(g,source,true)
	Step.move(g,tray)
	_pass(5)
	check(table.held==uid and table._hover=="place","物件跟手")
	await shot(mode+"-hand")
	g._background(true)
	g._background(false)
	Step.mouse(g,tray,false)
	check(not table.quote and table.held=="" and s.inv.dump()==before,"失焦丢弃拖放，不撤货")
	_tap(source)
	check(table.held==uid and not table.quote,"点按拿起也能反悔")
	_tap(tray)
	if not table.quote: return false
	_pass()
	_check_type(scene,mode)
	await shot(mode+"-price")
	_tap(table.box("return").get_center())
	check(not table.quote and s.inv.dump()==before and s.day.cash==4000,"拿回原货")
	_drag(source,tray)
	_pass()
	if not table.quote: return false
	var cash:Vector2=table.box("cash").get_center()
	var price:Dictionary=table.quote.duplicate(true)
	_drag(cash,Vector2(87,52))
	check(s.day.cash==4000 and s.inv.dump()==before and table.quote==price,"按钱松在外面不成交")
	g._background(true)
	g.command("voyage/sign")
	g.command("quay/board")
	Step.mouse(g,cash,false)
	g._background(false)
	check(s.day.cash==4000 and not table.quote and not c.voyage,"中断不保留付款意图")
	s.inv.items[uid].personal=true
	check(s.trade.hold(s.inv,uid,"bar")=="","有来由的留货")
	_drag(source,tray)
	_pass()
	if not table.quote: return false
	check("留货" in table._warning and "自留" in table._warning and "收钱" in table.description(),"警示跟随决定")
	_check_type(scene,mode)
	await shot(mode+"-warning")
	check(c.sell(s,price)!="" and s.inv.items.has(uid),"留货变化作废前一张报价")
	cash=table.box("cash").get_center()
	var ready:Dictionary=table.quote.duplicate(true)
	_tap(cash)
	_tap(cash)
	_pass(30)
	check(c.voyage and s.day.cash==4000+ready.net and not s.inv.items.has(uid) and s.inv.items.has(spare),"亲手拿钱只成交一次")
	check(not c.voyage.gift and table.gifts.size()==1 and s.trade.held_for(uid)=="","连击钱不领取回礼")
	await shot(mode+"-gift")
	var present:String=table.gifts[0]
	_tap(table.box(present).get_center())
	_pass()
	check(c.voyage.gift.kind==present,"亲自拿回礼")
	snapshot("栈桥收钱和回礼")
	key(KEY_ESCAPE)
	_pass(40)
	check(not table.visible and c.by_customer(s),"退回买家面前")
	_tap(scene._scale()*Vector2(c.BOARD,666.))
	_pass(351)
	check(g.panel.page=="pilot","点击舱门走回原船")
	key(KEY_ESCAPE)
	check(g.panel.page=="quay" and c.landing=="R" and c.launch_ready(s),"从船上下来仍在苇湾")
	if not _visit(""): return false
	check(c.trips==1 and c.earned==ready.net and s.day.cash==4000+c.earned,"回家不再收第二笔")
	return true

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large-ink","ink","large"]:
		var ok:bool=await _check_scene(mode)
		check(ok,"完整码头交货路径 "+mode)
		if not ok: break
	await _farewell("Quay exchange")
