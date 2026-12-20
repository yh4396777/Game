extends Control
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
var game
var prior:=""
var reminder:=false

func setup(main) -> void:
	game=main
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	hide()

func _process(_delta:float) -> void:
	if not game: return
	var s=game.s
	visible=s.away() and s.run.untimed and not game.panel.visible and not game.record_desk.visible and not game.paused and game.world.visible and not game.world.stair
	if not visible: return
	var e=s.run.encounter
	var state: String=str(s.harbor.searched.get("handed",0))+str(s.records.flags.has("turned"))+e.cargo
	if state!=prior:
		prior=state
		game.world.fixtures.queue_redraw()
	if not e.target.is_empty() or s.run.danger(s) or e.linger>0 or e.cycle!="" or e.opportunity(s)!="" or s.harbor.area=="depot":
		reminder=true
		queue_redraw()
	elif reminder:
		reminder=false
		queue_redraw()

func interact() -> bool:
	if not game or not visible or game.world.stair or not game.s.away(): return false
	if game.s.records.counter.near(game.s):
		game.record_desk.open()
		return true
	var run=game.s.run
	if not run.untimed or not run.encounter.interact(run): return false
	game.checkpoint()
	queue_redraw()
	return true

func _caption(p:Vector2,caption:String,tint:Color) -> void:
	var px:=T.px(21)
	var w:=T.FONT.get_string_size(caption,0,-1,px).x+48.
	var left:=clampf(p.x-w*.5,T.SAFE.position.x,T.SAFE.end.x-w)
	var y:=clampf(p.y,103.,755.)
	var area:=Rect2(left,y-px-10,w,px+29)
	T.shade(self,area.grow(23),Vector2(.5,.5),.94)
	if T.deep: T.carbon(self,area,.96)
	T.text(self,caption,left+24,y,px,tint)

func _action(key:int,verb:String) -> String:
	return (Keys.label(key)+"  " if T.hints else "")+verb

# 对手起手时只给一个来得及执行的动作。字幕和操作共用同一行。
func warning_text() -> String:
	var s=game.s
	var run=s.run
	if not run.danger(s): return ""
	var caption:="脚步声靠近" if game.panel.captions else ""
	if not game.world.markers or run.carrying() or run.shaken>0.: return caption
	var action:=""
	if run.rest<=0. and run.nearby(s.feet.x,s.level,run.EVADE_REACH) and s.body.stamina>=run.evade_cost(s):
		action=_action(KEY_SPACE,"侧闪")
	elif run.encounter.cycle=="" and run.nearby(s.feet.x,s.level,116.):
		action=_action(KEY_Q,"接话")
	elif not game.world.quiet and not run.nearby(s.feet.x,s.level,58.) and run.encounter.target.get("state")=="alert":
		action=_action(KEY_SHIFT,"静步")
	return caption+("    " if caption!="" and action!="" else "")+action

func warning_position(anchor:Vector2) -> Vector2:
	var at:=anchor+Vector2(0,54)
	if game.notice.visible and at.y+48.>game.notice.position.y:
		# 路线与剧情短句占用脚下时，移到自己头顶，留出敌人墨痕的位置。
		at.y=maxf(190.,anchor.y-139.*game.world.stage.scale.y)
	return at

# 只留下未划去的墨痕。拍点来自接话，未取得时不留空槽。
func _ink(at:Vector2,marks:int,points:int) -> void:
	var weight:=1.35 if T.large else 1.
	draw_set_transform(at,-.09,Vector2.ONE*weight)
	T.shade(self,Rect2(-44,-31,88,62),Vector2(.5,.5),.89)
	for i in marks:
		var x:=(i-(marks-1)*.5)*10.
		var stroke:=PackedVector2Array([Vector2(x-4,7),Vector2(x-1,-4),Vector2(x+4,-9),Vector2(x+2,-1)])
		draw_colored_polygon(stroke,T.PAPER)
		draw_line(Vector2(x+2,-6),Vector2(x-4,9),T.SOFT,1.,true)
	for i in points:
		draw_circle(Vector2((i-(points-1)*.5)*12,15),3.4,T.GOLD,true,-1,true)
	draw_set_transform(Vector2.ZERO,0)

func _draw() -> void:
	if not game or not visible: return
	var s=game.s
	var run=s.run
	var e=run.encounter
	var stage=game.world.stage
	var anchor:Vector2=stage.to_global(s.feet)
	var a:Dictionary=e.target
	var text:String=e.opportunity(s)
	if s.harbor.area=="depot" and s.level==0 and not s.run.escaped:
		_caption(Vector2(800,142),"临水货梯　·　重伤倒下会溺亡",T.RUST)
	if text.begins_with("E  "): text=_action(KEY_E,text.trim_prefix("E  "))
	if text=="" and s.harbor.area=="ferry" and s.level==1 and absf(s.feet.x-556.)<67 and not e.freight(s).is_empty():
		text="向右靠近交接点  →" if s.feet.x<556. else "←  向左靠近交接点"
	if not a.is_empty() and a.floor==s.level and not a.gone:
		if e.cycle=="shot" and not e.landed and not T.reduced:
			var ray:Vector2=stage.to_global(Vector2(a.x,765.-a.floor*150.-63.))
			var origin:Vector2=stage.to_global(s.feet+Vector2(31.*run.pulse_dir,-68.))
			var t:=clampf((float(e.time)-.055)/.065,0.,1.)
			draw_line(origin.lerp(ray,maxf(t-.126,0.)),origin.lerp(ray,t),Color("ffe5a6"),2.,true)
		var top:Vector2=stage.to_global(Vector2(a.x,765-a.floor*150-140))
		top.y=maxf(top.y,99.)
		if a.get("named",false): _caption(top-Vector2(0,29),"报幕人",T.GOLD)
		if int(a.get("marks",3))<3 or a.state in ["alert","rush"] or int(a.get("points",0))>0:
			_ink(top,int(a.get("marks",3)),int(a.get("points",0)))
		if text=="" and game.world.markers and run.grace<=0. and run.slip<=0.:
			var gap:=absf(a.x-s.feet.x)
			if gap<=116.:
				text=_action(KEY_K,"近身")
			elif gap<=e.REACH and e.armed(s):
				text=_action(KEY_K,"气枪") if not s.carried("pellet").is_empty() else "背包里没有气枪弹"
			elif gap<=226. and e.can_play(s):
				text=_action(KEY_Q,"回放「司机那份呢？」 · 回声 −1" if s.records.flags.has("heard") else "回放「七人到齐」 · 回声 −1")
			elif not game.world.quiet and a.state=="walk": text=_action(KEY_SHIFT,"静步绕行")
	if not game.world.markers: text=""
	if e.linger>0.: text=e.label
	if run.carrying(): text="交给小满…"
	var warning:=warning_text()
	if warning!="":
		_caption(warning_position(anchor),warning,T.GOLD)
	elif text!="" and not game.notice.visible and run.shaken<=0.:
		_caption(anchor+Vector2(0,54),text,T.GOLD if e.linger>0 else T.PAPER)
	if e.cycle!="":
		var ratio:float=e.time/e.SPAN[e.cycle]
		draw_arc(anchor+Vector2(0,-5),24,-PI*.5,TAU*ratio-PI*.5,36,T.GOLD,2.,true)
