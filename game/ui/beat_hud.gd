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
	if not e.target.is_empty() or e.linger>0 or e.cycle!="" or e.opportunity(s)!="":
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
	if text.begins_with("E  "): text=_action(KEY_E,text.trim_prefix("E  "))
	if text=="" and s.harbor.area=="ferry" and s.level==1 and absf(s.feet.x-556.)<67 and not e.freight(s).is_empty():
		text="向右靠近交接点  →" if s.feet.x<556. else "←  向左靠近交接点"
	if not a.is_empty() and a.floor==s.level and not a.gone:
		var top:Vector2=stage.to_global(Vector2(a.x,765-a.floor*150-140))
		top.y=maxf(top.y,99.)
		if a.get("named",false): _caption(top-Vector2(0,29),"报幕人",T.GOLD)
		if int(a.get("marks",3))<3 or a.state in ["alert","rush"] or int(a.get("points",0))>0:
			_ink(top,int(a.get("marks",3)),int(a.get("points",0)))
		if text=="" and game.world.markers:
			var gap:=absf(a.x-s.feet.x)
			if gap<=116.:
				text=_action(KEY_Q,"接话") if a.state in ["alert","rush"] else _action(KEY_K,"回应")
				text+="    "+_action(KEY_SPACE,"侧闪")
			elif gap<=226. and e.can_play(s):
				text=_action(KEY_Q,"回放「司机那份呢？」 · 回声 −1" if s.records.flags.has("heard") else "回放「七人到齐」 · 回声 −1")
			elif a.state=="alert": text=_action(KEY_SPACE,"侧闪")
			elif not game.world.quiet: text=_action(KEY_SHIFT,"静步绕行")
	if not game.world.markers: text=""
	if e.linger>0.: text=e.label
	if run.carrying(): text="交给小满…"
	if text!="" and not game.notice.visible: _caption(anchor+Vector2(0,44),text,T.GOLD if e.linger>0 else T.PAPER)
	if e.cycle!="":
		var ratio:float=e.time/e.SPAN[e.cycle]
		draw_arc(anchor+Vector2(0,-5),24,-PI*.5,TAU*ratio-PI*.5,36,T.GOLD,2.,true)
