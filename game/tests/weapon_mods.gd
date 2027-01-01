extends "res://tests/field_gear.gd"
## 改造从原背包菜单进入，使用真实库存和遭遇时钟。
const Mods=preload("res://pack/weapon_mods.gd")
const Landed=preload("res://shop/landed_goods.gd")

func shop_weapon(kind:String) -> String:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=9
	s.day.hour=18
	s.day.shop="closed"
	s.day.cash=860
	s.flow.acknowledged=9
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	var uid:String=s.inv.add(kind,"bag",68,"废线夜市")
	check(uid!="","武器已入包 "+kind)
	s.inv.items[uid].uses_left=11
	return uid

func provide(inv,key:String) -> Array:
	var ids:=[]
	for kind in Mods.PARTS[key].need:
		var uid:String=inv.add(kind,"bag",56,"回收零件")
		check(uid!="","零件入包 "+kind)
		ids.append(uid)
	return ids

func restore_test(s,uid:String,key:String):
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var good=Session.new()
	check(good.restore(saved) and good.inv.items[uid].tune==key,"改造续玩 "+key)
	var bad:Dictionary=s.inv.dump()
	bad.items[uid].erase("tune")
	check(not Session.new().inv.restore(bad),"缺少改造字段拒读")
	for value in ["sight" if s.inv.items[uid].kind=="fire_axe" else "wrap","unknown",2]:
		bad.items[uid].tune=value
		check(not Session.new().inv.restore(bad),"改造与武器不符拒读")
	return good

func field_test(s,uid:String,key:String) -> void:
	var gun:bool=key in Mods.OPTIONS.slug_pistol
	check(s.inv.equip(uid)=="","穿戴改造原件")
	if gun: check(s.inv.add("pellet","bag",54,"气枪弹")!="","装入一发弹")
	check(s.enter("trail")=="","出发试用")
	place("laundry",710,1)
	var keeper=g.world.building.keeper
	settle(12)
	check(keeper.parcel and keeper.parcel.get_meta("tune")==key,"改造件出现在手持模型 "+key)
	await shot("weapon-"+key+"-field")
	var r=s.run
	var x:float=s.feet.x
	var level:int=s.level
	var gap:float={"haft":181.,"wrap":140.,"sight":420.,"brace":178.}[key]
	var actor:={"x":x+gap,"floor":level,"gone":false,"peaceful":false,"state":"rush" if key=="brace" else "walk","delay":.5,"dir":-1}
	r.encounter.cancel()
	r.patrols=[actor]
	if not gun: r.patrols.append({"x":x+245,"floor":level,"gone":false,"peaceful":false,"state":"walk","delay":0.,"dir":1})
	check(r.pulse(x,level)=="",key+" 发动攻击")
	check(Gear.left(s.inv.items[uid])==10 and s.carried("pellet").is_empty(),"耗用一次，不赠弹、不返耐久")
	check(r.encounter.dump().tune==key,"动作锁定起手配件")
	var bad:Dictionary=r.dump()
	bad.encounter.tune="wrap" if gun else "sight"
	check(not Session.Run.new().restore(bad),"拒绝前摇期间错配的改装")
	check(s.inv.unequip("武器")=="" and not Mods.available(s,s.inv.items[uid]),"出门不能改造")
	var loaded=restore_test(s,uid,key)
	if loaded.run.patrols.is_empty(): return
	var run=loaded.run
	var target:Dictionary=run.patrols[0]
	run.encounter.step(run,.36,x,level)
	check(run.encounter.landed and target.get("marks")==2,key+" 中途换手读档后仍按起手射程命中")
	check(Gear.left(loaded.inv.items[uid])==10 and run.encounter.dump().tune=="","衔接不二次扣费")
	if not gun:
		check((run.patrols[1].get("sense",{}).get("task")=="listen")== (key=="haft"),key+" 远处守卫实际听声范围")
	elif key=="brace":
		check(target.state=="rest" and target.delay>.8,"稳固托打断冲刺")
	loaded.finish(true)
	var fee:=Gear.fee(loaded,loaded.inv.items[uid])
	check(fee>0 and Gear.repair(loaded,uid,fee)=="" and loaded.inv.items[uid].tune==key,"修理保留改件")

func exercise_part(kind:String,key:String,keyboard:bool) -> void:
	var uid:=shop_weapon(kind)
	var s=g.s
	var it:Dictionary=s.inv.items[uid]
	var ids:=provide(s.inv,key)
	var first:=Mods.offer(s,it,key)
	var before:int=s.day.cash
	g._sync(true)
	settle(4)
	key(KEY_B)
	var p=g.panel.pack
	if not p:
		check(false,"打开改造页")
		return
	gear_menu(p,uid,keyboard)
	gear_action(p,"modify",keyboard)
	check(p._menu.size()==3,"两种配件与返回")
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(p._menu.is_empty() and s.inv.items.has_all(ids) and it.tune=="","失焦不扣料")
	gear_menu(p,uid,keyboard)
	gear_action(p,"modify",keyboard)
	key(KEY_ESCAPE)
	check(s.inv.items.has_all(ids) and p._menu.any(func(r):return r[0]=="modify"),"返回到原武器")
	key(KEY_ESCAPE)
	gear_menu(p,uid,keyboard)
	gear_action(p,"modify",keyboard)
	if key in ["haft","sight"]: await shot("weapon-"+key+"-choice")
	gear_action(p,"fit/"+key,keyboard)
	check(it.tune==key and Mods.PARTS[key].name in Gear.detail(it),"原件已改造并可查看 "+key)
	check(ids.all(func(id):return not s.inv.items.has(id)) and it.q==68 and it.uses_left==11 and s.day.cash==before,"只扣材料保留品质、耐久和现金")
	check(Mods.fit(s,first)!="" and Mods.offer(s,it,key).is_empty(),"重复输入不重新结算")
	key(KEY_ESCAPE)
	await field_test(s,uid,key)

