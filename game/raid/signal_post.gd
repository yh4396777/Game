extends RefCounted
## 试铃钮在楼下，真正响的是楼上货道里的警铃。巡逻只往声源走，不知道是谁碰的。
const Patrol=preload("res://raid/patrol_sense.gd")
const Bottom=preload("res://raid/false_bottom.gd")
const CALLS:={
	"crane":{"key":"story_shift_bell","label":"再按试铃钮","x":Patrol.RECEIVERS.crane,"cue":"shift_gong"},
	"tunnel":{"key":"story_carriage","label":"轻敲话筒","x":Patrol.RECEIVERS.tunnel,"cue":"stand_mic"},
	"roofbar":{"key":"story_toast","label":"再碰一下侍者铃","x":Patrol.RECEIVERS.roofbar,"cue":"service_gong"}
}

static func site(s)->Dictionary:
	if not s or not s.away() or not s.harbor.roaming or s.harbor.area!="street" or s.harbor.trail.road: return {}
	return CALLS.get(s.harbor.trail.at,{})

static func ready(s,key:String)->bool:
	var row:=site(s)
	if not row or row.key!=key or not s.run.active(s): return false
	var t=s.harbor.trail
	if not t.stories.read.has(key.trim_prefix("story_")) or not Bottom.guarded(s,t.current().bin): return false
	# 第一回看清物件并办完原事，下一回才可以借它发声。换班或人走后仍能复看。
	var level:int=s.harbor.TrailRun.Layout.sections[t.at].box
	for guard:Dictionary in s.run.patrols:
		if not guard.gone and not guard.get("peaceful",false) and guard.floor==level: return true
	return false

static func ring(s,key:String)->bool:
	if not ready(s,key): return false
	var run=s.run
	if run.carrying() or run.slip>0. or run.shaken>0. or run.encounter.cycle!="": return false
	var t=s.harbor.trail
	if t.stories._within_reach(s,key)=="" or absf(s.feet.y-(765.-150.*s.level))>2.: return false
	var level:int=s.harbor.TrailRun.Layout.sections[t.at].box
	var x:float=CALLS[t.at].x
	for guard:Dictionary in run.patrols:
		Patrol.answer(guard,x,level)
	return true

static func use(g,key:String)->bool:
	var s=g.s
	if not ready(s,key): return false
	if ring(s,key):
		var source:=site(s)
		g.audio.stage.pan("HarborSignal",(source.x-s.feet.x)/700.)
		g.audio.cue(source.cue)
		g.world.street.receiver.strike()
	return true
