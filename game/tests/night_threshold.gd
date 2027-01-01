extends "res://tests/trail_map.gd"
const Door=preload("res://ui/night_threshold.gd")
const Step=preload("res://tests/shop_gesture.gd")
const Keys=preload("res://ui/keymap.gd")
const Air=preload("res://raid/air.gd")

func _begin(mode:String,money:=100,spare:=false)->bool:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.sale_days=2
	s.flow.counter_book.night=3
	s.flow.acknowledged=4
	s.inv.opening_kit=false
	s.day.day=4
	s.day.hour=19
	s.day.shop="closed"
	s.day.pressure=3
	s.day.cash=money
	s.trade.memories.john={"asked":true,"kind":"grain_seed","wanted":"grain_seed"}
	s.harbor.rewards.append({"kind":"custom","q":93,"day":2})
	if spare: check(s.inv.add("spare_filter","bag",65,"手作台")!="","包里的换芯")
	s.level=1
	s.feet=Vector2(704,615)
	g.world.markers=false
	g._apply_access({"large":mode=="large","ink":mode=="ink","show_keys":false,"quiet_motion":mode=="large"})
	g._sync(true)
	g.show_page("night")
	g.command("depart/trail")
	g.command("filter_offer/4")
	g.command("claim")
	check(not g.panel.visible and not s.away() and s.harbor.rewards.size()==1,"站在柜台不能碰门边实物")
	if not Step.walk(g,"door"):
		check(false,"不用提示也不指定目标，实走到门前")
		return false
	key(Keys.key(KEY_E))
	var live:bool=g.panel.page=="night" and g.panel.card is Door
	check(live and g._use_held==0,"同一按键打开和放开")
	return live

func _drag(a:Vector2,b:Vector2)->void:
	Step.mouse(g,a,true)
	Step.move(g,b)
	Step.mouse(g,b,false)

