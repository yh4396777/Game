extends Node2D
## 柜台反打。与侧面机位共用脚步、来客序号和时间，临时画面不持有订单。
const Room=preload("res://art/behind_till.png")
const Keeper=preload("res://world/keeper_3d.gd")
const T=preload("res://ui/theme.gd")
const FRONT:=632.
const SIZE:=Vector2(1600,900)
const FOCAL:=1270.
# 眼高 1.52 米，门楣离地约 2.1 米。机位固定，衣着、身形仍取自同一个角色。
# 路标的 x 是画面横坐标，z 是 1.70 米基准身高在此距离的投影。
const HORIZON:=282.
const EYE:=1.52
const DOOR:=Vector3(399,0,325)
const LINE:=[Vector3(504,0,492),DOOR]
const GLASS:=Rect2(1364,401,144,33)
var _people:=SubViewport.new()
var _lead:Keeper
var _line:Array[Keeper]=[]
var _shadow:=GradientTexture2D.new()
var _feet:Array[Vector2]=[]
var _clock:=0.
var _light:=Color.WHITE
var _rain:=0.
var _x:=764.
var _goal:=764.
var _cut:=0.
var _slot:=-1
var _before:=0
var _paid:=0
var neighbour:AudioStreamPlayer
const Props=preload("res://ui/counter_props.gd")
var handoff:=Props.new()
var _testing:=false
var _doubt:=false

func exchange(kinds:Array,amount:int,handed:int)->void:
	handoff.begin(kinds,amount,handed)
	if T.reduced: handoff.elapsed=Props.DURATION

func _reach(actor:Keeper,spot:Vector3)->void:
	var weight:=handoff.reaching()
	if weight<=0.: return
	var side:=-1
	var arm:Node3D=actor.joints["Arm"+str(side)]
	# 目标由柜沿上物件的投影反算，肩膀的高度与朝向取自眼前的人。
	var center:=spot.x+lerpf(132.,15.,smoothstep(.33,.59,handoff.elapsed))
	var depth:=absf(actor.position.z)-.34
	var tip:=Vector3((center-800.)*depth/FOCAL,(450.-602.)*depth/FOCAL,-depth)
	actor._rest_hand(arm.get_parent().to_local(tip),weight,side)


# 同一块黑玻璃。报价太长或被库存窗挡住时由下方单据接手。
static func register_total(c:CanvasItem,amount:String,tint:Color)->bool:
	var px:=T.px(22)
	if T.FONT.get_string_size(amount,0,-1,px).x>GLASS.size.x: return false
	c.draw_string(T.FONT,GLASS.position+Vector2(0,17+.34*px),amount,HORIZONTAL_ALIGNMENT_CENTER,GLASS.size.x,px,tint)
	return true

func _init()->void:
	_people.transparent_bg=true
	_people.own_world_3d=true
	_people.msaa_3d=Viewport.MSAA_2X
	_people.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(_people)
	var eye:=Camera3D.new()
	eye.fov=rad_to_deg(2.*atan(450./FOCAL))
	_people.add_child(eye)
	_lead=Keeper.new("buyer")
	_people.add_child(_lead)
	for n in LINE.size():
		var guest:=Keeper.new("buyer")
		_people.add_child(guest)
		_line.append(guest)
	_shadow.fill=GradientTexture2D.FILL_RADIAL
	_shadow.fill_from=Vector2(.5,.5)
	_shadow.fill_to=Vector2(1.,.5)
	_shadow.gradient=Gradient.new()
	_shadow.gradient.colors=PackedColorArray([Color("090807ed"),Color("07070700")])
	hide()

func waiting_count()->int:
	return _line.filter(func(person):return person.visible).size()

func leave()->void:
	handoff=Props.new()
	_paid=0
	_people.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()

func frame(column:bool,retail:bool,instant:bool)->void:
	_goal=937. if retail else (590. if column else 764.)
	if instant: _x=_goal

# 用投影高度确定远近。柜台前脚底低于画幅，门槛处的人则露出鞋底接触影。
func _pose(actor:Keeper,spot:Vector3,yaw:float,walk:float,phase:float,light:float)->void:
	var depth:=FOCAL*1.7/spot.z
	var foot:=HORIZON+spot.z*EYE/1.7
	actor.position=Vector3(spot.x-800.,450.-foot,-FOCAL)*(depth/FOCAL)
	actor.speaking=actor==_lead and walk<.01
	actor.receiving=actor.speaking
	actor.lighting(Color("283440").lerp(Color("bac7d3"),light),Color("ffdcac")*.91*light,.82)
	actor.set_stride(160.,260.)
	actor.perform("walk" if walk>.01 else "idle",phase,-1,0.,false,_rain>.45,_clock)
	actor.rotation.y=PI*.5-actor.root.rotation.y+yaw
	# 横版原姿态仰头看高柜。正面接待时看向老雷，翻货时目光落回木台。
	if actor==_lead:
		actor.complexion.set_shader_parameter("utterance",0.)
		actor.complexion.set_shader_parameter("smile",0.)
	if actor.speaking:
		actor.head.rotation.z+=.155+.145*smoothstep(770.,930.,_x)
		if _testing:
			actor.head.rotation.z+=.075*sin(_clock*1.6)
			actor.head.rotation.x=.07 if _doubt else .02
		_reach(actor,spot)
		actor.head.rotation.y=-.095-clampf((_x-800.)/FOCAL,-.16,.16)
		if not T.reduced:
			# 钱落到柜沿，先看零钱再抬眼致意。撤单没有交接动作。
			if handoff.amount>0:
				var t:=handoff.elapsed
				actor.head.rotation.z+=.17*smoothstep(.01,.19,t)*(1.-smoothstep(.35,.55,t))
				actor.complexion.set_shader_parameter("smile",.63*smoothstep(.27,.54,t)*(1.-smoothstep(.55,.8,t)))
			elif neighbour: neighbour.act(actor)
	for mat in [actor.surface,actor.finish,actor.complexion]:
		mat.set_shader_parameter("air",.04+.2*(1.-light))
		mat.set_shader_parameter("window_light",Vector4(.24,.32,.39,-.78))
	if foot<FRONT+24.: _feet.append(Vector2(spot.x,foot))

