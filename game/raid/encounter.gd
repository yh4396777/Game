extends RefCounted
## 每个来客各自保存墨痕与已用过的机会。只有当前遭遇保留拍点。
const Beat=preload("res://raid/record_beats.gd")
const Equipment=preload("res://pack/field_gear.gd")
const AXE_REACH:=154.
const AMBUSH_REACH:=56.
const READY:=.11
const SPAN:={"hit":.43,"chop":.76,"shot":.65,"reply":.51,"echo":.62,"carry":.7}
const CONTACT:={"hit":.158,"chop":.34,"shot":.12,"reply":.214,"echo":.33,"carry":.63}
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
var ambush_room:=""
var _blade:=""
var _tune:=""

func link(s) -> void:
	_session=weakref(s)

func session():
	return _session.get_ref() if _session else null

func _reset() -> void:
	_tune=""
	ambush_room=""
	_blade=""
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
	var state:={"cycle":cycle,"elapsed":time,"landed":landed,"cargo":cargo,"tune":_tune}
	if ambush_room!="" and not landed:
		state.ambush_room=ambush_room
		state.blade=_blade
	return state

func restore(run,data:Dictionary) -> void:
	for actor in run.patrols:
		if actor.get("live",false):
			target=actor
			break
	if data.cycle not in SPAN: return
	cycle=data.cycle
	time=clampf(float(data.elapsed),0.,SPAN[cycle])
	landed=data.landed
	cargo=data.cargo
	_tune=data.tune
	if cycle=="chop" and not landed and not target.is_empty():
		ambush_room=str(data.get("ambush_room",""))
		_blade=str(data.get("blade",""))

func _say(text:String) -> void:
	label=text
	linger=1.18

func nearest(run,x:float,floor_id:int,reach:float) -> Dictionary:
	var candidate:={}
	for actor in run.patrols:
		if actor.gone or actor.get("peaceful",false) or actor.floor!=floor_id: continue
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
	return Equipment.ready(s.inv,"武器","slug_pistol")

func axe(s) -> bool:
	return Equipment.ready(s.inv,"武器","fire_axe")

func firearm_reach(s) -> float:
	return REACH+100. if armed(s) and Equipment.worn(s.inv,"武器").tune=="sight" else REACH

func _swing_reach(tune:String) -> float:
	return AXE_REACH+32. if tune=="haft" else AXE_REACH

# 室内追上背向的敌哨。听到动静、回头搜查或正盯着玩家的守卫不会丢掉戒心。
func _unseen(s,actor:Dictionary,x:float,floor_id:int,sneaking:bool,reach:=AMBUSH_REACH) -> bool:
	var h=s.harbor
	if not sneaking or not h.roaming or h.area!="street" or h.trail.road or not h.trail.current().has("wing") or s.lit(): return false
	if not h.trail.People.hostile(s): return false
	if actor.is_empty() or actor.gone or actor.floor!=floor_id or actor.get("named",false): return false
	var task:String=actor.get("sense",{}).get("task","pace")
	if not ((actor.state=="walk" and task=="pace") or (actor.state=="rest" and task=="turn")): return false
	var behind:float=(actor.x-x)*actor.dir
	return behind>0. and behind<=reach

func command(run,action:String,x:float,floor_id:int,sneaking:=false) -> String:
	var s=session()
	if not s or not run.active(s) or run.shaken>0 or run.slip>0: return "先站稳。"
	if cycle!="":
		if SPAN[cycle]-time<=READY and action=="hit" and queued=="":
			queued=action
			return ""
		return "脚下还没站稳。"
	if action not in ["reply","hit"]: return "无法执行这个动作。"
	var tune:String=Equipment.worn(s.inv,"武器").get("tune","")
	var reach:=226. if action=="reply" else (firearm_reach(s) if armed(s) else (_swing_reach(tune) if axe(s) else 116.))
	var actor:=nearest(run,x,floor_id,reach)
	if actor.is_empty(): return "附近没人应声。" if action=="reply" else "够不着。"
	var gap:=absf(x-actor.x)
	var far:=gap>116.
	if action=="hit" and axe(s):
		action="chop"
		_tune=tune
		if _unseen(s,actor,x,floor_id,sneaking):
			ambush_room=s.harbor.trail.at
			_blade=s.inv.equipped["武器"]
		Equipment.spend(s.inv,"武器","fire_axe")
		s.changed()
	elif action=="hit" and far:
		var round_item:Dictionary=s.carried("pellet")
		if round_item.is_empty(): return "背包里没有气枪弹。"
		_tune=tune
		s.inv.remove(round_item.id)
		Equipment.spend(s.inv,"武器","slug_pistol")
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

