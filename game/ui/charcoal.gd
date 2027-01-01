extends RefCounted
const Parts=preload("res://art/loose_parts.gd")
const Indigo=preload("res://ui/indigo_goods.gd")
## 港务旧簿上的炭笔。稀缺看货源，不看当件成色或售价；不写入库存和存档。
const Studies=preload("res://ui/workbench_studies.gd")
const PACK=preload("res://art/pack_studies.png")
const CROPS:={
	"turntable":Rect2(5,13,289,308),"desk_fan":Rect2(343,0,243,322),
	"spring":Rect2(641,63,276,218),"tester_pro":Rect2(951,25,292,290),
	"clock":Rect2(8,337,286,286),"shades":Rect2(310,390,316,189),
	"cap":Rect2(626,363,316,232),"receiver":Rect2(944,326,310,275),
	"ledger":Rect2(6,635,295,309),"old_map":Rect2(312,631,316,296),
	"lab_record":Rect2(653,632,266,316),"port_box":Rect2(947,626,294,323),
	"coil":Rect2(34,985,258,266),"soap":Rect2(307,964,313,277),
	"fire_axe":Rect2(627,955,306,293),"oilskin":Rect2(941,964,310,283)
}
const POCKET=preload("res://art/pocket_studies.png")
const POCKET_CROPS:={
	"satchel":Rect2(18,26,244,236),"watch":Rect2(312,30,162,243),
	"old_lcd":Rect2(539,31,159,243),"memory_ring":Rect2(755,63,217,180),
	"dock_badge":Rect2(1049,28,136,246),"pocket_radio":Rect2(36,293,209,224),
	"company_pin":Rect2(274,300,227,213),"compass":Rect2(512,282,230,244),
	"lantern":Rect2(792,270,165,253),"flask":Rect2(1061,280,131,247),
	"crate":Rect2(16,537,245,222),"bottle":Rect2(316,528,136,235),
	"empty_bottle":Rect2(541,530,143,233),"empty_beef":Rect2(784,525,151,238),
	"tester_basic":Rect2(1001,536,233,223),"industrial_part":Rect2(32,768,211,227),
	"fitting":Rect2(287,797,196,185),"bulb":Rect2(536,770,190,212),
	"pipe":Rect2(743,803,255,171),"sealed_container":Rect2(1014,782,209,201),
	"disc_night":Rect2(11,1003,234,235),"musicbox":Rect2(256,1026,241,185),
	"glass_ship":Rect2(498,1038,258,170),"medicine":Rect2(765,996,229,229),
	"insulation":Rect2(1029,1018,211,223)
}
const Grid=preload("res://pack/grid.gd")
const Content=preload("res://core/content.gd")
const INK:=Color("12171a")
const SHEET:=Color("b8bfbe")
const BENCH_KINDS:=["cloth","plank","metal","screw","tin","seal","electronic","raincoat","boots"]
## 0 常见补给；1 工具、手作与特定货源；2 限量旧物、罕见补给及专门制品；3 唯一原件及其改制。
const SPECIAL:=[
	"tester_basic","tester","watch","bird_neon","beef","cigar","receiver","flashlight","echo",
	"spring","lens","coil","scrap_radio","umbrella","clock","kit","patch","lamp","raincoat",
	"lantern","flask","compass","chime","satchel","grain_seed","leaf_seed","grape_seed","chem",
	"wine","medicine","industrial_part","sealed_container","spare_filter","cap","boots","gloves","lockpick"
]
const LIMITED:=[
	"archive_reel","lullaby",
	"dynamo","field_dynamo",
	"tide_chronometer","pilot_lantern","harbor_compass",
	"turntable","desk_fan","port_box","port_tone","disc_night","disc_boat","tester_pro",
	"fire_axe","slug_pistol","relic","design","musicbox","sailboat","glass_ship","travel_set",
	"craft","custom","old_lcd","dock_badge","pocket_radio","memory_ring","company_pin"
]
const ORIGINALS:=[
	"clue","ledger","brass","old_map","lab_record","star_tide","star_legacy","star_night",
	"disc_seat","open_plate","shades"
]

