extends Control
## 旧物从图册拿起来。付过钱的直接挪，第一次落地只核一次价格。
const Items = preload("res://shop/decor.gd")
const Drawings = preload("res://world/collectibles.gd")
const T = preload("res://ui/theme.gd")
const SLIP = preload("res://art/freight_slip.png")
const PAGE:=Rect2(899,57,580,783)
const ROWS:=Rect2(953,161,465,594)
const PICTURE:=Rect2(493,248,345,374)
var layout
var game
var ghost
var index:=0
var edit:=false
var error:=""
var ids:=Items.ITEMS.keys()
var _pressed:=false
var _start:=Vector2.ZERO
var _hot:=false
var _record:Dictionary={}
var key:String:
	get: return ids[index]

func setup(owner_layout)->void:
	layout=owner_layout
	game=layout.game
	ghost=layout.ghost.decor
	size=Vector2(1600,900)
	hide()

func _owned()->Dictionary:
	return game.s.installs.get("decor",{})

func owned()->bool:
	return _owned().has(key)

func placed()->bool:
	return _owned().get(key,{}).get("level",-1)>=0

func reset()->void:
	_pressed=false
	_hot=false
	_record={}
	edit=false

func catalog()->void:
	reset()
	layout._reset()
	error=Items.available(game.s)
	ghost.chosen=""
	layout.ghost.picking=""
	layout.ghost.sync(game.world)
	ghost.queue_redraw()
	show()
	_select(index)

func _state(id:String)->String:
	var record:Dictionary=_owned().get(id,{})
	if record.is_empty(): return T.money(Items.ITEMS[id][1])
	return Items.LEVELS[record.level] if record.level>=0 else "已收起"

func _select(n:int)->void:
	index=wrapi(n,0,ids.size())
	layout.accessibility_name="旧物收藏。"+Items.ITEMS[key][0]+"，"+_state(key)+"。"+error
	layout.accessibility_description="上下选旧物，回车拿起，Esc 合上。"
	queue_redraw()

func _preview() -> void:
	if Items.available(game.s)!="": return
	edit=true
	_pressed=false
	queue_redraw()
	layout.ghost.picking="decor"
	ghost.chosen=key
	var record: Dictionary=_owned().get(key,{})
	_record=record.duplicate(true)
	ghost.facing=record.get("dir",1)
	if placed():
		ghost.at=Vector2i(record.x,record.level)
	else:
		ghost.at=Vector2i(404,1)
		for level in [1,2,3,0]:
			var valid:=false
			for span: Vector2 in Items.spans(key,level):
				for step in range(int(span.x)+2,int(span.y),4):
					if Items.fit(game.s,key,step,level)=="":
						ghost.at=Vector2i(step,level)
						valid=true
						break
				if valid: break
			if valid: break
	layout.update_preview()

func update_item() -> void:
	error=Items.fit(game.s,key,ghost.at.x,ghost.at.y)
	var cost:int=Items.ITEMS[key][1]
	if error=="" and not owned() and cost>game.s.day.cash:
		error="还差 %d G" % (cost-game.s.day.cash)
	ghost.queue_redraw()
	queue_redraw()

func _move(dx:int,dy:int) -> void:
	var p: Vector2i=ghost.at
	if dy: p.y=wrapi(p.y+dy,0,4)
	var x:=p.x+dx
	var nearest:=INF
	var half:=ceili(Items.ITEMS[key][2]*.5)
	for span: Vector2 in Items.spans(key,p.y):
		if span.y-span.x<2*half: continue
		var next:=clampi(x,int(span.x)+half,int(span.y)-half)
		if dx!=0 and (next-ghost.at.x)*dx<=0: continue
		if absf(next-x)<nearest:
			p.x=next
			nearest=absf(next-x)
	ghost.at=p
	layout.update_preview()

func back()->void:
	if edit: catalog()
	else:
		layout.end()
		game.show_page("build")

func save(stow:bool)->void:
	if not edit or not layout._live(): return
	if _owned().get(key,{})!=_record:
		layout._reject("这件旧物已经动过了。")
		return
	error=Items.stow(game.s,key) if stow else Items.place(game.s,key,ghost.at.x,ghost.at.y,ghost.facing)
	if error!="":
		layout._reject(error)
		return
	game.audio.cue("build")
	catalog()
	game._sync()
	game.checkpoint()

