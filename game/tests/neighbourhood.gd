extends SceneTree
const Gesture=preload("res://tests/shop_gesture.gd")
const Band=preload("res://ui/dialogue_band.gd")
const T=preload("res://ui/theme.gd")
const Game=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const Device=preload("res://shop/device.gd")
var errors:=0
var checks:=0
var g
var s
var live:=false

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func check_no_serial(label:String)->void:
	var serial:=RegEx.create_from_string(r"(?:P|R)\d{5,}")
	for node in g.panel.card.find_children("*","Control",true,false):
		var text:String=node.accessibility_name
		if node is Label or node is Button: text+=" "+node.text
		if serial.search(text):
			check(false,label+" exposed internal number")
			return
	check(true,label+" clean copy")

func shot(name:String)->void:
	preload("res://tests/visible_copy.gd").review(root,name,check)
	if not live: return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+name+".png")

func book_large(tab:String)->void:
	g.panel.large_type=true
	g.show_page("neighbours",tab)
	await process_frame
	var paragraphs:Array=g.panel.card.find_children("*","Label",true,false).filter(func(label):return label.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART)
	check(paragraphs.size()==2 and paragraphs[0].get_rect().end.y<paragraphs[1].position.y and paragraphs[1].get_rect().end.y<616,"large commission letter and fees fit "+tab)
	await shot("large-"+tab)
	g.panel.large_type=false
	g.show_page("neighbours",tab)

func key(code:Key)->void:
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=state
		root.push_input(e,true)

func choice(cmd:String)->Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree(): return b
	return null

func named(cmd:String,sender:String)->bool:
	var b:=choice(cmd)
	return b!=null and not b.disabled and sender in (b.text+" "+b.accessibility_name)

func hit(cmd:String)->void:
	var b:=choice(cmd)
	if not b or b.disabled:
		check(false,"button "+cmd+" in "+g.panel.page+" "+g.panel.arg)
		return
	var pos:=b.get_global_rect().get_center()
	for state in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=state
		e.position=pos
		e.global_position=pos
		root.push_input(e,true)

func enter(cmd:String)->void:
	var target:=choice(cmd)
	for i in g.panel._choices.size()+1:
		if target and root.gui_get_focus_owner()==target:
			key(KEY_ENTER)
			return
		key(KEY_DOWN)
	check(false,"keyboard cannot reach "+cmd+" from "+g.panel.page)

func snapshot(msg:String):
	var store=Save.new("neighbours_"+str(Time.get_ticks_usec()))
	var data:Dictionary=g._snapshot()
	check(store.save(data),"save "+msg)
	var clone=Session.new()
	check(clone.restore(store.load_latest()),"load "+msg)
	check(clone.day.cash==s.day.cash and clone.display.placements.size()==s.display.placements.size() and clone.neighbours.theatre.uid==s.neighbours.theatre.uid and clone.foley.master.size()==s.foley.master.size(),"identity "+msg)
	check(clone.neighbours.pending_letter(clone)==s.neighbours.pending_letter(s) and clone.neighbours.visible_jobs(clone)==s.neighbours.visible_jobs(s),"mail and unlocked pages survive reload "+msg)
	return clone

func fresh(date:int)->void:
	s.day.day=date
	s.day.hour=7
	s.day.shop="fresh"
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.bench.morning(s)
	s.neighbours.morning(s)

func visits()->void:
	var shop=Session.new()
	shop.new_game(61)
	shop.flow.stage="trading"
	shop.day.day=4
	shop.trade.level=1
	shop.flow.flags.sale_days=2
	var n=shop.neighbours
	check(n._next_job(shop)=="","store growth alone can't introduce a stranger's private request")
	shop.trade.clues["met:foley"]=4
	check(n._next_job(shop)=="","never ask on introduction day")
	shop.trade.clues["met:foley"]=2
	var guest:={"id":"tailor","priority":6,"kind":"cloth","seller":false,"story":false,"budget":50}
	var regular:={"id":"bar","priority":5,"kind":"wine","seller":false,"story":false,"regular":true,"budget":225}
	var pickup:={"id":"pickup-test","priority":2,"kind":"cup","pickup":"test","seller":false,"story":true,"budget":100}
	shop.trade.queue=[pickup,regular,guest]
	n._visits(shop)
	check(n.visit_day==0,"don't take a sale slot in an empty shop")
	var uid:String=shop.inv.add("cup","shelf",57,"旧街")
	shop.trade._holds[uid]="bar"
	n._visits(shop)
	check(n.visit_day==0,"never replace reservations")
	shop.trade._holds.clear()
	shop.flow.flags.sale_days=1
	n._visits(shop)
	check(n.visit_day==0,"calendar alone cannot trigger a commission")
	shop.flow.flags.sale_days=2
	n._visits(shop)
	check(shop.trade.queue[0]==pickup and shop.trade.queue[1].get("keepsake","")=="foley" and shop.trade.queue[2]==guest,"replace an unmatched regular, keep booked and ordinary buyers")
	shop.prepare_counter()
	check(shop.trade.queue.any(func(row):return row.get("local_pick",false) and row.kind=="cup"),"buyer for actual stock survives commission")

