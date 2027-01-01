extends RefCounted
## 左脚跟落地为 0，右脚滞后 8 拍。两只脚各自从跟到掌支撑 11 拍，
## 到对侧的第 4 拍蹬离。最后 5 拍内才把脚送往下一个落点。
const BEATS := 16
const OFF := 11.
const PITCH := [-.17,0.,0.,0.,0.,0.,0.,.025,.14,.36,.62,.865,.61,.22,-.055,-.18]
const CLEAR := [0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,16.,24.,21.,13.]
const TRAVEL := [0.,.194,.54,.81,.942,1.]
const PELVIS := [227.35,226.5,225.5,229.,232.6,233.8,234.4,231.]
const REACH := 1.05
# 由 tailor.gd 靴底纵剖面的下凸包取得。前掌滚向上翘的鞋尖时依次换支点。
const HEEL := Vector2(13.,-19.99934)
const BALL := Vector2(-33.94544,-19.99997)
const EDGE := [Vector2(-38.3157,-18.99814),Vector2(-42.,-17.9),Vector2(-45.,-16.31633)]
var active:=false
var beat:=0.
var shoe:Array[Basis]=[Basis.IDENTITY,Basis.IDENTITY]
var support:=-1
var _age:=0.
var _turning:=false
var _offset:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _start:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _heading:=Vector2.ZERO
var _progress:=0.
var perspective:=false
var _ray:=Vector2.INF
var _correction:=Vector2.ZERO
var _last_beat:=Vector2.ZERO
var _last_span:=0.
var _first:=false
var _release:=.105

# 相邻切线同向才保留速度。鞋底在接触边界恰好为零，拍间不超调。
static func _slope(a:float,b:float) -> float:
	return 0. if a*b<=0. else 2.*a*b/(a+b)

static func _curve(keys:Array,x:float,loop:=true) -> float:
	var n:=keys.size()
	var i:=floori(x)
	var u:=x-i
	if not loop and i>=n-1: return keys.back()
	var a:float=keys[i%n]
	var b:float=keys[(i+1)%n]
	var l:=0. if not loop and i==0 else _slope(a-keys[posmod(i-1,n)],b-a)
	var r:=0. if not loop and i==n-2 else _slope(b-a,keys[(i+2)%n]-b)
	return a+u*(l+u*(3.*(b-a)-2.*l-r+u*(l+r-2.*(b-a))))

static func _rock(angle:float) -> Vector2:
	var tip:=HEEL if angle<0. else BALL
	var x:=tip.x
	if angle>0.:
		for next:Vector2 in EDGE:
			var segment:Vector2=next-tip
			if segment.rotated(angle).y>=0.: break
			x-=segment.length()
			tip=next
	return Vector2(x,0.)-tip.rotated(angle)

func height() -> float:
	return _curve(PELVIS,beat)

func advance(m,s,phase:String,t:float,dt:float) -> void:
	var previous:=active
	active=phase=="walk" and s.walking and m.transit=="" and s.span<=110.
	if not active: return
	beat=fposmod(t,1.)*BEATS
	_first=not previous or not m.initialized or s._facing!=m.direction
	var start:bool=_first and m.initialized and m.last_phase in ["idle","walk"] and dt<=.18
	if _first:
		_offset.fill(Vector3.ZERO)
		_ray=Vector2.INF
		_correction=Vector2.ZERO
		_progress=0.
		_heading=s.heading
		_turning=start and s._facing!=m.direction
		_age=0. if start else 1.
		support=-1
		if start:
			support=0 if s._feet[0].y<s._feet[1].y else 1
			if m.last_phase=="idle" or (m.role!="" and _turning):
				support=1 if fposmod(t,1.)<.5 else 0
			_start.assign(s._feet)
			if m.role!="": _start[support].y=0.
			_release=.105
	_age+=dt
	var before:float=s._last_t
	if start and m.last_phase=="idle": before=preload("res://world/locomotion.gd").start(m.direction)
	var dx:float=m.direction*4.*s.span*wrapf(t-before,-.5,.5)
	if start and m.last_phase=="idle": dx=m.direction*clampf(dx*m.direction,0.,dt*4.8*s.span)
	if start and is_finite(s._last_x) and m.is_inside_tree():
		var moved:float=(m.global_position.x-s._last_x)/maxf(.000001,m.global_basis.y.length()*m.root.basis.x.length())
		if moved*m.direction>0. and absf(moved)<120.: dx=moved
	if support>=0:
		for i in 2: _start[i].x-=dx
		if m.role!="":
			_progress+=absf(dx)/s.span
			if _progress>=2.8: support=-1
			return
		if _turning and absf(_start[support].x)>110.: _release=minf(_release,maxf(0.,_age-dt))
		if _age>.28: support=-1

