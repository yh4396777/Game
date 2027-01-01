extends RefCounted
## Shared ledger geometry. Columns expand, type is rendered at its real size.
## Page identifiers are navigation only and never replay an order.
const T = preload("res://ui/theme.gd")

static func back(game) -> bool:
	var p = game.panel
	var arg: String = p.arg
	var parts:=arg.split(":")
	var tab:=parts[0]
	var key:=parts[1] if parts.size()>1 else ""
	var source:=parts[3] if parts.size()>3 else ""
	if p.page=="industry":
		var target: String={"line":"queue","repair":"automation","site":"sites","item":"queue","review":"queue",
			"plot":"garden" if key=="7" else "fields","garden":"fields","lab":"sites","accounts":"staff",
			"confirm":"staff:"+key,"rota":"staff"}.get(tab,"")
		if source in ["automation","queue","repair","staff","sites"]: target=source
		if source in ["from_auto","from_queue"]:
			var station:String=p.s.industry.RECIPES[key].bench if tab=="item" else key
			target="line:"+station+("::automation" if source=="from_auto" else "")
		if target=="": return false
		game.show_page("industry",target)
		return true
	if p.page=="market":
		if tab=="goals": game.show_page("market",p.get_meta("stock_return","gaps"))
		elif tab=="partner": game.show_page("market","buyers")
		elif tab=="pass": game.show_page("market","canteen")
		elif arg.begins_with("freight:") and key!="" and p.s.market.inbound.is_empty(): game.show_page("market","freight")
		elif tab=="freight" and p.s.flow.modern: game.show_page("phone","05")
		elif tab=="counter" and key!="":
			p.arg="counter"
			return false
		else: return false
		return true
	return false

static func open(p,title:String,w:=1080,h:=742,big_w:=1312,big_h:=760,with_close:=true) -> void:
	p._card(title,big_w if p.large_type else w,big_h if p.large_type else h,with_close)
	p.card.set_meta("column_scale",p.card.size.x/float(w))

## 收据合上即回到来处。没有另一项待定的交易时，让回车也落到现成的叉上。
static func focus_close(p,where:String) -> void:
	for b in p.card.get_children():
		if b is Button and b.text=="×" and b.get_meta("intent","")=="back":
			b.accessibility_name=where
			b.grab_focus()
			return

static func col(p,x:int) -> int:
	return roundi(x*p.card.get_meta("column_scale",1.0))

static func label(p,body:String,x:int,y:int,w:int,h:=48,size:=22,tint:=T.PAPER) -> Label:
	return p._label(body,col(p,x),y,col(p,w),h,T.px(size),tint)

static func right(p,body:String,x:int,y:int,w:int,h:=48,size:=22,tint:=T.PAPER) -> Label:
	return T.label(p.card,body,Rect2(col(p,x),y,col(p,w),h),T.px(size),tint,HORIZONTAL_ALIGNMENT_RIGHT)

static func paragraph(p,body:String,x:int,y:int,w:int,h:int,size:=22,tint:=T.PAPER) -> Label:
	return p._paragraph(body,col(p,x),y,col(p,w),h,T.px(size),tint)

static func icon(p,kind:String,x:int,y:int,side:=48) -> void:
	p._icon(kind,col(p,x),y,side)

static func button(p,title:String,action:String,x:int,y:int,w:int,main:=false,h:=56,size:=22) -> Button:
	var b:Button=p._btn(title,action,col(p,x),y,col(p,w),main,h,T.px(24 if main and size==22 else size))
	return b

# 排在同一处的动作可以随备货和风险改变强调，不随默认项换字号、换字体。
static func entry(p,title:String,action:String,x:int,y:int,w:int,accent:bool,h:=56,size:=T.BODY) -> Button:
	var b:Button=p._btn(title,action,col(p,x),y,col(p,w),accent,h,T.px(size))
	b.add_theme_font_override("font",T.FONT)
	return b

static func mark(b:Button,selected:bool,row:=false) -> Button:
	b.set_meta("selected",selected)
	b.add_theme_color_override("font_color",T.FOCUS if selected else T.SOFT)
	if selected:
		b.draw.connect(func():
			if row:
				b.draw_line(Vector2(3,10),Vector2(3,b.size.y-10),T.PAPER,3.)
			else:
				var x:=b.size.x*.5
				b.draw_line(Vector2(x-20,b.size.y-2),Vector2(x+20,b.size.y-2),T.GOLD,2.))
	return b

static func tabs(p,entries:Dictionary,current:String,prefix:String) -> void:
	var n:=0
	for id in entries:
		var btn:=button(p,entries[id],prefix+id,44+168*n,97,152,false,64 if p.large_type else 52,T.TAB)
		mark(btn,current==id)
		n+=1

static func pager(p,base:String,page:int,count:int,suffix:="",x:=330,y:=654) -> void:
	if count<=1: return
	if page>0: button(p,"上一页",base+str(page-1)+suffix,x,y,122,false,56,20)
	label(p,"%d / %d" % [page+1,count],x+130,y,100,56,20,T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if page+1<count: button(p,"下一页",base+str(page+1)+suffix,x+238,y,122,false,56,20)
