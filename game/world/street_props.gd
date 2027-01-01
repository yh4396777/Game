extends RefCounted
## 可走层的旧用途、活动物和接地痕迹。背板光在这里止住，铁件、绳网和脚底共用灯位。
const Detail=preload("res://raid/streetscape.gd")
const Tools=preload("res://art/apron.png")
const Shore=preload("res://art/foreshore.png")
const Shop=preload("res://art/harbor_furniture.png")
const Iron=preload("res://art/harbor_fittings.png")
const Parts=preload("res://art/harbor_props.png")
const Hide=preload("res://art/wardrobe.png")
const Steel=preload("res://art/below_deck.png")
const Rig=preload("res://world/chain_rig.gd")
const Wheel=preload("res://art/pilot_deck.png")
const Marks=preload("res://world/waymarks.gd")
const Quiet=preload("res://ui/theme.gd")
const INK:=Color("111920")
const EDGE:=Color("68726e")
const METAL:=Color("928371")
const RED:=Color("bc5b39")

static func _post(c:Node2D,x:float,h:float) -> void:
	c.draw_rect(Rect2(x-3,-h,6,h),INK)
	c.draw_rect(Rect2(x-2,-h,1,h),EDGE)
	for y in [7,h-7]:
		c.draw_rect(Rect2(x-5,-y,10,4),Color("393e3e"))
		c.draw_line(Vector2(x-4,-y),Vector2(x+3,-y),METAL,1.)

static func _fabric(c:Node2D,x:float,y:float,w:float,h:float,tint:Color) -> void:
	c.draw_texture_rect_region(Hide,Rect2(x,y,w,h),Rect2(138,324,392,370),tint)
	c.draw_line(Vector2(x,y),Vector2(x+w,y),Color("c0b79d94"),1.)

# Rough foundations, bolted ironwork and lashings bind the instruments to
# the working floor. A fixture may still be seen on the neighbouring deck.
static func _mount(c:Node2D,kind:String,v:int,tint:Color) -> void:
	var iron:=tint*Color("937e67")
	var h:=44+v*3
	if kind=="wind":
		c.draw_texture_rect_region(Shore,Rect2(-41,-45,81,47),Rect2(16,541,608,472),tint)
		for k in 4:
			c.draw_line(Vector2(-6,-62+k*3),Vector2(6,-60+k*3),iron,3.,true)
		return
	if kind=="lamp": h=32
	if kind=="steam": h=26
	if kind=="supply": h=42
	if kind=="sound": h=59
	c.draw_texture_rect_region(Steel,Rect2(-29,-h,58,h+1),Rect2(741+v*97,156,259,153),iron)
	c.draw_rect(Rect2(-29,-h,58,h),Color("100d0c4a"))
	for x in [-29,26]:
		c.draw_rect(Rect2(x,-h,3,h),INK)
		c.draw_line(Vector2(x,-h),Vector2(x,0),iron,1.)
		for y in [-h+5,-6]: c.draw_circle(Vector2(x+1,y),1.2,METAL)
	c.draw_rect(Rect2(-32,-h-3,64,4),INK)
	c.draw_line(Vector2(-31,-h-3),Vector2(31,-h-3),tint*.7,1.4)
	if kind=="sound":
		for row in 5:
			var y:=-44+row*5
			c.draw_rect(Rect2(-17,y,34,3),INK)
			c.draw_line(Vector2(-17,y+3),Vector2(17,y+3),EDGE,1.)
	elif kind in ["glass","lamp"]:
		c.draw_texture_rect_region(Tools,Rect2(-27,-h+1,54,h),Rect2(506,174,390,250),tint)

# 轴合上时，带子从地上收紧。领空后货签垂下来，坏轴只剩断绳。
static func _drive(c:Node2D,row:Dictionary,tint:Color)->void:
	var to_machine:=Vector2(row.axle,-59)
	var live:bool=row.kind=="haul"
	var end:=to_machine if not row.broken else Vector2(row.axle*.31,-2)
	for dy in [0.,8.]:
		var line:=PackedVector2Array()
		for j in 17:
			var t:=j/16.
			var p:=Vector2(0,-55).lerp(end,t)
			var sag:=3. if live else (14. if row.broken else 58.)
			p.y=minf(-2.,p.y+sag*4.*t*(1.-t))-dy
			line.append(p)
		c.draw_polyline(line,INK,5.,true)
		c.draw_polyline(line,(Color("ac9a77") if live else Color("605850"))*tint,1.8,true)
	if not live or row.empty: return
	var side:=-signf(row.axle)
	c.draw_texture_rect(preload("res://art/pilot_hook.png"),Rect2(41*side-14,-91,29,46),false,tint)