static func rarity(kind:String) -> int:
	if Indigo.CUTS.has(kind): return 3
	if kind in ["gloves@braid","cord@hawser"]: return 2
	var key:=kind.get_slice("@",0)
	if key in ORIGINALS: return 3
	if key in LIMITED: return 2
	if key in SPECIAL: return 1
	return 0

static func study(piece:Dictionary) -> String:
	var dye:=Indigo.study(piece)
	if dye!="": return dye
	return "gloves@braid" if piece.get("braided",false) else Parts.piece(piece)

# 没有实体模型的线描沿用旧纸上的排线。各取实物本色，不按稀有度着色。
static func stock_tint(kind:String)->Color:
	match kind:
		"wire","coil","musicbox","clock","company_pin": return Color(1.27,.79,.48)
		"cord","cord@hawser","gloves","gloves@braid","wax","document","lab_record","old_map": return Color(1.21,1.08,.86)
		"crate","plank","boots","ledger","grain","tobacco": return Color(1.16,.86,.64)
		"oilskin","cap","insulation","leaf","leaf_seed": return Color(.75,1.06,.83)
		"kit","patch","fire_axe": return Color(1.18,.69,.51)
		"lens","bulb","glass_ship","pipe","tester_pro","tester_basic": return Color(.81,1.04,1.15)
		"memory_ring","travel_set","dock_badge","fitting": return Color(1.24,1.02,.65)
	return Color(1.06,1.04,.99)

static func stock_sample(c:CanvasItem,kind:String,area:Rect2,tone:Color,mirror:bool,quarter:int)->void:
	if Indigo.CUTS.has(kind):
		Indigo.draw(c,kind,area,tone,mirror,quarter)
		return
	var dye:=tone*stock_tint(kind)
	if minf(area.size.x,area.size.y)>PITCH and not mirror and quarter==0:
		_source(c,kind,area,dye,false,0)
	else:
		item(c,kind,area,dye,mirror,quarter)

static var _grain:Dictionary={}
static var _fibres:Texture2D

static func line(c:CanvasItem,a:Vector2,b:Vector2,tone:Color,width:=1.5) -> void:
	var length:=a.distance_to(b)
	if length<.25: return
	var side:=(b-a).normalized().orthogonal()
	var n:=clampi(ceili(length/9.),3,64)
	var path:=PackedVector2Array()
	var salt:=a.dot(Vector2(1.742,.543))+length*.03
	for i in n+1:
		var t:=float(i)/n
		var drift:=sin(PI*t)*(.32*sin(salt+i*2.74)+.42*sin(salt*.22+i*.69))
		path.append(a.lerp(b,t)+side*drift)
	c.draw_polyline(path,tone,width,true)
	var dry:=Color(tone,tone.a*.37)
	for i in range(0,n,3):
		var shift:=side*width*(.75+.48*sin(salt+i*.58))
		c.draw_line(path[i]+shift,path[mini(n,i+2)]+shift*.75,dry,maxf(.68,width*.54),true)

static func _dust(grade:int) -> Texture2D:
	if _grain.has(grade): return _grain[grade]
	var random:=RandomNumberGenerator.new()
	random.seed=61437+grade
	var img:=Image.create(112,112,false,Image.FORMAT_LA8)
	var spacing:=16.-grade*3.2
	for y in img.get_height():
		for x in img.get_width():
			var d:=x*.57+y*.82+sin(x*.11)+random.randf()*1.8
			var shade:=maxf(0.,1.-absf(fposmod(d,spacing)-spacing*.5)*.75)
			var grain_size:=4-grade
			var grain_phase:=sin(floorf(x/float(grain_size))*73.+floorf(y/float(grain_size))*162.8)
			var opacity:=clampf(.6*shade+maxf(0.,grain_phase-.65)+random.randf()*.24-.07,0.,1.)
			img.set_pixel(x,y,Color(1,1,1,opacity))
	_grain[grade]=ImageTexture.create_from_image(img)
	return _grain[grade]

