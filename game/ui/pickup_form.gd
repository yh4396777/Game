extends RefCounted
## 槐树街的退件。片头与床头用同一份笔迹和印章。
const T=preload("res://ui/theme.gd")
const CLIPPING=preload("res://art/freight_slip.png")
const ROOM=preload("res://art/pickup/receipt.png")

const NUMBER:="573-0914"
const ADDRESS:="9 Locust St."
const SURNAMES:=["Qiao","Feng","Lin","He","Zeng","Qian","Xie","Tang","Fu","Shao","Bai","Ding"]
const CHINESE:="乔冯林何曾钱谢唐傅邵白丁"
const FRONT:="雾港失散人口查询处，第三次退件。申请人维克·雷恩。原电话 "+NUMBER+"，已停用。被寻人，妈。请填全名。"
const REVERSE:="纸背的姓全被划掉了。雾港旧城房产拍卖，槐树街九号，楼下店铺，楼上住宅。公用电话 "+NUMBER+"。"

static func draw_sheet(c:CanvasItem,front:bool,rect:Rect2,large:bool,deep:bool,translated:=false)->void:
	var region:=Rect2(169 if front else 937,373,413,272)
	c.draw_texture_rect_region(ROOM,rect,region,Color("d4d6d6"))
	var zoom:=rect.size/Vector2(826,544)
	_ink(c,front,rect.position+Vector2(42,35)*zoom,zoom,large,deep,translated)

static func print_on(c:CanvasItem,front:bool,foot:Vector2,zoom:Vector2,large:bool,deep:bool)->void:
	_ink(c,front,foot,zoom,large,deep,false)

# 横向压窄时，印章和剪报的倾斜也一同压窄。
static func _ink(c:CanvasItem,front:bool,foot:Vector2,zoom:Vector2,large:bool,deep:bool,translated:bool)->void:
	var page:=Transform2D(0.,zoom,0.,foot)
	var ink:=Color("101316" if deep else "25231f")
	var rust:=Color("611609" if deep else "842a1a")
	if front: _return_notice(c,page,large,translated,ink,rust)
	else: _clipping(c,page,large,translated,ink,rust)
	c.draw_set_transform(Vector2.ZERO)

static func _return_notice(c:CanvasItem,page:Transform2D,large:bool,cn:bool,ink:Color,rust:Color)->void:
	var font:=T.story()
	var label:=35 if large else 30
	var body:=46 if large else 40
	var title:=49 if large else 44
	var line:=Color(ink,.53)
	c.draw_set_transform_matrix(page)
	c.draw_string(T.display(),Vector2(14,43),"雾港" if cn else "FOG HARBOR",0,-1,title,ink)
	c.draw_string(font,Vector2(16,87),"失散人口查询处" if cn else "Missing Persons Office",0,-1,label,ink)
	c.draw_line(Vector2(13,103),Vector2(722,103),line,2.4,true)
	c.draw_line(Vector2(13,109),Vector2(722,109),line,1.1,true)
	var labels:=["申请人","原电话","被寻人"] if cn else ["Applicant","Old phone","Missing"]
	for i in 3:
		var y:=173.+91.*i
		c.draw_string(font,Vector2(17,y),labels[i],0,-1,label,ink)
		c.draw_line(Vector2(218,y+12),Vector2(712,y+12),line,1.4,true)
	c.draw_string(font,Vector2(247,172),"Vic Rane",0,-1,body,ink)
	if cn: c.draw_string(font,Vector2(498,171),"维克·雷恩",0,-1,label,ink)
	c.draw_string(T.display(),Vector2(244,265),NUMBER,0,-1,title+2,ink)
	c.draw_string(font,Vector2(522,263),"已停用" if cn else "Inactive",0,-1,label,ink)
	c.draw_set_transform_matrix(page*Transform2D(-.082,Vector2(587,46)))
	c.draw_rect(Rect2(-126,-43,252,86),Color(rust,.91),false,3.5,true)
	c.draw_rect(Rect2(-119,-36,238,72),Color(rust,.72),false,1.4,true)
	if cn:
		c.draw_string(T.display(),Vector2(-114,14),"第三次退件",1,228,label+4,rust)
	else:
		c.draw_string(T.display(),Vector2(-114,-3),"RETURNED",1,228,label,rust)
		c.draw_string(font,Vector2(-115,28),"3rd notice",1,230,label-5,rust)
	c.draw_set_transform_matrix(page*Transform2D(-.043,Vector2(331,338)))
	c.draw_string(T.display(),Vector2(-102,19),"MOM",1,204,title+8,ink)
	if cn: c.draw_string(font,Vector2(139,21),"妈",0,-1,body,ink)
	# 字被圈了两笔，红铅笔沿纸纹有细微断续。
	var circle:=PackedVector2Array()
	for j in 43:
		var a:=-.25+j*.161
		circle.append(Vector2(99.*cos(a)+sin(3.*a)*3.,46.*sin(a)-cos(5.*a)*1.32))
	c.draw_polyline(circle,rust,2.9,true)
	c.draw_polyline(circle.slice(29,40),Color(rust,.56),4.8,true)
	c.draw_set_transform_matrix(page*Transform2D(-.035,Vector2(301,441)))
	c.draw_string(font,Vector2.ZERO,"请填被寻人的全名。" if cn else "Full name required.",0,-1,label+2,rust)

