extends RefCounted
## 夜班吊篮。店里卖出的物件成为一侧响片。吊绳只指向现场那一件，取货才移动。
const Chords=preload("res://pack/chords.gd")
const SITES:={
	"apartment":{"x":428,"anchor":"water","room":"tools","name":"雨巷"},
	"ferry":{"x":677,"anchor":"plank","room":"cold","name":"轮渡"},
	"depot":{"x":1325,"anchor":"tin","room":"unload","name":"南堤"}}
const CLIENTS:={"first":"apartment","tao":"apartment","dockreturn":"apartment","keeper":"apartment",
	"tailor":"apartment","clerk":"apartment","baker":"ferry","bar":"ferry","john":"ferry",
	"porter":"depot","engineer":"depot","office":"depot"}
const HANG:=["cup","tin","beef","water","beer","spirits","wine","bottle","chime","plank","wood","crate"]
const DROP:=.78
const REACH:=34. # 在篮左侧停步，别用身体盖住送来的货
var bells:={}
var lowered:={}
var collected:={}
var requested:={}
var heard:=""
var ringing:=""
var until:=0.
var swaying:=false
var last_hint:=""
var struck_at:=-1.
var struck_site:=""
var direction:=1

static func preview(guest:Dictionary,items:Array) -> Dictionary:
	var site:String=CLIENTS.get(guest.id,"")
	if site=="": return {}
	for item in items:
		if item.kind in HANG:
			return {"site":site,"kind":item.kind,"serial":item.id,"buyer":guest.name}
	return {}

func sold(s,guest:Dictionary,items:Array) -> void:
	if not s.flow.modern or s.flow.stage!="trading": return
	var bell:=preview(guest,items)
	if bell.is_empty(): return
	bell.date=s.day.day
	bells[bell.site]=bell
	s.day.record("%s把%s挂上%s吊绳。%s，轻响捎小件，重响捎大件。"%[
		bell.buyer,s.inv.info(bell.kind).name,SITES[bell.site].name,Chords.words(tune(bell.site))])

func tune(site:String) -> String:
	return Chords.material(SITES[site].anchor)+Chords.material(bells[site].kind)

func near(s,radius:=47.) -> String:
	if not s.away() or s.harbor.area!="street" or s.level!=1 or s.flow.stage!="trading": return ""
	for site in bells:
		if absf(SITES[site].x-s.feet.x)<=radius: return site
	return ""

func limit(s,power:=INF) -> int:
	# 绳那头的人听轻重分拣。信号来自两件货的接触，不靠具体商品名。
	if s.weather_name()=="暴雨" or power<90.: return 1500
	return 4000 if power<175. else 8000

func load_name(s,power:float) -> String:
	if s.weather_name()=="暴雨": return "暴雨 · 小件"
	return {1500:"轻响 · 小件",4000:"脆响 · 中件",8000:"重响 · 大件"}[limit(s,power)]

func _cargo(s,site:String,power:=INF) -> String:
	var room:String=SITES[site].room
	var candidates:Array=pool(s.harbor,site)
	var need:={}
	for row in s.market.gap(s):
		if row.kind in candidates: need[row.kind]=mini(int(need.get(row.kind,101)),row.q)
	var best:=""
	var high:=-1
	var maximum:=limit(s,power)
	for item in s.inv.list_at(room):
		if not item.kind in candidates: continue
		var grams:int=s.inv.grams_of(item)
		if grams>maximum: continue
		# 街坊听过问价，优先捎缺货，其余先省一趟搬重物。相同条件下按实物编号。
		var score:=grams+(10000 if item.q>=need.get(item.kind,101) else 0)
		if score>high or (score==high and item.id<best):
			best=item.id
			high=score
	return best

func pool(harbor,site:String) -> Array:
	for row in harbor.SUPPLIES[site]:
		if row[0]==SITES[site].room: return row.slice(1)
	return []

func cargo(s,site:String) -> Dictionary:
	var id:String=lowered.get(site,{}).get("id","")
	var item:Dictionary=s.inv.items.get(id,{})
	if item.get("loc")!=SITES[site].room or item.kind not in pool(s.harbor,site): return {}
	var maximum=lowered[site].get("maximum",8000)
	if not (maximum is float or maximum is int) or not is_finite(maximum): return {}
	if maximum!=1500 and maximum!=4000 and maximum!=8000: return {}
	return item if s.inv.grams_of(item)<=mini(limit(s),int(maximum)) else {}

func reconcile(s) -> void:
	# 旧照寻物可能赎回原件。原件离绳即撤掉该点，不能让同一件货同时在两处出现。
	var used:={}
	for site in bells.keys():
		var uid:String=bells[site].serial
		if not s.inv.issued(uid) or s.inv.items.has(uid) or used.has(uid):
			bells.erase(site)
			lowered.erase(site)
			continue
		used[uid]=true
	if not s.away():
		lowered.clear()
		collected.clear()
		return
	for site in lowered.keys():
		var start:float=lowered[site].start
		if not is_finite(start) or start<0 or start>s.run.elapsed_trip+.001 or cargo(s,site).is_empty():
			lowered.erase(site)
	for site in collected.keys():
		# 已耗用或已退回原箱仍占当晚的名额。
		if not s.inv.issued(collected[site]): collected.erase(site)

func progress(s,site:String) -> float:
	if cargo(s,site).is_empty(): return 0.
	return smoothstep(0.,DROP,s.run.elapsed_trip-float(lowered[site].start))

