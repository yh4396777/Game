extends "res://tests/neighbourhood.gd"
## 橱窗在开门那刻留下底片。只从柜台进，看原件、背面和取货记录，再用同一张收据核价。
const Tray=preload("res://ui/trace_desk.gd")
const ACTUAL:=Tray.PHOTO
const LETTER:=Vector2(1210,207)
const BILL:=Vector2(1203,466)
const CONFIRM:=Vector2(1213,774)
var tray:Tray
var book
var watch:=""
var other:=""
var style:=""

func joy(k:int)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=k
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func _open()->bool:
	if g.panel.visible: g.panel.clear()
	check(Gesture.open_book(g,KEY_N),"理货台拿出照片")
	if s.neighbours.visible_jobs(s)==["case"]:
		check(g.panel.arg=="case" and not choice("keep/case"),"只剩寻物一件时直接摊开照片")
	else:
		if not choice("keep/case"): return false
		hit("keep/case")
	if not g.panel.card or not g.panel.card.has_meta("trace_desk"): return false
	tray=g.panel.card.get_meta("trace_desk")
	check(g.panel.arg=="case" and tray.is_visible_in_tree(),"现场取出原照")
	check_no_serial("底片号码")
	return true

func fixture(sale:=true,still:=true,asked:=true)->bool:
	g.command("new")
	g.world.building.opening.stop()
	g._apply_access({"show_keys":false,"quiet_motion":still,"large":style=="large","ink":style=="ink"})
	s=g.s
	s.draw_seed=61
	s.flow.stage="trading"
	s.flow.flags.read_shop_sms=true
	s.flow.rank=4
	s.market.flags.shop_rank=4
	s.day.cash=186
	s.level=1
	s.feet=Vector2(524,615)
	fresh(3)
	watch=s.inv.add("watch","shelf",66,"旧街摊")
	check(s.display.place(s,watch,56,59,31,0)=="","摆好原表")
	for row in [["bird_neon",55,35],["crate",81,75],["receiver",14,75]]:
		var uid:String=s.inv.add(row[0],"shelf",58,"街坊")
		check(s.display.place(s,uid,row[1],row[2],30,0)=="","摆上"+row[0])
	book=s.neighbours.casebook
	book.expose(s)
	check(book.plate.uid==watch and book.plate.bird,"捕捉红鸟倒影")
	other=s.inv.add("watch","bag",72,"同款")
	if sale:
		var row:Dictionary=s.inv.items[watch]
		row.cost=21
		s.inv.remove(watch)
		s.market.sold(s,[row],{"name":"林女士","id":"clerk","story":true,"kind":"watch"},35,false)
	s.display.placements.clear()
	fresh(18)
	s.trade.clues["asked:case"]=18
	s.trade.clues["read:case"]=18
	if style=="large":
		s.trade.clues["asked:vitrine"]=14
		s.trade.clues["read:vitrine"]=14
	if asked: check(s.neighbours.accept(s,"case"),"接下委托")
	g._sync(true)
	check(_open(),"到照片桌")
	return g.panel.arg=="case" and tray!=null

func _sample(uid:String)->Vector2:
	return tray.slot(tray.options.find(uid)).get_center()

func _collect()->void:
	touch(LETTER)
	slide(ACTUAL,ACTUAL+Vector2(240,0))
	touch(BILL)
	check(book.evidence==7,"三条线索")

