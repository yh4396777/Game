extends RefCounted
## Only the pick uses this mechanism. The key, latch and final lever remain separate actions.
const T=preload("res://ui/theme.gd")
const Iron=preload("res://ui/ironwork.gd")
const LIMIT:=1.25
const PLAY:=.15
var angle:=0.
var turn:=0.
var seat:float
var pressure:=false
var jam:=false
var recoil:=0.
var direction:=0
var mouse:=false

func _init(seed_value:int,lock:String) -> void:
	# A particular lock keeps its biting point through cancellation and reload.
	var cut:=posmod(hash([seed_value,lock]),10)-5
	seat=(cut+.5)*.22
	if absf(seat)<.21: seat*=2.2

func relax() -> void:
	pressure=false
	mouse=false
	jam=false
	direction=0
	recoil=0.

func reset() -> void:
	relax()
	turn=0.
	angle=0.

func point(local:Vector2) -> void:
	if pressure or turn>.01 or local.length()<36.: return
	angle=clampf(atan2(local.x,maxf(-local.y,.01)),-LIMIT,LIMIT)

func advance(dt:float,sound) -> bool:
	recoil=maxf(0.,recoil-dt)
	if not pressure:
		turn=move_toward(turn,0.,dt*3.8)
		if turn<=.01: angle=clampf(angle+direction*dt*1.32,-LIMIT,LIMIT)
		return false
	var error:=absf(angle-seat)
	# Short travel at the wrong end, almost a full turn of the wrench near the seat.
	var stop:=1. if error<=PLAY else .12+.68*pow(1.-minf(1.,(error-PLAY)/1.68),1.65)
	turn=move_toward(turn,stop,dt*1.54)
	if turn>=1.: return true
	if turn>=stop and not jam:
		jam=true
		recoil=.20
		sound.cue("dial")
	return false

func draw(c:Control,center:Vector2) -> void:
	var hit:=0. if T.reduced else recoil*sin(recoil*97.)*.18
	var tilt:=angle+hit
	c.draw_circle(center,117,Color("151515ef"))
	c.draw_arc(center,109,0.,TAU,80,T.SOFT,2.,true)
	c.draw_arc(center,173,-PI/2-LIMIT,-PI/2+LIMIT,80,Color(T.PAPER,.62),1.5,true)
	for i in range(-10,11):
		var ray:=Vector2.UP.rotated(i*LIMIT/10.)
		c.draw_line(center+ray*166,center+ray*(179 if i%5==0 else 173),T.PAPER,2.,true)
	c.draw_set_transform(center,turn*1.39)
	Iron.disc(c,Vector2.ZERO,94,Color("be9d69"))
	c.draw_line(Vector2(0,-91),Vector2(0,-66),T.PAPER,5.,true)
	c.draw_circle(Vector2.ZERO,23,Color("171514"))
	c.draw_line(Vector2(0,-29),Vector2(0,34),Color("0b0a09"),13.,true)
	# The wide tension wrench moves with the cylinder. The thin pick flexes independently.
	var lever:=PackedVector2Array([Vector2.ZERO,Vector2(15,34),Vector2(169,45)])
	c.draw_polyline(lever,Color("221e18"),17.,true)
	c.draw_polyline(lever,Color("9c8e74"),12.,true)
	c.draw_polyline(lever,Color("e8d2ac"),3.,true)
	c.draw_set_transform(center,tilt)
	var tip:=PackedVector2Array([Vector2(0,8),Vector2(6,-43),Vector2(-3,-87),Vector2(-3,-192)])
	c.draw_polyline(tip,Color("100e0d"),11.,true)
	c.draw_polyline(tip,Color("dddacb"),5.,true)
	c.draw_line(Vector2(-3,-171),Vector2(-3,-231),Color("211c16"),20.,true)
	c.draw_line(Vector2(-3,-171),Vector2(-3,-231),T.GOLD,14.,true)
	c.draw_set_transform(Vector2.ZERO)
	if jam:
		var v:=Vector2.UP.rotated(angle)
		var tangent:=v.orthogonal()*signf(seat-angle)
		var p:=center+v*194.
		c.draw_polyline(PackedVector2Array([p+tangent*18.-v*7.,p+tangent*28.,p+tangent*18.+v*7.]),T.FOCUS,4.,true)
