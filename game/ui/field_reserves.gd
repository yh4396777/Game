extends Control
## Only current reserves. Players judge distance from their own landmarks.
const T=preload("res://ui/theme.gd")
const Air=preload("res://raid/air.gd")
const Brush=preload("res://ui/ink_reserve.gdshader")
var _bars:Array[ShaderMaterial]=[]
var _amount:=[-1.,-1.]
var _settle:=[1.,1.]
var _owner:=0
var _health:=0
var _style:=[]
var _time:=""
var _stamina:=-1

func _init() -> void:
	name="FieldReserves"
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()
	for i in 2:
		var bar:=ColorRect.new()
		add_child(bar)
		bar.mouse_filter=MOUSE_FILTER_IGNORE
		var pigment:=ShaderMaterial.new()
		pigment.shader=Brush
		bar.material=pigment
		_bars.append(pigment)

static func clock(seconds:float) -> String:
	var t:=ceili(maxf(0.,seconds))
	return "%d:%02d"%[floori(t/60.),t%60]

func _process(delta:float) -> void:
	for i in 2:
		if _settle[i]>=1.: continue
		_settle[i]=minf(1.,_settle[i]+delta*2.65)
		_bars[i].set_shader_parameter("settle",_settle[i])

func _level(i:int,value:float) -> void:
	var level:=clampf(value,0.,1.)
	if _amount[i]==level: return
	if absf(level-_amount[i])>.005:
		_settle[i]=1. if T.reduced or _amount[i]<0. else 0.
		_bars[i].set_shader_parameter("old_amount",maxf(0.,_amount[i]))
		_bars[i].set_shader_parameter("settle",_settle[i])
	_amount[i]=level
	_bars[i].set_shader_parameter("amount",level)

func sync(s,blocked:bool) -> void:
	var active:=Air.active(s)
	visible=active and not blocked
	if not active:
		_owner=0
		return
	if not visible: return
	var id:int=s.run.get_instance_id()
	if id!=_owner:
		_owner=id
		_amount=[-1.,-1.]
	if _style!=[T.large,T.deep,T.reduced]:
		_style=[T.large,T.deep,T.reduced]
		position=Vector2(49,761 if T.large else 787)
		size=Vector2(570,107) if T.large else Vector2(469,82)
		for i in 2:
			var bar:ColorRect=get_child(i)
			bar.position=Vector2(86 if T.large else 67,(58 if T.large else 42)*i)
			bar.size=Vector2(374,48 if i==0 else 40) if T.large else Vector2(318,40 if i==0 else 34)
			_bars[i].set_shader_parameter("deep",T.deep)
			if T.reduced:
				_settle[i]=1.
				_bars[i].set_shader_parameter("settle",1.)
		queue_redraw()
	var cap:=Air.capacity(s)
	if cap<=0.: hide(); return
	_level(0,s.run.remaining/cap)
	_level(1,s.body.stamina/100.)
	var time:=clock(s.run.remaining)
	if _time==time and _health==s.run.health and _stamina==floori(s.body.stamina): return
	_health=s.run.health
	_stamina=floori(s.body.stamina)
	_time=time
	accessibility_name="滤罐 "+_time+"，体力 %d，健康 %d"%[_stamina,_health]
	queue_redraw()

func _draw() -> void:
	var px:=T.px(19)
	var y:=31 if T.large else 27
	var gap:=54 if T.large else 40
	T.shade(self,Rect2(Vector2.ZERO,size).grow_individual(60,42,49,37),Vector2(.38,.52),.93)
	if T.deep: T.carbon(self,Rect2(Vector2.ZERO,size).grow(9),.94)
	T.text(self,"滤罐",9,y,px,T.PAPER)
	T.text(self,"体力",9,y+gap,px,T.PAPER)
	var start:=size.x-(98 if T.large else 76)
	T.text(self,_time,start,y,px,T.FOCUS)
	for i in 3:
		var x:=start+7+i*(29 if T.large else 22)
		var a:=Vector2(x,y+gap-px*.38)
		var ink:=T.PAPER if i<_health else Color("6b6a67")
		draw_colored_polygon(PackedVector2Array([a+Vector2(-7,8),a+Vector2(-3,-6),a+Vector2(7,-10),a+Vector2(3,4)]),ink)
		if i>=_health: draw_line(a+Vector2(-7,-7),a+Vector2(6,6),Color("111111"),3,true)
