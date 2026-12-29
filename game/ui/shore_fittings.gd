extends RefCounted
## 钟、阀和表都是留在街上的设施。读过的分支只改变眼前的零件。
const T = preload("res://ui/theme.gd")
const Iron = preload("res://ui/ironwork.gd")
const ART = preload("res://art/shore_fittings.png")
const ID := ["story_gauge","story_float","story_tap","story_cat","story_shift_bell"]
const GAUGE := Rect2(65,18,384,477)
const BALL := Rect2(39,515,469,483)
const TAP := Rect2(526,41,465,391)
const BOWL := Rect2(1039,83,459,345)
const BELL := Rect2(587,500,353,493)
const SWITCH := Rect2(1061,505,443,482)
var id:String
var seen:bool

func _init(subject:String,read:Dictionary) -> void:
	id=subject
	seen=read.has(subject.trim_prefix("story_"))

static func _object(c:CanvasItem,src:Rect2,at:Vector2,tint:=Color.WHITE) -> void:
	c.draw_texture_rect_region(ART,Rect2(at+Vector2(7,12),src.size),src,Color("030507a8"))
	c.draw_texture_rect_region(ART,Rect2(at+Vector2(3,5),src.size),src,Color("04060a84"))
	c.draw_texture_rect_region(ART,Rect2(at,src.size),src,tint)

func draw(c:CanvasItem,phase:float) -> void:
	var rest:=1.-phase
	var sway:=cos(phase*TAU*1.2)*rest
	match id:
		"story_gauge":
			c.draw_set_transform(Vector2(324,476))
			_object(c,GAUGE,Vector2(-191,-189))
			c.draw_string(T.display(),Vector2(-65,72),"PRESSURE",HORIZONTAL_ALIGNMENT_LEFT,-1,21,T.PEN)
			c.draw_string(T.story(),Vector2(-16,98),"bar",HORIZONTAL_ALIGNMENT_LEFT,-1,18,T.PEN)
			for i in 5:
				var point:=Vector2.from_angle(PI+i*PI/4.)*76.+Vector2(-5,12)
				c.draw_string(T.story(),point,str(i),HORIZONTAL_ALIGNMENT_LEFT,-1,20,T.PEN)
			# 轴心正压住刻度盘铆钉。跳针在松手后归静，减弱动效时只画终态。
			c.draw_set_transform(Vector2(324,476),.45-.5*rest*cos(phase*TAU*2.35))
			c.draw_line(Vector2(2,34),Vector2(2,-110),Color("22160775"),5,true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-5,32),Vector2(0,-116),Vector2(5,32)]),Color("692620"))
			c.draw_circle(Vector2.ZERO,10,Color("311f19"))
			c.draw_circle(Vector2(-1,-2),6,Color("977955"))
			c.draw_line(Vector2(-4,-5),Vector2(2,1),Color("292323"),2,true)
		"story_float":
			var at:=Vector2(289,333+59*rest if seen else 398)
			c.draw_set_transform(at,.12*sway if seen else 0.,Vector2.ONE*.88)
			_object(c,BALL,Vector2(-205,-6),Color.WHITE if seen else Color("747777"))
			if seen:
				var anchor:=at+Vector2(159,149).rotated(.12*sway)
				c.draw_set_transform(anchor,-.27+.12*sway)
				c.draw_string(T.display(),Vector2(-28,63),"ICE",HORIZONTAL_ALIGNMENT_LEFT,-1,17,T.PEN)
				c.draw_string(T.display(),Vector2(-34,88),"SHED",HORIZONTAL_ALIGNMENT_LEFT,-1,17,T.PEN)
		"story_tap":
			c.draw_set_transform(Vector2(102,278),0.,Vector2.ONE*.66)
			_object(c,TAP,Vector2.ZERO)
			var bowl:=Vector2(367,645+19*rest)
			c.draw_set_transform(bowl,.07*sway if seen else PI,Vector2.ONE*.74)
			_object(c,BOWL,-BOWL.size*.5)
			if seen: _stream(c,phase,bowl.y-73)
		"story_cat":
			c.draw_set_transform(Vector2(329,261),.13*sway)
			_object(c,BELL,Vector2(-176,-32))
			_marks(c)
			if seen:
				c.draw_line(Vector2(0,370),Vector2(0,435),Color("181410"),13,true)
				c.draw_line(Vector2(-3,371),Vector2(-3,435),Color("80583b"),5,true)
				c.draw_circle(Vector2(3,443),28,Color("131315ab"))
				Iron.disc(c,Vector2(0,440),26,Color("e6c099"))
				for y in [432,445]:
					for x in [-12,-4,5,12]: c.draw_line(Vector2(x,y),Vector2(x+1,y+4),Color("27180d"),2,true)
		"story_shift_bell":
			var at:=Vector2(126,301)
			c.draw_set_transform(at,0.,Vector2.ONE*.9)
			_object(c,SWITCH,Vector2.ZERO)
			c.draw_set_transform(at+Vector2(138,313),.017)
			c.draw_string(T.display(),Vector2(-62,9),"BELL TEST",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("2d201a"))
			if seen:
				var push:=sin(PI*phase)
				c.draw_set_transform(at+Vector2(132,173))
				c.draw_arc(Vector2(0,0),65.,2.,5.,42,Color("f3c4a2",.3*push),4,true)
			else:
				c.draw_set_transform(Vector2.ZERO)
				c.draw_line(Vector2(203,419),Vector2(322,526),Color("190d0a"),6,true)
				c.draw_line(Vector2(204,416),Vector2(322,524),Color("b9966b"),3,true)
				Iron.disc(c,Vector2(276,482),35,Color("99abba"))
				c.draw_string(T.display(),Vector2(256,480),"LONG",HORIZONTAL_ALIGNMENT_LEFT,-1,13,T.PAPER)
				c.draw_string(T.display(),Vector2(251,496),"NIGHT",HORIZONTAL_ALIGNMENT_LEFT,-1,13,T.PAPER)
	c.draw_set_transform(Vector2.ZERO)

