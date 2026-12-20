extends RefCounted
## 每个来客各自保存墨痕与已用过的机会。只有当前遭遇保留拍点。
const Beat=preload("res://raid/record_beats.gd")
const READY:=.11
const SPAN:={"hit":.43,"shot":.65,"reply":.51,"echo":.62,"carry":.7}
const CONTACT:={"hit":.158,"shot":.12,"reply":.214,"echo":.33,"carry":.63}
const REACH:=340.
var _session:WeakRef
var target:={}
var cycle:=""
var time:=0.
var landed:=false
var queued:=""
var cargo:=""
var label:=""
var linger:=0.

func link(s) -> void:
	_session=weakref(s)

func session():
	return _session.get_ref() if _session else null

func _reset() -> void:
	cycle=""
	time=0.
	landed=false
	queued=""
	cargo=""

func cancel() -> void:
	if not target.is_empty():
		target.points=0
		target.live=false
	target={}
	_reset()
	linger=0.
	label=""

func dump() -> Dictionary:
	return {"cycle":cycle,"elapsed":time,"landed":landed,"cargo":cargo}

func restore(run,data:Dictionary) -> void:
	for actor in run.patrols:
		if actor.get("live",false):
			target=actor
			break
	if data.get("cycle","") not in SPAN: return
	cycle=data.cycle
	time=clampf(float(data.get("elapsed",0)),0.,SPAN[cycle])
	landed=data.get("landed",false)==true
	cargo=str(data.get("cargo",""))

func _say(text:String) -> void:
	label=text
	linger=1.18

func nearest(run,x:float,floor_id:int,reach:float) -> Dictionary:
	var candidate:={}
	for actor in run.patrols:
		if actor.gone or actor.floor!=floor_id: continue
		var gap:=absf(actor.x-x)
		if gap<=reach:
			reach=gap
			candidate=actor
	return candidate

func _enter(actor:Dictionary) -> void:
	if is_same(target,actor): return
	if not target.is_empty():
		target.live=false
		target.points=0
	target=actor
	if actor.is_empty(): return
	actor.live=true
	var s=session()
	if s.harbor.area=="depot" and actor.floor==2 and s.records.flags.has("challenged"): actor.named=true
	if actor.get("started",false): return
	actor.started=true
	actor.tracks=s.records.pair(s)
	actor.points=int(not actor.tracks.is_empty() and actor.tracks[0]=="seat" and s.records.room(s))

func _apply(action:String) -> Dictionary:
	var b=Beat.new()
	b.begin(target.get("tracks",[]),false,int(target.get("marks",3)))
	b.points=int(target.get("points",0))
	b.safe=target.get("safe",false)
	b.ordinary=int(target.get("ordinary",0))
	var result:Dictionary=b.apply(action)
	target.merge({"marks":b.marks,"points":b.points,"safe":b.safe,"ordinary":b.ordinary},true)
	return result

func can_play(s) -> bool:
	return s.can_echo() and (s.records.flags.has("heard") or s.harbor.registered)

func armed(s) -> bool:
	var weapon:String=s.inv.equipped.get("武器","")
	return s.inv.items.get(weapon,{}).get("kind")=="slug_pistol"

func command(run,action:String,x:float,floor_id:int) -> String:
	var s=session()
	if not s or not run.active(s) or run.shaken>0 or run.slip>0: return "先站稳。"
	if cycle!="":
		if SPAN[cycle]-time<=READY and action=="hit" and queued=="":
			queued=action
			return ""
		return "还在回稳。"
	if action not in ["reply","hit"]: return "无法执行这个动作。"
	var reach:=REACH if action=="hit" and armed(s) else (226. if action=="reply" else 116.)
	var actor:=nearest(run,x,floor_id,reach)
	if actor.is_empty(): return "附近没有争执。"
	var gap:=absf(x-actor.x)
	var far:=gap>116.
	if action=="hit" and far:
		var round_item:Dictionary=s.carried("pellet")
		if round_item.is_empty(): return "背包里没有气枪弹。"
		s.inv.remove(round_item.id)
		s.changed()
		action="shot"
	if action=="reply":
		if far:
			if not can_play(s): return "靠近再回应。"
			if not s.use_echo(): return "回声匣里没声了。"
			action="echo"
		elif actor.state not in ["alert","rush"]: return "等他说出人名再回应。"
	_enter(actor)
	cycle=action
	landed=false
	time=0.
	run.pulse_dir=1 if actor.x>x else -1
	run.pulse_floor=floor_id
	if action in ["reply","echo"]: run.echo=run.FADE
	return ""

