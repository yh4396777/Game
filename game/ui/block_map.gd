extends RefCounted
## 港区地籍图。道路、可见地点、路线取自实际通路，纸面只定义地标和街道拐点。
const T=preload("res://ui/theme.gd")
const Chart=preload("res://ui/chart.gd")
const Pencil=preload("res://ui/charcoal.gd")
const Keys=preload("res://ui/keymap.gd")
const StreetWalk=preload("res://raid/street_walk.gd")
const Locations=preload("res://world/locations.gd")
const PINS:={
	"apartment":Vector2(136,411),"ferry":Vector2(354,560),"depot":Vector2(727,536),
	"factory":Vector2(653,349),"office":Vector2(487,134),"subway":Vector2(233,224),
	"scrapyard":Vector2(469,274),"fringe":Vector2(835,270),"club":Vector2(704,136),
	"street":Vector2(316,386),"pier":Vector2(545,615)}
const INK:=Color("253b3b")
const MUTED:=Color("42544c")
const OXIDE:=Color("952e20")
const PAPER:=Color("d1d1c5")
const AREA:=Rect2(30,75,898,590)
const BENDS:={
	"apartment/ferry":[Vector2(131,505),Vector2(235,555)],
	"depot/factory":[Vector2(722,432),Vector2(660,411)],
	"factory/subway":[Vector2(603,189),Vector2(319,179)],
	"subway/apartment":[Vector2(133,267)],
	"street/ferry":[Vector2(317,503)],
	"street/subway":[Vector2(315,304)],
	"street/apartment":[Vector2(240,407)],
	"street/scrapyard":[Vector2(402,370)],
	"ferry/depot":[Vector2(525,518)],
	"subway/office":[Vector2(325,134)],
	"depot/fringe":[Vector2(844,447)],
	"fringe/club":[Vector2(833,150)]}

static func _point(id:String)->Vector2:
	return PINS.get(id,PINS.street)

static func _line(a:String,b:String)->PackedVector2Array:
	var line:=PackedVector2Array([_point(a)])
	if BENDS.has(a+"/"+b): line.append_array(PackedVector2Array(BENDS[a+"/"+b]))
	elif BENDS.has(b+"/"+a):
		var via:=PackedVector2Array(BENDS[b+"/"+a])
		via.reverse()
		line.append_array(via)
	line.append(_point(b))
	return line

static func _paper(p)->Node2D:
	p._area(90,67,1420,766)
	var sheet:=ColorRect.new()
	p.card.add_child(sheet)
	sheet.position=Vector2(-52,-46)
	sheet.size=Vector2(1524,858)
	sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material:=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code=Chart.PAPER
	material.shader=shader
	sheet.material=material
	var ink:=Node2D.new()
	p.card.add_child(ink)
	return ink

static func _button(p,title:String,cmd:String,r:Rect2,accent:=false)->Button:
	var b:Button=p._btn(title,cmd,r.position.x,r.position.y,r.size.x,false,r.size.y,T.px(T.ACTION if accent else T.BODY))
	b.set_meta("custom_focus",true)
	b.set_meta("primary",accent)
	b.add_theme_font_override("font",T.print_face())
	for st in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	for st in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]: b.add_theme_color_override(st,T.print_ink(T.Ink.WARNING if accent else T.Ink.ACTION))
	b.draw.connect(func():
		var focus:=b.has_focus() or b.is_hovered()
		var mid:=b.size*.5
		if accent:
			var width:=T.print_face().get_string_size(title,0,-1,T.px(T.ACTION)).x+46
			var half:=Vector2(width*.5,b.size.y*.5-5)
			var frame:=Rect2(mid-half,2*half)
			b.draw_set_transform(mid,-.017)
			frame.position-=mid
			b.draw_rect(frame,OXIDE,false,2.7 if focus else 1.95,true)
			b.draw_rect(frame.grow(-4),Color(OXIDE,.7),false,1.2,true)
			b.draw_set_transform(Vector2.ZERO)
		elif focus and not b.get_meta("entry",false):
			var y:=b.size.y-4
			Pencil.line(b,Vector2(11,y),Vector2(b.size.x-11,y-2),OXIDE,2.3))
	return b

