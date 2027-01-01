extends RefCounted
## 柜台里只放当天已收、已付的原始记录。空行留着，不用“销售”两字替掉长货名。
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const SHEET=preload("res://art/freight_slip.png")
const BOX:=Rect2(952,61,574,546)
const LEFT:=43
const RIGHT:=532
const TOP:=107
const BOTTOM:=459

static func pages(rows:Array)->Array:
	var result:=[[]]
	var px:=T.px(T.BODY)
	var font:=T.print_face()
	var used:=0
	for i in range(rows.size()-1,-1,-1):
		var item:Dictionary=rows[i]
		var money:=T.money(item.amount,true)
		var amount_width:=ceili(font.get_string_size(money,0,-1,px).x)
		var width:=RIGHT-LEFT-maxi(145,amount_width+28)
		var lines:=Reading.rows(item.name if item.name!="" else item.category,width,px,font)
		var height:=maxi(62,lines.size()*(px+9)+17)
		if used>0 and height+used>BOTTOM-TOP:
			result.append([])
			used=0
		result.back().append({"text":lines,"cash":money,"paid":item.amount<0,"width":width,"y":TOP+used,"height":height})
		used+=height
	return result

static func read(sheets:Array,page:int)->String:
	var spoken:=PackedStringArray(["今日存根"])
	if sheets[page].is_empty(): spoken.append("还没开单")
	for row in sheets[page]: spoken.append("".join(row.text)+"，"+row.cash)
	if sheets.size()>1:
		spoken.append("第 %d 页，共 %d 页。方向键翻页。"%[page+1,sheets.size()])
	return "。".join(spoken)

static func draw(c:Control,day:int,sheets:Array,page:int)->void:
	for i in [2,1,0]:
		var sheet:=Rect2(BOX.position+Vector2(4,5)*i,BOX.size)
		c.draw_texture_rect(SHEET,Rect2(sheet.position+Vector2(6,8),sheet.size),false,Color("02070a75"))
		c.draw_texture_rect(SHEET,sheet,false,Color("cecfd3") if i else Color("eff3f3" if T.deep else "e1e6ea"))
	var origin:=BOX.position
	var font:=T.print_face()
	var px:=T.px(T.BODY)
	var text:=T.print_ink()
	var ink:=T.print_ink(T.Ink.ACTION)
	var rule:=Color(ink,.28)
	c.draw_string(font,origin+Vector2(143,92),"存根",0,166,T.px(T.ITEM),ink)
	c.draw_string(T.LEI,origin+Vector2(310,92),"第%d日"%day,HORIZONTAL_ALIGNMENT_RIGHT,RIGHT-310,T.px(T.ITEM),ink)
	var below:=TOP
	for row in sheets[page]:
		var y:float=row.y+(row.height-row.text.size()*(px+9))*.5+px+1
		for i in row.text.size():
			c.draw_string(font,origin+Vector2(LEFT,y+i*(px+9)),row.text[i],0,row.width,px,text)
		var color:=T.print_ink(T.Ink.WARNING) if row.paid else ink
		c.draw_string(font,origin+Vector2(LEFT,y),row.cash,HORIZONTAL_ALIGNMENT_RIGHT,RIGHT-LEFT,px,color)
		below=row.y+row.height
		c.draw_line(origin+Vector2(LEFT,below),origin+Vector2(RIGHT,below),rule,1.25,true)
	if sheets[page].is_empty():
		c.draw_string(font,origin+Vector2(LEFT,TOP+43),"还没开单。",0,RIGHT-LEFT,px,T.print_ink(T.Ink.INFO))
	while below+62<=BOTTOM:
		below+=62
		c.draw_line(origin+Vector2(LEFT,below),origin+Vector2(RIGHT,below),rule,1.25,true)
	if sheets.size()>1:
		c.draw_string(T.LEI,origin+Vector2(LEFT,499),"%d / %d"%[page+1,sheets.size()],HORIZONTAL_ALIGNMENT_RIGHT,RIGHT-LEFT,px,ink)
