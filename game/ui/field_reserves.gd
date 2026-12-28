extends Control
## Only current reserves. Players judge distance from their own landmarks.
const T=preload("res://ui/theme.gd")
const Air=preload("res://raid/air.gd")
const Brush=preload("res://ui/ink_reserve.gdshader")
const Studies=preload("res://ui/workbench_studies.gd")
var _ink:=ShaderMaterial.new()
var _bar:=ColorRect.new()
var _amount:=[-1.,-1.]
var _settle:=1.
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
	add_child(_bar)
	_bar.mouse_filter=MOUSE_FILTER_IGNORE
	_ink.shader=Brush
	_bar.material=_ink

static func clock(seconds:float) -> String:
	var t:=ceili(maxf(0.,seconds))
	return "%d:%02d"%[floori(t/60.),t%60]

func _process(delta:float) -> void:
	if _settle>=1.: return
	_settle=minf(1.,_settle+delta*2.65)
	_ink.set_shader_parameter("settle",_settle)

func _level(value:float) -> void:
	var level:=clampf(value,0.,1.)
	if _amount[1]==level: return
	if absf(level-_amount[1])>.005:
		_settle=1. if T.reduced or _amount[1]<0. else 0.
		_ink.set_shader_parameter("old_amount",maxf(0.,_amount[1]))
		_ink.set_shader_parameter("settle",_settle)
	_amount[1]=level
	_ink.set_shader_parameter("amount",level)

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
	var frame:=preload("res://world/night_frame.gd").rect(self)
	var style:=[T.large,T.deep,T.reduced,s.body.stamina<100.,s.run.health<3]
	if _style!=style:
		_style=style
		_bar.visible=style[3]
		_bar.position=Vector2(247,4) if T.large else Vector2(190,2)
		_bar.size=Vector2(133,40) if T.large else Vector2(108,34)
		var width:float=_bar.position.x+_bar.size.x if _bar.visible else (189. if T.large else 145.)
		if style[4]: width+=114. if T.large else 92.
		size=Vector2(width,48 if T.large else 38)
		_ink.set_shader_parameter("deep",T.deep)
		if T.reduced:
			_settle=1.
			_ink.set_shader_parameter("settle",1.)
		queue_redraw()
	position=Vector2(frame.position.x+49,frame.end.y-31-size.y)
	var cap:=Air.capacity(s)
	if cap<=0.: hide(); return
	_amount[0]=s.run.remaining/cap
	_level(s.body.stamina/100.)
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
	var px:=T.px(21)
	var y:=size.y*.5+px*.36
	T.shade(self,Rect2(Vector2.ZERO,size).grow_individual(44,30,39,32),Vector2(.42,.52),.93)
	if T.deep: T.carbon(self,Rect2(Vector2.ZERO,size).grow(9),.94)
	var side:=42 if T.large else 33
	var center:=Vector2(side*.5,size.y*.5)
	_symbol("lungs",center,side)
	T.text(self,"滤罐",side+7,y,px,T.PAPER)
	T.text(self,_time,side+7+px*2.4,y,px,T.FOCUS)
	if _bar.visible: _symbol("boots",Vector2(_bar.position.x-side*.6,center.y),side)
	if _health<3:
		var start:=size.x-(77 if T.large else 62)
		_symbol("heart",Vector2(start,center.y),side)
		T.text(self,"%d/3"%_health,start+side*.61,y,px,T.PAPER)
