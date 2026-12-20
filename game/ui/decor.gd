extends Control
const Items = preload("res://shop/decor.gd")
const Drawings = preload("res://world/collectibles.gd")
const T = preload("res://ui/theme.gd")
const ROWS := Rect2(992,146,469,550)
const BACK := Rect2(980,734,148,62)
const PICK := Rect2(1236,734,233,62)
const CONFIRM := Rect2(1234,791,278,64)
const LEAVE := Rect2(1039,791,149,64)
const FLIP := Rect2(687,791,165,64)
const STOW := Rect2(859,791,162,64)
var layout
var game
var ghost
var index := 0
var edit := false
var error := ""
var hover := ""
var ids:=Items.ITEMS.keys()
var key: String:
	get: return ids[index]

func setup(owner_layout) -> void:
	layout=owner_layout
	game=layout.game
	ghost=layout.ghost.decor
	size=Vector2(1600,900)
	hide()

func _owned() -> Dictionary:
	return game.s.installs.get("decor",{})

func _placed() -> bool:
	return _owned().get(key,{}).get("level",-1)>=0

func catalog() -> void:
	edit=false
	error=Items.available(game.s)
	ghost.chosen=""
	layout.ghost.picking=""
	layout.ghost.sync(game.world)
	ghost.queue_redraw()
	hover=""
	show()
	queue_redraw()

func _preview() -> void:
	if Items.available(game.s)!="": return
	edit=true
	layout.ghost.picking="decor"
	ghost.chosen=key
	var record: Dictionary=_owned().get(key,{})
	ghost.facing=record.get("dir",1)
	if _placed():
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
	_update()

func _update() -> void:
	error=Items.fit(game.s,key,ghost.at.x,ghost.at.y)
	var cost:int=Items.ITEMS[key][1]
	if error=="" and not _owned().has(key) and cost>game.s.day.cash:
		error="还差 %d G" % (cost-game.s.day.cash)
	ghost.sync(game.world)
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
		if dx!=0 and (next-p.x)*dx<=0: continue
		if absf(next-x)<nearest:
			p.x=next
			nearest=absf(next-x)
	ghost.at=p
	_update()

func _act(op: String) -> void:
	match op:
		"back":
			if edit: catalog()
			else:
				layout.end()
				game.show_page("build")
		"stow","place":
			if not edit or (op=="place" and error!=""): return
			error=Items.stow(game.s,key) if op=="stow" else Items.place(game.s,key,ghost.at.x,ghost.at.y,ghost.facing)
			if error=="":
				game.audio.cue("build")
				catalog()
				game._sync()
				game.checkpoint()
		"choose": _preview()
		"flip":
			ghost.facing=-ghost.facing
			_update()
	queue_redraw()

func keypress(code: int) -> void:
	if code==KEY_ESCAPE:
		_act("back")
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
		_act("place" if edit else "choose")
	elif not edit:
		if code in [KEY_W,KEY_UP,KEY_S,KEY_DOWN]:
			index=wrapi(index+(-1 if code in [KEY_W,KEY_UP] else 1),0,ids.size())
			queue_redraw()
	else:
		match code:
			KEY_A,KEY_LEFT: _move(-9,0)
			KEY_D,KEY_RIGHT: _move(9,0)
			KEY_W,KEY_UP: _move(0,1)
			KEY_S,KEY_DOWN: _move(0,-1)
			KEY_R: _act("flip")
			KEY_F:
				if _placed(): _act("stow")

func _target(p: Vector2) -> String:
	if edit:
		if LEAVE.has_point(p): return "back"
		if FLIP.has_point(p): return "flip"
		if STOW.has_point(p) and _placed(): return "stow"
		if CONFIRM.has_point(p): return "place"
	else:
		if BACK.has_point(p): return "back"
		if PICK.has_point(p): return "choose"
		if ROWS.has_point(p): return "row"
	return ""