func update(c,delta:float)->void:
	if not visible:
		_cut=0. if T.reduced else .25
		_slot=-1
		_x=764.
		_goal=_x
		show()
		_people.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	if _people.size!=c.view.size: _people.size=c.view.size
	_clock=c.clock
	_cut=move_toward(_cut,0.,delta)
	_x=lerpf(_x,_goal,1.-exp(-13.*delta))
	_rain=c._life.rain
	_light=Color.WHITE.lerp(Color("a7b5d1"),smoothstep(14.,19.,c._s.day.hour))
	_feet.clear()
	var t=c._s.trade
	_testing=t.serving and t.current().has("antique")
	_doubt=_testing and t.current().get("reconsidered",false)
	var arrival:=clampf((c.guest_x-300.)/313.,0.,1.)
	var leaving:bool=c.departing()
	if T.reduced: arrival=1.
	var front:=Vector3(_x,0,975)
	_lead.visible=c.visitor.visible
	if _lead.visible:
		if _slot!=c._visit:
			_slot=c._visit
			_before=t.received
			if t.serving: handoff=Props.new()
			_lead.initialized=false
		_lead.as_guest(c.visitor.role,c._person,c._picture_id)
		var start:Vector3=Vector3(320,0,310) if leaving else LINE[0]
		var step:=smoothstep(0.,1.,arrival)
		var pos:=start.lerp(front,step)
		var turn:=1.-smoothstep(.76,1.,arrival)
		if leaving: pos.x-=155.*sin(step*PI)
		var yaw:=(-2.48 if leaving else .55)*turn+.045
		_pose(_lead,pos,yaw,turn,(1.-step)*(3. if leaving else -1.56),step)
	_paid=(handoff.amount if handoff.amount else maxi(0,t.received-_before)) if leaving else 0
	# 候客保留衣着轮廓，只在走出门口的背光后照亮脸。
	for i in _line.size():
		var actor:=_line[i]
		var index:=i+(0 if leaving else 1)
		actor.visible=index<t.queue.size()
		if not actor.visible: continue
		var dest:Vector3=LINE[i]
		var from:Vector3=LINE[1] if i==0 else Vector3(352,0,288)
		var u:=1. if leaving else smoothstep(.18,1.,arrival)
		var guest:Dictionary=t.queue[index]
		var role:String=guest.id if guest.id in ["tao","vendor"] else "buyer"
		actor.as_guest(role,guest.id,preload("res://world/cast_faces.gd").key(guest))
		_pose(actor,from.lerp(dest,u),.56+.12*i,1.-u,u*1.45,0.)
		if _testing and not T.reduced:
			actor.head.rotation.x+=.09*sin(_clock*1.4+i)
	queue_redraw()

func _draw()->void:
	draw_texture_rect(Room,Rect2(Vector2.ZERO,SIZE),false,_light)
	for foot in _feet:
		draw_texture_rect(_shadow,Rect2(foot-Vector2(73,12),Vector2(146,24)),false)
	if not T.reduced:
		for i in int(_rain*114.):
			var r:=Vector2(267.+fmod(i*173.72,1080.),176.+fmod(19.23*i+_clock*(270.+i%5*60.),254.))
			draw_line(r,r+Vector2(-2,11),Color("d9f4ff33"),1.1,true)
	var crop:=Rect2(0,0,1600,FRONT)
	draw_texture_rect_region(_people.get_texture(),crop,Rect2(Vector2.ZERO,crop.size*Vector2(_people.size)/SIZE))
	draw_texture_rect(_shadow,Rect2(_x-298,FRONT-4,596,57),false,Color(1,1,1,.38))
	if _testing and _rain>.2 and not T.reduced:
		for i in 5:
			var t:=fmod(_clock*1.78+i*.41,1.)
			var pt:=Vector2(_x+(-160 if i%2 else 152)+i*5.,523.+101.*t)
			draw_line(pt,pt+Vector2(0,4.+5.*t),Color("bad7e299"),1.35,true)
	if _paid:
		handoff.draw(self,_x)
	if _paid!=0 and not register_total(self,T.money(_paid,true),T.GOLD):
		T.carbon(self,Rect2(1260,568,280,56),.95)
		draw_string(T.FONT,Vector2(1260,608),T.money(_paid,true),HORIZONTAL_ALIGNMENT_CENTER,280,T.px(22),T.GOLD)
	if _cut>0.: draw_rect(Rect2(Vector2.ZERO,SIZE),Color(.02,.026,.03,smoothstep(0.,.25,_cut)*.94))
