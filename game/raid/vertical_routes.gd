extends RefCounted
## 所有坐标都是世界脚点。玩家走近时就锁定路线，途经单向口时不会临时改道。
const SPAN := {"steps":76,"heap":76,"escalator":76,"pipe":0,"lift":0,"spiral":52,"drop":36}
const DROP_REACH := 65
const Locomotion = preload("res://world/locomotion.gd")

static func point(s,dir:int,force:String="") -> Dictionary:
	if dir not in [-1,1] or force not in ["","normal","drop"]: return {}
	var h=s.harbor
	if not h.roaming or h.area!="street": return {}
	var t=h.trail
	var x:int
	var kind:String
	if t.road.is_empty():
		var row:Dictionary=h.TrailRun.Layout.sections[t.at]
		if s.level+dir<row.base or s.level+dir>row.top or s.level<row.base or s.level>row.top: return {}
		var can_drop:bool=dir<0 and row.has("drop")
		if force=="drop" and not can_drop: return {}
		if can_drop and (force=="drop" or (force=="" and absf(s.feet.x-row.drop+SPAN.drop)<=DROP_REACH)):
			x=row.drop
			kind="drop"
		else:
			x=row.stair
			kind=row.climb
	else:
		var decks=h.TrailRun.Decks
		if force=="drop" or not decks.valid(s) or decks.change(s)!=dir: return {}
		var row:Dictionary=decks.live(s,t.road.index)
		x=row.x
		kind=row.climb
	return {"kind":kind,"x":x,"entry":x+dir*SPAN[kind],"exit":x-dir*SPAN[kind]}

static func flight(m,dt:float,quiet:bool,mode:=Locomotion.RUN) -> void:
	var s=m.s
	var actor=m.player
	var dir:int=m.stair if m.stair else m.destination-s.level
	var pace:float=preload("res://pack/return_load.gd").pace(s)
	if not m.stair:
		var route:=point(s,dir,m.vertical_choice)
		if route.is_empty():
			m.destination=-1
			m.goal=""
			m.vertical_choice=""
			return
		m.vertical_choice="drop" if route.kind=="drop" else "normal"
		var feet:Vector2=actor.position
		feet.x=move_toward(feet.x,route.entry,dt*Locomotion.travel_speed(s,mode,quiet)*pace)
		_pose(m,feet,"walk")
		s.feet=feet
		if feet.x!=route.entry: return
		actor.begin_flight(feet)
		m.stair=dir
		m.vertical_kind=route.kind
		m.vertical_x=route.x
		m.vertical_progress=0. if dir>0 else 1.
		return
	# 存档脚点留在入口。跨层期间只有实际演员移动，落地后一次性提交层号和脚点。
	var kind:String=m.vertical_kind
	var landing:=Vector2(m.vertical_x-dir*SPAN[kind],765-150*(s.level+dir))
	var powered:=kind in ["lift","escalator","drop"]
	var speed:float={"lift":1.36,"escalator":1.22,"drop":3.9,"pipe":pace*.93,
		"heap":pace*1.1,"spiral":pace*.89}.get(kind,pace)
	var p:Vector2=actor.climb(dt,landing,quiet and not powered,speed)
	var landed:=p==landing
	var u:=clampf((s.feet.y-p.y)/(150.*dir),0.,1.)
	var progress:=u if dir>0 else 1.-u
	if not landed:
		match kind:
			"lift":
				progress=smoothstep(0.,1.,progress)
			"spiral":
				p.x=m.vertical_x+SPAN.spiral*cos(progress*PI*3.)
			"pipe":
				# 攀管每次收臂后有短暂停顿。
				progress-=sin(progress*TAU*7.)*.015
			"heap":
				progress+=sin(progress*PI*4.)**2*.037
			"drop":
				# 水平蹬离边缘，向下加速落在下一层，不能反向攀上。
				progress=1.-u*u
		p.y=765.-150.*(minf(s.level,s.level+dir)+progress)
	m.vertical_progress=progress
	_pose(m,p,"idle" if powered else ("up" if dir>0 else "down"))
	if not landed: return
	s.level+=dir
	s.feet=p
	if kind=="pipe": s.harbor.TrailRun.StreetLife.Chain.release(s.harbor.trail)
	# 旧帆布和软袋护住落脚，载重仍决定落地声能传多远。只触发一次同层调查。
	if kind=="drop": s.run.noise(p.x,s.level,144.+minf(156.,s.inv.weight()*.009))
	m.stair=0
	m.vertical_kind=""
	m.vertical_choice=""
	# 点击另一层的物件会继续走向物件，按键换层则停在出口。
	m.destination=s.level if m.goal!="" else -1
	m.refresh()

static func _pose(m,feet:Vector2,phase:String) -> void:
	var actor=m.player
	var distance:=feet.distance_to(actor.position)
	m._moving=distance>0.
	if not is_equal_approx(feet.x,actor.position.x): m.facing=1 if feet.x>actor.position.x else -1
	actor.position=feet
	actor.pose(m.facing,m._moving and phase!="idle")
	if m._moving and phase!="idle": actor.travel(phase,distance)