func no_letter_before_meeting()->void:
	var n=s.neighbours
	check(not n.has_invitation(s) and not n.accept(s,"foley"),"undisclosed commissions cannot open from a new calendar day")
	check(s.trade.queue.any(func(v):return v.get("keepsake")=="foley"),"a visit is planned for an established shop")
	var skipped=Session.new()
	check(skipped.restore(s.dump()),"restore before first visit")
	skipped.display.light=45
	skipped.foley.layout[0][0]+=1
	for job in ["foley","vitrine"]:
		check(not skipped.neighbours.can_use(skipped,job) and not skipped.neighbours.can_accept(skipped,job) and job not in skipped.neighbours.visible_jobs(skipped),"props do not replace an actual invitation "+job)
	skipped.trade.queue=skipped.trade.queue.filter(func(v):return v.get("keepsake")=="foley")
	check(skipped.trade.open(skipped.day)=="" and skipped.trade.early_close(skipped.day)=="","close before greeting Xiaoman")
	check(skipped.neighbours.pending_letter(skipped)=="" and not skipped.trade.clues.has("asked:foley"),"no message from a visitor the player never spoke to")
	key(KEY_P)
	check(g.panel.page=="mobile" and not choice("letter/foley"),"a planned visit is private")
	g.command("letter/foley")
	check(g.panel.page=="mobile" and not s.trade.clues.has("read:foley"),"cannot open a nonexistent letter")
	key(KEY_ESCAPE)

func deferred_sound()->void:
	var n=s.neighbours
	s.trade.clues["asked:foley"]=s.day.day
	key(KEY_P)
	hit("letter/foley")
	var upstairs:Vector2=s.feet
	check(not n.can_accept(s,"foley") and not n.has_invitation(s) and not choice("try_shutter") and not choice("draft_letter/foley"),"未试听只读来信")
	for old in ["neighbours/foley","try_shutter","studio/foley","send_letter/foley"]:
		g.command(old)
		check(g.panel.page=="mail" and g.world.goal=="" and s.feet==upstairs and not n.tried(s),"手机不能拉闸或代走 "+old)
	await shot("before-trial")
	var cash:int=s.day.cash
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	g.world.markers=false
	g.panel.show_keys=false
	g.panel.quiet_motion=false
	check(not g.panel.visible and Gesture.walk(g,"shutter_pull"),"从楼上下楼，自行走到卷闸拉环")
	for i in 70: g.step(1./60.)
	check(s.level==1 and g.world.nearby()=="shutter_pull","拉环和旁边翻牌分开")
	await shot("door-chain")
	key(KEY_E)
	key(KEY_ESCAPE)
	check(not n.tried(s) and not g.panel.visible and g.grip.held=="","试拉可以取消")
	Gesture.button(g,KEY_E,true)
	for i in 20: g.step(1./60.)
	g._background(true)
	Gesture.button(g,KEY_E,false)
	g._background(false)
	check(g.paused and g.panel.page=="pause","离开现场恢复后保留暂停，避免误拉")
	key(KEY_ESCAPE)
	check(not n.tried(s) and g.grip.held=="","失焦松手不能当成功")
	for i in 5: g.step(1./60.)
	var at:Vector2=g.grip.anchor
	for move in [Vector2.UP*118.,Vector2.DOWN*46.,Vector2(98,108)]:
		Gesture.mouse(g,at,true)
		check(g.grip.held=="shutter_pull","鼠标抓住的是拉环")
		Gesture.move(g,at+move)
		Gesture.mouse(g,at+move,false)
		check(not n.tried(s) and s.day.shop!="open" and g.world.goal=="","反拉、没拉足、手偏离都能放开")
	Gesture.mouse(g,at,true)
	for step in 15:
		Gesture.move(g,at+Vector2.DOWN*(94.*(step+1.)/15.))
		g.step(1./60.)
	var chain=g.world.closeup.chain
	check(chain.hand_error<1.2 and chain.pull>=.99,"手掌落在铜环上，误差 %.2f 像素"%chain.hand_error)
	check(g.grip.held=="shutter_pull" and g.world.hand_pull>=.99 and not n.tried(s),"松手前只见卷闸跟手")
	await shot("pull-chain")
	Gesture.mouse(g,at+Vector2.DOWN*94.,false)
	Gesture.mouse(g,at+Vector2.DOWN*94.,false)
	check(not g.panel.visible and n.tried(s) and not s.foley.accepted and not g.world.places.has("shutter_pull") and s.day.cash==cash and s.day.shop!="open","试听后仍在门口，没开张、没接活、没扣钱")
	g.step(1./60.)
	check(chain.pull>=.96,"松开从实际高度开始回落")
	for i in 38: g.step(1./60.)
	check(chain.pull>.35 and chain.pull<.9,"卷闸在两次响声之间回落")
	await shot("chain-falling")
	for i in 55: g.step(1./60.)
	check(is_zero_approx(chain.pull) and is_zero_approx(chain.sway),"撞框后停稳")
	await shot("chain-rest")
	g.panel.quiet_motion=true
	chain.drop(true)
	g.step(1./60.)
	check(is_zero_approx(chain.pull) and is_zero_approx(chain.sway),"减弱动效保留静止的链子")
	chain.reset()
	var clone=snapshot("heard but not promised")
	check(clone.neighbours.can_accept(clone,"foley") and not clone.neighbours.try_sound(clone) and not clone.foley.accepted,"audition survives, no automatic acceptance")
	key(KEY_P)
	hit("page/mail")
	hit("letter/foley")
	check(choice("draft_letter/foley")!=null and not choice("studio/foley"),"重读才见回信，不能遥控唱机")
	await shot("after-trial")
	enter("draft_letter/foley")
	check(g.panel.arg=="letter:foley:reply" and choice("send_letter/foley")!=null and not s.foley.accepted,"草稿不做承诺")
	await shot("draft-foley")
	key(KEY_ESCAPE)
	check(g.panel.arg=="letter:foley","撤回原信")
	key(KEY_ESCAPE)
	check(g.panel.arg=="inbox","reopened message keeps inbox origin")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile" and not s.foley.accepted,"leaving the terms does not take the job")
	key(KEY_ESCAPE)
	for key_name in ["asked:foley","read:foley","trial:foley"]: s.trade.clues.erase(key_name)