func sign(s,site:String) -> String:
	if collected.has(site): return "吊篮已收"
	var item:=cargo(s,site)
	if not item.is_empty():
		var label:String=s.inv.info(item.kind).name
		return ("取下%s · %.2f kg"%[label,s.inv.grams_of(item)*.001]) if progress(s,site)>=1. else "放绳中…"
	return "应铃   "+Chords.words(tune(site))

func _answer(g,site:String,explicit:bool) -> String:
	var s=g.s
	var pair:=Chords.strike(s.inv,g.world.facing)
	var notes:String=pair.get("notes","")
	var target:=tune(site)
	if notes=="":
		if explicit: g.audio.chord(target)
		return "绳上响的是%s。把两件硬货横着挨在一起。"%Chords.words(target)
	var maximum:=limit(s,pair.power)
	g.audio.chord(notes,-5. if maximum==1500 else (-2.5 if maximum==4000 else 0.))
	if notes!=target:
		return "声儿反了。转个身试试。" if notes.reverse()==target else "绳上%s，包里%s。"%[Chords.words(target),Chords.words(notes)]
	var id:=_cargo(s,site,pair.power)
	if id=="":
		if not s.harbor.visited.has(site) and site!="apartment":
			return "得先进一回%s，认认送货的人。"%s.harbor.ROUTES[site].name
		if limit(s)==1500: return "暴雨，绳上只敢吊一公斤半。没合适的货。"
		if maximum<8000 and _cargo(s,site)!="": return "只剩大件了。换两件重的碰一碰。"
		return "那头回了两声。架子上没货了。"
	if g.notice.visible and g.notice.text==last_hint: g.notice.hide()
	lowered[site]={"id":id,"start":s.run.elapsed_trip,"maximum":maximum}
	g.audio.cue("ratchet")
	g.world._label_time=2.4
	return ""

func interact(g,site:String) -> void:
	var s=g.s
	if not bells.has(site) or near(s)!=site or g.world.stair: return
	if collected.has(site):
		g.toast("这班已经捎过一件了。")
		return
	var item:=cargo(s,site)
	if item.is_empty():
		ringing=""
		last_hint=_answer(g,site,true)
		g.toast(last_hint)
	elif progress(s,site)>=1.:
		var why:String=s.inv.move(item.id,"bag")
		if why!="":
			g.toast(why)
			return
		collected[site]=item.id
		lowered.erase(site)
		s.changed()
		g.audio.cue("insert")
		g.toast("%s入包。带回店，下次他们会照着补。"%s.inv.info(item.kind).name)
	g.checkpoint()

func listen(g,step:bool) -> void:
	var s=g.s
	direction=g.world.facing
	# 走远没拿，原物还在架上。可以换一对声响再来，空手试音不消耗名额。
	for key in lowered.keys():
		if absf(s.feet.x-SITES[key].x)>150.: lowered.erase(key)
	var site:=near(s,119.) if not g.world.stair else ""
	if site=="" or collected.has(site) or not cargo(s,site).is_empty():
		heard=""
		return
	if heard!=site:
		heard=site
		ringing=site
		swaying=step and not g.world.quiet
		struck_site=site
		struck_at=s.run.elapsed_trip
		until=s.run.elapsed_trip+.56
		g.audio.chord(tune(site))
		return
	if step: swaying=not g.world.quiet
	if not swaying or g.world.quiet or ringing!=site or s.run.elapsed_trip<until: return
	# 每次走近只应一次。信号在同一动作声道中排在檐铃之后。
	ringing=""
	last_hint=_answer(g,site,false)
	if last_hint!="" and g.panel.captions and not g.notice.visible: g.toast(last_hint)

func finish(s,success:bool) -> void:
	for site in collected:
		var item:Dictionary=s.inv.items.get(collected[site],{})
		if success and item.get("loc")=="bag" and item.home==SITES[site].room and item.kind in pool(s.harbor,site):
			var stamp:="supply:"+str(site)
			if not s.harbor.searched.has(stamp): s.harbor.searched[stamp]=s.day.day
			requested[SITES[site].room]=item.kind
			var due:int=maxi(s.day.day+1,int(s.harbor.searched[stamp])+s.harbor.SUPPLY_DAYS)
			s.day.record("%s捎回%s。第%d日起再进楼，优先补它。"%[SITES[site].name,s.inv.info(item.kind).name,due])
	lowered.clear()
	collected.clear()
	heard=""
	ringing=""
	struck_site=""

func dump() -> Dictionary:
	return {"bells":bells.duplicate(true),"lowered":lowered.duplicate(true),
		"collected":collected.duplicate(),"requested":requested.duplicate()}

func restore(data:Variant,harbor) -> void:
	# 旧档或坏的可选标记不影响实物归属。
	bells.clear()
	lowered.clear()
	collected.clear()
	requested.clear()
	ringing=""
	heard=""
	last_hint=""
	swaying=false
	until=0.
	struck_site=""
	direction=1
	if not data is Dictionary: return
	for site in SITES:
		var room:String=SITES[site].room
		if data.get("requested") is Dictionary and data.requested.get(room) in pool(harbor,site):
			requested[room]=data.requested[room]
		if not data.get("bells") is Dictionary: continue
		var b=data.bells.get(site)
		if not b is Dictionary or b.get("site")!=site or not b.get("kind") in HANG: continue
		if not b.get("serial") is String or not b.get("buyer") is String: continue
		bells[site]=b.duplicate()
		if data.get("collected") is Dictionary and data.collected.get(site) is String:
			collected[site]=data.collected[site]
		elif data.get("lowered") is Dictionary:
			var hook=data.lowered.get(site)
			if hook is Dictionary and hook.get("id") is String and typeof(hook.get("start")) in [TYPE_INT,TYPE_FLOAT]:
				lowered[site]=hook.duplicate()
