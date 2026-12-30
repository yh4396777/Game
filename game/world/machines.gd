extends Node2D
const Sites = preload("res://shop/placement.gd")
const Art = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
const Work = preload("res://world/station_action.gd")
const Props = preload("res://world/hall_props.gd")
const Landmarks=preload("res://world/shop_landmarks.gd")
var _actor

var _s
var _key: Array = []
var picking := ""
var site := ""
var dir := 1
var warehouse_count:=0
var decor = preload("res://world/collectibles.gd").new()
var facilities = preload("res://world/facilities.gd").new()

func _ready() -> void:
	add_child(decor)
	add_child(facilities)

func sync(map) -> void:
	_s=map.s
	_actor=map.building.keeper
	decor.sync(map)
	facilities.sync(map)
	var farm = _s.industry
	warehouse_count=0
	if _s.inv.built and not _s.away():
		for item: Dictionary in _s.inv.items.values():
			if item.loc=="store":
				warehouse_count+=1
				if warehouse_count==4: break
	var state: Array=[warehouse_count,_s.away(),_s.day.sign,_s.day.waterworks,_s.inv.built,_s.installs,picking,site,dir,
		farm.fields,farm.jobs,_s.day.made,farm.used,_s.day.day,farm.levels,farm.garden,farm.lab,_s.day.hour>=18,_s.market.legend.get("沈棠",false),
		Landmarks.replaces_trough(_s)]
	if _key!=state:
		_key=state.duplicate(true)
		queue_redraw()

static func area(k: String, slot: String) -> Rect2:
	var p: Vector2 = Sites.point(slot)
	if k=="sign": return Rect2(p-Vector2(41,139),Vector2(82,74))
	var sz := Vector2(133,113) if k=="store" else Vector2(101,96)
	return Rect2(p-Vector2(sz.x/2,sz.y+2),sz)

func _draw() -> void:
	if not _s or _s.away(): return
	_yard()
	_shelf()
	for k: String in Sites.CHOICES:
		if k==picking or not Sites.built(_s,k): continue
		var slot: String = Sites.site(_s,k)
		var box := area(k,slot)
		if k!="sign":
			draw_rect(Rect2(box.position.x-4,box.end.y-3,box.size.x+8,5),Color("020507bc"))
		var daylight:=Color("9ca7b0") if _s.day.hour>=18 else Color("b7bfc0")
		var facing:=Sites.facing(_s,k)
		Art.draw_item(self,k,box,daylight,facing<0)
		if k=="waterworks":
			var tap:=box.get_center()+Vector2(facing*45,-19.)
			var active: bool=_s.industry.running(_s,k)
			var knob:=Sites.point(slot)+Vector2(facing*38.,-83.)
			if _actor.station and _actor.station.anchor==knob and _actor.station.t<.55: active=false
			draw_line(knob,knob+Vector2(0,14),Color("161817"),3.4,true)
			draw_line(knob,knob+Vector2(0,14),Color("82684a"),1.9,true)
			Props.control(self,knob,"valve",108./461.,active,_actor.station)
			if active:
				draw_line(tap,tap+Vector2(.3,5),Color("b6e5e8bf"),1.2,true)
				draw_circle(tap+Vector2(0,7),1.15,Color("a9cedccf"))
			for dx in [-31,-19]:
				var pivot:=box.get_center()+Vector2(facing*dx,-25)
				var d:=Vector2.from_angle(-.74 if active else -2.52)
				draw_line(pivot,pivot+d*3.7,Color("3e2014"),.9,true)
			var led:=box.get_center()+Vector2(-facing*11,27)
			draw_circle(led,2.2,Color("1e1918"))
			draw_circle(led,1.45,Color("edbc69") if active else Color("605744"))
		elif k=="store":
			Props.shelf(self,Sites.point(slot)+Vector2(facing*35.,-61.),-facing,108./461.)
			for i in warehouse_count:
				var at:=box.get_center()+Vector2((i%2*39-30)*facing,21.-int(i/2.)*45)
				draw_rect(Rect2(at,Vector2(9,5)),Color("ccbb95")*daylight)
				draw_line(at+Vector2(2,2),at+Vector2(7,2),Color("614c3a"),.8,true)
	if not Sites.CHOICES.has(picking): return
	for slot: String in Sites.CHOICES[picking]:
		var box := area(picking,slot)
		var invalid := Sites.blocked(_s,picking,slot,dir)!=""
		var col := T.RUST if invalid else T.MINT
		var active := slot==site
		if active:
			Art.draw_item(self,picking,box,Color("ed9988af") if invalid else Color.WHITE,dir<0)
		else:
			draw_rect(box,Color("161a1c63"))
		var ink := Color(col,1.0 if active else 0.53)
		for side in [-1,1]:
			var anchor := Vector2(box.get_center().x+side*box.size.x*0.5,box.end.y)
			draw_polyline(PackedVector2Array([anchor-Vector2(0,16),anchor,anchor-Vector2(side*15,0)]),ink,3 if active else 1.8)
		if invalid:
			draw_line(box.position,box.end,ink,2)
		if active:
			draw_line(Vector2(box.position.x,box.end.y),box.end,col,3)
			var p := box.get_center()+Vector2(dir*(box.size.x*0.5+11),0)
			var tri := PackedVector2Array([p-Vector2(8*dir,10),p,p-Vector2(8*dir,-10)])
			draw_polyline(tri,Color.BLACK,6,true)
			draw_polyline(tri,col,3,true)

