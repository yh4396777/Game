extends "res://tests/sorting.gd"
## 只从分洪闸实际物件出票。整卖、拆铜、装店、改装分别从同一个隔离快照开始。
const Power=preload("res://raid/dynamo.gd")
const Load=preload("res://pack/return_load.gd")
var snapshot:Dictionary
var uid:String
var wire:String
var kit:String

func _branch(data:Dictionary)->Session:
	var s:=Session.new()
	check(s.restore(JSON.parse_string(JSON.stringify(data))),"续玩 "+s.restore_issue)
	return s

func _find()->void:
	start(8)
	var s=g.s
	g._apply_access({"show_keys":false})
	g.world.markers=false
	place("sluice",927,Sections.sections.sluice.box)
	var loc:=Goods.SLUICE
	var items:Array=s.inv.list_at(loc).filter(func(it):return it.kind=="dynamo")
	check(items.size()==1,"分洪闸值班柜首件")
	if not items: return
	var stock:Dictionary=items[0]
	uid=stock.id
	s.inv.items[uid].q=80
	var where:=Vector2i(stock.x,stock.y)
	check(stock.origin==Goods.SOURCE and "排水渠" in Load.preview(s,stock),"辨认来源、窄口限制")
	g.notice.hide()
	await shot("dynamo-cabinet")
	place("sluice",1017,Sections.sections.sluice.box)
	key(KEY_E)
	check(g.panel.pack and g.panel.pack.search,"现场开柜")
	for i in 500:
		if not g.panel.pack or not s.inv.field.concealed(uid): break
		g.step(.075)
	if not g.panel.pack: return
	check(not s.inv.field.concealed(uid) and s.inv.items[uid].loc==loc,"翻找不会代拿")
	g.panel.pack._center_on(uid)
	g.panel.pack._quick(uid)
	check(s.inv.items[uid].home==loc and Load.blocked_drain(s)!="","原件入包")
	g.panel.pack._put_back(uid)
	var returned:Dictionary=s.inv.items[uid]
	check(returned.loc==loc and Vector2i(returned.x,returned.y)==where and returned.q==80,"原位放回不扣")
	key(KEY_ESCAPE)
	place("sluice",1017,Sections.sections.sluice.box)
	check(s.inv.move(uid,"bag")=="" and not Sort.quote(s,uid,"strip"),"同夜重访，带回前不能变卖")
	var failed_run:=_branch(s.dump())
	failed_run.finish(false)
	check(failed_run.inv.items[uid].loc==loc and failed_run.inv.items[uid].q==80 and not failed_run.inv.items[uid].has("landed_from"),"撤回不结算")
	s.finish(true)
	check(s.inv.items[uid].landed_from==loc and s.inv.items[uid].q==72 and not Sort.quote(s,uid,"sell"),"仅成功撤离受潮一次，当晚不能交货")
	check(s.close_day()=="","过夜分料")
	var plan:=Sort.quote(s,uid,"pack")
	check(plan.get("error","")!="" and "缺" in plan.error,"缺料时保留整机")
	g._sync(true)
	g.show_page("desk","sort:0:"+uid)
	await shot("dynamo-missing")
	g.panel.clear()
	kit=s.inv.add("kit","bag",69,"备用")
	wire=s.inv.add("wire","bag",61,"旧柜")
	check(kit!="" and wire!="","补齐电刷和线")
	snapshot=s.dump().duplicate(true)

