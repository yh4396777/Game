extends Node2D
## 路、梯脚和灯池取自同一张剖面。静物只在地段或互动状态变化时重画。
const PropLight=preload("res://world/prop_light.gd")
const Scheme=preload("res://world/scene_light.gd")
const Distance=preload("res://world/harbor_depth.gd")
const Vertical=preload("res://raid/vertical_routes.gd")
const SetDress=preload("res://world/street_props.gd")
const Detail=preload("res://raid/streetscape.gd")
var dressing:Array=[]
var blackout:=false
const Yards=preload("res://raid/yards.gd")
var machine:Dictionary={}
const Ways=preload("res://world/vertical_props.gd")
var _transit:=Node2D.new()
var _handrail:=Node2D.new()
var _tracks:Array[Dictionary]=[]
var _riding:=""
var _shaft:=0.
var _rise:=0.
var _clock:=0.
var scheme:Dictionary
const Layout = preload("res://raid/trail_layout.gd")
const Roads = preload("res://raid/avenues.gd")
const Props = preload("res://world/receptacle_props.gd")
const Bottom = preload("res://raid/false_bottom.gd")
const Seal = preload("res://world/freight_seal.gd")
const Fittings = preload("res://world/access_props.gd")
const ThemeArt = preload("res://ui/theme.gd")
const Signs = preload("res://world/passage_signs.gd")
const WingArt = preload("res://world/wing_art.gd")
const Edge = preload("res://world/trail_edges.gd")
const Marks=preload("res://world/waymarks.gd")
const DOCK = preload("res://art/pier.png")
const HULL = preload("res://art/below_deck.png")
const Frontage=preload("res://world/street_frontage.gd")
const FAR = preload("res://art/far.png")
const BITS = preload("res://art/apron.png")
const ECHO = preload("res://art/echo.png")
const WARM := Color("ffcc80")
const COLD := Color("9cd9e0")
var _street
var _s
var _row: Dictionary
var _profile: Dictionary
var _tint: Color
var _floor: float
var _props: Dictionary
var _gates: Dictionary
var _access: Dictionary
var _edges: Array[RefCounted]=[]
var _age := 0.
var _far := Node2D.new()
var _shore := Node2D.new()
var _sea_air := Node2D.new()
var _street_origin:=0.
var _blocks:=[Frontage.new(),Frontage.new(),Frontage.new()]
var avenue:=preload("res://world/avenue.gd").new()
var _scene := Node2D.new()
var folk:=preload("res://world/road_folk.gd").new()
var life:=preload("res://world/street_life.gd").new()
var _cat_lane:=Node2D.new()
var device:=preload("res://world/watch_device.gd").new()
var _spill := Node2D.new()
var _close := Node2D.new()
var inside := false
var home_pull:=0.
var crossing_pull:=0.
var crossing_at:=""

func pull_crossing(id:String,value:float)->void:
	var current:=id if value>0. else ""
	if crossing_at==current and is_equal_approx(crossing_pull,value): return
	crossing_at=current
	crossing_pull=value
	_scene.queue_redraw()


func pull_home(value:float)->void:
	if is_equal_approx(value,home_pull): return
	home_pull=value
	_scene.queue_redraw()

var lights: Array[Dictionary] = []

func _init() -> void:
	for node in [_far,_shore,_sea_air,avenue]+_blocks+[_scene,_transit,device,_cat_lane,folk,_spill,_handrail,_close]: add_child(node)
	Distance.soften(_far)
	_shore.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shore.draw.connect(_quayside)
	_sea_air.draw.connect(_estuary)
	_cat_lane.add_child(life)
	_transit.draw.connect(_connections.bind(false))
	_handrail.z_index=1
	_handrail.draw.connect(_connections.bind(true))
	_far.draw.connect(_backdrop)
	_scene.draw.connect(_stage)
	_spill.draw.connect(_lighting)
	_close.draw.connect(_foreground)
	_close.z_index = 1

