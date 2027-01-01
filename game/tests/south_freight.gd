extends "res://tests/phone_016.gd"
## 从电话拨 05，验船单、摆货、预付、到港、夜里亲自开柜。只在隔离存档中跑。
const Book=preload("res://ui/charter.gd")
const C=Book.C
const Keys=Book.Keys
const INVISIBLE:=["品相","品质","成色"," 分","%","预计收益","代售","出海","航线"]
var _style:=""
var _form

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["plain","large","ink"]:
		_style=mode
		if not await _call(false): break
		if not await _batches(): break
		if not await _call(true): break
		if not await _orders(): break
		if not await _receipt(): break
	g.panel.clear()
	g.audio.end_run()
	await process_frame
	g.queue_free()
	g=null
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await create_timer(.3).timeout
	print("南堤拼舱 ",checks," checks, ",errors," failed")
	quit(int(errors>0))

func _move(where:Vector2,down:=true)->void:
	var e:=InputEventMouseMotion.new()
	e.position=where
	e.global_position=where
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)

func _pad(code:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=code
	for on in [true,false]:
		e.pressed=on
		root.push_input(e,true)

func _sample(index:int)->Vector2:
	return _form.global_position+_form.sample_rect(index).get_center()

func _slot(x:int,y:int)->Vector2:
	return _form.global_position+_form.grid+Vector2(x+.5,y+.5)*Book.STEP

func _drag(a:Vector2,b:Vector2)->void:
	_pointer(a,true)
	_move(b)
	_pointer(b,false)

func _button(cmd:String)->Button:
	for b:Button in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled: return b
	return null

func _no_spoilers(label:String)->void:
	var leak:=""
	var spans:={}
	var overflow:=PackedStringArray()
	for node in g.panel.card.find_children("*","Control",true,false):
		if not node.is_visible_in_tree(): continue
		var words:String=node.accessibility_name+" "+node.accessibility_description
		if (node is Button or node is Label) and not node.text.is_empty():
			words+=" "+node.text
			var sz:int=node.get_theme_font_size("font_size")
			var width:float=node.get_theme_font("font").get_string_size(node.text,0,-1,sz).x
			var rect:Rect2=node.get_rect()
			var align:int=node.horizontal_alignment if node is Label else node.alignment
			rect.position.x+=(rect.size.x-width)*align*.5
			rect.position.y+=(rect.size.y-sz)*.5
			rect.size=Vector2(width,sz)
			if not Rect2(Vector2.ZERO,g.panel.card.size).encloses(rect): overflow.append(node.text)
			for text in spans:
				if rect.intersects(spans[text]): overflow.append(node.text+" / "+text)
			spans[node.text]=rect
		for word in INVISIBLE:
			if word in words: leak=words
	check(overflow.is_empty(),label+" 文字越界或相叠 "+"、".join(overflow))
	check(leak.is_empty(),label+" 在港口当面验货，电话不透露品质或代售 "+leak)
	for b:Button in g.panel._choices:
		var cmd:String=b.get_meta("intent","")
		check(cmd in ["back",""] or cmd.begins_with("market/freight:") or cmd.begins_with("deal/freight:") or cmd.begins_with("deal/charter:"),label+" 电话只处理补给 "+cmd)

func _picture(title:String)->void:
	preload("res://tests/visible_copy.gd").review(root,title,check)
	_no_spoilers(title)
	await shot(_style+"-"+title)

func _call(landed:bool)->bool:
	g.command("new")
	g._apply_access({"show_keys":false,"quiet_motion":true,"large":_style=="large","ink":_style=="ink"})
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"prints":true,"shelf":true,"till":true,"port":true,"sale_days":1}
	s.day.day=6
	s.day.hour=8
	s.day.cash=800
	s.level=1
	s.feet=Vector2(524,615)
	if landed: s.market.flags.landed=true
	g._sync(true)
	await process_frame
	key(KEY_P)
	hit("phone")
	for code in [KEY_0,KEY_5,KEY_ENTER]: key(code)
	hit("market/freight")
	check(g.panel.arg=="freight","拨 05 接通南堤 "+g.panel.page+"/"+g.panel.arg)
	if g.panel.arg!="freight": return false
	check((_button("market/freight:charter")!=null)==landed,"首次到港前不能拼舱")
	return true