func _photo()->bool:
	if not fixture(): return false
	var cash:int=s.day.cash
	var stamp:Dictionary=book.plate.duplicate(true)
	check(book.active and book.evidence==0 and tray._action=="" and tray._aim=="","默认焦点不能替人看信或问价")
	g.command("solve/"+watch)
	g.command("trace/paper")
	g.command("clue/1")
	g.command("trace/commit")
	check(book.evidence==0 and not book.finished and s.day.cash==cash,"弃用旧命令")
	await shot(style+"-first")
	touch(ACTUAL)
	check(not tray.paper.back and book.evidence==0,"轻点不翻面")
	touch(ACTUAL,MOUSE_BUTTON_WHEEL_UP)
	check(tray.paper.near and not tray.paper.back,"近看底片")
	await shot(style+"-zoom")
	touch(ACTUAL,MOUSE_BUTTON_WHEEL_DOWN)
	slide(ACTUAL,ACTUAL+Vector2(46,0))
	check(not tray.paper.back and not book.evidence,"半途松手")
	mouse_at(ACTUAL,true)
	move_at(ACTUAL+Vector2(198,0))
	g._background(true)
	g._background(false)
	mouse_at(ACTUAL+Vector2(198,0),false)
	check(not tray.paper.back and not book.evidence and not tray.paper.held,"失焦不读背面")
	slide(ACTUAL,ACTUAL+Vector2(240,0))
	check(tray.paper.back and book.evidence==2,"侧拖翻面")
	touch(BILL)
	check(book.evidence==6 and not tray._can_offer(),"纸背和存根不代听证词")
	touch(LETTER)
	check(book.evidence==7 and tray._can_offer(),"不指定线索顺序")
	if not tray._can_offer(): return false
	check(book.plate==stamp and tray.options.size()==3,"橱窗清空后照片仍在")
	await shot(style+"-samples")
	slide(_sample(other),ACTUAL)
	check(not book.finished and not tray._quote and s.day.cash==cash and not s.inv.items.has(watch),"同款不同件")
	await shot(style+"-wrong")
	slide(_sample(watch),Vector2(101,854))
	check(not tray._quote and tray._taken=="","拖出放回")
	mouse_at(_sample(watch),true)
	move_at(Vector2(374,465))
	check(tray._taken!="" and tray._point==Vector2(374,465),"小照跟手")
	await shot(style+"-lift")
	key(KEY_ESCAPE)
	mouse_at(ACTUAL,false)
	check(tray._taken=="" and not tray._quote,"中断没收款")
	slide(_sample(watch),ACTUAL)
	check(tray._quote.get("cost",-1)==21 and not book.finished and "21 G" in tray._action and s.day.cash==cash,"比对不付款")
	await shot(style+"-cost")
	mouse_at(CONFIRM,true)
	g._background(true)
	g._background(false)
	mouse_at(CONFIRM,false)
	check(not tray._quote and s.day.cash==cash and not book.finished,"失焦清价，松手不兑付")
	slide(_sample(watch),ACTUAL)
	book.sale.cost=24
	touch(CONFIRM)
	check(tray._expired and s.day.cash==cash and not s.inv.items.has(watch),"旧报价失效")
	book.sale.cost=21
	key(KEY_ESCAPE)
	if style=="large": check(g.panel.page=="neighbours" and g.panel.arg=="vitrine","退回原来的橱窗委托")
	else: check(g.panel.page=="counter_stock","直接取照后退回柜台")
	check(_open(),"重访")
	check(book.evidence==7 and tray._quote.is_empty() and not tray.paper.back,"重访保留证据，没有旧报价")
	s.day.cash=15
	slide(_sample(watch),ACTUAL)
	touch(CONFIRM)
	check(s.day.cash==15 and "还差" in tray._remark and not book.finished,"钱不够，仍可放回")
	await shot(style+"-short")
	s.day.cash=cash
	slide(_sample(watch),ACTUAL)
	touch(CONFIRM)
	check(s.day.cash==cash+99 and s.inv.items.has(watch) and s.inv.items.has(other) and book.finished,"真金实付，找回原件")
	await shot(style+"-done")
	g.command("trace/commit")
	g.command("solve/"+watch)
	check(s.day.cash==cash+99 and book.sale.is_empty(),"钱和货只交一次")
	return true

func _notes()->void:
	if not fixture(false,true,false): return
	check(not book.active and tray._action=="接下寻物","未接前只留选择")
	await shot(style+"-offer")
	touch(CONFIRM)
	tray=g.panel.card.get_meta("trace_desk")
	check(book.active and book.evidence==0,"接以前不视作读过照片")
	_collect()
	s.inv.remove(watch)
	slide(_sample(watch),ACTUAL)
	check(int(tray._quote.get("fee",0))==35 and not tray._quote.buying,"找不到原件只结去向")
	await shot(style+"-receipt")
	var cash:int=s.day.cash
	key(KEY_ESCAPE)
	check(tray._quote.is_empty() and s.day.cash==cash,"撤下核对照")
	slide(_sample(watch),ACTUAL)
	touch(CONFIRM)
	check(book.finished and s.day.cash==cash+35 and not s.inv.items.has(watch),"只收去向的酬金，原件不凭空回来")
	g.panel.clear()
	s.day.day+=1
	s.display.place(s,other,25,28,63,90)
	book.expose(s)
	check(book.plate.uid==other and "case" not in s.neighbours.visible_jobs(s),"新底片不借用以前信上的邀请")

