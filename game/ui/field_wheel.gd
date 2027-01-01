extends Control
## 按住打开，松开才把选中的那件实物交给背包。轮盘不持有另外一套装备。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Gear=preload("res://pack/field_gear.gd")
const Keys=preload("res://ui/keymap.gd")
const CENTER:=Vector2(800,450)
const KINDS:=["fire_axe","slug_pistol","","flashlight"]
const AXES:=[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
const SKY:=Color("a7c8c6")
const COPPER:=Color("b09266")
var choices:Array=[[],[],[],[]]
var index:=[0,0,0,0]
var selected:=-1
var _button:=0
var _key:=0
var _active:=-1
var _rounds:=0
var _armed:=""
var _title:=""
var _detail:=""
var _ordinal:=""

func _init() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	hide()

func cancel() -> void:
	hide()
	selected=-1
	_key=0
	_button=0
	choices=[[],[],[],[]]

func _ready_now(g) -> bool:
	return g.s.away() and g.s.run.active(g.s) and not (g.opening.visible or g.paused or g.panel.visible or g.layout.visible or g.halls.visible or g.record_desk.visible or g.work_action.active or g.focus_lost or g._closing or g.world.stair or g.world.closeup.visible) and g.s.run.slip<=0 and g.s.run.shaken<=0 and g.s.run.encounter.cycle==""

func _open(g,ev:InputEvent) -> bool:
	var inv=g.s.inv
	choices=[[],[],[],[]]
	index=[0,0,0,0]
	_active=2
	_rounds=0
	_armed=inv.equipped.get("武器",inv.held)
	if _armed!="" and inv.items.get(_armed,{}).get("kind") not in KINDS:
		_active=-1
	var kit:bool=false
	for item:Dictionary in inv.items.values():
		if item.loc not in ["bag","worn"]: continue
		if item.kind=="pellet" and item.loc=="bag": _rounds+=1
		var slot:=3 if item.kind=="lamp_oil" else KINDS.find(item.kind)
		if slot<0 or slot==2 or (item.loc=="worn" and item.id!=_armed): continue
		kit=true
		# 优先留在原来那件，有重复装备时可轮换到另一把。
		if item.id==_armed:
			_active=slot
			choices[slot].push_front(item)
		else: choices[slot].append(item)
	if not kit and _armed=="": return false
	if ev is InputEventKey: _key=ev.keycode
	else: _button=ev.button_index
	selected=-1
	show()
	_preview(g,_active)
	queue_redraw()
	return true

func _preview(g,n:int) -> void:
	_detail=""
	_ordinal=""
	if n<0 and g.s.inv.items.has(_armed):
		_title=g.s.inv.info(g.s.inv.items[_armed].kind).name
	elif n<0 or n==2:
		_title="空手"
	elif choices[n].is_empty():
		_title="—"
	else:
		var item:Dictionary=choices[n][index[n]]
		_title=g.s.inv.info(item.kind).name
		if item.has("tune") and item.tune!="": _detail=Gear.Mods.PARTS[item.tune].name+"  "
		if Gear.LIMIT.has(item.kind):
			_detail+="耐久 %d"%Gear.left(item)
		elif item.kind in ["flashlight","lamp_oil"]:
			_detail="亮" if g.s.lit() and g.s.torch==item.id else "灭"
		if choices[n].size()>1: _ordinal="%d/%d"%[index[n]+1,choices[n].size()]

func _choose(g,n:int,scroll:=0) -> void:
	if scroll and n>=0 and choices[n].size()>1:
		index[n]=posmod(index[n]+scroll,choices[n].size())
	elif n==selected: return
	selected=n
	_preview(g,n if n>=0 else _active)
	g.audio.focus_tick()
	queue_redraw()

func _commit(g) -> void:
	var n:=selected
	var it:Dictionary={} if n<0 or choices[n].is_empty() else choices[n][index[n]]
	cancel()
	if n<0 or not _ready_now(g): return
	var inv=g.s.inv
	var err:=""
	if n==2:
		if inv.equipped.has("武器"): err=inv.unequip("武器")
		elif inv.held!="": err=inv.hold("")
		else: return
	else:
		if not it or not is_same(inv.items.get(it.id),it): return
		if it.kind!=KINDS[n] and not (n==3 and it.kind=="lamp_oil"): return
		if it.id==_armed or it.loc!="bag": return
		if n==3: err=inv.hold(it.id)
		elif Gear.left(it)<=0: err="这件坏了，回店再修。"
		else: err=inv.equip(it.id)
	if err!="":
		g.toast(err)
		return
	g.s.changed()
	g.audio.cue("latch")
	g.world.refresh()
	g.checkpoint()

func handle(g,ev:InputEvent) -> bool:
	if not visible:
		if ev is InputEventKey:
			if not ev.pressed or ev.echo or Keys.resolve(ev.keycode)!=KEY_1: return false
		elif ev is InputEventMouseButton:
			if not ev.pressed or ev.button_index!=MOUSE_BUTTON_RIGHT: return false
		else: return false
		return _ready_now(g) and _open(g,ev)
	if ev is InputEventKey:
		if ev.echo: return true
		if not ev.pressed:
			if _key!=0 and ev.keycode==_key: _commit(g)
			return true
		match Keys.resolve(ev.keycode):
			KEY_ESCAPE: cancel()
			KEY_UP,KEY_W: _choose(g,0)
			KEY_RIGHT,KEY_D: _choose(g,1)
			KEY_DOWN,KEY_S: _choose(g,2)
			KEY_LEFT,KEY_A: _choose(g,3)
			KEY_TAB: _choose(g,selected,1)
			KEY_ENTER: _commit(g)
	elif ev is InputEventMouseMotion:
		var d:Vector2=ev.position-CENTER
		_choose(g,-1 if d.length()<75. else posmod(roundi(d.angle()/(PI*.5))+1,4))
	elif ev is InputEventMouseButton:
		if not ev.pressed:
			if _button!=0 and ev.button_index==_button: _commit(g)
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_choose(g,selected,1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		elif ev.button_index==MOUSE_BUTTON_LEFT: _commit(g)
		elif _key and ev.button_index==MOUSE_BUTTON_RIGHT: cancel()
	return true

func _band(a:float,color:Color,inner:float,outer:float,paint:=false) -> void:
	var p:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var tones:=PackedColorArray()
	for j in 2:
		for i in 33:
			var theta:=a+lerpf(-.765,.765,(i if j==0 else 32-i)/32.)
			var offset:=Vector2.from_angle(theta)*(outer if j==0 else inner)
			p.append(CENTER+offset)
			if paint:
				uv.append(Vector2(.5,.5)+offset/715.)
				tones.append(Color(1.1,1.,.91,.63 if j==0 else .26))
	draw_colored_polygon(p,color)
	if paint: draw_polygon(p,tones,uv,T.CASE)

func _rivet(p:Vector2) -> void:
	draw_circle(p,5.5,T.INK,true,-1,true)
	draw_circle(p,4.1,COPPER.darkened(.25),true,-1,true)
	draw_arc(p,3.6,3.5,5.8,10,T.GOLD,1.,true)
	draw_line(p-Vector2(2.6,1.),p+Vector2(2.6,1.),T.INK,1.4,true)

func _holster(pos:Vector2) -> void:
	var points:=PackedVector2Array([pos+Vector2(-24,-27),pos+Vector2(24,-27),pos+Vector2(18,21),pos+Vector2(4,30),pos+Vector2(-16,21)])
	draw_colored_polygon(points,Color("5c3928"))
	points.append(points[0])
	draw_polyline(points,Color("ac7952"),2.,true)
	for j in 5:
		for i in 2:
			var v:=points[j].direction_to(points[j+1])
			var at:=points[j]+v*(4+i*6.)+v.rotated(PI*.5)*3.
			draw_line(at,at+v*3.,Color("c9a67f"),1.,true)
	for i in 5:
		draw_line(pos+Vector2(-11+i*4,-7),pos+Vector2(-10+i*4,14-i),Color("bd84522a"),1.,true)
	draw_line(pos+Vector2(-23,-12),pos+Vector2(22,-12),T.INK,8.)
	draw_line(pos+Vector2(-23,-16),pos+Vector2(22,-16),COPPER,1.)
	draw_line(pos+Vector2(0,-26),pos+Vector2(0,-6),Color("986343"),12.)
	_rivet(pos+Vector2(0,-10))

func _draw() -> void:
	draw_rect(preload("res://world/night_frame.gd").backdrop(self),Color("05101259"))
	draw_circle(CENTER+Vector2(0,7),225.,Color("060b0d85"),true,-1,true)
	draw_circle(CENTER,221.,Color("0a1315ed"),true,-1,true)
	draw_arc(CENTER,220.,0,TAU,150,COPPER.darkened(.18),1.8,true)
	draw_arc(CENTER,218.,PI,TAU,90,Color("ddc8a292"),1.2,true)
	draw_arc(CENTER,222.,0,PI,90,Color("533f2f"),2.4,true)
	for i in 96:
		var v:=Vector2.from_angle(i*TAU/96.)
		draw_line(CENTER+v*(205 if i%4==0 else 211),CENTER+v*215,COPPER if i%4==0 else Color("675943"),1.2,true)
	for n in 4:
		var a:float=AXES[n].angle()
		var pos:Vector2=CENTER+AXES[n]*149.
		var hot:=selected==n
		var full:bool=n==2 or not choices[n].is_empty()
		_band(a,Color("976138") if hot and full else (Color("34484a") if full else Color("121c1f")),92,202,true)
		_rivet(CENTER+Vector2.from_angle(a+PI*.25)*211.)
		if hot or n==_active:
			_band(a,T.GOLD if hot else SKY,197,202)
			if hot:
				var tip:Vector2=CENTER+AXES[n]*186.
				var side:Vector2=AXES[n].orthogonal()*8.
				draw_colored_polygon(PackedVector2Array([tip,tip+AXES[n]*12.+side,tip+AXES[n]*12.-side]),T.GOLD)
		if n==2:
			_holster(pos)
		elif full:
			var it:Dictionary=choices[n][index[n]]
			var large:=Vector2(84,84)
			if n==3: large=Vector2(66,84)
			Icons.draw_item(self,it.kind,Rect2(pos-large*.5-Vector2(0,7 if n==1 else 0),large))
			if n==1: T.text(self,"× %d"%_rounds,pos.x-68,pos.y+56,T.px(T.CAPTION),T.PAPER,136,HORIZONTAL_ALIGNMENT_CENTER)
			if Gear.LIMIT.has(it.kind):
				var fraction:=Gear.left(it)/float(Gear.LIMIT[it.kind])
				draw_arc(CENTER,98,a-.56,a+.56,28,T.INK,4.,true)
				if fraction>0: draw_arc(CENTER,98,a-.56,a-.56+1.12*fraction,28,SKY if fraction>.2 else T.RUST,4.,true)
		else: draw_circle(pos,3.,Color("615747"))
	draw_arc(CENTER,87.,0,TAU,80,Color("887555"),1.2,true)
	# 同栏换装备时名称始终在中线。轮换编号和改装件各占一行。
	for line in inscriptions():
		T.text(self,line.text,CENTER.x-line.width*.5,CENTER.y+line.y,line.px,line.color,line.width,HORIZONTAL_ALIGNMENT_CENTER)

func inscriptions() -> Array[Dictionary]:
	var name_px:=T.px(T.LINE_ITEM)
	var note_px:=T.px(T.CAPTION)
	var lines:Array[Dictionary]=[{"text":_title,"y":-4.,"px":name_px,"width":162.,"color":T.PAPER}]
	if _ordinal!="": lines.append({"text":_ordinal,"y":-name_px-6.,"px":note_px,"width":104.,"color":T.SOFT})
	var parts:=_detail.split("  ",false)
	for i in parts.size():
		lines.append({"text":parts[i],"y":note_px+3.+i*(note_px+4),"px":note_px,"width":130. if i else 152.,"color":T.GOLD})
	return lines