static func render(p,need:Callable,sketch:Callable)->void:
	var s=p.s
	var h=s.harbor
	var id:String=p.arg if p.arg in PINS and h.open_site(s,p.arg) else "apartment"
	var source:String=h.area if s.away() else "street"
	var ink:=_paper(p)
	var edges:Array=h.links(s)
	var home:bool=s.away() and id=="street"
	var path:Array=h.Passages.journey(s,"exit" if home else id)
	var sites:=["street"]
	if source=="pier" or edges.any(func(e):return e.b=="pier"): sites.append("pier")
	var n:=0
	for key in PINS:
		if key in ["street","pier"] or not h.open_site(s,key): continue
		sites.append(key)
		n+=1
		p.shortcuts[KEY_0+n]="routes/"+key
	for key in sites:
		var b:=_button(p,"","routes/"+key,Rect2(_point(key)-Vector2(81,51),Vector2(162,104)))
		b.accessibility_name=h.ROUTES[key].name+"，"+h.ROUTES[key].risk
		b.set_meta("entry",key==id)
	var hidden:String="" if s.away() else s.flow.can_leave(s)
	var clue:String=need.call(s,id)
	if id=="subway":
		clue="1F　寄存柜\nB1　旧货商"
		if s.flow.flags.has("lost") and not s.flow.flags.has("bought_glasses") and not s.flow.flags.has("glasses_lost"):
			clue="1F　失物摊 · 墨镜\nB1　旧货商"
	if id=="street": clue="1F　杂货铺正门"
	if id=="pier": clue="临时渡船"
	ink.draw.connect(_draw.bind(ink,s,sites,edges,path,id,source,clue,hidden,sketch))
	_button(p,"×","back",Rect2(1321,17,61,59)).accessibility_name="收起"
	_button(p,"背包","bag",Rect2(1200,17,111,59))
	p.shortcuts[KEY_B]="bag"
	if hidden=="" and (path or (not s.away() and h.can_start(id))):
		var direct:bool=h.can_start(id) and id not in ["street","pier"]
		var action:String="depart/"+id if direct or id=="street" else "depart/walk_"+id
		var verb:="走近路" if direct else "确认出发"
		if id=="pier": action="depart/walk_pier"
		if s.away():
			# 街门就是回铺方向。人在楼内时仍沿用按本楼清路标的操作。
			home=home or (id==source and h.marked=="")
			var clear:bool=h.marked!="" and ((id==source and id!="street") or id==h.marked or (home and h.marked=="exit"))
			verb="取消标记" if clear else ("指路回店" if home else "标记目的地")
			action="mark/"+(source if clear else ("exit" if home else id))
		_button(p,Keys.hint(KEY_E,verb,p.show_keys),action,Rect2(987,576,373,76),true)
		p.shortcuts[KEY_E]=action
		if direct and not s.away() and path: _button(p,"沿街步行","depart/walk_"+id,Rect2(989,661,370,58))
		if not s.away() and s.can_seek_aid(): _button(p,"求助一餐一水 · 放弃夜探","aid",Rect2(41,677,392,58))
		if not s.away() and h.rewards:
			_button(p,"领取"+s.inv.info(h.rewards.front().kind).name,"claim",Rect2(440,677,221,58))

static func _ring(c:Node2D,pos:Vector2,radii:Vector2,tint:Color)->void:
	var line:=PackedVector2Array()
	for i in 72:
		var angle:=1.67+i*.095
		var n:=Vector2(cos(angle),sin(angle))
		line.append(pos+(n*(radii+Vector2(1.6*sin(angle*3),1.4*cos(angle*2)))).rotated(-.041)+Vector2(i*.041-1.5,0))
	c.draw_polyline(line,tint,2.3,true)
	c.draw_polyline(Transform2D(0.,Vector2(1.3,1.2))*line,Color(tint,.37),1.15,true)

# 剖面和右栏用同一条铅笔写楼号。地点、风险与注记由字模排印。
static func _note(c:Node2D,line:String,y:float,tint:Color)->void:
	var floor_id:=line.left(2)
	if floor_id in ["B1","1F","2F","3F"]:
		c.draw_string(Chart.NOTES,Vector2(989,y),floor_id,0,-1,T.px(T.LINE_ITEM),tint)
		line=line.substr(2).strip_edges().trim_prefix("　")
		c.draw_string(T.print_face(),Vector2(1056,y),line,0,328,T.px(T.LINE_ITEM),tint)
	else:
		c.draw_string(T.print_face(),Vector2(989,y),line,0,392,T.px(T.LINE_ITEM),tint)

