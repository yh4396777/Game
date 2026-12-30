extends RefCounted
## Temporary work layer over the regular keeper rig. Save the unmodified
## local transforms for the next perform(), including duplicate render calls.
const Capture=preload("res://world/gait_capture.gd")
const Props=preload("res://world/hand_props.gd")
const HANDS:=[-1,1]
const CLAMP_START:=.39
const CLAMP_END:=.73
var t:=0.
var action:=""
var load_kind:=""
var anchor:=Vector2.ZERO
var plane
var saved:={}
var cargo: Node3D
var contact:=false
var pins:={}
var grip_points:={}
var error_px:=0.
var sole:=Vector2.ZERO
var pixel:=1.
var facing:=1
var into_store:=false

func restore(_model) -> void:
	for part: Node3D in saved:
		part.transform=saved[part]
	saved.clear()

func release(model) -> void:
	restore(model)
	model.station=null
	model.complexion.set_shader_parameter("grip",model.grasp)
	if cargo:
		cargo.hide()
		cargo.queue_free()
		cargo=null

func crank() -> float:
	return smoothstep(.41,.69,t)

func knob() -> Vector2:
	if action=="valve":
		var a:=lerpf(-2.4,-.46,crank())
		return anchor+Vector2.from_angle(a)*pixel*18.
	if action=="lever":
		return anchor+Vector2.from_angle(-2.18+1.31*crank())*pixel*34.
	return anchor

func _rig_point(m,pt: Vector2,z: float) -> Vector3:
	if not plane:
		return Vector3((pt.x-sole.x)/pixel,(sole.y-pt.y)/pixel,z)
	# The shop uses an off-axis frustum. Intersect a camera ray with
	# the keeper's hand plane so even a side-on tap stays in his fingers.
	# Screen coordinates are defined by the zero-depth shop slice, including
	# the camera's frustum offset. Using a symmetric ray would drop that offset.
	var a: Vector3=m.to_local(plane.point(pt.x,pt.y,0.))/m.UNIT
	var ray: Vector3=m.to_local(plane.camera.global_position)/m.UNIT-a
	return a+ray*((z-a.z)/ray.z)

static func _where(m,part: Node3D,pos:=Vector3.ZERO) -> Vector3:
	return m.to_local(part.to_global(pos))/m.UNIT

static func _aim(parent: Node3D,m,from: Vector3,to: Vector3) -> Basis:
	var local: Vector3=parent.global_basis.inverse()*(m.global_basis*to)
	return Basis(Quaternion(from.normalized(),local.normalized()))

# Hand-local centre of the closed grip, on the inside of the palm.
static func grip_center(side: int) -> Vector3:
	return Vector3(-1.,-18.,-11.*side)

func _grip(m,side: int,goal: Vector3,weight: float) -> void:
	var id:=str(side)
	var arm: Node3D=m.joints["Arm"+id]
	var fore: Node3D=m.joints["Sleeve"+id]
	var hand: Node3D=m.joints["Hand"+id]
	var palm:=grip_center(side)
	var start:=_where(m,arm)
	var diff:=goal-start
	var v:=diff.normalized()
	var upper:=fore.position.length()
	var lower:=hand.position.length()+palm.length()
	var distance:=clampf(diff.length(),absf(lower-upper)+.5,upper+lower-.5)
	var parallel:=(upper*upper-lower*lower+distance*distance)/(2.*distance)
	# The elbow stays below the grip. Its lateral pole follows the side of
	# the body; fingers close last, leaving the wrist free to finish the turn.
	var pole:=Vector3(-.32*facing,-1.,-.42*facing*side)
	var elbow:=v*parallel+pole.slide(v).normalized()*sqrt(maxf(0.,upper*upper-parallel*parallel))
	var base_arm:=arm.basis.orthonormalized()
	var base_fore:=fore.basis.orthonormalized()
	var base_hand:=hand.basis.orthonormalized()
	arm.basis=_aim(arm.get_parent(),m,fore.position,elbow)
	fore.basis=_aim(arm,m,hand.position,v*distance-elbow)
	hand.basis=Basis(Quaternion(palm.normalized(),hand.position.normalized()))
	arm.basis=base_arm.slerp(arm.basis,weight)
	fore.basis=base_fore.slerp(fore.basis,weight)
	hand.basis=base_hand.slerp(hand.basis,weight)
	var curl:=smoothstep(.30,.43,t)*(1.-smoothstep(.68,.80,t))
	for n in 4:
		var finger: Node3D=m.joints["Finger"+id+"_"+str(n)]
		finger.rotation.x=lerpf(finger.rotation.x,side*(.19+curl*(.88+.06*n)),weight)
	pins[side]=goal
	grip_points[side]=_where(m,hand,palm)
	if contact: error_px=maxf(error_px,goal.distance_to(grip_points[side])*pixel)