func _batches()->bool:
	var s=g.s
	var cash:int=s.day.cash
	g.command("market/freight:charter")
	g.command("deal/freight:lumber:9")
	check(g.panel.arg=="freight" and s.market.inbound.is_empty(),"不能隔着报价表预付或跳进拼舱")
	await _picture("quotes")
	for group in s.market.FREIGHT:
		hit("market/freight:"+group)
		check(focus_intent()=="back" and on_screen("不能退单"),group+" 明示不可撤销，焦点停在先不订")
		_no_spoilers(group)
		var bill:Dictionary=s.market.waybill(s,group)
		check(_button("deal/freight:%s:9"%group).text=="预付 "+Book.T.money(bill.total),group+" 预付合计与报价相同")
		if group=="lumber": await _picture("review")
		key(KEY_ENTER)
		check(g.panel.arg=="freight" and s.day.cash==cash and s.market.inbound.is_empty(),group+" 回车放回报价不付钱")
	s.day.cash=1
	hit("market/freight:lumber")
	check(on_screen("还差") and not _button("deal/freight:lumber:9"),"余额不够只说明差额")
	if _style=="plain": await _picture("not-enough")
	key(KEY_ESCAPE)
	s.day.cash=cash
	hit("market/freight:lumber")
	var cmd:="deal/freight:lumber:9"
	var b:=_button(cmd)
	if b==null:
		check(false,"整批预付需有报价")
		return false
	var pay:=b.get_global_rect().get_center()
	_pointer(pay,true)
	g._background(true)
	g.command(cmd)
	check(s.day.cash==cash,"切到后台不能整批付款")
	g._background(false)
	_pointer(pay,false)
	check(s.day.cash==cash and s.market.inbound.is_empty() and focus_intent()=="back","整批预付中失焦，松手不扣款且焦点回到先不订")
	if not s.market.inbound.is_empty(): return false
	var bill:Dictionary=s.market.waybill(s,"lumber")
	hit(cmd)
	g.command(cmd)
	check(s.day.cash==cash-bill.total and s.market.inbound==bill and _button(cmd)==null,"整批付款只能一次")
	await _picture("prepaid")
	return true

func _open()->bool:
	hit("market/freight:charter")
	_form=g.panel.card.get_meta("freight_surface",null)
	check(_form is Book,"在原通话中摊开拼舱单")
	return _form is Book

