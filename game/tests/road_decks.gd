extends "res://tests/trail_access.gd"
const Decks=preload("res://raid/road_decks.gd")

func bypass(rise:bool) -> void:
	# 每条夹层从铺门独立出发。两个街站都实走全程会耗尽一只滤罐。
	start(8)
	place("pump",1402,1)
	g.step(.03,1)
	var s=g.s
	var t=s.harbor.trail
	var r:Dictionary=t.road
	var base:=Decks.street(s)
	var from:=0 if not rise else 1
	for n in range(Roads.SPAN*from,Roads.SPAN*from+17):
		if Decks.profile(r,n).get("head",false):
			r.index=n
			break
	s.level=base
	s.feet=Vector2(800,765-150*base)
	Roads._arrive(s)
	g._sync(true)
	settle()
	var direction:=Decks.change(s)
	check(direction==(-1 if not rise else 1),"上下两种绕路")
	await shot("ramp-high" if rise else "ramp-low")
	if rise: key(KEY_W)
	else: approach("road_steps")
	settle(290)
	check(s.level==base+direction and Decks.valid(s),"梯口换层")
	restore_probe("支线楼梯")
	var crossed:=false
	var level:int=s.level
	for i in 900:
		g.step(.083,1)
		if r.index%Roads.SPAN==17 and s.feet.x>800 and not crossed:
			crossed=true
			check(not g.world.places.has("road_device") and s.run.patrols[0].floor==base,"绕到感应器背后")
			await shot("detour-high" if rise else "detour-low")
		if Decks.profile(r,r.index).get("tail",false): break
	check(crossed and s.level==level and Decks.change(s)==-direction and s.run.health==3,"不战斗穿过")
	approach("road_steps")
	settle(270)
	check(s.level==base and not g.world.stair,"落回主道")
	restore_probe("支线落脚")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await bypass(false)
	await bypass(true)
	var s=g.s
	var r:Dictionary=s.harbor.trail.road
	r.index=17
	s.level=Decks.street(s)
	s.feet=Vector2(798,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(12)
	check(g.world.nearby()=="road_device","设备在同层")
	await shot("road-device")
	key(KEY_E)
	check(g.world.street.trail_stage.device.disabled>0.,"能主动引开")
	var ramps:=0
	for line in Roads.LINKS.size():
		var high:=0
		for n in Roads.COUNT:
			var row:=Decks.profile({"line":line},n)
			if row.get("head",false):
				ramps+=1
				high=row.offset
			if n%58 in [17,49]: check(high!=0,"交锋点可替代")
			if row.get("tail",false):
				check(high==row.offset,"绕行回原层")
				high=0
		check(not high,"长街东端无悬断")
	check(ramps==160,"每个片区两条绕行路")
	g.queue_free()
	await create_timer(.2).timeout
	print("Deck checks ",checks,", ",failed," failed")
	quit(int(failed>0 or checks<340))
