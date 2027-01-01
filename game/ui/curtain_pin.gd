extends RefCounted
## 银桥戏院另装在扬声器外侧的换幕销。卡槽、活动头与拾取点共用机身坐标。
const REST:=Vector3(-1.593,-.105,-1.168)
const SLIDE:=Vector3(0,-.444,0)
const WARNING:="换幕销推到底，第四圈那声响就没了，没法再录。"
var grip:Node3D
var amount:=0.

func attach(model,latched:bool)->void:
	var block:Node3D=model._pivot(model.pieces.body,REST+SLIDE*.5+Vector3.BACK*.094)
	model._block(block,Vector3.ZERO,Vector3(.217,.873,.147),model.BRONZE,.043,model.METAL)
	model._block(block,Vector3.FORWARD*.077,Vector3(.132,.551,.029),model.DARK,.021)
	for sign in [-1.,1.]:
		var bolt:=Vector3(0,.363*sign,-.082)
		model._disc(block,bolt,.036,.029,model.STEEL)
		model._block(block,bolt+Vector3.FORWARD*.018,Vector3(.051,.012,.01),model.INK,.003).rotation.z=sign*.61
	for i in 4:
		model._block(block,Vector3(.084,.162-i*.108,-.081),Vector3(.034,.01,.008),model.BRASS,.002)
	grip=model._pivot(model.pieces.body,REST)
	model._disc(grip,Vector3.FORWARD*.024,.076,.123,model.STEEL)
	model._disc(grip,Vector3.FORWARD*.088,.116,.054,model.BRASS)
	model._disc(grip,Vector3.FORWARD*.119,.089,.026,model.RED)
	for i in 3:
		model._block(grip,Vector3(0,.042-i*.042,-.135),Vector3(.114,.013,.009),model.BRONZE,.003)
	set_amount(float(latched))

func set_amount(value:float)->void:
	amount=clampf(value,0.,1.)
	if is_instance_valid(grip): grip.position=REST+SLIDE*amount

func spot(stage,progress:float)->Vector2:
	return stage.eye.unproject_position(stage.model.to_global(REST+SLIDE*progress+Vector3.FORWARD*.129))

func visible(stage)->bool:
	if not is_instance_valid(grip) or stage.exploded or not stage.face("cover"): return false
	var from:Vector2=spot(stage,0.)
	var to:Vector2=spot(stage,1.)
	var window:=Rect2(24,82,984,642)
	return window.has_point(from) and window.has_point(to) and from.distance_to(to)>34. and (stage.model.basis*Vector3.FORWARD).normalized().z>.72

func move(stage,mouse:Vector2)->void:
	var from:Vector2=spot(stage,0.)
	var to:Vector2=spot(stage,1.)
	var touch:=Geometry2D.get_closest_point_to_segment(mouse,from,to)
	set_amount(from.distance_to(touch)/from.distance_to(to) if touch.distance_to(mouse)<46. else .0)
