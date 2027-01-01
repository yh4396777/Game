extends Control
## Information on the edge of the screen expires. Normal interactions belong
## to their object in the world, not to a duplicate button in a permanent bar.
signal command(id: String)

const T = preload("res://ui/theme.gd")
var s
var world
var tip := ""
var interact: Label
var _last: Array = []
var _page := ""
var _blocked := false
var captions := false
var _condition:=""
var _left:=0.
var _unread:=false
var _phone_task:=""
var reserves:=preload("res://ui/field_reserves.gd").new()

func setup(session, map) -> void:
	s = session
	world = map
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,900)
	z_index = 1
	interact = T.label(self,"",Rect2(566,34,468,60),T.px(22),T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	interact.hide()
	refresh(false)

const Keys = preload("res://ui/keymap.gd")
const Pocket = preload("res://ui/pocket_icons.gd")
const NightFrame = preload("res://world/night_frame.gd")
const Clock = preload("res://ui/filter_dial.gd")
const WATCH_PAGES:=["pack","inspect","echo","lock","trunk","radio"]
var _read_watch:=false

# 旧城区的怀表仅在旧街区场景使用。现在的夜探只读 FieldReserves 上的滤罐。
func _watch_center()->Vector2:
	if _page in WATCH_PAGES: return Vector2(800,57)
	return Vector2(1469,106) if T.large else Vector2(1484,87)

func _on_watch(point:Vector2)->bool:
	if s.flow.modern or not s.away() or (_blocked and _page not in WATCH_PAGES): return false
	return point.distance_to(_watch_center())<=(31. if _page in WATCH_PAGES else (72. if T.large else 48.))

func _watch_pointer(read:bool)->void:
	if _read_watch==read: return
	_read_watch=read
	queue_redraw()

func _input(event:InputEvent)->void:
	if s==null or s.flow.modern or not event is InputEventMouseMotion: return
	_watch_pointer(_on_watch(get_global_transform().affine_inverse()*event.position))

func _ready() -> void:
	get_window().mouse_exited.connect(_watch_pointer.bind(false))
	get_window().focus_exited.connect(_watch_pointer.bind(false))
	add_child(reserves)
	for kind in ["mobile","bag"]:
		var b:=T.button(self,"",Rect2(713 if kind=="mobile" else 807,796,80,64),command.emit.bind(kind))
		b.name=kind
		b.accessibility_name="手机" if kind=="mobile" else "随身包"
		for state in ["hover","pressed","hover_pressed"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.draw.connect(_app_icon.bind(b,kind))
		b.hide()

func _app_icon(b:Button,kind:String) -> void:
	var hot:=b.is_hovered() or b.has_focus()
	T.shade(b,Rect2(-19,-15,118,94),Vector2(.5,.5),.84)
	Pocket.draw(b,kind,hot,_unread and kind=="mobile")
	var task:=_phone_task if kind=="mobile" else ""
	if s.away() or (not hot and task==""): return
	var key:=Keys.label(KEY_P if kind=="mobile" else KEY_TAB)
	var label:=(task if task!="" else b.accessibility_name)+("   "+key if T.hints else "")
	var px:=T.px(T.CAPTION)
	var w:=T.FONT.get_string_size(label,0,-1,px).x
	var x:float=(-w-98 if kind=="bag" else -w-7) if s.away() else (-w-7 if kind=="mobile" else b.size.x+7)
	T.shade(b,Rect2(x-38,0,w+76,64).grow(8),Vector2(.5,.5),.95)
	T.text(b,label,x,32+px*.35,px,T.FOCUS)

func _process(delta: float) -> void:
	if _left>0. and is_visible_in_tree() and not _blocked:
		_left=maxf(0.,_left-delta)
		queue_redraw()

func refresh(blocked: bool, active_page := "") -> void:
	blocked=blocked or world.closeup.next_visit!="" or world.closeup.finishing
	var cut:bool=world.transitioning() and (not world.passage.continuous or is_instance_valid(world._insert))
	reserves.sync(s,blocked or world.stair or cut)
	var page:String=active_page if blocked else ""
	if _blocked!=blocked or _page!=page or s.flow.modern or not s.away(): _read_watch=false
	_blocked = blocked
	_page = page
	var away: bool = s.away()
	if s.flow.modern and not away and not blocked and not s.trade.serving and _condition!=s.body.status():
		_condition=s.body.status()
		_left=5. if _condition!="" else 0.
	var pending:bool=s.flow.unread(s) or s.flow.plans_waiting()
	var task:String=s.flow.phone_task() if world.markers else ""
	if _unread!=pending or _phone_task!=task:
		_unread=pending
		_phone_task=task
		if has_node("mobile"): get_node("mobile").queue_redraw()
	var extra:=NightFrame.rect(self).end-NightFrame.BASE if away and s.flow.modern else Vector2.ZERO
	for key in ["mobile","bag"]:
		var button=get_node_or_null(key)
		if button:
			button.visible=s.flow.modern and s.flow.pocket(key) and world.building.opening.scene!=key and not blocked and not world.closeup.departing()
			var x:float=(1352 if key=="mobile" else 1446) if away else (713 if key=="mobile" else 807)
			button.position=Vector2(x,796)+extra
			if not away and (not s.flow.pocket("bag") or world.building.opening.scene=="bag"): button.position.x=760
	tip = ""
	if not blocked and world.destination < 0 and not world.stair:
		tip = world.nearby()
		if tip == "" or (not s.flow.modern and tip=="bed" and s.day.hour<22): tip = world.guide()
	var patience := ceili(s.trade.patience)
	var waiting: bool = not s.flow.modern and s.day.shop=="open" and not s.trade.serving and not s.trade.queue.is_empty() and world.can_process()
	var offscreen: bool = blocked or not world.closeup.visible
	var warning: bool = waiting and patience<=15
	var arrival: bool = waiting and (offscreen or captions) and patience>=59 and not world.closeup.departing()
	var name_id := str(s.trade.current().get("name","")) if waiting else ""
	var state := [s.body.status(),s.get_instance_id(),s.flow.modern,s.day.day,s.day.cash,T.hints,blocked,_page,away,T.large,T.deep,ceili(s.run.remaining),s.run.health,world.quiet,
			snappedf(s.run.exit_time,0.1),warning,arrival,name_id,_read_watch]
	if state == _last: return
	_last = state
	var old_watch:bool=not s.flow.modern and away and (not blocked or _page in WATCH_PAGES)
	accessibility_name="怀表 "+Clock.clock(s.run.remaining) if old_watch else ""
	interact.visible = (arrival or warning) and _page not in ["pause","access","help","settings","save_error"]
	if interact.visible:
		interact.text = "%s还在柜前等。" % name_id if warning else ("%s到了。" % name_id if offscreen else "门铃响了")
		interact.add_theme_color_override("font_color",T.RUST if warning else T.PAPER)
		interact.add_theme_font_size_override("font_size",T.px(T.BODY))
		interact.position=Vector2(404,32) if _page=="pack" else Vector2(566,34)
		if blocked and _page not in ["pack","inspect","lock","trunk","echo","radio"]:
			interact.position=Vector2(59,14)
	queue_redraw()

func _draw() -> void:
	if interact.visible:
		T.carbon(self,interact.get_rect().grow(3),.91)
	if s.flow.modern:
		if not _blocked:
			if not s.away(): _day_line()
			if s.away() and not s.harbor.trail.road.is_empty(): _needle()
			if not s.away() and _left>0. and not s.trade.serving and (not world.closeup.visible or world.closeup._approach<.05): _body_note()
		return
	if not s.away() or (_blocked and _page not in WATCH_PAGES): return
	var remaining := ceili(s.run.remaining)
	var caption:=Clock.clock(remaining) if _read_watch else ""
	var ink := T.RUST if remaining<=60 else T.PAPER
	var px := T.px(T.BODY)
	if _page in WATCH_PAGES:
		var center:=_watch_center()
		var span:=228. if _read_watch else 124.
		var zone:=Rect2(center-Vector2(span*.5,28),Vector2(span,56))
		T.shade(self,zone.grow(23),Vector2(.5,.48),.96)
		if T.deep: T.carbon(self,zone,.99)
		if _read_watch:
			T.text(self,caption,739,center.y+px*.36,px,ink,122,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_arc(center,20.,0.,TAU,48,T.RULE,2.,true)
			draw_arc(center,20.,-PI*.5,-PI*.5+TAU*clampf(remaining/s.run.DURATION,0.,1.),48,ink,3.,true)
		if _page in ["pack","inspect","echo"]:
			for x in [zone.end.x-40.,zone.end.x-31.]: draw_rect(Rect2(x,center.y-9,4,18),T.PAPER)
		if s.run.exit_time>0:
			draw_arc(Vector2(zone.position.x+23.,center.y),13,-PI*.5,-PI*.5+TAU*s.run.exit_time/s.run.HOLD,32,T.PAPER,2.3,true)
		return
	_watch(remaining,caption)

func _watch(seconds: int, caption: String) -> void:
	var center:=_watch_center()
	var scale_factor:=1.5 if T.large else 1.0
	draw_set_transform(center,0,Vector2.ONE*scale_factor)
	var metal := Color("a69674ab")
	var type := T.RUST if seconds<=60 else T.PAPER
	T.shade(self,Rect2(-136,-88,256,177),Vector2(.5,.5),.86)
	draw_arc(Vector2.ZERO,48,0,TAU,88,metal,1.0,true)
	draw_arc(Vector2.ZERO,45,-PI*.5,-PI*.5+TAU*clampf(seconds/s.run.DURATION,0,1),88,Color(type,.81),1.55,true)
	for n in 12:
		var u:=Vector2.UP.rotated(n*PI/6)
		draw_line(u*43,u*(37 if seconds<=60 else 40),type if seconds<=60 else metal,1.4,true)
	if caption=="":
		# 长针走一圈是一分钟，短针正对的刻度就是分钟数。
		var hand:=Vector2.UP.rotated(seconds*PI/30.)
		var minute:=Vector2.UP.rotated(seconds*PI/360.)
		draw_line(-minute*5.,minute*22.,T.GOLD,4.,true)
		draw_line(-hand*7.,hand*37.,type,2.2,true)
		draw_circle(Vector2.ZERO,3.,T.GOLD,true,-1,true)
	else:
		draw_string(T.FONT,Vector2(-35,8),caption,HORIZONTAL_ALIGNMENT_CENTER,70,22,type)
	draw_set_transform(Vector2.ZERO,0)

func _day_line() -> void:
	if s.flow.stage=="intro" and not s.flow.pocket("mobile"): return
	var px:=T.px(20)
	var words:=["第 %d 日" % s.day.day,s.weather_name()]
	if s.flow.stage!="intro": words.append(T.money(s.day.cash))
	var x:=T.SAFE.position.x
	var y:=T.SAFE.position.y+px*.82
	var span:=T.FONT.get_string_size("".join(words),0,-1,px).x+px*1.4*(words.size()-1)
	var area:=Rect2(x-22,y-px-10,span+44,px+28)
	T.shade(self,area.grow(47),Vector2(.44,.49),.82)
	if T.deep: T.carbon(self,area,.95)
	for i in words.size():
		if i:
			draw_circle(Vector2(x+px*.7,y-px*.32),1.6,Color(T.SOFT,.66),true,-1,true)
			x+=px*1.4
		T.text(self,words[i],x,y,px,T.SOFT if i==1 else T.PAPER)
		x+=T.FONT.get_string_size(words[i],0,-1,px).x

# 只有主动戴上罗盘的玩家看到一枚指针。相邻站台等距时按真实脚点取近处。
func _needle() -> void:
	const Roads=preload("res://raid/avenues.gd")
	const Equipment=preload("res://pack/field_gear.gd")
	var equipped:=false
	for slot in ["饰品一","饰品二","饰品三","饰品四"]:
		if Equipment.ready(s.inv,slot,"compass"):
			equipped=true
			break
	if not equipped: return
	var index:int=s.harbor.trail.road.index
	var offset:float=(index%Roads.SPAN-Roads.PLATFORM)*Roads.WIDTH+s.feet.x-Roads.STOP_X
	var period:float=Roads.SPAN*Roads.WIDTH
	if offset<-.5*period and index>=Roads.SPAN: offset+=period
	if offset>.5*period and index<Roads.COUNT-Roads.SPAN: offset-=period
	var pos:=Vector2(800,64+NightFrame.rect(self).position.y)
	var point:=Vector2.UP if absf(offset)<22. else Vector2.LEFT*signf(offset)
	var across:=point.orthogonal()
	draw_circle(pos,21,Color("142224df"))
	draw_arc(pos,20,0,TAU,44,T.GOLD,1.4,true)
	for d in 8:
		var tick:=Vector2.RIGHT.rotated(TAU*d/8.)
		draw_line(pos+tick*15.,pos+tick*19.,T.SOFT,1.,true)
	for side in [-1,1]:
		draw_colored_polygon(PackedVector2Array([pos+across*4.,pos+point*15.*side,pos-across*4.]),T.RUST if side>0 else T.PAPER)
	draw_circle(pos,2.4,T.GOLD)

func _body_note() -> void:
	var px:=T.px(19)
	var font_width:=T.FONT.get_string_size(_condition,0,-1,px).x
	var anchor:Vector2=world.stage.to_global(world.player.position-Vector2(0,113))
	if world.closeup.visible and world.closeup.caster:
		anchor=world.closeup.projected(world.closeup.caster.head.global_position)+Vector2(95.+font_width*.5,-26.)
	var pos:=Vector2(clampf(anchor.x-font_width*.5,60.,1540.-font_width),clampf(anchor.y-24.,149.,606.))
	var alpha:=smoothstep(0.,.42,_left)
	var area:=Rect2(pos-Vector2(14,px+5),Vector2(font_width+28,px+17))
	T.shade(self,area.grow(17),Vector2(.5,.5),alpha*.95)
	T.text(self,_condition,pos.x,pos.y,px,Color(T.PAPER,alpha))