static func furnish(c:Node2D,foot:Vector2,row:Dictionary,light,dim:bool,on:bool) -> void:
	if row.kind=="road_cut":
		preload("res://world/service_passage_art.gd").draw(c,foot,row,light,dim)
		return
	var v:int=row.variant
	var w:float=row.width
	var interactive:=Detail.LABEL.has(row.kind)
	var color:Color=light.tint(Color.WHITE,"metal").darkened(.26 if not interactive else .08)
	if dim: color=color.darkened(.32)
	var tint:=color.lerp(Color("82949a"),.22)
	if row.kind!="drain": light.shade(c,foot,w*.83,58,"metal")
	c.draw_set_transform(foot)
	if interactive and row.kind not in ["tally","bell","haul"]:
		_mount(c,row.kind,v,tint)
	match row.kind:
		"haul","idler":
			if row.has("berth"): _drive(c,row,color)
			var source:Rect2=preload("res://raid/salvage.gd").PARTS.winch.src
			var n:int=row.index%Detail.Roads.SPAN
			var sign_x:=1 if row.get("berth",Detail.CABLES.get(n,-1))>n else -1
			if row.has("berth"): sign_x=-signi(int(row.axle))
			var post:=Vector2(43*sign_x,-106)
			_post(c,post.x,114.)
			c.draw_line(Vector2(0,-51),post,INK,4.,true)
			var eye:=post+Vector2(84*sign_x,-34)
			_post(c,eye.x,146.)
			c.draw_line(post,eye,INK,4.,true)
			c.draw_line(post+Vector2(0,-1),eye+Vector2(0,-1),METAL,1.,true)
			c.draw_circle(eye,6.,INK)
			c.draw_arc(eye,5.,0,TAU,20,METAL,2.,true)
			c.draw_circle(post,9.,INK)
			c.draw_arc(post,7.,0,TAU,24,METAL,3.,true)
			c.draw_texture_rect_region(preload("res://art/harbor_salvage.png"),Rect2(-52,-90,104,91),source,color)
			if row.kind=="haul":
				var empty:bool=row.get("empty",false)
				var slip:=Vector2(31*sign_x,-43 if empty else -60)
				c.draw_line(post,slip,METAL,1.)
				c.draw_texture_rect(preload("res://art/freight_slip.png"),Rect2(slip-Vector2(15,10),Vector2(30,21)),false,Color("aba9a3") if empty else Color("e6ebeb"))
				for i in 3: c.draw_line(slip+Vector2(-9,-4+4*i),slip+Vector2(7-i*2,-4+4*i),INK,1.)
				if empty: c.draw_line(slip+Vector2(-15,9),slip+Vector2(14,-10),RED,3.,true)
				c.draw_circle(post,3.6,Color("bad3c6") if row.active else RED)
		"drain":
			c.draw_texture_rect_region(Steel,Rect2(-47,1,94,9),Rect2(820,134,288,58),Color("5e645f"))
			for x in range(-39,43,9): c.draw_line(Vector2(x,3),Vector2(x-3,8),INK,2.)
		"rack","chain","net":
			c.draw_texture_rect_region(Tools,Rect2(-w*.52,-49,w*.82,50),Rect2(518,153,491,331),tint)
			if row.kind!="rack":
				var h:int=104+v*6
				for x in [-w*.39,w*.39]: _post(c,x,h)
				c.draw_texture_rect_region(Tools,Rect2(-w*.48,-h,w*.96,h*.79),Rect2(1017,534,498,473),color)
				if row.kind=="net":
					c.draw_texture_rect_region(Shore,Rect2(2,-85,37,75),Rect2(682,463,324,553),color)
		"lathe","loom":
			# 只取第二排车床和旧机件。上一排摊位的桌沿会在机器顶上留下一道悬边。
			var src:=Rect2(7,352,488,321) if row.kind=="lathe" else Rect2(518,377,501,281)
			var height:=w*src.size.y/src.size.x
			c.draw_texture_rect_region(Iron,Rect2(-w*.5,1.-height,w,height),src,color)
			if row.kind=="loom": _fabric(c,-17.,-42.,32.,38.,Color("8cafbd")*tint)
		"trolley":
			for x in [-w*.33,w*.33]:
				c.draw_circle(Vector2(x,-8),9.,INK)
				c.draw_arc(Vector2(x,-8),6.,0,TAU,12,EDGE,1.7)
			c.draw_texture_rect_region(Tools,Rect2(-w*.5,-57,w,45),Rect2(1010,198,494,244),color)
			c.draw_line(Vector2(w*.4,-13),Vector2(w*.52,-59),INK,4.,true)
			c.draw_line(Vector2(w*.52,-59),Vector2(w*.61,-59),METAL,3.)
		"bench","mending","garden":
			c.draw_texture_rect_region(Tools,Rect2(-w*.46,-82,w*.92,84),Rect2(19,42,461,430),color)
			if row.kind=="garden": c.draw_texture_rect_region(Shop,Rect2(13,-78,69,78),Rect2(1082,326,393,355),tint)
			if row.kind=="mending": _fabric(c,-5,-45,32,35,tint*Color("ce9e85"))
		"line":
			var h:=113+v*7
			for x in [-w*.54,w*.54]: _post(c,x,h)
			c.draw_line(Vector2(-w*.54,5-h),Vector2(w*.54,5-h),INK,2.)
			for j in 3:
				_fabric(c,-w*.46+j*w*.31,6-h,w*.26,22+(j+v)%3*12,tint*[Color("9fb8c6"),Color("c48b78"),Color("ddd1af")][(j+v)%3])
		"bell":
			_post(c,-21.,119.)
			c.draw_line(Vector2(-24,-117),Vector2(24,-117),INK,6.)
			c.draw_line(Vector2(-21,-97),Vector2(-3,-117),METAL,3.)
			if not row.get("rig",false): Rig.bell(c,foot)
		"steam":
			if row.has("toward"): Rig.inlet(c,row.toward,row.active)
			c.draw_texture_rect_region(Steel,Rect2(-30,-22,60,23),Rect2(820,134,288,58),color)
			c.draw_polyline(PackedVector2Array([Vector2(0,-2),Vector2(0,-84),Vector2(24,-84)]),INK,16.)
			c.draw_polyline(PackedVector2Array([Vector2(-2,-2),Vector2(-2,-86),Vector2(24,-86)]),EDGE,6.)
			for h in [-12,-63]: c.draw_rect(Rect2(-11,h,22,5),METAL)
			c.draw_set_transform(foot+Vector2(0,-48),1.38 if row.active else -.24)
			c.draw_texture_rect_region(Wheel,Rect2(-23,-23,47,48),Rect2(166,1,490,503),Color("130b09d8"))
			c.draw_texture_rect_region(Wheel,Rect2(-24,-25,47,48),Rect2(166,1,490,503),Color("e9c8a5"))
			c.draw_arc(Vector2.ZERO,20.,-.98,-.41,12,RED,3.2,true)
			c.draw_arc(Vector2.ZERO,19.,-.98,-.83,4,IVORY,2.,true)
		"boiler","supply":
			var box:bool=row.kind=="supply"
			_post(c,-17.,105.)
			_post(c,17.,105.)
			c.draw_texture_rect_region(Steel,Rect2(-33,-99,66,84),Rect2(527,13,487,235),color)
			if box:
				c.draw_rect(Rect2(-18,-77,36,43),INK)
				for x in [-11,11]:
					c.draw_line(Vector2(x,-72),Vector2(x,-40),EDGE,3)
				var y:=-69 if row.active else -43
				c.draw_rect(Rect2(-15,y-4,30,8),RED)
				c.draw_line(Vector2(-14,y-4),Vector2(14,y-4),Color("e4bb89"),1.5)
				for x in [-8,8]: c.draw_circle(Vector2(x,-87),3.,Color("b1ffe1") if row.active else Color("ef863d"))
			else:
				for x in [-18,18]:
					c.draw_circle(Vector2(x,-60),13.,INK)
					c.draw_arc(Vector2(x,-60),11,0.,TAU,24,METAL,2.)
					c.draw_line(Vector2(x,-60),Vector2(x-4,-68),EDGE,2.)
		"tally":
			c.draw_texture_rect_region(Parts,Rect2(-42,-68,84,69),Rect2(5,69,414,336),tint)
			c.draw_rect(Rect2(-17,-46,32,8),Color("bbab83"))
			for j in 3: c.draw_line(Vector2(-14,-44+j*2),Vector2(10,-44+j*2),Color("514c3c"),.7)
		"lamp":
			# 铜座落在托盘上。拉链从灯罩右沿的铜眼穿出，开关绳不穿底座。
			_post(c,0.,59.)
			c.draw_rect(Rect2(-14,-60,28,3),INK)
			c.draw_line(Vector2(-14,-60),Vector2(14,-60),METAL,1.)
			c.draw_texture_rect_region(Parts,Rect2(-21,-111,42,52),Rect2(897,422,296,370),color if on else color.darkened(.55))
			var eye:=Vector2(16,-88)
			var pull:=Vector2(16,-46)
			c.draw_circle(eye,1.5,METAL)
			c.draw_line(eye,pull,METAL,1.)
			c.draw_circle(pull,3.,RED)
			if on: Marks._glow(c,Vector2(0,-88),Vector2(89,122),Color("f6ae7188"))
		"sound","glass":
			var base:=-(62 if row.kind=="sound" else 47+v*3)
			for dx in [-15.,15.]:
				c.draw_line(Vector2(dx,base),Vector2(0,-79),INK,7.,true)
				c.draw_line(Vector2(dx,base),Vector2(0,-79),METAL,1.,true)
			c.draw_circle(Vector2(0,-77),9.,INK)
			c.draw_arc(Vector2(0,-77),7.,0.,TAU,20,METAL,1.7,true)
			c.draw_texture_rect_region(Steel,Rect2(-28,-91,56,17),Rect2(81,13,188,43),color)
			for x in [-16,12]:
				c.draw_rect(Rect2(x,-93,4,21),Color("443929"))
				c.draw_line(Vector2(x,-92),Vector2(x,-74),METAL,1.6)
			c.draw_line(Vector2(-28,-91),Vector2(28,-91),METAL,1.)
			if row.kind=="glass":
				c.draw_circle(Vector2(23,-82),11,INK)
				c.draw_arc(Vector2(23,-82),10.,0.,TAU,32,METAL,2.,true)
				c.draw_circle(Vector2(23,-82),7,Color("406777"))
				c.draw_arc(Vector2(23,-82),6,3.4,4.9,8,IVORY,1.6)
			else:
				c.draw_colored_polygon([Vector2(-16,-87),Vector2(-37,-103),Vector2(-37,-66),Vector2(-16,-77)],METAL)
				c.draw_colored_polygon([Vector2(-16,-81),Vector2(-37,-83),Vector2(-37,-66),Vector2(-16,-77)],Color("402b24"))
				c.draw_line(Vector2(-16,-84),Vector2(-37,-95),IVORY,1.,true)
				c.draw_rect(Rect2(-40,-104,5,39),INK)
		"wind":
			_post(c,0.,124.)
	c.draw_set_transform(Vector2.ZERO)

const IVORY:=Color("e3dab8")
static func streamer(c:Node2D,p:Vector2,age:float,wind:float,rain:float) -> void:
	var line:=PackedVector2Array()
	var wave:=0. if Quiet.reduced else age
	var side:=1. if wind>0. else -1.
	for i in 10:
		var u:=i/9.
		var pt:=p+Vector2(side*(11+minf(1.,absf(wind))*58.)*u,(-115.+(18.+rain*13.)*u)+sin(wave*4.-u*4.)*u*6.)
		if i: c.draw_line(line[-1],pt,RED if i%4>=2 else IVORY,12.-5.*u,true)
		line.append(pt)
