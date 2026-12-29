extends Node2D
const Catalog = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Art = preload("res://ui/icons.gd")
const Shell = preload("res://art/facade.png")
const Furniture=preload("res://art/harbor_furniture.png")
const Wood = preload("res://art/harbor_props.png")
const Kitchen = preload("res://art/rain.png")
const Garden = preload("res://art/garden.png")
const Plants = preload("res://world/hall_props.gd")
static var _soil_shadow:GradientTexture2D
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
	_doors.draw.connect(_counter_drawers)
	add_child(_doors)

func sync(map) -> void:
	_s=map.s
	var f=_s.facilities
	var modern:bool=_s.flow.modern
	var tick:=floori(map.phase*8.)
	var displays:={}
	for id in f.chillers(): displays[id]=f.cold_display(_s,id)
	var stamp:=[_s.away(),modern,_s.day.day,_s.day.hour>=18,f.expansions,f.units,preview,displays]
	if stamp!=_stamp:
		_stamp=stamp.duplicate(true)
		_doors.queue_redraw()
		_running=false
		for id in f.units:
			var u:Dictionary=f.display_unit(_s,id)
			if u.batch and u.batch.left and not u.batch.paused: _running=true
		queue_redraw()
	if _running and tick!=_ticks and not map.quiet:
		_ticks=tick
		queue_redraw()

func _shutters() -> void:
	if not _s or _s.away() or not _s.flow.modern: return
	for floor_id in [0,3]:
		if _s.facilities.expansions.has("third" if floor_id else "base"): continue
		var rect:=Rect2(220,615-150*floor_id,1090,150)
		_doors.draw_texture_rect_region(Shell,rect,Rect2(14,703,1652,225),Color("4d5463"))
		_doors.draw_rect(rect,Color("07090c91"))
		for x in [239,612,944,1285]:
			_doors.draw_texture_rect_region(Shell,Rect2(x,rect.position.y,10,149),Rect2(137,0,18,231),Color("4e5358"))

func _in_counter(u:Dictionary) -> bool:
	return u.get("plan") in Catalog.STORAGE and u.level==1 and u.x<820

func _counter_drawers() -> void:
	if not _s or _s.away(): return
	var f=_s.facilities
	var daylight:=Color("a3aebd") if _s.day.hour>=18 else Color("c9cac0")
	for id in f.units:
		var u:Dictionary=f.units[id]
		if _in_counter(u) and preview.get("key")!=id: paint(_doors,f.cold_display(_s,id) if u.plan in Catalog.COLD else u,f.bounds(id),daylight)
	if preview.get("plan") not in Catalog.STORAGE: return
	for x in Catalog.COUNTER_SITES:
		var rect:=Catalog.drawer_face(x)
		_doors.draw_line(Vector2(rect.position.x,rect.end.y),rect.end,Color(T.MINT,.75),2.5)
	if _in_counter(preview): _preview(_doors)

func _draw() -> void:
	if not _s or _s.away(): return
	var f=_s.facilities
	var daylight:=Color("a3aebd") if _s.day.hour>=18 else Color("c9cac0")
	if _s.flow.modern: _lodging(daylight)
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
		for zone in Catalog.spans(f.expansions,preview.plan):
			if preview.plan in Catalog.STORAGE and zone[0]==1 and zone[1]<820: continue
			var at:=Vector2(zone[1],763-zone[0]*150)
			draw_line(at,at+Vector2(zone[2]-zone[1],0),Color(T.MINT,.75),2.5)
	for layer in ["paper","boards","rug","wall","ceiling","floor"]:
		for id in f.units:
			var u:Dictionary=f.units[id]
			if u.level not in range(4) or preview.get("key")==id or _in_counter(u) or Catalog.layer(u.plan)!=layer: continue
			paint(self,f.display_unit(_s,id),f.bounds(id),daylight,_ticks)
	if preview and not _in_counter(preview): _preview(self)

func _preview(canvas:Node2D) -> void:
	var f=_s.facilities
	if preview:
		var p:Dictionary=preview
		var r:Rect2=f.footprint(p)
		var ink:=T.RUST if p.invalid else T.MINT
		paint(canvas,p,r,Color("cf8578bc") if p.invalid else Color("d5f6efb6"),_ticks)
		if p.invalid:
			canvas.draw_rect(r,Color(T.RUST,.24))
			canvas.draw_rect(r.grow(1),Color(T.RUST,.95),false,2.)
			canvas.draw_line(r.position,r.end,T.RUST,2.)
		else: canvas.draw_rect(r,Color(T.MINT,.7),false,1.)
		canvas.draw_line(Vector2(r.position.x,r.end.y),r.end,ink,3)
		var handle:=Vector2(r.get_center().x+12*p.dir,r.end.y-3)
		canvas.draw_polyline(PackedVector2Array([handle-Vector2(5,7),handle,handle+Vector2(5,-7)]),ink,2.2,true)

