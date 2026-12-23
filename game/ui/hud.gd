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
var _lesson:Button
var _unread:=false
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

func _ready() -> void:
	add_child(reserves)
	_lesson=T.button(self,"",Rect2(),command.emit.bind("follow_lesson"))
	_lesson.name="OpeningStep"
	_lesson.hide()
	_lesson.add_theme_color_override("font_outline_color",Color("080d10dd"))
	_lesson.add_theme_constant_override("outline_size",5)
	for state in ["hover","pressed"]: _lesson.add_theme_stylebox_override(state,T.keycap(Color("263838c0"),Color("829c9575")))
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
	if s.away() or (not hot and not (kind=="bag" and s.flow.stage=="intro")): return
	var key:=Keys.label(KEY_P if kind=="mobile" else KEY_TAB)
	var label:=b.accessibility_name+("   "+key if T.hints else "")
	var px:=T.px(T.CAPTION)
	var w:=T.FONT.get_string_size(label,0,-1,px).x
	var x:float=(-w-98 if kind=="bag" else -w-7) if s.away() else (-w-7 if kind=="mobile" else b.size.x+7)
	T.shade(b,Rect2(x-38,0,w+76,64).grow(8),Vector2(.5,.5),.95)
	T.text(b,label,x,32+px*.35,px,T.FOCUS)

func _process(delta: float) -> void:
	if _left>0. and is_visible_in_tree() and not _blocked:
		_left=maxf(0.,_left-delta)
		queue_redraw()

func _guide(blocked:bool) -> void:
	if not _lesson: return
	_lesson.visible=not blocked and not s.away() and world.markers and s.flow.guiding(s) and world.building.opening.scene=="" and not s.trade.serving and not world.closeup.departing() and world.destination<0 and not world.stair and not s.flow.report
	if not _lesson.visible: return
	var target:=preload("res://world/threshold.gd").guide(s)
	var key:=KEY_P if s.flow.objective_key()==KEY_P else KEY_E
	if key==KEY_E and (not world.places.has(target) or (target in ["bedside","closet_home"] and world.nearby()==target and world._focus_id==target)):
		_lesson.hide()
		return
	var caption:=Keys.hint(key,s.flow.objective(s),T.hints and (key==KEY_P or world.nearby() in ["",target]))
	var px:=T.px(20)
	if _lesson.text!=caption or _lesson.get_theme_font_size("font_size")!=px:
		_lesson.text=caption
		_lesson.accessibility_name=caption
		_lesson.add_theme_font_size_override("font_size",px)
		_lesson.size=Vector2(ceilf(T.FONT.get_string_size(caption,0,-1,px).x)+40,px+27)
	_lesson.position=Vector2(T.SAFE.end.x-_lesson.size.x,37)

func refresh(blocked: bool, active_page := "") -> void:
	reserves.sync(s,blocked or world.stair or world.transitioning())
	_blocked = blocked
	_page = active_page if blocked else ""
	var away: bool = s.away()
	if s.flow.modern and not away and not blocked and not s.trade.serving and _condition!=s.body.status():
		_condition=s.body.status()
		_left=5. if _condition!="" else 0.
	_guide(blocked)
	if _unread!=s.flow.unread(s):
		_unread=s.flow.unread(s)
		if has_node("mobile"): get_node("mobile").queue_redraw()
	for key in ["mobile","bag"]:
		var button=get_node_or_null(key)
		if button:
			button.visible=s.flow.modern and s.flow.pocket(key) and world.building.opening.scene!=key and not blocked and not world.closeup.departing()
			button.position.x=(1352 if key=="mobile" else 1446) if away else (713 if key=="mobile" else 807)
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
			snappedf(s.run.exit_time,0.1),warning,arrival,name_id,patience if warning else 0]
	if state == _last: return
	_last = state
	interact.visible = (arrival or warning) and _page not in ["pause","access","help","settings","save_error"]
	if interact.visible:
		interact.text = "%s还等 %d 秒" % [name_id,patience] if warning else ("%s到了。" % name_id if offscreen else "门铃响了")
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
	if not s.away() or (_blocked and _page not in ["pack","inspect","echo","lock","trunk","radio"]): return
	var remaining := ceili(s.run.remaining)
	var caption := "%02d:%02d" % [floori(remaining/60.0),remaining%60]
	var ink := T.RUST if remaining<=60 else T.PAPER
	var px := T.px(T.BODY)
	if _page in ["pack","inspect","echo","lock","trunk","radio"]:
		# Stay out of the inventory and the lock. Investigation still costs time.
		var center:=Vector2(800,57)
		var zone:=Rect2(center-Vector2(114,28),Vector2(228,56))
		T.shade(self,zone.grow(23),Vector2(.5,.48),.96)
		if T.deep: T.carbon(self,zone,.99)
		T.text(self,caption,739,center.y+px*.36,px,ink,122,HORIZONTAL_ALIGNMENT_CENTER)
		if _page in ["pack","inspect","echo"]:
			for x in [866,875]: draw_rect(Rect2(x,center.y-9,4,18),T.PAPER)
		if s.run.exit_time>0:
			draw_arc(Vector2(722,center.y),13,-PI*.5,-PI*.5+TAU*s.run.exit_time/s.run.HOLD,32,T.PAPER,2.3,true)
		return
	_watch(remaining,caption)

func _watch(seconds: int, caption: String) -> void:
	var center:=Vector2(1469,106) if T.large else Vector2(1484,87)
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
	var hand:=Vector2.UP.rotated(seconds*PI/30.)
	draw_line(hand*36,hand*46,type,2.8,true)
	for n in caption.length():
		draw_string(T.FONT,Vector2(-35+n*14,8),caption[n],HORIZONTAL_ALIGNMENT_CENTER,14,22,type)
	draw_set_transform(Vector2.ZERO,0)

func _day_line() -> void:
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
	var offset:float=(index%Roads.SPAN-Roads.PLATFORM)*Roads.WIDTH+s.feet.x-827.
	var period:float=Roads.SPAN*Roads.WIDTH
	if offset<-.5*period and index>=Roads.SPAN: offset+=period
	if offset>.5*period and index<Roads.COUNT-Roads.SPAN: offset-=period
	var pos:=Vector2(800,64)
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
