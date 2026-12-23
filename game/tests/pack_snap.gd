extends "res://tests/consumption_ui.gd"
## 经过视口分发按下、移动、松手，覆盖两个不同缩放的窗口。只用内存会话。
const Grid=preload("res://pack/grid.gd")

func _fresh(loc:="kitchen")->void:
	s=Session.new()
	s.new_game(820)
	s.flow.stage="trading"
	s.flow.rank=4
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(Pack.Places.SHOP.kitchen[0],615)
	if loc=="store":
		s.inv.built=true
		s.inv.store_pages=2
		s.facilities.expansions.base=true
		s.level=0
		s.feet.x=534
	panel.setup(s.inv,loc,"副柜",T.FONT)
	panel.connect_actions(s,Callable())
	if loc=="kitchen":
		panel._windows.bag.scale=1.15
		panel._windows.kitchen.scale=.8
		panel._layout_windows()

func _point(loc:String,x:int,y:int)->Vector2:
	var grid:Dictionary=panel._grids[loc]
	return grid.area.position+(Vector2(x,y)+Vector2(.5,.5))*grid.step

func _put(kind:String,loc:String,x:int,y:int,turn:=0)->String:
	var id:String=s.inv.add(kind,loc,55,"旧街")
	check(id!="" and s.inv.move(id,loc,x,y,turn)=="","放置 "+kind)
	return id

func _button(at:Vector2,down:bool,shift:=false)->void:
	var ev:=InputEventMouseButton.new()
	ev.position=at
	ev.global_position=at
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=down
	ev.shift_pressed=shift
	root.push_input(ev,true)

func _move(at:Vector2,shift:=false)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.global_position=at
	ev.relative=at-panel._pointer
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	ev.shift_pressed=shift
	root.push_input(ev,true)

func _drag_to(id:String,at:Vector2,grip:=Vector2i.ZERO,shift:=false)->void:
	var it:Dictionary=s.inv.items[id]
	var pos:=Vector2i(it.x,it.y)+grip-panel._offset(it.loc)
	var origin:=_point(it.loc,pos.x,pos.y)
	_button(origin,true)
	check(panel._held==id and panel._drag and panel._grip==grip,"鼠标抓住实物 "+it.kind)
	_move((origin+at)*.5)
	_move(at,shift)

func _release(id:String,at:Vector2,dest:String)->void:
	var plan:=panel._placement(dest)
	check(plan.error=="" and panel._hit()==dest,"预览可放 "+dest)
	var before:=commits
	_button(at,false)
	var it:Dictionary=s.inv.items[id]
	check(it.loc==dest and Vector2i(it.x,it.y)==plan.anchor and Grid.orientation(it)==plan.rot,"落位和预览一致")
	check(s.inv.occupied(dest).get(panel._cell(dest))==id,"指针仍压住实物")
	_button(at,false)
	check(commits==before+1 and panel._held=="","重复松手只移动一次")

func _corners()->void:
	_fresh()
	var food:=_put("beef","bag",0,0)
	_put("cup","kitchen",1,1)
	_put("screw","kitchen",3,1)
	var slot:=_point("kitchen",2,1)
	var snapshot:Dictionary=s.inv.items.duplicate(true)
	_drag_to(food,slot)
	check(panel._placement("kitchen").rot%2==1 and panel._rot==0,"仅在窄缝中竖放")
	check(s.inv.items==snapshot,"预览不移动实物")
	await _shot("snap-gap")
	_move(_point("kitchen",0,3))
	check(panel._placement("kitchen").rot==0,"回到宽处自动恢复手里朝向")
	_move(slot)
	_release(food,slot,"kitchen")
	var edge:=_point("bag",4,3)
	_drag_to(food,edge)
	var fit:=panel._placement("bag")
	check(fit.rot%2==1 and fit.anchor==Vector2i(4,2),"右下角上移一格，保留竖向")
	await _shot("snap-edge")
	_release(food,edge,"bag")
	var board:=_put("wood","kitchen",0,3)
	var right:=_point("bag",4,0)
	_drag_to(board,right)
	check(panel._placement("bag").anchor==Vector2i(1,0),"长木条最右贴边")
	_release(board,right,"bag")
	var reversed:=_point("kitchen",0,0)
	_drag_to(board,reversed,Vector2i(3,0))
	check(panel._placement("kitchen").anchor==Vector2i.ZERO,"抓长木条另一头压左沿")
	_release(board,reversed,"kitchen")
	var corner:=_put("raw","bag",0,0,4)
	var lower:=_point("kitchen",5,3)
	_drag_to(corner,lower,Vector2i(1,0))
	check(panel._placement("kitchen").rot==4,"不对称物件保留原镜像")
	_release(corner,lower,"kitchen")
	var state:=s.inv.dump()
	check(s.inv.restore(JSON.parse_string(JSON.stringify(state))) and s.inv.dump()==state,"存读保留实际落位")

