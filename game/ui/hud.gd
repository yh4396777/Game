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
	interact = T.label(self,"",Rect2(554,22,492,50),22,T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	interact.hide()
	refresh(false)

func _process(delta: float) -> void:
	if _hint_left <= 0: return
	_hint_left = maxf(0.0,_hint_left-delta)
	if _hint_left == 0: queue_redraw()

func refresh(blocked: bool, active_page := "") -> void:
	_blocked = blocked
	_page = active_page if blocked else ""
	var away: bool = s.away()
	tip = ""
	if not blocked and world.destination < 0 and not world.stair:
		tip = world.nearby()
		if tip == "" or (tip=="bed" and s.day.hour<22): tip = world.guide()
	var patience := ceili(s.trade.patience)
	var waiting: bool = s.day.shop=="open" and not s.trade.serving and not s.trade.queue.is_empty()
	var offscreen: bool = blocked or not world.closeup.visible
	var warning: bool = waiting and patience<=15
	var arrival: bool = waiting and (offscreen or captions) and patience>=59 and not world.closeup.departing()
	var name_id := str(s.trade.current().get("name","")) if waiting else ""
	var state := [blocked,_page,away,ceili(s.run.remaining),s.run.health,world.quiet,
			snappedf(s.run.exit_time,0.1),warning,arrival,name_id,patience if warning else 0]
	if state == _last: return
	_last = state
	interact.visible = (arrival or warning) and _page in ["","pack","inspect","build","industry","market","skills","gear"]
	if interact.visible:
		interact.text = "%s还等 %d 秒" % [name_id,patience] if warning else ("%s到了。" % name_id if offscreen else "门铃响了")
		interact.add_theme_color_override("font_color",T.RUST if warning else T.PAPER)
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
		T.carbon(self,Rect2(600,22,400,50),0.84)
	if not s.away() or (_blocked and _page not in ["pack","inspect","echo","lock","trunk","radio"]): return
	var remaining := ceili(s.run.remaining)
	var caption := "%02d:%02d" % [floori(remaining/60.0),remaining%60]
	var ink := T.RUST if remaining<=60 else T.PAPER
	var px := 31 if world.large_type else 22
	if _page in ["pack","inspect","echo","lock","trunk","radio"]:
		# Stay out of the inventory and the lock. Investigation still costs time.
		T.shade(self,Rect2(653,0,294,85),Vector2(.5,.2),.95)
		T.text(self,caption,739,49,px,ink,122,HORIZONTAL_ALIGNMENT_CENTER)
		if _page in ["pack","inspect","echo"]:
			for x in [873,882]: draw_rect(Rect2(x,31,4,18),T.PAPER)
		if s.run.exit_time>0:
			draw_arc(Vector2(714,39),13,-PI*.5,-PI*.5+TAU*s.run.exit_time/s.run.HOLD,32,T.PAPER,2.3,true)
		return
	_watch(remaining,caption)
	if _hint_left>0:
		T.text(self,_hint,1378,163,px-2,T.PAPER,204,HORIZONTAL_ALIGNMENT_CENTER)

func _watch(seconds: int, caption: String) -> void:
	var center:=Vector2(1484,82)
	var scale_factor:=1.19 if world.large_type else 1.0
	draw_set_transform(center,0,Vector2.ONE*scale_factor)
	var metal := Color("a69674ab")
	var type := T.RUST if seconds<=60 else T.PAPER
	T.shade(self,Rect2(-136,-88,256,177),Vector2(.5,.5),.86)
	draw_arc(Vector2.ZERO,48,0,TAU,88,metal,1.0,true)
	draw_arc(Vector2.ZERO,45,-PI*.5,-PI*.5+TAU*clampf(seconds/480.,0,1),88,Color(type,.81),1.55,true)
	for n in 12:
		var u:=Vector2.UP.rotated(n*PI/6)
		draw_line(u*41,u*38,metal,1.4,true)
	var hand:=Vector2.UP.rotated(seconds*PI/30.)
	draw_line(hand*36,hand*46,type,2.8,true)
	for n in caption.length():
		draw_string(T.FONT,Vector2(-32+n*13,8),caption[n],HORIZONTAL_ALIGNMENT_CENTER,13,20,type)
	if s.run.health<=1 or _hint_left>0:
		for n in 3:
			var start:=PI*.5+(1-n)*.27
			draw_arc(Vector2.ZERO,32,start-.088,start+.088,9,(T.RUST if s.run.health<=1 else T.MINT) if n<s.run.health else Color("554e47"),3.2,true)
	draw_set_transform(Vector2.ZERO,0)
