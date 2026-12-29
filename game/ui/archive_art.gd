extends RefCounted
## 同一批物件在街景、翻检、放映和重访中使用同一张原画。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const TAG=preload("res://art/pickup/slips.png")
const CLOTH=preload("res://art/pickup/cloth.png")
const MACHINE=preload("res://art/pickup/reader.png")
const THRESHOLD=preload("res://art/pickup/threshold.png")
const ARCHIVE=preload("res://art/pickup/archive.png")
const LOST=preload("res://art/pickup/lost.png")
const PAPER=preload("res://art/freight_slip.png")
const INK:=Color("292b2c")
const FADED:=Color("39434b")
const RED:=Color("813324")
const SCREEN:=Rect2(241,177,716,329)
const CASE:=Rect2(172,20,1050,700)

static func _line(c:CanvasItem,mid:float,y:float,words:String,px:int,color:=INK)->void:
	var font:=T.story()
	var pt:=T.px(px)
	var width:=font.get_string_size(words,0,-1,pt).x
	c.draw_string(font,Vector2(roundf(mid-width*.5),y),words,0,-1,pt,color if not T.deep else (Color("681e19") if color==RED else Color("0f1619")))

static func _stamp(c:CanvasItem,center:Vector2,words:String,w:float)->void:
	c.draw_set_transform(center,-.085)
	var box:=Rect2(-w*.5,-33,w,66)
	c.draw_rect(box,Color(RED,.79),false,3.,true)
	c.draw_rect(box.grow(-5),Color(RED,.55),false,1.,true)
	_line(c,0,11,words,23,RED)
	c.draw_set_transform(Vector2.ZERO)

static func tag(c:CanvasItem,back:bool,zh:=false)->void:
	c.draw_texture_rect(TAG,Rect2(0,0,352,528),false,Color("f4f5ff"))
	if back:
		_line(c,176,153,"第二联　存根" if zh else "File copy",21,FADED)
		_line(c,176,244,"旧港口　七号仓" if zh else "Old Port  /  7",25)
		_line(c,176,310,"移交号　0711" if zh else "No. 0711",22,FADED)
		_stamp(c,Vector2(174,415),"老泵房留底" if zh else "PUMP ROOM",271)
	else:
		_line(c,176,148,"退役义体移交签" if zh else "Limb return",24)
		_line(c,176,204,"第 0711 号" if zh else "No. 0711",20,FADED)
		c.draw_line(Vector2(39,230),Vector2(313,230),Color(FADED,.72),1.6,true)
		_line(c,176,284,"东岸　　　左臂" if zh else "East, left arm",23)
		_line(c,176,342,"西岸　　　右臂" if zh else "West, right arm",23)
		_stamp(c,Vector2(179,439),"海通义体回收" if zh else "HAITONG",278)

static func manifest(c:CanvasItem,back:bool,zh:=false)->void:
	c.draw_texture_rect(PAPER,Rect2(0,0,764,582),false,Color("d7e1ed"))
	if back:
		_line(c,383,137,"第 0711 号　　验收要求" if zh else "0711    /    Acceptance test",23,FADED)
		_line(c,383,232,"受试者可独立描述" if zh else "Describe a hometown",28)
		_line(c,383,299,"一处值得保卫的故乡。" if zh else "you would defend.",28)
		c.draw_line(Vector2(91,372),Vector2(666,372),Color(FADED,.5),1.6,true)
		_line(c,383,433,"试播机随货发往" if zh else "Ship player with reels",22,FADED)
		_stamp(c,Vector2(418,504),"旧港口　引船桩七号仓" if zh else "PILOT PIER   /   7",472)
		return
	_line(c,427,116,"海通义体　　第 0711 号" if zh else "HAITONG  /  0711",22,FADED)
	_line(c,382,190,"术后记忆修复　《回家》" if zh else "Memory repair   /   Home",28)
	for i in 4:
		c.draw_line(Vector2(54,226+i*68),Vector2(710,226+i*68),Color(FADED,.61),1.8,true)
	for x in [275,395,535]:
		c.draw_line(Vector2(x,226),Vector2(x,430),Color(FADED,.54),1.6,true)
	for j in 3:
		var row:Array=[["国土保卫军" if zh else "Defense","货号" if zh else "No.","片长" if zh else "Time","验收日" if zh else "Date"],["东岸" if zh else "East","11","47 秒" if zh else "47 s","9 月 14 日" if zh else "Sep 14"],["西岸" if zh else "West","11","47 秒" if zh else "47 s","9 月 14 日" if zh else "Sep 14"]][j]
		for k in 4:
			_line(c,[165,335,465,621][k],270+68*j,row[k],21,FADED if j==0 else INK)
	_stamp(c,Vector2(544,492),"两批验讫" if zh else "PASSED",236)

