extends Node2D
## 路、梯脚和灯池取自同一张剖面。静物只在地段或互动状态变化时重画。
const PropLight=preload("res://world/prop_light.gd")
const Scheme=preload("res://world/scene_light.gd")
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
const Fittings = preload("res://world/access_props.gd")
const ThemeArt = preload("res://ui/theme.gd")
const Signs = preload("res://world/passage_signs.gd")
const WingArt = preload("res://world/wing_art.gd")
const Edge = preload("res://world/trail_edges.gd")
const Marks=preload("res://world/waymarks.gd")
const DOCK = preload("res://art/pier.png")
const HULL = preload("res://art/below_deck.png")
const MILL = preload("res://art/mill.png")
const LOFT = preload("res://art/cutaways.png")
const FAR = preload("res://art/far.png")
const BITS = preload("res://art/apron.png")
const PAPER = preload("res://art/wardrobe.png")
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
var avenue:=preload("res://world/avenue.gd").new()
var _scene := Node2D.new()
var folk:=preload("res://world/road_folk.gd").new()
var life:=preload("res://world/street_life.gd").new()
var device:=preload("res://world/watch_device.gd").new()
var _spill := Node2D.new()
var _close := Node2D.new()
var inside := false
var lights: Array[Dictionary] = []

func _init() -> void:
	for node in [_far,avenue,_scene,_transit,device,life,folk,_spill,_handrail,_close]: add_child(node)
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
	_transit.queue_redraw()
	_handrail.queue_redraw()
	var trail=s.harbor.trail
	folk.sync(s,scheme)
	life.bind(s)
	device.bind(s)
	avenue.visible=not trail.road.is_empty()
	_far.visible=not avenue.visible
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
			_track(lane.climb,x,lower)
			_add(x-108,lower-150,COLD,156,.62,true)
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
	for edge in _edges:
		if edge.passage!=Edge.Passage.END:
			_add(edge.lamp_x(),edge.foot.y,edge.lantern,156,.8)
	# 光来自有支撑的灯和窗，而不是每封信或箱子本身。邻近物共享灯池。
	if trail.at==trail.HOME:
		_add(trail.HOME_X,_floor,scheme.lamp,217,.91)
		_add(873,_floor,scheme.lamp,173,.84)
		_add(1096,_floor,COLD,164,.59)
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
		elif point.kind=="lamp": _add(point.x,level_y,scheme.lamp,137,.71)
		elif inside: _add(point.x-94,level_y,scheme.lamp,206,.65,true)
	if _profile.top>_profile.base: _add(_profile.stair-103,_floor-150,COLD,176,.56,true)
	for node in get_children(): node.queue_redraw()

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

func _fixtures() -> void:
	for source in lights:
		if not source.pole: continue
		var foot:=Vector2(source.x,source.y)
		var mount:=foot+Vector2(25,-134)
		var c:=_scene
		var base:=Vector2(mount.x,foot.y)
		light_at(base).shade(c,base,13,134,"metal")
		c.draw_line(base,mount,Color("11191f"),5,true)
		c.draw_line(base-Vector2(2,0),mount-Vector2(2,0),Color("6e6b5e"),.9,true)
		c.draw_line(mount+Vector2(0,27),mount-Vector2(24,0),Color("262d2c"),2,true)
		c.draw_line(mount,mount-Vector2(33,0),Color("1a242a"),4,true)
		for dy in [0,7,87,114]:
			c.draw_rect(Rect2(base.x-4,base.y-dy-4,8,4),Color("303430"))
			c.draw_line(base-Vector2(4,dy+4),base+Vector2(3,-dy-4),Color("938870"),.8)
		_picture(preload("res://art/harbor_furniture.png"),Rect2(560,342,418,335),foot.x,foot.y-106,37,29,source.tint)

func frame(pan:float,age:float) -> void:
	if avenue.visible:
		avenue.weather(_street._air)
		avenue.frame(pan,age)
	_far.position.x=pan*.23
	_close.position.x=-pan*.155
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