func first_letter()->void:
	var n=s.neighbours
	s.trade.clues["asked:vitrine"]=2
	for field in ["foley","parcel","neighbours","display"]:
		var incomplete:Dictionary=s.dump()
		incomplete.erase(field)
		check(not Session.new().restore(incomplete),"reject missing neighbourhood state "+field)
		incomplete[field]={}
		check(not Session.new().restore(incomplete),"reject empty neighbourhood state "+field)
	for field in ["casebook","theatre"]:
		var incomplete:Dictionary=s.dump()
		incomplete.neighbours[field]={}
		check(not Session.new().restore(incomplete),"reject empty project "+field)
	var restored=Session.new()
	check(restored.restore(s.dump()) and restored.neighbours.pending_letter(restored)=="vitrine","a current save preserves unread mail")
	check(n.pending_letter(s)=="vitrine" and not n.has_invitation(s) and not n.can_accept(s,"vitrine"),"unread visit is not an unlocked job")
	key(KEY_P)
	check(named("letter/vitrine","电车售票员"),"the phone identifies the sender before reading")
	await shot("pending-vitrine")
	hit("page/shop_rank")
	check(g.panel.page=="shop_rank" and not choice("page/management") and not choice("neighbours"),"店铺不代开柜台托付单")
	g.command("neighbours")
	g.command("page/management")
	check(g.panel.page=="shop_rank" and g.world.goal=="","旧命令也不能绕过未读来信")
	key(KEY_ESCAPE)
	g.command("neighbours/vitrine")
	g.command("page/mail:letter:vitrine")
	check(g.panel.page=="mobile" and n.pending_letter(s)=="vitrine","direct job command cannot bypass reading")
	snapshot("unread visit")
	hit("letter/vitrine")
	check(g.panel.page=="mail" and g.panel.arg=="letter:vitrine" and s.trade.clues.has("read:vitrine"),"opening the letter marks it read")
	check(n.pending_letter(s)=="" and n.has_invitation(s) and not s.display.accepted,"reading unlocks review without accepting")
	await shot("letter-vitrine")
	enter("draft_letter/vitrine")
	check(g.panel.page=="mail" and g.panel.arg=="letter:vitrine:reply" and root.gui_get_focus_owner()==choice("back"),"回信草稿先落在撤回")
	await shot("draft-vitrine")
	key(KEY_ESCAPE)
	g.command("send_letter/vitrine")
	check(g.panel.page=="mail" and g.panel.arg=="letter:vitrine" and not s.display.accepted,"撤稿返回本信，过期点击无效")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","direct notification returns to the phone")
	snapshot("read visit")
	key(KEY_ESCAPE)
	check(Gesture.walk(g,"till"),"从闸门自己走回理货台")
	key(KEY_E)
	var tools=g.panel.counter_tools
	check(g.panel.page=="counter_stock" and tools and tools._spots.has("notes"),"理货台实物托付单")
	await shot("counter-notes")
	if tools and tools._spots.has("notes"):
		var at:Vector2=tools._spots.notes.get_center()
		Gesture.mouse(g,at,true)
		Gesture.move(g,Vector2(22,44))
		Gesture.mouse(g,Vector2(22,44),false)
		check(g.panel.page=="counter_stock" and not s.display.accepted,"托付单拖出松手不翻开")
		Gesture.mouse(g,at,true)
		Gesture.mouse(g,at,false)
	check(g.panel.page=="neighbours" and g.panel.arg=="vitrine","鼠标在柜台翻回售票员的两张画")
	key(KEY_ESCAPE)
	check(g.panel.page=="counter_stock" and not s.display.accepted,"合上单子留在柜台")
	key(KEY_N)
	check(g.panel.page=="neighbours" and g.panel.arg=="vitrine","键盘重新翻开同一张托付单")
	g.world.markers=true
	g.panel.show_keys=true

func read_visit()->void:
	for i in 12:
		if g.panel._responses and (not g.panel._flow or not g.panel._flow.reading): return
		key(KEY_ENTER)
	check(false,"visitor has not reached a choice")

func recording_letter()->void:
	var n=s.neighbours
	check(n.pending_letter(s)=="foley" and "foley" not in n.visible_jobs(s),"spoken acceptance alone does not unlock the recording desk")
	check(not g.panel.visible and s.flow.unread(s),"unread message does not open a panel on its own")
	var clone=snapshot("accepted before reading")
	check(clone.foley.accepted and "foley" not in clone.neighbours.visible_jobs(clone),"save keeps acceptance separate from reading")
	key(KEY_P)
	check(named("letter/foley","小满"),"named notification after Xiaoman's visit")
	await shot("pending-foley")
	hit("page/mail")
	check(g.panel.page=="mail" and g.panel.arg=="inbox" and n.pending_letter(s)=="foley","the inbox alone does not read the letter")
	check(named("letter/foley","小满") and named("letter/vitrine","电车售票员"),"both senders in the inbox")
	await shot("inbox")
	enter("letter/foley")
	check(g.panel.page=="mail" and g.panel.arg=="letter:foley" and s.trade.clues.has("read:foley"),"read Xiaoman's message with the keyboard")
	check(not s.flow.unread(s) and not n.pending_letter(s) and "foley" in n.visible_jobs(s),"only an opened message clears the notification")
	await shot("letter-foley")
	g.panel.large_type=true
	g.show_page("mail","letter:foley")
	await shot("letter-foley-large")
	g.panel.large_type=false
	g.show_page("mail","letter:foley")
	g.command("neighbours/vitrine")
	check(g.panel.page=="mail" and g.panel.arg=="letter:foley","letter cannot open a different sender's request")
	g.command("studio/foley")
	check(g.panel.page=="mail" and not choice("neighbours/foley") and not choice("draft_letter/foley"),"已接来信不能代开录音机或再承诺")
	key(KEY_ESCAPE)
	check(g.panel.page=="mail" and g.panel.arg=="inbox","message opened from inbox returns to inbox")
	hit("letter/foley")
	check(g.panel.arg=="letter:foley" and not choice("studio/foley"),"重读不切换地点")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(Gesture.open_book(g,KEY_N),"在柜台翻到托付单")
	if g.panel.arg!="foley": hit("keep/foley")
	check(s.foley.accepted and not choice("agree/foley") and choice("studio/foley")!=null,"rereading cannot accept twice")
	snapshot("accepted and opened")

