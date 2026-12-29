extends Control
## Physical stock on a shadow rail. Only release changes the saved arrangement.
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Lens=preload("res://shop/window_optics.gd")
const Stock=preload("res://core/stock_text.gd")
const Display=preload("res://shop/window_display.gd")
const GLASS:=Rect2(359,174,860,447)
const PEEK:=Rect2(1254,205,279,145)
const DEPTH:=Rect2(483,699,275,48)
const LIGHT:=Rect2(917,699,278,48)
const ROWS:=8
const HELP:={
	"umbrella":"伞骨弯成鲸背，也会撑起船底。",
	"desk_fan":"把扇叶送到窗前，鲸尾就会从水面翘起。",
	"lamp":"鲸的额头在右边。抬高灯罩，试试船首的弧度。",
	"bottle":"瓶口朝上，推向窗内，瓶颈就越出甲板。",
	"crate":"木箱横在伞下，从高处看就是一排舷窗。"
}
var p
var s
var display
var stock:=[]
var selected:=""
var offset:=0
var index:=0
var sign_view:=1
var view:=1.
var guide:=false
var rack:=false
var mouse:=Vector2(-1,-1)
var actions:={}
var dragging:=""
var delta_pos:=Vector2.ZERO
var preview:Dictionary={}
var light:=50.
var status:=""
var scores:=Vector2i.ZERO
var _paper:Texture2D
var projects:=[]
var _dirty:=false
var _wait:=0.

func setup(host)->void:
	p=host
	s=p.s
	display=s.display
	size=Vector2(1600,900)
	display.prune(s)
	light=display.light
	for item in s.inv.owned():
		if Display.available(s,item.id): stock.append(item.id)
	stock.sort_custom(func(a,b):
		var ia:=Display.KINDS.find(s.inv.items[a].kind)
		var ib:=Display.KINDS.find(s.inv.items[b].kind)
		return a<b if ia==ib else ia<ib)
	if not stock.is_empty(): selected=stock[0]
	scores=display.scores()
	projects=s.neighbours.projects(s)
	guide=display.accepted and display.delivered==0 and display.placements.is_empty()
	rack=not display.accepted or display.delivered>0
	_paper=_texture()
	set_process(false)
	queue_redraw()