static func paper_strip(c:CanvasItem,at:Vector2,rot:float,w:float,rows:Array,red:=-1)->void:
	var step:=T.px(30)+6
	var h:=rows.size()*step+32
	var sheet:=Rect2(-w*.5,-h*.5,w,h)
	var crop:=Rect2(11,379,1088,640)
	c.draw_set_transform(at+Vector2(4,7),rot)
	c.draw_texture_rect_region(PAPER,sheet,crop,Color("040605d0"))
	c.draw_set_transform(at,rot)
	c.draw_texture_rect_region(PAPER,sheet,crop,Color("e6e8ea"))
	for j in rows.size():
		_line(c,0,sheet.position.y+15+j*step+step*.73,rows[j],21,RED if red==j else INK)
	c.draw_set_transform(Vector2.ZERO)

static func scene(c:CanvasItem,image:Texture2D,index:int,target:Rect2,shade:=Color.WHITE)->void:
	var cell:=Vector2(image.get_size())/Vector2(2,3)
	var crop:=Rect2(Vector2(index%2,index/2)*cell,cell).grow(-3)
	c.draw_texture_rect_region(image,target,crop,shade)

static func monitor(c:CanvasItem,original:bool,side:int,position:float,played:bool,waiting:bool,missing:bool,quiet:bool)->void:
	var glow:=Color("c7d9c9")
	var t:=position
	if not quiet and t>0. and not waiting:
		var tremor:=sin(20.*t)*.44+sin(75.*t)*.29
		glow=glow.lightened(absf(tremor)*.05)
	if side<0:
		c.draw_rect(SCREEN,Color("0e1616"))
		var title:="FOG HARBOR SOUND ARCHIVE" if original else "HAITONG    /    11"
		var sub:="Harbor Voices    /    Reel 11" if original else "Home    /    00:47"
		if missing: sub="NO REEL"
		T.text(c,title,SCREEN.position.x,309,T.px(22),glow,SCREEN.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		T.text(c,sub,SCREEN.position.x,379,T.px(26),glow,SCREEN.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	elif t<.23 and not quiet:
		c.draw_rect(SCREEN,Color("263737"))
		c.draw_rect(Rect2(SCREEN.position.x,323,SCREEN.size.x,4),Color("b1c4bd"))
	else:
		# 两个版本用同一机位，保持楼梯、门槛、灯的相对位置。
		if original and t>=8.38:
			scene(c,ARCHIVE,3,SCREEN)
		elif t>=1.15 and t<2.32:
			scene(c,LOST,1 if ((t<1.4 or (t>1.76 and t<2.01)) and not quiet) else 2,SCREEN)
		elif original:
			scene(c,ARCHIVE,2,SCREEN)
		else:
			var half:=THRESHOLD.get_height()*.5
			var region:=Rect2(3,side*half+half*.14,THRESHOLD.get_width()-6,half*.695)
			c.draw_texture_rect_region(THRESHOLD,SCREEN,region)
			if played and waiting:
				paper_strip(c,Vector2(698,456),-.035,464,["Shop    573-0914"],0)
		if not T.deep:
			for i in range(1,329,4):
				var p:=SCREEN.position+Vector2(0,i)
				c.draw_line(p,p+Vector2(SCREEN.size.x,0),Color("080f1429"),1.)
		var tc:="00:%02d"%int(40.+t)
		if not original: tc=("E   " if side==0 else "W   ")+tc
		T.text(c,tc,SCREEN.position.x+25,228,T.px(21),glow)
		if waiting and t<(14. if original else 7.):
			T.text(c,"Ⅱ",895,227,T.px(22),glow)

static func machine(c:CanvasItem,original:bool,side:int,t:float,played:bool,waiting:bool,missing:bool,quiet:bool)->void:
	c.draw_texture_rect(MACHINE,Rect2(CASE.position+Vector2(13,19),CASE.size),false,Color("000204c4"))
	c.draw_texture_rect(MACHINE,CASE,false)
	monitor(c,original,side,t,played,waiting,missing,quiet)
	var running:=not waiting and side>=0
	var needle:float=(.22*sin(t*23)+.09*sin(t*57)) if running and not quiet else 0.
	if running:
		c.draw_line(Vector2(1064,273),Vector2(1064,273)+Vector2.from_angle(-1.68+needle)*53.,Color("633121"),3,true)
		c.draw_circle(Vector2(1064,273),4.,Color("492519"))
	if side>=0:
		var knob:=Vector2(1078,364+104*side)
		if original: knob.y=364
		c.draw_circle(knob+Vector2(0,3),29.,Color("462c1789"))
		c.draw_circle(knob,7.,Color("edb15f") if running else Color("a77842"))
	if played:
		if original:
			paper_strip(c,Vector2(1358,180),.053,348,["11   /   LAN","9 Locust St.","Crew   ext. 16"],2)
		else:
			paper_strip(c,Vector2(1344,177),.035,371,["Sound Archive","11   /   Master","To dry dock"],2)