func _reject()->void:
	_fresh()
	var uid:=_put("beef","bag",0,0)
	_put("cup","kitchen",1,1)
	_put("screw","kitchen",3,1)
	var slot:=_point("kitchen",2,1)
	var original:Dictionary=s.inv.items.duplicate(true)
	_drag_to(uid,slot)
	_key(KEY_R)
	var plan:=panel._placement("kitchen")
	check(plan.rot%2==0 and plan.error!="","从可见竖向预览手转回横向，不能再自动转回")
	await _shot("snap-manual")
	_button(slot,false)
	check(s.inv.items==original,"手转后碰撞回原位")
	for at in [Vector2(30,800),_point("kitchen",3,1),slot]:
		_drag_to(uid,at)
		if at==slot: panel._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_button(at,false)
		check(s.inv.items==original and panel._held=="","留白、指向别件或失焦不移动")
	_drag_to(uid,slot)
	_key(KEY_ESCAPE)
	_button(slot,false)
	check(s.inv.items==original,"途中取消")
	_drag_to(uid,slot)
	s.level=2
	check(panel._placement("kitchen").error!="","柜子已不可达")
	_button(slot,false)
	check(s.inv.items==original,"松手再验位置权限")
	s.level=1
	_put("screw","kitchen",2,0)
	_put("screw","kitchen",2,2)
	_drag_to(uid,slot)
	check(panel._placement("kitchen").error!="","孤立空格不跳去远处")
	_button(slot,false)
	check(s.inv.items[uid]==original[uid],"孤立空格松手返回原格")
	_fresh()
	for xy in [Vector2i.ZERO,Vector2i(2,0),Vector2i(0,2)]: _put("metal","bag",xy.x,xy.y)
	var jug:=_put("water_large","kitchen",1,0)
	var edge:=_point("bag",4,3)
	_drag_to(jug,edge)
	check(panel._placement("bag").error=="超出 550 克","贴边不能绕过负重")
	_button(edge,false)
	check(s.inv.items[jug].loc=="kitchen" and s.inv.weight()==24000,"超重后原物和重量不变")

func _horizontal()->void:
	_fresh()
	var old:=T.large
	T.large=true
	panel._large=true
	panel._dark=true
	panel._surface=panel.StockGrid.surface(true)
	var light:=_put("flashlight","kitchen",0,0)
	_put("cup","bag",2,0)
	_put("screw","bag",2,2)
	var slot:=_point("bag",2,1)
	_drag_to(light,slot)
	check(panel._placement("bag").rot%2==1,"竖向手电遇横缝自动横放")
	await _shot("snap-horizontal-large")
	_release(light,slot,"bag")
	T.large=old
	panel._large=old
	panel._dark=false