func _lodging(dim:Color) -> void:
	# A narrow berth under the tool locker and an open journal on the shelf.
	_furniture(self,"cot",Rect2(225,416,122,49),dim,1)
	draw_texture_rect_region(Shell,Rect2(303,377,43,12),Rect2(769,152,89,25),dim)
	draw_line(Vector2(304,389),Vector2(345,389),Color("151416"),2)
	preload("res://world/west_lane_home.gd").bedside(self,dim)

static func _storage(canvas:CanvasItem,u:Dictionary,r:Rect2,dim:Color,face:float) -> void:
	var w:=r.size.x
	var h:=r.size.y
	canvas.draw_set_transform(Vector2(r.get_center().x,r.position.y),0,Vector2(face,1))
	if u.plan=="locker":
		const Props=preload("res://world/collectibles.gd")
		var steel:=Color("475151")*dim
		Props._board(canvas,Rect2(-w*.5,0,w,h),steel)
		for n in 2:
			var left:=(n-1)*w*.5
			Props._board(canvas,Rect2(left+1,2,w*.5-2,h-4),steel.lightened(.08))
			for slit in 4: canvas.draw_line(Vector2(left+w*.1,6+slit*2),Vector2(left+w*.4,6+slit*2),Color("13181c"),1.2)
			canvas.draw_rect(Rect2(left+w*(.38 if n==0 else .06),h*.52,2,h*.12),Color("c0a983")*dim)
		if u.tier>1: Props._board(canvas,Rect2(-w*.5,h-7,w,7),steel.darkened(.13))
	elif u.plan in Catalog.COLD and (u.plan=="cold_case" or w>h):
		const Props=preload("res://world/collectibles.gd")
		Props._board(canvas,Rect2(-w*.5,0,w,h),Color("626d72")*dim)
		canvas.draw_rect(Rect2(-w*.44,h*.12,w*.88,h*.7),Color("1e2d37")*dim)
		var contents:Array=u.get("contents",[])
		var size:=minf(w*.25,h*.31)
		for i in mini(6,contents.size()):
			var p:=Vector2(r.get_center().x+face*(i%3-1)*w*.263-size*.5,r.position.y+h*(.46 if i<3 else .8)-size)
			Art.draw_item(canvas,contents[i],Rect2(p,Vector2.ONE*size),dim)
		canvas.draw_set_transform(Vector2(r.get_center().x,r.position.y),0,Vector2(face,1))
		for y in [.46,.8]: canvas.draw_line(Vector2(-w*.44,h*y),Vector2(w*.44,h*y),Color("7e9294")*dim,1.5)
		canvas.draw_line(Vector2(-w*.14,h*.12),Vector2(-w*.37,h*.7),Color("cfeafa28"),w*.07)
		canvas.draw_rect(Rect2(w*.2,h*.87,w*.18,h*.06),Color("bd7664" if u.get("outage",false) else "9adbce"))
	elif u.plan=="chiller":
		# Keep the enamel refrigerator's original aspect ratio and the dual gauges.
		var fridge:=minf(w,h*90./149.)
		canvas.draw_texture_rect_region(Kitchen,Rect2(-fridge*.5,0,fridge,h),Rect2(378,530,90,149),dim*1.22)
		if u.tier>=2:
			canvas.draw_texture_rect_region(Art.ATLAS,Rect2(-9,8,22,14),Rect2(418,790,90,61),dim)
		if u.tier>=3:
			canvas.draw_texture_rect_region(Kitchen,Rect2(-10,31,24,6),Rect2(608,276,79,21),dim)
	else:
		# The counter has two banks of drawers. The taller floor model also
		# carries the original carved wooden front and brass rail.
		var tint:=dim*Color(1.4,1.31,1.22)
		var upper:=0. if w>h else h*.45
		var drawers:=Rect2(-w*.5,upper,w*.5+.5,h-upper)
		canvas.draw_texture_rect_region(Wood,drawers,Rect2(18,211,120,171),tint)
		drawers.position.x=-.5
		canvas.draw_texture_rect_region(Wood,drawers,Rect2(286,211,118,171),tint)
		if upper:
			canvas.draw_texture_rect_region(Wood,Rect2(-w*.5,0,w,upper+2),Rect2(412,898,432,241),tint)
		if u.tier>=2:
			canvas.draw_texture_rect_region(Wood,Rect2(-w*.5,h-5,w,5),Rect2(416,1080,421,40),tint)
		if u.tier>=3:
			canvas.draw_texture_rect_region(Wood,Rect2(-w*.5,upper,w,5),Rect2(416,942,419,31),tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func display_goods(c:CanvasItem,bays:Array,r:Rect2,size_factor:=1.) -> void:
	const D=preload("res://shop/facility_display.gd")
	const Studies=preload("res://ui/workbench_studies.gd")
	const Grade=preload("res://raid/find_grade.gd")
	const Timber=preload("res://art/walnut_case.png")
	const CUTS:=[0.,229.,422.,606.,800.,941.]
	# Crop each bay from the same empty cabinet so the upgraded uprights
	# actually separate the third compartment. Keep the feet on the boards.
	c.draw_texture_rect_region(Timber,Rect2(r.position+Vector2(0,r.size.y*800./941.),Vector2(r.size.x,r.size.y*141./941.)),Rect2(0,800,1672,141))
	for b in bays:
		var w:float=r.size.x/b.cols
		var row:int=b.y
		var height:float=r.size.y*(CUTS[row+1]-CUTS[row])/941.
		var rail:float=r.size.y*13./941.
		var origin:=r.position+Vector2(w*b.x,r.size.y*CUTS[row]/941.)
		var half:=0. if b.x==0 else 836.
		var inset:=18. if b.cols==3 and b.x==1 else 0.
		c.draw_texture_rect_region(Timber,Rect2(origin,Vector2(w+.15,height+.15)),
			Rect2(half,CUTS[row],836.-inset,CUTS[row+1]-CUTS[row]),Color("d8dce0"))
		if b.density==0: continue
		var step:=minf(w*.31,height*(.7+.08*b.density))
		var count:int=b.symbols.size()
		for i in count:
			var tag:String=b.symbols[i]
			var symbol:String=D.MODELS.get(tag,"crate")
			var kind:String=b.kinds[i] if b.has("kinds") else symbol
			var size:=minf(height*(.78 if row==0 else .86),step if tag==b.tag else step*.86)*size_factor
			var lower:=origin+Vector2(w*float(b.get("anchor",.48))+step*float(b.get("pitch",1.))*(i-(count-1)*.5),height-rail)
			var tile:=Rect2(lower-Vector2(size*.5,size),Vector2.ONE*size)
			c.draw_set_transform(lower,0.,Vector2(1.,.085))
			c.draw_circle(Vector2.ZERO,size*.41,Color("0d0a08b0"),true,-1,true)
			c.draw_circle(Vector2.ZERO,size*.29,Color("05050494"),true,-1,true)
			c.draw_set_transform(Vector2.ZERO)
			if Studies.CROPS.has(kind):
				var crop:Rect2=Studies.CROPS[kind]
				var dims:=crop.size*(size/maxf(crop.size.x,crop.size.y))
				var area:=Rect2(lower-Vector2(dims.x*.5,dims.y*.97),dims)
				Studies.draw(c,kind,Rect2(area.position+Vector2(size*.065,0.),dims),Color("05060996"))
				Studies.draw(c,kind,area,Color("eee1cb").darkened(row*.036))
				continue
			if Art.CROPS.has(kind) or Art.FOOD_ICONS.has(kind) or Art.CARRIED.has(kind) or Art.SUNDRIES.has(kind) or Grade.is_red(kind):
				symbol=kind
			Art.draw_item(c,symbol,Rect2(tile.position+Vector2(size*.065,0.),tile.size),Color("05060996"),false,0,true)
			Art.draw_item(c,symbol,tile,Color("d4cbc0").darkened(row*.036),false,0,true)

const FURNISHINGS:={
	"sofa":Rect2(26,40,474,259),"cot":Rect2(522,84,492,186),"table":Rect2(1050,24,458,297),
	"sconce":Rect2(95,352,346,288),"pendant":Rect2(611,340,317,332),"plant":Rect2(1112,339,338,340),
	"statue":Rect2(38,682,422,330),"poster":Rect2(533,694,467,310),"neon":Rect2(1133,687,286,330)
}

static func _furniture(c:CanvasItem,key:String,r:Rect2,dim:Color,side:int) -> void:
	const Props=preload("res://world/collectibles.gd")
	var w:=r.size.x
	var h:=r.size.y
	c.draw_set_transform(r.position+Vector2(w if side<0 else 0.,0),0.,Vector2(side,1))
	var wood:=Color("73503c")*dim
	var iron:=Color("242b2e")*dim
	var brass:=Color("b5965c")*dim
	if FURNISHINGS.has(key):
		var src:Rect2=FURNISHINGS[key]
		var size:Vector2=src.size*minf(w/src.size.x,h/src.size.y)
		var y:=h-size.y if Catalog.layer(key)=="floor" else (0. if key=="pendant" else (h-size.y)*.5)
		var frame:=Rect2(Vector2((w-size.x)*.5,y),size)
		c.draw_texture_rect_region(Furniture,Rect2(frame.position+Vector2(1.8,1.1),size),src,Color(0.,0.,0.,.38*dim.a))
		var lit:=key in ["pendant","sconce","neon"]
		if lit:
			var centre:=frame.position+size*(Vector2(.69,.79) if key=="sconce" else Vector2(.5,.85 if key=="pendant" else .5))
			for radius in range(34,4,-3): c.draw_circle(centre,radius,Color(.98,.64,.31,.036*dim.a))
		c.draw_texture_rect_region(Furniture,frame,src,dim if lit else dim*Color("cfdae0"))
		c.draw_set_transform(Vector2.ZERO)
		return
	match key:
		"wallpaper":
			var stain:=Color("5b4942")*dim
			for i in 7:
				var x:=w*i/7.
				Props._board(c,Rect2(x,0,w/7.,h),stain.lightened(.012*(i%3)))
				c.draw_line(Vector2(x+5,8),Vector2(x+5,h-9),Color(iron,.34),.7)
			for y in [0,h-7]: Props._board(c,Rect2(0,y,w,7),wood.darkened(.15))
		"boards":
			c.draw_texture_rect_region(Wood,Rect2(0,0,w,h),Rect2(416,942,419,26),dim.darkened(.24))
			for i in 5: c.draw_line(Vector2(i*w/5,0),Vector2(i*w/5,h),Color(iron,.6),1.)
		"rug":
			c.draw_rect(Rect2(0,0,w,h),Color("7f4939")*dim)
			c.draw_rect(Rect2(3,1,w-6,h-2),brass,false,.8)
	c.draw_set_transform(Vector2.ZERO)

# 分盘培养架。接水管、木槽和作物来自同一个温室，作物随已完成的生长日变化。
static func _planter(c:Node2D,u:Dictionary,r:Rect2,dim:Color,lit:Color,tick:int) -> void:
	if _soil_shadow==null:
		_soil_shadow=GradientTexture2D.new()
		_soil_shadow.gradient=Gradient.new()
		_soil_shadow.gradient.colors=PackedColorArray([Color.WHITE,Color.TRANSPARENT])
		_soil_shadow.fill=GradientTexture2D.FILL_RADIAL
		_soil_shadow.fill_from=Vector2(.5,.5)
		_soil_shadow.fill_to=Vector2(1.,.5)
	var top:=r.position.y
	var left:=r.position.x
	var width:=r.size.x
	var tray:=r.end.y-28.
	c.draw_texture_rect_region(Garden,Rect2(left+3,top+4,width-6,tray-top-2),Rect2(1389,272,132,149),dim*Color("565547"))
	for x in [left+1.,r.end.x-5.]:
		c.draw_texture_rect_region(Garden,Rect2(x,top+2,4,tray-top+7),Rect2(1352,185,17,246),dim)
	c.draw_texture_rect_region(Garden,Rect2(left,top,width,6),Rect2(443,172,258,26),dim)
	var live:bool=u.batch and u.batch.left>0 and not u.batch.paused
	if u.batch:
		var crop:String=u.batch.line
		var growth:=int(Catalog.LINES[crop][2])-int(u.batch.left)
		var sample:={"kind":crop,"scores":range(growth),"water":[1] if live else [],"ready":[1] if not u.batch.left else []}
		var scale_px:=minf((width-7.)/166.,.37)
		c.draw_set_transform(Vector2(r.get_center().x,tray+5.-507.*scale_px),0.,Vector2.ONE*scale_px)
		Plants.crop(c,0.,sample,u.tier,dim.lightened(.17),tick*.125 if live else 0.,_soil_shadow)
		c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(Garden,Rect2(left,tray,width,28),Rect2(626,534,365,162),dim)
	for n in u.tier:
		var x:float=left+width*.76-5*n
		c.draw_circle(Vector2(x,tray+10.),2.45,Color("151516"))
		c.draw_circle(Vector2(x,tray+10.),1.35,lit)

static func paint(canvas:CanvasItem,u:Dictionary,r:Rect2,dim:Color,tick:int=0) -> void:
	_body(canvas,u,r,dim,tick)
	if not u.get("auto_active",false): return
	# 机脚加装一块双灯铜牌。左灯表示已接柜，右灯表示机器仍在运作。
	var center:=Vector2(r.get_center().x,r.end.y-4.)
	var lamp:=Color("9ae1b8")
	var working:bool=u.batch and u.batch.left>0 and not u.batch.paused
	canvas.draw_rect(Rect2(center-Vector2(9,4),Vector2(18,8)),Color("261d14"))
	canvas.draw_rect(Rect2(center-Vector2(8,3),Vector2(16,6)),Color("96744c")*dim)
	for side in [-1,1]:
		var here:=center+Vector2(4*side,0)
		var glow:=lamp if side<0 else Color("655749")
		if side>0 and u.get("auto_waiting",false): glow=Color("e89d53")
		elif side>0 and working: glow=lamp.lightened(.15+.13*sin(tick*.62))
		canvas.draw_circle(here,3.,Color("251b15"))
		canvas.draw_circle(here,1.95,glow)

static func _body(canvas:CanvasItem,u:Dictionary,r:Rect2,dim:Color,tick:int) -> void:
	var face:float=u.dir*(-1. if u.mirror else 1.)
	if Catalog.decor(u.plan):
		_furniture(canvas,u.plan,r,dim,int(face))
		return
	if u.plan in Catalog.STORAGE:
		_storage(canvas,u,r,dim,face)
		return
	var base:=Vector2(r.get_center().x,r.end.y)
	var ready:bool=not u.batch.is_empty() and u.batch.left==0
	var working:bool=not u.batch.is_empty() and not ready and not u.batch.paused
	var lit:=Color("b2d9c8") if ready else (Color("ebb959") if working else Color("544a3e"))
	if u.plan=="stove":
		canvas.draw_rect(Rect2(r.position.x,base.y-2,r.size.x,4),Color("050707bf"))
		preload("res://world/bakery_art.gd").oven(canvas,u,r,dim,tick)
		return
	if r.size.x<=20:
		# Narrow bench station with its marker on the front edge.
		var rect:=Rect2(r.position+Vector2(0,r.size.y-32),Vector2(r.size.x,32))
		canvas.draw_texture_rect_region(Shell,rect,Rect2(774,397,46,70),dim)
		var symbol:String="waterworks"
		if u.plan=="test_station": symbol="tester_pro"
		elif Catalog.PLANS[u.plan][4]:
			var line:String=u.batch.line if u.batch else Catalog.PLANS[u.plan][4][0]
			symbol=Catalog.LINES[line][1].keys()[0]
		const Props=preload("res://world/collectibles.gd")
		Props._board(canvas,Rect2(rect.position-Vector2(0,23),Vector2(r.size.x,23)),Color("45484b")*dim)
		Props._board(canvas,Rect2(rect.position-Vector2(0,5),Vector2(r.size.x,5)),Color("66503d")*dim)
		Art.draw_item(canvas,symbol,Rect2(rect.position-Vector2(0,23),Vector2(r.size.x,18)),dim,face<0.)
		canvas.draw_circle(base+Vector2(4*face,-20),2.3,lit)
		for d in [5,8,11]: canvas.draw_line(Vector2(rect.position.x+5,base.y-d),Vector2(rect.end.x-5,base.y-d),Color("151a1d"),1.)
		return
	canvas.draw_rect(Rect2(r.position.x,base.y-2,r.size.x,4),Color("050707bf"))
	if u.plan=="grow":
		_planter(canvas,u,r,dim,lit,tick)
		return
	if u.plan in ["rain","strain","purifier","distiller","still","vat"]:
		var height:=r.size.x*Art.CROPS.waterworks.size.y/Art.CROPS.waterworks.size.x
		var raised:=Rect2(r.position.x,base.y-height-8.,r.size.x,height)
		canvas.draw_texture_rect_region(Shell,Rect2(r.position.x,base.y-10,r.size.x,10),Rect2(774,397,104,15),dim)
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
		canvas.draw_texture_rect_region(Shell,Rect2(r.position.x,base.y-46,r.size.x,46),Rect2(774,395,104,72),dim)
		var symbol:String={"salvage":"empty_can","equipment":"slug_pistol","packer":"meal","mill":"sailboat","press":"tin","bench":"lamp","power":"coil","reclaim":"scrap_radio","tailor":"satchel","test_station":"tester_pro"}[u.plan]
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
			for n in mini(4,int(u.batch.get("ml",2000 if u.tier>=2 else 1000)/500.)):
				Art.draw_item(canvas,"water",Rect2(base.x-23+n*11,base.y-27,11,22),dim)
		else: Art.draw_item(canvas,output.keys()[0],Rect2(base.x-12,base.y-26,23,22),dim)