func bind(street,s) -> void:
	_street=street
	_s=s
	scheme=Scheme.pick(s)
	machine={}
	dressing.clear()
	blackout=false
	_tracks.clear()
	_edges.clear()
	for block in _blocks: block.hide()
	_transit.queue_redraw()
	_handrail.queue_redraw()
	var trail=s.harbor.trail
	folk.sync(s,scheme)
	_cat_lane.position=Vector2.ZERO
	if trail.road or trail.current().has("wing"): life.bind(s)
	device.bind(s)
	avenue.visible=not trail.road.is_empty()
	_far.visible=not avenue.visible
	_shore.visible=_far.visible and (not trail.current().has("wing") or trail.at in WingArt.Shell.OPEN_AIR or trail.current().get("wing","")=="tower")
	_sea_air.visible=_shore.visible
	_close.visible=not avenue.visible
	if avenue.visible:
		inside=false
		_floor=765.-150.*s.harbor.TrailRun.Decks.street(s)
		lights.clear()

		blackout=Detail.dark(trail,trail.road.index)
		avenue.bind(s)
		machine=Yards.station(s,trail.road.index)
		if machine:
			var bulb:Color=Color("d36b42") if machine.broken else (Color("80d7bc") if machine.done else (scheme.lamp if machine.ready else Color("d36b42")))
			_add(machine.x-27,765-150*machine.level,bulb,129,.62)
		if folk.visible and folk.position.x>=Roads.BASE and folk.position.x<=Roads.BASE+Roads.WIDTH:
			_add(folk.position.x-110.,_floor,scheme.lamp,248.,.96,true)
		for shift in [-1,0,1]:
			var lane:Dictionary=s.harbor.TrailRun.Decks.live(s,trail.road.index+shift)
			var index:int=trail.road.index+shift
			for x in Roads.portals(trail.road.line,index).values():
				_add(x+shift*Roads.WIDTH,_floor,WARM,167,.68,true)
			for group in Detail.groups(s,index):
				group.x+=shift*Roads.WIDTH
				group.dim=Detail.dark(trail,index)
				group.lit=group.kind=="lamp" and Detail.lamp(trail,group)
				dressing.append(group)
				if group.lit: _add(group.x,765-150*group.level,scheme.lamp,231,.98)
			if index>=0 and index<Roads.COUNT and index%Roads.SPAN in range(30,38) and not Detail.dark(trail,index):
				_add(shift*Roads.WIDTH+591,_floor,scheme.lamp,260,.86,true)
			if not lane.get("stairs",false): continue
			var x:float=lane.x+shift*Roads.WIDTH
			var lower:=maxf(_floor,_floor-lane.offset*150.)
			if not lane.get("chain",false): _track(lane.climb,x,lower)
			_add(x-Vertical.SPAN[lane.climb]-87.,lower-150,COLD,156,.62,true)
		_tint=scheme.ambient
		var points:=Roads.spots(trail.road,s.level)
		for id in points:
			var spot:Array=points[id]
			if id in Roads.SPURS: continue
			if id in ["road_east","road_west"]:
				var edge=Edge.road_end(Vector2(spot[0],_floor),1 if id=="road_east" else -1,trail.road.line)
				_edges.append(edge)
				_add(edge.lamp_x(),_floor,edge.lantern,156,.8)
			elif id.begins_with("waybox_"): _add(spot[0]+79,_floor,scheme.lamp,172,.74,true)
			else: _add(spot[0],_floor,scheme.lamp,136,.71)
		_scene.queue_redraw()
		_spill.queue_redraw()
		return
	_row=trail.current()
	_profile=Layout.sections[trail.at]
	_street_origin=_anchor(trail)
	_tint=Color(trail.ZONES[_row.zone].color)
	_floor=765.-150.*_profile.base
	inside=_row.has("wing") or _profile.scene in ["tunnel","loft","works"]
	if _profile.top>_profile.base:
		_track(_profile.climb,_profile.stair,_floor)
		if _profile.has("drop"): _track("drop",_profile.drop,_floor)
	_props=trail.stories.props(s)
	_gates=trail.gates()
	_access=s.harbor.TrailRun.Access.routes(s)
	lights.clear()
	if _row.has("wing"):
		WingArt.sources(self)
		for node in get_children(): node.queue_redraw()
		return
	_edges=Edge.section(_row,_gates,_access)
	_frontages(trail)
	if _cat_lane.position.x==0.: life.bind(s)
	for edge in _edges:
		if edge.passage!=Edge.Passage.END:
			_add(edge.lamp_x(),edge.foot.y,edge.lantern,156,.8)
	# 光来自有支撑的灯和窗，而不是每封信或箱子本身。邻近物共享灯池。
	if trail.at==trail.HOME:
		_add(trail.HOME_X,_floor,scheme.lamp,217,.91)
		_add(873,_floor,scheme.lamp,173,.84)
		_add(1096,_floor,COLD,164,.59)
	if s.harbor.TrailRun.Crates.waiting(s):
		_add(270,_floor-43,WARM,126,.66)
		_add(338,_floor-100,Color("eeae60"),88,.52)
	if _row.site!="": _add(_row.door,_floor,scheme.lamp,163,.82)
	for gate in _gates.values():
		var at_y:=765.-150.*Layout.floor_at(trail.at,gate)
		if WingArt.entrance(gate): _add(gate.x+33,at_y,WingArt.lamp(gate.dest.get_slice("_",0)),155,.82)
		elif not gate.axis and gate.kind!="stair": _add(gate.x,at_y,COLD if gate.open else Color("fa8354"),104,.36)
	if _row.bin!="": _add(_row.box+83,765.-150.*_profile.box,scheme.lamp,201,.85,true)
	for id in _props:
		var point:Dictionary=_props[id]
		var level_y:float=765.-150.*point.level
		if id=="story_coat": _add(point.x+30,level_y,scheme.lamp,132,.88)
		elif point.kind=="lamp":
			if id in ["story_apron_lamp","story_garden","story_lightbox"] and not point.done: continue
			_add(point.x,level_y,scheme.lamp,137,.71)
		elif inside: _add(point.x-94,level_y,scheme.lamp,206,.65,true)
	if _profile.top>_profile.base: _add(_profile.stair-Vertical.SPAN[_profile.climb]-87.,_floor-150,COLD,176,.56,true)
	for node in get_children(): node.queue_redraw()

