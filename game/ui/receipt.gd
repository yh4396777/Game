extends RefCounted
## Read-only rendering of the active offer. Never create a second item or commit from focus.
const T = preload("res://ui/theme.gd")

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
		elif kind=="flashlight" and s.torch==id: warnings.append("手电筒会熄灭。")
		var risks: Array=s.market.risks(s,bundle)
		for risk in risks:
			warnings.append("第 %d 日　%s还差 %d 份%s。"%[risk.due,risk.name,risk.after,name])
		if tagged and risks.is_empty(): warnings.append("这批货已预订，卖出后要另选交货。")
		elif protected and confirm and warnings.is_empty(): warnings.append("这份留在后厨。仍要卖出吗？")
	var large: bool=p.large_type
	var px := 34 if large else 24
	var sub := 27 if large else 21
	var rows: Array=[]
	if p.expanded:
		rows.append("余额　%d → %d G"%[s.day.cash,s.day.cash+price+bonus])
		rows.append("%s　%d → %d"%[name,stock,left])
		if kind in ["water","meal"]: rows.append("储备　%d 天 → %d 天"%[before,after])
		if suggested!=abs(price): rows.append("参考价　%d G"%suggested)
		if bonus: rows.append("前台加收　%d G"%bonus)
		if cost: rows.append("材料成本　%d G"%cost)
	var width := 1000 if large else 817
	var w := width-90
	var ystep := 48 if large else 38
	var extra := ceili(rows.size()/2.0)*ystep
	var info: Dictionary=s.inv.info(kind)
	var info_height:=ystep*3 if p.expanded else 0
	var h := info_height+144+maxi(1,warnings.size())*ystep+extra
	p._slip=Rect2(296 if large else 354,mini(613,856-h),width,h)
	p._area(p._slip.position.x+45,p._slip.position.y+15,w,h-32)
	var title := "付 %d G"%-price if buying else "收 %d G"%(price+bonus)
	if price==0: title=name
	elif buying or bundle.size()>1 or kind!=guest.kind or kind!="water":
		title+= "　　　"+name+(" × %d"%bundle.size() if bundle.size()>1 else "")
	p._label(title,0,0,w,49,px,T.GOLD if price!=0 else T.PAPER)
	var y := 52
	if blocked!="": warnings.assign([blocked])
	if not warnings.is_empty():
		var mark := ColorRect.new()
		p.card.add_child(mark)
		mark.position=Vector2(-13,y+7)
		mark.size=Vector2(3,ystep*warnings.size()-13)
		mark.color=T.RUST
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for line in warnings:
			var font_size := px
			while T.FONT.get_string_size(line,0,-1,font_size).x>w and font_size>18: font_size-=1
			p._label(line,0,y,w,ystep,font_size,T.RUST)
			y+=ystep
	else:
		var summary := "%s　%d 分"%[name,item.q]
		if item.has("device"):
			summary="%s　%d 分" % [item.id,item.q]
			if guest.has("purpose") and item.device.tests.has("1"):
				summary+="　"+str(item.device.tests["1"])
		elif item.has("sewn"):
			summary="%s　%d 分　线迹 %d　%s"%[item.id,item.q,item.sewn.seams,"带兜" if item.sewn.pocket else "无兜"]
			if item.sewn.crest: summary+="　旧绣"
		if kind in ["water","meal"]:
			summary="%s够 %d 晚"%["水" if kind=="water" else "饭",left] if left>0 else "今晚仍缺"+name
		p._label(summary,0,y,w,ystep,px)
		y+=ystep
	for n in rows.size():
		p._label(rows[n],(n%2)*(w>>1),y+(n>>1)*ystep,w>>1,ystep,sub,T.SOFT)
	y+=extra+12
	if p.expanded:
		var tags: String=" / ".join(info.tags)
		p._label(tags+"　　　基础价值 %d G"%info.price,0,y,w,ystep,sub)
		p._label(preload("res://ui/item_text.gd").properties(info,item),0,y+ystep,w,ystep,sub)
		var body_px:=sub
		while T.story().get_string_size(info.description,0,-1,body_px).x>w and body_px>16: body_px-=1
		p._label(info.description,0,y+ystep*2,w,ystep,body_px,T.SOFT).add_theme_font_override("font",T.story())
		y+=info_height
	var keep: Button = p._btn("返回" if buying or blocked!="" else "留着","back",0,y,156,false,58,px)
	if not warnings.is_empty(): keep.grab_focus()
	if blocked!="": return
	if p.direct_sale: p._btn("换一件","goods",166,y,150,false,58,sub)
	p._btn("收起" if p.expanded else "核对","breakdown",w-390,y,138,false,58,sub)
	var op := "buy/" if buying else ("reserve/" if protected and not confirm else "sell/")
	var label := "买入" if buying else ("确认卖出" if confirm else "卖出")
	p._btn(label,op+id,w-220,y,220,warnings.is_empty(),58,px)
