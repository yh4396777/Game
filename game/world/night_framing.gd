extends RefCounted
## 用场景的实墙、通路和人物脚点取景。所有距离均为缩放前的舞台坐标。
const Shell=preload("res://world/wing_shell.gd")
const Frame=preload("res://world/night_frame.gd")

var view:=Vector2(1600,900)
var walls:=Vector2.ZERO
var wing:=false
var outside:=false
var tiers:=false
var street:=false
var avenue:=false
var low:=0.
var roof:=0.
var near_stairs:=0.
var left_open:=false
var right_open:=false

func sample(m,feet:Vector2) -> void:
	view=Frame.rect(m).size
	street=m.street.visible
	avenue=street and not m.s.harbor.trail.road.is_empty()
	wing=false
	outside=m.pier.visible or avenue
	tiers=false
	left_open=false
	right_open=false
	near_stairs=0.
	low=615.
	roof=404.
	walls=Vector2(212.,1320.)
	if m.house.visible:
		if m.s.harbor.area=="apartment" and m.s.level==1: walls.y=1440.
		low=765.
		roof=135.
		return
	if not street: return
	if avenue:
		low=765.-150.*m.s.harbor.TrailRun.Decks.street(m.s)
		roof=low-220.
		walls=Vector2(0.,1600.)
	else:
		var t=m.s.harbor.trail
		var row:Dictionary=t.current()
		var section:Dictionary=m.s.harbor.TrailRun.Layout.sections[t.at]
		low=765.-150.*section.base
		var high:float=765.-150.*section.top
		tiers=section.top>section.base
		wing=row.has("wing")
		outside=row.id in Shell.OPEN_AIR if wing else not m.street.trail_stage.inside
		walls=Shell.bounds(row) if wing else Vector2(row.left-123.,row.right+123.)
		roof=Shell.ceiling(row,high) if wing else high-195.
		# 已接上邻街的楼层可以越过当前街的门框取景。其他层仍以封板为界。
		if not wing:
			var street_stage=m.street.trail_stage
			left_open=street_stage._blocks[0].visible and section.west==m.s.level
			right_open=street_stage._blocks[2].visible and section.east==m.s.level
	for id in ["level_up","level_down","level_drop","road_steps"]:
		var point:Array=m.places.get(id,[])
		if not point or point[1]!=m.s.level: continue
		near_stairs=maxf(near_stairs,1.-smoothstep(74.,259.,absf(feet.x-point[0])))
	if m.stair: near_stairs=1.

# 同一个梯井只取一次两层的中线。上楼、折返和绕柱都不会在中途切换观察楼层。
func elevation(m,feet:Vector2,entry:float,walking:bool,headroom:float) -> float:
	var y:=feet.y-headroom
	var direction:int=m.stair
	if not direction and m.destination>=0: direction=signi(m.destination-m.s.level)
	if not street:
		if not m.house.visible: return y
		if direction:
			var start:float=m.building.FLAT.y if direction>0 else m.building.FLAT.x
			var approaching:=1. if m.stair else 1.-smoothstep(30.,210.,absf(feet.x-start))
			return lerpf(y,765.-150.*m.s.level-direction*75.-65.,approaching)
		return y-entry*33.
	if not tiers and not avenue:
		# 屋顶上留出地平线，低顶房间的视线落在墙面和地面之间。
		return y-(10. if outside else clampf((low-roof)*.5-headroom,0.,20.))
	if avenue:
		if not direction and m.places.has("road_steps"): direction=m.s.harbor.TrailRun.Decks.change(m.s)
		if not direction: return y
	var bottom:float=765.-150.*mini(m.s.level,m.s.level+direction) if avenue else low
	var weight:=near_stairs
	if not direction and walking: weight*=.4
	if not avenue:
		if wing and not outside: weight=maxf(weight,.83)
		weight=maxf(weight,entry)
	# 屏幕下沿留给滤罐与背包。上层给头顶和门牌留白。
	return lerpf(y,bottom-138.,weight)

func travel_scale(m,walking:bool) -> float:
	var near:float=m.STREET_SCALE
	if wing and not outside:
		# 一间房用同一景别，途经多个门、柜、梯脚时不反复推拉。
		return 2.22 if tiers else clampf(2.76-(low-roof-160.)*.004,2.40,2.69)
	if outside and walking: near=2.41
	elif not outside: near=2.49
	return lerpf(near,m.FOLLOW_SCALE,near_stairs)

func limit_x(x:float,z:float) -> float:
	if avenue: return x
	var half:=view.x/(2.*z)
	# 街端门洞在通行线以外，实墙只露一条暗边。房间比画面窄时定住中轴。
	var lip:=66. if wing else (102. if not street else 150.)
	var room_half:float=(walls.y-walls.x)*.5
	var inset:=minf(half-lip,room_half)
	return clampf(x,-INF if left_open else walls.x+inset,INF if right_open else walls.y-inset)

func overview() -> Vector3:
	var size:=Vector2(walls.y-walls.x+102.,low-roof+146.)
	var z:=minf(1.76,minf(view.x/size.x,view.y/size.y))
	if avenue: z=1.
	return Vector3((walls.x+walls.y)*.5,(low+roof)*.5,z)

# 最紧的手动变焦、失帧和突然折返时也要看得到操作者和落脚处。
func protect(center:Vector2,foot:Vector2,z:float) -> Vector2:
	var span:=(view*.5-Vector2(135.,100.))/z
	return center.clamp(foot-span,foot+span-Vector2(0,115))