func _anchor(trail)->float:
	var length:float=trail.RIGHT-trail.LEFT-trail.INSET
	if not _row.has("wing"): return _row.map[0]*length
	# 楼层在纸图上单独排版。实际窗外的灯塔、码头与烟囱要对着原来走进来的那道外门。
	for gate in trail.gates(_row.wing+"_entry").values():
		var outside:Dictionary=trail.SEGMENTS[gate.dest]
		if not outside.has("wing"):
			return outside.map[0]*length+gate.arrival-gate.x
	return _row.map[0]*length

func _frontages(trail) -> void:
	var span:=Vector2(-1540.,3200.)
	for gate in _gates.values():
		if not gate.axis or not gate.open or gate.hidden: continue
		var dest:Dictionary=trail.SEGMENTS[gate.dest]
		if dest.has("wing") or Roads.between(trail.at,gate.dest)>=0: continue
		if _access.get("trail_"+gate.dest,{}).get("state","open")=="": continue
		# 两端各留半个进门步幅。标签、鼠标热区和楼层判定都不随预览扩展。
		var cut:float=gate.x-gate.axis*trail.INSET*.5
		var dx:float=gate.x-gate.arrival
		# 穿过街口时猫可能还在身后。等它离开画面再切到下一处歇脚点。
		if life.visible and life._s==_s and life._day==_s.day.day and life._place==gate.dest:
			_cat_lane.position.x=dx
		if gate.axis>0:
			_blocks[2].bind(dest,Vector2(cut,span.y),dx,_s)
			span.y=cut
		else:
			_blocks[0].bind(dest,Vector2(span.x,cut),dx,_s)
			span.x=cut
		var other:Dictionary=Layout.sections[gate.dest]
		var level:=Layout.floor_at(trail.at,gate)
		for edge in _edges:
			if edge.side!=gate.axis: continue
			edge.joined=true
			edge.above=maxi(_profile.top,other.top)>level
			edge.below=mini(_profile.base,other.base)<level
	_blocks[1].bind(_row,span,0.,_s)

func _add(x:float,y:float,hue:Color,radius:float,power:float,pole:=false) -> void:
	if pole:
		if x>1360: x-=166.
		for source in lights:
			if source.y==y and absf(source.x-x)<151.: return
	lights.append({"x":x,"y":y,"radius":radius,"tint":hue,"power":power*scheme.light,"pole":pole})

func light_at(foot:Vector2) -> PropLight.Light:
	var key:Color=scheme.lamp
	var direction:=Vector2(-.65,-1.)
	var strongest:=0.
	var sources:=lights+avenue.windows if avenue.visible else lights
	for source in sources:
		var dx:float=source.x-foot.x
		if absf(foot.y-source.y)>2.: continue
		var amount:float=source.power*(1.-smoothstep(8.,source.radius,absf(dx)))
		if amount>strongest:
			strongest=amount
			key=source.tint
			direction=Vector2(dx,-86.)
	var weather=_street._air
	var rain:float=0. if inside else weather.rain_at(foot)
	var wet:float=0. if inside else weather.wetness
	return PropLight.sample(scheme.ambient.darkened(.29 if blackout else 0.),key,direction,rain,strongest,wet)