static var _frost:Texture2D
static func _texture()->Texture2D:
	if _frost: return _frost
	var img:=Image.create(320,168,false,Image.FORMAT_RGB8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=14923
	for x in 320:
		var grain:=rng.randf_range(-.018,.018)
		for y in 168:
			var pt:=Vector2(x/319.,y/167.)
			var rad:float=pt.distance_to(Vector2(.51,.45))
			var hue:=Color("efd8a1").lerp(Color("707066"),smoothstep(.15,.78,rad))
			hue=hue.lerp(Color("364542"),smoothstep(.6,1.,pt.y)*.35)
			hue=hue.lightened(grain+rng.randf_range(-.046,.046))
			img.set_pixel(x,y,hue)
	_frost=ImageTexture.create_from_image(img)
	return _frost

func _save(wait:=false)->void:
	_dirty=true
	status=""
	scores=display.scores()
	projects=s.neighbours.projects(s)
	if wait:
		_wait=.32
		set_process(true)
	else: _flush()
	queue_redraw()

func _flush()->void:
	if not _dirty: return
	_dirty=false
	p.command.emit("keepsave")

func _process(delta:float)->void:
	if view!=sign_view:
		view=move_toward(view,sign_view,delta*5.)
		queue_redraw()
	if _dirty:
		_wait-=delta
		if _wait<=0: _flush()
	if view==sign_view and not _dirty: set_process(false)

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and display:
		_cancel()
		_flush()

func _cancel()->void:
	dragging=""
	preview.clear()
	light=display.light
	queue_redraw()

func _close()->void:
	if not dragging.is_empty():
		_cancel()
		return
	_flush()
	p.command.emit("back")

func _change_view(side:int)->void:
	_cancel()
	if p.sound: p.sound.cue("click")
	rack=false
	sign_view=side
	if T.reduced: view=sign_view
	else: set_process(true)
	queue_redraw()

func _select(id:String,insert:=true)->void:
	if not id in stock: return
	_cancel()
	selected=id
	index=stock.find(id)
	offset=(index/ROWS)*ROWS
	status=""
	if insert and not display.placements.has(id):
		var n:int=display.placements.size()
		_put(33.+(n*19)%40,32.+(n*13)%40,50,0)
	queue_redraw()

func _put(x:float,y:float,z:float,rot:int,wait:=false)->void:
	var err:String=display.place(s,selected,x,y,z,rot)
	if not err.is_empty():
		status=err
		queue_redraw()
		return
	if not wait and p.sound: p.sound.cue("insert")
	_save(wait)

func _adjust(dx:float,dy:float,dz:float,dr:int)->void:
	if not display.placements.has(selected):
		_select(selected)
		return
	var row:Dictionary=display.placements[selected]
	_put(row.x+dx,row.y+dy,row.z+dz,row.rot+dr,true)

func _remove()->void:
	if not display.placements.has(selected): return
	display.placements.erase(selected)
	if p.sound: p.sound.cue("paper")
	_save()

func _can_deliver()->bool:
	return display.accepted and not display.delivered and dragging=="" and display.pending().is_empty() and mini(scores.x,scores.y)>=Display.GOAL

func _business()->void:
	if not _can_deliver(): return
	var err:String=display.deliver(s)
	if p.sound: p.sound.cue("paper" if err=="" else "warn")
	if err.is_empty():
		_save()
		guide=false
		status="售票员收下了底稿。  +%d G"%Display.FEE
	else: status=err
	queue_redraw()

func _active()->Dictionary:
	return display.placements if preview.is_empty() else preview

func _scene(at:Vector2)->Vector2:
	return (at-GLASS.position)/GLASS.size*Lens.FRAME

func _pin(row:Dictionary)->Vector2:
	return GLASS.position+Lens.pivot(row,50. if rack else light,0. if rack else view)/Lens.FRAME*GLASS.size

func _hit(at:Vector2)->String:
	if display.placements.has(selected) and _pin(display.placements[selected]).distance_to(at)<13: return selected
	var point:=_scene(at)
	var pick:=""
	var nearest:=INF
	for uid in display.placements:
		var row:Dictionary=display.placements[uid]
		var dist:=_pin(row).distance_to(at)
		if dist<12: return uid
		if rack:
			if dist<minf(nearest,52.): pick=uid; nearest=dist
			continue
		for poly in Lens.cast(row,light,view):
			if Geometry2D.is_point_in_polygon(point,poly) and dist<nearest:
				pick=uid
				nearest=dist
				break
	return pick

func _drag(at:Vector2)->void:
	if dragging=="light":
		light=roundf(clampf((at.x-LIGHT.position.x)/LIGHT.size.x,0,1)*100.)
	elif not preview.is_empty() and preview.has(selected):
		var row:Dictionary=preview[selected]
		if dragging=="depth":
			row.z=roundf(clampf((at.x-DEPTH.position.x)/DEPTH.size.x,0,1)*100.)
		else:
			var pos:=Lens.at_depth(_scene(at)+delta_pos,row.z,50. if rack else light,0. if rack else view)
			row.x=roundf(clampf(pos.x,0,100))
			row.y=roundf(clampf(pos.y,0,100))
	queue_redraw()

func _finish()->void:
	var old:=dragging
	dragging=""
	if old=="light":
		display.light=light
		_save()
	elif preview.has(selected):
		var row:Dictionary=preview[selected]
		_put(row.x,row.y,row.z,row.rot)
	preview.clear()

func _action(name:String)->void:
	if name.begins_with("@"): _select(name.substr(1))
	match name:
		"back": _close()
		"street": _change_view(1)
		"tram": _change_view(-1)
		"guide":
			if rack: _change_view(sign_view); guide=true
			else: guide=not guide
		"rack":
			if rack: _change_view(sign_view)
			else: rack=true; guide=false
		"prev": _select(stock[maxi(0,offset-ROWS)],false)
		"next": _select(stock[mini(stock.size()-1,offset+ROWS)],false)
		"left": _adjust(0,0,0,-15)
		"right": _adjust(0,0,0,15)
		"remove": _remove()
		"place": _select(selected)
		"sell": _business()
	queue_redraw()

func _click(at:Vector2)->void:
	for key in actions:
		if actions[key].has_point(at):
			_action(key)
			return
	if LIGHT.has_point(at):
		dragging="light"
	elif DEPTH.has_point(at) and display.placements.has(selected):
		preview=display.placements.duplicate(true)
		dragging="depth"
	elif GLASS.has_point(at) and not selected.is_empty():
		var hit:=_hit(at)
		delta_pos=Vector2.ZERO
		if not hit.is_empty():
			_select(hit,false)
			delta_pos=_scene(_pin(display.placements[hit]))-_scene(at)
		if not display.placements.has(selected):
			var point:=Lens.at_depth(_scene(at),50,light,view)
			_put(point.x,point.y,50,0)
		preview=display.placements.duplicate(true)
		dragging="prop"
	elif PEEK.has_point(at): _change_view(-sign_view)
	_drag(at)

func _input(ev:InputEvent)->void:
	if not p or not is_visible_in_tree(): return
	# Consume before emitting back. Its handler removes us from the tree.
	get_viewport().set_input_as_handled()
	if ev is InputEventMouseMotion:
		mouse=ev.position
		if not dragging.is_empty(): _drag(mouse)
		else: queue_redraw()
	elif ev is InputEventMouseButton:
		mouse=ev.position
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed: _click(mouse)
			elif not dragging.is_empty(): _finish()
		elif ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT: _close()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1
			if mouse.x<340 and not stock.is_empty():
				_select(stock[clampi(index-direction,0,stock.size()-1)],false)
			elif dragging.is_empty(): _adjust(0,0,direction*3,0)
	elif ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE:
			_close()
		elif dragging.is_empty():
			var step:=5 if ev.shift_pressed else 1
			match ev.keycode:
				KEY_LEFT: _adjust(-step,0,0,0)
				KEY_RIGHT: _adjust(step,0,0,0)
				KEY_UP: _adjust(0,-step,0,0)
				KEY_DOWN: _adjust(0,step,0,0)
				KEY_Q: _adjust(0,0,-step,0)
				KEY_E: _adjust(0,0,step,0)
				KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
					light=clampf(light+step*(1 if ev.keycode==KEY_BRACKETRIGHT else -1),0,100)
					display.light=light
					_save(true)
				_:
					if not ev.echo:
						match ev.keycode:
							KEY_R: _action("left" if ev.shift_pressed else "right")
							KEY_DELETE,KEY_BACKSPACE: _action("remove")
							KEY_SPACE: _action("place")
							KEY_TAB:
								if not stock.is_empty(): _select(stock[posmod(index+(-1 if ev.shift_pressed else 1),stock.size())],false)
							KEY_F: _change_view(-sign_view)
							KEY_G: _action("guide")
							KEY_V: _action("rack")
							KEY_ENTER,KEY_KP_ENTER:
								_business()



func _button(id:String,title:String,key:String,rect:Rect2,on:=false)->void:
	actions[id]=rect
	T.tool(self,rect,title,key,on,rect.has_point(mouse))

func _label(value:String,x:int,y:int,w:int,sz:=19,color:=T.PAPER,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
	var px:=T.px(sz)
	T.text(self,value,x,y,px,color,w,align)

func _caption(value:String,x:int,y:int,w:int,sz:int,color:Color)->void:
	var px:=T.px(sz)
	var baseline:=y
	for line in preload("res://ui/reading.gd").rows(value,w,px,T.FONT):
		T.text(self,line,x,baseline,px,color,w)
		baseline+=ceili(T.FONT.get_height(px))+3

func _glass(rect:Rect2,angle:float,primary:bool)->void:
	draw_rect(rect.grow(9),Color("493629"))
	draw_rect(rect.grow(8),Color("846746"),false,1)
	draw_rect(rect.grow(6),Color("1a1c1c"))
	draw_rect(rect.grow(3),Color("917958"),false,1)
	draw_texture_rect(_paper,rect,false)
	var light_pos:=rect.position+rect.size*Vector2(light/100.,.5)
	if primary:
		if guide or dragging=="light": draw_dashed_line(Vector2(light_pos.x,rect.position.y),Vector2(light_pos.x,rect.end.y),Color("755a3625"),1,5)
		for i in 11:
			var x:=rect.position.x+rect.size.x*i/10.
			draw_line(Vector2(x,rect.position.y),Vector2(x,rect.position.y+7),Color("25160885"))
			draw_line(Vector2(x,rect.end.y-7),Vector2(x,rect.end.y),Color("25160885"))
	if primary and rack:
		_hanging()
		return
	if guide: Lens.draw(self,rect,Lens.study(),50.,angle,Color("948667"))
	var rows:=_active()
	Lens.draw(self,rect,rows,light,angle,Color("222932"))
	for uid in rows:
		var row:Dictionary=rows[uid]
		var point:=rect.position+Lens.pivot(row,light,angle)/Lens.FRAME*rect.size
		if not rect.grow(-12).has_point(point): continue
		_prop_detail(rect,point,row,rows,primary)
		if not primary: continue
		if selected==uid and (guide or not dragging.is_empty() or point.distance_to(mouse)<42.):
			draw_circle(point,10,Color("303136"))
			draw_circle(point,7,T.GOLD,false,2,true)
			draw_circle(point,2.5,T.FOCUS)
			if guide and row.kind in Lens.STUDY:
				var to:=_pin(Lens.study()[row.kind])
				if point.distance_to(to)>8:
					draw_dashed_line(point,to,Color("d48a54"),1.8,4)
					draw_circle(to,7,Color("7b5235"),false,2,true)
		elif GLASS.has_point(mouse) and dragging=="" and point.distance_to(mouse)<64.: draw_circle(point,3.1,Color(T.MINT,.7))
	# Shallow, clipped reflections, interrupted by the sash.
	for piece in [Vector2(.06,.11),Vector2(.18,.015),Vector2(.92,.028)]:
		var start:=rect.position+Vector2(rect.size.x*piece.x,0)
		var width:=Vector2(rect.size.x*piece.y,0)
		var skew:=Vector2(-rect.size.x*.056,rect.size.y)
		draw_colored_polygon(PackedVector2Array([start,start+width,start+width+skew,start+skew]),Color("f7e6ba0a"))

func _slider(rect:Rect2,value:float,goal:float)->void:
	var y:=rect.get_center().y
	draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("807361"),2)
	for k in 11:
		var x:=rect.position.x+rect.size.x*k/10.
		draw_line(Vector2(x,y-4),Vector2(x,y+4),T.SOFT)
	if guide and goal>=0:
		var target:=rect.position.x+rect.size.x*goal*.01
		draw_line(Vector2(target,y-12),Vector2(target,y+12),T.GOLD,3)
	var knob:=Vector2(rect.position.x+rect.size.x*value*.01,y)
	draw_circle(knob,10,T.DEEP)
	draw_circle(knob,8,T.FOCUS if rect.has_point(mouse) else T.GOLD)
	draw_circle(knob,4,Color("584431"))

func _shelf()->void:
	_label("店内实物",74,188,148,22)
	_label("%d / %d"%[display.placements.size(),Display.LIMIT],218,188,113,18,T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	if stock.is_empty():
		_label("暂无可摆的货",74,259,236,20,T.MINT)
	else:
		for i in mini(ROWS,stock.size()-offset):
			var id:String=stock[offset+i]
			var row:Dictionary=s.inv.items[id]
			var y:=212+64*i
			var r:=Rect2(65,y,264,61)
			actions["@"+id]=r
			if id==selected or r.has_point(mouse):
				draw_rect(r,Color(T.GOLD,.095))
				draw_line(r.position,Vector2(65,y+61),T.GOLD,2)
			if display.placements.has(id):
				draw_circle(Vector2(313,y+30),4,T.GOLD)
			Icons.draw_item(self,row.kind,Rect2(78,y+7,48,47))
			_label(s.inv.info(row.kind).name,135,y+39,171,21,T.FOCUS if id==selected else T.PAPER)
	if stock.size()>ROWS:
		if offset>0: _button("prev","上一页","",Rect2(57,746,115,54))
		if offset+ROWS<stock.size(): _button("next","下一页","",Rect2(210,746,115,54))
		_label(str(1+offset/ROWS),175,780,30,18,T.SOFT,HORIZONTAL_ALIGNMENT_CENTER)


func _notes()->void:
	_label("高架电车" if sign_view==1 else "街角低处",1254,182,258,21,T.MINT)
	_glass(PEEK,-float(sign_view),false)
	var a:int=scores.x
	var b:int=scores.y
	_label("鲸 %d%%"%a,1256,405,133,21,T.GOLD if a>=Display.GOAL else T.PAPER)
	_label("船 %d%%"%b,1395,405,138,21,T.GOLD if b>=Display.GOAL else T.PAPER)
	draw_line(Vector2(1254,430),Vector2(1533,430),T.RULE)
	if not projects.is_empty() and not guide and (not display.accepted or display.delivered>0):
		_label("街坊的新点子",1254,478,274,21,T.PAPER)
		for i in projects.size():
			var k:String=projects[i]
			var caption:String=s.neighbours.PROJECTS[k][0]
			if k=="rain" and s.weather_name() not in ["雨天","暴雨"]: caption+=" · 待雨"
			_label(caption,1254,537+i*45,272,19,T.GOLD)
		_label("下次开门时展示",1254,779,272,17,T.SOFT)
		return
	if display.delivered>0:
		_label("第 %d 天已交稿"%display.delivered,1254,474,272,20,T.GOLD)
		_caption("「那条鲸追了我一路。」",1254,522,271,18,T.PAPER)
	elif display.accepted:
		if not _can_deliver(): _label("两幅各达 %d%%"%Display.GOAL,1254,478,271,19,T.SOFT)
		var missing:Array=display.pending()
		if not missing.is_empty():
			for i in missing.size():
				Icons.draw_item(self,missing[i],Rect2(1256,504+i*43,42,42))
				_label(s.inv.info(missing[i]).name+"待摆",1310,536+i*43,217,18,T.SOFT)

		if _can_deliver():
			_button("sell","交稿  +%d G"%Display.FEE,"↵",Rect2(1240,735,305,65),true)
		else: _label("约定报酬   %d G"%Display.FEE,1254,780,265,20,T.GOLD)
	else:
		if display.placements: _caption("售出后，影子会消失。",1254,475,276,19,T.SOFT)

func _draw()->void:
	if not display: return
	if stock.any(func(uid): return not Display.available(s,uid)):
		display.prune(s)
		stock=stock.filter(func(uid): return Display.available(s,uid))
		index=clampi(index,0,maxi(0,stock.size()-1))
		offset=index/ROWS*ROWS
		selected="" if stock.is_empty() else stock[index]
		scores=display.scores()
		projects=s.neighbours.projects(s)
	actions.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("07090c64"))
	T.carbon(self,Rect2(24,31,1552,838),.94)
	draw_line(Vector2(67,140),Vector2(1533,140),T.RULE)
	draw_string(T.story(),Vector2(73,112),"双影橱窗",HORIZONTAL_ALIGNMENT_LEFT,260,T.px(33),T.PAPER)
	_button("street","街角看鲸","F" if sign_view<0 else "",Rect2(350,72,187,61),not rack and sign_view==1)
	_button("tram","电车看船","F" if sign_view>0 else "",Rect2(570,72,187,61),not rack and sign_view==-1)
	_button("rack","实物架","V",Rect2(796,72,149,61),rack)
	_button("guide","收起底稿" if guide else "对照底稿","G",Rect2(990,72,240,61),guide)
	_button("back","返回","Esc",Rect2(1369,72,169,61))
	_shelf()
	_glass(GLASS,view,true)
	_notes()
	var row:Dictionary=_active().get(selected,{})
	if not row.is_empty():
		var hint:float=Lens.STUDY[row.kind][2] if row.kind in Lens.STUDY else -1.
		_label("纵深 %d"%row.z,351,732,118,18,T.PAPER)
		_slider(DEPTH,row.z,hint)
		_button("left","左转","",Rect2(752,638,130,49))
		_label("%d°"%row.rot,876,672,76,20,T.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		_button("right","右转","R",Rect2(945,638,142,49))
		_button("remove","撤下","",Rect2(1087,638,129,49))
		_label(s.inv.info(row.kind).name,358,669,395,20,T.GOLD)
	elif not selected.is_empty():
		_button("place","挂出"+s.inv.info(s.inv.items[selected].kind).name,"空格",Rect2(349,638,361,65))
	if selected!="" and s.inv.items.has(selected):
		var item:Dictionary=s.inv.items[selected]
		var source:=Stock.source(item.origin)
		_label("品质 %d"%item.q,73,835,263,18,T.SOFT)
		if source!="": _label(source,358,837,851,18,T.SOFT)
	_label("灯位 %d"%light,782,732,118,18,T.PAPER)
	_slider(LIGHT,light,50.)
	if status!="": _label(status,358,789,851,22,T.GOLD)
	elif guide and not row.is_empty() and row.kind in Lens.STUDY:
		_label(HELP[row.kind]+"  金线标出纵深和灯位。",358,789,853,18,T.SOFT)
	elif T.hints and selected!="":
		_label("Tab 选货    Q E 调纵深    方向键微调    [ ] 移灯" if row else "Tab 选货",358,789,855,18,T.SOFT)


static var _halo:GradientTexture2D
func _shine(point:Vector2,radius:float,core:float)->void:
	if not _halo:
		_halo=GradientTexture2D.new()
		_halo.gradient=Gradient.new()
		_halo.gradient.offsets=PackedFloat32Array([0.,.21,.57,1.])
		_halo.gradient.colors=PackedColorArray([Color("ffedb3ed"),Color("ffda82a6"),Color("ffb7553a"),Color("ffc55800")])
		_halo.fill=GradientTexture2D.FILL_RADIAL
		_halo.fill_from=Vector2(.5,.5)
		_halo.fill_to=Vector2(1.,.5)
	draw_texture_rect(_halo,Rect2(point-Vector2.ONE*radius,Vector2.ONE*radius*2.),false)
	draw_circle(point,core,Color("fff8d3"),true,-1.,true)

func _prop_detail(rect:Rect2,point:Vector2,row:Dictionary,rows:Dictionary,primary:bool)->void:
	var factor:=1. if primary else .33
	var rim:=minf(minf(point.x-rect.position.x,point.y-rect.position.y),minf(rect.end.x-point.x,rect.end.y-point.y))
	match row.kind:
		"bird_neon":
			Icons.bird(self,point,minf(rim/53.,1.3*factor),Color.WHITE)
		"watch":
			var radius:=minf(rim,28.*factor)
			draw_circle(point,radius,Color("948464"),false,2,true)
			draw_line(point,point+Vector2(-.51,-.17)*radius,T.GOLD,factor*2,true)
			draw_line(point,point+Vector2(.28,-.72)*radius,T.GOLD,factor*2,true)
			if s.neighbours.casebook.reflection(row,rows):
				Icons.bird(self,point,-.015*radius,Color.WHITE)
		"bulb":
			if "night" in projects: _shine(point,minf(rim,86.*factor),10.*factor)
		"receiver":
			if "air" in projects:
				for i in range(1,4):
					draw_arc(point,minf(rim,12.*factor*i),-.7,.7,12,T.GOLD,factor*2,true)
		"tin":
			if "rain" in projects and s.weather_name() in ["雨天","暴雨"]:
				for i in 5:
					var drop:=point+Vector2((i-2)*6,-44-((i*7)%18))*factor
					if rect.grow(-8).has_point(drop): draw_line(drop,drop+Vector2(-2,6)*factor,Color("557987"),1.8,true)


func _hanging()->void:
	var rows:=_active().values()
	rows.sort_custom(func(a,b): return a.z>b.z)
	for row in rows:
		var at:=_pin(row)
		var w:float=clampf(110.-.44*row.z,68,110)
		at=at.clamp(GLASS.position+Vector2.ONE*w*.52,GLASS.end-Vector2.ONE*w*.52)
		var start:=Vector2(at.x,GLASS.position.y)
		draw_line(start,at,Color("443924a8"),1.25)
		draw_circle(start+Vector2(0,5),3.,Color("774f30"))
		var rect:=Rect2(at-Vector2.ONE*w*.5,Vector2.ONE*w)
		var dim:float=clampf(1.05-absf(light-row.x)*.005,.56,1)
		var tint:=Color(dim,dim*.98,dim*.94)
		draw_circle(at+Vector2(3,5),w*.46,Color("5443321f"))
		Icons.draw_item(self,row.kind,rect,tint,false,roundi(float(row.rot)/90.))
		if row.kind=="bulb" and "night" in projects: _shine(at+Vector2(0,-.15*w),w*.52,w*.095)
		if row.kind=="watch" and s.neighbours.casebook.reflection(row,_active()):
			Icons.bird(self,at,-.32,Color.WHITE)
	if _active().has(selected):
		var point:=_pin(_active()[selected])
		if GLASS.grow(-10).has_point(point):
			draw_circle(point,9,Color("433321"),false,2,true)
			draw_circle(point,4,T.GOLD)
