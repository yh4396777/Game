extends RefCounted
## A postal satchel seen from the packing table. The mouth and brass stops
## rotate with the delivery method. Props use the same transform as Grid.cells.
const Q=preload("res://shop/parcel.gd")
const Grid=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const SHADE=Color("090807ad")
const SEAM=Color("c1aa7e")
const SATCHEL=preload("res://art/mail_satchel.png")
const BENCH=preload("res://art/sort_bench.png")
const FASTENER=preload("res://ui/mail_fastener.gdshader")
const SLIP=preload("res://art/stock_slip.png")
const PAPER=preload("res://art/freight_slip.png")
const GRIP=Vector2(-211,-247)
const TRACK=338.

static func _layer(c:Control,tex:Texture2D,box:Rect2,tone:=Color.WHITE)->TextureRect:
	var view:=TextureRect.new()
	view.texture=tex
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.position=box.position
	view.size=box.size
	view.modulate=tone
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.show_behind_parent=true
	view.pivot_offset=box.size*.5
	c.add_child(view)
	return view

static func table(c:Control,center:Vector2)->TextureRect:
	_layer(c,BENCH,Rect2(0,0,1600,900))
	for d in [Vector2(9,17),Vector2(4,8)]:
		var shadow:=_layer(c,SATCHEL,Rect2(center+d-Vector2(296,296),Vector2(592,592)),Color("040608a9"))
		shadow.set_meta("bag_shadow",true)
	var bag:=_layer(c,SATCHEL,Rect2(center-Vector2(296,296),Vector2(592,592)))
	var dye:=ShaderMaterial.new()
	dye.shader=FASTENER
	bag.material=dye
	return bag

static func seams(c:Control,center:Vector2,dir:Vector2i)->void:
	c.draw_set_transform(center,Vector2.UP.angle_to(Vector2(dir)))
	# 两侧是缝死的夹层。只有拿起东西时才看见棉线。
	for x in [-150.,150.]:
		c.draw_dashed_line(Vector2(x,-242),Vector2(x,249),Color(SEAM,.62),1.55,6)
	for y in range(-150,151,100):
		c.draw_dashed_line(Vector2(-149,y),Vector2(149,y),Color(SEAM,.26),1.3,5)
	for x in [-50.,50.]:
		c.draw_dashed_line(Vector2(x,-238),Vector2(x,249),Color(SEAM,.26),1.3,5)
	c.draw_set_transform(Vector2.ZERO)

# 图集按实物轮廓取样。外沿的小块空白留给受光和接触影。
const PHOTO=preload("res://art/parcel_family.png")
const GOODS=preload("res://art/parcel_goods.png")
const POCKET=preload("res://ui/charcoal.gd")
const CUTS:={
	"lunch":Rect2(81,180,312,262),"sticks":Rect2(573,5,111,440),
	"tag":Rect2(856,72,338,324),"tide":Rect2(22,555,416,161),
	"lining":Rect2(448,452,357,355),"foam":Rect2(853,457,344,338),
	"base":Rect2(47,842,373,378),"paper":Rect2(449,852,348,354),
	"ticket":Rect2(811,919,410,211)
}
const ICE=Color("d4e3e9")
const EXHIBITS:={"ship":"glass_ship","box":"musicbox"}

static func _piece(c:CanvasItem,texture:Texture2D,source:Rect2,dest:Rect2,dye:=Color.WHITE)->void:
	c.draw_texture_rect_region(texture,Rect2(dest.position+Vector2(2,4),dest.size),source,SHADE)
	c.draw_texture_rect_region(texture,dest,source,dye)

static func _cut(c:CanvasItem,kind:String,dest:Rect2,dye:=Color.WHITE)->void:
	_piece(c,GOODS,CUTS[kind],dest,dye)

const Ink=preload("res://ui/field_ink.gd")
const WORDS:={"ticket":["RETURN","回程票"],"slip":["SEAL","启封条"],"card":["By the pier…","在码头边……"],"map":["Tide Study","潮纹藏品展签"],"tag":["XU","许"]}

# 印字、旋转后的命中与无障碍释读共用同一行。
static func imprint(id:String,at:Vector2,rot:int,unit:float)->Ink:
	var ink:=Ink.new()
	if id not in WORDS or rot&4 or unit<65.: return ink
	var shape:String=Q.GOODS[id][1]
	var width:=Grid.bounds(shape).x*100.
	var middle:=at+Vector2(Grid.bounds(shape,rot))*unit*.5
	var angle:=PI*.5*(rot%4)
	var scale:=Vector2.ONE*unit*.01
	ink.frame=Transform2D(angle,scale,0.,middle-(Vector2(width,100)*.5*scale).rotated(angle))
	var px:=T.px(T.ITEM)
	var face:=T.display()
	var w:=face.get_string_size(WORDS[id][0],0,-1,px).x
	var ink_type:=T.Ink.WARNING if id=="card" else T.Ink.TEXT
	ink.write(Vector2((width-w)*.5,61),WORDS[id][0],WORDS[id][1],px,T.print_ink(ink_type),face)
	return ink