func life_frame(m,dt:float) -> void:
	if _cat_lane.position.x!=0. and dt>0.:
		var screen:=preload("res://world/night_frame.gd").rect(m)
		if not screen.grow(50.*m.stage.scale.x).has_point(life.global_position):
			_cat_lane.position=Vector2.ZERO
			life.bind(_s)
	life.frame(dt,m.player.position-_cat_lane.position,m.quiet)

func _fixtures() -> void:
	for source in lights:
		if not source.pole: continue
		pole(_scene,Vector2(source.x,source.y),source.tint)

func pole(c:Node2D,foot:Vector2,tint:Color) -> void:
	var mount:=foot+Vector2(25,-134)
	var base:=Vector2(mount.x,foot.y)
	light_at(base).shade(c,base,13,134,"metal")
	c.draw_line(base,mount,Color("11191f"),5,true)
	c.draw_line(base-Vector2(2,0),mount-Vector2(2,0),Color("6e6b5e"),.9,true)
	c.draw_line(mount+Vector2(0,27),mount-Vector2(24,0),Color("262d2c"),2,true)
	c.draw_line(mount,mount-Vector2(33,0),Color("1a242a"),4,true)
	for dy in [0,7,87,114]:
		c.draw_rect(Rect2(base.x-4,base.y-dy-4,8,4),Color("303430"))
		c.draw_line(base-Vector2(4,dy+4),base+Vector2(3,-dy-4),Color("938870"),.8)
	c.draw_texture_rect_region(preload("res://art/harbor_furniture.png"),Rect2(foot.x-18.5,foot.y-135,37,29),Rect2(560,342,418,335),tint)

func frame(pan:float,age:float) -> void:
	if avenue.visible:
		avenue.weather(_street._air)
		avenue.frame(pan,age)
	if _far.visible and _row:
		# 相邻街区的地平线共用整条街的横坐标，过门不重置吊机与远山。
		_far.position.x=wrapf(pan*.72-_street_origin*.28,-2584.,2584.)
		_shore.position.x=wrapf(pan*.34-_street_origin*.66,-728.,728.)
		if _shore.visible:
			var air=_street._air
			var mist:=clampf(.87*(1.-air.visibility)+air.intensity*.26,0.,.84)
			_shore.modulate=Color(1.,1.,1.,1.-.49*mist)
			var drift:float=0. if ThemeArt.reduced else 99.*sin(air.drift*.21)
			_sea_air.position.x=_shore.position.x+drift
			_sea_air.modulate.a=.31+mist*.79
	_close.position.x=wrapf(-pan*.155-_street_origin*1.155,-1192.,1192.)
	_age=age
	_spill.queue_redraw()

func _track(kind:String,x:float,y:float) -> void:
	_tracks.append({"kind":kind,"foot":Vector2(x,y)})

func pose(kind:String,x:float,height:float,clock:float) -> void:
	if _tracks.is_empty(): return
	var redraw:=_riding!=kind or _rise!=height or _shaft!=x
	_riding=kind
	_shaft=x
	_rise=height
	_clock=clock
	for way in _tracks:
		if way.kind=="escalator" and not ThemeArt.reduced: redraw=true
	if redraw:
		_transit.queue_redraw()
		_handrail.queue_redraw()

# 离开站台结算时可能先清空道路，下一帧才切回铺子。已排队的旧街绘制不可读新场景。
func _current() -> bool:
	if not _s or not _s.harbor.roaming or _s.harbor.area!="street": return false
	var t=_s.harbor.trail
	if not avenue.visible: return t.road.is_empty() and _row.get("id")==t.at
	return not t.road.is_empty() and avenue._line==t.road.line and avenue._index==t.road.index

