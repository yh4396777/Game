extends RefCounted
## 只跟踪已呈现的来路。落点、开闩、可通行的楼层仍由夜探路线决定。
var continuous:=false
var through:=false
var _trip:=0
var _area:=""
var _street:=""
var _road:={}
var _direction:=Vector2.ZERO
var _duration:=0.
var _screen:=ShaderMaterial.new()

func _init() -> void:
	_screen.shader=preload("res://world/passage.gdshader")

# 只有真正从街端跨出的同层通路才延续跟拍。排水渠、水管和直街入口
# 可能连接同一对地段，要同时检查出发点和落脚点。
func _axis(m) -> int:
	var s=m.s
	var t=s.harbor.trail
	var from:Vector2=m.player.position
	if _area!="street" or s.harbor.area!="street" or from.y!=s.feet.y: return 0
	if _road:
		if t.road: return 0
		var axis:=1 if t.at==t.Roads.LINKS[_road.line][1] else -1
		var edge:int=t.Roads.BASE+(t.Roads.WIDTH if axis>0 else 0)
		return axis if absf(from.x-edge)<=47. and t.Roads.end_at(_road,axis) else 0
	if t.road:
		if t.road.index==t.Roads.hub(t.road.line,t.Roads.WEST): return 1
		if t.road.index==t.Roads.hub(t.road.line,t.Roads.EAST): return -1
		return 0
	var gate:Dictionary=t.gates(_street).get("trail_"+t.at,{})
	if gate and absf(from.x-gate.x)<=47. and s.feet.x==gate.arrival: return gate.axis
	return 0

func enter(m,reset:bool) -> void:
	var s=m.s
	var t=s.harbor.trail
	var trip:int=s.run.get_instance_id() if s.harbor.roaming and s.away() else 0
	if reset or trip!=_trip:
		continuous=false
		through=false
		_direction=Vector2.ZERO
		_duration=0.
		if trip and trip==_trip and (_area!=s.harbor.area or _street!=t.at or _road!=t.road):
			var axis:=_axis(m)
			var room:Dictionary=t.current()
			var street:bool=s.harbor.area=="street" and not t.road
			through=axis!=0
			continuous=through and not room.has("wing")
			if through:
				m.facing=axis
			elif _road and t.road and _road.line==t.road.line and s.harbor.TrailRun.Passage.mate(t.road.line,_road.index)==t.road.index:
				# 从站内背道出来，面向原先所选的方向，不因出口在画面的另一侧而转身。
				m.facing=signi(t.road.index-_road.index)
			elif street:
				m.facing=1 if s.feet.x<(room.left+room.right)*.5 else -1
			if not through:
				# 从门洞探身出来的第一帧就要朝向落脚处。不能把原地图
				# 支撑脚的锚点和转身惯性带进另一间房。
				m._moving=false
				m.building.keeper.initialized=false
			_direction=Vector2(m.facing,0)
			# 半途缩放时过门，旧房间的中心点已不在新图内。保留手动倍率，
			# 只中止旧构图的插值。同层街道的插值则跟镜头一起换原点。
			if not continuous or not m.follow: m._elapsed=1.
			if street and _area=="street" and not _road and not continuous:
				# 高塔的实际楼层不等于局部楼层。楼梯间应按建筑层数判断
				# 上下，即使两间房都把本层画在同一条局部地面线上。
				var old:Dictionary=t.SEGMENTS[_street]
				if room.has("wing") and room.wing==old.get("wing") and room.floor!=old.floor:
					_direction=Vector2(0,signi(old.floor-room.floor))
	elif _road and t.road and _road.line==t.road.line and abs(_road.index-t.road.index)==1:
		# 直街和侧巷内部已由 avenues.move 同步换原点。站名变化也不重播推镜。
		continuous=true
	_trip=trip
	_area=s.harbor.area
	_street=t.at
	_road=t.road.duplicate()

func cut(m) -> void:
	# 保留原来的转场计时与输入规则。仅在本次过门时替换遮幕，
	# 首次出门、回店、读档和换柜台机位不继承上次的方向。
	if m._fade<=0.: _direction=Vector2.ZERO
	if _direction==Vector2.ZERO or m.T.reduced:
		if m._curtain.material==_screen: m._curtain.material=null
		return
	if _duration==0.:
		_duration=m._fade
		m._curtain.material=_screen
		_screen.set_shader_parameter("direction",_direction)
		_screen.set_shader_parameter("jamb",not continuous)
	_screen.set_shader_parameter("remaining",m._fade/_duration)
