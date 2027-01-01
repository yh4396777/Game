extends RefCounted
## 只在回归中充当舵手，实际游戏没有代驾、传送或跳过接驳。
const Step=preload("res://tests/shop_gesture.gd")
const Run=preload("res://world/pilot_run.gd")

static func sail(g,to:String,stop_at:=100.)->bool:
	if g.panel.page!="pilot": return false
	var boat=g.panel.card
	boat.set_process(false)
	var active:=0
	var steam:=0
	var sim:Run=boat.course
	var lane:=sim.lane(to)
	for step in 1200:
		if not is_instance_valid(boat) or g.panel.page!="pilot": return false
		if sim.berthed or sim.pos.y>=stop_at: break
		var left:=Run.BERTH-Run.BOW-sim.pos.y
		var desired:=atan2(lane-sim.pos.x,maxf(9.,Run.BERTH-sim.pos.y))
		var angle:=desired-sim.yaw-sim.heel*.13
		var want:=0 if absf(angle)<.025 else (KEY_D if angle>0. else KEY_A)
		if want!=active:
			if active: Step.button(g,active,false)
			if want: Step.button(g,want,true)
			active=want
		var push:=KEY_W if (left>10. or sim.speed<1.2) else 0
		if push!=steam:
			if steam: Step.button(g,steam,false)
			if push: Step.button(g,push,true)
			steam=push
		boat.advance(.04)
	if active: Step.button(g,active,false)
	if steam: Step.button(g,steam,false)
	if stop_at<Run.BERTH-Run.BOW: return sim.pos.y>=stop_at
	for tick in 46: boat.advance(.04)
	if not sim.berthed: printerr("未靠岸：",sim.pos," / ",sim.yaw," / ",sim.speed," / ",sim.arrival)
	return sim.berthed and boat.destination()==to

static func tie(g,dest:String)->bool:
	if g.panel.page!="pilot" or not g.panel.card.course.berthed: return false
	var boat=g.panel.card
	Step.button(g,KEY_E,true)
	for tick in 21: boat.advance(.04)
	Step.button(g,KEY_E,false)
	if not boat.handing_off or g.s.coast.landing==dest: return false
	for tick in 48:
		if g.panel.page=="pilot": boat.advance(.04)
	return g.s.coast.landing==dest and (g.panel.page=="quay" if dest!="" else not g.panel.visible)

static func toward(g,pos:float,threshold:=6.,use:=true)->bool:
	if g.panel.page!="quay" or g.panel.card.trade.visible: return false
	var scene=g.panel.card
	scene.set_process(false)
	var key:=KEY_D if pos>g.s.coast.foot else KEY_A
	Step.button(g,key,true)
	for tick in 680:
		if absf(g.s.coast.foot-pos)<=threshold: break
		scene.advance(.03)
	Step.button(g,key,false)
	for tick in 12: scene.advance(.04)
	if absf(g.s.coast.foot-pos)>threshold: return false
	if use: Step.tap(g,KEY_E)
	return true

static func board(g)->bool:
	if g.s.coast.landing=="":
		if not Step.walk(g,"pilot"): return false
		Step.tap(g,KEY_E)
	elif not toward(g,g.s.coast.BOARD): return false
	return g.panel.page=="pilot"

static func visit(g,dest:String)->bool:
	if g.panel.page!="pilot" and not board(g): return false
	return sail(g,dest) and tie(g,dest)

static func meet(g)->bool:
	if not toward(g,g.s.coast.MEET): return false
	for tick in 30: g.panel.card.advance(.03)
	return g.panel.card.trade.visible

static func offer(g,uid:String)->bool:
	if g.panel.page!="quay" or not g.panel.card.trade.visible: return false
	var desk=g.panel.card.trade
	if uid not in desk.items: return false
	for i in desk.items.size():
		if desk._selected()==uid: break
		Step.tap(g,KEY_RIGHT)
	Step.tap(g,KEY_E)
	for i in 12: g.panel.card.advance(.035)
	return desk.quote and desk.quote.row.uid==uid

static func sell(g,uid:String)->bool:
	if not offer(g,uid): return false
	Step.tap(g,KEY_E)
	for i in 20: g.panel.card.advance(.035)
	return not g.s.inv.items.has(uid) and g.s.coast.voyage and g.s.coast.voyage.rows.back().uid==uid