func _yard() -> void:
	var farm = _s.industry
	var dim := Color("72889c") if _s.day.hour>=18 else Color("c7c9c7")
	var slat := Rect2(73,541,172,18)
	for i in farm.fields.size():
		if i==0 and Landmarks.replaces_trough(_s): continue
		var field: Dictionary = farm.fields[i]
		var row: int = i >> 1
		var x: int = 1326 if i%2==0 else 1468
		var y: int = 579-row*50
		if row:
			for leg in [x+1,x+57]:
				draw_rect(Rect2(leg,y+14,4,37),Color("292523")*dim)
				draw_line(Vector2(leg,y+14),Vector2(leg,y+50),Color("665b47")*dim,1)
		var watered: bool = not field.get("water",{}).is_empty()
		draw_rect(Rect2(x,y-3,60,20),Color("191916")*dim)
		for n in 2:
			draw_texture_rect_region(Art.ATLAS,Rect2(x+1,y+3+7*n,58,6),slat,dim.darkened(0.33))
		var soil := Color("313435") if watered else Color("564734")
		for n in 41:
			var spot:=Vector2(x+1+n*1.44,y-3+sin(n*4.1+i)*.81)
			draw_circle(spot,1.7+.7*sin(n*2.91),soil.lerp(Color("161c18"),.29+.29*sin(i*3.+n*7.2))*dim)
			if n%3==0: draw_line(spot-Vector2(.16,1),spot+Vector2(.67,-1.31),Color("95806988")*dim,.62)
		if not field.is_empty():
			for stem in 3:
				_plant(Vector2(x+12+stem*15,y-3),field,dim,stem)
			if watered:
				for q in 5:
					draw_line(Vector2(x+6+10*q,y-4),Vector2(x+10+10*q,y-4),Color("a7cbe3")*dim,0.9)
		draw_texture_rect_region(Art.ATLAS,Rect2(x-2,y,64,4),slat,dim)
		for peg in [x+4,x+56]:
			draw_line(Vector2(peg,y+3),Vector2(peg,y+17),Color("242526")*dim,2)
			draw_circle(Vector2(peg,y+6),0.9,Color("aea174")*dim)
		var peg_x := x+52 if i%2 else x+5
		# Number the wood itself. A raised paper tag read as a floating target.
		draw_set_transform(Vector2(peg_x+(7 if i%2==0 else -7),y+6),.046 if i%2 else -.057,Vector2.ONE*.4)
		for cut in i+1:
			var at:=Vector2(cut*4-i*2,9)
			draw_line(at,at+Vector2(-2,7),Color("c5ae87df")*dim,1.8,true)
		draw_set_transform(Vector2.ZERO,0.)
	if _s.market.legend.get("沈棠",false):
		draw_rect(Rect2(615,543,24,11),Color("dcc7a5")*dim)
		draw_circle(Vector2(633,548),3.1,Color("843929")*dim,false,.9,true)
		draw_polyline(PackedVector2Array([Vector2(618,549),Vector2(622,546),Vector2(621,551),Vector2(628,548)]),Color("394f53")*dim,.85,true)
	if farm.garden.rounds==2:
		draw_line(Vector2(587,553),Vector2(608,550),Color("c3a077")*dim,3.0)
	if farm.lab!="" and _s.day.hour>=18:
		for x in [1502,1509]:
			draw_rect(Rect2(x,383,5,8),Color("f9cf85"))
			draw_circle(Vector2(x+2.5,387),12,Color("ffb04a12"))

