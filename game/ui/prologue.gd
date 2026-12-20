extends Control
## Observe real milestones. No alternate clock, tutorial inventory, scripted sale or teleport.
signal act(id: String)
const T=preload("res://ui/theme.gd")
var action: Button
var skip: Button
var line: Label
var current:=""
var _last := []
var _area:=Rect2()
var _elapsed:=0.
var _dark:=false
var _ink:=ColorRect.new()

func _ready() -> void:
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	line=T.label(self,"",Rect2(0,674,1600,73),31,T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	line.add_theme_font_override("font",T.story())
	action=T.button(self,"",Rect2(595,749,410,58),_act,false,22)
	action.add_theme_color_override("font_color",T.SOFT)
	skip=T.button(self,"略过序章",Rect2(1344,792,200,58),act.emit.bind("skip"),false,20)
	skip.add_theme_color_override("font_color",T.SOFT)
	for b in [skip,action]:
		b.focus_mode=FOCUS_NONE
		b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
	add_child(_ink)
	_ink.color=Color("040709")
	_ink.size=size
	_ink.mouse_filter=MOUSE_FILTER_IGNORE
	_ink.hide()
	hide()

func _act() -> void:
	if visible and current!="": act.emit(current)

func begin(s) -> void:
	s.market.flags.prologue=true
	_last.clear()
	_elapsed=0.

func finish(s) -> void:
	s.market.flags.erase("prologue")
	_last.clear()
	current=""
	hide()

func active(s) -> bool:
	return s.market.flags.get("prologue",false)

func sync(game,dt: float) -> void:
	var s=game.s
	if not active(s):
		hide()
		return
	if s.day.day!=1 or s.day.hour>=12 or s.trade.serving or s.away() or s.day.shop not in ["fresh","open"]:
		finish(s)
		return
	var m=game.world
	var p=game.panel
	if p.visible or game.paused or game.layout.visible or game.halls.visible or game.notice.visible:
		hide()
		return
	if not game.focus_lost: _elapsed+=dt
	var waiting: bool=m.stair!=0 or m.destination>=0
	var near: String=m.nearby()
	var flags: Dictionary=s.market.flags
	var phrase:=""
	var verb:=""
	var key:=""
	var target:=""
	if s.day.shop=="open":
		phrase="他把伞留在门边，手里攥着几张湿透的钞票。"
		key="E" if near=="till" else ""
		verb="接待陶叔"
		target="till"
	elif s.level==3 and not flags.get("morning_book",false):
		if near=="book":
			phrase="昨晚写的那几行字，还摊在桌上。"
			key="E"
			verb="翻开账本"
		else:
			phrase="卷帘门响了三下。这个点，只有陶叔会来。"
			key="A   D" if p.show_keys else ""
			verb="走到窗边的书桌"
		target="book"
	elif s.level==3 and not flags.get("morning_bag",false):
		phrase="船停了，晚上只能走旧路。手电还在包里吗？"
		key="B"
		verb="查看背包"
		target="bag"
	elif s.level>=2:
		phrase="雨越下越大。别让他在外头等了。" if s.level==3 else "楼下，陶叔又敲了一回门。"
		key="S"
		verb="下楼" if s.level==3 else "下到店里"
		target="stairs"
	else:
		phrase="玻璃门上，那张纸还在。" if flags.get("morning_book",false) else "门上贴着四个字，「照常营业」。"
		key="E" if near=="till" else ("A   D" if s.level==1 else "W")
		verb="翻开门牌" if near=="till" else "走到收银台"
		target="till"
	var model:=[target,phrase,key,verb,waiting,p.large_type,p.deep_ink,p.show_keys,p.quiet_motion]
	show()
	if model!=_last:
		if target=="stairs" and s.level==2 and not flags.get("knock_again",false):
			flags.knock_again=true
			game.audio.cue("knock")
		_last=model
		current=target
		_dark=p.deep_ink
		line.text=phrase
		skip.add_theme_font_size_override("font_size",T.px(20))
		var px:=T.px(28)
		line.add_theme_font_size_override("font_size",px)
		action.text=(key+"　" if p.show_keys and not key.is_empty() else "")+verb
		action.accessibility_name=verb
		action.add_theme_font_size_override("font_size",T.px(22))
		var width:=maxf(575,T.story().get_string_size(phrase,0,-1,px).x+134)
		_area=Rect2(800-width/2,670,width,147)
		queue_redraw()
	line.visible=not waiting
	action.visible=not waiting
	_ink.visible=not p.quiet_motion and _elapsed<.48
	if _ink.visible: _ink.color.a=1.-smoothstep(0.,.48,_elapsed)

func _draw() -> void:
	if not line.visible: return
	T.shade(self,_area.grow(130),Vector2(.5,.5),.88)
	T.carbon(self,_area,.98 if _dark else .82)
	T.shade(self,Rect2(1319,744,281,156),Vector2(.5,.64),.64)
