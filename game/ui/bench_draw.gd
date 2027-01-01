extends RefCounted
## 桌板、物件和粉笔字各占一层。灯下的原物和缩图取同一个取景框。
const BENCH=preload("res://art/sort_bench.png")
const FITTINGS=preload("res://art/bench_pieces.png")
const CORD=preload("res://art/sort_objects.png")
const RAW=preload("res://art/sort_parts.png")
const KIT=preload("res://art/sort_supplies.png")
const ACTIONS=preload("res://art/sort_choices.png")
const SAMPLES:=["cloth","wood","plank","metal","fitting","screw","spring","wire","lens","tin","cell","bulb","coil","filter","soap","seal",
	"insulation","wax","oilskin","electronic","industrial_part","pipe","patch","spare_filter","gloves","kit","flashlight","boots","raincoat","cord"]
const CUTS:={"hawser":Rect2(0,0,906,868),"braid":Rect2(907,0,860,868),
	"sell":Rect2(47,86,556,486),"warm":Rect2(720,24,483,590),"power":Rect2(36,645,576,590),"fix":Rect2(640,646,578,594)}
const C=preload("res://ui/charcoal.gd")
const T=preload("res://ui/theme.gd")
const CHALK:=Color("edece3")
const FADED:=Color("b9c0c0")

# 取自同一台机器上的可拆实物。同款故障件在试机前仍是同样的轮廓。
static func fitting(model:String,slot:String,variant:String)->int:
	match slot:
		"swing": return 0
		"board":
			if model=="fan": return 7 if variant=="quiet" else 6
			return {"radio":1,"record":8,"box":9}[model]
		"speaker": return 2
		"plug": return 3
		"tone": return 5 if variant=="original" else 4
		"knob": return 10
		"screw": return 11
		"grill": return 12
		"blade": return 13
		"cover": return {"radio":14,"record":15,"box":16,"fan":17}[model]
	return -1

static func sample(p,cell:int,x:int,y:int,edge:int)->void:
	var picture:=Control.new()
	p.card.add_child(picture)
	picture.position=Vector2(roundi(x*p.card.get_meta("column_scale",1.)),y)
	picture.size=Vector2(edge,edge)
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.set_meta("fitting",cell)
	var source:=Rect2(192*(cell%6),192*(cell/6),192,192)
	picture.draw.connect(func():
		for dy in [5.,2.]:
			picture.draw_texture_rect_region(FITTINGS,Rect2(Vector2(.56,1)*dy,picture.size),source,Color(0,0,0,.35))
		picture.draw_texture_rect_region(FITTINGS,Rect2(Vector2.ZERO,picture.size),source,Color(.9,.88,.87)))

static func _region(kind:String)->Rect2:
	if CUTS.has(kind): return CUTS[kind]
	var n:=SAMPLES.find(kind)
	if n<0: return Rect2()
	var x:float=[0.,317.,627.,937.,1254.][n%4]
	var end_x:float=[317.,627.,937.,1254.][n%4]
	var row:=n%16/4
	var y:float=[0.,316.,624.,936.][row]
	var end_y:float=[316.,624.,936.,1254.][row]
	return Rect2(x,y,end_x-x,end_y-y)

static func on_table(c:CanvasItem,kind:String,area:Rect2,tint:=Color.WHITE,hero:=false) -> void:
	const Parts=preload("res://art/loose_parts.gd")
	var part:="cord@hawser" if kind=="hawser" else kind
	if C.Indigo.CUTS.has(part):
		if hero:
			for i in [25.,14.,6.,2.]:
				C.Indigo.draw(c,part,Rect2(area.position+Vector2(.65,1)*i,area.size),Color(0,0,0,.24))
		C.Indigo.draw(c,part,area,tint)
		return
	if Parts.CUTS.has(part):
		if hero:
			for i in [25.,14.,6.,2.]:
				Parts.draw(c,part,Rect2(area.position+Vector2(.65,1)*i,area.size),Color(0,0,0,.24))
		Parts.draw(c,part,area,tint)
		return
	if kind in ["dynamo","field_dynamo","generator"]:
		preload("res://ui/dynamo_draw.gd").show(c,area,tint,kind=="field_dynamo",hero,0,false,.81 if kind=="generator" else -1.)
		return
	if kind=="winding":
		preload("res://ui/dynamo_draw.gd").copper(c,area,tint)
		return
	var crop:=_region(kind)
	if not crop.has_area():
		C.item(c,kind,area,tint)
		return
	var sheet:Texture2D
	if kind in ["hawser","braid"]:
		sheet=CORD
		tint*=Color(.9,.96,1.)
	elif CUTS.has(kind): sheet=ACTIONS
	else: sheet=RAW if SAMPLES.find(kind)<16 else KIT
	var size:=crop.size*minf(area.size.x/crop.size.x,area.size.y/crop.size.y)
	var rect:=Rect2(area.get_center()-size*.5,size)
	if hero:
		# 保留桌上的窗格投影，接触影只沿物件轮廓落向右下。
		for i in [36.,23.,14.,5.]:
			c.draw_texture_rect_region(sheet,Rect2(rect.position+Vector2(.65,1)*i,size),crop,Color(0,0,0,.23))
	c.draw_texture_rect_region(sheet,rect,crop,tint)