func pinned() -> int:
	return support if _age<=_release else -1

func ankle(m,s,i:int) -> Vector3:
	var sign_id:=i*2-1
	var u:=fposmod(beat+(8. if i==0 else 0.),BEATS)
	var swing:=_curve(TRAVEL,maxf(0.,u-OFF),false)
	var pitch:float=_curve(PITCH,u)*(1.-.27*m.creeping)
	var clearance:float=_curve(CLEAR,u)*s.strain_scale(m,i)
	s.lift[i]=clearance/24.
	# 人物朝 -X，左右腿的落脚轨道在世界中平行。先解地面位置，最后才
	# 扣除朝向、骨盆扭转和侧移，骨骼动画不会把落点拖走。
	var face:=Basis(Vector3.UP,PI if m.direction>0 else 0.)
	var yaw:=face*Basis(Vector3.UP,-.065*sign_id)
	if m.role!="" and support==i and not _turning:
		yaw=Basis(Vector3.UP,_heading[i]).slerp(yaw,smoothstep(1.75,2.8,_progress))
	var track:Vector3=Basis(Vector3.UP,-m.direction*s.WALK_YAW)*Vector3(0.,0.,sign_id*26.)
	var flat:Vector3=face*(Vector3(s.span*(u*.25-REACH-4.*swing),0.,0.)+track)
	if u<_last_beat[i]:
		_offset[i]=Vector3.ZERO
		_correction[i]=0.
	if _first and support==i and not _turning:
		_offset[i]=(_start[i]-yaw*s.SOLE-flat)*Vector3(1,0,1)
	elif not _first and not is_equal_approx(_last_span,s.span) and u<=OFF and u>=_last_beat[i]:
		_offset[i]+=face*Vector3((_last_span-s.span)*(_last_beat[i]*.25-REACH),0,0)
	_last_beat[i]=u
	if i==1: _last_span=s.span
	flat+=_offset[i]*(1.-swing)
	if support>=0 and (i!=support or _turning):
		var delay:=_release if i==support else 0.
		var w:=smoothstep(delay,delay+.17,_age)
		# 路人转身按行进距离换脚。新方向的脚跟落稳后，承重脚才抬起转向。
		if m.role!="":
			delay=1. if i==support else 0.
			w=smoothstep(delay,delay+1.,_progress)
			yaw=Basis(Vector3.UP,_heading[i]).slerp(yaw,w)
		var from:Vector3=_start[i]-yaw*s.SOLE
		if _turning and i!=support:
			# 换向绕过支撑脚，不能从两靴之间直线穿过。
			var hub:Vector3=_start[support]-yaw*s.SOLE
			var a:=Vector2(from.x-hub.x,from.z-hub.z)
			var b:=Vector2(flat.x-hub.x,flat.z-hub.z)
			var arc:=a.slerp(b,w)
			flat=Vector3(hub.x+arc.x,0.,hub.z+arc.y)
		else:
			flat=Vector3(from.x,0.,from.z).lerp(flat,w)
		pitch*=w
		clearance=lerpf(maxf(0.,_start[i].y),clearance,w)
		if m.role!="": clearance=maxf(clearance,16.*sin(w*PI))
	if perspective:
		# 柜台近景由门外斜走进来。以镜头中心为原点，保留承重脚落地时的横向视线。
		# 摆动段逐渐放掉修正，下一脚按新的距离落地。
		if clearance>.001 or u>OFF:
			_ray[i]=INF
		else:
			var unit:float=m.scale.y*m.root.scale.x
			var spot:Vector3=m.position/unit+flat+yaw*s.SOLE
			if not is_finite(_ray[i]): _ray[i]=spot.x/-spot.z
			_correction[i]=-_ray[i]*spot.z-spot.x
		flat.x+=_correction[i]*(1.-swing)
	var roll:=_rock(pitch)
	var target:Vector3=flat+yaw*Vector3(roll.x,roll.y+clearance,0.)
	var root:Basis=m.root.basis.orthonormalized()
	var hips:Basis=root*m.hips.basis
	shoe[i]=hips.transposed()*yaw*Basis(Vector3.BACK,pitch)
	var hip:Vector3=hips*m.joints["Thigh"+str(sign_id)].position
	hip+=root*Vector3(m.hips.position.x,0.,m.hips.position.z)
	# 髋装在倾斜的骨盆上。先在世界竖直方向求两腿能同时到达的高度。
	return target-hip