func keypress(code:int)->void:
	if _pressed: return
	if not edit:
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E]: _preview()
		elif code in [KEY_W,KEY_UP,KEY_S,KEY_DOWN]: _select(index+(-1 if code in [KEY_W,KEY_UP] else 1))
		return
	match code:
		KEY_A,KEY_LEFT: _move(-9,0)
		KEY_D,KEY_RIGHT: _move(9,0)
		KEY_W,KEY_UP: _move(0,1)
		KEY_S,KEY_DOWN: _move(0,-1)

func harbor_pointer()->int:
	if edit: return layout.harbor_pointer()
	if _pressed: return Input.CURSOR_DRAG
	return Input.CURSOR_MOVE if _hot else Input.CURSOR_ARROW

func _gui_input(ev:InputEvent)->void:
	if not layout._live() or not (ev is InputEventMouseButton or ev is InputEventMouseMotion): return
	if edit:
		layout.handle(ev)
		return
	accept_event()
	var p:Vector2=ev.position
	var in_list:=ROWS.has_point(p)
	_hot=in_list or PICTURE.has_point(p)
	if ev is InputEventMouseMotion:
		if _pressed:
			if not ev.button_mask&MOUSE_BUTTON_MASK_LEFT: _pressed=false
			elif _start.distance_to(p)>=9 and not PAGE.has_point(p):
				_preview()
				if edit: layout.grab(p,true)
		elif in_list: _select(floori((p.y-ROWS.position.y)/54.))
		return
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		back()
		return
	if ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and ev.pressed:
		_select(index+(1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT or ev.double_click: return
	if ev.pressed:
		if not _hot:
			if not PAGE.has_point(p): back()
			return
		if in_list: _select(floori((p.y-ROWS.position.y)/54.))
		_pressed=true
		_start=p
	elif _pressed:
		_pressed=false
		if _start.distance_to(p)<9: _preview()

func _write(text:String,x:float,y:float,width:float,px:int,ink:Color,right:=false)->void:
	draw_string(T.print_face(),Vector2(x,y),text,HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,width,px,ink)

func _draw()->void:
	if not visible or edit: return
	var px:=T.px(T.BODY)
	var active:Array=Items.ITEMS[key]
	T.shade(self,Rect2(245,0,1355,900),Vector2(.65,.5),.72)
	draw_texture_rect(SLIP,Rect2(PAGE.position+Vector2(6,9),PAGE.size),false,Color("080707bc"))
	draw_texture_rect(SLIP,PAGE,false,Color(1.03,1.07,1.12) if T.deep else Color(.93,.98,1.065))
	var pen:=T.print_ink()
	var info:=T.print_ink(T.Ink.INFO)
	# 让出纸上已有的船印和标线。
	_write("旧物收藏",1045,116,168,T.px(T.TITLE),pen)
	_write(T.money(game.s.day.cash),1218,116,193,px,info,true)
	for i in ids.size():
		var y:=ROWS.position.y+i*54
		var ink:=pen if i==index else info
		if index==i:
			draw_rect(Rect2(ROWS.position.x,y,ROWS.size.x,53),Color(pen,.085))
			T.pointer(self,Vector2(947,y+26),T.print_ink(T.Ink.WARNING),5)
		_write(Items.ITEMS[ids[i]][0],962,y+27+px*.36,288,px,ink)
		_write(_state(ids[i]),1250,y+27+px*.36,161,px,ink,true)
		draw_line(Vector2(956,y+54),Vector2(1415,y+54),Color(pen,.21),1.)
	var dims:=Vector2(active[2],active[3])
	var span:=dims*minf(5.,298./maxf(dims.x,dims.y))
	T.shade(self,PICTURE.grow(124),Vector2(.5,.5),.88)
	var base:=PICTURE.get_center()
	Drawings.paint(self,key,Rect2(base-span*.5,span),0.,_owned().get(key,{}).get("dir",1))
	if error!="":
		T.carbon(self,Rect2(282,666,594,70),.96)
		T.text(self,error,282,711,px,T.RUST,594,HORIZONTAL_ALIGNMENT_CENTER)