func witness_letter()->void:
	var n=s.neighbours
	check(n.pending_letter(s)=="case" and "case" not in n.visible_jobs(s) and not n.can_accept(s,"case"),"a declined case needs an opened message")
	# 还有一封较早的信未读。验证四位街坊和阿莫斯共用收件箱，读一封只解锁一项。
	s.trade.clues["asked:parcel"]=s.day.day-1
	check(s.flow.unread_count(s)==2 and n.pending_letter(s)=="case","most recent unread sender is shown first")
	g.panel.large_type=true
	key(KEY_P)
	check(named("letter/case",n.sender("case")),"witness has a named notification")
	hit("page/mail")
	for job in n.LETTERS:
		check(named("letter/"+job,n.sender(job)),"inbox identifies "+job)
	check(named("page/mail:amos","阿莫斯") and s.flow.unread_count(s)==2,"original contact stays available below four requests")
	await shot("all-mail-large")
	hit("letter/case")
	check(g.panel.page=="mail" and g.panel.arg=="letter:case" and n.can_accept(s,"case"),"read the witness letter without committing")
	check(s.flow.unread_count(s)==1 and n.pending_letter(s)=="parcel" and "parcel" not in n.visible_jobs(s),"reading one sender never marks a different thread read")
	await shot("letter-case")
	key(KEY_ESCAPE)
	enter("letter/parcel")
	check(g.panel.arg=="letter:parcel" and not s.flow.unread(s) and not s.parcel.accepted,"open the earlier letter by keyboard")
	await shot("letter-parcel-large")
	key(KEY_ESCAPE)
	g.panel.large_type=false
	hit("letter/case")
	hit("draft_letter/case")
	check(not n.casebook.active and choice("send_letter/case")!=null,"no promise before sending")
	hit("send_letter/case")
	g.command("send_letter/case")
	check(n.casebook.active and g.panel.arg=="letter:case" and not choice("draft_letter/case"),"单次回信接下认物委托")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(Gesture.open_book(g,KEY_N),"回柜台取出照片")
	hit("keep/case")

