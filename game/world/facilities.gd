extends Node2D
const Catalog = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Art = preload("res://ui/icons.gd")
const Shell = preload("res://art/facade.png")
var preview:Dictionary={}
var _s
var _stamp:=[]
var _ticks:=0
var _running:=false
var _doors:=Node2D.new()

func _ready() -> void:
	# Shutter the stair landings as well as the wall behind the 3D stairwell.
	_doors.z_index=1
	_doors.draw.connect(_shutters)
	add_child(_doors)

func sync(map) -> void:
	_s=map.s
	var f=_s.facilities
	var modern:bool=_s.flow.modern and not _s.flow.legacy
	var tick:=floori(map.phase*8.)
	var stamp:=[_s.away(),modern,_s.day.hour>=18,f.expansions,f.units,preview]
	if stamp!=_stamp:
		_stamp=stamp.duplicate(true)
		_doors.queue_redraw()
		_running=false
		for u in f.units.values():
			if u.batch and u.batch.left and not u.batch.paused: _running=true
		queue_redraw()
	if _running and tick!=_ticks and not map.quiet:
		_ticks=tick
		queue_redraw()

func _shutters() -> void:
	if not _s or _s.away() or not _s.flow.modern or _s.flow.legacy: return
	for floor_id in [0,3]:
		if _s.facilities.expansions.has("third" if floor_id else "base"): continue
		var rect:=Rect2(220,615-150*floor_id,1090,150)
		_doors.draw_texture_rect_region(Shell,rect,Rect2(14,703,1652,225),Color("4d5463"))
		_doors.draw_rect(rect,Color("07090c91"))
		for x in [239,612,944,1285]:
			_doors.draw_texture_rect_region(Shell,Rect2(x,rect.position.y,10,149),Rect2(137,0,18,231),Color("4e5358"))

func _draw() -> void:
	if not _s or _s.away(): return
	var f=_s.facilities
	var daylight:=Color("a3aebd") if _s.day.hour>=18 else Color("c9cac0")
	if _s.flow.modern and not _s.flow.legacy: _lodging(daylight)
	if f.expansions.has("roof"):
		draw_texture_rect_region(Shell,Rect2(1264,316,39,145),Rect2(1179,294,29,142),daylight)
		for x in [1270,1297]:
			draw_line(Vector2(x,316),Vector2(x,462),Color("151614"),5)
			draw_line(Vector2(x+1,316),Vector2(x+1,461),Color("9e8569")*daylight,1.8)
		for y in range(325,462,16):
			draw_line(Vector2(1270,y),Vector2(1297,y),Color("151614"),4)
			draw_line(Vector2(1271,y-1),Vector2(1297,y-1),Color("a8977a")*daylight,1.3)
		for x in [1208,1255]:
			draw_line(Vector2(x,319),Vector2(x,456),Color("111515"),6)
			draw_line(Vector2(x+1,319),Vector2(x+1,455),Color("715d48")*daylight,2)
			for y in [336,415]: draw_rect(Rect2(x-4,y,8,5),Color("504c43"))
	if preview:
		for zone in Catalog.spans(f.expansions):
			var at:=Vector2(zone[1],763-zone[0]*150)
			draw_line(at,at+Vector2(zone[2]-zone[1],0),Color(T.MINT,.75),2.5)
	for id in f.units:
		var u:Dictionary=f.units[id]
		if u.level not in range(4) or preview.get("key")==id: continue
		paint(self,u,f.bounds(id),daylight,_ticks)
	if preview:
		var p:Dictionary=preview
		var r:Rect2=f.box(p.x,p.level,p.dir)
		var ink:=T.RUST if p.invalid else T.MINT
		paint(self,p,r,Color("cf8578bc") if p.invalid else Color.WHITE,_ticks)
		draw_line(Vector2(r.position.x,r.end.y),r.end,ink,3)
		var handle:=Vector2(f.approach(p),r.end.y-3)
		draw_polyline(PackedVector2Array([handle-Vector2(5,7),handle,handle+Vector2(5,-7)]),ink,2.2,true)

func _lodging(dim:Color) -> void:
	# A narrow berth under the tool locker and an open journal on the shelf.
	draw_texture_rect_region(Shell,Rect2(225,398,122,67),Rect2(230,131,317,103),dim)
	draw_texture_rect_region(Shell,Rect2(307,398,40,9),Rect2(390,130,75,15),dim)
	draw_texture_rect_region(Shell,Rect2(303,377,43,12),Rect2(769,152,89,25),dim)
	draw_line(Vector2(304,389),Vector2(345,389),Color("151416"),2)

