extends "res://tests/night_counter.gd"
## 同一张蓝印油布先和普通油布并排。做完后再与普通雨衣同屏，不能让原料和成衣同时存在。
const Goods=preload("res://shop/landed_goods.gd")
const Drawing=preload("res://ui/charcoal.gd")
const Indigo=preload("res://ui/indigo_goods.gd")
const Countertop=preload("res://ui/till_goods.gd")
const Desk=preload("res://ui/sort_goods.gd")
const Trip=preload("res://tests/pilot_approach.gd")
const Detail=preload("res://ui/item_text.gd")

func origin_checks()->void:
	for source in ["loc","home","landed_from"]:
		var item:={"kind":"oilskin","origin":"旧街"}
		item[source]=Goods.PRINT_BIN
		check(Drawing.study(item)=="oilskin","同箱普通布 "+source)
		item.origin=Goods.PRINT_SOURCE
		check(Drawing.study(item)==Indigo.ROLL and Desk._kind(item)==Indigo.ROLL,"同一匹蓝布 "+source)
	for blank in [{"kind":"oilskin","origin":Goods.PRINT_SOURCE},{"kind":"raincoat","origin":Goods.PRINT_COAT},{"kind":"raincoat","sewn":{"seams":80}}]:
		check(Drawing.study(blank)==blank.kind,"只有来历文字不算蓝印")
	for key in Indigo.CUTS:
		var base:String=key.get_slice("@",0)
		check(Countertop.size_for(key)==Countertop.size_for(base),"柜面占地不变 "+base)
		check(Countertop.Icons.model_key(key)==key,"保留款式 "+base)
		if DisplayServer.get_name()=="headless": continue
		var crop:=Rect2i(Indigo.CUTS[key])
		var pic:=Indigo.SHEET.get_image().get_region(crop)
		var bounds:=pic.get_used_rect()
		check(bounds.has_area() and bounds.size.x>=crop.size.x*.8 and bounds.size.y>=crop.size.y*.8,"蓝印取样 "+base)
		check(pic.get_pixel(0,0).a<.08 and pic.get_pixel(crop.size.x-1,crop.size.y-1).a<.08,"实物四周透底 "+base)

func inspect_pair(s,uid:String,label:String)->void:
	var before:Dictionary=s.inv.items.duplicate(true)
	var name:=Goods.title(before[uid],"")
	var kind:String=before[uid].kind
	var detail:=Detail.detail(s.inv.info(kind),before[uid])
	check("浪花" in detail and detail!=Detail.detail(s.inv.info(kind),{"kind":kind}),"对应原物纹样 "+name)
	g.show_page("pack","bag")
	await process_frame
	var panel=g.panel.pack
	panel._center_on(uid)
	click(panel._pointer)
	check(panel._focus_id()==uid,"选中 "+name)
	await shot("bag-"+label)
	key(KEY_V)
	check(g.panel.page=="inspect","拿近看 "+name)
	if g.panel.page=="inspect":
		await shot("close-"+label)
		if DisplayServer.get_name()!="headless":
			check(g.panel.get_child(0).accessibility_name==name,"朗读和画面同款 "+name)
		key(KEY_ESCAPE)
		check(g.panel.pack._focus_id()==uid and s.inv.items==before,"回原格 "+name)
	g.panel.clear()

func marked(n:int)->void:
	var card:Control=g.panel.card
	var labels:=card.find_children("*","Label",true,false)
	check(labels.any(func(l):return l.text=="本单已标 %d 件"%n),"整单标记只数所选件数 "+str(n))
	check(not labels.any(func(l):return "2 / 1 件" in l.text),"标记时不把现货混成勾选数")
	var back:=card.find_children("*","Button",true,false).filter(func(b): return b.get_meta("intent","")=="back")
	check(back.size()==1 and back[0].text=="×","标记页只留右上关闭")

func reserve(s,uid:String,plain:String)->void:
	var orders:Dictionary=s.market.orders
	s.market.orders={"post":{"id":"post","name":"雨巷邮局","kind":"raincoat","min_q":40,"qty":1,"deposit":0,"total":72,"due":s.day.day+1}}
	g.show_page("market","tags:post:0:0")
	marked(0)
	var blue:=button("order_item/"+uid)
	var other:=button("order_item/"+plain)
	check(blue!=null and Goods.PRINT_COAT in blue.accessibility_name,"标记时可辨蓝衣")
	check(other!=null and Goods.PRINT_COAT not in other.accessibility_name,"普通雨衣沿用原名")
	if blue:
		press("order_item/"+uid)
		var chosen:Array=s.market.locked(s,s.market.orders.post)
		check(chosen.size()==1 and chosen[0].id==uid,"只标记这件长雨衣")
		marked(1)
		await shot("post-order")
		s.market.orders.post.lines=[{"kind":"raincoat","min_q":40,"qty":1},{"kind":"oilskin","min_q":1,"qty":1}]
		g.show_page("market","tags:post:0:0")
		var frame:Rect2=g.panel.card.get_global_rect()
		press("market/tags:post:1:0")
		check(g.panel.card.get_global_rect()==frame,"同单切页时页签不跳")
		marked(1)
		check(button("order_item/"+uid)==null,"第二项油布不混入已标记的雨衣")
		press("market/tags:post:0:0")
		press("order_item/"+uid)
		check(s.market.locked(s,s.market.orders.post).is_empty(),"取消标记")
		marked(0)
		key(KEY_ESCAPE)
		check(g.panel.page=="market" and g.panel.arg=="counter","退出标记回到原单")
	g.panel.clear()
	s.market.orders=orders

