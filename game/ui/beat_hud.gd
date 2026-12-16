extends Control
const T=preload("res://ui/theme.gd")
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
	var w:=T.FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+40.
	var left:=clampf(p.x-w*.5,28.,1572.-w)
	var y:=clampf(p.y,96.,800.)
	draw_rect(Rect2(left,y-26,w,36),Color("101113df"))
	T.text(self,caption,left+20,y,19,tint)

func _draw() -> void:
	if not game or not visible: return
	var s=game.s
	var run=s.run
	var e=run.encounter
	var stage=game.world.stage
	var anchor:Vector2=stage.to_global(s.feet)
	var a:Dictionary=e.target
	var text:String=e.opportunity(s)
	if text=="" and s.harbor.area=="ferry" and s.level==1 and absf(s.feet.x-556.)<67 and not e.freight(s).is_empty():
		text="向右靠近交接点  →" if s.feet.x<556. else "←  向左靠近交接点"
	if not a.is_empty() and a.floor==s.level and not a.gone:
		var top:Vector2=stage.to_global(Vector2(a.x,765-a.floor*150-140))
		top.y=maxf(top.y,99.)
		if a.get("named",false): _caption(top-Vector2(0,29),"报幕人",T.GOLD)
		draw_rect(Rect2(top+Vector2(-45,-16),Vector2(90,33)),Color("0b1017c9"))
		for i in 3:
			var start:=top+Vector2(-29+25*i,-6)
			draw_line(start,start+Vector2(13,1),T.PAPER if i<int(a.get("marks",3)) else Color("555553"),3.3,true)
		for i in 2:
			var at:=top+Vector2(-9+18*i,6)
			draw_circle(at,3.6,T.GOLD if i<int(a.get("points",0)) else Color("59564e"))
		if text=="":
			var gap:=absf(a.x-s.feet.x)
			if gap<=116.:
				text="K  行动   ·   空格  闪避"
				if a.state in ["alert","rush"]: text="Q  回应   ·   "+text
			elif gap<=226. and e.can_play(s):
				text="Q  回放「司机那份呢？」 · 回声 −1" if s.records.flags.has("heard") else "Q  回放「七人到齐」 · 回声 −1"
			elif a.state=="alert": text="空格  闪避   ·   Shift  静步"
			elif not game.world.quiet: text="Shift  静步绕行"
	if e.linger>0.: text=e.label
	if run.carrying(): text="交给小满…"
	if text!="": _caption(anchor+Vector2(0,44),text,T.GOLD if e.linger>0 else T.PAPER)
	if e.cycle!="":
		var ratio:float=e.time/e.SPAN[e.cycle]
		draw_arc(anchor+Vector2(0,-5),24,-PI*.5,TAU*ratio-PI*.5,36,T.GOLD,2.,true)