static func paint(canvas:CanvasItem,u:Dictionary,r:Rect2,dim:Color,tick:int=0) -> void:
	var face:float=u.dir*(-1. if u.mirror else 1.)
	var base:=Vector2(r.get_center().x,r.end.y)
	var ready:bool=not u.batch.is_empty() and u.batch.left==0
	var working:bool=not u.batch.is_empty() and not ready and not u.batch.paused
	var lit:=Color("b2d9c8") if ready else (Color("ebb959") if working else Color("544a3e"))
	canvas.draw_rect(Rect2(base.x-32,base.y-2,64,4),Color("050707bf"))
	if u.plan in ["rain","strain","purifier","still","vat"]:
		var height:=r.size.x*Art.CROPS.waterworks.size.y/Art.CROPS.waterworks.size.x
		var raised:=Rect2(r.position.x,base.y-height-8.,r.size.x,height)
		canvas.draw_texture_rect_region(Shell,Rect2(base.x-29,base.y-10,58,10),Rect2(774,397,104,15),dim)
		Art.draw_item(canvas,"waterworks",raised,dim,face<0)
		if u.plan=="rain":
			canvas.draw_line(base+Vector2(face*24,-57),base+Vector2(face*24,-127),Color("2c2722")*dim,6)
			canvas.draw_line(base+Vector2(face*25,-56),base+Vector2(face*25,-127),Color("9c795a")*dim,1.5)
			for dy in [-109,-91]: canvas.draw_rect(Rect2(base+Vector2(face*24-5,dy),Vector2(10,4)),Color("665745")*dim)
		elif u.plan=="strain":
			for n in 3:
				canvas.draw_rect(Rect2(base.x+n*11-15,base.y-48,9,29),Color("c3ad84")*dim)
				canvas.draw_rect(Rect2(base.x+n*11-15,base.y-48,9,6),Color("5e5147")*dim)
		elif u.plan in ["still","vat"]:
			Art.draw_item(canvas,"wine" if u.plan=="vat" else "flask",Rect2(base+Vector2(-12,-54),Vector2(24,39)),dim)
		if working:
			canvas.draw_circle(base+Vector2(face*31,-51+(tick%5)*2.2),1.1,Color("bccfcf"))
	else:
		canvas.draw_texture_rect_region(Shell,Rect2(base.x-34,base.y-46,68,46),Rect2(774,395,104,72),dim)
		var symbol:String={"grow":"grape","stove":"beef","mill":"sailboat","press":"tin","bench":"lamp","power":"coil","reclaim":"scrap_radio","tailor":"satchel"}[u.plan]
		Art.draw_item(canvas,symbol,Rect2(base.x-21,base.y-82,42,42),dim,face<0)
	var pos:=base+Vector2(16*face,-25)
	if u.tier>=2:
		canvas.draw_rect(Rect2(pos-Vector2(11,9),Vector2(22,14)),Color("161816")*dim)
		for i in 3: canvas.draw_line(pos+Vector2(-9+i*4,2),pos+Vector2(-9+i*4,-6),Color("93745b")*dim,1.7)
	if u.tier>=3:
		canvas.draw_rect(Rect2(base.x-21,base.y-66,39,19),Color("342f27")*dim)
		canvas.draw_rect(Rect2(base.x-18,base.y-63,33,13),Color("203435")*dim)
		canvas.draw_line(base+Vector2(-15,-57),base+Vector2(10 if ready else -4,-57),lit,2)
	canvas.draw_circle(pos,3.2,Color("151516"))
	canvas.draw_circle(pos,1.9,lit)
	if ready:
		canvas.draw_rect(Rect2(base.x-28,base.y-6,54,6),Color("78614c")*dim)
		var output:Dictionary=Catalog.LINES[u.batch.line][1]
		var bottle:bool=u.batch.line in ["clean","distill","catch","strain"]
		if bottle:
			for n in (4 if u.tier>=2 else 2):
				Art.draw_item(canvas,"water",Rect2(base.x-23+n*11,base.y-27,11,22),dim)
		else: Art.draw_item(canvas,output.keys()[0],Rect2(base.x-12,base.y-26,23,22),dim)