func _orders()->bool:
	var s=g.s
	var cash:int=s.day.cash
	if not _open(): return false
	var f=_form
	check(f.has_focus() and not f.price.visible and f.layout.is_empty(),"摊开拼舱单不先替老雷装货")
	for kind in C.LOTS:
		var w:=Book.T.print_face().get_string_size(s.inv.info(kind).name,0,-1,Book.T.px(Book.T.BODY)).x
		check(w<=f.rows.size.x-260,"样品名不裁字 "+s.inv.info(kind).name)
	await _picture("hold")
	var c:=_sample(3)
	var at:=_slot(0,0)
	_pointer(c,true)
	_move(at)
	click(at,MOUSE_BUTTON_WHEEL_DOWN)
	check(f.held=="cloth" and f.turn==1 and f.layout.is_empty(),"滚轮旋转空缺形货物，松手之前不占格")
	if _style=="plain": await _picture("turn")
	click(at,MOUSE_BUTTON_WHEEL_UP)
	check(f.turn==0,"滚轮反向转回")
	_pointer(at,false)
	check(C.occupied(s.inv,f.layout).size()==3,"布卷占三格，折角不能误放物品")
	if _style=="plain": await _picture("fold")
	_pointer(at,true)
	key(KEY_ESCAPE)
	_pointer(at,false)
	check(f.held=="" and f.layout.size()==1 and g.panel.arg=="freight:charter","取消拖动还原布卷")
	click(at,MOUSE_BUTTON_RIGHT)
	_drag(_sample(0),Vector2(32,250))
	check(f.layout.is_empty() and f.held=="","松在纸外不装货")
	_drag(_sample(0),at)
	var saved:Dictionary=f.layout.duplicate(true)
	check(saved=={"turntable":[0,0,0]} and not f.price.disabled and on_screen("预付后不能退单"),"拿起唱片机放下，原货单与预付同步")
	var old:String=f.price.get_meta("intent","")
	_pointer(_slot(2,1),true)
	_move(_slot(0,2))
	g.command(old)
	g._background(true)
	check(f.layout==saved and f.held=="" and f._armed.is_empty() and not f.can_process(),"失焦将已装货放回原格，收起手中报价")
	g._background(false)
	_pointer(_slot(0,2),false)
	check(f.layout==saved and s.day.cash==cash,"切回不落货不付款")
	_drag(_slot(0,1),_sample(0))
	check(f.layout.is_empty() and not f.price.visible,"把唱片机拖回货单撤销")
	g.command(old)
	check(s.market.inbound.is_empty(),"上一个摆法的付款不能重用")
	_bindings()
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_X)
	check(f.held=="scrap_radio" and f.turn==1,"手柄选货转向")
	_pad(JOY_BUTTON_A)
	check(f.layout=={"scrap_radio":[0,0,1]},"手柄放货")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_B)
	check(f.held=="" and f.layout.size()==1,"手柄取消拿起")
	_pad(JOY_BUTTON_Y)
	check(f.layout.is_empty(),"手柄原位卸货")
	_drag(_sample(0),at)
	_drag(_sample(3),at)
	check(f.held=="" and f.layout==saved and f.status.text!="","重叠不覆盖原货")
	key(KEY_2)
	key(KEY_ENTER)
	check(f.held=="scrap_radio" and f.price.disabled and f.layout==saved,"重叠可重新选格，不能付款")
	for code in [KEY_DOWN,KEY_DOWN,KEY_ENTER,KEY_6,KEY_DOWN,KEY_DOWN,KEY_RIGHT,KEY_RIGHT,KEY_ENTER]: key(code)
	check(C.occupied(s.inv,f.layout).size()==9 and f.held=="","唱片机、收音机、铜线装满九格")
	var full:Dictionary=f.layout.duplicate(true)
	var code:=C.encode(full)
	var bill:=C.invoice(s.inv,code,9,C.grade(s,9))
	check(f.total==bill.total and s.day.cash==cash and on_screen("运费 5 G"),"货款加单次运费，未付款不扣")
	await _picture("packed")
	key(KEY_7)
	check(f.held=="cord" and "舱满" in f.status.text and f.price.disabled,"舱满仍能拿起别的货比较")
	await _picture("blocked")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(f.layout==full and f.total==bill.total and not f.price.disabled,"塞满后再放无效，取消恢复原单")
	click(_slot(2,2),MOUSE_BUTTON_RIGHT)
	check(not f.layout.has("wire") and f.total==bill.total-bill.prices.wire,"右击原格卸下铜线")
	_drag(_sample(5),_slot(2,2))
	check(f.layout==full and f.total==bill.total,"重新装回同格，不重收运费")
	g.command(old)
	check(s.market.inbound.is_empty() and s.day.cash==cash,"多装两件后旧报价作废")
	var cmd:String=f.price.get_meta("intent","")
	var pos:Vector2=f.price.get_global_rect().get_center()
	_pointer(pos,true)
	g._background(true)
	g.command(cmd)
	check(s.day.cash==cash and f._armed=="","拼舱预付失焦立即收手")
	g._background(false)
	_pointer(pos,false)
	check(f.has_focus() and f.layout==full and s.market.inbound.is_empty(),"松开旧付款不生效，草稿还在")
	s.day.cash=1
	click(pos)
	check(s.market.inbound.is_empty() and s.day.cash==1 and f.price.disabled and on_screen("还差"),"余额变化不能照旧预付")
	s.day.cash=cash
	key(KEY_ESCAPE)
	check(g.panel.arg=="freight" and s.market.inbound.is_empty() and s.market.last_load=="","退出整单不留存")
	if not _open(): return false
	f=_form
	check(f.layout.is_empty() and f.total==0,"重进不保留未付草稿")
	if _style=="plain":
		_drag(_sample(0),at)
		_pointer(pos,true)
		g.command("pause")
		_pointer(pos,false)
		g.command(old)
		check(g.paused and s.market.inbound.is_empty() and s.day.cash==cash,"暂停后松手和旧报价均不能付款")
		key(KEY_ESCAPE)
		check(not g.paused and not g.panel.visible,"离开暂停，没有挂在手上的支付")
		key(KEY_P)
		hit("phone")
		for digit in [KEY_0,KEY_5,KEY_ENTER]: key(digit)
		hit("market/freight")
		if not _open(): return false
		f=_form
	for kind in full:
		var spot:Array=full[kind]
		_drag(_sample(C.LOTS.find(kind)),_slot(spot[0],spot[1]))
	check(f.layout==full and f.total==bill.total,"鼠标独立完成同一摆法")
	key(KEY_TAB)
	check(f.price.has_focus(),"Tab 只从货单到付款")
	if _style=="plain": key(KEY_ENTER)
	elif _style=="ink": _pad(JOY_BUTTON_A)
	else: click(pos)
	g.command(cmd)
	check(s.market.inbound==bill and s.day.cash==cash-bill.total and s.market.last_load==code,"按可见货价和运费只结一次")
	if s.market.inbound!=bill: return false
	check(on_screen("已付") and not _button(cmd),"付款后只留回执")
	await _picture("receipt")
	return true