func ship(s,uid:String,plain:String)->void:
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.level=1
	s.feet=Vector2(624,615)
	s.day.cash=800
	g._sync(true)
	settle()
	await reserve(s,uid,plain)
	check(s.inv.equip(plain)=="","穿上黄雨衣，只剩蓝衣可送")
	check(s.inv.items[uid].loc=="bag","出门带上的是蓝衣")
	check(s.inv.unequip("躯干")=="","放回黄雨衣")
	var before:Dictionary=s.inv.items.duplicate(true)
	check(Trip.visit(g,"R") and Trip.meet(g),"在苇湾登岸，走到秋婶面前")
	if g.panel.page!="quay": return
	var table=g.panel.card.trade
	check(uid in table.items and Goods.PRINT_COAT in table._name(uid),"蓝印随上岸原件")
	check(Goods.PRINT_COAT not in table._name(plain),"普通衣不冒认")
	await shot("ship-stock")
	check(Trip.offer(g,uid),"递出蓝衣")
	check(table.quote and table.quote.item.id==uid and Drawing.study(table.quote.item)==Indigo.COAT,"报价仍是这件蓝衣")
	check(Goods.PRINT_COAT in table._talk and Goods.PRINT_COAT in table._name("return"),"货名与原件相符")
	await shot("ship-load")
	key(KEY_ESCAPE)
	check(not table.quote and s.inv.items==before and s.day.cash==800,"拿回蓝衣不扣钱货")
	key(KEY_ESCAPE)
	check(Trip.visit(g,"") and s.inv.items==before and s.day.cash==800,"自己把原件带回家")
	await shot("ship-return")

func review_pair(s)->void:
	g.command("new")
	g.panel.clear()
	g.s=s
	g.world.s=s
	g.hud.s=s
	g.panel.s=s
	var big:="--large" in OS.get_cmdline_user_args()
	g._apply_access({"large":big,"ink":big,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	check(not g.world.markers and not g.world.show_keys,"关掉现场标记和按键")
	var cloth:String=s.inv.add("oilskin","bag",82,Goods.PRINT_SOURCE)
	var plain:String=s.inv.add("oilskin","bag",82,"旧街",1)
	var cord:String=s.inv.add("cord","bag",82,"旧街")
	var coat:String=s.inv.add("raincoat","bag",82,"旧街")
	check("" not in [cloth,plain,cord,coat],"同品相两卷布、普通衣和棉绳")
	if "" in [cloth,plain,cord,coat]: return
	s.inv.items[cloth].landed_from=Goods.PRINT_BIN
	s.inv.items[plain].landed_from=Goods.SLUICE
	g._sync(true)
	settle()
	var plan:=Sort.quote(s,cloth,"pack")
	var regular:=Sort.quote(s,plain,"pack")
	check(plan.get("printed",false) and Desk._output(plan)==Indigo.COAT,"蓝印成衣预览")
	check(regular and Desk._output(regular)=="raincoat","普通款不换图")
	await inspect_pair(s,cloth,"roll")
	check(Sort.commit(s,plan)=="" and not s.inv.items.has(cloth) and not s.inv.items.has(cord),"按原件耗料一次")
	var result:Array=s.inv.owned().filter(func(i):return i.get("printed",false))
	check(result.size()==1,"只有一件蓝衣")
	if result.size()!=1: return
	var uid:String=result[0].id
	var after=copy(s)
	check(after.inv.items.has(uid) and Drawing.study(after.inv.items[uid])==Indigo.COAT,"续玩后仍是蓝衣")
	check(Drawing.study(s.inv.items[coat])=="raincoat" and Drawing.study(s.inv.items[plain])=="oilskin","未选中的两件原样保留")
	await inspect_pair(s,uid,"coat")
	await ship(s,uid,coat)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	origin_checks()
	var s=opening(7)
	take_home(s)
	await review_pair(s)
	g.queue_free()
	await process_frame
	print("Indigo goods ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<48))