static func _turn(c:Node2D,heading:String,y:float)->void:
	if not heading: return
	var tint:=T.print_ink(T.Ink.ACTION)
	var at:=Vector2(989,y-T.px(T.LINE_ITEM)*.36)
	Pencil.line(c,at,at+Vector2(38,-2),tint,2.2)
	for v in [-1,1]: Pencil.line(c,at+Vector2(25,10*v),at+Vector2(39,-2),tint,2.)
	var floor_id:=heading.left(2)
	c.draw_string(Chart.NOTES,Vector2(1056,y),floor_id,0,-1,T.px(T.LINE_ITEM),tint)
	c.draw_string(T.print_face(),Vector2(1118,y),heading.substr(2).strip_edges().trim_prefix("　"),0,269,T.px(T.LINE_ITEM),tint)

static func _draw(c:Node2D,s,sites:Array,edges:Array,path:Array,id:String,source:String,clue:String,hidden:String,sketch:Callable)->void:
	var h=s.harbor
	var route:Dictionary=h.ROUTES[id]
	var pen:=T.print_ink()
	var warning:=T.print_ink(T.Ink.WARNING)
	c.draw_string(Chart.NOTES,Vector2(46,59),"雾港街区图",0,-1,T.px(T.TITLE),pen)
	c.draw_string(Chart.NOTES,Vector2(398,54),"第%d日"%s.day.day,2,380,T.px(T.LINE_ITEM),pen)
	c.draw_string(T.print_face(),Vector2(800,54),s.weather_name(),0,126,T.px(T.LINE_ITEM),pen)
	Pencil.line(c,Vector2(952,35),Vector2(952,726),Color(INK,.48),1.3)
	_blocks(c)
	for e in edges:
		if e.a not in sites or e.b not in sites or "pier" in [e.a,e.b]: continue
		var points:=_line(e.a,e.b)
		c.draw_polyline(points,Color(INK,.48),13.,true)
		c.draw_polyline(points,Color("dad8c7"),10.,true)
		if not e.open:
			for j in range(1,points.size()): c.draw_dashed_line(points[j-1],points[j],INK,2,7,true)
			_arrow(c,points,INK)
	if "pier" in sites:
		for key in ["street","depot"]:
			if key=="depot" and not h.boat(s.day.day): continue
			c.draw_dashed_line(PINS.pier,PINS[key],INK,2,8,true)
	for i in range(1,path.size()):
		# A bridge cuts straight to the shop, including from remote blocks.
		if path[i]=="exit" or (not s.away() and id!="street" and h.can_start(id)):
			var cut:=PackedVector2Array([_point(path[0]),_point(id)])
			c.draw_dashed_line(cut[0],cut[1],OXIDE,3.,7.,true)
			_arrow(c,cut,OXIDE)
			break
		var road:=_line(path[i-1],path[i])
		c.draw_polyline(road,Color(OXIDE,.83),4.3,true)
		_arrow(c,road,OXIDE)
	for key in sites:
		var pos:=_point(key)
		var tint:=warning if key==id else pen
		c.draw_set_transform(pos,0)
		c.draw_circle(Vector2(0,-9),29,Color(PAPER,.93),true,-1,true)
		if key in ["street","pier"]:
			T.stamp(c,"beacon",pos+Vector2(0,-13),tint,17)
			c.draw_set_transform(pos,0)
		else:
			c.draw_set_transform(pos,0,Vector2(.86,.86))
			sketch.call(c,key,tint)
			c.draw_set_transform(pos,0)
		var name:String=h.ROUTES[key].name
		var px:=T.px(T.LINE_ITEM)
		var w:float=T.print_face().get_string_size(name,0,-1,px).x+12
		var mid:=Vector2(0,px*.5+9.)
		c.draw_rect(Rect2(-w/2,4,w,px+11),Color(PAPER,.88))
		c.draw_string(T.print_face(),Vector2(-w/2,px+5),name,1,w,px,tint)
		if key==id: _ring(c,mid,Vector2(w*.5+5,px*.5+7),OXIDE)
		if key not in ["street","pier"] and h.can_start(key):
			Pencil.line(c,Vector2(w*.5-15,4),Vector2(w*.5+1,1),OXIDE,2.6)
		if key==source:
			c.draw_circle(Vector2(-54,-23),10,PAPER,true,-1,true)
			c.draw_circle(Vector2(-54,-23),7,OXIDE,true,-1,true)
			c.draw_circle(Vector2(-54,-23),3,PAPER,true,-1,true)
		c.draw_set_transform(Vector2.ZERO,0)
	c.draw_rect(AREA,Color(INK,.65),false,1.3)
	c.draw_string(T.print_face(),Vector2(988,56),h.DISTRICTS[id],0,207,T.px(T.LINE_ITEM),T.print_ink(T.Ink.INFO))
	var detour:=_detour(s,path)
	if s.away() and ((id==source and id!="pier") or detour):
		var gate:String=h.Passages.first_gate(path) if detour else h.next_gate(s)
		if source=="street" and id=="street": gate="exit"
		_section(c,s,gate)
	else:
		c.draw_set_transform(Vector2(1173,209),0,Vector2.ONE*1.78)
		if id in ["street","pier"]: T.stamp(c,"beacon",Vector2(1173,163),INK,40)
		else: sketch.call(c,id,INK)
		c.draw_set_transform(Vector2.ZERO,0)
	c.draw_string(T.print_face(),Vector2(987,284),route.name,0,256,T.px(T.ITEM),pen)
	c.draw_string(T.print_face(),Vector2(1249,283),route.risk,2,116,T.px(T.LINE_ITEM),warning if route.risk=="高危" else pen)
	Pencil.line(c,Vector2(987,309),Vector2(1367,307),Color(INK,.5),1.4)
	var y:=357.
	for note in clue.split("\n",false):
		_note(c,note,y,pen)
		y+=45.
	if hidden!="": c.draw_multiline_string(T.FONT,Vector2(980,594),hidden,1,389,T.px(20),3,OXIDE)
	elif id=="depot":
		_note(c,"B1　重伤落水致命",y,warning)
	if hidden=="" and detour:
		_turn(c,"2F　栈桥",485)
		_turn(c,h.Passages.heading(s,path),531)
	elif hidden=="" and path.size()>1 and (s.away() or not h.can_start(id)):
		_turn(c,h.Passages.heading(s,path),531)
	elif hidden=="" and not path and not h.can_start(id):
		c.draw_string(T.FONT,Vector2(990,520),"通路封闭",1,374,T.px(19),OXIDE)
	var tide:String={"low":"低潮","west":"西街涨潮","east":"东街涨潮"}[h.tide(s.day.day)]
	c.draw_string(Chart.NOTES,Vector2(676,714),tide,2,237,T.px(T.BODY),pen)