func _exercise(mode:String)->void:
	if not _begin(mode): return
	var s=g.s
	var scene=g.panel.card
	var door:=Door.LEVER.get_center()
	var filter:=Door.SPARE.get_center()
	var mask:=Door.MASK.get_center()
	var bag:=Door.PACK.get_center()
	var away:=Vector2(436,766)
	var before:Dictionary=s.inv.dump()
	check(scene._hot=="" and not scene._reading and not scene._pressed,"无初始提示")
	check(scene.find_children("*","Label",true,false).is_empty(),"没有时间、说明与清单")
	for b in g.panel._choices:
		check(b.text=="" and b.accessibility_name!="" and scene._hit(b.get_rect().get_center())!="","判定落到实物上，名称交给读屏")
	await shot(mode+"-stand")
	Step.move(g,bag)
	check(scene._hot=="bag" and "在找" in scene._hint.bag,"缺货只跟着已听到的需求")
	await shot(mode+"-bag")
	Step.move(g,mask)
	check(scene._hot=="mask" and "1:45" in scene.accessibility_name,"摸到罐头才读当前刻度")
	await shot(mode+"-mask")
	Step.move(g,away)
	Step.button(g,KEY_T,true)
	check(scene._reading and s.inv.dump()==before,"长按看表，不装芯")
	g._background(true)
	Step.button(g,KEY_T,false)
	g._background(false)
	check(not scene._reading and scene._hot=="","中断收表")
	Step.mouse(g,door,true)
	Step.move(g,door+Vector2(0,67))
	check(scene._shift>.9 and not s.away(),"把手随手压下，松手前不出门")
	await shot(mode+"-turn")
	Step.move(g,away)
	Step.mouse(g,away,false)
	check(not s.away() and not scene._pressed and not scene._shift,"滑出把手原位弹回")
	Step.mouse(g,door,true)
	g._background(true)
	g.command("depart/trail")
	g._background(false)
	Step.mouse(g,door,false)
	check(not s.away() and s.day.cash==100 and not scene._pressed,"抓门中失焦无效")
	var spot:Vector2=scene._box.aid.get_center()
	click(spot)
	check(scene._supper and s.can_seek_aid() and s.inv.dump()==before,"饭盒拿到眼前，先看清后果")
	await shot(mode+"-meal")
	click(spot)
	check(not scene._supper and s.can_seek_aid(),"原地双击只放回，不丢当晚")
	click(spot)
	g._background(true)
	g._background(false)
	g.command("aid")
	check(not scene._supper and s.can_seek_aid() and s.inv.dump()==before,"切到后台不拿走留饭")
	Step.move(g,filter)
	await shot(mode+"-fee")
	Step.mouse(g,filter,true)
	Step.move(g,Vector2(1138,396))
	await shot(mode+"-carry")
	Step.mouse(g,away,false)
	check(not scene._paid and s.day.cash==100,"滤芯拖空不买")
	var left:Dictionary=scene._sill.duplicate()
	_drag(filter,mask)
	var chosen=g.panel.card
	check(chosen._paid and chosen!=scene and g.panel.arg=="filter" and s.day.cash==100,"试装好仍可拿回")
	check(chosen._sill==left and not chosen._box.has("aid") and not chosen._box.has("claim"),"试装时左台原物仍在，不能隔着手上的滤芯取走")
	await shot(mode+"-fit")
	Step.move(g,mask)
	check(chosen._hot=="mask","摸到面罩可以拿回滤芯")
	Step.button(g,KEY_T,true)
	await shot(mode+"-fit-read")
	Step.button(g,KEY_T,false)
	click(mask)
	check(g.panel.arg=="" and s.day.cash==100 and s.inv.dump()==before,"从口罩上拿回")
	click(filter)
	key(KEY_ESCAPE)
	check(g.panel.arg=="" and s.day.cash==100 and not s.away(),"返回不付钱")
	click(filter)
	s.day.cash-=1
	click(door)
	check(s.day.cash==99 and not s.away(),"口袋余额变化须重看")
	key(KEY_ESCAPE)
	click(bag)
	check(g.panel.page=="pack","摸到包展开原件")
	key(KEY_ESCAPE)
	check(g.panel.page=="night" and not s.away() and s.day.cash==99,"回到门边，旧钱数失效")
	if not g.panel.page=="night": return
	var box:Vector2=g.panel.card._box.claim.get_center()
	Step.mouse(g,box,true)
	s.harbor.rewards.front().q=96
	Step.mouse(g,box,false)
	check(s.harbor.rewards.size()==1 and s.inv.dump()==before,"过期的包裹不偷换")
	key(KEY_ESCAPE)
	key(KEY_E)
	click(box)
	check(s.harbor.rewards.is_empty() and s.inv.list_at("bag").any(func(i):return i.kind=="custom" and i.q==96),"重看后按原件取礼")
	if g.panel.page!="night": return
	click(filter)
	_drag(door,door+Vector2(0,55))
	check(s.away() and s.run.remaining==Air.BASE+Air.BONUS and s.day.cash==99-Air.FEE,"实物压下门把起行，一次付款")
	g.command("filter_depart/4")
	check(s.day.cash==99-Air.FEE,"连续输入只付一次")

func _faults()->void:
	if not _begin("normal",2): return
	click(Door.SPARE.get_center())
	var s=g.s
	check(g.panel.arg=="" and not s.away() and s.day.cash==2,"钱不够可照常出门")
	await shot("too-little")
	key(KEY_E)
	check(s.away() and s.run.remaining==Air.BASE and s.day.cash==2,"不买滤芯不扣钱")
	if not _begin("large",100,true): return
	s=g.s
	var piece:String=g.panel.card._pocket
	check(piece!="" and button("filter_offer/4")==null,"有可用件就不推销")
	Step.button(g,KEY_E,true)
	s.inv.items[piece].personal=true
	Step.button(g,KEY_E,false)
	check(not s.away() and s.inv.items.has(piece),"已经自留的芯不能用旧决定消耗")
	key(KEY_ESCAPE)
	key(KEY_E)
	check(button("filter_offer/4")!=null,"新决定按自留状态")
	check(Keys.rebind(KEY_E,KEY_G)=="","改绑开门")
	key(KEY_E)
	check(not s.away(),"旧按键不起作用")
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	check(g.panel.card._hot=="bag","方向键摸到背包")
	key(KEY_ENTER)
	check(g.panel.page=="pack","回车开包")
	key(KEY_ESCAPE)
	Step.button(g,KEY_G,true)
	g._background(true)
	g._background(false)
	Step.button(g,KEY_G,false)
	check(not s.away(),"改键失焦不出门")
	key(KEY_G)
	check(s.away() and s.inv.items.has(piece) and s.run.remaining==Air.BASE,"改键出门，自留原件")
	Keys.rebind(KEY_E,KEY_E)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for mode in ["normal","large","ink"]: await _exercise(mode)
	await _faults()
	g.queue_free()
	await create_timer(.25).timeout
	print("Threshold ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<110))
