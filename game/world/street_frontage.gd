extends Control
## 分块画街面、楼板和外墙。相邻地段只画建筑，人物、容器与通路仍归脚下这一段。
const Vertical=preload("res://raid/vertical_routes.gd")
const Layout = preload("res://raid/trail_layout.gd")
const Signs = preload("res://world/passage_signs.gd")
const Marks=preload("res://world/waymarks.gd")
const Depth=preload("res://world/harbor_depth.gd")
const HULL = preload("res://art/below_deck.png")
const MILL = preload("res://art/mill.png")
const LOFT = preload("res://art/cutaways.png")
const BITS = preload("res://art/apron.png")
const PAPER = preload("res://art/wardrobe.png")
const Trail=preload("res://raid/trail.gd")
const Ways=preload("res://world/vertical_props.gd")
const Wing=preload("res://world/wing_art.gd")
const Grate=preload("res://art/gangway.png")
const Street=preload("res://art/street.png")
var _scene:=Node2D.new()
var _row:Dictionary
var _profile:Dictionary
var _tint:Color
var _tracks:Array[Dictionary]=[]
var _fixtures:Dictionary
var _gates:Dictionary
var _s
var _open:=false
var inside:=false

func _init() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	add_child(_scene)
	_scene.draw.connect(_paint)

func bind(row:Dictionary,span:Vector2,offset:float,s) -> void:
	_s=s
	_row=row
	_profile=Layout.sections[row.id]
	_tint=Color(Trail.ZONES[row.zone].color)
	inside=_profile.scene in ["tunnel","loft","works"]
	_open=row.site!="" and s.harbor.open_site(s,row.site)
	_fixtures=s.harbor.trail.stories.props(s,row.id) if offset!=0. else {}
	_gates=s.harbor.trail.gates(row.id) if offset!=0. else {}
	_tracks.clear()
	if _profile.top>_profile.base:
		_tracks.append({"kind":_profile.climb,"foot":Vector2(_profile.stair,0.)})
		if _profile.has("drop"): _tracks.append({"kind":"drop","foot":Vector2(_profile.drop,0.)})
	position=Vector2(span.x,-950.)
	size=Vector2(span.y-span.x,2500.)
	_scene.position=Vector2(offset,0.)-position
	show()
	_scene.queue_redraw()

func _picture(art:Texture2D,source:Rect2,x:float,y:float,w:float,h:float,tint:=Color.WHITE) -> void:
	_scene.draw_texture_rect_region(art,Rect2(x-w*.5,y-h,w,h),source,tint)

func _paint() -> void:
	if not _row: return
	var c:=_scene
	var key:String=_row.id
	var y:float=765.-150.*_profile.base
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
				_picture(Street,Rect2(1192,142,479,600),x,y,243,206,Color("63717a"))
				_eave(c,x-121.5,y-206,243.,y)
			_guard(120,1532,y)
		"tenement":
			# 墙体的旧门洞对齐楼下唯一的公寓入口，门房的承重点在水渠两边。
			_picture(Street,Rect2(0,0,532,441),_row.door-12,y,604,411,hue)
			_picture(Street,Rect2(1189,0,483,741),1290,y,456,548,hue.darkened(.29))
			_eave(c,_row.door-314.,y-411,604.,y)
			_eave(c,1062.,y-548,456.,y)
			_picture(LOFT,Rect2(688,47,431,191),948,y,251,136,Color("6d8587"))
			for x in [835,1071]: Marks._bar(c,Vector2(x,y),Vector2(x,y-141),9.)
			Depth.joist(c,799.,y-143,302.,39.,Color("69737b"))
			# 楼上巷口的排水管一起转过窄缝，连接门卫房和右边的铁皮屋。
			for h in [y-249.,y-232.]:
				Marks._bar(c,Vector2(815,h),Vector2(1081,h),6.,Color("736951"))
			for x in [849,1004]: Marks._bar(c,Vector2(x,y-259),Vector2(x,y-222),5.)
		"market":
			Marks.market(c,key,y)
		"quay":
			if key=="shop":
				_picture(Street,Rect2(0,0,532,420),288,y-253,350,323,hue)
				_eave(c,113.,y-576.,350.,y-253.)
				Marks.porch(c,Vector2(Trail.HOME_X,y))
				_guard(455,736,y)
				_picture(LOFT,Rect2(3,772,1524,229),910,y,382,196,hue.darkened(.18))
				_picture(Marks.Shop,Rect2(921,219,739,82),910,y-169,421,37,hue)
				for x in [722,1098]: Marks._bar(c,Vector2(x,y),Vector2(x,y-177),10.)
				_guard(1096,1406,y)
			else:
				# 仓门只在实际可穿行处出现。用码头窗和系船桩框出作业面。
				Marks.quay(c,key,y,_row.right-.5*Trail.INSET)
	_landmark(y,key)
	if inside:
		_picture(MILL,Rect2(74,718,1503,215),817,y+180,1842,180,Color("666e7a"))
	elif _profile.scene=="roof":
		_picture(Grate,Rect2(7,301,1520,87),817,y+19,1842,28,hue)
		for xx in [-22,390,802,1214]:
			_picture(Street,Rect2(0,11,532,236),xx+206,y+185,413,167,Color("485463"))
	else:
		_picture(Street,Rect2(0,742,1672,199),817,y+181,1842,181,Color("728294"))
	c.draw_rect(Rect2(-95,y+180,1900,460),Color("090f13"))
	Depth.sill(c,-86,y+2.,1812.,Color("10191d"))
	if _profile.scene in ["quay","canal"]:
		# 桥桩的下半段要进水，最下面的视口里也不能停在纯黑的空处。
		Marks.feather(c,preload("res://art/far.png"),Rect2(-95,y+147,1900,196),
			Rect2(3,733,1666,201),Color("394d60"),0.,0.,.18,.51)
		for i in 4:
			c.draw_texture_rect_region(Grate,Rect2(-95+i*475.,y,476.,17.),
				Rect2(28,308,1473,45),Color("65727c"))
		for anchor in [65.,468.,1175.,1588.]:
			Depth.piles(c,Vector2(anchor,y+28),141,163,Color("394955"))
			Depth.joist(c,anchor-86.,y+13.,172.,53.,Color("384650"))
	elif _profile.scene=="roof":
		for anchor in [184.,697.,1202.]:
			Depth.joist(c,anchor-71,y+6.,142.,44.,Color("475867"))
	# 两片街面在雨棚中心拼接，收口也取同一条世界线。只有实墙需要包角。
	var cuts:=Vector2(-_scene.position.x,size.x-_scene.position.x)
	if cuts.x>_row.left: _corner(c,cuts.x,y,1)
	if cuts.y<_row.right: _corner(c,cuts.y,y,-1)
	if two:
		var crown:=y-150.
		for xx in [-42,395,832,1269]:
			balcony(c,_tracks,xx,xx+438,crown)
	if _row.site!="":
		preload("res://world/street_portals.gd").site(c,Vector2(_row.door,y),_row.site,_open,false)
	if _gates: _approach(y)