func _contact(run,x:float,floor_id:int) -> void:
	if cycle=="carry":
		if _handover(false): run.committed=true
		return
	var reach:=REACH+16. if cycle=="shot" else (248. if cycle=="echo" else 139.)
	if target.is_empty() or target.gone or target.floor!=floor_id or absf(target.x-x)>reach:
		_say("没接上")
		return
	var reply:bool=cycle=="reply" or (cycle=="echo" and target.state in ["alert","rush"])
	var result:=_apply("reply" if reply else "hit")
	run.committed=true
	if cycle in ["hit","shot"]:
		run.flare=run.FLASH
		run.flare_from=Vector2(x+31.*run.pulse_dir,765.-floor_id*150.-68.)
	if cycle=="shot": _say("气枪命中。")
	elif result.earned>0: _say("接住了  ·  得一拍")
	elif result.removed>1: _say("消去两痕")
	else: _say("消去一痕")
	if target.marks==0:
		target.gone=true
		target.state="leave"
		target.delay=run.FADE
		target.dir=run.pulse_dir
		target.live=false
		target.points=0
		run.cleared+=1
		_say("那人收起了单子。")
		target={}
	elif reply:
		run._recover(target)
		target.delay=.82
	elif target.state=="walk":
		target.state="alert"
		target.delay=run.WINDUP
		run.last_alert=true

func step(run,dt:float,x:float,floor_id:int) -> void:
	if not session(): return
	linger=maxf(0.,linger-dt)
	if cycle=="":
		var radius:float=REACH+16. if armed(session()) else 278.
		if not target.is_empty() and (target.gone or floor_id!=target.floor or absf(target.x-x)>radius): _enter({})
		if target.is_empty():
			var actor:=nearest(run,x,floor_id,REACH if armed(session()) else 205.)
			if not actor.is_empty(): _enter(actor)
		return
	time+=dt
	if not landed and time>=CONTACT[cycle]:
		landed=true
		_contact(run,x,floor_id)
	if cycle!="" and time>=SPAN[cycle]:
		var extra:=queued
		_reset()
		if extra!="" and command(run,extra,x,floor_id)=="": run.committed=true

func interrupt() -> bool:
	if landed or cycle=="": return false
	if cycle=="carry" and _handover(true):
		_reset()
		return true
	_reset()
	return false

func freight(s) -> Array:
	var goods:=[]
	for it in s.inv.list_at("galley"):
		if it.kind in ["grain","grain_seed","raw","cup","leaf_seed"]: goods.append(it)
	return goods

func opportunity(s) -> String:
	if s.records.counter.near(s): return "E  旧货商   ·   出售与回购"
	if not s.run.active(s) or s.level!=1: return ""
	if s.harbor.area=="ferry" and absf(s.feet.x-556.)<=11:
		var n:=freight(s).size()
		if n>0: return "E  帮小满交一箱    余 %d 箱"%n
	if s.harbor.area=="apartment" and absf(s.feet.x-692.)<=47 and not s.harbor.searched.has("returned_parcel"):
		for it in s.inv.list_at("fridge"):
			if it.kind=="meal": return "E  归还半票 %s · 留下这份餐"%it.id
	return ""

func interact(run) -> bool:
	var s=session()
	if not s or opportunity(s)=="": return false
	if cycle!="" or run.shaken>0 or run.slip>0: return true
	if s.harbor.area=="apartment":
		for it in s.inv.list_at("fridge"):
			if it.kind!="meal": continue
			s.harbor.searched.returned_parcel=it.id
			s.inv.remove(it.id)
			_say("票号对上了。住户留下了便条。")
			for actor in run.patrols:
				if actor.floor!=1 or actor.gone: continue
				actor.gone=true
				actor.state="leave"
				actor.delay=run.FADE
				actor.live=false
			_enter({})
			s.day.record("雨巷公寓 · 把"+s.inv.info(it.kind).name+"留给原主。")
			break
	else:
		var goods:=freight(s)
		if goods.is_empty(): return false
		cargo=goods.back().id
		cycle="carry"
		landed=false
		time=0.
	return true

func _handover(interrupted:bool) -> bool:
	var s=session()
	if not s or s.harbor.area!="ferry" or s.inv.items.get(cargo,{}).get("loc")!="galley": return false
	var fast:=false
	if not target.is_empty():
		var result:=_apply("interrupt" if interrupted else "carry")
		if not result.completed: return false
		fast=result.fast
	elif interrupted: return false
	s.inv.remove(cargo)
	s.harbor.searched.handed=int(s.harbor.searched.get("handed",0))+1
	s.market.flags.canteen=true
	s.day.record("小满把 "+cargo+" 交给食堂。")
	cargo=""
	if not interrupted: _say("交货  ·  立即回身" if fast else "交给食堂一箱")
	if fast: _reset()
	return true
