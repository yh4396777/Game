extends SceneTree
## Real input in an isolated shop. Add -- --shots to capture the order drawer.
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Supply=preload("res://shop/supplies.gd")
const Cabinet=preload("res://ui/delivery.gd")
const Gesture=preload("res://tests/shop_gesture.gd")
var g
var checks:=0
var failed:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(why)

func press(at:Vector2,state:bool,button:=MOUSE_BUTTON_LEFT,ctrl:=false) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.pressed=state
	e.button_index=button
	e.ctrl_pressed=ctrl
	root.push_input(e,true)

func key(code:int,ctrl:=false) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	event.ctrl_pressed=ctrl
	root.push_input(event,true)

func move(at:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	root.push_input(e,true)

func tap(at:Vector2,button:=MOUSE_BUTTON_LEFT,ctrl:=false) -> void:
	press(at,true,button,ctrl)
	press(at,false,button,ctrl)

func drag(a:Vector2,b:Vector2) -> void:
	press(a,true)
	move(b)
	press(b,false)

func hit(box,key:String) -> void:
	var b:Button=box.buttons[key]
	check(b.is_visible_in_tree() and not b.disabled,key+" enabled")
	tap(b.get_global_rect().get_center())

func shot(label:String,hover_box:Cabinet=null) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	await process_frame
	if hover_box:
		move(point(hover_box,1))
		hover_box._process(.16)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/delivery-"+label+".png")==OK,"capture "+label)

func point(box:Cabinet,id:int) -> Vector2:
	var item:Dictionary=box.rows[id]
	return box.clip.position+box._origin(item)+(Vector2(box._cells(item)[0])+Vector2(.5,.5))*box.step-Vector2(0,box.top)

func _menu_reset(box:Cabinet,pos:Vector2)->void:
	var rows:Array=g.s.flow.deliveries.duplicate(true)
	var inventory:Dictionary=g.s.inv.dump().duplicate(true)
	tap(pos,MOUSE_BUTTON_RIGHT)
	var top:=box.menu.position+Vector2(42,23)
	var bottom:=top+Vector2(0,52)
	var first:Dictionary=box.rows[box.cursor]
	var origin:=box.clip.position+box._origin(first)-Vector2(0,box.top)
	for cell in box._cells(first):
		check(not box.menu.intersects(Rect2(origin+Vector2(cell)*box.step,Vector2.ONE*box.step)),"去向菜单避开面包的每个占格")
	press(top,true)
	key(KEY_ENTER)
	check(box.menu.has_area() and rows==g.s.flow.deliveries,"按住未放，回车也不代收")
	move(bottom)
	press(bottom,false)
	check(not box.menu.has_area() and rows==g.s.flow.deliveries,"松在另一行不改去向")
	tap(pos,MOUSE_BUTTON_RIGHT)
	drag(top,Vector2(25,80))
	check(not box.menu.has_area() and rows==g.s.flow.deliveries,"拖出后松手取消")
	tap(pos,MOUSE_BUTTON_RIGHT)
	check(not box.buttons.bag.visible and not box.buttons.stock.visible and "放随身包" in box.accessibility_description,"菜单接管去向和朗读，只留一套按钮")
	tap(box.buttons.bag.get_global_rect().get_center())
	check(not box.menu.has_area() and rows==g.s.flow.deliveries and box.buttons.bag.visible and box.buttons.stock.visible,"菜单外点一次不穿到箱底，原操作恢复")
	for lost in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT,Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		tap(pos,MOUSE_BUTTON_RIGHT)
		press(top,true)
		box.notification(lost)
		press(top,false)
		check(not box.menu.has_area() and rows==g.s.flow.deliveries,"失焦后松手不取货")
	key(KEY_MENU)
	key(KEY_DOWN)
	key(KEY_ESCAPE)
	check(not box.menu.has_area() and rows==g.s.flow.deliveries and inventory==g.s.inv.dump(),"大字菜单取消仍在原格")

func _grip()->void:
	var s=g.s
	g._apply_access({"large":true,"ink":true,"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	g.panel.instant=true
	s.day.shop="closed"
	var initial:int=s.day.cash
	var serial:int=s.flow.supply_serial
	check(Supply.checkout(s,["raw","wood"],serial)=="","下单带缺角的水壶和长木板")
	if s.flow.deliveries.is_empty(): return
	var paid:=initial-Supply.FREIGHT-int(Supply.STOCK.raw)-int(Supply.STOCK.wood)
	check(s.day.cash==paid,"只在下单时付钱")
	s.day.day=s.flow.deliveries.front().eta
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(1113,615)
	g._sync(true)
	for i in 64: g.step(1./60.)
	check(Gesture.walk(g,"delivery"),"关提示后从一楼走到配送箱")
	Gesture.tap(g,KEY_E)
	await process_frame
	var box:Cabinet=g.panel.get_node_or_null("DeliveryBox")
	check(box!=null,"靠近箱子按 E")
	if not box: return
	var id:=serial+1
	var rows:Array=s.flow.deliveries.duplicate(true)
	var water:Dictionary=box.rows[id]
	var inv:Dictionary=s.inv.dump().duplicate(true)
	var corner:=point(box,id)+Vector2(1,1)*box.step
	var target:=box.bag_grid.position+Vector2(2.5,2.5)*box.bag_step
	var edge:=box.bag_grid.position+Vector2.ONE*box.bag_step*.5
	check(box._cells(water).has(Vector2i.ONE),"水壶有右下握点")
	press(corner,true)
	move(corner+Vector2(47,0))
	check(box.drag=="carry" and box.grip==Vector2i.ONE and box.carry==id and not box.buttons.bag.visible,"抓到水壶，没出箱也跟手")
	await shot("lift")
	move(edge)
	check(not Supply.can_place(s,water,box._bag_cell(),box.rotation_id).is_empty(),"右下角对准包口时左上格越界")
	await shot("blocked")
	press(edge,false)
	check(rows==s.flow.deliveries and s.inv.dump()==inv and s.day.cash==paid,"越界不改成自动塞包")
	press(corner,true)
	move(target)
	key(KEY_R)
	check(box.grip==Vector2i(0,1) and box.rotation_id==1,"转动仍握着同一个角")
	key(KEY_F)
	check(box.grip==Vector2i.ONE and box.rotation_id==7 and box._bag_cell()==Vector2i(1,1),"镜像沿当前屏幕横向翻")
	key(KEY_ESCAPE)
	press(target,false)
	check(rows==s.flow.deliveries and s.inv.dump()==inv and box.buttons.bag.visible,"松手前取消保留原样")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.day.cash==paid,"退出不领货")
	Gesture.tap(g,KEY_E)
	await process_frame
	box=g.panel.get_node_or_null("DeliveryBox")
	if not box:
		check(false,"重访配送箱")
		return
	check(box.rows[id]==water and box.rows.size()==2,"重访水壶在原格")
	press(corner,true)
	move(target)
	key(KEY_R)
	key(KEY_F)
	check(Supply.can_place(s,water,box._bag_cell(),box.rotation_id)=="","这一格转过来后确实放得下")
	await shot("direct")
	press(target,false)
	var items:Array=s.inv.list_at("bag").filter(func(item):return item.kind=="raw")
	check(items.size()==1 and box.rows.keys()==[id+1] and s.day.cash==paid,"松手只取水壶一次，无二次确认")
	if items:
		var item:Dictionary=items.front()
		check(Vector2i(item.x,item.y)==Vector2i(1,1) and Cabinet.Grid.orientation(item)==7 and item.cost==Supply.STOCK.raw,"原水壶的朝向、格位和进价都保留")
	press(target,false)
	g.command("receive/"+str(id))
	check(s.flow.deliveries.size()==1 and s.day.cash==paid,"重复松手与过期指令无效")
	await shot("landed")
	key(KEY_MENU)
	key(KEY_ENTER)
	check(not g.panel.visible and s.inv.count_kind("wood")==1 and s.day.cash==paid,"最后一件用菜单键直接收进包，未重复付运费")

func _quote() -> void:
	var s:=Session.new()
	s.new_game(72)
	s.flow.stage="trading"
	s.flow.rank=2
	s.day.day=12
	s.day.cash=5000
	s.market.flags.city_seed=120
	var goods:=["tester","tester","tester"]
	check(Supply.add_error(s,goods,"tester")!="" and Supply.add_error(s,goods,"relic")!="","限供和未取得联系的货物不能加入清单")
	check(Supply.checkout(s,goods+["tester"],0)!="" and s.day.cash==5000 and s.flow.deliveries.is_empty(),"清单结算重新校验限供")
	s.day.day=14
	check(Supply.arrival(s,["water"])==15 and Supply.arrival(s,["tester","water"])==18,"工业件和港口货合箱遇到停工")
	for day in range(31,361):
		var event:Dictionary=s.market.events(day).get("strike",{})
		if event.is_empty(): continue
		s.day.day=day-1
		var eta:=Supply.arrival(s,["water_small"])
		check(eta==event.end+1 and Supply.arrival(s,["metal"])==day,"次月起提前核对停运，只影响港口货")
		check(Supply.checkout(s,["water_small","meal"],0)=="" and s.day.cash==4930,"两件货只扣一次运费")
		s.day.day=day
		Supply.update_transit(s)
		check(s.flow.deliveries.all(func(row):return row.eta==eta),"首月后付款的预报日与运单一致")
		break
	check(s.flow.supply_serial==2,"找到跨月停工日期")
	var large:=[]
	for i in 11: large.append_array(["wood","metal"])
	var first:="明天"
	check(Supply.checkout(s,large,2)=="" and first in Supply.add_error(s,[],"meal"),"未到货时显示最早可腾空的日期")
	s.day.day+=1
	check("先领到货" in Supply.add_error(s,[],"meal"),"已有可领取货物后提示先取货")

func run() -> void:
	_quote()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	var s=g.s
	var f=s.flow
	f.stage="trading"
	f.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	check(Supply.checkout(s,["water_small","milk","water_small"],0)=="","order one")
	check(Supply.checkout(s,["bread","juice"],3)=="","same date, separate order")
	check(Supply.checkout(s,["tester"],5)=="","longer lead time")
	s.day.day=10
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	g.interact("delivery")
	await process_frame
	var box:Cabinet=g.panel.get_node_or_null("DeliveryBox")
	check(box!=null and box.orders.size()==2 and box.rows.keys()==[1,2,3],"only two arrived boxes")
	if not box: quit(1); return
	check(box.orders.has("4") and not box.orders.has("6"),"in transit excluded")
	check(root.gui_get_focus_owner()==box,"grid initially focused")
	check(box.buttons.stock.text=="放售货柜" and box.buttons.bag.text=="放随身包" and "330 mL" in box.buttons.stock.accessibility_name,"收货时明确去向和规格")
	await shot("normal")
	key(KEY_RIGHT)
	check(box.cursor==2 and box.hover==2,"keyboard inspects second parcel")
	key(KEY_SPACE)
	key(KEY_SPACE)
	check(box.cursor==-1 and not box.buttons.bag.visible,"empty selection cannot collect")
	key(KEY_RIGHT)
	key(KEY_MENU)
	check(box.menu.has_area(),"keyboard menu on water")
	key(KEY_DOWN)
	check(box.point.y-box.menu.position.y>=52 and "放售货柜" in box.accessibility_description,"keyboard menu stock focus")
	key(KEY_ESCAPE)
	check(not box.menu.has_area() and g.panel.visible,"escape closes menu first")
	key(KEY_PAGEDOWN)
	check(box.rows.keys()==[4,5],"keyboard next order")
	key(KEY_PAGEUP)
	check(box.rows.keys()==[1,2,3],"keyboard previous order")
	move(point(box,1))
	box._process(.16)
	check(box.hover==1 and box.elapsed>=.15,"water details after hover")
	await shot("bottle",box)
	move(box.clip.position+Vector2(400,100))
	hit(box,"next")
	check(box.rows.keys()==[4,5],"second box")
	g.command("receive/1")
	check(f.deliveries.size()==6,"cannot collect previous box by stale command")
	hit(box,"prev")
	check(box.rows.keys()==[1,2,3],"previous box")
	var initial:Dictionary=f.deliveries[1].duplicate(true)
	for i in 23: check(s.inv.add("water_small","kitchen",50,"店内")!="","fill ordinary cabinet")
	var begin:=box.clip.position+Vector2(1,1)
	var finish:=begin+Vector2(3*box.step-2,box.step-2)
	drag(begin,finish)
	check(box.selected==[1,2,3],"box select actual cells")
	var grams:=0
	for uid in box.selected: grams+=s.inv.grams_of(box.rows[uid])
	check(box.weight==preload("res://ui/item_text.gd").weight(grams) and box.buttons.bag.accessibility_description==box.weight,"所选实物合重与朗读一致")
	await shot("selection")
	hit(box,"stock")
	check(f.deliveries.size()==5 and s.inv.list_at("kitchen").size()==24,"first item fits")
	check("已放入 1 件" in g.notice.text and "剩余 2 件" in g.notice.text,"partial receipt counts")
	check("改装随身包" in g.notice.text,"柜满时指出可用的随身包")
	await shot("partial")
	check(s.inv.list_at("shelf").is_empty() and s.inv.list_at("bag").is_empty(),"no display or bag auto-fill")
	check(f.deliveries[0]==initial and box.selected==[2,3],"remaining items keep cells and selection")
	var clone:=Session.new()
	check(clone.restore(JSON.parse_string(JSON.stringify(s.dump()))) and clone.flow.deliveries.front()==initial,"partial box reload")
	s.feet.x=500
	g.command("receive/2,3")
	check(f.deliveries.size()==5,"remote receipt blocked")
	s.feet.x=preload("res://shop/supplies.gd").DELIVERY_X
	hit(box,"bag")
	check(s.inv.list_at("bag").size()==2 and f.deliveries.size()==3 and box.order=="4","finished box removed, next shown")
	check(not box.buttons.next.visible and not box.buttons.prev.visible,"hide navigation on final arrived box")
	var min_corner:=box.window.end
	drag(min_corner-Vector2(5,5),min_corner-Vector2(170,220))
	check(box.window.size==Vector2(568,330),"resize from corner")
	g.panel.large_type=true
	g.show_page("delivery")
	box=g.panel.get_node("DeliveryBox")
	check(box.window.size==Vector2(568,330),"remembered layout")
	g.step(4.)
	await shot("large")
	var pos:=point(box,4)
	_menu_reset(box,pos)
	# 等待真帧时操作系统可能切走窗口。只在原货未动时重新点开，不能沿用消失的菜单坐标。
	for attempt in 3:
		tap(pos,MOUSE_BUTTON_RIGHT)
		check(box.menu.has_area(),"context menu")
		await shot("menu")
		if box.menu.has_area(): break
		check(box.rows.keys()==[4,5] and s.inv.count_kind("bread")==0,"拍照间失焦没带走面包")
	if not box.menu.has_area():
		check(false,"无法保持大字菜单打开")
		quit(1)
		return
	tap(box.menu.position+Vector2(42,23))
	check(box.rows.keys()==[5] and s.inv.count_kind("bread")==1,"context pickup")
	for item in s.inv.list_at("kitchen"): s.inv.remove(item.id)
	tap(point(box,5),MOUSE_BUTTON_RIGHT,true)
	check(s.inv.list_at("kitchen").size()==1 and s.inv.list_at("kitchen").front().kind=="juice","T11 Ctrl right-click restock")
	check(not g.panel.visible and f.deliveries.size()==1 and f.deliveries[0].uid==6,"all arrived boxes empty")
	g.command("receive_stock/5")
	check(s.inv.count_kind("juice")==1,"one transfer only")
	check(Supply.checkout(s,["fish","apple"],6)=="","one-day and four-day shelf lives")
	s.day.day=12
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	g.interact("delivery")
	await process_frame
	box=g.panel.get_node_or_null("DeliveryBox")
	check(box!=null and box.orders.size()==2,"reopen for newly arrived perishables")
	if not box: quit(1); return
	hit(box,"next")
	check(box.rows.keys()==[7,8] and not box.buttons.stock.visible,"expired fish cannot be restocked")
	tap(point(box,7),MOUSE_BUTTON_RIGHT)
	check(box.menu.size.y==52,"only take expired goods")
	tap(box.clip.position+Vector2(450,125))
	drag(box.clip.position+Vector2(1,1),box.clip.position+Vector2(box.step*6,box.step*2))
	check(box.selected==[7,8] and box.buttons.stock.visible,"partial mixed stock possible")
	hit(box,"stock")
	check(box.selected==[7] and not box.buttons.stock.visible and s.inv.count_kind("apple")==1,"only fresh apple moved")
	check("变质" in g.notice.text and not s.inv.count_kind("fish"),"explain expired remainder")
	hit(box,"bag")
	check(s.inv.count_kind("fish")==1 and box.rows.keys()==[6],"take spoiled food without selling")
	key(KEY_ENTER)
	check(not g.panel.visible and f.deliveries.is_empty() and s.inv.count_kind("tester")==1,"enter collects last item and closes")
	check(Supply.checkout(s,["packaging","packaging"],8)=="","manual transfer order")
	s.day.day+=1
	g._sync(true)
	g.interact("delivery")
	await process_frame
	box=g.panel.get_node("DeliveryBox")
	check(box.bag_visible,"detached bag")
	key(KEY_TAB)
	check(not box.bag_visible,"independent close")
	key(KEY_TAB)
	check(box.bag_visible,"independent reopen")
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	while s.inv.add("cup","bag",50,"试装")!="": pass
	key(KEY_ENTER)
	check("改放售货柜" in g.notice.text and box.rows.size()==2,"包满时指出空闲售货柜，不擅自转移")
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	var cell:=box.bag_grid.position+Vector2(3.5,2.5)*box.bag_step
	var source:=point(box,9)
	press(source,true)
	move(cell)
	tap(cell,MOUSE_BUTTON_RIGHT)
	check(box.carry==9 and box.rows.keys()==[9,10],"拖着原件时右键的松开不投递")
	key(KEY_ESCAPE)
	press(cell,false)
	check(box.carry<0 and box.drag=="" and box.rows.keys()==[9,10],"手还未放开时取消，旧松手作废")
	press(source,true)
	move(cell)
	box.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	press(cell,false)
	check(box.carry<0 and box.rows.keys()==[9,10] and s.inv.list_at("bag").is_empty(),"拖到空格后失焦，货留在原格")
	drag(point(box,9),cell)
	check(s.inv.list_at("bag").size()==1 and box.rows.keys()==[10],"drag one unit")
	if s.inv.list_at("bag"):
		var item:Dictionary=s.inv.list_at("bag")[0]
		check(item.x==3 and item.y==2 and item.cost==8,"drag to exact selected cell")
	var before:Dictionary=s.inv.dump()
	drag(point(box,10),cell)
	check(s.inv.dump()==before and box.rows.keys()==[10],"occupied cell refuses manual drop")
	drag(point(box,10),cell+Vector2(0,box.bag_step))
	check(not g.panel.visible and s.inv.count_kind("packaging")==2,"last hand-carried item closes box")
	await _grip()
	g.queue_free()
	await process_frame
	print("Delivery 019 ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<72))