func _eave(c:Node2D,left:float,top:float,w:float,y:float)->void:
	var hue:=Color("596368")
	for d in [1.,-1.]:
		var end:=left if d>0. else left+w
		Depth.corner(c,end,-d,top,y,43.,hue)
		Depth.joist(c,end-39.,top-5.,79.,37.,hue)
	c.draw_texture_rect_region(MILL,Rect2(left-19,top-7,w+38,16),Rect2(169,8,1191,27),hue)
	Depth.sill(c,left,top+7.,w,Color("081019"))

func _corner(c:Node2D,x:float,y:float,dir:int) -> void:
	var height:=0.
	match _profile.scene:
		"works": height=497.
		"loft": height=452.
		"market": height=327. if _row.id=="fish" else 320.
		"tunnel": height=506.
		"canal": height=285.
		"tenement": height=411. if dir==1 else 548.
	if height>0.:
		var top:=y-height
		var beam:=x+dir*6.
		Depth.corner(c,x,dir,top,y,59.,Color("505c65"))
		Depth.joist(c,x+minf(0.,dir*128.),y-144.,128.,43.,Color("606c76"))
		Marks._bar(c,Vector2(beam,top+4),Vector2(beam+dir*66,top+4),8.)
	var foot:=Vector2(x,y+2)
	var span:=Vector2(dir*67,0)
	var depth:=Vector2(0,179)
	var shadow:=Color("080f15")
	c.draw_polygon([foot,foot+span,foot+span+depth,foot+depth],
		PackedColorArray([Color(shadow,.78),Color(shadow,0),Color(shadow,0),Color(shadow,.94)]))
	if _profile.scene in ["quay","canal"]:
		Depth.piles(c,Vector2(x+dir*41,y+32),88,159,Color("465059"))
	else:
		Marks.feather(c,Depth.Frame,Rect2(x+dir*41-44.,y+3.,88.,191.),Depth.BENT,
			Color("465059"),0.,0.,0.,.32)

func _approach(y:float) -> void:
	# 只画已有的建筑构件。梯口和灯架与本街使用同一剖面，不注册任何交互。
	var stage=get_parent()
	for gate in _gates.values():
		if gate.axis or gate.hidden: continue
		var floor_y:=765.-150.*Layout.floor_at(_row.id,gate)
		var at:=Vector2(gate.x,floor_y)
		if Wing.entrance(gate):
			Wing.portal(self,gate,floor_y,gate.dest.get_slice("_",0))
		elif gate.kind=="stair":
			Ways.gate(_scene,at,Layout.base(gate.dest)>_profile.base,stage.light_at(at))
	if _tracks:
		stage.pole(_scene,Vector2(_profile.stair-103,y-150),stage.COLD)
		for way in _tracks:
			var foot:=Vector2(way.foot.x,y)
			var lit=stage.light_at(foot)
			var height:=float(_s.level>_profile.base)
			Ways.draw(_scene,way.kind,foot,lit,stage._clock,height)
			Ways.foreground(_scene,way.kind,foot,lit,height)
	for id in _fixtures: stage.relic(_scene,id,_fixtures[id],_row.id)

