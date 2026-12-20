extends RefCounted
## 两件随身物。热区独立于绘制范围，轮廓以布边、铜扣和听筒区分。
const T = preload("res://ui/theme.gd")
const PHONE = preload("res://art/mobile.png")
const PORT = preload("res://art/far.png")

static func draw(b:Button,kind:String,hot:bool) -> void:
	var tint:=Color.WHITE if hot else Color("d4cfc3")
	if b.button_pressed: tint=tint.darkened(.21)
	var at:=b.size*.5
	T.shade(b,Rect2(at-Vector2(64,47),Vector2(128,94)),Vector2(.5,.54),.96 if T.deep else .8)
	b.draw_set_transform(at,-.105 if kind=="mobile" else .062,Vector2.ONE*(1.15 if T.large else 1.))
	if kind=="mobile":
		b.draw_texture_rect(PHONE,Rect2(-21,-29,42,58),false,tint)
		b.draw_texture_rect(PORT,Rect2(-16,-22,32,40),false,Color("c6dde0")*tint)
		b.draw_line(Vector2(-14,-19),Vector2(-4,-19),Color("eddeb9")*tint,1.6,true)
		b.draw_line(Vector2(-14,-15),Vector2(-8,-15),Color("f2ecd4")*tint,1.3,true)
		b.draw_line(Vector2(-17,-24),Vector2(-16,16),Color("ead4a3")*tint,1.,true)
	else:
		_satchel(b,tint)
	b.draw_set_transform(Vector2.ZERO,0)

static func _satchel(b:Button,t:Color) -> void:
	var leather:=preload("res://art/wardrobe.png")
	b.draw_arc(Vector2(-2,-9),13,PI,TAU,16,Color("724f37")*t,4,true)
	b.draw_arc(Vector2(-2,-9),15,PI,1.91*PI,16,Color("c19b68")*t,1.3,true)
	b.draw_texture_rect_region(leather,Rect2(-26,-16,52,40),Rect2(628,628,626,626),t*1.34)
	b.draw_line(Vector2(-5,1),Vector2(1,1),Color("f2cb89")*t,1.3,true)