func _bindings()->void:
	var f=_form
	var keys:=Keys.dump()
	check(Keys.rebind(KEY_R,KEY_Z)=="" and Keys.rebind(KEY_E,KEY_V)=="" and Keys.rebind(KEY_1,KEY_8)=="","临时改绑")
	key(KEY_1)
	key(KEY_E)
	check(f.held=="","改绑后旧拿取键失效")
	key(KEY_8)
	key(KEY_R)
	check(f.held=="turntable" and f.turn==0,"改绑后数字拿取，旧旋转键失效")
	key(KEY_Z)
	check(f.turn==1,"改绑后旋转")
	key(KEY_V)
	check(f.layout=={"turntable":[0,0,1]},"改绑后放下")
	key(KEY_DELETE)
	check(f.layout.is_empty(),"键盘整件卸下")
	Keys.restore(keys)

func _receipt()->bool:
	var s=g.s
	var paid:Dictionary=s.market.inbound.duplicate(true)
	s.day.day=8
	s.market._arrival(s)
	g.show_page("market","freight")
	check(on_screen("明天") and s.inv.list_at("freight").is_empty() and s.market.inbound==paid,"明天靠岸，货没提前到柜")
	s.day.day=9
	s.market._arrival(s)
	s.market._arrival(s)
	g.show_page("market","freight")
	check(on_screen("已到南堤托运柜") and not _button("market/freight:charter") and s.market.inbound.is_empty(),"到货电话只报托运柜，没有远程收货")
	await _picture("landed")
	var goods:Array=s.inv.list_at("freight")
	var stowed:=C.unpack(s.inv,paid.code)
	var cost:=0
	for item in goods:
		cost+=int(item.cost)
		check(item.q==paid.q and stowed[item.kind]==[item.x,item.y,item.rot],"货物实物品质、朝向、格子 "+item.kind)
	check(goods.size()==stowed.size() and cost==paid.total,"到港一次，实收件数和成本与预付相符")
	return await _collect(paid,goods[0].id)

func _settle()->void:
	g._sync(true)
	g.notice.hide()
	for i in 9: g.step(1./60.)