func _connections(front:bool) -> void:
	if not _current(): return
	for way in _tracks:
		var at:Vector2=way.foot
		var aboard:bool=_riding==way.kind and is_equal_approx(_shaft,at.x)
		if front and not aboard: continue
		var height:=float(765.-150.*_s.level < at.y-75.)
		if aboard: height=_rise
		var light:=light_at(at)
		if not front:
			# 乘梯时让同一块踏板一直承托双脚，反向运行也沿相同轨迹。
			var seconds:=height*16./3. if aboard and way.kind=="escalator" else _clock
			Ways.draw(_transit,way.kind,at,light,seconds,height)
		# 从旁经过的人在护栏外。真正上梯后才从栏杆后面通过。
		if aboard==front: Ways.foreground(_handrail if front else _transit,way.kind,at,light,height)
	# 饭棚的铃钉在干船坞那摞梯箱朝街的一面，不能被箱板和渔网埋住。
	if not front and not avenue.visible and _row.id=="drydock" and _props.has("story_supper_bell"):
		relic(_transit,"story_supper_bell",_props.story_supper_bell,_row.id)

func _backdrop() -> void:
	if not _current(): return
	var high:bool=(not _row.has("wing") and _profile.base>=2) or _row.id in ["mill_roof","dorm_roof"]
	var art:Texture2D=FAR if high else _street.PORT
	var rise:=_elevation()
	var tint:=Color("667c91").lerp(_tint,.09)
	Distance.hills(_far,art,-430.,_floor-859-rise,2584.,1190.,tint,art==FAR)

func _elevation()->float:
	return clampf(float(_row.get("floor",1))-1.,0.,8.)*22.

func _quayside() -> void:
	if not _current() or not _shore.visible: return
	# 隔街的店面可以从住户换成厂房。同一条街背后的对岸却不会跟着更换。
	var height:=98. if _profile.base>=2 else (31.+22.*float(_profile.base))
	var lane:=0
	if _row.zone=="works" or _profile.base==0: lane=2
	elif _row.zone in ["signal","harbor"]: lane=1
	if _row.has("wing"): height=53.+_elevation()*.51
	var paint:=Color("697f93").lerp(_tint,.11)
	Distance.wharf(_shore,lane,_floor+height,Color(paint,.73))

func _estuary() -> void:
	if not _current() or not _shore.visible: return
	var tone:=Color("95adbf").lerp(_tint,.09)
	for i in range(-1,3):
		var x:float=1456.*i
		_street._glow(_sea_air,Vector2(x+201,_floor-88),964,148,Color(tone,.33))
		_street._glow(_sea_air,Vector2(x+798,_floor-49),838,102,Color(tone,.25))
		_street._glow(_sea_air,Vector2(x+1072,_floor-117),874,219,Color(tone,.18))

func _picture(art:Texture2D,source:Rect2,x:float,y:float,w:float,h:float,tint:=Color.WHITE) -> void:
	_scene.draw_texture_rect_region(art,Rect2(x-w*.5,y-h,w,h),source,tint)