func _backdrop() -> void:
	if not _current(): return
	var art:Texture2D=FAR if _profile.scene=="roof" else _street.PORT
	var tint:=Color("607d96").lerp(_tint,.12)
	_far.draw_texture_rect(art,Rect2(-430,_floor-759,2584,1190),false,tint)
	_street._glow(_far,Vector2(932,_floor-173),1120,537,Color(_tint,.21))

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
			elif id.begins_with("waybox_"): Props.draw(c,id,foot,not _s.inv.list_at(id).is_empty(),light_at(foot))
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
	var hue:=Color("a9bdcb").lerp(_tint,.14)
	var two:bool=_profile.top>_profile.base
	match _profile.scene:
		"works":
			_picture(MILL,Rect2(0,0,1672,713),823,y+7,1780,504,hue)
			_picture(Signs.FITTINGS,Rect2(3,339,474,343),411,y,218,138,Color("7b8993"))
		"loft":
			_picture(LOFT,Rect2(0,0,1536,249),828,y-149,1870,303,Color("738698"))
			_picture(LOFT,Rect2(0,513,1536,247),828,y+2,1870,154,Color("82786c"))
		"tunnel","canal":
			_picture(HULL,Rect2(0,0,1536,1010),828,y+2,1810,508 if inside else 287,hue)
			_picture(Signs.FITTINGS,Rect2(508,345,534,319),1254,y,165,103,Color("8a978d"))
		"roof":
			for x in [105,1475]:
				_picture(_street.STREET,Rect2(1192,142,479,600),x,y,243,206,Color("63717a"))
			_guard(120,1532,y)
		"tenement":
			# 墙体的旧门洞对齐楼下唯一的公寓入口，门房的承重点在水渠两边。
			_picture(_street.STREET,Rect2(0,0,532,441),_row.door-12,y,604,411,hue)
			_picture(_street.STREET,Rect2(1189,0,483,741),1290,y,456,548,hue.darkened(.29))
			_picture(LOFT,Rect2(688,47,431,191),948,y,251,136,Color("6d8587"))
			for x in [835,1071]: Marks._bar(c,Vector2(x,y),Vector2(x,y-141),9.)
		"market":
			Marks.market(c,key,y)
		"quay":
			if key=="shop":
				_picture(_street.STREET,Rect2(0,0,532,420),288,y-253,350,323,hue)
				Marks.porch(c,Vector2(t.HOME_X,y))
				_guard(455,736,y)
				_picture(LOFT,Rect2(3,772,1524,229),910,y,382,196,hue.darkened(.18))
				_picture(Marks.Shop,Rect2(921,219,739,82),910,y-169,421,37,hue)
				for x in [722,1098]: Marks._bar(c,Vector2(x,y),Vector2(x,y-177),10.)
				_guard(1096,1406,y)
			else:
				# 仓门只在实际可穿行处出现。用码头窗和系船桩框出作业面。
				Marks.quay(c,key,y)
	_landmark(y,key)
	if inside:
		_picture(MILL,Rect2(74,718,1503,215),817,y+180,1842,180,Color("666e7a"))
	elif _profile.scene=="roof":
		_picture(_street.CATWALK,Rect2(7,301,1520,87),817,y+19,1842,28,hue)
		for xx in [-22,390,802,1214]:
			_picture(_street.STREET,Rect2(0,11,532,236),xx+206,y+185,413,167,Color("485463"))
	else:
		_picture(_street.STREET,Rect2(0,742,1672,199),817,y+181,1842,181,Color("728294"))
	c.draw_rect(Rect2(-95,y+180,1900,460),Color("090f13"))
	if two:
		var crown:=y-150.
		for xx in [-42,395,832,1269]:
			_balcony(xx,xx+438,crown)
	for edge in _edges:
		if key!=t.HOME or edge.side>0: edge.draw(c)
	if _row.site!="":
		preload("res://world/street_portals.gd").site(c,Vector2(_row.door,y),_row.site,_s.harbor.open_site(_s,_row.site),false)
	if key=="laundry" and not t.platform.is_empty(): _station(Vector2(Roads.BOARD,y),Roads.name_of(t.platform))
	if key=="shop":
		c.draw_line(Vector2(t.HOME_X-32,y),Vector2(t.HOME_X+32,y),WARM,2)
		_picture(preload("res://art/opening_objects.png"),Rect2(635,6,622,599),831,y,104,87)
		_picture(ECHO,Rect2(180,150,1242,568),1024,y-53,58,29)
		_picture(BITS,Rect2(5,25,481,476),1018,y,77,73)
		if _s.harbor.tide(_s.day.day)=="low":
			_picture(_street.FRONT,Rect2(901,737,323,327),_s.harbor.FORESHORE,y,64,62,hue)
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
			preload("res://world/street_portals.gd").shortcut(c,Vector2(x,at_y),gate.latch)
	_fixtures()
	for route in _access.values():
		var state:String=route.state
		if route.kind=="drain" and _s.harbor.tide(_s.day.day)=="east": state="flood"
		var at:=Vector2(route.x,765-150*route.level)
		Fittings.draw(c,at,route.kind,state,light_at(at),route.front)
	if _row.bin!="":
		var full:bool=not _s.inv.list_at(_row.bin).is_empty()
		var box:=Vector2(_row.box,765-150*_profile.box)
		Props.draw(c,_row.bin,box,full,light_at(box))
	for obj in _props.values(): _relic(obj)