func _plant(root: Vector2,field: Dictionary,dim: Color,stem: int) -> void:
	var stages: int = _s.industry.GROWTH[field.kind]
	var mature: bool = not field.ready.is_empty()
	var amount: float = (field.scores.size()-1)/float(stages)
	var end := root+Vector2(stem*3-3,-11-17*amount-3*sin(stem))
	var green := Color("677345")*dim
	if field.water.is_empty() and not mature: green = Color("86704d")*dim
	draw_line(root,end,green,1.5,true)
	for j in 4:
		var p := root.lerp(end,0.33+j*0.18)
		var side := -1 if j%2 else 1
		var tip := p+Vector2(side*(5+4*amount),-6)
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(side*4,-5),tip,p+Vector2(side*5,-1)]),green.darkened(j*0.075))
		draw_line(p,tip,green.lightened(0.12),0.7,true)
	if mature and field.kind=="grape":
		for j in 3: draw_circle(end+Vector2(2+j%2*3,5+j*2),2.5,Color("695769")*dim)
	if mature and field.kind=="grain": draw_line(end,end+Vector2(2,-7),Color("e9b461")*dim,3.4,true)

func _shelf() -> void:
	var farm = _s.industry
	var labels := {"brewery":"wine","leafhouse":"tobacco","clinic":"medicine","crafts":"craft","customs":"custom"}
	if farm.stations_count()==0: return
	draw_rect(Rect2(726,375,18,26),Color("181d1d"))
	draw_texture_rect_region(Art.ATLAS,Rect2(727,376,16,25),Props.IRON,Color("947d63"))
	for corner in [Vector2(728,377),Vector2(742,399)]:
		draw_circle(corner,1.,Color("a9957c"))
	Props.control(self,Work.SWITCH,"lever",108./461.,farm.receipts.get("day",0)==_s.day.day,_actor.station)
	draw_texture_rect_region(Art.ATLAS,Rect2(553,401,196,5),Rect2(73,541,172,18),Color("958571"))
	for x in [562,738]:
		draw_line(Vector2(x,405),Vector2(x,416),Color("1d1a19"),3)
		draw_line(Vector2(x,416),Vector2(x+8,405),Color("22201e"),2)
	var index := 0
	for bench in labels:
		if not farm.levels.has(bench): continue
		var x := 562+index*36
		var active: bool = farm.jobs.has(bench)
		var product: String = farm.jobs[bench][0].kind if active else labels[bench]
		var lift:=8. if product=="craft" else (6. if product in ["custom","medicine"] else 1.)
		draw_line(Vector2(x+1,400),Vector2(x+26,400),Color("0a0a08a6"),2.5,true)
		Art.draw_item(self,product,Rect2(x,374+lift,26,27),Color("d1baa1") if active else Color("92887a"))
		if active:
			var ready: bool = farm.jobs[bench][0].due <= _s.day.day
			draw_circle(Vector2(x+12,403),1.6,T.MINT if ready else T.GOLD)
		index += 1
