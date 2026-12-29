extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## Read-only rendering of the active offer. Never create a second item or commit from focus.
const T = preload("res://ui/theme.gd")
const Reading = preload("res://ui/reading.gd")

static func render(p) -> void:
	var s = p.s
	var guest: Dictionary=s.trade.current()
	var id: String=p.arg
	var buying: bool=p.page=="purchase"
	var confirm: bool=p.page=="reserve"
	if guest.is_empty() or buying!=guest.seller or (buying and (int(id)<0 or int(id)>=guest.offers.size())) or (not buying and not s.inv.items.has(id)):
		p._slip=Rect2(408,634,660,132)
		p._area(440,663,600,85)
		p._btn("返回","back",0,0,140)
		return
	var item: Dictionary=guest.offers[int(id)] if buying else s.inv.items[id]
	var kind: String=item.kind
	var bundle: Array=[item] if buying else s.trade.batch(s.inv,id)
	var price: int=-item.price if buying else s.trade.quote(s.inv,id)
	var bonus: int=2 if not buying and price>0 and not guest.story and s.industry.on_duty("clerk") and not s.industry.bonus_paid and s.industry._trait("clerk","会招呼") else 0
	var name: String=s.inv.info(kind).name
	var water:bool=item.get("liquid","")=="water"
	var stock: int=s.inv.count_kind(kind)
	var left := stock+int(buying)
	var suggested := 0
	var cost := 0
	var tagged := false
	for it in bundle:
		suggested+=s.trade.suggested(s.inv,it)
		cost+=int(it.get("cost",0))
		if buying: continue
		if it.get("order","")=="": left-=1
		else: tagged=true
	var protected: bool=not buying and s.protected_sale(id)
	var before: int=s.day.days_left(s.inv)
	var after: int=s.after_sale(id) if not buying else before
	if buying and kind in ["water","meal"]:
		after=mini(left,s.inv.count_kind("meal" if kind=="water" else "water"))
	var warnings: Array[String]=[]
	var blocked := ""
	if buying:
		blocked=s.inv.room_for(kind,"bag")
		if s.day.cash+price<0: blocked="还差 %d G。"%(-price-s.day.cash)
	elif price<=0:
		blocked="不收%s。"%name if guest.kind!=kind else "超出预算。"
		if guest.kind==kind and bundle.is_empty(): blocked="要 %d 份，至少 %d 分。"%[guest.get("qty",1),guest.get("min_q",1)]
		if guest.has("purpose"):
			blocked=s.trade.requirement(guest,item)
			if blocked=="": blocked="最多只有 %d G。" % guest.budget
		if s.trade.held_for(id)!="" and bundle.is_empty(): blocked="已经留给"+s.trade.held_for(id)+"。"
	else:
		if kind=="water" and stock>0 and left==0:
			warnings.append("卖掉这瓶，今晚就没水喝了。" if bundle.size()==1 else "卖完这批，今晚就没水喝了。")
		elif kind=="meal" and stock>0 and left==0: warnings.append("卖完这份，今晚就没饭吃了。")
		elif kind in ["ledger","clue"] and not s.market.flags.get("handoff",false):
			warnings.append("卖了%s，就交不了原件了。"%name)
		elif kind in ["brass","lab_record","old_map"]: warnings.append("原件将交给%s。"%guest.name)
		elif kind in ["flashlight","lamp_oil"] and s.torch==id: warnings.append(s.inv.info(kind).name+"会熄灭。")
		var risks: Array=s.market.risks(s,bundle)
		for risk in risks:
			warnings.append("%s给%s的货还差 %d 份%s。"%[Relative.when(risk.due,s.day.day),risk.name,risk.after,name])
		if tagged and risks.is_empty(): warnings.append("这批货已预订，卖出后要另选交货。")
		elif protected and confirm and warnings.is_empty():
			if bundle.any(func(i):return i.loc=="kitchen"):
				warnings.append("这份留在后厨。仍要卖出吗？")
			else:
				warnings.append("卖出后只剩 %d 份，低于留用的 %d 份。"%[left,s.market.reserve[kind]])
	var large: bool=p.large_type
	var compact: bool=large and p.expanded and blocked==""
	var px:=36 if large else 24
	var sub:=33 if large else 22
	var line:=51 if large else 34
	var panel_width:=1096 if large else 820
	var w:=panel_width-88
	var heading_height:=60 if compact else (68 if large else 48)
	var action_height:=72 if large else 56
	var messages: Array[String]=[]
	if blocked!="": warnings.assign([blocked])
	for warning in warnings:
		messages.append_array(Reading.rows(warning,w,sub,T.FONT))
	if messages.is_empty() and (not p.expanded or item.has("device") or item.has("sewn")):
		var summary:="%d 分"%item.q
		if item.has("device"):
			summary="品质 %d"%item.q
			if guest.has("purpose") and item.device.tests.has("1"):
				summary+="　"+str(item.device.tests["1"])
		elif item.has("sewn"):
			summary="品质 %d　线迹 %d　%s"%[item.q,item.sewn.seams,"带兜" if item.sewn.pocket else "无兜"]
			if item.sewn.crest: summary+="　旧绣"
		if kind in ["water","meal"]:
			summary="%s够 %d 晚"%["水" if kind=="water" else "饭",left] if left>0 else "今晚仍缺"+name
		messages=Reading.rows(summary,w,sub,T.FONT)
	var gap:=10 if compact else 22
	var base:=heading_height+messages.size()*line+action_height+42+gap
	var extra:=0
	var details: Control
	if p.expanded and blocked=="":
		var rows:=["余额　%d → %d G"%[s.day.cash,s.day.cash+price+bonus],"%s　%d → %d"%[name,stock,left]]
		if kind in ["water","meal"]: rows.append("储备　%d 晚 → %d 晚"%[before,after])
		if suggested!=abs(price) and (not water or item.get("proof",0)>0): rows.append("参考价　%d G"%suggested)
		if bonus: rows.append("前台加收　%d G"%bonus)
		if cost: rows.append(("材料成本" if item.has("material") else "成本")+"　%d G"%cost)
		if buying:
			rows.append(preload("res://ui/item_text.gd").properties(s.inv.info(kind),item))
		details=_details(rows,w,sub,line,large)
		extra=mini(788-base,int(details.custom_minimum_size.y)+18)
	var h:=base+extra
	p._slip=Rect2(252 if large else 354,mini(610,852-h),panel_width,h)
	p._area(p._slip.position.x+44,p._slip.position.y+18,w,h-36)
	var title:=name+(" × %d"%bundle.size() if bundle.size()>1 else "")
	var value: String="付 %d G"%-price if buying else "收 %d G"%(price+bonus)
	p._label(title,0,0,w-300,heading_height,px).add_theme_font_override("font",T.story())
	if details and not buying and not item.has("device") and not item.has("sewn") and bundle.size()==1:
		var start:=ceili(T.story().get_string_size(title,0,-1,px).x)+(32 if large else 20)
		var grade:=preload("res://pack/consumables.gd").proof(item) if water else "%d 分"%item.q
		p._label(grade,start,0,w-start-300,heading_height,T.px(20),T.SOFT)
	if price!=0: T.label(p.card,value,Rect2(w-300,0,300,heading_height),45 if large else 30,T.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var y:=heading_height+6
	if not warnings.is_empty():
		var mark:=ColorRect.new()
		p.card.add_child(mark)
		mark.position=Vector2(-13,y+5)
		mark.size=Vector2(3,line*messages.size()-10)
		mark.color=T.RUST
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for msg in messages:
		p._label(msg,0,y,w,line,sub,T.SOFT if warnings.is_empty() else T.RUST)
		y+=line
	if details:
		var scroll:=ScrollContainer.new()
		p.card.add_child(scroll)
		scroll.position=Vector2(0,y+10)
		scroll.size=Vector2(w,extra-18)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.add_child(details)
		if details.custom_minimum_size.y>scroll.size.y:
			scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll",T.box(Color.TRANSPARENT))
			var handle:=T.box(T.RULE)
			handle.content_margin_left=5
			scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber",handle)
			p._receipt_scroll=scroll
		y+=extra
	y+=gap
	var keep: Button=p._btn("返回" if buying or blocked!="" else "留着","back",0,y,156,false,action_height,sub)
	if blocked!="":
		keep.grab_focus()
		return
	if p.direct_sale: p._btn("换一件","goods",172,y,186,false,action_height,sub)
	p._btn("收起" if p.expanded else "核对","breakdown",w-390,y,138,false,action_height,sub)
	var op:="buy/" if buying else ("reserve/" if protected and not confirm else "sell/")
	var label:="买入" if buying else ("确认卖出" if confirm else "卖出")
	var action: Button=p._btn(label,op+id,w-220,y,220,true,action_height,px)
	if not warnings.is_empty() or confirm: keep.grab_focus()
	else: action.grab_focus()

static func _details(rows: Array, w: int, px: int, line: int, large: bool) -> Control:
	var body:=Control.new()
	var width:=w-20
	var step:=line-3 if large else line+4
	var y:=0
	for row:String in rows:
		if row.get_slice_count("　")==2 and T.FONT.get_string_size(row,0,-1,px).x<=width:
			var key:=row.get_slice("　",0)
			var value:=row.get_slice("　",1)
			var label_width:=ceili(T.FONT.get_string_size(key,0,-1,px).x)+8
			T.label(body,key,Rect2(0,y,label_width,step),px,T.SOFT)
			T.label(body,value,Rect2(label_width,y,width-label_width,step),px,T.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
			y+=step
		else:
			for part in Reading.rows(row,width,px,T.FONT):
				T.label(body,part,Rect2(0,y,width,step),px,T.SOFT)
				y+=step
	body.custom_minimum_size=Vector2(width,y)
	return body