func _stage() -> void:
	if not _current(): return
	var c:=_scene
	var y:=_floor
	var t=_s.harbor.trail
	if avenue.visible:
		_s.harbor.TrailRun.Decks.draw(c,t.road,y)
		for edge in _edges: edge.draw(c)
		for row in dressing:
			var sole:=Vector2(row.x,765.-150.*row.level)
			SetDress.furnish(c,sole,row,light_at(sole),row.dim,row.lit)
		_fixtures()
		if machine:
			var base:=Vector2(machine.x,765-150*machine.level)
			light_at(base).shade(c,base,95,121,"metal")
			preload("res://world/yard_gauges.gd").draw(c,machine)
		var spots:=Roads.spots(t.road,_s.level)
		for id in spots:
			var foot:=Vector2(spots[id][0],y)
			if id=="road_stop": _station(foot,Roads.name_of(t.road))
			elif id.begins_with("waybox_"): Props.at_site(c,_s.inv,id,foot,light_at(foot))
		for shift in [-1,0,1]:
			var index:int=t.road.index+shift
			var doors:=Roads.portals(t.road.line,index)
			for id in doors:
				var back:bool=id=="road_spur_back"
				var east:bool=index>Roads.hub(t.road.line,Roads.JUNCTION) if back else id=="road_spur_e"
				_spur_door(Vector2(doors[id]+shift*Roads.WIDTH,y),east,back)
		return
	var key:String=_s.harbor.trail.at
	if _row.has("wing"):
		WingArt.room(self)
		preload("res://world/wing_passages.gd").draw(self)
		return
	for edge in _edges:
		if key!=t.HOME or edge.side>0: edge.draw(c)
	if key=="laundry" and not t.platform.is_empty(): _station(Vector2(Roads.BOARD,y),Roads.name_of(t.platform))
	if key=="shop":
		Marks.porch_latch(c,Vector2(t.HOME_X,y),home_pull)
		c.draw_line(Vector2(t.HOME_X-32,y),Vector2(t.HOME_X+32,y),WARM,2)
		_picture(preload("res://art/opening_objects.png"),Rect2(635,6,622,599),831,y,104,87)
		_picture(ECHO,Rect2(180,150,1242,568),1024,y-53,58,29)
		_picture(BITS,Rect2(5,25,481,476),1018,y,77,73)
		if _s.harbor.tide(_s.day.day)=="low":
			_picture(_street.FRONT,Rect2(901,737,323,327),_s.harbor.FORESHORE,y,64,62,Color("a9bdcb").lerp(_tint,.14))
	for gate in _gates.values():
		if gate.axis or gate.hidden: continue
		var at_y:=765.-150.*Layout.floor_at(key,gate)
		var x:float=gate.x
		if WingArt.entrance(gate):
			WingArt.portal(self,gate,at_y,gate.dest.get_slice("_",0))
		elif gate.kind=="stair":
			var foot:=Vector2(x,at_y)
			Ways.gate(c,foot,Layout.base(gate.dest)>_profile.base,light_at(foot))
		else:
			_door(x,at_y,gate.open,gate.usable or _s.harbor.trail.Routes.available(_s,gate))
			if gate.latch=="anchor":
				preload("res://world/working_passage.gd").crane(c,_s,Vector2(x,at_y),crossing_pull if crossing_at==t.Routes.CHAIN else 0.,gate.usable or t.Routes.available(_s,gate))
			else: preload("res://world/street_portals.gd").shortcut(c,Vector2(x,at_y),gate.latch)
			if gate.latch=="tram" and key=="pump" and not gate.usable:
				preload("res://ui/dynamo_draw.gd").terminal(c,Vector2(x,at_y),t.Routes.available(_s,gate))
	_fixtures()
	for route in _access.values():
		var state:String=route.state
		if route.kind=="drain" and _s.harbor.tide(_s.day.day)=="east": state="flood"
		var at:=Vector2(route.x,765-150*route.level)
		Fittings.draw(c,at,route.kind,state,light_at(at),route.front,route.id)
	if _s.harbor.TrailRun.Crates.waiting(_s):
		const Cart=preload("res://world/bakery_art.gd")
		Cart.parked(c,light_at(Cart.PARKED.get_center()))
	_container()
	for id in _props:
		if id!="story_supper_bell": relic(c,id,_props[id],key)

func _container() -> void:
	var loc:String=_row.bin
	if loc=="": return
	var box:=Vector2(_row.box,765-150*_profile.box)
	var light:=light_at(box)
	Props.at_site(_scene,_s.inv,loc,box,light)
	if loc==preload("res://shop/landed_goods.gd").SLUICE:
		preload("res://ui/dynamo_draw.gd").badge(_scene,box-Vector2(2,42),Color("d6b478"))
	var seal:=Bottom.state(_s,loc)
	if seal in ["sealed","open"]:
		Seal.draw(_scene,loc,box,light,_profile.box>_profile.base,seal=="open",Bottom.double_lock(_s,loc))

func _station(foot:Vector2,station:String) -> void:
	preload("res://world/street_shelter.gd").draw(self,foot,station)