static func grain(c:CanvasItem,area:Rect2,grade:=0,tone:=Color.WHITE) -> void:
	if area.has_area(): c.draw_texture_rect(_dust(clampi(grade,0,3)),area,false,tone)

static func paper(c:CanvasItem,area:Rect2,tone:=SHEET) -> void:
	if not area.has_area(): return
	if not _fibres:
		var img:=Image.create(224,224,false,Image.FORMAT_L8)
		var random:=RandomNumberGenerator.new()
		random.seed=97844
		var noise:=FastNoiseLite.new()
		noise.frequency=.047
		for y in img.get_height():
			for x in img.get_width():
				var value:=.90+.085*noise.get_noise_2d(x,y)+random.randf_range(-.085,.085)
				img.set_pixel(x,y,Color(value,value,value))
		_fibres=ImageTexture.create_from_image(img)
	c.draw_texture_rect(_fibres,area,true,tone)

static func slot(c:CanvasItem,area:Rect2,active:=false) -> void:
	paper(c,area,Color("b5bcbb"))
	var pencil:=Color(INK,.94 if active else .58)
	var corner:=area.position
	var a:=Vector2(area.end.x,corner.y)
	var b:=Vector2(corner.x,area.end.y)
	for pair in [[corner,a],[corner,b],[a,area.end],[b,area.end]]:
		line(c,pair[0],pair[1],pencil,2. if active else 1.2)
	if active: line(c,b+Vector2(4,-4),area.end-Vector2(6,4),pencil,2.6)

# 同一张样稿只描一次。用画布像素固定排线和颗粒，移动、旋转时跟着物品走。
const PITCH:=144
const COLS:=12
static var _atlas:SubViewport
static var _cuts:Dictionary={}
const PENCIL:="""
shader_type canvas_item;
render_mode unshaded;
uniform float grade;
float grain(vec2 p){
	vec3 f=fract(p.xyx*vec3(.1031,.1030,.0973));
	f+=dot(f,f.yzx+33.33);
	return fract((f.x+f.y)*f.z);
}
void fragment(){
	vec2 p=FRAGCOORD.xy;
	float l=dot(COLOR.rgb,vec3(.299,.587,.114));
	float edge=length(vec2(dFdx(l),dFdy(l)));
	float grit=grain(floor(p/(4.-grade)));
	float d=dot(p,vec2(.59,.81))+sin(p.x*.18)+.8*grit;
	float spacing=14.-grade*3.;
	float hatch=1.-smoothstep(.18,1.45,abs(mod(d,spacing)-spacing*.5));
	float value=clamp(l*1.18-.025-.25*edge-.19*hatch+(.5-grit)*.14,0.,1.);
	COLOR.rgb=mix(vec3(.05,.058,.062),vec3(.95,.96,.95),value);
}
"""

static func _source(c:CanvasItem,kind:String,area:Rect2,tone:Color,mirror:bool,quarter:int) -> void:
	if Parts.CUTS.has(kind):
		Parts.draw(c,kind,area,tone,mirror,quarter)
	elif kind=="raw":
		load("res://ui/icons.gd").draw_jug(c,area,tone,mirror,quarter)
	elif kind in BENCH_KINDS or kind in ["gloves@braid","cord@hawser"]:
		var key:=kind.get_slice("@",1) if "@" in kind else kind
		load("res://ui/bench_draw.gd").on_table(c,key,area,tone)
	elif Studies.CROPS.has(kind):
		Studies.draw(c,kind,area,tone)
	elif CROPS.has(kind) or POCKET_CROPS.has(kind):
		var small:=POCKET_CROPS.has(kind)
		var crop:Rect2=POCKET_CROPS[kind] if small else CROPS[kind]
		var size:=crop.size*minf(area.size.x/crop.size.x,area.size.y/crop.size.y)
		c.draw_texture_rect_region(POCKET if small else PACK,Rect2(area.get_center()-size*.5,size),crop,tone)
	else:
		# 复用原图集，保留翻牌背面的手写字。这里不能互相预加载。
		load("res://ui/icons.gd").draw_item(c,kind,area,tone,mirror,quarter)

