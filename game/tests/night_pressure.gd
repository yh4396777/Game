extends "res://tests/trail_access.gd"
## 一次真实的取货、撞门、躲闪、抢落和取回。存档分支不触碰玩家目录。
const Load=preload("res://pack/return_load.gd")
const Mode=preload("res://world/locomotion.gd")
const Goods=preload("res://shop/landed_goods.gd")
const PUMP:="trail_box_pump"
const GROUND:="ground_"+PUMP

func branch(s):
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"当晚读档 "+copy.restore_issue)
	return copy

func _pace() -> void:
	start(4)
	var s=g.s
	var start_x:float=s.feet.x
	g.step(.1,1,Mode.RUN)
	var empty:float=s.feet.x-start_x
	check(absf(empty-33.2)<.01 and Load.pace(s)==s.body.pace(),"轻装不影响原速")
	for i in 3: check(s.inv.add("metal","bag",80,"旧货")!="","装入重物")
	var partial:=Load.pace(s)
	for i in 4: check(s.inv.add("cup","bag",80,"旧货")!="","填满背包")
	check(s.inv.weight()==s.inv.limit() and partial>Load.pace(s) and partial<s.body.pace(),"随负重逐渐放慢")
	start_x=s.feet.x
	g.step(.1,1,Mode.RUN)
	check(absf(s.feet.x-start_x-empty*.76)<.01,"实际位移按满载速度")
	s.finish(true)
	check(Load.pace(s)==s.body.pace(),"回店恢复通常步速")

func _sound() -> void:
	start(4)
	var s=g.s
	var r=s.run
	for trial in [[57.,false,false],[332.,false,true],[57.,true,false]]:
		r.prepare(480,[300,1],[1],[],true)
		r.grace=0.
		var guard:Dictionary=r.patrols[0]
		guard.dir=1
		guard.x=900.
		r.tick(.01,700.,1,trial[1])
		r.tick(.01,700.+trial[0]*.01,1,trial[1])
		check((guard.sense.task=="listen")==trial[2],"脚步音量 "+str(trial))
	for i in 3: s.inv.add("metal","bag",80,"旧货")
	r.prepare(480,[300,1],[1],[],true)
	var guard:Dictionary=r.patrols[0]
	guard.dir=1
	guard.x=900.
	r.tick(.01,700.,1,false)
	r.tick(.01,700.44,1,false)
	check(guard.sense.task=="listen","重物晃动传得更远")
	r.noise(808.,2)
	check(absf(guard.sense.point-700.44)<.01,"隔层响动无效")
	r.noise(700.,1)
	r.tick(.4,700.,1,false)
	check(guard.sense.task=="search" and guard.x<900.,"寻声靠近")

func _safeguards(s,id:String) -> void:
	var inv=s.inv
	var item:Dictionary=inv.items[id]
	var prior:Dictionary=inv.dump()
	check(inv.spill_find(id,PUMP) and prior==inv.dump(),"预警本身不改变库存")
	for flag in ["personal","marked","lock"]:
		item[flag]=true
		check(not inv.spill_find(id,PUMP,true),"保护 "+flag)
		item.erase(flag)
	for tag in ["order","order_tags","cost"]:
		item[tag]={"order":"x","order_tags":["x"],"cost":12}[tag]
		check(not inv.spill_find(id,PUMP,true),"保护 "+tag)
		item.erase(tag)
	inv.hold(id)
	check(not inv.spill_find(id,PUMP,true),"手持物不被抢走")
	inv.hold("")
	check(inv.move(id,GROUND)!="" and inv.items[id].loc=="bag","不放宽手动跨箱移动")
	var brought:String=inv.add("metal","bag",40,"自带")
	check(brought!="" and not inv.spill_find(brought,PUMP,true),"保护随身旧货")
	var rare:String=inv.add("old_map",PUMP,80,"原件")
	check(rare!="" and inv.move(rare,"bag")=="" and not inv.spill_find(rare,PUMP,true),"保护剧情原件")
	for goods in [["oilskin",Goods.PRINT_BIN,Goods.PRINT_SOURCE],["cord",Goods.BERTH,"引船桩"]]:
		var unique:String=inv.add(goods[0],goods[1],80,goods[2])
		check(unique!="" and inv.move(unique,"bag")=="" and not inv.spill_find(unique,PUMP,true),"保护专用材料 "+goods[0])
	while inv.add("screw",GROUND,70,"占位")!="": pass
	check(not inv.spill_find(id,PUMP,true) and item.loc=="bag","满格不覆盖、不删除")

func _avoid(s,id:String) -> void:
	var r=s.run
	r.tick(2.,s.feet.x,s.level,false)
	check(r.last_alert and r.snatch_warning!="" and not r.last_hit,"读档和长帧必须重发完整警告")
	check(r.evade(s.feet.x,s.level,1),"警告后允许闪开")
	r.tick(1.6,s.feet.x,s.level,false)
	check(r.health==3 and s.inv.items[id].loc=="bag","闪避免伤且不丢物")

