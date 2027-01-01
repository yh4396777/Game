extends RefCounted
## 与角色、场景同用实际灯位。脚点是灯下地面，遮蔽和入射角在当前世界坐标里求。
const Actor=preload("res://world/actor.gd")
const Frame=preload("res://world/night_frame.gd")
const Shell=preload("res://world/wing_shell.gd")
const Roads=preload("res://raid/avenues.gd")
const Life=preload("res://raid/streetscape.gd")
const Deck=preload("res://raid/road_decks.gd")
const PROFILES:={
	"quay":.36,"roof":.31,"canal":.41,"tenement":.38,"market":.34,
	"loft":.50,"works":.47,"tunnel":.55
}
const MAX_LIGHTS:=12
var floors:=Vector2.ZERO
var _lamps:=PackedVector4Array()
var _bounds:=Rect2()
var _n:=0
var _active:=false
var _blackout:=Vector2.ZERO

func _init() -> void:
	_lamps.resize(MAX_LIGHTS)

func _light(x:float,y:float,radius:float,strength:float) -> void:
	if _n>=MAX_LIGHTS or strength<=.01: return
	var p:=Vector2(x,y-62.)
	if not _bounds.intersects(Rect2(p-Vector2(radius,115.),Vector2(radius*2.,230.))): return
	_lamps[_n]=Vector4(x,p.y,clampf(radius*.74,68.,172.),clampf(strength,0.,1.))
	_n+=1

func _house(m) -> void:
	var area:String=m.s.harbor.area
	_light(m.s.run.exit_x,765.-150.*m.s.run.exit_level,132.,.32)
	for lamp in Actor.Decor.LIGHTS.get(area,[]):
		var point:Vector3=lamp[0]
		_light(point.x,Actor.Decor.floor_at(point.y),point.z,lamp[2])
	if area in Actor.DESK_LIGHTS:
		var desk:Vector3=Actor.DESK_LIGHTS[area][0]
		_light(desk.x,desk.y,desk.z,.30 if area=="depot" and m.s.day.scarce else .91)
	if area=="apartment":
		_light(586.,465.,113.,.31)
		_light(754.,315.,166.,.27)

func _street(m) -> float:
	var stage=m.street.trail_stage
	if not stage.visible:
		floors=Vector2(465.,615.)
		for i in 3:
			_light(m.street.DOORS[i],615.,152.,m.street.door_light(i)*.82)
		for x in [593.,1137.]: _light(x,465.,151.,.88)
		return .37
	for lamp in stage.lights:
		_light(lamp.x,lamp.y,lamp.radius,lamp.power)
	if stage.avenue.visible:
		for lamp in stage.avenue.windows:
			_light(lamp.x,lamp.y,lamp.radius,lamp.power)
		# 看见断电段前先看见灯光衰减，走过区块分界时整屏不跳变。
		var trail=m.s.harbor.trail
		var index:int=trail.road.index
		var base:=Deck.street(m.s)
		var offset:int=Deck.profile(trail.road,index).get("offset",0)
		floors=Vector2(765.-150.*(base+maxi(offset,0)),765.-150.*(base+mini(offset,0)))
		var here:=index%Roads.SPAN
		if Life.dark(trail,index-here+30):
			var start:=Roads.BASE+(30-here)*Roads.WIDTH
			_blackout=Vector2(start,start+8*Roads.WIDTH)
		return .36
	floors=Vector2(765.-150.*stage._profile.top,765.-150.*stage._profile.base)
	var section:String=m.s.harbor.trail.at
	if section in Shell.OPEN_AIR: return .32
	return PROFILES[stage._profile.scene]

func reframe(m) -> void:
	# 暂停改宽高比也会多露出两侧的灯，重新剔除视口外的灯位。
	if _active: sync(m)

func sync(m) -> void:
	var grading:ShaderMaterial=m._grade
	if not m.s.away() or m.s.flow.stage=="walk":
		if _active:
			_active=false
			grading.set_shader_parameter("night_depth",0.)
		return
	_active=true
	_n=0
	_blackout=Vector2.ZERO
	_bounds=m.stage.global_transform.affine_inverse()*Frame.rect(m)
	var depth:=.48
	if m.street.visible: depth=_street(m)
	elif m.pier.visible:
		floors=Vector2(615.,615.)
		_light(m.pier.LAMP.x,615.,197.,1.)
		_light(m.pier.BOW.x,615.,216.,.71)
		depth=.35
	else:
		floors=Vector2(315.,765.)
		_house(m)
	if m.deep_ink or m.large_type: depth*=.66
	grading.set_shader_parameter("night_depth",depth)
	grading.set_shader_parameter("floor_limits",floors)
	grading.set_shader_parameter("stage_frame",Vector4(_bounds.position.x,_bounds.position.y,_bounds.size.x,_bounds.size.y))
	grading.set_shader_parameter("blackout",_blackout)
	grading.set_shader_parameter("bulb_count",_n)
	if _n: grading.set_shader_parameter("bulbs",_lamps)
