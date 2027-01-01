extends "res://tests/phone_016.gd"
## 从现有夜探库存取货，核对补货占位、制作、签订与交付。日期和营业进度由用例指定。
const Session=preload("res://core/session.gd")
const Food=preload("res://pack/consumables.gd")
const Hand=preload("res://shop/handcraft.gd")
const Plan=preload("res://shop/order_planning.gd")
const Lines=preload("res://shop/order_lines.gd")

func _night(s,date:int,target:String)->void:
	s.day.day=date
	s.day.raid="fresh"
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=date
	s.harbor.morning(s)
	check(s.enter(target)=="","出门 "+target)

func _take(s,loc:String,kind:String)->String:
	for item in s.inv.list_at(loc):
		if item.kind!=kind: continue
		check(s.inv.move(item.id,"bag")=="","装包 "+kind)
		return item.id
	check(false,loc+" 缺 "+kind)
	return ""

func _early()->void:
	var s=Session.new()
	s.new_game(11)
	s.inv.opening_kit=false
	s.flow.stage="trading"
	s.flow.rank=1
	_night(s,2,"trail")
	var t=s.harbor.trail
	s.feet.x=t.gates().trail_laundry.x
	s.harbor.cross(s,"trail_laundry")
	s.feet.x=t.current().door
	s.harbor.cross(s,"path_site")
	check(s.harbor.area=="apartment","晾衣巷进公寓")
	var tank:Array=s.inv.list_at("tank").map(func(i):return i.kind)
	for k in ["raw","water_small","water_large"]: check(k in tank,"留住原本的水 "+k)
	var stock:=["pipe","pipe","seal","filter"]
	for kind in stock: _take(s,"tank",kind)
	_take(s,"tools","metal")
	_take(s,"closet","cloth")
	_take(s,"closet","cord")
	check(s.inv.list_at("closet").any(func(i):return i.kind=="disc_night"),"衣柜留着原来那张唱片")
	s.finish(true)
	check(s.close_day()=="" and s.day.day==3,"次晨")
	for key in ["rain","strain"]:
		var need:Dictionary=s.facilities.PLANS[key][3]
		var ids:Array=s.facilities.available(s,need)
		check(s.facilities.check(s,need,ids,false)=="","首趟取齐 "+key)
	var made:=[]
	for kind in ["patch","gloves"]:
		var plan:=Hand.quote(s,kind)
		check(Hand.make(s,kind,false,plan.ticket,made)=="","用同一批布、绳做 "+kind)
	check(s.inv.count_kind("gloves")==1 and s.inv.count_kind("cord")==0,"手套结算")
	_night(s,5,"trail")
	var fresh:Array=s.inv.list_at("tank").map(func(i):return i.kind)
	check(fresh.count("pipe")==2 and "seal" in fresh and "filter" in fresh,"水箱按三日换货")
	_take(s,"closet","cord")
	s.finish(false)
	check(s.inv.list_at("closet").filter(func(i):return i.kind=="cord").size()==1 and not s.inv.count_kind("cord"),"撤回不复制")

func _street()->void:
	var s=Session.new()
	s.new_game(11)
	s.inv.opening_kit=false
	s.flow.stage="trading"
	s.flow.rank=1
	var t=s.harbor.trail
	var bin:="trail_box_fish"
	_night(s,2,"trail")
	t.arrive("fish")
	s.harbor.TrailRun.populate(s)
	var before:Array=s.inv.list_at(bin)
	check(before.map(func(i):return i.kind)==["fish","bread"],"鱼行有鱼和面包")
	var other:String=s.inv.add("fish",bin,53,"留在原处的包裹")
	var marked:String=s.inv.add("fish",bin,53,before[0].origin)
	s.inv.items[marked].marked=true
	s.finish(true)
	Food.overnight(s.inv,2)
	_night(s,3,"trail")
	t.arrive("fish")
	s.harbor.TrailRun.populate(s)
	check(not s.inv.items.has(before[0].id),"只移走变质的原生鲜鱼")
	for id in [before[1].id,other,marked]: check(s.inv.items[id].loc==bin,"正常食物、其他来源和有标记的物件仍在")
	var seen:Dictionary=s.inv.dump()
	s.harbor.TrailRun.populate(s)
	check(seen==s.inv.dump(),"同夜重进不变")
	s.finish(true)
	for date in [3,4,5]: Food.overnight(s.inv,date)
	_night(s,6,"trail")
	t.arrive("fish")
	s.inv.remove(marked)
	s.inv.remove(other)
	s.harbor.TrailRun.populate(s)
	check(not s.inv.items.has(before[1].id) and s.inv.list_at(bin).size()>0,"旧面包变质后能补货")
	check(s.inv.list_at(bin).all(func(i):return Food.factor(i)>0) and not s.inv.pending_loot(),"新货还在世界里")

func _capture(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	var folder:=OS.get_environment("FOG_FIELD_SUPPLY_SHOTS")
	if folder=="" or DisplayServer.get_name()=="headless": return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"截图 "+label)