func _landmark(y:float,key:String) -> void:
	var c:=_scene
	var x:float=514+posmod(key.hash(),637)
	var top:=y-(150 if _profile.top>_profile.base else 0)
	if Marks.paint(c,key,y,top): return
	var ink:=Color("172027")
	match _row.landmark:
		"crane":
			if key=="gantry":
				Marks.Hoist.span(c,515.,1121.,top-203.,y)
				Marks.Hoist.tackle(c,754.,top-141.,101.)
			elif key=="chain":
				Marks.Hoist.windlass(c,y)
			elif key=="silo":
				Marks.Hoist.span(c,679.,959.,top-185.,y)
				Marks.Hoist.tackle(c,757.,top-157.,87.)
			elif key=="annex":
				Marks.Hoist.span(c,724.,1148.,top-197.,y)
				Marks.Hoist.tackle(c,964.,top-153.,70.)
		"mast":
			if key=="berth":
				c.draw_texture_rect_region(Marks.Quay,Rect2(495,y-255,158,258),Rect2(1008,430,374,594),Color("a1afb2"))
				Marks._glow(c,Vector2(555,y-201),Vector2(127,110),Color("efbb6860"))
				return
			c.draw_line(Vector2(x,top-325),Vector2(x,y),ink,9)
			c.draw_line(Vector2(x-282,top-42),Vector2(x,top-305),ink,2,true)
			c.draw_line(Vector2(x,top-302),Vector2(x+317,top-55),ink,2,true)
			for j in 4:
				var at:=Vector2(x,top-202-j*25)
				c.draw_line(at-Vector2(53,0),at+Vector2(53,0),ink,3)
			if key=="relay":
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
			# 灯箱跟着下层的检修孔画。检票口、冲印棚和落客处各有原来的用途。
			_fascia(key,x,y,top)

func _fascia(key:String,x:float,y:float,top:float)->void:
	var c:=_scene
	var src:Rect2
	var frame:Rect2
	var sheet:=preload("res://art/west_lane/frontage_objects.png")
	var tint:=Color("bbc2c2")
	match key:
		"photo":
			src=Rect2(11,57,739,401)
			frame=Rect2(x-66,top-167,132,72)
			tint=Color("dec8ad")
		"booth":
			src=Rect2(765,101,765,355)
			frame=Rect2(x-74,top-170,138,64)
			tint=Color("c9b7a5")
			for dx in [26.,111.]:
				Marks._bar(c,Vector2(frame.position.x+dx,top-178),frame.position+Vector2(dx,8),2.2)
		"plaza":
			# 旅客的手推车放在立柱间，给通往上层的梯口和投信桌都留位置。
			src=Rect2(28,529,713,478)
			frame=Rect2(783,y-90,137,92)
			Marks._glow(c,Vector2(852,y-2),Vector2(169,18),Color("05080aca"))
		"lobby":
			# 银厦上方只有铸铝扇面，下面的门楣才有完整商号。
			sheet=Signs.SIGNS
			src=Rect2(88,337,599,156)
			frame=Rect2(x-71,top-136,142,37)
			tint=Color("a9cccc")
		_: return
	c.draw_texture_rect_region(sheet,Rect2(frame.position+Vector2(2,3),frame.size),src,Color("05080b87"))
	c.draw_texture_rect_region(sheet,frame,src,tint)
	if key=="photo": Marks._glow(c,frame.position+Vector2(28,28),59*Vector2.ONE,Color("efaa6660"))

func _guard(a:float,b:float,y:float) -> void:
	_picture(Grate,Rect2(12,106,1510,236),(a+b)*.5,y+1,b-a,51,Color("9babb7"))

static func balcony(c:Node2D,tracks:Array,left:float,right:float,y:float) -> void:
	# 脚下的窄栈道保持连通，向玩家一侧的护栏给楼梯和下落口留出通道。
	var rails:=[Vector2(left,right)]
	for way in tracks:
		var jump:bool=way.kind=="drop"
		var exit:float=way.foot.x+(8 if jump else -Vertical.SPAN[way.kind])
		var radius:=41 if jump else 34
		var open:=[]
		for part in rails:
			if part.x<exit-radius: open.append(Vector2(part.x,minf(part.y,exit-radius)))
			if part.y>exit+radius: open.append(Vector2(maxf(part.x,exit+radius),part.y))
		rails=open
	for part in rails:
		if part.y-part.x>8.: c.draw_texture_rect_region(Grate,Rect2(part.x,y-50,part.y-part.x,51),Rect2(12,106,1510,236),Color("9babb7"))
	c.draw_texture_rect_region(Grate,Rect2(left-.5,y-7,right-left+1,22),Rect2(14,299,1501,79),Color("97a8ac"))
	c.draw_rect(Rect2(left,y+13,right-left,7),Color("080f14b5"))
	c.draw_line(Vector2(left,y),Vector2(right,y),Color("8e9c99"),1.2)