func _routes()->void:
	for action in Sort.ENGINE_USES:
		var s:=_branch(snapshot)
		var quotes:={}
		for intent in Sort.ENGINE_USES:
			quotes[intent]=Sort.quote(s,uid,intent)
			check(quotes[intent].get("error","没有报价")=="","报价 "+intent)
		var cash:int=s.day.cash
		var energy:int=s.power.energy
		var plan:Dictionary=quotes[action]
		if not plan: return
		s.inv.items[uid].personal=true
		check(Sort.commit(s,plan)!="" and s.inv.items.has(uid),"留用拒绝旧报价")
		s.inv.items[uid].erase("personal")
		if action in ["upkeep","pack"]:
			s.inv.items[kit].q=50
			check(Sort.commit(s,plan)!="" and s.inv.items.has(kit),"辅料改变取消交易")
			s.inv.items[kit].q=69
		var why:=Sort.commit(s,plan)
		check(why=="" and not s.inv.items.has(uid),"去向 "+action+" "+why)
		for old in quotes.values(): check(Sort.commit(s,old)!="","旧报价不能重用")
		check(s.day.cash==cash+plan.get("coins",0),"实际入账")
		check(s.inv.items.has(kit)==(action in ["sell","strip"]) and s.inv.items.has(wire)==s.inv.items.has(kit),"只扣实际辅料")
		var restored:=_branch(s.dump())
		check(restored.power.energy==energy+int(action=="upkeep"),"过账后储能")
		if action=="strip":
			var parts:=restored.inv.owned().filter(func(it):return it.origin=="分洪闸 · 旧机绕组")
			check(parts.size()==3 and parts.all(func(it):return it.q==72 and it.material=="旧发电机"),"保留拆件品相")
			check(parts.filter(func(it):return it.kind=="wire").size()==2 and parts.filter(func(it):return it.kind=="coil").size()==1,"两束线和一只线圈")
			_assemble(restored,parts)
		if action=="upkeep":
			check(restored.bench.generator.id==uid,"机座上的旧机仍记原件号")
			restored.bench.charge(restored)
			check(restored.power.energy==energy+1,"读档当日不补充")
			var bad:Dictionary=restored.dump().duplicate(true)
			bad.bench.generator.erase("last")
			check(not Session.new().restore(bad),"缺供电日戳拒绝")
			bad=restored.dump().duplicate(true)
			bad.bench.generator.id=restored.inv.items.keys()[0]
			check(not Session.new().restore(bad),"同时在包里和机座拒绝")
			restored.day.day+=1
			restored.bench.charge(restored)
			restored.bench.charge(restored)
			check(restored.power.energy==energy+2,"次日只充一格")
	var full:=_branch(snapshot)
	check(full.inv.move(uid,"shelf")=="","旧机离包")
	for i in 100:
		if full.inv.add("wire","bag",62,"线束")=="": break
	var before:Dictionary=full.inv.dump().duplicate(true)
	check(Sort.commit(full,Sort.quote(full,uid,"strip"))!="" and full.inv.dump()==before,"装不下时原机、库存与货号都不动")

func _assemble(s,parts:Array)->void:
	# 只注入建台的资金、物料及灯泡。两次开工均用这台旧机实际拆出的原件。
	var f=s.facilities
	s.flow.rank=3
	s.day.cash=4000
	s.market.flags.shop_rank=3
	for n in 3: s.inv.upgrade_bag()
	s.level=1
	s.feet=Vector2(1164,615)
	check(f.buy(s,"bench")=="","购置装配台")
	var inputs:=[]
	for kind in ["metal","metal","wire","electronic"]:
		inputs.append(s.inv.add(kind,"bag",73,"工棚"))
	check(f.place(s,"bench",inputs,1164,1,1,false)=="","实际建台")
	var machine:="unit_%d"%f.serial
	if not f.units.has(machine): return
	var w:=parts.filter(func(it):return it.kind=="wire")
	var coil:=parts.filter(func(it):return it.kind=="coil")
	var electronic:=""
	for line in ["parts","lamp"]:
		var bill:=[w[0].id,coil[0].id] if line=="parts" else [w[1].id,electronic,s.inv.add("bulb","bag",70,"灯泡")]
		var error:String=f.start(s,machine,line,bill)
		check(error=="" and bill.all(func(id):return not s.inv.items.has(id)),"装配耗原物 "+line+error)
		if error!="": return
		for i in 2:
			s.day.day+=1
			f.next_day(s,"晴天")
		check(f.claim(s,machine)=="","领取 "+line)
		if line=="parts":
			electronic=s.carried("electronic").get("id","")
			check(electronic!="","电子零件入包")
	check(not s.carried("lamp").is_empty(),"两束线和线圈最终做成电灯")