static func _trace(layer:Node2D,grade:int) -> void:
	for key:String in _cuts:
		var kind:=key.trim_suffix("@back")
		if rarity(kind)==grade: _source(layer,kind,_cuts[key],Color.WHITE,key=="open_plate@back",0)

static func _prepare(c:CanvasItem) -> void:
	_cuts.clear()
	var catalog:=Content.table("items")
	catalog["open_plate@back"]=catalog.open_plate
	catalog["gloves@braid"]=catalog.gloves
	catalog["cord@hawser"]=catalog.cord
	catalog["cloth@green"]=catalog.cloth
	for other in ["heart","lungs"]: catalog[other]={"shape":"1"}
	for kind:String in catalog:
		var i:=_cuts.size()
		var origin:=Vector2(i%COLS,floori(i/float(COLS)))*PITCH
		var size:=Vector2(Grid.bounds(catalog[kind].shape))
		if "0" in catalog[kind].shape: size=Vector2.ONE
		if Parts.CUTS.has(kind): size=Parts.CUTS[kind].size
		elif kind in BENCH_KINDS: size=Vector2.ONE
		elif Studies.CROPS.has(kind): size=Studies.CROPS[kind].size
		elif CROPS.has(kind): size=CROPS[kind].size
		elif POCKET_CROPS.has(kind): size=POCKET_CROPS[kind].size
		size=(size*((PITCH-8)/maxf(size.x,size.y))).floor()
		_cuts[kind]=Rect2(origin+(Vector2.ONE*PITCH-size)*.5,size)
	_atlas=SubViewport.new()
	_atlas.size=Vector2i(COLS,ceili(_cuts.size()/float(COLS)))*PITCH
	_atlas.disable_3d=true
	_atlas.gui_disable_input=true
	_atlas.transparent_bg=true
	_atlas.render_target_update_mode=SubViewport.UPDATE_ONCE
	var pencil:=Shader.new()
	pencil.code=PENCIL
	for grade in 4:
		var layer:=Node2D.new()
		var paint:=ShaderMaterial.new()
		paint.shader=pencil
		paint.set_shader_parameter("grade",float(grade))
		layer.material=paint
		layer.draw.connect(_trace.bind(layer,grade))
		_atlas.add_child(layer)
	c.get_tree().root.add_child(_atlas)

static func item(c:CanvasItem,kind:String,area:Rect2,tone:=Color.WHITE,mirror:=false,quarter:=0) -> void:
	if not area.has_area(): return
	if Indigo.CUTS.has(kind):
		Indigo.draw(c,kind,area,tone,mirror,quarter)
		return
	if kind not in ["gloves@braid","cord@hawser","cloth@green"]: kind=kind.get_slice("@",0)
	if kind=="lockpick" and area.size.x>144:
		# 桌上的针组直接用原幅排线，避免将背包缩图放大。
		_source(c,kind,area,tone,mirror,quarter)
		return
	if not is_instance_valid(_atlas) and c.is_inside_tree() and DisplayServer.get_name()!="headless":
		_prepare(c)
	var back:=kind=="open_plate" and mirror
	var key:=kind+"@back" if back else kind
	if not _cuts.has(key):
		_source(c,kind,area,tone,mirror,quarter)
		return
	var crop:Rect2=_cuts[key]
	var size:=crop.size*minf(area.size.x/crop.size.x,area.size.y/crop.size.y)
	c.draw_set_transform(area.get_center(),quarter*PI*.5,Vector2(-1 if mirror and not back else 1,1))
	c.draw_texture_rect_region(_atlas.get_texture(),Rect2(-size*.5,size),crop,tone)
	c.draw_set_transform(Vector2.ZERO,0.)