func _interrupt(searching:bool) -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	t.arrive("laundry")
	t.doors.laundry="smash"
	place("pump",895 if searching else 555,1)
	var r=s.run
	var guard:Dictionary=r.patrols[0]
	r.grace=0.
	guard.x=s.feet.x+(235. if searching else 96.)
	guard.dir=1 if searching else -1
	var scrap:String=s.inv.add("cord",t.LAUNDRY_BOX,72,"晾衣巷 · 旧料自取盒")
	check(scrap!="" and s.inv.move(scrap,"bag")=="","已有本趟搜获物")
	var stock:Array=s.inv.list_at(PUMP)
	key(KEY_E)
	if searching:
		check(g.panel.page=="pack" and g.panel.pack.in_container(),"在背对值守者时开始翻找")
		g.step(1./60.)
		check(guard.sense.task=="listen","开柜响声引来背对玩家的值守者")
	else:
		check(g.world.gate_work.get("action")=="drain","从泵房侧钻渠")
	var warned:=false
	for i in 240:
		g.step(1./60.)
		if r.snatch_warning!="":
			warned=g.notice.visible and r.snatch_warning==g.notice.text
			if searching: check(g.panel.page=="pack","柜前预警未强制关闭")
			await shot("grab-in-pack" if searching else "grab-at-drain")
		if r.last_hit: break
	check(warned and r.last_hit and r.spill_line!="" and g.notice.text==r.spill_line,"现场受击只提示实际掉落")
	check(not g.panel.visible and g.world.gate_work.is_empty() and t.at=="pump","中断翻找或钻渠，仍留在原街")
	check(s.inv.list_at(PUMP)==stock and s.inv.items[scrap].loc==GROUND,"未拿的货仍在柜内，包中旧料落地")
	settle(15)
	check(r.health==2 and s.inv.list_at(GROUND).size()==1,"中断不会重复扣伤和掉落")

func _trip() -> void:
	start(2)
	var s=g.s
	var t=s.harbor.trail
	cross_edge(1,"laundry")
	approach(t.LAUNDRY_BOX)
	check(g.panel.page=="pack" and g.panel.pack.in_container(),"晾衣巷打开旧料盒")
	if g.panel.page!="pack": return
	settle(380)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(s.inv.pending_loot().size()>=2,"晾衣巷实物入包")
	approach("trail_pump")
	key(KEY_DOWN)
	gate_key(true)
	settle(54)
	gate_key(false)
	check(t.at=="pump" and t.doors.get("laundry")=="smash","撞门进入泵房")
	if t.at!="pump": return
	for i in 120:
		if s.run.snatch_warning!="": break
		g.step(1./60.)
	check(s.run.last_alert and s.run.snatch_warning!="" and g.notice.text==s.run.snatch_warning,"警告点明受威胁的物件")
	if s.run.snatch_warning=="": return
	await shot("grab-warning")
	var id:String=s.run._snatch.id
	var source:Array=s.inv.field.sources[id].duplicate()
	var count:int=s.inv.pending_loot().size()
	_avoid(branch(s),id)
	_safeguards(branch(s),id)
	var changed=branch(s)
	changed.run.tick(.1,changed.feet.x,1,false)
	changed.inv.items[id].lock=true
	changed.run.tick(3.,changed.feet.x,1,false)
	check(changed.run.last_hit and changed.inv.pending_loot().size()==count,"预警后的保护生效，不改抢别件")
	var escape=branch(s)
	escape.run.tick(.1,escape.feet.x,1,false)
	escape.run.tick(3.,escape.feet.x,2,false)
	check(escape.run.health==3 and escape.inv.pending_loot().size()==count,"异层无命中")
	settle(45)
	check(s.run.health==3 and s.inv.items[id].loc=="bag","保留反应时间")
	for i in 150:
		g.step(1./60.)
		if s.run.last_hit: break
	check(s.run.last_hit and s.run.health==2 and s.run.spill_line!="" and g.notice.text==s.run.spill_line,"撞上才受伤并说明掉落处")
	check(s.inv.items[id].loc==GROUND and s.inv.pending_loot().size()==count-1 and s.inv.field.sources[id]==source,"只抢落一件且保留原来处")
	if s.inv.items[id].loc!=GROUND: return
	check("散落物" in s.harbor.TrailRun.places(s)[PUMP][2],"箱旁地面有散落物")
	await shot("grab-ground")
	var back=branch(s)
	back.finish(true)
	check(back.inv.items[id].loc==GROUND and back.inv.items[id].home=="","没取回不算带回")
	var saved=branch(s)
	check(saved.inv.move(id,"bag")=="" and saved.inv.items[id].home==source[0],"重捡归入原来源")
	saved.finish(false)
	check(saved.inv.items[id].loc==source[0],"捡回后撤退仍按旧规则退到来源")
	settle(20)
	approach(PUMP)
	check(g.panel.page=="pack" and g.panel.pack._other_hold()==GROUND,"走到柜边能找回原件")
	if g.panel.page!="pack": return
	key(KEY_PAGEDOWN)
	check(g.panel.pack._loc==GROUND,"键盘进入散落物格")
	await shot("grab-recover")
	key(KEY_F)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(s.inv.items[id].loc=="bag" and s.inv.items[id].home==source[0] and s.inv.pending_loot().size()==count,"重复拿取不复制实物")
	restore_probe("捡回")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_pace()
	_sound()
	await _trip()
	await _interrupt(true)
	# 合上柜门用渲染帧计时。切换测试场景前让残余动画结束。
	if DisplayServer.get_name()!="headless": await create_timer(.35).timeout
	await _interrupt(false)
	g.queue_free()
	await process_frame
	print("Night pressure ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<80))