func _shapes()->void:
	# 每种实物在原版及镜像的四个握向上，都应当能进入恰好相符的孔位。
	var done:={}
	var area:=Rect2i(0,8,7,7)
	var anchor:=Vector2i(1,9)
	for item:Dictionary in s.inv._catalog.values():
		var shape:String=item.shape
		if done.has(shape): continue
		done[shape]=true
		for rot in 8:
			var mask:=Grid.cells(shape,Grid.rotate(rot))
			var occupied:={}
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					var cell:=Vector2i(x,y)
					if cell-anchor not in mask: occupied[cell]="block"
			var fits:=true
			for grip in Grid.cells(shape,rot):
				var cursor:=anchor+Grid.rotate_grip(shape,rot,grip)
				var pose:=Grid.fit_at_pointer(area,occupied,shape,rot,grip,cursor)
				if pose.z<0 or (pose.z&4)!=(rot&4) or Vector2i(pose.x,pose.y)!=anchor:
					fits=false
					break
				for point in Grid.cells(shape,pose.z):
					if point not in mask: fits=false
			check(fits,"异形贴合，保留正反面 %s %d"%[shape,rot])

func _actions()->void:
	_fresh()
	var a:=_put("card","bag",0,0)
	var b:=_put("card","kitchen",0,0)
	var at:=_point("kitchen",0,0)
	_drag_to(a,at)
	_button(at,false)
	check(s.inv.stack(b).size()==2,"同类优先叠放")
	var cup:=_put("cup","bag",1,1)
	var gear:=_put("screw","kitchen",2,1)
	at=_point("kitchen",2,1)
	_drag_to(cup,at,Vector2i.ZERO,true)
	_button(at,false,true)
	check(s.inv.items[cup].loc=="kitchen" and s.inv.items[gear].loc=="bag","按 Shift 明确交换")
	var water:=_put("water","bag",0,0)
	_put("empty_bottle","kitchen",3,1)
	at=_point("kitchen",3,1)
	_drag_to(water,at)
	_button(at,false)
	check(is_instance_valid(panel._consumption) and panel._consumption._op=="pour","瓶对瓶仍询问分装")
	_key(KEY_ESCAPE)
	check(s.inv.items[water].loc=="bag" and s.inv.items[water].ml==500,"取消分装不扣水")
	_fresh()
	s.inv.extra_slots=1
	panel._layout_windows()
	var food:=_put("beef","kitchen",2,2)
	at=_point("bag",1,4)
	_drag_to(food,at)
	check(panel._placement("bag").error!="","扩展袋的空白部分不能承接物件")
	_button(at,false)
	at=_point("bag",0,4)
	_drag_to(food,at)
	check(panel._placement("bag").rot%2==1,"沿扩展袋窄口转向")
	_release(food,at,"bag")

func _pages()->void:
	_fresh("store")
	var uid:=_put("flashlight","store",0,0)
	var target:=_point("store",4,0)
	_drag_to(uid,target,Vector2i(0,1))
	_key(KEY_PAGEDOWN)
	_move(target)
	var placement:=panel._placement("store")
	check(panel._page==1 and placement.anchor==Vector2i(4,8),"翻页后的贴边点在当前页")
	_release(uid,target,"store")
	_drag_to(uid,_point("bag",0,0))
	_key(KEY_PAGEUP)
	_key(KEY_ESCAPE)
	_button(target,false)
	check(panel._page==1 and s.inv.items[uid].y==8,"取消跨页拖动还原页码和原位")

func _stash_original()->void:
	_fresh("barter")
	var uid:=_put("ledger","bag",0,0)
	s.inv.field.begin(s.inv,4)
	var destination:=_point("barter",4,3)
	for op in ["cancel","leave"]:
		_drag_to(uid,destination)
		_button(destination,false)
		check(s.inv.items[uid].loc=="bag" and not panel._stash.is_empty(),"放下原件先确认")
		panel._menu_action(op)
		if op=="cancel": check(s.inv.items[uid].loc=="bag" and not s.inv.field.warned,"取消保留原件")
	check(s.inv.items[uid].loc=="barter" and s.inv.items[uid].y==2 and s.inv.field.warned,"确认后按预览贴边")

func _run()->void:
	root.add_child(panel)
	panel.changed.connect(func():commits+=1)
	await process_frame
	await _corners()
	await _reject()
	await _horizontal()
	_shapes()
	_actions()
	_pages()
	_stash_original()
	panel.free()
	await process_frame
	print("Pack snap %d checks, %d failed"%[checks,failed])
	quit(int(failed>0))
