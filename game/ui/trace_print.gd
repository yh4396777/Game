extends RefCounted
## 原照只读当时的橱窗。挪货、卖货和收起陈设都不改变底片。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Stock=preload("res://core/stock_text.gd")
const Case=preload("res://shop/casebook.gd")
const ART=preload("res://art/window_evidence.png")
const BUNDLE=preload("res://art/window_bundle.png")
const SOURCES:=[Rect2(10,9,749,500),Rect2(776,11,749,490),Rect2(4,513,757,506),Rect2(771,529,761,471),Rect2(14,29,1223,593),Rect2(16,626,1223,626)]
const SHADE:=Color("000306a8")
const EXTENT:=Vector2(693,444)

static func sheet(c:CanvasItem,index:int,rect:Rect2,delta:=0.,lit:=false)->void:
	var src:Rect2=SOURCES[index]
	var texture:Texture2D=BUNDLE if index>3 else ART
	if delta>0: c.draw_texture_rect_region(texture,Rect2(rect.position+Vector2(delta*.36,delta),rect.size),src,SHADE)
	var tone:=Color("f4f7f7") if index==2 else Color("e2e9ec")
	if index==0 or lit: tone=Color.WHITE
	c.draw_texture_rect_region(texture,rect,src,tone)

static func write(c:CanvasItem,words:String,r:Rect2,px:int,tone:Color,face:Font=null,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
	if words.is_empty(): return
	if not face: face=T.print_face()
	var where:=r.position+Vector2(0,face.get_ascent(px))
	var count:=maxi(1,floori(r.size.y/face.get_height(px)))
	c.draw_multiline_string(face,where,words,align,r.size.x,px,count,tone,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)

# 相纸只曝光一次。直接取实物原画，不依赖首次打开背包后才更新的缩图视口。
static func _source(kind:String)->Array:
	if kind=="bird_neon": return [null,Rect2(0,0,96,48),0.]
	if kind=="umbrella": return [Icons.WET_GOODS,Icons.UMBRELLA,-PI*.5]
	if kind=="watch": return [Icons.POCKET,Icons.CARRIED.watch,0.]
	if kind in ["bulb","crate"]: return [Icons.Charcoal.POCKET,Icons.Charcoal.POCKET_CROPS[kind],0.]
	if kind=="scrap_radio": return [Icons.ANTIQUES[kind],Rect2(Vector2.ZERO,Icons.ANTIQUES[kind].get_size()),0.]
	if kind in Icons.SUNDRIES: return [Icons.COUNTER,Icons.SUNDRIES[kind],0.]
	return [Icons.GOODS,Icons.RENDERS[kind],0.]

static func _still(c:CanvasItem,source:Array,center:Vector2,width:float,angle:float,dye:Color)->void:
	var crop:Rect2=source[1]
	var dims:=crop.size*width/maxf(crop.size.x,crop.size.y)
	var angle_r:float=angle+source[2]
	for delta in [Vector2(3,5),Vector2.ZERO]:
		var shade:=Color("10101aa9") if delta!=Vector2.ZERO else dye
		c.draw_set_transform(center+delta,angle_r)
		if source[0]:
			c.draw_texture_rect_region(source[0],Rect2(-dims*.5,dims),crop,shade)
		else:
			Icons.bird(c,Vector2.ZERO,width/102.,shade)
	c.draw_set_transform(Vector2.ZERO)

static func _goods(c:CanvasItem,photo:Dictionary)->void:
	var ids:Array=photo.scene.keys()
	ids.sort_custom(func(a,b):return photo.scene[a].z>photo.scene[b].z)
	for id in ids:
		var prop:Dictionary=photo.scene[id]
		var center:=Vector2(198+prop.x*3.42,99+prop.y*1.6)
		var extent:float=110.-prop.z*.43
		if prop.kind=="bird_neon": extent*=.74
		var src:=_source(prop.kind)
		var crop:Rect2=src[1]
		var dims:=crop.size*extent/maxf(crop.size.x,crop.size.y)
		var angle:=deg_to_rad(float(prop.rot))
		var turn:float=angle+src[2]
		var foot:=(dims.y*absf(cos(turn))+dims.x*absf(sin(turn)))*.48
		# 窗前有一条木台。下排物件压出台面的接触影，上层物件由窗框垂下的钢丝挂住。
		if prop.y>=52.:
			center.y=clampf(286.+(prop.y-52.)*.42,286.,307.)-foot
			c.draw_set_transform(center+Vector2(2,foot),.004,Vector2(1.,.13))
			c.draw_circle(Vector2.ZERO,extent*.31,Color("09090872"))
			c.draw_set_transform(Vector2.ZERO)
		else:
			for sign in [-1,1]:
				var p:=Vector2(center.x+sign*dims.x*.2,41.)
				c.draw_line(p,Vector2(p.x,center.y-6),Color("1c1b1ad8"),1.55,true)
				c.draw_line(p+Vector2.RIGHT,Vector2(p.x+1,center.y-6),Color("cfcec564"),.57,true)
		var light:=1.-absf(prop.x-photo.light)*.0035
		var shade:=Color(light,light*.963,light*.88)
		if prop.kind in ["bulb","crate"]: shade*=Icons.Charcoal.stock_tint(prop.kind)
		_still(c,src,center,extent,angle,shade)
		if id==photo.uid and photo.bird: Icons.bird(c,center,-extent*.004)

static func photo_face(c:CanvasItem,back:bool,photo:Dictionary,label:String)->void:
	if not back:
		sheet(c,0,Rect2(Vector2.ZERO,EXTENT))
		_goods(c,photo)
		return
	sheet(c,1,Rect2(Vector2.ZERO,EXTENT))
	var ink:=T.print_ink()
	var blue:=T.print_ink(T.Ink.ACTION)
	var stamp:=T.px(T.READING)
	var body:=T.px(T.BODY)
	c.draw_set_transform(Vector2(0,8),-.02)
	write(c,label,Rect2(126,77,499,69),stamp,blue,T.story())
	write(c,Stock.source(photo.origin),Rect2(126,138,482,115),body,ink,T.story())
	write(c,Case.mark(photo.uid),Rect2(126,253,486,68),stamp,blue,T.story())
	write(c,"成色 %d"%int(photo.q),Rect2(126,324,478,67),body,ink)
	c.draw_set_transform(Vector2.ZERO)

static func sample(c:CanvasItem,r:Rect2,kind:String,trace:String,lit:bool,raised:float)->void:
	sheet(c,1,r,raised,lit)
	var mark:=T.px(T.LINE_ITEM)
	var height:=T.print_face().get_height(mark)
	var box:=Rect2(r.position+Vector2(25,18),Vector2(r.size.x-50,r.size.y-height-61))
	var dye:=Icons.Charcoal.stock_tint(kind) if kind in ["bulb","crate"] else Color.WHITE
	_still(c,_source(kind),box.get_center(),minf(box.size.x,box.size.y),0.,dye)
	write(c,trace,Rect2(Vector2(r.position.x+11,box.end.y+17.),Vector2(r.size.x-22,height+5)),mark,T.print_ink(),null,HORIZONTAL_ALIGNMENT_CENTER)
