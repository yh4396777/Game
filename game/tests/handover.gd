extends "res://tests/trail_map.gd"
## 直接布置夜探地点。走近、辨认、取消和确认都走真实场景与面板输入。

func frames(n:int) -> void:
	for i in n: g.step(1./60.)
	g.beat_hud._process(0.)

func kitchen(uid:String) -> void:
	var world=g.world
	var s=g.s
	for id in ["fridge","pantry"]:
		check(world.at_pointer(world.pin(id))==id,"半票在场时能单独点中 "+id)
	# x611 是碗橱的最右交互点。先检查这里的 E，再往半票方向走到两者都够不到的地方。
	check(world.nearby()=="pantry","碗橱边界仍可操作")
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg=="pantry","半票旁按 E 只开碗橱")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.inv.items.has(uid) and s.run.encounter.handover(s).item.id==uid,"收起碗橱不变更待交物件")
	var midpoint:float=(world.places.pantry[0]+world.places.handover[0])*.5
	for i in 30:
		if s.feet.x>=midpoint: break
		g.step(1./60.,1)
	frames(6)
	check(world.nearby()=="","走到碗橱和半票之间的空处")

func visit(site:String,large:bool) -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	check(s.enter("trail")=="","进入夜探")
	s.harbor.trail.arrive(s.harbor.trail.site_segment(site))
	var ferry:=site=="ferry"
	s.harbor.TrailRun._change(s,site,426 if ferry else 611)
	s.run.grace=30.
	g.panel.instant=true
	g._apply_access({"large":large,"ink":large})
	g._sync(true)
	frames(100)
	var e=s.run.encounter
	var offer:Dictionary=e.handover(s)
	check(offer and g.world.places.has("handover"),site+" 有物件可核对")
	if not offer: return
	var suffix:=site+("-large" if large else "")
	var uid:String=offer.item.id
	var title:String=s.inv.info(offer.item.kind).name
	var verb:="handover/"+uid
	if not ferry: kitchen(uid)
	var pin:Vector2=g.world.pin("handover")
	check(g.world.at_pointer(pin)=="handover","半票或小满可点击")
	if ferry: check(g.world.at_pointer(g.world.pin("galley"))=="galley","配餐台仍可单独打开")
	key(KEY_E)
	check(not g.panel.visible and not s.run.carrying() and s.inv.items.has(uid),"远处 E 不交付")
	click(g.world.stage.to_global(pin))
	check(g.world.goal=="handover" and not g.panel.visible,"点击先走到物件前")
	frames(45)
	check(g.panel.page=="handover" and g.panel.arg==uid and s.inv.items.has(uid) and not s.run.carrying(),"先核对这件实物")
	check(button("back") and button("back").has_focus(),"默认选中取消")
	var text:=""
	if g.panel.card:
		for node in g.panel.card.find_children("*","Label",true,false): text+=node.text
	check(title in text and "收不回" in text,suffix+" 指出具体货物和不可撤回")
	if ferry:
		check("交给小满就收不回了。" in text and "不能闪避。" in text,suffix+" 明示收货人和搬箱时的危险")
		check(text.count("\n")==1,suffix+" 后果和风险各占一整行")
	else: check("住户" in text and "一份" in text,suffix+" 指明一份给住户")
	await shot(suffix+"-offer")
	key(KEY_E)
	check(g.panel.page=="handover" and s.inv.items.has(uid),"重复按 E 不交付")
	key(KEY_ESCAPE)
	g.command(verb)
	frames(12)
	check(not g.panel.visible and s.inv.items.has(uid) and not s.run.carrying(),"取消后失效")
	await shot(suffix+"-site")
	key(KEY_E)
	check(g.panel.page=="handover","键盘打开同一个核对页")
	press("back")
	check(not g.panel.visible and s.inv.items.has(uid),"鼠标取消未扣物件")
	key(KEY_E)
	var loc:String=offer.item.loc
	check(s.inv.move(uid,"bag")=="","模拟核对后原物离开货位")
	check(not e.interact(s.run,uid),"失效的选择不能改交另一件")
	press(verb)
	check(not g.panel.visible and not s.run.carrying() and not s.harbor.searched.has("returned_parcel") and not s.harbor.searched.has("handed"),"过期确认不交货")
	check(s.inv.move(uid,loc)=="","还回原处")
	g._sync()
	frames(6)
	offer=e.handover(s)
	uid=offer.item.id
	verb="handover/"+uid
	key(KEY_E)
	check(g.panel.page=="handover","可以重新核对")
	if large: press(verb)
	else:
		key(KEY_RIGHT)
		key(KEY_ENTER)
	g.command(verb)
	check(not g.panel.visible,"确认后回到原处")
	if ferry:
		check(s.run.carrying() and e.cargo==uid and s.inv.items.has(uid),"只搬核对过的那一箱")
		frames(22)
		check(g.world.facing==1 and g.world.building._handover.contact and g.world.building._handover.error_px<2.,"面向小满，双手贴住箱子")
		await shot(suffix+"-carry")
		var frozen:float=e.time
		g._background(true)
		frames(50)
		g._background(false)
		check(g.paused and e.time==frozen and s.inv.items.has(uid),"失焦不交货")
		key(KEY_ESCAPE)
		key(KEY_W)
		click(g.world.stage.to_global(g.world.pin("galley")))
		check(not g.world.stair and g.world.destination<0 and g.world.goal=="","搬箱时不往楼梯或配餐台去")
		key(KEY_E)
		check(not g.panel.visible and e.cargo==uid,"搬到一半不能再拿下一箱")
		frames(30)
		check(not s.inv.items.has(uid) and s.harbor.searched.get("handed")==1,"交箱一次")
		check(g.notice.visible and "小满收下了" in g.notice.text,"物件交到手后才告知结果")
		g.command(verb)
		frames(45)
		check(s.harbor.searched.get("handed")==1 and not s.run.carrying(),"旧按钮不能交出下一件")
		var goods:Array=e.freight(s)
		for i in goods.size()-1: s.inv.remove(goods[i].id)
		g._sync()
		key(KEY_E)
		press("handover/"+g.panel.arg)
		frames(50)
		check(not g.world.places.has("handover") and not e.handover(s) and g.world.places.has("galley"),"最后一箱交完只剩配餐台")
	else:
		check(not s.inv.items.has(uid) and s.harbor.searched.get("returned_parcel")==uid,"住户只收原件")
		check(not g.world.places.has("handover") and not e.handover(s),"交还之后不再出现半票")
		frames(24)
		await shot(suffix+"-returned")
		click(g.world.stage.to_global(g.world.pin("fridge")))
		frames(90)
		check(g.panel.page=="pack" and g.panel.arg=="fridge","交还后仍能走过碗橱打开冰箱")
		key(KEY_ESCAPE)
	g.queue_free()
	await process_frame

func run() -> void:
	for large in [false,true]:
		for site in ["apartment","ferry"]: await visit(site,large)
	print("Handover ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<80))
