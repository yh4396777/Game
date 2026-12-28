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
	if e.receipt!="":
		if not game.notice.visible: game.toast(e.receipt)
		e.receipt=""
		game.world.refresh()
	if state!=prior:
		prior=state
		game.world.fixtures.queue_redraw()
	if not e.target.is_empty() or e.cycle!="" or sound_caption()!="":
		reminder=true
		queue_redraw()
	elif reminder:
		reminder=false
		queue_redraw()

func review() -> void:
	if game.panel.visible or game.world.stair or game.world.nearby()!="handover": return
	var run=game.s.run
	if run.encounter.cycle!="" or run.shaken>0 or run.slip>0: return
	var offer:Dictionary=run.encounter.handover(game.s)
	if not offer: return
	if absf(game.s.feet.x-offer.x)>offer.reach:
		game.world.request("handover")
		return
	game.world.facing=1
	game.show_page("handover",offer.item.id)

func confirm(uid:String) -> void:
	var p=game.panel
	if not p.visible or p.page!="handover" or p.arg!=uid or game.focus_lost or game.paused: return
	var run=game.s.run
	p.clear()
	if game.world.stair or not run.encounter.interact(run,uid):
		game.toast("没交出去，再到跟前看看。")
	else:
		game.s.changed()
		if not run.carrying(): game.toast(run.encounter.label)
	game._sync()
	game.checkpoint()

func _caption(p:Vector2,caption:String,tint:Color) -> void:
	var px:=T.px(21)
	var w:=T.FONT.get_string_size(caption,0,-1,px).x+48.
	var left:=clampf(p.x-w*.5,T.SAFE.position.x,T.SAFE.end.x-w)
	var y:=clampf(p.y,103.,755.)
	var area:=Rect2(left,y-px-10,w,px+29)
	T.shade(self,area.grow(23),Vector2(.5,.5),.94)
	if T.deep: T.carbon(self,area,.96)
	T.text(self,caption,left+24,y,px,tint)

func sound_caption() -> String:
	return "脚步声靠近" if game.panel.captions and game.s.run.danger(game.s) else ""

func caption_position(anchor:Vector2) -> Vector2:
	var at:=anchor+Vector2(0,54)
	if game.notice.visible and at.y+48.>game.notice.position.y:
		# 环境字幕避开人物对白和对手的墨痕。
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
	if not a.is_empty() and a.floor==s.level and not a.gone:
		if e.cycle=="shot" and not e.landed and not T.reduced:
			var ray:Vector2=stage.to_global(Vector2(a.x,765.-a.floor*150.-63.))
			var origin:Vector2=stage.to_global(s.feet+Vector2(31.*run.pulse_dir,-68.))
			var t:=clampf((float(e.time)-.055)/.065,0.,1.)
			draw_line(origin.lerp(ray,maxf(t-.126,0.)),origin.lerp(ray,t),Color("ffe5a6"),2.,true)
		var top:Vector2=stage.to_global(Vector2(a.x,765-a.floor*150-140))
		top.y=maxf(top.y,99.)
		if int(a.get("marks",3))<3 or a.state in ["alert","rush"] or int(a.get("points",0))>0:
			_ink(top,int(a.get("marks",3)),int(a.get("points",0)))
	var caption:=sound_caption()
	if caption!="": _caption(caption_position(anchor),caption,T.GOLD)
	if e.cycle!="":
		var ratio:float=e.time/e.SPAN[e.cycle]
		draw_arc(anchor+Vector2(0,-5),24,-PI*.5,TAU*ratio-PI*.5,36,T.GOLD,2.,true)
