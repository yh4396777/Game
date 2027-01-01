extends SceneTree
## Run with -- --shots to capture the production page.
const Session=preload("res://core/session.gd")
const SaveStore=preload("res://core/save_store.gd")
const Parcel=preload("res://shop/parcel.gd")
const UI=preload("res://ui/parcel.gd")
const Art=preload("res://ui/postbag.gd")
const T=preload("res://ui/theme.gd")
const Gesture=preload("res://tests/shop_gesture.gd")
const SOLUTIONS:=[
	[[1,0,1],[1,1,0],[1,2,0]],
	[[4,1,1],[2,1,0],[1,1,1]],
	[[0,1,1],[1,1,1],[3,1,1],[4,2,0]],
	[[1,4,0],[1,3,0],[1,1,0],[1,0,0]]
]
var checks:=0
var errors:=0
var game
var store=SaveStore.new("parcels_"+str(Time.get_ticks_usec()))

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,where:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(where)

func reload_game(s):
	check(store.save(s.dump()),"SaveStore persisted, "+store.warning)
	var save:Dictionary=store.load_latest()
	var clone:=Session.new()
	check(clone.restore(save),"reload")
	check(clone.parcel.dump()==s.parcel.dump(),"preserve pose uid and due")
	return clone

func setup_shop(s) -> void:
	s.new_game(13)
	s.day.day=6
	s.day.cash=60
	s.flow.rank=2
	s.flow.stage="trading"
	s.market.flags.shop_rank=2
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.parcel.accepted=true

func parcels() -> void:
	var s:=Session.new()
	setup_shop(s)
	var q=s.parcel
	check(q.post(s)!="","reject empty")
	check(q.place(s,"lunch",Vector2i(0,0),1)=="","outside neck allowed")
	check(q.place(s,"ticket",Vector2i(0,1),0)=="","true L gap")
	check(q.place(s,"family",Vector2i(1,1),0)!="","real collision")
	check(q.place(s,"family",Vector2i(0,2),0)=="","photo")
	check(q.trial(0).contains("包沿"),"blocked mouth")
	q.layout.clear()
	q.place(s,"lunch",Vector2i(1,0),1)
	q.place(s,"ticket",Vector2i(1,1),0)
	q.place(s,"family",Vector2i(2,2),0)
	check(q.trial(0)=="" and q.trial(1).contains("露出来") and q.post(s)!="","early exposure on second layer")
	for key in ["count","unread","due","accepted","layout"]:
		var bad:Dictionary=q.dump()
		bad[key]="damaged"
		check(not Parcel.new().restore(bad),"reject "+key)
	var crossed:Dictionary=q.dump()
	crossed.layout.family.y=1
	check(not Parcel.new().restore(crossed),"restore rejects intersecting cells")
	for index in SOLUTIONS.size():
		var job:Dictionary=q.current()
		var from_store:=""
		var staged:=""
		for i in job.order.size():
			var id:String=job.order[i]
			var kind:String=Parcel.GOODS[id][2]
			var solution:Array=SOLUTIONS[index][i]
			var anchor:=Vector2i(solution[0],solution[1])
			var rot:int=solution[2]
			var uid:=""
			if kind!="":
				check(q.place(s,id,anchor,rot,"absent")!="","reject missing stock")
				uid=s.inv.add(kind,"bag",50,"包裹测试")
				check(uid!="" and s.inv.info(kind).shape==Parcel.GOODS[id][1],"real footprint")
				from_store=id
				staged=uid
			check(q.place(s,id,anchor,rot,uid)=="","layout "+id)
		for i in job.order.size(): check(q.trial(i)=="","extraction "+job.order[i])
		s=reload_game(s)
		q=s.parcel
		var extra:=""
		if staged!="":
			extra=s.inv.add(Parcel.GOODS[from_store][2],"kitchen",50,"同类备件")
			s.inv.set_mark([staged],"personal",true)
			check(q.post(s)!="" and s.inv.items.has(staged),"protect personal originals")
			s.inv.set_mark([staged],"personal",false)
			# The held item is not available to the packing table. A position
			# lock only limits sorting and must not block explicit dispatch.
			check(s.inv.hold(staged)=="","reserve the chosen UID in hand")
			check(q.post(s)!="" and s.inv.items.has_all([staged,extra]) and not q.due,"no silent substitution")
			check(s.inv.hold("")=="" and s.inv.set_mark([staged],"lock",true)=="","position lock permits dispatch")
		var money:int=s.day.cash
		check(q.post(s)=="" and q.post(s)!="","post once")
		check( not s.inv.items.has(staged) and (extra=="" or s.inv.items.has(extra)),"consume specific uid")
		check(q.place(s,"lunch",Vector2i.ZERO,0)!="","no editing posted contents")
		s=reload_game(s)
		q=s.parcel
		for n in 2:
			s.body.consume(100,1500)
			s.day.shop="closed"
			s.flow.acknowledged=s.day.day
			check(s.close_day()=="","advance")
			q.morning(s)
			if n==0: check(not q.unread and s.day.cash==money,"in transit")
			else: check(q.unread and s.day.cash==money+job.price,"arrival paid exactly once")
		s=reload_game(s)
		q=s.parcel
		q.morning(s)
		check(q.unread and s.day.cash==money+job.price,"reloading delivered item does not pay twice")
		q.read_reply()
		q.read_reply()
		check(q.count==index+1 and q.layout.is_empty(),"next letter")
		s=reload_game(s)
		q=s.parcel
		check(q.offered and q.introduction()!="" and q.place(s,q.current().order[0],Vector2i.ZERO,0)!="","看完回信没有代接下一单")
		check(q.start_next() and not q.start_next(),"选了试包才开始")
		if extra!="": s.inv.remove(extra)

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	for state in [true,false]:
		event.pressed=state
		root.push_input(event,true)