func _retire(run,down:=false) -> void:
	target.gone=true
	target.state="leave"
	target.delay=run.FADE
	target.dir=run.pulse_dir
	target.live=false
	target.points=0
	if down:
		target.down=true
		target.marks=0
		target.erase("sense")
	run.cleared+=1
	target={}

func _contact(run,x:float,floor_id:int) -> void:
	if cycle=="carry":
		if _handover(false): run.committed=true
		return
	if cycle=="chop" and ambush_room!="":
		_retire(run,true)
		run.committed=true
		return
	if cycle=="chop": run.noise(x,floor_id,165. if _tune=="wrap" else 330.)
	var reach:=REACH+16. if cycle=="shot" else (248. if cycle=="echo" else 139.)
	if cycle=="shot" and _tune=="sight": reach+=100.
	if cycle=="chop": reach=_swing_reach(_tune)+14.
	if target.is_empty() or target.gone or target.floor!=floor_id or absf(target.x-x)>reach:
		_say("没接上")
		return
	var reply:bool=cycle=="reply" or (cycle=="echo" and target.state in ["alert","rush"])
	var result:=_apply("reply" if reply else "hit")
	run.committed=true
	if cycle in ["hit","shot","chop"]:
		run.flare=run.FLASH
		run.flare_from=Vector2(x+31.*run.pulse_dir,765.-floor_id*150.-68.)
	if cycle=="shot": _say("气枪命中。")
	elif result.earned>0: _say("接住了  ·  得一拍")
	elif result.removed>1: _say("消去两痕")
	else: _say("消去一痕")
	if target.marks==0:
		_retire(run)
		_say("那人收起了单子。")
	elif reply:
		run._recover(target)
		target.delay=.82
	elif cycle=="shot" and _tune=="brace" and target.state in ["alert","rush"]:
		run._recover(target)
		target.delay=.84
	elif target.state=="walk":
		target.state="alert"
		target.delay=run.WINDUP
		run.last_alert=true

func step(run,dt:float,x:float,floor_id:int,sneaking:=false) -> void:
	var s=session()
	if not s: return
	linger=maxf(0.,linger-dt)
	if cycle=="":
		var radius:float=firearm_reach(s)+16. if armed(s) else 278.
		if not target.is_empty() and (target.gone or floor_id!=target.floor or absf(target.x-x)>radius): _enter({})
		if target.is_empty():
			var actor:=nearest(run,x,floor_id,firearm_reach(s) if armed(s) else 205.)
			if not actor.is_empty(): _enter(actor)
		return
	time+=dt
	if not landed and ambush_room!="":
		if s.harbor.trail.at!=ambush_room:
			cancel()
			return
		# 允许哨兵在前摇内继续走。中途暴露、换武器或闪避只会落下普通一斧。
		if run.slip>0. or _blade=="" or s.inv.equipped.get("武器")!=_blade or not _unseen(s,target,x,floor_id,sneaking,AMBUSH_REACH+23.):
			ambush_room=""
	if not landed and time>=CONTACT[cycle]:
		landed=true
		_contact(run,x,floor_id)
		_tune=""
	if cycle!="" and time>=SPAN[cycle]:
		var extra:=queued
		_reset()
		if extra!="" and command(run,extra,x,floor_id,sneaking)=="": run.committed=true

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
			if it.kind=="meal": return "E  核对半票 · 给住户留一份口粮"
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
			_say("两半票对上了。住户收下了口粮。")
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
	var goods:String=s.inv.info(s.inv.items[cargo].kind).name
	s.inv.remove(cargo)
	s.harbor.searched.handed=int(s.harbor.searched.get("handed",0))+1
	s.market.flags.canteen=true
	s.day.record("小满往食堂送了一箱%s。"%goods)
	cargo=""
	if not interrupted: _say("交货  ·  立即回身" if fast else "交给食堂一箱")
	if fast: _reset()
	return true