func _station(foot:Vector2,station:String) -> void:
	var c:=_scene
	var light:=light_at(foot)
	light.shade(c,foot,17,141,"metal")
	light.shade(c,foot-Vector2(43,0),60,68)
	var head:=foot-Vector2(0,126)
	c.draw_line(foot,head,Color("10191d"),8)
	c.draw_line(foot+Vector2(2,0),head+Vector2(2,0),Color("8b9da3"),1.1)
	_picture(BITS,Rect2(512,540,482,482),foot.x-43,foot.y,68,68,light.tint(Color("bcbec0")))
	var r:=Rect2(head-Vector2(64,20),Vector2(128,40))
	c.draw_texture_rect_region(HULL,r.grow(4),Rect2(359,269,625,167))
	c.draw_rect(r,light.tint(Color("213539c4"),"metal"))
	c.draw_rect(r,Color("b2a685"),false,1.3)
	c.draw_string(ThemeArt.display(),head+Vector2(-62,6),station,HORIZONTAL_ALIGNMENT_CENTER,124,17,light.tint(Color("ffe6b7"),"metal"))
	c.draw_circle(head-Vector2(0,27),4,WARM)
	_street._glow(c,head-Vector2(0,27),76,76,Color(WARM,.56))

func _landmark(y:float,key:String) -> void:
	var c:=_scene
	var x:float=514+posmod(key.hash(),637)
	var top:=y-(150 if _profile.top>_profile.base else 0)
	if Marks.paint(c,key,y,top): return
	var ink:=Color("172027")
	match _row.landmark:
		"mast","crane":
			c.draw_line(Vector2(x,top-325),Vector2(x,y),ink,9)
			c.draw_line(Vector2(x-282,top-42),Vector2(x,top-305),ink,2,true)
			c.draw_line(Vector2(x,top-302),Vector2(x+317,top-55),ink,2,true)
			for j in 4:
				var at:=Vector2(x,top-202-j*25)
				c.draw_line(at-Vector2(53,0),at+Vector2(53,0),ink,3)
			if _row.landmark=="crane":
				_picture(Signs.FITTINGS,Rect2(1051,345,479,346),x+89,top-50,237,172)
			elif key=="relay":
				for dy in [32,49,66]:
					Marks._glow(c,Vector2(x,top-dy),Vector2(29,20),Color("ffa37979"))
					c.draw_circle(Vector2(x,top-dy),4.,Color("ffcc98"))
		"awning":
			if key in ["shop","laundry","fish","loom"]: return
			var cord:=PackedVector2Array()
			for i in 49: cord.append(Vector2(x-319+i*13,top-177+66*sin(i*PI/48.)))
			c.draw_polyline(cord,ink,2,true)
			for j in 6:
				var point:=cord[7+j*6]
				var length:=41.+sin(j*9.7)*14.
				_picture(PAPER,Rect2(26,703,516,480),point.x,point.y+length,32,length,Color("768ba1") if j%2 else Color("c4b3a5"))
		"tank":
			_picture(HULL,Rect2(322,252,856,304),x,top,288,146,Color("9cb3b8"))
			for xx in [x-141,x+141]:
				c.draw_line(Vector2(xx,top-153),Vector2(xx,top),ink,9)
				c.draw_line(Vector2(xx+3,top-153),Vector2(xx+3,top),Color("646f73"),1)
		"rail":
			_picture(BITS,Rect2(1010,506,522,517),x,top,144,144)
		"sign":
			_picture(Signs.FITTINGS,Rect2(1050,713,476,289),x,top-105,132,71,Color("cbaba0"))