static func _clipping(c:CanvasItem,page:Transform2D,large:bool,cn:bool,ink:Color,rust:Color)->void:
	var font:=T.story()
	var label:=35 if large else 30
	var title:=43 if large else 38
	for i in SURNAMES.size():
		var x:=62.+i%6*122.+3.*sin(i*1.7)
		var y:=38.+floorf(i/6.)*70.+5.*cos(i*1.9)
		c.draw_set_transform_matrix(page*Transform2D(.083*sin(i*1.45)-.037,Vector2(x,y)))
		var word:String=CHINESE[i] if cn else SURNAMES[i]
		c.draw_string(font,Vector2(-60,16),word,1,120,label,Color(ink,.92))
		var half:=font.get_string_size(word,0,-1,label).x*.5+6.
		c.draw_line(Vector2(-half,14),Vector2(half,-14+sin(i*1.34)*8.),ink,2.5,true)
		if i%3==0: c.draw_line(Vector2(-half,-6),Vector2(half,9),ink,1.62,true)
	var paper:=Rect2(-365,-140,730,280)
	var clip:=Rect2(11,379,1088,640)
	var pin:=Vector2(368,305)
	c.draw_set_transform_matrix(page*Transform2D(-.036,pin+Vector2(3,7)))
	c.draw_texture_rect_region(CLIPPING,paper,clip,Color("070a0bc6"))
	c.draw_set_transform_matrix(page*Transform2D(-.036,pin))
	c.draw_texture_rect_region(CLIPPING,paper,clip,Color("d8d6cc"))
	c.draw_string(T.display(),Vector2(-332,-74),"旧城房产拍卖" if cn else "OLD TOWN AUCTION",1,664,title,ink)
	c.draw_line(Vector2(-318,-55),Vector2(318,-55),Color(ink,.64),2.3,true)
	c.draw_line(Vector2(-318,-49),Vector2(318,-49),Color(ink,.41),1.,true)
	c.draw_string(font,Vector2(-319,13),ADDRESS,0,-1,title+2,ink)
	c.draw_line(Vector2(0,-30),Vector2(0,19),Color(ink,.56),1.3,true)
	c.draw_string(font,Vector2(27,11),"店铺及住宅" if cn else "Shop & flat",0,-1,label+4,ink)
	if cn: c.draw_string(font,Vector2(-310,54),"槐树街九号",0,-1,label,ink)
	var y:=103. if cn else 92.
	c.draw_string(font,Vector2(-315,y),"公用电话" if cn else "Public phone",0,-1,label,ink)
	c.draw_string(T.display(),Vector2(18,y),NUMBER,0,-1,title+8,ink)
	c.draw_line(Vector2(15,y+12),Vector2(295,y+8),rust,2.9,true)