func apply(m) -> void:
	for joint: Node3D in m.joints.values(): saved[joint]=joint.transform
	contact=t>=CLAMP_START and t<=CLAMP_END
	var weight:=smoothstep(.095,CLAMP_START,t)*(1.-smoothstep(CLAMP_END,.96,t))
	var lift:=smoothstep(.46,.72,t)
	var pickup:=action in ["crate","pluck","sow"]
	var mass:=1. if action=="crate" else .45
	var capture:=Capture.scoop(t)
	var dip:=capture.y*(31.*mass if pickup else 7.)
	var lean:=capture.x*(.28 if pickup else .15)
	m.steps.place(m,"idle",m.step_phase,m.pace,m.hips.position.y-dip,m.burden)
	m.spine.rotation.z+=lean
	m.spine.rotation.y+=facing*weight*(.27 if action=="crate" else .14)
	m.head.rotation.z+=.21*smoothstep(0.,.28,t)*(1.-smoothstep(.69,1.,t))
	m.satchel.rotation.z-=.21*Capture.scoop(t-.054).x
	if action=="crate":
		var progress:=smoothstep(.4,.73,t)
		if into_store: progress=1.-progress
		var center:=_rig_point(m,anchor,0.)
		center.x-=facing*42.*progress
		center.y+=26.*sin(PI*progress)
		var yaw: float=facing*(.24+.065*sin(PI*progress))
		if not cargo: cargo=Props.batch(m,"crate")
		cargo.transform=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*m.UNIT),center*m.UNIT)
		cargo.visible=t>.05 and t<.87
		for side: int in HANDS:
			var handle:=_where(m,cargo,Vector3(0.,0.,-48.*facing*side))
			_grip(m,side,handle,weight)
	else:
		var point:=_rig_point(m,knob(),40.)
		if action=="pluck":
			point+=Vector3(-23*facing,17.,13.)*lift
			if not cargo: cargo=Props.batch(m,load_kind)
			cargo.visible=t>=.46 and t<=.77
			cargo.transform=Transform3D(Basis(Vector3.BACK,.41*lift*facing).scaled(Vector3.ONE*m.UNIT),point*m.UNIT)
		var support: Node3D=m.joints["Arm"+str(facing)]
		support.rotation.z+=.35*weight
		m.joints["Sleeve"+str(facing)].rotation.z-=.48*weight
		_grip(m,-facing,point,weight)

	# The solid hands share one shader. Override the current pose only
	# during contact, leaving the free hand's motion and next pose intact.
	var curl:=smoothstep(.30,.43,t)*(1.-smoothstep(.68,.80,t))
	var active:=lerpf(.13,.96,curl)
	var hands:Vector2=m.grasp
	for side:int in HANDS:
		if action!="crate" and side==facing: continue
		var channel:=0 if side>0 else 1
		hands[channel]=lerpf(hands[channel],active,weight)
	m.complexion.set_shader_parameter("grip",hands)