func _gui_input(ev: InputEvent) -> void:
	if not visible or game.focus_lost: return
	if not (ev is InputEventMouseButton or ev is InputEventMouseMotion): return
	var p: Vector2=ev.position
	hover=_target(p)
	if hover=="row": index=clampi(floori((p.y-ROWS.position.y)/50.),0,ids.size()-1)
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if hover!="" else Control.CURSOR_ARROW
	queue_redraw()
	accept_event()
	if not ev is InputEventMouseButton or not ev.pressed: return
	if ev.button_index==MOUSE_BUTTON_RIGHT:
		_act("back")
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT or ev.double_click: return
	if hover!="":
		_act("choose" if hover=="row" else hover)
	elif edit:
		var world_point: Vector2=game.world.stage.to_local(p)
		if Rect2(218,165,1094,603).has_point(world_point):
			ghost.at=Vector2i(roundi(world_point.x),clampi(floori((765.-world_point.y)/150.),0,3))
			_update()

func _action(caption: String,area: Rect2,op: String,main:=false) -> void:
	var px:=T.px(24 if main else 22)
	var width:=T.FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if hover==op: draw_rect(area,Color(T.PAPER,.04))
	if (hover==op or main and hover=="") and (not main or error==""): T.pointer(self,area.get_center()-Vector2(width*.5+13,0),T.FOCUS,4.1)
	var tint:=T.SOFT if main and error!="" else T.PAPER
	T.text(self,caption,area.position.x,area.get_center().y+px*.36,px,tint,area.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if not visible: return
	var px:=T.px(22)
	var active: Array=Items.ITEMS[key]
	var ink:=.99 if game.panel.deep_ink else .91
	if edit:
		T.carbon(self,Rect2(70,774,1460,99),ink)
		T.text(self,active[0],114,835,T.px(23))
		T.text(self,Items.LEVELS[ghost.at.y],389,835,px,T.SOFT)
		if game.panel.show_keys: T.text(self,"WASD",534,835,T.px(18),T.SOFT)
		_action("R  转向" if game.panel.show_keys else "转向",FLIP,"flip")
		if _placed(): _action("F  收起" if game.panel.show_keys else "收起",STOW,"stow")
		_action("返回",LEAVE,"back")
		_action(("移到这里" if _placed() else "放在这里") if _owned().has(key) else "买下  %d G" % active[1],CONFIRM,"place",true)
		if error!="":
			T.carbon(self,Rect2(759,705,770,69),ink)
			T.text(self,error,783,749,px,T.RUST,708,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	T.shade(self,Rect2(304,10,1250,882),Vector2(.72,.48),.68)
	T.carbon(self,Rect2(928,59,590,762),ink)
	T.text(self,"旧物收藏",990,114,T.px(27))
	T.text(self,"%d / %d" % [_owned().size(),ids.size()],1174,113,T.px(20),T.SOFT)
	T.text(self,"%d G" % game.s.day.cash,1280,113,px,T.GOLD,184,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(992,135),Vector2(1462,135),T.RULE,1.)
	for i in ids.size():
		var row: Array=Items.ITEMS[ids[i]]
		var y:=180+i*50
		var owned: Dictionary=_owned().get(ids[i],{})
		var state: String="%d G" % row[1]
		if not owned.is_empty(): state=Items.LEVELS[owned.level] if owned.level>=0 else "已收起"
		if index==i:
			draw_line(Vector2(984,y-23),Vector2(984,y+6),T.PAPER,3.)
			draw_rect(Rect2(987,y-33,483,49),Color(T.PAPER,.06))
		T.text(self,row[0],1004,y,px,T.PAPER if i==index else T.SOFT)
		T.text(self,state,1305,y,px-1,T.GOLD if index==i and owned.is_empty() else T.SOFT,152,HORIZONTAL_ALIGNMENT_RIGHT)
	var dims:=Vector2(active[2],active[3])
	var span:=dims*minf(5.,298./maxf(dims.x,dims.y))
	T.shade(self,Rect2(422,169,630,592),Vector2(.5,.5),ink)
	Drawings.paint(self,key,Rect2(Vector2(725,450)-span*.5,span),0.)
	if error!="": T.text(self,error,965,725,T.px(20),T.RUST,530)
	_action("返回",BACK,"back")
	_action("移位" if _placed() else "选位置",PICK,"choose",true)