static func _photo(c:CanvasItem,back:bool,detail:bool)->void:
	_cut(c,"paper",Rect2(3,2,194,194),ICE)
	if not back:
		c.draw_texture_rect(PHOTO,Rect2(12,11,176,166),false)
	elif detail:
		var px:=T.px(T.ITEM)
		var ink:=T.print_ink()
		for i in 5:
			var x:=84.+(i-.5)*(px+2) if i<2 else 110.+(i-3)*(px+2)
			var y:=78.-i*2 if i<2 else 131.-(i-2)*2
			c.draw_string(T.ALBUM,Vector2(x-px*.5,y),"新家十六号"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
		c.draw_line(Vector2(110.-px*1.55,143),Vector2(110.+px*1.55,139),Color(ink,.64),1.4,true)

static func _slip(c:Control,id:String,width:float,back:bool,detail:bool)->void:
	var r:=Rect2(3,3,width-6,92)
	_cut(c,"paper" if back else "ticket",r,ICE if id!="card" else Color("e7d4cd"))
	if not detail: return
	if back:
		c.draw_arc(Vector2(width-47,56),23,0,TAU,40,Color(T.print_ink(T.Ink.WARNING),.68),2,true)
		c.draw_line(Vector2(25,62),Vector2(width-49,62),Color(T.print_ink(),.45),1.4,true)
		return

static func _padding(c:Control,id:String)->void:
	var cells:=Grid.cells(Q.GOODS[id][1])
	var rect:Rect2=CUTS[id]
	for cell in cells:
		var corner:=Vector2(cell)*100
		var shape:=Rect2(corner+Vector2(3,2),Vector2(93,92))
		# 连成一整片，切掉接缝上重复的木榫、卷边和缝线，凹角仍能放货。
		var crop:=rect
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
			if not cell+d in cells: continue
			var edge:Side=SIDE_LEFT if d.x<0 else (SIDE_RIGHT if d.x>0 else (SIDE_TOP if d.y<0 else SIDE_BOTTOM))
			crop=crop.grow_side(edge,-40.)
			shape=shape.grow_side(edge,4.)
		c.draw_texture_rect_region(GOODS,shape,crop,Color("d2d8da"))

static func _face(c:Control,id:String,back:bool,detail:bool)->void:
	match id:
		"family": _photo(c,back,detail)
		"lunch":
			_cut(c,"sticks",Rect2(113 if back else 10,3,76,290))
			_cut(c,"lunch",Rect2(3 if back else 102,6,94,86))
		"ticket","card","map","slip": _slip(c,id,200. if id=="ticket" else 300.,back,detail)
		"lining","base","foam": _padding(c,id)
		"tag":
			_cut(c,"tag",Rect2(3,3,94,92))
		"tide": _cut(c,"tide",Rect2(9,2,282,94))
		"ship","box":
			var source:Rect2=POCKET.POCKET_CROPS[EXHIBITS[id]]
			var w:=300. if id=="ship" else 200.
			var dims:=source.size*(94./source.size.y)
			_piece(c,POCKET.POCKET,source,Rect2(Vector2(w,96)*.5-dims*.5,dims),POCKET.stock_tint(EXHIBITS[id]))

static func prop(c:Control,id:String,at:Vector2,rot:int,unit:float)->void:
	var shape:String=Q.GOODS[id][1]
	var size:=Vector2(Grid.bounds(shape))
	var center:=at+Vector2(Grid.bounds(shape,rot))*unit*.5
	var angle:=PI*.5*(rot%4)
	var back:=bool(rot&4)
	if id=="seal":
		Icons.stock(c,"seal",Rect2(center-size*unit*.48,size*unit*.96),Color.WHITE,back,rot%4)
		return
	# 不规则的衬垫必须按格翻转，纸类则画另一面，不能把字反印过来。
	var flip:=back and id in ["lining","base","foam","ship","box","tide"]
	var scale:=Vector2(-1 if flip else 1,1)*unit*.01
	c.draw_set_transform(center-(size*50*scale).rotated(angle),angle,scale)
	_face(c,id,back,unit>=65.)
	c.draw_set_transform(Vector2.ZERO)
	if id in WORDS: imprint(id,at,rot,unit).draw(c)