# 门楣的单、双铜扣在两侧配对。朝向直街的一面有暖灯，支巷保留各自的冷暖标记。
func _spur_door(foot:Vector2,east:bool,back:bool) -> void:
	var head:=foot-Vector2(0,122)
	var c:=_scene
	var light:=light_at(foot)
	var iron:Color=light.tint(Color("475157"),"metal")
	var lamp:Color=WARM if back or not east else COLD
	light.shade(c,foot,89,128,"metal")
	c.draw_rect(Rect2(foot.x-41,foot.y-119,82,119),Color("141e24"))
	# 西巷穿过雨棚，东巷钻过铆钉梁。到支巷后从同一框架望回直街。
	_picture(_street.PORT if back else (HULL if east else DOCK),
		Rect2(622,370,202,329) if back else (Rect2(47,8,139,225) if east else Rect2(1106,309,164,374)),
		foot.x,foot.y,74,115,Color("97bac6") if back else Color("85959b"))
	if not east: _picture(Marks.Shop,Rect2(932,216,664,76),foot.x,foot.y-115,115,23)
	for side in [-1,1]:
		var base:=foot+Vector2(side*40,0)
		Marks._bar(c,base,base-Vector2(0,123),9.,iron)
		if east:
			Marks._bar(c,base-Vector2(0,75),head+Vector2(side*6,4),7.,iron)
			for dy in [8,76,105]: c.draw_circle(base-Vector2(0,dy),2.,Color("c3a775"))
		else:
			_picture(Marks.Quay,Rect2(691,444,311,578),base.x,base.y,33,61,Color("d4c3ab"))
	var band:=Rect2(head-Vector2(39,9),Vector2(78,18))
	c.draw_texture_rect_region(HULL,band,Rect2(359,269,625,167))
	c.draw_rect(band,iron,false,1.5)
	c.draw_line(head-Vector2(43,10),head+Vector2(43,-10),iron.lightened(.23),2)
	for i in (2 if east else 1):
		var at:=head+Vector2(18*i-9 if east else 0,0)
		c.draw_circle(at,7,Color("151e23"))
		c.draw_circle(at,4,lamp)
		_street._glow(c,at,39,38,Color(lamp,.50))
	c.draw_line(foot-Vector2(33,2),foot+Vector2(33,-2),iron.lightened(.18),3)

func _door(x:float,y:float,opened:bool,usable:bool) -> void:
	var src:=Rect2(928,810,239,440) if opened else (Rect2(512,5,230,410) if usable else Rect2(907,3,278,414))
	var w:=111.*src.size.x/src.size.y
	var foot:=Vector2(x,y)
	var light:=light_at(foot)
	light.shade(_scene,foot,w,111,"metal")
	_scene.draw_rect(Rect2(x-w*.5-2,y-113,w+4,113),Color("091116a6"))
	_picture(Signs.DOORS,src,x,y,w,111,light.tint(Color("c7cbca"),"metal"))
	light.paint(_scene,foot,w,111,"metal")
	_scene.draw_line(Vector2(x-15,y-109),Vector2(x+15,y-109),COLD if opened else Color("de744f"),1.6)

func _balcony(left:float,right:float,y:float) -> void:
	Frontage.balcony(_scene,_tracks,left,right,y)

func relic(c:Node2D,id:String,obj:Dictionary,_key:String) -> void:
	var x:float=obj.x
	var y:float=765.-150.*obj.level
	if id=="story_coat":
		Marks.linen(c,Vector2(x,y),obj.paper,obj.done)
		c.draw_texture_rect_region(preload("res://art/harbor_furniture.png"),Rect2(x+13.5,y-135,33,28),Rect2(560,342,418,335))
		return
	if id=="story_gauge":
		Marks.pressure(c,Vector2(x,y))
		return
	var site:=Vector2(x,y)
	if preload("res://world/street_evidence.gd").draw(c,id,obj,site,light_at(site),_s): return
	var foot:=Vector2(x-8,y)
	var light:=light_at(foot)
	light.shade(c,foot,58,55)
	var ink:=light.tint(Color("9ba5a1") if obj.done else Color("dfc592"),"paper")
	c.draw_texture_rect_region(BITS,Rect2(x-47,y-70,78,70),Rect2(5,25,481,476),light.tint(Color("bcbab4")))
	if id in ["story_bucket_tag","story_pump_copy","story_jetty_scale","story_carbon_leaf"]:
		const Archive=preload("res://ui/archive_art.gd")
		var bill=_s.water_book
		if id=="story_bucket_tag":
			c.draw_texture_rect(Archive.CLOTH,Rect2(x-61,y-142,109,73),false,light.tint(Color("e3ded1")))
			c.draw_line(Vector2(x+4,y-117),Vector2(x+10,y-105),Color("bb402f"),2.,true)
			c.draw_texture_rect(Archive.TAG,Rect2(x-1,y-109,22,33),false,ink)
		elif id=="story_pump_copy":
			c.draw_texture_rect(Archive.PAPER,Rect2(x-38,y-105,54,39),false,light.tint(Color("96978a")))
			c.draw_texture_rect(Archive.PAPER,Rect2(x-34,y-110,50,40),false,ink)
			for r in 3: c.draw_line(Vector2(x-27,y-97+7*r),Vector2(x+10,y-97+7*r),Color("645650"),1.,true)
		else:
			c.draw_texture_rect(Archive.MACHINE,Rect2(x-60,y-136,102,68),false,light.tint(Color.WHITE))
			if id=="story_carbon_leaf" and bill.filing=="cover":
				c.draw_texture_rect_region(Archive.PAPER,Rect2(x-49,y-112,63,13),Rect2(27,100,702,128),ink)
			elif obj.ready or id=="story_jetty_scale" or bill.reel_action(_s)=="原带装包":
				c.draw_rect(Rect2(x-53,y-121,69,32),light.tint(Color("5e706b")))
				c.draw_circle(Vector2(x+28,y-103),2.,Color("dc9948"))
		light.paint(c,foot,58,101)
		return
	push_error("缺少街面实物 "+id)