func stale() -> void:
	var uid:=shop_weapon("fire_axe")
	var s=g.s
	var it:Dictionary=s.inv.items[uid]
	var ids:=provide(s.inv,"wrap")
	var quote:=Mods.offer(s,it,"wrap")
	var first:Dictionary=s.inv.items[ids[0]]
	for flag in ["personal","lock","marked","order_tags","order"]:
		if flag=="order": first[flag]="test"
		elif flag=="order_tags": first[flag]=["test"]
		else: first[flag]=true
		check(Mods.fit(s,quote)!="" and it.tune=="" and s.inv.items.has_all(ids),"保护已占用的材料 "+flag)
		first.erase(flag)
	s.inv.remove(ids[0])
	var replacement:String=s.inv.add(first.kind,"bag",first.q,first.origin)
	check(Mods.fit(s,quote)!="" and s.inv.items.has(replacement) and s.inv.items.has(ids[1]),"同类替代品不冒用旧报价")
	check(Mods.fit(s,Mods.offer(s,it,"wrap"))=="","材料齐备可改")
	provide(s.inv,"haft")
	check(Mods.fit(s,Mods.offer(s,it,"haft"))=="" and it.tune=="haft" and s.inv.list_at("bag").all(func(a):return a.kind not in ["oilskin","cloth"]),"更换仅留一种，旧料不返")

func printed_material(mode:String) -> void:
	var uid:=shop_weapon("fire_axe")
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	var s=g.s
	var f=s.facilities
	var axe:Dictionary=s.inv.items[uid]
	var special:String=s.inv.add("oilskin","bag",60,Landed.PRINT_SOURCE)
	var print_cloth:Dictionary=s.inv.items[special]
	print_cloth.landed_from=Landed.PRINT_BIN
	var cloth:String=s.inv.add("cloth","bag",60,"衣柜")
	var cord:String=s.inv.add("cord","bag",60,"衣柜")
	check(not s.skills.available(s,["oilskin"]) and not s.stitch.available(s,"oilskin"),"自动选料和夜班裁衣不动蓝印油布")
	check(f.available(s,{"oilskin":1}).is_empty() and f.Production._protected(s,print_cloth),"配齐一批和自动补货都不取蓝印油布")
	check(f.check(s,{"oilskin":1},[special])=="" and s.inv.sellable(print_cloth),"手动投料和销售仍可选原件")
	s.local_trade.progress.R=3
	s.market.introduce(s,"clerk","油布")
	s.local_trade.dates.R=s.day.day-1
	s.flow.flags.street_R=true
	check(s.local_trade.tailoring(s).need==["oilskin"] and s.local_trade.shopping(s,"R",[])==["oilskin"],"裁缝代做要另备普通油布")
	var blocked:=Mods.offer(s,axe,"wrap")
	check(blocked.lack=="普通油布" and Mods.fit(s,blocked)!="" and s.inv.items.has_all([cloth,special]),"斧头软包缺普通油布，蓝印油布不动")
	if mode=="large": s.inv.remove(cloth)
	g._sync(true)
	settle()
	key(KEY_B)
	var p=g.panel.pack
	gear_menu(p,uid,false)
	gear_action(p,"modify",false)
	key(KEY_DOWN)
	await shot("wrap-missing-"+mode)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	if mode=="large": s.inv.add("cloth","bag",60,"衣柜")
	var plain:String=s.inv.add("oilskin","bag",71,"旧货行")
	check(f.available(s,{"oilskin":1})==[plain] and s.stitch.available(s,"oilskin")[0].id==plain,"普通油布可自动选取")
	var bill:Dictionary=s.local_trade.tailoring(s)
	check(bill.need.is_empty() and plain in bill.ids and cord in bill.ids and special not in bill.ids,"代做只取普通油布")
	check(s.local_trade.sew_at_counter(s,bill)!="" and s.inv.items.has_all([special,plain,cord]),"邮差不在场，报价不等于换衣")
	check(Mods.fit(s,Mods.offer(s,axe,"wrap"))=="" and s.inv.items.has(special) and not s.inv.items.has(plain),"软包只消耗普通油布")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for mode in ["large","ink","normal"]: await printed_material(mode)
	stale()
	for kind in Mods.OPTIONS:
		for mod in Mods.OPTIONS[kind]: await exercise_part(kind,mod,mod in ["wrap","sight"])
	print("Weapon mods ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0 or checks<140))