# Section of the actual floor underfoot. Exits, ladders and the player
# are plotted from the same positions used for walking and activation.
static func _detour(s,path:Array) -> bool:
	if path.size()<2 or path[0]!="street": return false
	if s.away() and s.level!=1: return false
	var gate:String=s.harbor.Passages.first_gate(path)
	if not gate.begins_with("to_"): return false
	if not s.away() and s.harbor.can_start(path.back()): return false
	var to:Array=s.harbor.Passages.entrance(s,path[1])
	var here:float=s.feet.x if s.away() else s.harbor.Passages.SHOP_X
	return to[1]==1 and StreetWalk._blocked(s.harbor.flood(s.day.day),here,to[0])

static func _section(c:Node2D,s,gate:String)->void:
	var h=s.harbor
	var street:bool=h.area=="street"
	var locations:Dictionary=Locations.get_map(s)
	var right:=1500. if street else (1405. if h.area=="apartment" else 1290.)
	var at:=func(x:float,n:int):return Vector2(remap(x,245.,right,1043.,1360.),222.-n*38.)
	for level in ([1,2] if street else [0,1,2,3]):
		var y:float=at.call(245,level).y
		c.draw_string(Chart.NOTES,Vector2(979,y+6),["B1","1F","2F","3F"][level],1,56,T.px(T.CAPTION),INK)
		c.draw_line(Vector2(1043,y),Vector2(1360,y),INK,2.)
		if level< (2 if street else 3):
			for x in (StreetWalk.Street.STEPS if street else [896]):
				c.draw_line(at.call(x,level+1),at.call(x+(130 if street else 169),level),MUTED,1.6,true)
	if street:
		var flood:Vector2=h.flood(s.day.day)
		if flood!=Vector2.ZERO:
			var bank:Vector2=at.call(flood.x,1)
			var edge:Vector2=at.call(flood.y,1)
			c.draw_line(bank,edge,PAPER,6.)
			for k in 2:
				var wave:=PackedVector2Array()
				for j in 27:
					wave.append(bank.lerp(edge,float(j)/26.)+Vector2(0.,-1.+4.*k+sin(j*.85)*1.7))
				c.draw_polyline(wave,Color("396677"),1.8,true)
		if locations.has(gate):
			var target:Array=locations[gate]
			var positions:=StreetWalk.waypoints(flood,Vector2(s.feet.x,s.level),Vector2(target[0],target[1]))
			var guide:=PackedVector2Array()
			for pos in positions: guide.append(at.call(pos.x,int(pos.y)))
			if guide.size()>1: c.draw_polyline(guide,OXIDE,3.4,true)
	for key in locations:
		var p:Array=locations[key]
		var dot:Vector2=at.call(p[0],p[1])-Vector2(0,6)
		var tint:=OXIDE if key==gate else INK
		if key.begins_with("vertical_"):
			c.draw_line(dot-Vector2(0,9),dot+Vector2(0,5),tint,4.)
		elif key.begins_with("via_") or key.begins_with("to_") or key in ["shortcut_home","exit","boat"]:
			c.draw_rect(Rect2(dot-Vector2(4,6),Vector2(9,12)),tint)
		elif s.inv.dimensions(key)!=Vector2i.ZERO and not s.inv.list_at(key).is_empty():
			c.draw_circle(dot,3.4,MUTED,true,-1,true)
	var here:Vector2=at.call(s.feet.x,s.level)-Vector2(0,10)
	c.draw_circle(here,8,PAPER,true,-1,true)
	c.draw_circle(here,6,OXIDE,true,-1,true)

