extends RefCounted
## 门右侧的铜链与营业牌共用旧黄铜。拉住链环时，卷闸只抬起一掌。
const Brass=preload("res://art/shop_signs.png")
const LENGTH:=126.
const PULL:=73.
const WALL_X:=550.
const WALL_Y:=305.
const HIT_TIME:=1.125 # 卷闸录音中最后一声撞框。
const TAIL:=.28
const TRAVEL:=.475
var _pose=preload("res://world/station_pose.gd").new()
var _release:=-1.
var _by_hand:=false
var _blend:=0.
var _gripped:=false
var pull:=0.
var sway:=0.
var hand_error:=0.

static func hangs(s)->bool:
	return s.flow.modern and s.flow.stage=="trading"

func drop(by_hand:bool)->void:
	_release=0.
	_by_hand=by_hand

func reset()->void:
	pull=0.
	sway=0.
	_release=-1.
	_blend=0.
	_gripped=false

func advance(m,dt:float,reduced:bool)->float:
	_gripped=m.hand_at=="shutter_pull"
	pull=m.hand_pull if _gripped else 0.
	sway=0.
	if _release>=0.:
		_release+=dt
		# 手拉时从松手的高度继续，同桌演示则从静止位置起动。
		var rise:=1. if _by_hand else smoothstep(0.,.43,_release)
		var t:=maxf(0.,(_release-(.05 if _by_hand else .45))/(HIT_TIME-(.05 if _by_hand else .45)))
		pull=rise*maxf(0.,1.-t*t)
		if not reduced and _release>HIT_TIME:
			var rest:=clampf((_release-HIT_TIME)/TAIL,0.,1.)
			pull=.11*absf(sin(rest*TAU))*(1.-rest)
			sway=.045*sin(rest*TAU)*(1.-rest)
		if reduced: pull=0.
		if _release>=HIT_TIME+TAIL: _release=-1.
	_blend=move_toward(_blend,float(_gripped),dt*(10. if _gripped else 5.))
	return pull*TRAVEL

func center(top:Vector2,scale_px:float)->Vector2:
	return top+Vector2(0,LENGTH+PULL*pull).rotated(sway)*scale_px

func pose(view,screen:Vector2)->void:
	var m=view.caster
	if _blend<=0.: return
	var arm:Node3D=m.joints.Arm1
	# 取近侧肩膀所在的深度，沿镜头射线回投到老雷手边，镜头推近后仍落在铜环上。
	var point:Vector3=view.camera.project_position(screen/view.layer.scale,view.camera.position.z-arm.global_position.z)
	var at:Vector3=m.to_local(point)/m.UNIT
	_pose.facing=-1
	_pose.t=.5
	for key in ["Arm1","Sleeve1","Hand1","Finger1_0","Finger1_1","Finger1_2","Finger1_3"]:
		var joint:Node3D=m.joints[key]
		_pose.saved[joint]=joint.transform
	_pose._grip(m,1,at,smoothstep(0.,1.,_blend))
	var contact:Vector3=m.to_global(_pose.grip_points[1]*m.UNIT)
	hand_error=view.projected(contact).distance_to(screen)

func restore(m)->void:
	_pose.restore(m)

static func draw(c:CanvasItem,top:Vector2,scale_px:float,tension:float,angle:=0.,active:=true)->void:
	var length:=LENGTH+PULL*tension
	c.draw_set_transform(top,angle,Vector2.ONE*scale_px)
	for pass_id in 2:
		var at:=Vector2(3,4) if not pass_id else Vector2.ZERO
		var metal:=Color("060704aa") if not pass_id else (Color(1.47,1.36,1.16) if active else Color(.83,.88,.9))
		c.draw_texture_rect_region(Brass,Rect2(at+Vector2(-12,-7),Vector2(24,25)),Rect2(147,15,80,81),metal)
		var y:=length-11.
		while y>8.:
			var part:=minf(32.,y-8.)
			c.draw_texture_rect_region(Brass,Rect2(at+Vector2(-6,y-part),Vector2(12,part)),Rect2(168,205.-part*3.,39,part*3.),metal)
			y-=32.
		var center:=at+Vector2(0,length)
		var rim:=Color("91673e") if active else Color("514336")
		c.draw_arc(center,13,0,TAU,32,Color("190f0b") if pass_id else metal,7.,true)
		if pass_id:
			c.draw_arc(center,13,0,TAU,32,rim,4.,true)
			c.draw_arc(center,14,-2.97,-.84,18,Color("f2d397") if active else Color("9d876a"),1.6,true)
			c.draw_arc(center,11.5,.21,2.68,18,Color("d8ae79") if active else Color("8e7651"),1.4,true)
			c.draw_texture_rect_region(Brass,Rect2(-6,length-23,12,16),Rect2(168,85,39,62),metal)
	c.draw_set_transform(Vector2.ZERO)