func mouse(at:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=down
	event.position=at
	event.global_position=at
	root.push_input(event,true)

func move_mouse(to:Vector2,mask:=0)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=to
	motion.global_position=to
	motion.button_mask=mask
	root.push_input(motion,true)

func drag(from:Vector2,to:Vector2) -> void:
	mouse(from,true)
	move_mouse(to,MOUSE_BUTTON_MASK_LEFT)
	mouse(to,false)

func _save_shot(picture:Image,label:String)->void:
	var dest:=OS.get_environment("FOG_PARCEL_SCREEN")
	if dest=="": dest=ProjectSettings.globalize_path("res://../build/parcel-check/").simplify_path()
	DirAccess.make_dir_recursive_absolute(dest)
	check(picture.save_png(dest.path_join(label+".png"))==OK,"shot "+label)

func shot(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	_save_shot(root.get_texture().get_image(),label)

# 所有道具正反两面，各转四次。透明底单独检查实物本身，接触影会越过格线，不能当作碰撞。
const CELL:=56
const PAD:=12
const TILE:=CELL*3+PAD*2
func _paint(sheet:Control,ids:Array)->void:
	for i in ids.size():
		for rot in 8:
			Art.prop(sheet,ids[i],Vector2(rot*TILE+PAD,i*TILE+PAD),rot,CELL)

func _poses()->void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var ids:=Parcel.GOODS.keys()
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(8*TILE,ids.size()*TILE)
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var sheet:=Control.new()
	sheet.size=viewport.size
	viewport.add_child(sheet)
	sheet.draw.connect(_paint.bind(sheet,ids))
	await process_frame
	await RenderingServer.frame_post_draw
	var picture:=viewport.get_texture().get_image()
	_save_shot(picture,"poses")
	for i in ids.size():
		var id:String=ids[i]
		for rot in 8:
			var cells:=Parcel.Grid.cells(Parcel.GOODS[id][1],rot)
			var ink:=0
			var missed:=0
			for x in TILE:
				for y in TILE:
					if picture.get_pixel(rot*TILE+x,i*TILE+y).a<.75: continue
					ink+=1
					if Vector2i(floori(float(x-PAD)/CELL),floori(float(y-PAD)/CELL)) not in cells: missed+=1
			check(ink>250 and missed<=2,"%s 朝向 %d 缺图或越格 %d / %d"%[id,rot,missed,ink])
	viewport.queue_free()
	await process_frame

func page() -> void:
	game=load("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	setup_shop(s)
	s.level=1
	s.feet=Vector2(520,615)
	game._sync(true)
	game.panel.quiet_motion=true
	game.show_page("parcel")
	await process_frame
	var ui=game.panel.get_child(0)
	check(ui is UI,"opens packing table")
	check(ui.get_children().all(func(node):return not node is BaseButton),"桌边无旋转、取回或试拆按钮")
	drag(ui._handle(),ui._handle(1.))
	check(s.parcel.due==0 and ui.message.contains("饭盒"),"空包拉不过去，指出缺的实物")
	ui._cancel()
	await shot("empty")
	var table:Vector2=UI.ORIGIN+Vector2(150,150)
	drag(ui._row(2).get_center(),table)
	check(s.parcel.layout.family.rot==0,"照片直接进格")
	mouse(table,true,MOUSE_BUTTON_WHEEL_UP)
	check(ui._near and ui._photo!=null and not ui._photo.back,"闲置滚轮只看，不写朝向")
	await shot("family-near")
	var middle:=UI.PHOTO.get_center()
	drag(middle,middle+Vector2(192,0))
	check(ui._photo.back and s.parcel.layout.family.rot==0,"照片拖到背面，原格方向不变")
	await shot("address")
	mouse(middle,true,MOUSE_BUTTON_WHEEL_DOWN)
	check(not ui._near and s.parcel.layout.family.rot==0,"滚轮退出近看")
	var tab:=UI.ORIGIN+Vector2(108,166)
	drag(tab,tab+Vector2(163,0))
	check(s.parcel.layout.family.rot==4 and ui.picked=="","抓宽边横掀，直接翻面")
	mouse(tab,true)
	move_mouse(tab+Vector2(166,0),MOUSE_BUTTON_MASK_LEFT)
	check(ui.rot==0 and s.parcel.layout.family.rot==4,"不松手，原件朝向未定")
	mouse(tab,false)
	check(s.parcel.layout.family.rot==4,"退回原侧不翻")
	drag(tab,tab+Vector2(170,0))
	check(s.parcel.layout.family.rot==0,"可以沿实物宽边翻回来")
	mouse(table,true)
	mouse(table,true,MOUSE_BUTTON_WHEEL_UP)
	check(not ui._near and ui.dragging and ui.rot==1 and ui.anchor+ui.grip==Vector2i(1,1) and s.parcel.layout.family.rot==0,"抓住时滚轮绕手指转，放下前原件仍在原格")
	mouse(table,true,MOUSE_BUTTON_WHEEL_DOWN)
	check(ui.rot==0 and ui.anchor+ui.grip==Vector2i(1,1) and ui.dragging,"反滚回到原侧，手不松开")
	mouse(table,true,MOUSE_BUTTON_WHEEL_DOWN)
	check(ui.rot==3 and ui.anchor+ui.grip==Vector2i(1,1),"能从原侧往回转")
	key(KEY_ESCAPE)
	mouse(table,false)
	check(not ui._near and ui.picked=="" and s.parcel.layout.family.rot==0,"转向途中取消后再松手不落错格")
	var pos:Dictionary=s.parcel.layout.family
	var corner:=UI.ORIGIN+Vector2(pos.x,pos.y)*100.+Vector2(12,12)
	drag(corner,corner+Vector2(167,0))
	check(s.parcel.layout.family.rot==1,"拖实物边角转向")
	pos=s.parcel.layout.family
	drag(UI.ORIGIN+Vector2(pos.x,pos.y)*100.+Vector2(50,50),ui._row(2).get_center())
	check(not s.parcel.layout.has("family"),"拖出退回台面")
	key(KEY_1)
	key(KEY_Z)
	check(ui._near and ui.picked=="lunch","键盘拿近饭盒")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_1)
	key(KEY_R)
	key(KEY_UP)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(s.parcel.layout.has("lunch") and s.parcel.layout.lunch.rot==1,"keyboard turn and place")
	key(KEY_2)
	key(KEY_ESCAPE)
	check(game.panel.page=="parcel" and ui.picked=="","cancel pick")
	drag(ui._row(1).get_center(),UI.ORIGIN+Vector2(150,150))
	drag(ui._row(2).get_center(),UI.ORIGIN+Vector2(150,250))
	check(s.parcel.layout.size()==3,"mouse moves")
	key(KEY_3)
	key(KEY_LEFT)
	ui._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(ui.picked=="" and s.parcel.layout.family.x==1,"focus loss keeps original")
	await shot("mother")
	game.panel.large_type=true
	ui.queue_redraw()
	await shot("large")
	check(ui._can_seal() and s.parcel.exposure(0).keys()==["lunch"],"装完就能交寄，饭盒挡在最外面")
	var closed:Dictionary=s.parcel.dump()
	var edge:=UI.ORIGIN+Vector2(150,250)
	drag(edge,edge+Vector2(100,0))
	check(not ui._can_seal() and "露出来" in ui._problem.why,"照片从回程票边露出来，只指出这一处")
	await shot("snag")
	drag(ui._handle(),ui._handle(1.))
	check(not s.parcel.due,"拉链卡住不扣材料")
	drag(edge+Vector2(100,0),edge)
	check(ui._can_seal() and s.parcel.dump()==closed,"按原位置改好就能封口")
	drag(ui._handle(),ui._handle(.58))
	check(ui._travel==0. and s.parcel.dump()==closed,"袋口松开回弹，不必逐件拆出来")
	key(KEY_ENTER)
	check(ui._armed and s.parcel.dump()==closed,"拿住拉链，未交寄")
	_repeat(KEY_ENTER)
	check(ui._armed and s.parcel.dump()==closed,"长按回车不交寄")
	await shot("ready")
	key(KEY_ESCAPE)
	check(not ui._armed and s.parcel.dump()==closed,"撤回仍是原件原格")
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(s.parcel.due==8,"posted")
	await shot("sent")
	s.day.day=s.parcel.due
	s.parcel.morning(s)
	ui._refresh()
	check(s.parcel.unread and s.parcel.reply()==s.parcel.current().letter,"正面朝上收到合照的回信")
	await shot("letter")
	click_next()
	check(s.parcel.offered and not ui._active(),"寄件人介绍和用料先于试包")
	check("半句" in s.parcel.current().brief and "半句" in s.parcel.current().letter,"卡片上的半句歌词在回信中有下文")
	await shot("referral")
	game.panel.large_type=false
	ui.queue_redraw()
	await shot("referral-normal")
	game.panel.deep_ink=true
	ui.queue_redraw()
	await shot("referral-ink")
	game.panel.deep_ink=false
	game.panel.large_type=true
	key(KEY_ENTER)
	await shot("birthday")
	check(ui._active(),"玩家自己接下新包裹")
	game.panel.large_type=false
	key(KEY_ESCAPE)
	check(game.panel.page!="parcel","return")
	game.queue_free()
	await process_frame

func click_next() -> void:
	var at:=UI.NEXT.get_center()
	mouse(at,true)
	mouse(at,false)

func _button(intent:String)->bool:
	for b in game.panel._choices:
		if b.get_meta("intent","")!=intent or not b.is_visible_in_tree() or b.disabled: continue
		var point=b.get_global_rect().get_center()
		mouse(point,true)
		mouse(point,false)
		return true
	return false

func _double_click(at:Vector2)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.double_click=true
	event.pressed=true
	event.position=at
	event.global_position=at
	root.push_input(event,true)
	mouse(at,false)

func _repeat(code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.echo=true
	event.pressed=true
	root.push_input(event,true)

# 按柜台实路走到四种邮包，换面、收手、改动原件、拉链与签收均核对原编号。
func _sample(index:int)->void:
	game.command("new")
	var s=game.s
	setup_shop(s)
	game._apply_access({"large":index!=1,"ink":index==0 or index==3,"quiet_motion":true,"show_keys":false})
	game.world.markers=false
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	s.parcel.count=index
	var q=s.parcel
	var job:Dictionary=q.current()
	var staged:=""
	for i in job.order.size():
		var id:String=job.order[i]
		var kind:String=Parcel.GOODS[id][2]
		var sol:Array=SOLUTIONS[index][i]
		var uid:=""
		if kind!="":
			uid=s.inv.add(kind,"bag",60,"店里备料")
			staged=uid
		check(q.place(s,id,Vector2i(sol[0],sol[1]),sol[2],uid)=="","原件落格 "+id)
	game._sync(true)
	for i in 64: game.step(1./60.)
	check(Gesture.walk(game,"till"),"自己走到理货台")
	key(KEY_E)
	key(KEY_N)
	if game.panel.arg!="parcel": _button("keep/parcel")
	check(game.panel.page=="neighbours" and _button("studio/parcel"),"翻到柜台托寄单")
	await process_frame
	if game.panel.page!="parcel":
		check(false,"打包台入口 "+game.panel.page)
		return
	var ui=game.panel.get_child(0)
	var before:Dictionary=q.dump()
	var cash:int=s.day.cash
	var stock:Dictionary=s.inv.dump()
	await shot("tray-%d"%index)
	var choice:int=[2,2,2,1][index]
	key(KEY_1+choice)
	var original:int=ui.rot
	for i in 4: key(KEY_R)
	check(ui.rot==original and q.dump()==before,"转回原朝向，只看不落格")
	key(KEY_F)
	_repeat(KEY_F)
	check((ui.rot&4)!=(original&4) and q.dump()==before,"翻起一面，长按不连翻")
	if index==0: await shot("picked-back")
	ui.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	mouse(UI.BOARD.get_center(),false)
	check(ui.picked=="" and q.dump()==before and s.inv.dump()==stock,"失焦随后松手不改变原件")
	check(ui._can_seal() and q.reply()=="" and not "已取" in ui.accessibility_name,"有效摆法直接准备封口，回信未到")
	check(q.current().letter not in ui.accessibility_name and q.current().reverse not in ui.accessibility_name,"不越过签收替收件人说话")
	check(UI.Note._terms(ui).contains("不能撤回") and "两夜" in UI.Note._terms(ui),"实物旁注明不可逆和账期")
	var zip:Vector2=ui._handle()
	var end:Vector2=ui._handle(1.)
	check(ui.handle_cursor(zip)==Input.CURSOR_MOVE and (end-zip).normalized().is_equal_approx(ui._track()),"拉片与袋口受力方向一致")
	key(KEY_ENTER)
	_repeat(KEY_ENTER)
	check(ui._armed and q.dump()==before,"键盘可拿住封口，重复按下不寄出")
	key(KEY_ESCAPE)
	mouse(zip,true)
	move_mouse(ui._handle(.54),MOUSE_BUTTON_MASK_LEFT)
	check(ui._pulling and is_equal_approx(ui._travel,.54),"拉片沿袋口跟手")
	if index==0: await shot("pull")
	ui.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	mouse(end,false)
	check(not ui._pulling and q.dump()==before and s.inv.dump()==stock,"封口一半失焦不交寄")
	drag(zip,zip-(end-zip)*.35)
	drag(zip,end+Vector2(job.dir)*76.)
	_double_click(UI.NEXT.get_center())
	check(q.dump()==before and s.inv.dump()==stock,"反拉、扯偏和旧按钮处双击不寄出")
	if staged!="":
		var selected:Dictionary=s.inv.items[staged]
		var quality:int=selected.q
		mouse(zip,true)
		selected.q+=1
		mouse(end,false)
		check(not q.due and s.inv.items.has(staged) and ui.message!="","封口途中店货有变，停手不扣原件")
		selected.q=quality
		ui._refresh()
	if index==0:
		var ticket:=UI.ORIGIN+Vector2(201,148)
		move_mouse(ticket)
		check(ui._gloss.line=="回程票","回程票原文局部悬停")
		await shot("translate")
		move_mouse(UI.ORIGIN+Vector2(455,455))
		check(ui._gloss.line=="","离开原文不常驻中文")
		var family:=UI.ORIGIN+Vector2(150,250)
		mouse(family,true,MOUSE_BUTTON_WHEEL_UP)
		check(ui._near and not ui._photo.back,"从包内查看照片")
		drag(UI.PHOTO.get_center(),UI.PHOTO.get_center()-Vector2(174,0))
		check(ui._photo.back and q.dump()==before,"查看地址不改邮包摆放")
		await shot("family-back")
		key(KEY_ESCAPE)
		key(KEY_3)
		key(KEY_F)
		key(KEY_RIGHT)
		key(KEY_ENTER)
		check(q.layout.family.rot&4!=0 and ui._can_seal(),"翻好照片再放回原格，寄出时先看门牌")
		zip=ui._handle()
		end=ui._handle(1.)
	mouse(zip,true)
	move_mouse(end,MOUSE_BUTTON_MASK_LEFT)
	check(q.due==0 and ui._travel>=.94 and s.day.cash==cash,"拉到头尚未松手不结算")
	if index==0: await shot("seal")
	mouse(end,false)
	check(q.due==s.day.day+2 and cash==s.day.cash and (staged=="" or not s.inv.items.has(staged)),"确认只扣原件，等签收再付")
	var after:Dictionary=s.inv.dump()
	_double_click(UI.NEXT.get_center())
	check(q.post(s)!="" and s.inv.dump()==after and cash==s.day.cash,"寄出后重复无效")
	s.day.day+=2
	q.morning(s)
	check(q.unread and q.reply()==(job.reverse if index==0 else job.letter),"按封口时的朝向回信")
	var delivered:Dictionary=q.dump()
	var note=Parcel.new()
	check(note.restore(delivered) and note.reply()==q.reply(),"重读回信不改变内容")
	note.take_out(job.order[0])
	check(note.dump()==delivered,"回信不能退取原件")
	delivered.layout.clear()
	check(not Parcel.new().restore(delivered),"缺失寄出时的实物状态必须拒读")
	ui._refresh()
	await shot("reply-%d"%index)
	key(KEY_ESCAPE)

func samples()->void:
	game=load("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	await process_frame
	for i in 4: await _sample(i)
	game.queue_free()
	await process_frame

func run() -> void:
	parcels()
	if "--rules" not in OS.get_cmdline_user_args():
		await page()
		await samples()
		await _poses()
	print("Parcel ",checks," checks, ",errors," failed")
	quit(int(errors>0))
