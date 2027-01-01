extends RefCounted
## 纸面跟着实物旋转。背面只画已读单据能对上的字。
const T=preload("res://ui/theme.gd")
const SHEET=preload("res://art/freight_slip.png")
const RED_THREAD=preload("res://art/west_lane/red_thread.png")
const INK=Color("302722")
const SEAL=Color("782f22")

static func circles(c:CanvasItem)->void:
	# 末笔被锅盖顶歪。
	for j in 7:
		var xy:=Vector2(814.+(j%2)*24.-1.6*(j/2),453.+(j%2)*2.+(j/2)*23.)
		var path:=PackedVector2Array()
		for n in 23:
			var a:=n*.29-.75
			var r:=7.2+sin(j+n*1.6)*.49
			var mark:=xy+Vector2(cos(a)*r,sin(a)*r*1.18)
			if j==6: mark.x+=smoothstep(16.,22.,float(n))*14.
			path.append(mark)
		c.draw_polyline(path,Color("372517",.82),1.75,true)

static func print_back(c: CanvasItem, r: Rect2) -> void:
	c.draw_texture_rect_region(SHEET,r,Rect2(14,228,1092,728),Color("efece5"))
	# 十一处褪色落款。只留笔迹，不补写姓名。
	var hands:=[
		[2,12,16,6,9,28,7,11,24,5,22,30,13,26,36,8,27,21,43,12,39,29,32,27,56,21],
		[0,19,22,9,14,17,28,23,10,22,18,6,5,34,19,19,31,8,26,27,43,7,30,34,33,20,54,24],
		[2,8,17,3,10,30,13,7,25,9,16,21,27,17,17,31,43,8,36,23,31,13,51,9,41,27,56,25],
		[21,2,7,29,13,10,0,14,19,7,17,24,31,10,25,33,31,17,42,14,34,19,47,27,7,27,62,18],
		[1,8,22,5,10,19,5,13,22,12,26,19,30,4,25,31,2,21,41,18,40,8,27,20,48,26,55,22],
		[2,16,20,9,2,26,18,0,15,25,24,16,27,5,31,16,17,36,33,24,35,11,46,18,34,23,55,23],
		[3,4,0,27,19,8,4,16,18,22,8,28,16,5,29,18,36,6,28,26,48,12,46,32,21,25,56,20],
		[2,5,20,8,1,31,14,17,21,35,9,7,23,3,30,16,43,6,22,18,40,21,32,11,27,32,60,24],
		[15,3,1,28,8,9,21,7,16,22,2,20,25,31,20,14,43,9,35,30,20,21,41,16,38,2,45,26,57,22],
		[7,6,17,12,1,19,19,14,16,29,12,7,25,23,16,23,36,8,19,37,41,15,34,20,45,25,57,22],
		[1,9,15,6,9,15,12,22,7,22,5,8,4,30,20,14,19,24,24,24,24,14,14,16,33,12,46,11,33,22,54,19,52,26,31,26,45,14,44,34,35,29]]
	for i in hands.size():
		var at:=r.position+Vector2(34+99*(i%4)+sin(i*8.)*7,41+78*(i/4)+cos(i*4.)*10)
		c.draw_set_transform(at,-.12+sin(i*2.6)*.19,Vector2(1.+.18*cos(i),1.+.16*sin(i)))
		var stroke:=PackedVector2Array()
		for j in range(0,hands[i].size(),2):
			stroke.append(Vector2(hands[i][j],hands[i][j+1]))
		var ink:=Color(Color("2f3a4a") if i in [1,6,8] else INK,.72+.17*cos(i*8.))
		for j in range(1,stroke.size()):
			var a:=stroke[j-1]
			var b:=stroke[j]
			var before:=stroke[maxi(0,j-2)]
			var after:=stroke[mini(j+1,stroke.size()-1)]
			var swoop:=PackedVector2Array()
			for k in 9:
				swoop.append(a.cubic_interpolate(b,before,after,k/8.))
			c.draw_polyline(swoop,ink,1.48+.64*cos(j+i*3.),true)
		if i==10:
			for b in 2:
				var x:=28+b*14
				c.draw_polyline(PackedVector2Array([Vector2(x,2),Vector2(x+7,5),Vector2(x+12,0)]),ink,1.5,true)
	# 钢印凹边与纸纤维的亮面各走一笔。
	for n in 2:
		var shade:=Color("fff9e79c") if n==0 else Color("645949a4")
		c.draw_set_transform(r.end-Vector2(48+n,44+n),-.12)
		for radius in [32.,28.]:
			c.draw_circle(Vector2.ZERO,radius,shade,false,1.2,true)
		c.draw_string(T.story(),Vector2(-27,5),"晒相台",HORIZONTAL_ALIGNMENT_CENTER,54,15,shade)
	c.draw_set_transform(Vector2.ZERO)

# 证人单也用原件的字框取译文。签名只交给老雷的回答，纸和空白都不接单。
class Witness extends Control:
	const Ink=preload("res://ui/field_ink.gd")
	var ink:=Ink.new()
	var gloss:=preload("res://ui/print_gloss.gd").new()
	var at:Vector2
	var owner_panel
	const PAPER:=Rect2(-238,-181,476,357)
	const TEXT:=[
		["CANTEEN    /    27","旧食堂　第二十七号"],
		["1   CRATE","一只木箱"],
		["Counter fittings + sign","柜架和营业牌"],
		["9   West Lane","西巷九号"]
	]

	func present(p)->void:
		name="CanteenSlip"
		owner_panel=p
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		at=Vector2(1165 if p.get_meta("paper_right",false) else 435,243)
		accessibility_name="旧食堂清运单，签名处空着。"
		size=Vector2(1600,900)
		p.card.add_child(self)
		add_child(gloss)
		visibility_changed.connect(gloss.clear)
		var px:=T.px(T.BODY)
		var face:=T.story()
		ink.at(at,-.05)
		for i in TEXT.size():
			var x:=-face.get_string_size(TEXT[i][0],0,-1,px).x*.5 if i==0 else -186.
			ink.write(Vector2(x,-105 if not i else -46+(i-1)*54),TEXT[i][0],TEXT[i][1],px,SEAL if i==0 else INK,face)

	func _input(event:InputEvent)->void:
		if not is_visible_in_tree() or not can_process(): return
		if not owner_panel._flow or owner_panel._flow.reviewing:
			gloss.clear()
			return
		if event is InputEventMouseMotion:
			gloss.probe(ink,get_global_transform().affine_inverse()*event.position)
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_T,KEY_TAB] and not event.alt_pressed and not event.ctrl_pressed and not event.meta_pressed:
			if not event.echo: gloss.cycle(ink,-1 if event.shift_pressed else 1)
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
			gloss.cycle(ink,1)
			get_viewport().set_input_as_handled()
		elif event.is_pressed(): gloss.clear()
		if gloss.visible: gloss.beside(Rect2(at+PAPER.position,PAPER.size).grow(12))

	func _draw()->void:
		draw_set_transform(at+Vector2(8,12),-.05)
		draw_texture_rect(SHEET,PAPER,false,Color("06080ab0"))
		draw_set_transform(at,-.05)
		draw_texture_rect(SHEET,PAPER,false,Color("e0e0d4"))
		draw_line(Vector2(16,132),Vector2(177,132),Color(INK,.55),1.4)
		ink.draw(self)
