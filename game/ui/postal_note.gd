extends RefCounted
## 一张寄件笺。托付的话留在夹板上，原件从桌面拿起便不在原处复写一行。
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Q=preload("res://shop/parcel.gd")
const Art=preload("res://ui/postbag.gd")
const Stock=preload("res://core/stock_text.gd")
const Relative=preload("res://core/relative_time.gd")
const BOARD=Rect2(810,-6,698,428)
const INK=Color("212728")
const RED=Color("70271b")

static func _terms(c)->String:
	var material:=""
	for id in c.job.order:
		var kind:String=Q.GOODS[id][2]
		if kind=="" or not c.order.layout.has(id): continue
		var item:Dictionary=c.s.inv.items.get(c.order.layout[id].uid,{})
		if item: material="用掉%s一件，品质 %d。\n"%[c.s.inv.info(kind).name,item.q]
	return material+"封口就寄出，不能撤回。\n预计两夜后签收付款。"

static func _receipt(c)->String:
	if c.order.due: return "已经寄出。预计%s送到。"%Relative.when(c.order.due,c.s.day.day)
	if c.order.unread: return "“"+c.order.reply()+"”"
	return c.order.introduction()

static func spoken(c)->String:
	if not c.order.accepted: return "还没有人来托寄。"
	var summary:String="%s，%s，%d G。"%[c.job.from,c.job.title,c.job.price]
	if not c._active():
		if c.order.unread: return summary+"已签收。"+_receipt(c)
		if c.order.offered: return summary+_receipt(c)+c.job.brief+c.order.materials(c.s)
		return summary+_receipt(c)
	summary+=c.job.brief
	for i in c.job.order.size():
		var id:String=c.job.order[i]
		summary+="%d，%s。"%[i+1,Q.GOODS[id][0]]
		if c.order.layout.has(id):
			var pose:Dictionary=c.order.layout[id]
			summary+="第%d行，第%d列，%s。"%[pose.y+1,pose.x+1,"背面" if pose.rot&4 else "正面"]
	if c._can_seal(): return summary+_terms(c)+"回车拉上，回车寄出，退出键松开。"
	return summary+c._problem.get("why","")

static func _paragraph(c,words:String,x:int,y:int,w:int,tint:Color,px:=T.BODY)->int:
	var size:=T.px(px)
	for line in Reading.rows(words,w,size):
		c.draw_string(T.story(),Vector2(x,y),line,0,w,size,tint)
		y+=roundi(size*1.43)
	return y

static func _board(c)->void:
	c.draw_texture_rect(Art.SLIP,BOARD,false,Color("d4dcde"))
	var job:Dictionary=c.job
	var ink:=Color("0e1416") if T.deep else INK
	c.draw_string(T.PENCIL,Vector2(873,185),job.title,0,341,T.px(T.TITLE),ink)
	var who:String=job.from
	c.draw_string(T.story(),Vector2(1198,184),who,2,232,T.px(T.LINE_ITEM),ink)
	_paragraph(c,job.brief,874,243,570,ink)
	c.draw_string(T.FONT,Vector2(1096,369),"%d G"%job.price,2,337,T.px(T.ACTION),RED)

static func _post(c)->void:
	# 交寄后桌上只留凭条。签收才见到回信，答应下一单之前也不摆空袋。
	var sheet:=Rect2(451,40,698,821)
	c.draw_texture_rect(Art.PAPER,Rect2(sheet.position+Vector2(11,17),sheet.size),false,Color("060709bb"))
	c.draw_texture_rect(Art.PAPER,sheet,false,Color("d7e1e5"))
	var ink:=Color("101517") if T.deep else INK
	var job:Dictionary=c.job
	var name:String="回信" if c.order.unread else ("邮局存根" if c.order.due else job.from)
	if c.order.unread and job.turn=="family": name="船上来信"
	c.draw_string(T.story(),Vector2(690,139),name,2,360,T.px(T.LINE_ITEM),ink)
	c.draw_string(T.PENCIL,Vector2(536,225),job.title,0,369,T.px(T.TITLE),ink)
	var price:=("已收 " if c.order.unread else "签收付 ")+"%d G"%job.price
	c.draw_string(T.FONT,Vector2(835,223),price,2,224,T.px(T.LINE_ITEM),RED)
	var y:=_paragraph(c,_receipt(c),536,309,536,ink)
	if c.order.offered:
		_paragraph(c,c.order.materials(c.s)+"。\n预计两夜后签收。",536,maxi(y+36,548),540,RED,T.LINE_ITEM)
	elif c.order.due:
		T.stamp(c,"beacon",Vector2(976,630),Color(RED,.68),45)
	if not c._offer(): return
	var action:="收好回信" if c.order.unread else "接下委托"
	var focus:bool=c.NEXT.has_point(c.cursor)
	var size:=T.px(T.ACTION)
	var w:=T.story().get_string_size(action,0,-1,size).x
	c.draw_string(T.story(),Vector2(c.NEXT.position.x,754),action,1,c.NEXT.size.x,size,RED if focus else ink)
	c.draw_line(Vector2(800-w*.55,767),Vector2(800+w*.55,766),RED,3. if focus else 1.6,true)

static func missing(c,slot:Rect2,id:String)->void:
	var name:String=c.s.inv.info(Q.GOODS[id][2]).name
	c.draw_string(T.story(),slot.position+Vector2(0,slot.size.y*.55),"缺"+name,1,slot.size.x,T.px(T.LINE_ITEM),T.RUST)

static func _notice(c)->String:
	if c.message!="": return c.message
	if c._problem: return c._problem.why
	return ""

static func _caption(c)->void:
	var hover:String=c._piece_at(c.cursor)
	var id:String=c._peek if c._near else (c.picked if c.picked!="" else hover)
	if id=="" or c._armed or c._pulling or c._gloss.visible: return
	if Q.GOODS[id][2]!="" and c.order.stock(c.s,id).is_empty() and not c.order.layout.has(id): return
	var name:String=Q.GOODS[id][0]
	var uid:String=c.uid if c.picked==id else c.order.layout.get(id,{}).get("uid","")
	if c.s.inv.items.has(uid):
		var item:Dictionary=c.s.inv.items[uid]
		var origin:=Stock.source(item.origin).get_slice(" · ",0).left(8)
		name="%s　%s　品质 %d"%[name,origin,item.q]
	c.draw_string(T.story(),Vector2(67,815),name,1,728,T.px(T.BODY),T.PAPER)

static func draw(c)->void:
	if not c.order.accepted:
		_paragraph(c,"还没有人来托寄。",867,395,570,T.SOFT)
		return
	if not c._active():
		_post(c)
		return
	_board(c)
	_caption(c)
	var warning:=_notice(c)
	if warning!="" and c.picked=="":
		_paragraph(c,warning,857,856,640,T.RUST,T.LINE_ITEM)
	if c._can_seal() and c.picked=="":
		_paragraph(c,_terms(c),874,543,587,T.PAPER,T.BODY)
		if c._armed:
			_paragraph(c,"回车寄出",874,738,587,T.GOLD)
		elif c._pulling and c._travel>=.94:
			_paragraph(c,"松手寄出",874,738,587,T.GOLD)
		elif c.p.show_keys and not c._pulling:
			_paragraph(c,"Enter  拉上袋口",874,738,587,T.SOFT,T.LINE_ITEM)