func _lighting() -> void:
	if not _current(): return
	preload("res://world/street_shelter.gd").weather(self)
	if not avenue.visible and _row.id=="shop":
		var x:float=_s.harbor.trail.HOME_X
		for offset in [-133.,148.]:
			Marks.runoff(_spill,Vector2(x+offset,_floor-153.),_floor+3.,_street._air,_age+offset)
		# 门缝的暖光在路面逐段断开，反射跟着水膜消退。
		var film:float=_street._air.wetness
		var t:=0. if ThemeArt.reduced else _age
		for j in 29:
			var at:=Vector2(x+sin(j*19.6+t*1.15)*(10.+j*.71),_floor+4.+j*2.75)
			var w:=20.+29.*absf(cos(j*.78+t))
			_street._glow(_spill,at,w,6.+sin(j*2.),Color("ffbf6b",.47*film*(1.-j/29.)))
	if not avenue.visible and _props.has("story_gauge"):
		var gauge:=Vector2(_props.story_gauge.x,_floor-76)
		var pulse:=0. if ThemeArt.reduced else pow(maxf(sin(_age*2.2),0.),28.)
		_spill.draw_line(gauge,gauge+Vector2.from_angle(-1.91+pulse*.78)*16,Color("a33219"),2.,true)
		_spill.draw_circle(gauge,2.9,Color("35231d"),true,-1,true)
	if not avenue.visible and _row.has("wing"):
		WingArt.ambient(self,0. if ThemeArt.reduced else _age)
	if avenue.visible:
		var air=_street._air
		var t=_s.harbor.trail
		if Detail.obscured(t):
			for x in [500.,816.,1120.]:
				_vapor(Vector2(x,_floor),air.wind,1.0)
		for row in dressing:
			if row.kind=="wind":
				SetDress.streamer(_spill,Vector2(row.x,765-150*row.level),_age,air.wind,air.intensity)
			elif row.kind=="steam" and row.active:
				_vapor(Vector2(row.x+24,681-150*row.level),air.wind,.45)
	var p:Vector2=_s.feet
	for light in lights:
		var c:=_spill
		var hue:Color=light.tint
		var at:=Vector2(light.x,light.y)
		var lamp:=at-Vector2(0,113)
		var d:=p.distance_to(at)
		var k:float=light.power*(.97+.03*sin(.97*_age+at.x))+.055*(1.-smoothstep(0.,85.,d))
		_street._glow(c,lamp,116,81,Color(hue,k*.29))
		_street._glow(c,at-Vector2(0,57),light.radius*1.34,171,Color(hue,.145*k))
		_street._glow(c,at,161,16,Color(hue,.29*k))
		if inside or at.y!=_floor: continue
		k*=_street._air.wetness
		for i in 15:
			var dx:=sin(72.*i+_age*.75)*(6+i*.41)
			var foot:=at+Vector2(dx-7,2.2*i)
			c.draw_line(foot,foot+Vector2(15+8*cos(i*6.62),0),Color(hue,k*.22*(1.-i/15.)),1.1)

func _vapor(origin:Vector2,wind:float,size:float) -> void:
	for i in 9:
		var t:=fposmod(_age*.53+i/9.+origin.x*.017,1.)
		var drift:=t*size*(51.*wind+sin(origin.x+i*2.)*60.)
		var haze:=Vector2(drift,-size*t*118.)
		_street._glow(_spill,origin+haze,size*(26.+208.*t),size*(24.+68.*t),Color("d4dfdc",.29*sin(PI*t)))

func _foreground() -> void:
	if not _current(): return
	if _row.has("wing") or _profile.base!=1 or _row.zone in ["market","heights"]: return
	for slot in range(-1,4):
		Distance.foreshore(_close,-165.+1192.*slot,_floor+29.,556.,slot%2!=0)
