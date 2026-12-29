extends RefCounted
## 老泵房的电磁闩。接线、松手跟其它现场工作共用计时；原件临走再查一次。
const Goods=preload("res://shop/landed_goods.gd")
const GATE:="trail_booth"

static func carried(s) -> String:
	for item in s.inv.items.values():
		if item.loc=="bag" and item.kind=="field_dynamo" and item.origin==Goods.MOBILE and item.home=="":
			return item.id
	return ""

static func action(s) -> String:
	var id:=carried(s)
	if id=="": return ""
	return "dynamo/%d/%s"%[s.day.day,id]

static func start(g,id:String) -> bool:
	var s=g.s
	var t=s.harbor.trail
	if id!=GATE or not s.harbor.roaming or t.at!="pump" or t.road or t.opened.has("tram"): return false
	if g.world.nearby()!=id or not s.run.active(s) or s.run.carrying() or s.run.shaken>0. or s.run.slip>0.: return true
	var job:=action(s)
	if job=="": return false
	g.world.cancel_walk()
	g.world.gate_work={"id":id,"action":job,"from":t.at,"elapsed":0.,"seconds":2.2,"label":"给电车道送电"}
	g.audio.cue("insert")
	return true