func _early()->void:
	if not fixture(): return
	for k in preload("res://shop/window_display.gd").KINDS:
		var src:=Tray.Print._source(k)
		check(src[1].has_area() and (k=="bird_neon" or src[0]!=null),"相纸原件来源 "+k)
	var cash:int=s.day.cash
	var state:Dictionary=book.dump()
	mouse_at(BILL,true)
	g._background(true)
	g._background(false)
	mouse_at(BILL,false)
	check(book.dump()==state,"失焦不能展开或查去向")
	touch(BILL)
	check(book.evidence==4 and tray._loose() and not tray._quote,"先拆小照")
	slide(_sample(watch),ACTUAL)
	check("信封" in tray._remark and not tray._quote and s.day.cash==cash,"尚缺见证")
	touch(LETTER)
	slide(_sample(watch),ACTUAL)
	check("笔迹" in tray._remark and not tray._quote and s.day.cash==cash,"尚未看到照片背后")
	slide(ACTUAL,ACTUAL+Vector2(218,0))
	check(book.evidence==7,"补齐背面")
	slide(_sample(watch),ACTUAL)
	mouse_at(CONFIRM,true)
	s.level=2
	mouse_at(CONFIRM,false)
	check(s.day.cash==cash and not book.finished,"离开柜台不能用旧签条")
	s.level=1
	g.panel.clear()
	check(_open() and tray._quote.is_empty(),"重进不带旧报价")
	g.panel.clear()
	s.day.day+=1
	s.inv.remove(other)
	if not _open(): return
	var first:=tray.options.duplicate()
	var replacement:String=s.inv.add("watch","bag",67,"旧街")
	slide(_sample(watch),ACTUAL)
	check(tray._expired and first!=book.samples(s) and s.inv.items.has(replacement) and not book.finished,"候选原物换过，旧照须重新核对")

func _motion_check()->void:
	if not fixture(false,false): return
	slide(ACTUAL,ACTUAL+Vector2(232,0))
	check(tray.paper._moving() and not book.evidence,"翻动中不能记成已核实")
	g._background(true)
	g._background(false)
	check(not tray.paper._moving() and not tray.paper.back and not book.evidence,"动画没落定就失焦，回原来那一面")
	slide(ACTUAL,ACTUAL+Vector2(242,0))
	await create_timer(.56).timeout
	check(tray.paper.back and book.evidence==2,"动画落稳后才认背面")

func _keys()->bool:
	if not fixture(false,true,false): return false
	check(not book.active and tray._action=="接下寻物","先问过人才能接")
	touch(CONFIRM)
	tray=g.panel.card.get_meta("trace_desk")
	check(book.active and not book.evidence,"先接下才对照")
	joy(JOY_BUTTON_Y)
	check(tray.paper.near,"手柄近看")
	key(KEY_Z)
	key(KEY_ENTER)
	check(book.evidence==2,"键盘翻面")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_A)
	check(book.evidence==7,"手柄看销货签")
	if not tray._can_offer(): return false
	for i in tray.options.find(watch)+1: joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_A)
	check(tray._taken!="","手柄取起")
	joy(JOY_BUTTON_B)
	check(not tray._quote and tray._taken=="","手柄放回")
	for i in tray.options.find(watch)+4: key(KEY_RIGHT)
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(tray._quote.get("fee",0)==120 and not tray._quote.buying,"键盘配对")
	if not tray._quote: return false
	var cash:int=s.day.cash
	for i in tray.options.size()-tray.options.find(watch): joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_A)
	check(s.day.cash==cash+120 and s.inv.items.has(watch) and book.finished,"手柄交件，留原物")
	return true

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for kind in ["plain","large","ink"]:
		style=kind
		if not await _photo(): break
		if not _keys(): break
		await _notes()
	await _early()
	await _motion_check()
	g.panel.clear()
	g.audio.end_run()
	await process_frame
	g.queue_free()
	g=null
	await process_frame
	if live:
		await RenderingServer.frame_post_draw
		await create_timer(.3).timeout
	print("玻璃上的倒影 ",checks," checks, ",errors," failed")
	quit(int(errors>0))
