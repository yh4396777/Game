extends RefCounted
## Objects in the palm use the same material, wetness and world light as
## the fittings. They never create extra inventory instances.
const Fittings=preload("res://world/keeper_fittings.gd")
const DARK=Color(.057,.061,.056)
const PAPER=Color(.61,.52,.39)
const BRASS=Color(.47,.31,.13)
const STEEL=Color(.33,.36,.37)
const ENAMEL=Color(.17,.22,.22)

static func hold(m,kind: String,side: int) -> void:
	if kind=="":
		if m.parcel: m.parcel.hide()
		return
	var palm: Node3D=m.joints["Hand"+str(side)]
	if m.parcel and m.parcel.name!=kind:
		m.parcel.get_parent().remove_child(m.parcel)
		m.parcel.queue_free()
		m.parcel=null
	if not m.parcel:
		m.parcel=Node3D.new()
		m.parcel.name=kind
		palm.add_child(m.parcel)
		_make(m,m.parcel,kind)
	if m.parcel.get_parent()!=palm: m.parcel.reparent(palm,false)
	m.parcel.show()
	m.parcel.position=Vector3(-11,-16,-12*side)
	m.parcel.rotation=Vector3(-.16*side,.12*sin(m.clock*2.6),1.67+.033*sin(m.clock*4.))

static func _make(m,body: Node3D,kind: String) -> void:
	var boxes: Array=[]
	var rods: Array=[]
	match kind:
		"echo","receiver","radio":
			boxes.append([Vector3.ZERO,Vector3(36,32,13),DARK])
			for n in [-1,1]:
				boxes.append([Vector3(0,0,7*n),Vector3(34,29,2),ENAMEL])
				rods.append([Vector3(-6,3,9*n),Vector3.BACK,2,8,BRASS])
				rods.append([Vector3(-6,3,11*n),Vector3.BACK,2,5,DARK])
				rods.append([Vector3(9,8,10*n),Vector3.BACK,3,3,PAPER])
				for i in 4:
					boxes.append([Vector3(9,-3-i*2,9*n),Vector3(10,1.,1.),DARK])
			if kind!="echo": rods.append([Vector3(-14,28,0),Vector3.UP,35,1,STEEL])
		"lock","trunk","key":
			rods.append([Vector3(-21,0,0),Vector3.RIGHT,49,2,BRASS])
			rods.append([Vector3(3,0,0),Vector3.BACK,4,6,BRASS])
			boxes.append([Vector3(-40,-3,0),Vector3(6,6,3),BRASS])
		"clue","ledger":
			boxes.append([Vector3.ZERO,Vector3(33,52,5 if kind=="ledger" else 1),PAPER])
			for i in 7:
				boxes.append([Vector3(-2,14-i*4,0),Vector3(22-i%3*3,1.,5.5),DARK])
			boxes.append([Vector3(9,-15,0),Vector3(8,7,5.5),Color(.48,.08,.05)])
		"water","raw","beer","wine":
			rods.append([Vector3.ZERO,Vector3.UP,43,11,ENAMEL])
			rods.append([Vector3.ZERO,Vector3.UP,15,11.5,PAPER])
			rods.append([Vector3(0,27,0),Vector3.UP,13,6,STEEL])
			rods.append([Vector3(0,34,0),Vector3.UP,4,7,BRASS])
		"meal","beef":
			rods.append([Vector3.ZERO,Vector3.UP,27,14,STEEL])
			rods.append([Vector3.ZERO,Vector3.UP,22,14.5,Color(.35,.13,.07)])
			rods.append([Vector3(0,4,0),Vector3.UP,6,14.9,PAPER])
		_:
			boxes.append([Vector3.ZERO,Vector3(27,22,27),PAPER.darkened(.37)])
			boxes.append([Vector3.ZERO,Vector3(28,3,28),DARK])
			boxes.append([Vector3.ZERO,Vector3(3,23,28),DARK])
	if rods: Fittings._piece(body,m,rods)
	if boxes.is_empty(): return
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_uv(Vector2(-1.,0.))
	for box in boxes:
		mesh.set_color(box[2])
		for axis in 3:
			for side in [-1.,1.]:
				var normal:=Vector3.ZERO
				normal[axis]=side
				mesh.set_normal(normal)
				for corner in [Vector2.ONE,Vector2(1,-1),Vector2(-1,-1),Vector2(-1,-1),Vector2(-1,1),Vector2.ONE]:
					var v:=normal
					v[(axis+1)%3]=corner.x
					v[(axis+2)%3]=corner.y
					mesh.add_vertex(box[0]+v*box[1]*.5)
	mesh.index()
	var model:=MeshInstance3D.new()
	model.mesh=mesh.commit()
	model.material_override=m.surface
	body.add_child(model)
