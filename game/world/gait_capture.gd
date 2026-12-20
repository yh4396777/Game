extends RefCounted
## 按脚步相位重采样动捕。游戏决定移动距离，动捕只决定姿势与重心。
const Keys = preload("res://world/gait_keys.gd")
var frame := PackedFloat32Array()
var run := 0.
var weight := 0.
var _phase := .0

func _init() -> void:
	frame.resize(11)

static func scoop(t: float) -> Vector2:
	var p:=clampf(t,0.,1.)*32.
	var i:=mini(31,floori(p))
	var a:Array=Keys.SCOOP[i]
	var b:Array=Keys.SCOOP[i+1]
	return Vector2(a[0],a[1]).lerp(Vector2(b[0],b[1]),p-i)

func sample(phase: String,t: float,pace: float,dt: float,continuous: bool) -> void:
	var speed:=absf(wrapf(t-_phase,-.5,.5))/maxf(dt,.001)
	if not continuous: run=0.
	elif dt>.0001:
		var rush:=smoothstep(1.66,2.15,speed) if phase=="walk" else 0.
		run=lerpf(run,rush,1.-exp(-dt*12.))
	_phase=t
	weight=pace if phase in ["idle","walk"] else 0.
	if weight<.001: return
	var q:=fposmod(t,1.)*32.
	var a:=floori(q)
	var b:=(a+1)%32
	for i in 11:
		var walk:=lerpf(Keys.WALK[a][i],Keys.WALK[b][i],q-a)
		var jog:=lerpf(Keys.RUN[a][i],Keys.RUN[b][i],q-a)
		frame[i]=lerpf(walk,jog,run)
