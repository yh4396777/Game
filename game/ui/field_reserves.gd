extends Control
## Only current reserves. Players judge distance from their own landmarks.
const T=preload("res://ui/theme.gd")
const Air=preload("res://raid/air.gd")
const Brush=preload("res://ui/ink_reserve.gdshader")
const Studies=preload("res://ui/workbench_studies.gd")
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
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
			bar.position=Vector2(115 if T.large else 90,(58 if T.large else 42)*i)
			bar.size=Vector2(344,48 if i==0 else 40) if T.large else Vector2(291,40 if i==0 else 34)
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

func _symbol(kind:String,at:Vector2,side:int)->void:
	var area:=Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side)
	Studies.draw(self,kind,Rect2(area.position+Vector2(-1,2),area.size),Color(.04,.04,.03,.93))
	Studies.draw(self,kind,area,Color(1.19,1.2,1.2))

func _draw() -> void:
	var px:=T.px(19)
	var y:=31 if T.large else 27
	var gap:=54 if T.large else 40
	T.shade(self,Rect2(Vector2.ZERO,size).grow_individual(60,42,49,37),Vector2(.38,.52),.93)
	if T.deep: T.carbon(self,Rect2(Vector2.ZERO,size).grow(9),.94)
	var side:=44 if T.large else 34
	var center:=Vector2(7+side*.5,y-px*.37)
	_symbol("lungs",center,side)
	_symbol("boots",center+Vector2(0,gap),side)
	T.text(self,"滤罐",side+13,y,px,T.PAPER)
	T.text(self,"体力",side+13,y+gap,px,T.PAPER)
	var start:=size.x-(98 if T.large else 76)
	T.text(self,_time,start,y,px,T.FOCUS)
	_symbol("heart",Vector2(start+side*.32,center.y+gap),side)
	T.text(self,"%d/3"%_health,start+side*.86,y+gap,px,T.PAPER)
