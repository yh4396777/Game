extends RefCounted
## Industry and inventory own all mutations. A clip starts only after the
## command succeeds and never gets to submit, refund or collect anything.
const Pose=preload("res://world/station_pose.gd")
const Sites=preload("res://shop/placement.gd")
const Locomotion=preload("res://world/locomotion.gd")
const VALVES:=[Vector2(507,420),Vector2(915,422),Vector2(1301,422)]
const LEVERS:={"leafhouse":Vector2(345,492),"clinic":Vector2(582,461),"crafts":Vector2(856,452),"customs":Vector2(1143,482),"automation":Vector2(1398,488)}
const SUPPLY:=Vector2(1491,452)
const ROOF_INLET:=Vector2(564,517)
const ROOF_TAP:=Vector2(1340,513)
const SWITCH:=Vector2(735,387)
const TRAYS:={"mill":Vector2(1398,476),"brew":Vector2(826,478)}
var clip: Pose
var active:=false
var approaching:=false
var stand:=0.
var duration:=1.
var previous:={}
var slot:=-1
var room:=""
var stock:=[]
var bench:=""
var _model
var _arg:=""
var _s
var _page:=""

func inventory(g) -> Array:
	var ids:=[]
	for item: Dictionary in g.s.inv.items.values():
		if item.loc=="store": ids.append(item.id)
	return ids

func observe(g,param: String) -> Array:
	if g.halls.hall=="garden" and param.get_slice(":",0) in ["collect","plant","water","give"]:
		return g.s.industry.fields.duplicate(true)
	return []

func _arrange(g,kind: String,pos: Vector2,dir: int) -> void:
	_s=g.s
	room=g.halls.hall
	active=true
	approaching=true
	clip=Pose.new()
	clip.action=kind
	clip.anchor=pos
	clip.facing=dir
	_page=g.panel.page
	_arg=g.panel.arg
	if _page!="": g.panel.clear()
	duration=1.37 if kind=="crate" else (1.14 if kind=="pluck" else .97)
	if g.panel.quiet_motion: duration*=.83
	if room!="":
		_model=g.halls.actor
		g.halls.aim=-1
		g.halls._hover=-1
		clip.pixel=435./2.04*_model.UNIT
		stand=pos.x-dir*(87. if kind=="crate" else 80.)
	else:
		var m=g.world
		_model=m.building.keeper
		m.reach=0.
		m.goal=""
		m.destination=-1
		clip.plane=m.building
		clip.pixel=108./461.
		stand=pos.x-dir*(23. if kind=="crate" else 26.)

func unpack(g) -> void:
	if g.s.away() or g.halls.visible or g.world.nearby()!="store": return
	var after:=inventory(g)
	if after==stock: return
	var dir: int=Sites.facing(g.s,"store")
	var p:=Sites.point(Sites.site(g.s,"store"))
	_arrange(g,"crate",p+Vector2(dir*35.,-61.),-dir)
	clip.into_store=after.size()>=stock.size()
	stock=after

func open_roof_valve(g,id:String) -> void:
	if active or g.halls.hall!="roof" or not g.s.facilities.near(g.s,id): return
	bench=id
	_arrange(g,"valve",ROOF_INLET if id=="intake" else ROOF_TAP,1)

func start(g,param: String,fields: Array) -> bool:
	var h=g.halls
	var a=g.s.industry
	var op:=param.get_slice(":",0)
	if op=="collect" and fields:
		# Collection is bulk. Show the selected bed if it actually yielded
		# goods, otherwise the first bed with a successful partial transfer.
		var order:=range(fields.size())
		var chosen: int=int(g.panel.arg.get_slice(":",1)) if g.panel.arg.begins_with("plot:") else h.proximity-1
		if chosen in order: order.push_front(chosen)
		for i: int in order:
			if fields[i].get("ready",[]).size()<=a.fields[i].get("ready",[]).size(): continue
			slot=i
			previous=fields[i]
			_arrange(g,"pluck",Vector2(h.targets[i+1][0],433.),1)
			clip.load_kind=previous.kind
			return true
	if op in ["plant","water","give"] and fields:
		var i:=int(param.get_slice(":",1))
		if i<0 or i>=fields.size(): return false
		slot=i
		previous=fields[i]
		_arrange(g,"sow" if op=="plant" else "valve",Vector2(h.targets[i+1][0],502. if op=="plant" else 488.),1)
		return true
	if op=="collect" and h.hall in TRAYS:
		_arrange(g,"crate",TRAYS[h.hall],1)
		return true
	if op not in ["submit","cycle"]: return false
	var batch:={}
	for row in a.receipts.get("rows",[]):
		batch[a.RECIPES[row.kind].bench]=row.kind
	match h.hall:
		"garden":
			if batch.has("waterworks"):
				bench="waterworks"
				_arrange(g,"valve",SUPPLY,1)
		"brew":
			if batch.has("brewery"):
				bench="brewery"
				var idx: int={"beer":0,"spirits":1,"wine":2}[batch.brewery]
				_arrange(g,"valve",VALVES[idx],1)
		"mill":
			if op=="cycle": bench="automation"
			else:
				for key in batch:
					if LEVERS.has(key):
						bench=key
						break
			if bench!="": _arrange(g,"lever",LEVERS[bench],1)
		"":
			if g.world.nearby()=="waterworks" and batch.has("waterworks"):
				bench="waterworks"
				var p:=Sites.point(Sites.site(g.s,bench))
				var dir: int=Sites.facing(g.s,bench)
				_arrange(g,"valve",p+Vector2(dir*38.,-83.),-dir)
			elif g.world.nearby()=="build":
				bench="build"
				_arrange(g,"lever",SWITCH,1)
	return active

func advance(g,dt: float) -> bool:
	if not active: return false
	var m=g.world
	var h=g.halls
	if g.s!=_s or h.hall!=room or g.s.away() or g.panel.visible or g.layout.visible:
		finish(g,false)
		return false
	if approaching:
		if room!="":
			var dx: float=stand-h.place
			if absf(dx)>.05:
				h.tick(minf(dt,absf(dx)/h.RUN_SPEED),int(signf(dx)),false)
				return true
			h.facing=clip.facing
			clip.sole=Vector2(h.place,724.)
		else:
			var dx: float=stand-m.player.position.x
			if absf(dx)>.05:
				m.navigate(minf(dt,absf(dx)/Locomotion.RUN_SPEED),int(signf(dx)),false)
				return true
			m.facing=clip.facing
			clip.sole=m.player.position
		approaching=false
		_model.station=clip
	clip.t=minf(1.,clip.t+dt/duration)
	if room!="":
		h.tick(dt,0,true)
	else:
		m.player.pose(clip.facing,false)
		m._moving=false
		m.machines.queue_redraw()
	if clip.t>=1.: finish(g,true)
	return true

func finish(g,resume: bool) -> void:
	if not active: return
	clip.release(_model)
	active=false
	previous={}
	slot=-1
	bench=""
	_model=null
	_s=null
	clip=null
	if room!="":
		g.halls.refresh()
		g.halls._show=1.5
	else:
		g.world.machines.queue_redraw()
	if resume and _page!="": g.show_page(_page,_arg)