func _guard(a:float,b:float,y:float) -> void:
	_picture(_street.CATWALK,Rect2(12,106,1510,236),(a+b)*.5,y+1,b-a,51,Color("9babb7"))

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
	# 脚下的窄栈道保持连通，向玩家一侧的护栏给楼梯和下落口留出通道。
	var rails:=[Vector2(left,right)]
	for way in _tracks:
		var jump:bool=way.kind=="drop"
		var exit:float=way.foot.x+(8 if jump else -Vertical.SPAN[way.kind])
		var radius:=41 if jump else 34
		var open:=[]
		for part in rails:
			if part.x<exit-radius: open.append(Vector2(part.x,minf(part.y,exit-radius)))
			if part.y>exit+radius: open.append(Vector2(maxf(part.x,exit+radius),part.y))
		rails=open
	for part in rails:
		if part.y-part.x>8.: _guard(part.x,part.y,y)
	_picture(_street.CATWALK,Rect2(14,299,1501,79),(left+right)*.5,y+15,right-left+1,22,Color("97a8ac"))
	_scene.draw_rect(Rect2(left,y+13,right-left,7),Color("080f14b5"))
	_scene.draw_line(Vector2(left,y),Vector2(right,y),Color("8e9c99"),1.2)

func _relic(obj:Dictionary) -> void:
	var x:float=obj.x
	var y:float=765.-150.*obj.level
	var c:=_scene
	if is_same(obj,_props.get("story_coat")):
		Marks.linen(c,Vector2(x,y),obj.paper,obj.done)
		_picture(preload("res://art/harbor_furniture.png"),Rect2(560,342,418,335),x+30,y-107,33,28)
		return
	if is_same(obj,_props.get("story_gauge")):
		Marks.pressure(c,Vector2(x,y))
		return
	var foot:=Vector2(x-8,y)
	var light:=light_at(foot)
	light.shade(c,foot,58,55)
	var ink:=light.tint(Color("9ba5a1") if obj.done else Color("dfc592"),"paper")
	_picture(BITS,Rect2(5,25,481,476),x-8,y,78,70,light.tint(Color("bcbab4")))
	var p:=Vector2(x,y-64)
	match obj.kind:
		"letter","photo":
			c.draw_set_transform(p,-.19)
			c.draw_rect(Rect2(-9,-2,24,18),ink)
			if obj.kind=="photo": c.draw_texture_rect(FAR,Rect2(-7,0,20,12),false,light.tint(Color("b1b2a5"),"paper"))
			else: c.draw_polyline(PackedVector2Array([Vector2(-9,-2),Vector2(3,8),Vector2(15,-2)]),Color("726048"),1)
			c.draw_set_transform(Vector2.ZERO,0)
		"radio": _picture(ECHO,Rect2(205,169,1235,574),x,y-43,44,24,ink)
		"lamp": _picture(Signs.DOORS,Rect2(938,430,322,385),x,y-45,33,43,ink)
		"wheel":
			_picture(Signs.FITTINGS,Rect2(236,481,127,132),x,y-44,39,40,light.tint(Color("c7b397"),"metal"))
			c.draw_arc(p,16,2.5,5.6,18,Color(ink,.56),1.2,true)
		"bell": preload("res://world/street_life.gd").bell(c,p,_s.harbor.trail.at!="shop" or obj.done)
	light.paint(c,foot,58,48)
	if obj.get("paper",false):
		c.draw_set_transform(p+Vector2(20,12),.23)
		c.draw_rect(Rect2(-7,-10,15,21),light.tint(Color("ccae7a"),"paper"))
		c.draw_line(Vector2(0,-10),Vector2(0,10),Color("8a6846"))
		c.draw_line(Vector2(-7,0),Vector2(8,0),Color("bba476"))
		c.draw_set_transform(Vector2.ZERO,0)

func _lighting() -> void:
	if not _current(): return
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
	if inside or _profile.scene in ["roof","market","tenement"]: return
	for x in [-224,418,1060,1702]:
		var at:=Rect2(x,_floor+41,643,156)
		_close.draw_texture_rect_region(_street.QUAY,at,_street.CHAIN,Color("17222bde"))
