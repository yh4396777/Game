extends RefCounted
## 旧图纸边。图签和夹子共用实际控件的局部坐标，不盖住图里的铅笔字。
const T = preload("res://ui/theme.gd")
const NAMES := {"yard":"西巷","wharf":"潮图","mill":"天车","rail":"车票","hill":"银厦","mast":"北岸"}
const INK := Color("233b38")
const RED := Color("892f20")
const CLIP_TEXT_X:=93.
const TAB_TEXT_X:=44.
const TAB_WIRE_X:=148.
const TAB_WIRE_SCALE:=.54

static func tab(b:Button,i:int,motif:String,keys:bool) -> void:
	var active:bool=b.get_meta("current")
	var focus:=b.has_focus() or b.is_hovered()
	var out:=13. if active else (7. if focus else 0.)
	if b.button_pressed: out-=4.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(motif)
	b.draw_set_transform(Vector2(out,2. if b.button_pressed else 0.),rng.randf_range(-.047,.047))
	var shape:=PackedVector2Array([Vector2(-32,5)])
	for x in range(-26,109,5):
		shape.append(Vector2(x,5+rng.randf_range(-2.,1.)))
	shape.append_array(PackedVector2Array([Vector2(121,4),Vector2(137,21),Vector2(135,45),Vector2(137,49),Vector2(133,66)]))
	for x in range(130,-30,-5):
		shape.append(Vector2(x,66+rng.randf_range(-1.,2.)))
	b.draw_colored_polygon(Transform2D(0.,Vector2(4,6))*shape,Color("0e0b0a99"))
	var stock:=Color("d7c9ab").lerp(Color("c0c9bc"),rng.randf())
	b.draw_colored_polygon(shape,stock.lightened(.14) if active or focus else stock.darkened(.1))
	b.draw_polyline(shape,Color("53433177"),1.,true)
	for n in 175:
		var a:=Vector2(rng.randf_range(10,131),rng.randf_range(9,63))
		b.draw_line(a,a+Vector2(rng.randf_range(.8,5.),.3),Color("3f31151c") if n%2 else Color("fff6cf33"),1.)
	b.draw_colored_polygon(PackedVector2Array([Vector2(121,4),Vector2(118,23),Vector2(137,21)]),Color("80614699"))
	b.draw_line(Vector2(119,22),Vector2(136,20),Color("fff4ca99"),1.4,true)
	var title:String=NAMES.get(motif,"旧图")
	if keys: b.draw_string(T.story(),Vector2(22,44),str(i+1),0,20,T.px(T.LINE_ITEM),INK)
	var x:=TAB_TEXT_X if keys else 36.
	b.draw_string(T.story(),Vector2(x,44),title,0,72,T.px(T.LINE_ITEM),RED if active else INK)
	if active:
		var half_width:=T.story().get_string_size(title,0,-1,T.px(T.LINE_ITEM)).x*.5
		var ring:=PackedVector2Array()
		for n in 44:
			ring.append(Vector2(x+half_width,35)+Vector2.from_angle(-.31+n*.15)*Vector2(half_width+4,25))
		b.draw_polyline(ring,RED,1.8,true)
	if focus:
		b.draw_line(Vector2(30,56),Vector2(103,55),INK,2.2,true)
	if b.get_meta("marked") and not active:
		_wire(b,Vector2(TAB_WIRE_X,30),PI*.50,TAB_WIRE_SCALE,false)

static func clip(b:Button,keys:bool) -> void:
	var attached:bool=b.get_meta("marked")
	var focus:=b.has_focus() or b.is_hovered()
	var tip:=Vector2(37,-27) if attached else Vector2(12,58)
	if b.button_pressed: tip+=Vector2(4,5)
	elif focus: tip.y-=3.
	_wire(b,tip,-.21 if attached else -1.23,1.,b.get_meta("distant"))
	b.draw_set_transform(Vector2.ZERO)
	var label:=clip_label(b,keys)
	b.draw_string(T.story(),Vector2(CLIP_TEXT_X,51),label,0,b.size.x-CLIP_TEXT_X,T.px(T.LINE_ITEM),RED if attached or focus else INK)
	if focus:
		var w:=T.story().get_string_size(label,0,-1,T.px(T.LINE_ITEM)).x
		b.draw_line(Vector2(CLIP_TEXT_X,61),Vector2(CLIP_TEXT_X+w,60),RED,1.7,true)

static func clip_label(b:Button,keys:bool)->String:
	return ("C  " if keys else "")+b.accessibility_name

# 一条弯折铁丝。锈边、受光和投影分开画，挪到别页时原处只留压痕。
static func _wire(b:Button,at:Vector2,angle:float,k:float,imprint:bool) -> void:
	b.draw_set_transform(at,angle,Vector2(k,k))
	var wire:=PackedVector2Array([Vector2(1,45),Vector2(1,14)])
	for j in 18:
		var a:=PI+PI*j/17.
		wire.append(Vector2(13,14)+Vector2.from_angle(a)*12.)
	for j in 18:
		var a:=PI*j/17.
		wire.append(Vector2(16,60)+Vector2.from_angle(a)*9.)
	for j in 15:
		var a:=PI+PI*j/14.
		wire.append(Vector2(13,21)+Vector2.from_angle(a)*6.)
	wire.append(Vector2(19,53))
	if imprint:
		b.draw_polyline(wire,Color("563c297f"),1.6,true)
		return
	b.draw_polyline(Transform2D(0.,Vector2(2,3))*wire,Color("412d2099"),5.5,true)
	b.draw_polyline(wire,Color("412a1d"),5.,true)
	b.draw_polyline(wire,Color("a6774d"),3.,true)
	b.draw_polyline(Transform2D(0.,Vector2(-.7,-.8))*wire,Color("ffdeb4"),1.25,true)
