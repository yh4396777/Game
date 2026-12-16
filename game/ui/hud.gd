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
var _hint := ""
var _hint_left := 0.0
var _health := -1
var captions := false
var _stealth := false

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
	Pocket.draw(b,kind,hot)
	if not hot: return
	var key:=Keys.label(KEY_P if kind=="mobile" else KEY_TAB)
	var label:=b.accessibility_name+("   "+key if T.hints else "")
	var px:=T.px(T.CAPTION)
	var w:=T.FONT.get_string_size(label,0,-1,px).x
	var x:float=-w-7 if kind=="mobile" else b.size.x+7
	T.shade(b,Rect2(x-38,0,w+76,64).grow(8),Vector2(.5,.5),.95)
	T.text(b,label,x,32+px*.35,px,T.FOCUS)

func _process(delta: float) -> void:
	if _hint_left <= 0: return
	_hint_left = maxf(0.0,_hint_left-delta)
	if _hint_left == 0: queue_redraw()

func refresh(blocked: bool, active_page := "") -> void:
	_blocked = blocked
	_page = active_page if blocked else ""
	var away: bool = s.away()
	for key in ["mobile","bag"]:
		var button=get_node_or_null(key)
		if button: button.visible=s.flow.modern and not blocked and not world.closeup.departing()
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
	var state := [s.get_instance_id(),s.flow.modern,s.day.day,s.day.cash,T.hints,blocked,_page,away,T.large,T.deep,ceili(s.run.remaining),s.run.health,world.quiet,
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
	if not away or (s.flow.modern and s.flow.stage!="trading"):
		_hint_left = 0
		_health = -1
		_stealth = false
	elif _health != s.run.health or _stealth != world.quiet:
		if _health >= 0 and s.run.health < _health:
			_hint = "伤得不轻，再受伤就得撤回。" if s.run.health==1 else "擦伤了。"
		else:
			_hint = "静步" if world.quiet else "正常行走"
		_hint_left = 0.0 if _health<0 and not world.quiet else 2.5
		_health = s.run.health
		_stealth = world.quiet
	queue_redraw()

func _draw() -> void:
	if interact.visible:
		T.carbon(self,interact.get_rect().grow(3),.91)
	if s.flow.modern:
		if not _blocked:
			_day_line()
		if _hint_left>0 and (_page=="" or _page=="pack"):
			var px:=T.px(T.BODY)
			var width:=T.FONT.get_string_size(_hint,0,-1,px).x+54
			var bounds:=Rect2(800-width*.5,14 if _blocked else 35,width,px+29)
			T.carbon(self,bounds,.93)
			T.text(self,_hint,bounds.position.x,bounds.get_center().y+px*.35,px,T.PAPER,width,HORIZONTAL_ALIGNMENT_CENTER)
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
	if _hint_left>0:
		var bounds:=Rect2(1304,183 if T.large else 146,240,56)
		T.shade(self,bounds.grow(24),Vector2(.5,.5),.92)
		T.text(self,_hint,bounds.position.x,bounds.get_center().y+px*.33,T.px(20),T.PAPER,bounds.size.x,HORIZONTAL_ALIGNMENT_CENTER)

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
	var words:=["第 %d 日" % s.day.day,s.weather_name(),"%d G" % s.day.cash]
	var x:=T.SAFE.position.x
	var y:=T.SAFE.position.y+px*.82
	var span:=T.FONT.get_string_size("".join(words),0,-1,px).x+px*2.8
	var area:=Rect2(x-22,y-px-10,span+44,px+28)
	T.shade(self,area.grow(47),Vector2(.44,.49),.82)
	if T.deep: T.carbon(self,area,.95)
	for i in words.size():
		if i:
			draw_line(Vector2(x+px*.7,y-px*.65),Vector2(x+px*.7,y),Color(T.SOFT,.46),1.3,true)
			x+=px*1.4
		T.text(self,words[i],x,y,px,T.SOFT if i==1 else T.PAPER)
		x+=T.FONT.get_string_size(words[i],0,-1,px).x
