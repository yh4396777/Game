extends RefCounted
## 两件随身物。热区独立于绘制范围，轮廓以布边、铜扣和听筒区分。
const T = preload("res://ui/theme.gd")
const PHONE = preload("res://art/mobile.png")
const PORT = preload("res://art/far.png")

static func draw(b:Button,kind:String,hot:bool,unread:=false) -> void:
	var tint:=Color.WHITE if hot else Color("d4cfc3")
	if b.button_pressed: tint=tint.darkened(.21)
	var at:=b.size*.5
	T.shade(b,Rect2(at-Vector2(64,47),Vector2(128,94)),Vector2(.5,.54),.96 if T.deep else .8)
	b.draw_set_transform(at,-.105 if kind=="mobile" else .062,Vector2.ONE*(1.15 if T.large else 1.))
	if kind=="mobile":
		_mobile(b,tint,unread)
	else:
		_satchel(b,tint)
	b.draw_set_transform(Vector2.ZERO,0)

static func _mobile(b:Button,t:Color,unread:bool) -> void:
	# 保留大屏机壳，在随身尺寸下单独刻出听筒、三个按键和玻璃边缘。
	var glass:=Rect2(-13,-21,25,38)
	b.draw_rect(glass.grow(2),Color("0a1417"))
	b.draw_texture_rect(PHONE,Rect2(-19,-31,38,62),false,t*1.48)
	b.draw_texture_rect_region(PORT,glass,Rect2(364,0,526,800),t)
	b.draw_rect(glass,Color("d4d0b9ee" if unread else "d4d0b9ae")*t)
	b.draw_line(Vector2(-13,-21),Vector2(12,-21),Color("e0dccb")*t,1.2,true)
	for i in 3:
		b.draw_rect(Rect2(-11+3*i,-17-i*1.5,1.8,2+i*1.5),T.PEN*t)
	b.draw_line(Vector2(-6,-26),Vector2(5,-26),Color("b7c1b8")*t,3.6,true)
	b.draw_line(Vector2(-6,-26.4),Vector2(5,-26.4),Color("070c10"),1.9,true)
	for x in [-7,-1,5]:
		b.draw_rect(Rect2(x-2,21,5,5),Color("101519"))
		b.draw_rect(Rect2(x-1.5,21.5,4,3),Color("e3ba77" if x==-1 else "a8b5b6")*t)
	if not unread: return
	b.draw_rect(Rect2(-11,-8,21,15),T.PEN)
	b.draw_rect(Rect2(-9,-6,17,11),Color("fff4cf")*t)
	b.draw_polyline([Vector2(-9,-6),Vector2(-.5,1),Vector2(8,-6)],T.PEN,2.,true)
	b.draw_circle(Vector2(-.5,1),2.7,T.RED*t,true,-1,true)

static func _satchel(b:Button,t:Color) -> void:
	var leather:=preload("res://art/wardrobe.png")
	b.draw_arc(Vector2(-2,-9),13,PI,TAU,16,Color("724f37")*t,4,true)
	b.draw_arc(Vector2(-2,-9),15,PI,1.91*PI,16,Color("c19b68")*t,1.3,true)
	b.draw_texture_rect_region(leather,Rect2(-26,-16,52,40),Rect2(628,628,626,626),t*1.34)
	b.draw_line(Vector2(-5,1),Vector2(1,1),Color("f2cb89")*t,1.3,true)
