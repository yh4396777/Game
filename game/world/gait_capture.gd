extends RefCounted
## 按脚步相位重采样动捕。游戏决定移动距离，动捕只决定姿势与重心。
const Keys = preload("res://world/gait_keys.gd")
var frame := PackedFloat32Array()
var run := 0.
var weight := 0.
var _phase := .0

# CMU 02_01 去掉匀速位移后的骨盆前进、左右承重、髋侧倾及胸廓俯仰。
func balance(t:float) -> Vector4:
	var q:=32.*t+1.25
	var i:=floori(q)
	var out:=Vector4.ZERO
	for c in 4:
		var k:=Keys.BALANCE
		out[c]=cubic_interpolate(k[i%32][c],k[(i+1)%32][c],k[posmod(i-1,32)][c],k[(i+2)%32][c],q-i)
	return out

# CMU 02_01 / 02_03 采用不同的摆臂提前量。用一侧和另一侧相隔半圈的
# 实测值配对，去掉演员单边屈肘的偏置。前臂仍保留相对上臂的延迟。
static func _key(clip:Array,i:int,c:int) -> float:
	var peer:=c+3 if c in [5,6,7] else c-3
	return .5*(clip[posmod(i,32)][c]+clip[posmod(i+16,32)][peer])

static func _track(clip:Array,q:float,c:int) -> float:
	var i:=floori(q)
	return cubic_interpolate(_key(clip,i,c),_key(clip,i+1,c),_key(clip,i-1,c),_key(clip,i+2,c),q-i)

func arms(t:float,running:bool,stairs:bool,down:bool,load:float) -> Vector3:
	# 跑动原片上臂在脚跟着地前约 4 个采样点已回摆，按实际触地相位重定时。
	var clip:Array=Keys.RUN if running else Keys.WALK
	var q:=32.*t+(-3.4 if running else (2.6 if stairs else 1.2))
	var upper:=.5*(_track(clip,q,5)-_track(clip,q,8))
	var left:=_track(clip,q,6)
	var right:=_track(clip,q,9)
	var amplitude:=1.-clampf(load,0.,.64)
	var arc:=upper+.16*(left-right)
	if stairs:
		# 楼梯上手放在身侧维持平衡。肘角跟随承重，绝不随每次抬靴猛收。
		var tuck:=-.31 if down else -.43
		return Vector3(arc*.32*amplitude,tuck+.08*left,tuck+.08*right)
	if running:
		return Vector3(arc*.81*amplitude,-.99+.49*(left+1.6),-.99+.49*(right+1.6))
	return Vector3(arc*.70*amplitude,-.175+.17*left,-.175+.17*right)

func _init() -> void:
	frame.resize(11)

static func scoop(t: float) -> Vector2:
	var p:=clampf(t,0.,1.)*32.
	var i:=mini(31,floori(p))
	var a:Array=Keys.SCOOP[i]
	var b:Array=Keys.SCOOP[i+1]
	return Vector2(a[0],a[1]).lerp(Vector2(b[0],b[1]),p-i)

func sample(phase: String,t: float,pace: float,dt: float,continuous: bool,run_target:=-1.) -> void:
	var speed:=absf(wrapf(t-_phase,-.5,.5))/maxf(dt,.001)
	if not continuous: run=0.
	elif dt>.0001:
		var rush:=smoothstep(1.66,2.15,speed) if run_target<0. else run_target
		if phase!="walk": rush=0.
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
