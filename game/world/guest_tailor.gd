extends RefCounted
## UV patches measured on each resident's standing pose. A visitor never
## borrows the owner's face, watch or prosthesis.
const CUT := {
	"tao":[Rect2(177,789,22,24),Rect2(194,965,-55,23)],
	"buyer":[Rect2(161,778,15,36),Rect2(209,967,-62,26)],
	"patrol":[Rect2(202,278,14,26),Rect2(161,461,64,16)],
	"vendor":[Rect2(179,278,20,31),Rect2(224,465,-64,18)]
}
const FACES := {
	"tao":Rect2(502,26,-466,571),
	"buyer":Rect2(1103,43,-470,559),
	"vendor":Rect2(1705,22,-478,607)
}

static func sample(id: String,node: String,p: Vector2,u: float,v: float,patch: Rect2,z: float) -> Vector2:
	if node=="Head":
		if patch.has_area(): return Vector2(517.-u*250.,148.+41.*v)/Vector2(1774,887)
		var face: Rect2=FACES[id]
		var turn:=clampf(((p.x-191.)*.835+z*.55+30.)/60.,0.,1.)
		# Preserve the cheek width as the mandible narrows. Compressing the
		# texture a second time below the lip used to stretch the chin sideways.
		var jaw:=smoothstep(67.,88.,p.y)
		turn=lerpf(turn,.035+.94*turn,jaw)
		var h:=clampf((p.y-25.)/62.,0.,1.02)
		h-=.044*smoothstep(.08,.44,h)*(1.-smoothstep(.48,.84,h))
		return (face.position+face.size*Vector2(turn,h))/Vector2(1774,887)
	var area: Rect2 = CUT[id][int(node.begins_with("Boot"))]
	return (area.position+area.size*Vector2(u,v))/Vector2(1536,1024)

static func basket(m) -> void:
	var rods := []
	var reed := Color(.21,.15,.09)
	for sign_id in [-1,1]:
		rods.append([Vector3(sign_id*13, -43,0),Vector3(sign_id*-.5,.86,0).normalized(),55,1.5,reed])
	for i in 13:
		var t:=i/12.
		rods.append([Vector3(0,-63.-t*34,0),Vector3.UP,2.8,39.-t*8.,reed*(.72 if i%2 else 1.24)])
	for i in 19:
		var a:=TAU*i/19.
		rods.append([Vector3(35*cos(a),-80,35*sin(a)),Vector3(.23*cos(a),1,.23*sin(a)).normalized(),35,1,reed*1.38])
	var handle:=Node3D.new()
	m.joints.Hand1.add_child(handle)
	handle.name="Basket"
	handle.scale.z=.56
	preload("res://world/keeper_fittings.gd")._piece(handle,m,rods)