static func _stream(c:CanvasItem,phase:float,level:float) -> void:
	c.draw_set_transform(Vector2.ZERO)
	var fall:=clampf(phase*2.,0.,1.)
	if fall==0.: return
	var bottom:=lerpf(526.,level,fall)
	c.draw_colored_polygon(PackedVector2Array([Vector2(355,526),Vector2(378,524),Vector2(375,bottom),Vector2(362,bottom)]),Color("618eaa99"))
	for i in 5:
		var start:=Vector2(355+i*5,526)
		var end:=Vector2(361+i*3.5,bottom)
		var mid:=start.lerp(end,.52)+Vector2(sin(phase*21.+i*3.)*1.6,0)
		c.draw_polyline(PackedVector2Array([start,mid,end]),Color("d0ebe4cb") if i%2==0 else Color("364f5baa"),2.4,true)
	if fall<1.: return
	c.draw_set_transform(Vector2(368,level),0.,Vector2(1.,.23))
	for i in 3:
		c.draw_arc(Vector2.ZERO,12+i*13,0.,TAU,38,Color("46717fab"),3.,true)
		c.draw_arc(Vector2(2,2),12+i*13,.6,PI,22,Color("e2f8f7ce"),2.,true)

# 铃腰的锚、电车、吊钩与灯塔随铃身摆动。浅色的凿口在暗线下沿。
static func _marks(c:CanvasItem) -> void:
	for edge in [1,0]:
		var ink:=Color("e2c986ab") if edge else Color("30251c")
		var anchor:=Vector2(-80,340+edge*2)
		c.draw_circle(anchor+Vector2(0,-10),4,ink,false,2.5,true)
		c.draw_line(anchor+Vector2(0,-6),anchor+Vector2(0,12),ink,3.,true)
		c.draw_line(anchor+Vector2(-7,-3),anchor+Vector2(7,-3),ink,2.5,true)
		c.draw_arc(anchor,13,.2,PI-.2,20,ink,3.,true)
		var tram:=Vector2(-28,328+edge*2)
		c.draw_rect(Rect2(tram,Vector2(24,16)),ink,false,2.5,true)
		c.draw_polyline(PackedVector2Array([tram+Vector2(5,-5),tram+Vector2(13,0),tram+Vector2(19,-6)]),ink,2.,true)
		c.draw_line(tram+Vector2(12,0),tram+Vector2(12,16),ink,2.,true)
		for x in [4,20]: c.draw_circle(tram+Vector2(x,19),2.5,ink)
		var hook:=Vector2(37,342+edge*2)
		c.draw_arc(hook,8,-.15,PI+.5,22,ink,3.,true)
		c.draw_polyline(PackedVector2Array([hook+Vector2(-7,-4),hook+Vector2(-1,-8),hook+Vector2(0,-13)]),ink,3.,true)
		c.draw_line(hook+Vector2(-7,-13),hook+Vector2(7,-13),ink,4.,true)
		var tower:=Vector2(89,344+edge*2)
		c.draw_polyline(PackedVector2Array([tower+Vector2(-6,11),tower+Vector2(-3,-6),tower+Vector2(3,-6),tower+Vector2(6,11)]),ink,2.5,true)
		c.draw_circle(tower+Vector2(0,-10),2.5,ink)
		for side in [-1,1]: c.draw_line(tower+Vector2(side*6,-9),tower+Vector2(side*12,-12),ink,2.5,true)