func _collect(paid:Dictionary,id:String)->bool:
	var s=g.s
	var p=g.panel
	var cash:int=s.day.cash
	p.clear()
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.day.raid="fresh"
	s.level=1
	s.feet=Vector2(305,615)
	_settle()
	check(s.enter("trail")=="","夜里从店门出发")
	if not s.away(): return false
	# 只跳过已由夜探路线套件覆盖的街段，进南堤、开补给箱和转到托运柜仍走正式输入。
	s.harbor.trail.arrive("silo")
	s.level=s.harbor.TrailRun.Layout.base("silo")
	s.feet=Vector2(608,765-150*s.level)
	s.harbor.TrailRun._land(s)
	_settle()
	check(g.world.nearby()=="path_site","粮仓外沿的南堤入口")
	key(KEY_E)
	check(s.harbor.area=="depot","从粮仓沿街进南堤 "+s.harbor.area)
	if s.harbor.area!="depot": return false
	s.level=1
	s.feet=Vector2(797,615)
	_settle()
	check(g.world.nearby()=="shipment","南堤下层补给船")
	key(KEY_E)
	check(p.page=="pack" and p.arg=="shipment","先开面前的补给箱 "+p.page+"/"+p.arg)
	if p.page!="pack": return false
	var box=p.pack
	check(box._other_hold()=="freight","从补给箱找到托运柜")
	if _style=="plain": await shot(_style+"-pier")
	key(KEY_PAGEUP)
	check(p.arg=="freight" and p.pack._loc=="freight","键盘翻到托运柜")
	if p.arg!="freight": return false
	box=p.pack
	click(box.get_global_transform()*box._manifest.get_center())
	check(p.arg=="shipment","点击箱口换回补给箱")
	box=p.pack
	click(box.get_global_transform()*box._manifest.get_center())
	check(p.arg=="freight","点柜名打开货柜")
	if p.arg!="freight": return false
	box=p.pack
	var item:Dictionary=s.inv.items[id]
	var grid:Dictionary=box._grids.freight
	var spot:Vector2=grid.area.position+Vector2(item.x+.5,item.y+.5)*grid.step
	_move(box.get_global_transform()*spot,false)
	box._process(.18)
	var facts:=preload("res://ui/item_text.gd").facts(s.inv,item)
	check(box._hover_id==id and box._hover_time>=.15 and facts[0].begins_with("品相 %d"%paid.q),"指到实货后才读得到品相 "+box._hover_id)
	await shot(_style+"-inspect")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(s.inv.items[id].loc=="freight" and p.page=="pack","拿起后取消，仍是原件")
	key(KEY_F)
	check(s.inv.list_at("freight").is_empty() and s.inv.items[id].loc=="bag","开柜亲手取货 "+str(s.inv.list_at("freight").size()))
	key(KEY_ESCAPE)
	check(s.day.cash==cash,"领货不二次扣款")
	if _style=="ink":
		s.finish(false)
		check(s.inv.list_at("freight").size()==paid.cargo.size() and s.inv.items[id].loc=="freight","未能撤出时仍可另夜来取原货")
		return true
	s.finish(true)
	s.day.day+=1
	s.day.hour=8
	s.day.raid="fresh"
	s.day.shop="fresh"
	_settle()
	key(KEY_P)
	hit("phone")
	for code in [KEY_0,KEY_5,KEY_ENTER]: key(code)
	hit("market/freight")
	if not _open(): return false
	check(_form.layout.is_empty() and _form._repeat_slip.visible,"取货后可选择沿用旧单，绝不代装")
	click(_form._repeat_slip.get_global_rect().get_center())
	var next_bill:=C.invoice(s.inv,paid.code,12,C.grade(s,12))
	check(_form.layout==C.unpack(s.inv,paid.code) and not _form._repeat_slip.visible and _form.total==next_bill.total,"照上回的摆法，按本船重新报价")
	key(KEY_ESCAPE)
	check(s.day.cash==cash and s.market.inbound.is_empty() and s.market.last_load==paid.code,"回看旧单后退出，不付下一船的钱")
	return true