func mouse_at(at:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=at
	e.global_position=at
	e.pressed=down
	root.push_input(e,true)

func move_at(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=at
	e.global_position=at
	root.push_input(e,true)

func touch(at:Vector2,code:=MOUSE_BUTTON_LEFT)->void:
	mouse_at(at,true,code)
	mouse_at(at,false,code)

func slide(a:Vector2,b:Vector2)->void:
	mouse_at(a,true)
	move_at(b)
	mouse_at(b,false)


func at_table(who:String,words:String,options:Array)->void:
	var p=g.panel
	g.step(.016)
	check(p.visible and p.page=="listening" and p._flow!=null,"靠窗的桌子沿用现场问答 "+who)
	if not p._flow: return
	var id:="xiaoman" if who=="小满" else "liang"
	check(g.world.building._residents.any(func(a):return a.visible and a._guest_id==id and absf(a.position.x-s.feet.x)<130.),"说话与回话时留在窗边 "+who)
	var text:Label=p._flow._body
	var name_tag:Label=p._flow._byline
	check(name_tag!=null and name_tag.text==who and name_tag.is_visible_in_tree(),"轮渡餐厅说话人 "+who)
	check(words in text.text.replace("\n","") and text.get_theme_font_size("font_size")==T.px(T.SPEECH),"台词不混入手记和按钮 "+who)
	if text.text.contains("\n"): check(text.text.get_slice("\n",1).length()>3,"不把句尾孤零零地留在下一行")
	check(not p._flow.reviewing and not p._flow.reading and p._slip.position.y>=Band.TOP,"保留餐桌上方空间")
	check(p._choices.size()==options.size(),"只留本轮回应")
	var bottom:float=text.get_global_rect().end.y
	for action in options:
		var b:=choice(action)
		check(b!=null,"可见回答 "+action)
		if not b: continue
		var r:=b.get_global_rect()
		check(r.position.x==Band.LEFT and r.position.y>=bottom-1 and r.end.y<=Band.EDGE+1,"姓名、台词、回答不相压 "+action)
		check(b.get_child(0).get_theme_font_size("font_size")==T.px(T.REPLY),"轮渡餐厅回应字号 "+action)
		bottom=r.end.y

func press_at(point:Vector2)->void:
	Gesture.mouse(g,point,true)
	Gesture.mouse(g,point,false)

func pad_press(button:int)->void:
	for state in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=button
		event.pressed=state
		root.push_input(event,true)

func errand(location:String):
	g.panel.clear()
	g._sync()
	check(Gesture.walk(g,location),"步行到 "+location)
	for i in 82: g.step(1./60.)
	var counter=g.world.closeup
	check(counter.visible and counter._pins.has(location) and counter.target(counter._pins[location])==location,"当前相机实物热区 "+location)
	for id in ["door","sign","till","board","shutter_pull"]:
		if counter._pins.has(id): check(counter.target(counter._pins[id])==id,"保留投影触点 "+id)
	check(g.world.nearby()==location,"门、翻牌与摊位分开 "+location)
	Gesture.tap(g,KEY_E)
	check(g.panel.page=="neighbours" and g.panel.arg==location,"实物交互 "+location)
	return g.panel.card.get_meta("old_stall")

func street_purchase()->void:
	var n=s.neighbours
	var cash:int=s.day.cash
	g.command("keep/stock")
	g.command("stall/watch")
	check(s.day.cash==cash and not s.inv.count_kind("watch") and not n.ask(s,"watch"),"不能从柜台买走旧货")
	g.world.markers=false
	g.panel.show_keys=false
	var cart=errand("old_barrow")
	var point:Vector2=cart.slots.watch.get_center()
	var before:String=cart.focused
	pad_press(JOY_BUTTON_DPAD_RIGHT)
	check(cart.focused!=before and cart.targets[cart.focused].has_focus(),"手柄选下一件")
	pad_press(JOY_BUTTON_A)
	check(cart.selected and not cart.targets.cash.disabled and s.day.cash==cash,"手柄拿起先看")
	pad_press(JOY_BUTTON_B)
	check(not cart.selected and s.day.cash==cash,"手柄撤回不花钱")
	press_at(point)
	check(cart.selected.amount==-21 and s.day.cash==cash,"先看货，摸表不花钱")
	var offer:Dictionary=cart.selected
	Gesture.mouse(g,cart.CASH.get_center(),true)
	Gesture.mouse(g,Vector2(102,98),false)
	check(s.day.cash==cash,"撤回付钱")
	s.level=2
	press_at(cart.CASH.get_center())
	check(s.day.cash==cash and n.exchange(s,offer)!="","跨层不能交钱")
	s.level=1
	cart.interrupt()
	check(not cart.selected and s.day.cash==cash,"失焦放回")
	var different_day:Dictionary=offer.duplicate(true)
	different_day.day-=1
	check(n.exchange(s,different_day)!="" and s.day.cash==cash,"不认昨日的价签")
	s.day.cash=1
	press_at(point)
	check(not cart.targets.has("cash") and "还差" in cart.accessibility_description,"现金不够，原货和差价可见")
	key(KEY_ESCAPE)
	s.day.cash=cash
	press_at(point)
	press_at(cart.CASH.get_center())
	check(s.day.cash==cash-21 and s.inv.count_kind("watch")==1 and not cart.slots.has("watch"),"付钱后原货离摊")
	check(n.exchange(s,offer)!="" and s.day.cash==cash-21,"同一件不能重复扣费")
	key(KEY_ESCAPE)
	check(Gesture.open_book(g,KEY_N),"回柜台看委托")
	g.world.markers=true
	g.panel.show_keys=true

func water_at_eaves()->void:
	var n=s.neighbours
	var count:int=s.inv.count_kind("raw")
	if not n.catch_day: n.catch_day=s.day.day
	var date:int=n.catch_day
	g.command("take_rain")
	check(n.catch_day==date and s.inv.count_kind("raw")==count,"纸上收不走檐下的雨")
	var jug=errand("eaves_jug")
	await shot("jug-close")
	var point:Vector2=jug.JUG.get_center()
	check(n.lift_jug(s,date+1)!="" and n.catch_day==date,"换壶不沿用旧收取动作")
	s.level=2
	check(n.lift_jug(s,date)!="" and n.catch_day==date,"楼上取不走门边的水")
	s.level=1
	Gesture.mouse(g,point,true)
	Gesture.move(g,point+Vector2.UP*45.)
	Gesture.mouse(g,point+Vector2.UP*45.,false)
	check(n.catch_day==date and s.inv.count_kind("raw")==count,"没提起时放回")
	Gesture.mouse(g,point,true)
	Gesture.move(g,point+Vector2.UP*103.)
	Gesture.mouse(g,point+Vector2.UP*103.,false)
	check(not n.catch_day and not g.panel.visible and s.inv.count_kind("raw")==count+1,"檐下的水进包")
	check(n.lift_jug(s,date)!="" and not g.world.places.has("eaves_jug"),"壶已提走")

func run()->void:
	visits()
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.world.building.opening.stop()
	s=g.s
	s.draw_seed=61
	g.panel.quiet_motion=true
	g.panel.instant=true
	s.flow.stage="trading"
	s.flow.flags.read_shop_sms=true
	s.flow.rank=4
	s.market.flags.shop_rank=4
	s.day.cash=1000
	s.level=2
	s.feet=Vector2(654,465)
	s.inv.add("cup","shelf",57,"旧街")
	s.trade.clues["met:foley"]=2
	fresh(3)
	g._sync(true)
	await process_frame
	var n=s.neighbours
	no_letter_before_meeting()
	await deferred_sound()
	await first_letter()
	await shot("book")
	await book_large("vitrine")
	street_purchase()
	g.command("keep/foley")
	g.command("agree/foley")
	g.command("studio/foley")
	check(g.panel.arg=="vitrine" and not s.foley.accepted,"blocked hidden tab and device")
	hit("keep/vitrine")
	g.command("studio/vitrine")
	check(g.panel.page=="neighbours" and not s.display.accepted,"read before accepting")
	hit("agree/vitrine")
	hit("studio/vitrine")
	check(g.panel.page=="vitrine","display opens")
	key(KEY_ESCAPE)
	check(g.panel.page=="neighbours","back from window")
	g.panel.clear()
	var watch:String=s.inv.owned().filter(func(item):return item.kind=="watch")[0].id
	check(s.display.place(s,watch,56,60,31,0)=="","watch on glass")
	for row in [["bird_neon",55,37],["crate",72,68],["bottle",14,75],["tin",14,45],["cell",27,65],["bulb",24,66],["receiver",72,49]]:
		var item:String=s.inv.add(row[0],"shelf",54,"旧街")
		check(s.display.place(s,item,row[1],row[2],30,0)=="","place "+row[0])
	check(n.projects(s).size()==4,"four different functional ensembles")
	s.level=1
	s.feet=Vector2(524,615)
	g._sync(true)
	preload("res://tests/shop_gesture.gd").open(g)
	check(n.casebook.plate.get("bird",false),"captured reflected bird at opening")
	for i in 44: g.step(.04)
	await shot("shop")
	var met:=false
	while s.day.shop=="open":
		s.trade.start_service()
		var guest:Dictionary=s.trade.current()
		if guest.get("keepsake","")=="foley":
			g.show_page("dialog")
			read_visit()
			key(KEY_1)
			read_visit()
			await shot("visit")
			check(not n.can_accept(s,"foley"),"can't promise an unfamiliar craft")
			key(KEY_1)
			read_visit()
			check(n.tried(s) and not s.foley.accepted and n.can_accept(s,"foley"),"trying the door gives a choice without committing")
			await shot("heard-shutter")
			key(KEY_1)
			met=s.foley.accepted
			check(g.panel.page not in ["mail","mobile","neighbours","foley"],"the next customer or report takes precedence over incoming mail")
			if not met and s.trade.serving: s.trade.dismiss(s.day)
		elif guest.get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	check(met,"Xiaoman real visit")
	s.flow.close(s)
	s.flow.ack(s)
	g.panel.clear()
	s.level=2
	s.feet=Vector2(654,465)
	g._sync(true)
	for i in 120: g.step(1./60.)
	await recording_letter()
	await book_large("foley")
	hit("studio/foley")
	check(g.panel.page=="foley","instrument opens")
	key(KEY_ESCAPE)
	check(g.panel.page=="neighbours","back from studio")
	check("theatre" not in n.visible_jobs(s),"finish recording before the theatre follows")
	for i in 4: s.foley.draft.append(s.foley.hit(s,i,1600*i,71))
	check(preload("res://tests/foley_visit.gd").deliver(s)=="" and s.foley.deliver(s)!="","delivery only once")
	g.show_page("neighbours","foley")
	hit("keep/theatre")
	var cash:int=s.day.cash
	g.command("theatre/buy")
	var t=n.theatre
	check(t.uid=="" and s.day.cash==cash and not choice("theatre/buy"),"节目单不卖货")
	g.world.markers=false
	g.panel.show_keys=false
	var cart=errand("old_barrow")
	check(cart.focused=="turntable","小满介绍的海燕在老纪车上")
	Gesture.tap(g,KEY_ENTER)
	await shot("theatre-quote")
	check(cart.selected.amount==-33 and cart.targets.has("cash"),"海燕摊前交钱")
	Gesture.tap(g,KEY_RIGHT)
	Gesture.tap(g,KEY_ENTER)
	var id:String=t.uid
	check(s.inv.items.has(id) and s.inv.items[id].loc=="bag" and not s.bench.rack.has(id) and s.day.cash==cash-33,"收机进包，二楼不自动收货")
	check(not cart.slots.has("turntable") and not n.ask(s,"turntable"),"没有第二台海燕")
	check(t.record(s)!="" and t.study(s)!="" and t.align_cue(s)!="" and not t.studied and not t.aligned,"摊前碰不到工位的节目单和换幕销")
	key(KEY_ESCAPE)
	snapshot("packed before first test")
	check(Gesture.walk(g,"handbench"),"背着海燕上楼")
	Gesture.tap(g,KEY_E)
	if not choice("desk_do/receive:"+id): hit("desk/rack:0:"+id)
	hit("desk_do/receive:"+id)
	check(s.bench.rack.has(id) and not s.inv.items.has(id),"放上实际工位")
	check_no_serial("theatre")
	hit("hands/"+id)
	check(g.panel.page=="hands","enter 3D")
	var hands=g.panel.get_child(0)
	key(KEY_SPACE)
	check(hands.running and hands.stage.playing,"start playing")
	hands.stage.model.animate(7.,true,0,true)
	hands._process(.01)
	check(not t.heard,"fewer than four turns")
	hands.stage.model.animate(.35,true,0,true)
	hands._process(.01)
	check(t.heard,"four-turn cue")
	await shot("record")
	key(KEY_H)
	check(s.foley.archive_click,"archive the cue")
	key(KEY_ESCAPE)
	check(g.panel.page=="desk" and t.background,"播放中离开，回到二楼桌边")
	await shot("theatre")
	snapshot("heard")
	check(s.bench.turn(s,id,Device.TURNS)=="" and s.bench.detach(s,id,"screw")=="" and s.bench.detach(s,id,"cover")=="","real open machine")
	hit("hands/"+id)
	hands=g.panel.get_child(0)
	key(KEY_F)
	key(KEY_H)
	check(t.studied,"theatre history")
	var intact:Dictionary=s.dump().duplicate(true)
	check(hands._pin_available(),"背盖里露出换幕销")
	var start:Vector2=hands.curtain.spot(hands.stage,0.)
	var end:Vector2=hands.curtain.spot(hands.stage,1.)
	Gesture.mouse(g,start,true)
	Gesture.move(g,start.lerp(end,.52))
	await shot("theatre-pin")
	check(hands.drag=="pin" and hands.curtain.amount>.4 and "没法再录" in hands.accessibility_description,"换幕销跟手，触碰先说风险")
	Gesture.mouse(g,start.lerp(end,.52),false)
	check(not t.aligned and hands.curtain.amount==0.,"未推到底先松手")
	Gesture.mouse(g,start,true)
	Gesture.move(g,end)
	hands.interrupt()
	Gesture.mouse(g,end,false)
	check(not t.aligned and hands.curtain.amount==0.,"失焦撤销")
	key(KEY_TAB)
	check(hands.focus=="pin" and "没法再录" in hands.accessibility_description,"键盘也能选到换幕销")
	Gesture.mouse(g,start,true)
	Gesture.move(g,end)
	Gesture.mouse(g,end,false)
	check(t.aligned and t.record(s)!="","noise cannot be re-recorded")
	key(KEY_ESCAPE)
	check(reassemble(s,id),"reassembly")
	hit("hands/"+id)
	key(KEY_SPACE)
	key(KEY_ESCAPE)
	g.step(.1)
	check(t.background and g.keepsake_audio.key=="waltz","shop music")
	hit("desk_do/pack:"+id)
	check(s.inv.items[id].loc=="bag" and t.visitor(s)=="steward" and not t.background,"唱机收回背包")
	g.panel.clear()
	check(Gesture.walk(g,"old_barrow"),"背着修好的唱机走下楼")
	for i in 90: g.step(1./60.)
	await shot("steward-front")
	cart=errand("old_barrow")
	await shot("steward-goods")
	press_at(cart.slots.turntable.get_center())
	check(not cart.targets.has("cash") and t.buyer=="","尚未听机不收钱")
	check(n.exchange(s,cart.selected)!="" and t.buyer=="","摊前报价不能替代听机")
	press_at(cart.MACHINE.get_center())
	for i in 19: cart._process(.1)
	check(cart.playing and not cart.witnessed and not cart.targets.has("cash"),"没听完不交机")
	var rejected=cart.trial
	key(KEY_ESCAPE)
	check(not cart.selected and s.inv.items.has(id),"中途撤下唱机")
	check(not t.heard_four(s,rejected,5.),"放回后旧进度作废")
	press_at(cart.slots.turntable.get_center())
	press_at(cart.MACHINE.get_center())
	for i in 84: cart._process(.1)
	var sale:Dictionary=cart.selected
	check(cart.witnessed and cart.targets.has("cash") and t.buyer=="" and s.inv.items.has(id),"听完才摆钱")
	var resaved=snapshot("before payment")
	check(resaved.neighbours.exchange(resaved,sale,cart.trial)!="" and resaved.inv.items.has(id),"新读档不接续旧试听")
	await shot("steward-money")
	press_at(cart.CASH.get_center())
	check(s.bench.outside.has(id) and not s.inv.items.has(id) and t.buyer=="桥南舞厅" and n.exchange(s,sale)!="","修复的原机只交一次")
	var second=Session.new()
	check(second.restore(intact) and reassemble(second,id),"load before repair")
	check(second.bench.pack(second,id)=="","背好未改的海燕")
	if second.inv.items[id].loc!="bag": check(second.inv.move(id,"bag")=="","原机随身")
	second.level=1
	second.feet=Vector2(n.CART_X,615)
	var physical:Dictionary=second.inv.items[id]
	check(second.inv.move(id,"shelf")=="","原机先留在柜上")
	var duplicate:String=second.inv.add("turntable","bag",67,"另一台海燕")
	check(duplicate!="" and not second.neighbours.ask(second,"turntable"),"外观相同，背包里的另一台海燕不能顶替")
	second.inv.remove(duplicate)
	check(second.inv.move(id,"bag")=="","原机回包")
	var blocked:Dictionary=second.neighbours.ask(second,"turntable")
	var trial=second.neighbours.theatre.audition(second,blocked)
	second.inv.items[id]=physical.duplicate(true)
	check(not second.neighbours.theatre.heard_four(second,trial,4.) and second.neighbours.exchange(second,blocked,trial)!="","听到一半换件，原价撤回")
	second.inv.items[id]=physical
	var other:Dictionary=second.neighbours.ask(second,"turntable")
	var guest=second.neighbours.theatre.audition(second,other)
	check(not second.neighbours.theatre.heard_four(second,guest,3.99) and second.neighbours.exchange(second,other,guest)!="","没听够四圈不成交")
	check(second.neighbours.theatre.heard_four(second,guest,4.),"听见原声")
	check(other.get("guest","")=="engineer" and second.neighbours.exchange(second,other,guest)=="","未改换幕销，原机交给杜师傅")
	check(second.neighbours.theatre.buyer=="退休放映员杜师傅" and second.day.cash==s.day.cash+72,"original worth more")
	key(KEY_ESCAPE)
	g.panel.clear()
	check(s.close_day()=="" and n.rates().get("lamp",0)<0 and n.rates().get("receiver",0)>0,"morning changes")
	check(s.trade.queue.any(func(who): return who.has("street")),"quotes affected")
	snapshot("linked")
	check(Gesture.open_book(g,KEY_N),"从理货台翻看街坊的新点子")
	hit("keep/street")
	check(not choice("studio/vitrine") and not choice("take_rain"),"街坊见闻只记见过的事")
	for line in g.panel.card.find_children("*","Label",true,false):
		check(not ("流行" in line.text and "天" in line.text),"不预报行情天数")
	await shot("street")
	await water_at_eaves()
	g.world.markers=true
	g.panel.show_keys=true
	g.panel.clear()
	# A second, similar watch never satisfies this witness.
	var same:String=s.inv.add("watch","bag",70,"第二只")
	var article:Dictionary=s.inv.items[watch]
	s.inv.remove(watch)
	s.market.sold(s,[article],{"name":"林女士","id":"clerk","story":true,"kind":"watch"},35,false)
	check(not s.display.placements.has(watch) and n.casebook.plate.scene.has(watch),"immutable evidence after sale")
	s.display.placements.clear()
	fresh(17)
	check(not n.casebook.ready(s),"too early")
	fresh(18)
	check(n.casebook.ready(s) and s.trade.queue.any(func(r):return r.get("keepsake")=="case"),"witness after 15 days")
	check(not n.accept(s,"case"),"photo alone does not establish a request")
	s.trade.queue=s.trade.queue.filter(func(r):return r.get("keepsake")=="case")
	check(s.trade.open(s.day)=="" and s.trade.start_service()=="","meet the witness")
	g.show_page("dialog")
	read_visit()
	key(KEY_1)
	read_visit()
	key(KEY_2)
	check(g.panel.page=="report" and not n.casebook.active,"decline in person and receive the closing report")
	g.command("ack")
	for i in 120: g.step(1./60.)
	await witness_letter()
	var tray=g.panel.card.get_meta("trace_desk")
	if not tray:
		check(false,"柜台照片")
		return
	touch(tray.LETTER.get_center())
	check(n.casebook.evidence==1,"读信后才知道客人记得什么")
	slide(tray.PHOTO,tray.PHOTO+Vector2(234,0))
	check(n.casebook.evidence==3 and tray.paper.back,"翻稳后才能看照片上的记号")
	touch(tray.RECEIPT.get_center())
	check(n.casebook.evidence==7,"取出销货存根")
	check_no_serial("case clue")
	var marks:=[]
	for uid in tray.options:
		var mark:String=n.casebook.mark(uid)
		check(mark not in marks,"identifiable trace")
		marks.append(mark)
	check(marks.size()>1 and n.casebook.mark(watch) in marks,"original trace amongst alternatives")
	await shot("case")
	var before:int=s.day.cash
	slide(tray.slot(tray.options.find(same)).get_center(),tray.PHOTO)
	check(not n.casebook.finished and tray._quote=={} and s.day.cash==before,"wrong original")
	snapshot("case")
	slide(tray.slot(tray.options.find(watch)).get_center(),tray.PHOTO)
	check(not n.casebook.finished and s.day.cash==before and tray._quote.get("cost",-1)==21,"比对不自动赎回")
	touch(tray.ACTION.get_center())
	check(s.inv.items.has(watch) and s.inv.items.has(same) and s.day.cash==before+99,"buyback restores original UID")
	n.casebook.resolve(s,watch)
	check(s.day.cash==before+99,"no repeat payment")
	g.panel.clear()
	s.day.shop="closed"
	s.day.hour=18
	s.harbor.shortcuts.ferry=true
	check(not n.father_ready(s),"recording alone doesn't bring the driver back")
	s.harbor.driver_found=true
	s.harbor.registered=true
	s.flow.acknowledged=18
	check(s.enter("ferry")=="","night outing")
	s.feet=Vector2(794,615)
	s.level=1
	g._sync(true)
	for i in 60: g.step(.016)
	g.world.markers=false
	g.panel.show_keys=false
	g.focus_lost=false
	var baseline:Array=s.day.log.duplicate()
	var purse:int=s.day.cash
	var bag:Dictionary=s.inv.dump()
	g.interact("listening")
	check(g.panel.arg=="message" and not s.market.flags.get("sent",false),"ask about the driver first")
	at_table("小满","南堤",["back","family/message"])
	await shot("message")
	g.focus_lost=true
	g.command("family/message")
	g.focus_lost=false
	key(KEY_ESCAPE)
	check(not s.market.flags.get("sent",false) and s.day.log==baseline,"失焦和取消都不捎信")
	g.panel.large_type=true
	g.panel.deep_ink=true
	g.interact("listening")
	at_table("小满","南堤",["back","family/message"])
	await shot("message-large")
	hit("family/message")
	check(s.market.flags.get("sent",false) and not n.father_ready(s) and n.table(s)=="","allow time to return after sending word")
	at_table("小满","送齐",["back"])
	await shot("message-reply")
	var after_message:Array=s.day.log.duplicate()
	g.command("family/message")
	g.interact("listening")
	check(s.day.log==after_message and g.panel.arg=="message:reply" and s.trade.clues.get("family_message",0)==s.day.day,"捎信后的回话不重复结算")
	hit("back")
	check(not g.panel.visible,"小满回话后回到桌边")
	s.trade.clues.family_message=s.day.day-1
	g._sync(true)
	g.interact("listening")
	at_table("小满","筷子",["back","family/supper"])
	await shot("supper-large")
	hit("back")
	check(not s.market.flags.get("reunion",false) and n.table(s)=="supper" and s.day.log==after_message,"推迟赴约保留餐桌")
	g.panel.large_type=false
	g.panel.deep_ink=false
	g.interact("listening")
	at_table("小满","筷子",["back","family/supper"])
	await shot("supper")
	enter("family/supper")
	check(s.market.flags.get("reunion",false) and n.father_ready(s),"dinner before listening")
	at_table("老梁","自己来领",["back"])
	await shot("ferry")
	var after_meal:Array=s.day.log.duplicate()
	g.command("family/supper")
	g.interact("listening")
	check(n.father_day==0 and g.panel.arg=="supper:reply" and s.day.log==after_meal,"同桌后先听老梁说完，不自动播放录音")
	key(KEY_ESCAPE)
	g.interact("listening")
	check(g.panel.page=="listening" and n.father_day==18,"listen with Liang")
	at_table("老梁","家里的灯",["replay","back"])
	for i in 25: g.step(.016)
	await shot("father")
	var after_tape:Array=s.day.log.duplicate()
	var old=s.foley._listener.get_ref() if s.foley._listener else null
	hit("replay")
	var current=s.foley._listener.get_ref() if s.foley._listener else null
	check(old and current and old!=current and not old.running and current.running and current._events==s.foley.master,"再听只替换当前母带")
	snapshot("ferry")
	key(KEY_ESCAPE)
	g.panel.large_type=true
	g.panel.deep_ink=true
	g.interact("listening")
	at_table("老梁","家里的灯",["replay","back"])
	await shot("father-large")
	enter("back")
	check(not g.panel.visible and s.day.log==after_tape and s.day.cash==purse and s.inv.dump()==bag,"复听和离桌不重复记账、不扣钱货")
	print("Neighbourhood ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit(int(errors>0))

func reassemble(session,id:String)->bool:
	var machine:Dictionary=session.bench.rack[id]
	for slot in ["cover","screw"]:
		if session.bench.install(session,id,machine.original[slot],slot)!="": return false
	return session.bench.turn(session,id,-Device.TURNS)==""