func _desk()->void:
	var s=g.s
	var addr:="sort:0:"+uid
	for mode in ["normal","large","ink"]:
		g._apply_access({"large":mode=="large","ink":mode=="ink","show_keys":false})
		g._sync(true)
		g.show_page("desk",addr)
		_paper()
		await shot("dynamo-"+mode)
		var action:String={"large":"strip","normal":"pack","ink":"upkeep"}[mode]
		press("desk/"+addr+":"+action)
		_paper()
		await shot("dynamo-"+action)
		key(KEY_ESCAPE)
		check(s.inv.items.has(uid) and g.panel.arg==addr,"复核返回原件")
	press("desk/"+addr+":upkeep")
	press("desk_do/sort:"+uid+":upkeep")
	check(s.bench.generator.get("id","")==uid,"鼠标安装")
	g.panel.clear()
	s.level=2
	s.feet=Vector2(500,465)
	g._sync(true)
	settle(80)
	await shot("dynamo-installed")
	s=_branch(snapshot)
	g.s=s
	g.world.s=s
	g.panel.s=s
	g.hud.s=s
	g._sync(true)
	g.show_page("desk",addr)
	press("desk/"+addr+":pack")
	var cmd:="desk_do/sort:"+uid+":pack"
	var accept:=button(cmd)
	if not accept: return
	accept.grab_focus()
	key(KEY_ENTER)
	g.command(cmd)
	check(Power.carried(s)!="" and s.inv.count_kind("field_dynamo")==1 and s.bench.generator.is_empty(),"键盘改装只做一台")
	g.panel.clear()

func _travel()->void:
	var s=g.s
	var id:=Power.carried(s)
	if id=="": return
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	check(s.enter("trail")=="","带便携机出门")
	var t=s.harbor.trail
	var gate:Dictionary=t.gates("pump").trail_booth
	place("pump",gate.x,Sections.floor_at("pump",gate))
	g.world.markers=false
	g.notice.hide()
	settle(40)
	await shot("dynamo-tram")
	check(t.Routes.available(s,gate) and t.cross("trail_booth",s)<0,"接电前不能穿过电闩")
	key(KEY_E)
	check(not g.world.gate_work.is_empty(),"开始接线 "+g.world.nearby())
	settle(54)
	await shot("dynamo-contact")
	key(KEY_ESCAPE)
	check(t.at=="pump" and not t.opened.has("tram") and not g.world.gate_work and s.inv.items.has(id),"收手保留便携机和门闩")
	key(KEY_E)
	settle(6)
	g._background(true)
	check(not g.world.gate_work and t.at=="pump","失焦收手")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	key(KEY_E)
	settle(158)
	check(t.at=="booth" and not t.opened.has("tram") and Power.carried(s)==id,"临时接电只借道")
	if t.at=="booth":
		var save:=_branch(s.dump())
		check(Power.carried(save)==id,"带机来路存读")
	var lamp:String=s.inv.add("lamp_oil","bag",80,"旧灯")
	check(lamp!="" and s.inv.hold(lamp)=="" and s.switch_light()=="" and s.torch==lamp and s.lit(),"左手提灯")
	check(s.switch_light()=="" and not s.lit(),"熄灯")
	check(s.switch_light(id)!="" and not s.lit(),"不接收非灯具")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _find()
	if snapshot:
		_routes()
		await _desk()
		await _travel()
	g.queue_free()
	await create_timer(.2).timeout
	print("Dynamo ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<100))