static func _arrow(c:Node2D,road:PackedVector2Array,tint:Color)->void:
	var i:=1
	for k in range(2,road.size()):
		if road[k-1].distance_to(road[k])>road[i-1].distance_to(road[i]): i=k
	var d:=(road[i]-road[i-1]).normalized()
	var center:=road[i-1].lerp(road[i],.52)
	c.draw_colored_polygon(PackedVector2Array([center+d*11,center-d*6+d.orthogonal()*7,center-d*6-d.orthogonal()*7]),tint)

static func _blocks(c:Node2D)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=937
	var quay:=PackedVector2Array([Vector2(31,557),Vector2(172,591),Vector2(380,600),Vector2(434,558),Vector2(668,560),Vector2(827,491),Vector2(927,499)])
	var water:=quay.duplicate()
	water.append_array(PackedVector2Array([Vector2(927,664),Vector2(31,664)]))
	c.draw_colored_polygon(water,Color("42777f63"))
	c.draw_polyline(quay,Color(INK,.58),3.,true)
	for i in 4:
		var x:=473+i*52
		c.draw_rect(Rect2(x,557,19,28+9*(i%3)),PAPER)
		c.draw_rect(Rect2(x,557,19,28+9*(i%3)),Color(INK,.5),false,1.4)
	# Narrow tenements in the west, warehouse sheds on the waterfront.
	for y in range(86,653,40):
		var x:=41
		while x<895:
			var block:=rng.randi_range(36,71) if x<499 else rng.randi_range(54,97)
			var width:=mini(block,918-x)
			var pos:=Vector2(x,y)
			x+=block+rng.randi_range(4,15)
			if Geometry2D.is_point_in_polygon(pos,water):
				c.draw_line(pos,pos+Vector2(16,0),Color(INK,.26),1.)
				continue
			if y>559 or rng.randf()<.08: continue
			var center:=pos+Vector2(width*.5,14)
			if PINS.values().any(func(a):return absf(a.x-center.x)<76 and absf(a.y-center.y)<47): continue
			var h:=rng.randi_range(22,34)
			c.draw_set_transform(center,rng.randf_range(-.045,.045))
			var b:=Rect2(-width*.5,-h*.5,width,h)
			c.draw_rect(b,Color(INK,rng.randf_range(.055,.12)))
			c.draw_rect(b,Color(INK,.21),false,.95)
			if rng.randf()<.36: c.draw_rect(b.grow(-6),Color(PAPER,.44))
			else:
				var stride:=rng.randi_range(8,17)
				for offset in range(stride,width-4,stride):
					var at:=b.position+Vector2(offset,0)
					c.draw_line(at,at+Vector2(0,h),Color(INK,.15),.85)
			c.draw_set_transform(Vector2.ZERO,0)
	for x in range(90,918,108): c.draw_line(Vector2(x,76),Vector2(x,663),Color(INK,.09),1)
	for y in range(103,655,108): c.draw_line(Vector2(31,y),Vector2(927,y),Color(INK,.09),1)
	var north:=Vector2(81,144)
	c.draw_circle(north,24,Color(INK,.6),false,1.3,true)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,-32),north+Vector2(9,19),north,north+Vector2(-9,19)]),INK)