static func focus(b:Button,active:bool,rule:=false) -> void:
	b.set_meta("custom_focus",true)
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["hover","pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(func():
		var selected:=not b.disabled and (b.has_focus() or b.is_hovered())
		var w:=b.size.x
		var h:=b.size.y
		if rule or selected or active:
			var a:=.83 if selected else (.67 if active else .19)
			C.line(b,Vector2(7,h-4),Vector2(w-10,h-5),Color(CHALK,a),2. if selected else 1.1)
		if selected:
			var tip:=Vector2(0,h*.5)
			C.line(b,tip-Vector2(13,10),tip+Vector2(1,0),CHALK,2.7)
			C.line(b,tip+Vector2(1,0),tip-Vector2(14,-9),CHALK,2.5))
	if active:
		b.set_meta("selected",true)
		b.add_theme_color_override("font_color",CHALK)
	elif not rule: b.add_theme_color_override("font_color",FADED)

static func legend(p,value:String,x:int,y:int,w:int,h:int,base:int,tone:=CHALK,book:=false,align:=0)->Label:
	var l:=T.label(p.card,"",Rect2(x,y,w,h),T.px(base),tone,align)
	if book: l.add_theme_font_override("font",T.story())
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.text=value
	l.set_meta("reading_area",Rect2(x,y,w,h))
	return l

static func open(p,tabs:Dictionary,review:bool,tab:="sort") -> void:
	p._area(0,0,1600,900)
	var surface:Control=p.card
	surface.set_meta("own_surface",true)
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.draw.connect(func():
		surface.draw_texture_rect(BENCH,Rect2(0,0,1600,900),false,Color(.79,.84,.88) if p.deep_ink else Color.WHITE)
		if tab!="sort": T.shade(surface,Rect2(-170,12,1020,978),Vector2(.48,.52),.86)
		# 同一块窗光经过页名和旧货行的余额。留住窗棂，字下收暗。
		T.shade(surface,Rect2(-180,-118,849,327),Vector2(.47,.61),.80 if p.deep_ink else .67)
		C.line(surface,Vector2(92,125),Vector2(1506,124),Color(CHALK,.33),1.))
	legend(p,"手作台",104,41,216,76,T.TITLE,CHALK,true)
	if tab in ["stock","parts"]: legend(p,"%d G"%p.s.day.cash,319,48,228,62,24,T.PAPER)
	if not review:
		var x:=mini(765,1398-tabs.size()*155)
		for key in tabs:
			var b:Button=p._btn(tabs[key],"desk/"+key,x,49,136, false,72,T.px(22))
			focus(b,key==tab)
			x+=155
	var close:Button=p._btn("×","back",1447,43,68,false,75,T.px(30))
	close.accessibility_name="返回"
	if not review and tab in ["rack","make"] and p.s.level==2:
		preload("res://ui/wrist_oiler.gd").new().install(p,surface,tabs.size()>=6)
	if tab!="sort":
		p._area(103,66,1394,780)
		p.card.set_meta("own_surface",true)
		p.card.set_meta("column_scale",1394./1110.)
	# 页签止于 125。小件、练习锁和旧物共用页签下的空行，换页也不压住操作。
	p.card.set_meta("notice_region",Rect2(115,135,1370,81 if tab!="sort" else 58))
