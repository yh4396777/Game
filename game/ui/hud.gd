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

func _ready() -> void:
	for data in [["P","手机","mobile"],["Tab","随身包","bag"]]:
		var b:=T.button(self,data[0],Rect2(0,0,76,52),command.emit.bind(data[2]),false,22)
		b.accessibility_name=data[1]
		b.tooltip_text=data[1]+"  "+data[0]
		b.mouse_entered.connect(func(): b.tooltip_text=data[1]+"  "+preload("res://ui/keymap.gd").label(KEY_P if b.name=="mobile" else KEY_TAB))
		b.add_theme_stylebox_override("normal",T.box(Color("0e1419a8"),Color("dbd1b640"),1,6))
		b.text=""
		b.draw.connect(_app_icon.bind(b,data[2]))
		b.name=data[2]
		b.position=Vector2(712 if data[0]=="P" else 810,820)
		b.hide()

func _app_icon(b:Button,kind:String) -> void:
	var ink:=T.GOLD if b.is_hovered() or b.has_focus() else T.PAPER
	if kind=="mobile":
		b.draw_rect(Rect2(28,10,20,32),ink,false,2)
		b.draw_rect(Rect2(32,15,12,18),Color(ink,.62))
		b.draw_circle(Vector2(38,37),1.5,ink)
	else:
		b.draw_arc(Vector2(38,17),6,PI,TAU,14,ink,2,true)
		b.draw_rect(Rect2(24,17,28,24),ink,false,2)
		b.draw_line(Vector2(24,26),Vector2(52,26),ink,2)
		for x in [31,45]: b.draw_line(Vector2(x,23),Vector2(x,31),ink,2)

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
	if s.flow.modern and not blocked:
		var status:=[s.day.day,s.day.hour,s.day.cash,s.day.pressure,s.flow.objective(s),s.run.health,s.day.shop]
		if get_meta("today",[])!=status:
			set_meta("today",status)
			queue_redraw()
	tip = ""
	if not blocked and world.destination < 0 and not world.stair:
		tip = world.nearby()
		if tip == "" or (not s.flow.modern and tip=="bed" and s.day.hour<22): tip = world.guide()
	var patience := ceili(s.trade.patience)
	var waiting: bool = s.day.shop=="open" and not s.trade.serving and not s.trade.queue.is_empty() and world.can_process()
	var offscreen: bool = blocked or not world.closeup.visible
	var warning: bool = waiting and patience<=15
	var arrival: bool = waiting and (offscreen or captions) and patience>=59 and not world.closeup.departing()
	var name_id := str(s.trade.current().get("name","")) if waiting else ""
	var state := [blocked,_page,away,T.large,T.deep,ceili(s.run.remaining),s.run.health,world.quiet,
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
	if not away:
		_hint_left = 0
		_health = -1
		_stealth = false
	elif _health != s.run.health or _stealth != world.quiet:
		_hint = "体力  %d / 3" % s.run.health if _health != s.run.health else ("静步" if world.quiet else "正常行走")
		_hint_left = 0.0 if _health<0 and s.run.health==3 else 2.5
		_health = s.run.health
		_stealth = world.quiet
	queue_redraw()

func _draw() -> void:
	if interact.visible:
		T.carbon(self,interact.get_rect().grow(3),.91)
	if s.flow.modern:
		if _blocked:
			if s.away() and _page=="pack" and s.flow.stage=="trading" and _hint_left>0:
				T.carbon(self,Rect2(672,14,256,48),.91)
				T.text(self,_hint,684,47,T.px(20),T.PAPER,232,1)
			return
		var d=s.day
		var hint:String=s.flow.objective(s)
		if s.away() and s.flow.stage=="trading":
			hint="体力  %d / 3   ·   %s"%[s.run.health,s.harbor.title()]
		var text:="第 %d 日   %02d:00   %s   %d G"%[d.day,d.hour,s.weather_name(),d.cash]
		if d.pressure>0: text+="   压力 %d/5"%d.pressure
		var zone:=Rect2(37,36,436 if not T.large else 536,89)
		T.shade(self,zone.grow(31),Vector2(.5,.5),.93)
		T.text(self,text,52,66,T.px(20),T.PAPER,zone.size.x-12)
		T.text(self,hint,52,105,T.px(20),T.SOFT,zone.size.x-12)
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
	if s.run.health<=1 or _hint_left>0:
		for n in 3:
			var start:=PI*.5+(1-n)*.27
			draw_arc(Vector2.ZERO,32,start-.088,start+.088,9,(T.RUST if s.run.health<=1 else T.MINT) if n<s.run.health else Color("554e47"),3.2,true)
	draw_set_transform(Vector2.ZERO,0)
