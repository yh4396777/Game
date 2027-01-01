extends "res://tests/wing_routes.gd"
## 地图上的链、投衣口与排水管。持握不暂停巡逻，手里换过的穿戴件不能继续扣。
const Step=preload("res://tests/shop_gesture.gd")
const Grip=preload("res://world/working_passage.gd")
const HERE:={Routes.CHAIN:"pump",Routes.DRAIN:"sewer_store",Routes.CHUTE:"dorm_watch"}
var worst:=0.

func equip_path(id:String)->String:
	var inv=g.s.inv
	var k:="boots" if id==Routes.DRAIN else "gloves"
	var uid:String=inv.add(k,"bag",70,Goods.BRAID if id==Routes.CHAIN else "柜台")
	if not uid: return ""
	if id==Routes.CHAIN: inv.items[uid].braided=true
	if inv.equip(uid)!="": return ""
	return uid

func _go(id:String,offset:int)->void:
	var s=g.s
	var gate:Dictionary=s.harbor.trail.gates(HERE[id])[id]
	place(HERE[id],int(gate.x)+offset,Sections.floor_at(HERE[id],gate))
	g.notice.hide()
	settle(23)
	check(g.world.nearby()==id,"落脚 "+id+" "+str(offset))

func _motion(id:String,dx:int)->void:
	start(5)
	var s=g.s
	g._apply_access({"show_keys":false,"quiet_motion":dx==0,"large":dx>0,"ink":dx<0})
	g.world.markers=false
	var uid:=equip_path(id)
	check(uid!="","穿好装备")
	if uid=="": return
	_go(id,dx)
	var here:Dictionary=Routes.wear_offer(s,id)
	if not here:
		check(false,id+" 门前未读到穿着")
		return
	var mark:=HERE[id] as String
	var t=s.harbor.trail
	var other:=id.trim_prefix("trail_")
	var gate:Dictionary=t.gates()[id]
	var place_before:Vector2=s.feet
	check(not g.panel.visible and not g.grip.visible and g.world.goal=="","关标记，没有提前报价或代走")
	check(t.cross(id,s)<0 and t.at==mark and s.inv.items.has(uid),"不带装备原件的动作不能通过")
	if dx==0: await shot(mark+"-near")
	var air:float=s.run.remaining
	gate_key(true)
	settle(21)
	var arm=g.world.building._cross_arm
	check(g.grip.held==id and not g.panel.visible and g.grip.visible and here.name in g.grip.accessibility_name,"只在现场说磨损")
	check(arm!=null and arm.contact,"手抓住实物 "+mark)
	if arm:
		worst=maxf(worst,arm.error_px)
		check(arm.error_px<2.6,"手掌偏移 %s %d %.2f px"%[mark,dx,arm.error_px])
	check(g.grip.progress>0.4 and g.grip.progress<.7 and s.run.remaining<air and t.at==mark and Wear.left(s.inv.items[uid])==here.left,"半路仍在原位，现场走时")
	await shot(mark+"-grip-"+str(dx))
	key(KEY_ESCAPE)
	gate_key(false)
	settle(2)
	check(not g.panel.visible and g.grip.held=="" and not g.world.building._cross_arm and s.feet==place_before and t.at==mark and Wear.left(s.inv.items[uid])==here.left,"收手回到原位")
	gate_key(true)
	settle(29)
	g._background(true)
	gate_key(false)
	g.command("sewer_cross")
	g.command("chain_cross")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(t.at==mark and not g.grip.held and Wear.left(s.inv.items[uid])==here.left,"失焦不扣")
	gate_key(true)
	settle(25)
	var spare:=equip_path(id)
	check(spare!="" and spare!=uid,"换同款")
	if spare=="": return
	settle(28)
	gate_key(false)
	check(t.at==mark and Wear.left(s.inv.items[spare])==here.left and Wear.left(s.inv.items[uid])==here.left,"换件即放手")
	check(t.cross(id,s,here.action)<0 and t.at==mark,"旧动作不得借新装备通过")
	key(KEY_E)
	check(g.grip._ready_key and g.grip.focus_id==id,"短按先察看")
	key(KEY_ESCAPE)
	check(t.at==mark and not g.grip.held,"不借道")
	if dx==0:
		var start_at:Vector2=g.world.stage.to_global(g.world.pin(id))
		var dir:Vector2=g.grip.AXIS[id]
		Step.mouse(g,start_at,true)
		Step.move(g,start_at+dir*101.)
		check(g.grip.progress==1. and t.at==mark,"拖到位没有提前穿过")
		Step.mouse(g,start_at+dir*101.,false)
	elif dx>0:
		key(KEY_E)
		key(KEY_ENTER)
	else: Step.hold(g)
	check(t.at==other and not t.opened.has(gate.latch) and Wear.left(s.inv.items[spare])==here.left-1,"扣一次耐久，留闩在另一边 "+id)
	if t.at!=other: return
	g.command("chain_cross")
	g.command("sewer_cross")
	check(t.at==other and Wear.left(s.inv.items[spare])==here.left-1,"重复输入不反穿")
	settle(31)
	if dx==0: await shot(mark+"-past")
	s.harbor.cross(s,"trail_"+mark)
	check(t.at==mark and t.opened.has(gate.latch),"反面拔闩 "+id)
	s.harbor.cross(s,id)
	check(t.at==other and Wear.left(s.inv.items[spare])==here.left-1,"再走不磨损")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for id in HERE:
		for offset in [0,-30,30]: await _motion(id,offset)
	g.queue_free()
	await create_timer(.35).timeout
	print("Route wear ",checks," checks, ",failed," failed, contact ",worst," px")
	quit(int(failed>0 or checks<180))
