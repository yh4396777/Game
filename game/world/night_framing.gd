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
var _frame_y:=0.
var _double:=0.
var _block:=Vector2i(-1,-1)
var _deck:={}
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
	_double=0.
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
	_frame_y=low-(137. if tiers else (92. if outside else 85.))
	_double=1. if tiers else 0.
	if avenue:
		_walkway(m,feet.x)
	elif not wing and not m.stair:
		# 两张外墙共用一截门槛，镜头也在同一个世界位置混合两边的标高。
		# 门闩没开时不预览墙后，没走楼梯也不会因途经梯脚而升降。
		if left_open: _join(m,0,feet.x-walls.x-123.)
		if right_open: _join(m,2,walls.y-123.-feet.x)

func _join(m,slot:int,distance:float) -> void:
	var u:=.5*(1.-smoothstep(0.,300.,maxf(0.,distance-28.)))
	if u<=0.: return
	var adjacent:Dictionary=m.street.trail_stage._blocks[slot]._row
	var section:Dictionary=m.s.harbor.TrailRun.Layout.sections[adjacent.id]
	var two:bool=section.top>section.base
	var target:float=765.-150.*section.base-(137. if two else 89.)
	_frame_y=lerpf(_frame_y,target,u)
	_double=lerpf(_double,1. if two else 0.,u)

# 旧线的上下绕行道可以跨十多块。按护栏起讫取景，在梯脚出现前带出下一层，
# 中段固定地平线。换块后邻街与当前街读同一片踏板，复电和开支梯不重算构图。
func _walkway(m,x:float) -> void:
	var t=m.s.harbor.trail
	var r:Dictionary=t.road
	var block:=Vector2i(r.line,r.index)
	if block!=_block:
		_block=block
		_deck={}
		for shift in [0,-1,1]:
			var slab:Dictionary=m.s.harbor.TrailRun.Decks.profile(r,r.index+shift)
			if not slab: continue
			if shift<0 and not slab.tail or shift>0 and not slab.head: continue
			_deck=slab
			_deck.x+=shift*t.Roads.WIDTH
			break
	if not _deck: return
	var cover:=1.
	if _deck.head: cover=1.-smoothstep(102.,444.,_deck.x-x)
	elif _deck.tail: cover=1.-smoothstep(102.,444.,x-_deck.x)
	if m.stair or m.s.level!=m.s.harbor.TrailRun.Decks.street(m.s): cover=1.
	var bottom:=low+(150. if _deck.offset<0 else 0.)
	_frame_y=lerpf(low-92.,bottom-137.,cover)
	_double=cover
	tiers=cover>0.
	if tiers:
		roof=lerpf(low-220.,bottom-340.,cover)
		low=lerpf(low,bottom,cover)

func elevation(m,feet:Vector2,entry:float,headroom:float) -> float:
	if street: return _frame_y
	var y:=feet.y-headroom
	if not m.house.visible: return y
	var direction:int=m.stair
	if not direction and m.destination>=0: direction=signi(m.destination-m.s.level)
	if direction:
		var start:float=m.building.FLAT.y if direction>0 else m.building.FLAT.x
		var approaching:=1. if m.stair else 1.-smoothstep(30.,210.,absf(feet.x-start))
		return lerpf(y,765.-150.*m.s.level-direction*75.-65.,approaching)
	return y-entry*33.

func travel_scale(m,walking:bool) -> float:
	if wing and not outside:
		return 2.22 if tiers else clampf(2.76-(low-roof-160.)*.004,2.40,2.69)
	# 窄口只动一次景别。停步看一件东西稍收近，路过沿街连续几道梯子不抽拉。
	var near:float=m.STREET_SCALE if avenue else (2.47 if outside else 2.44)
	if not walking and not avenue: near+=.06
	return lerpf(near,m.FOLLOW_SCALE,_double)

# 室内梯段的末几步，让人和本层可见的门同框。取同时能容下的范围，
# 不追踪未开闩的门、密室、箱内物品，也不因远端机关变化而挪动机位。
func landing_x(m,landing:float) -> float:
	if not wing or not m.follow or not m.auto_zoom or m.T.reduced or m.goal!="": return INF
	var t=m.s.harbor.trail
	var band:=minf(450.,view.x*.65/maxf(1.,m.zoom*2.26))
	var left:=landing
	var right:=landing
	for door in t.gates().values():
		if door.axis or door.hidden or not door.open: continue
		if m.s.harbor.TrailRun.Layout.floor_at(t.at,door)!=m.s.level+m.stair: continue
		if absf(door.x-landing)>band: continue
		left=minf(left,door.x)
		right=maxf(right,door.x)
	if right-left<band*.52: return INF
	return clampf((left+right)*.5,landing-170.,landing+170.)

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