func _desk()->void:
	var s=g.s
	s.draw_seed=11
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags.sale_days=2
	s.inv.opening_kit=false
	s.day.day=3
	s.day.cash=100
	s.level=1
	s.feet=Vector2(400,615)
	g._sync(true)
	for mode in ["normal","large","ink"]:
		g.panel.large_type=mode=="large"
		g.panel.deep_ink=mode=="ink"
		g.show_page("facilities","plan:strain")
		check(on_screen("水箱") and on_screen("还差"),"一级先看材料出处和差价")
		check(not on_screen("雨巷") and not on_screen("地下室"),"只有规格，不提前指出没有去过的房间")
		await _capture("strain-"+mode)
	s.day.cash=390
	g.show_page("facilities","plan:strain")
	hit("facility/buy:strain")
	check(s.day.cash==210 and on_screen("水箱"),"买图后仍能查出处")
	g.panel.large_type=true
	g.show_page("facilities","plan:strain")
	await _capture("strain-owned")
	key(KEY_ESCAPE)
	check(s.day.cash==210,"返回不扣费")
	g.panel.clear()

func _bar()->void:
	var s=g.s
	s.flow.rank=2
	s.day.day=40
	s.day.cash=1000
	s.harbor.shortcuts.club=true
	s.market.partners.bar={"source":"葡萄酒","count":2,"misses":0,"next":40}
	check(not s.market.partner_offer(s,"bar").is_empty(),"二级店交过前两批，空仓也能问价")
	s.flow.rank=3
	var o:Dictionary=s.market.partner_offer(s,"bar")
	var accept:="accept:"+str(o.id)
	check(o.kind=="spirits" and o.qty==2 and Plan.estimate(s,o).wait_for_stock,"空仓也看得到烈酒报价")
	for mode in ["normal","large","ink"]:
		g.panel.large_type=mode=="large"
		g.panel.deep_ink=mode=="ink"
		g.show_page("market","partner:bar")
		check(on_screen("云庭会所") and on_screen("先备烈酒") and on_screen("接单收定金"),"缺货时明确去处")
		check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="deal/"+accept),"不能误收定金")
		await _capture("bar-"+mode)
		key(KEY_ESCAPE)
		check(s.day.cash==1000 and s.market.orders.is_empty(),"看报价或返回不接单")
	g.panel.clear()
	check(s.market.execute(s,accept)!="" and s.day.cash==1000,"直接签单也复核")
	_night(s,40,"club")
	var first:=_take(s,"vault","spirits")
	s.finish(true)
	check("明天再谈" in Plan.estimate(s,o).notes.front(),"今天先别签，明天能谈更晚交期")
	check(s.market.execute(s,accept)!="" and s.day.cash==1000,"取货当天晚上才补货，来不及")
	s.day.day=41
	s.day.shop="fresh"
	s.day.raid="fresh"
	s.day.hour=7
	o=s.market.partner_offer(s,"bar")
	g.panel.large_type=true
	g.show_page("market","partner:bar")
	check(o.due==44 and on_screen("2 天后补一瓶"),"已知酒柜能在取货前补一瓶")
	await _capture("bar-batch")
	var bottle:Dictionary=s.inv.items[first]
	var grade:int=bottle.q
	bottle.q=59
	check(s.market.execute(s,accept)!="" and s.day.cash==1000,"低品质烈酒不占合格现货名额")
	bottle.q=grade
	bottle.ml-=1
	check(s.market.execute(s,accept)!="" and s.day.cash==1000,"取货前开过的酒不算整瓶")
	bottle.ml+=1
	hit("deal/"+accept)
	check(s.market.orders.has(o.id) and s.day.cash==1000+o.deposit,"接单只收一次定金")
	check(s.market.execute(s,accept)!="" and s.day.cash==1000+o.deposit,"旧指令不重收")
	g.panel.clear()
	s.day.day=43
	s.harbor.morning(s)
	check("今天补货" in Plan.estimate(s,o).notes.front(),"补货日白天仍可安排当晚取货")
	_night(s,43,"club")
	var second:=_take(s,"vault","spirits")
	s.finish(true)
	s.day.day=44
	s.day.shop="fresh"
	s.day.hour=7
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue=[s.trade._pickup(o)]
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","取货人到店")
	var selection:={}
	for id in [first,second]: check(Lines.choose(s.inv,o,selection,0,id)=="","两瓶都是合格整瓶")
	check(s.market.submit(s,o.id,selection)=="","当面交货")
	check(s.day.cash==1000+o.total and not s.market.orders and s.market.partners.bar.count==3,"只到账一次、买家进入下一单")
	var extra:Dictionary=s.market.partner_offer(s,"bar")
	check(not extra,"同日不多接一单")
	s.day.day=s.market.partners.bar.next
	s.day.shop="fresh"
	s.day.raid="fresh"
	s.harbor.morning(s)
	extra=s.market.partner_offer(s,"bar")
	check(extra.lines[1].kind=="spirits" and Plan.estimate(s,extra).wait_for_stock,"追加的烈酒同样受库存约束")
	s.day.cash=Plan.Stock.FREIGHT+Plan.Stock.STOCK.beer*extra.qty-1
	g.show_page("market","partner:bar")
	check(on_screen("还差 1 G") and on_screen("先备烈酒"),"暂不能接单，订啤酒的预算不算定金")
	await _capture("bar-mixed")

func run()->void:
	_early()
	_street()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.clear()
	g.panel.quiet_motion=true
	await process_frame
	await _desk()
	await _bar()
	g.queue_free()
	await process_frame
	print("Field supply ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<50))
