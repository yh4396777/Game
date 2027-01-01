extends RefCounted
## 同一批物件在街景、翻检、放映和重访中使用同一张原画。
const Ink=preload("res://ui/field_ink.gd")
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

static func _line(c:CanvasItem,mid:float,y:float,words:String,px:int,tone:=INK)->void:
	var mark:=Ink.new()
	_row(mark,mid,y,words,"",px,tone)
	mark.draw(c)

static func _row(printing:Ink,x:float,y:float,words:String,zh:String,px:int,tone:=INK)->void:
	var face:=T.story()
	var pt:=T.px(px)
	var left:=roundf(x-face.get_string_size(words,0,-1,pt).x*.5)
	var color:=tone if not T.deep else (Color("681e19") if tone==RED else Color("0f1619"))
	printing.write(Vector2(left,y),words,zh,pt,color,face)

static func _seal(tag_form:bool,back:bool)->Vector3:
	if tag_form: return Vector3(174,415,271) if back else Vector3(179,439,278)
	return Vector3(418,504,472) if back else Vector3(544,492,236)

# 正反面的印字、印章和鼠标取字共用同一份排版。
static func lettering(tag_form:bool,back:bool)->Ink:
	var sheet:=Ink.new()
	var seal:=_seal(tag_form,back)
	var stamp:=[]
	if tag_form and back:
		_row(sheet,176,153,"File copy","第二联　存根",21,FADED)
		_row(sheet,176,244,"Old Port  /  7","旧港口　七号仓",25)
		_row(sheet,176,310,"No. 0711","移交号　0711",22,FADED)
		stamp=["PUMP ROOM","老泵房留底"]
	elif tag_form:
		_row(sheet,176,148,"Limb return","退役义体移交签",24)
		_row(sheet,176,204,"No. 0711","第 0711 号",20,FADED)
		_row(sheet,176,284,"East, left arm","东岸　左臂",23)
		_row(sheet,176,342,"West, right arm","西岸　右臂",23)
		stamp=["HAITONG","海通义体回收"]
	elif back:
		_row(sheet,383,137,"0711    /    Recall interview","第 0711 号　术后记忆问询",23,FADED)
		const QUESTION:="说说你愿意保卫的故乡。"
		_row(sheet,383,232,"Describe a hometown",QUESTION,28)
		_row(sheet,383,299,"you would defend.",QUESTION,28)
		_row(sheet,383,433,"Send playback unit with reels","试播机随带卷一同发运",22,FADED)
		stamp=["PILOT PIER   /   7","旧港口　引船桩七号仓"]
	else:
		_row(sheet,427,116,"HAITONG  /  0711","海通义体　第 0711 号",22,FADED)
		_row(sheet,382,190,"Memory repair   /   Home","术后记忆修复　《回家》",28)
		var labels:=[["Defense","国土保卫军"],["No.","货号"],["Time","片长"],["Date","验收日"]]
		for j in 3:
			var row:Array=labels if not j else [["East","东岸"] if j==1 else ["West","西岸"],["11","第 11 号"],["47 s","47 秒"],["Sep 14","9 月 14 日"]]
			for k in 4:
				_row(sheet,[165,335,465,621][k],270+68*j,row[k][0],row[k][1],21,FADED if not j else INK)
		stamp=["PASSED","两批验讫"]
	sheet.at(Vector2(seal.x,seal.y),-.085)
	_row(sheet,0,11,stamp[0],stamp[1],23,RED)
	return sheet

static func page(c:CanvasItem,tag_form:bool,back:bool,sheet:Ink)->void:
	if tag_form:
		c.draw_texture_rect(TAG,Rect2(0,0,352,528),false,Color("f4f5ff"))
		if not back: c.draw_line(Vector2(39,230),Vector2(313,230),Color(FADED,.72),1.6,true)
	else:
		c.draw_texture_rect(PAPER,Rect2(0,0,764,582),false,Color("d7e1ed"))
		if back: c.draw_line(Vector2(91,372),Vector2(666,372),Color(FADED,.5),1.6,true)
		else:
			for i in 4:
				c.draw_line(Vector2(54,226+i*68),Vector2(710,226+i*68),Color(FADED,.61),1.8,true)
			for x in [275,395,535]:
				c.draw_line(Vector2(x,226),Vector2(x,430),Color(FADED,.54),1.6,true)
	var seal:=_seal(tag_form,back)
	c.draw_set_transform(Vector2(seal.x,seal.y),-.085)
	var box:=Rect2(-seal.z*.5,-33,seal.z,66)
	c.draw_rect(box,Color(RED,.79),false,3.,true)
	c.draw_rect(box.grow(-5),Color(RED,.55),false,1.,true)
	sheet.draw(c)

# 印字先排，再按相同的纸片变换写入检视区域。
static func strip(ink:Ink,slips:Array,at:Vector2,rot:float,w:float,rows:Array,red:=-1,hand:=false)->void:
	var step:=T.px(30)+6
	var h:=rows.size()*step+32
	var sheet:=Rect2(-w*.5,-h*.5,w,h)
	slips.append([at,rot,sheet])
	ink.at(at,rot)
	for j in rows.size():
		var y:=sheet.position.y+15+j*step+step*.73
		var face:=T.LEI if hand else T.story()
		var px:=T.px(26 if hand else 21)
		var row:Array=rows[j]
		var left:=roundf(-.5*face.get_string_size(row[0],0,-1,px).x)
		ink.write(Vector2(left,y),row[0],row[1],px,RED if red==j else INK,face)
	ink.at(Vector2.ZERO)

static func paint_print(c:CanvasItem,ink:Ink,slips:Array)->void:
	var crop:=Rect2(11,379,1088,640)
	for slip in slips:
		c.draw_set_transform(slip[0]+Vector2(4,7),slip[1])
		c.draw_texture_rect_region(PAPER,slip[2],crop,Color("040605d0"))
		c.draw_set_transform(slip[0],slip[1])
		c.draw_texture_rect_region(PAPER,slip[2],crop,Color("e6e8ea"))
	ink.draw(c)

static func screen_title(ink:Ink,original:bool,missing:bool)->void:
	var rows:=[["FOG HARBOR SOUND ARCHIVE","雾港地方声音馆"],["Harbor Voices    /    Reel 11","港口人声　第十一卷"]] if original else [["HAITONG    /    11","海通义体　十一号"],["Home    /    00:47","《回家》　四十七秒"]]
	if missing: rows[1]=["NO REEL","卷盘已取走"]
	for j in rows.size():
		var pt:=T.px(22 if not j else 26)
		var left:=roundf(SCREEN.get_center().x-T.FONT.get_string_size(rows[j][0],0,-1,pt).x*.5)
		ink.write(Vector2(left,309+70*j),rows[j][0],rows[j][1],pt,Color("c7d9c9"),T.FONT)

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
		c.draw_circle(knob+Vector2(-48,0),5.,Color("edb15f") if running else Color("a77842"))
