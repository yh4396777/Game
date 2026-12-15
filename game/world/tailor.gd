extends RefCounted
## Anatomical cross-sections: height on the cutting pattern, front and back
## extents, half breadth. Each joint carries its own closed indexed surface.
const N := 48
static var meshes := {}

# Monotone interpolation keeps the nose, hem and soles on their authored
# contours while providing continuous normals across the intermediate loops.
static func _slope(a: float, b: float) -> float:
	return 0. if a*b<=0. else 2.*a*b/(a+b)

static func _rings(profile: Array) -> Array:
	var result: Array=[]
	for i in range(profile.size()-1):
		var a: Array=profile[maxi(0,i-1)]
		var b: Array=profile[i]
		var c: Array=profile[i+1]
		var d: Array=profile[mini(profile.size()-1,i+2)]
		var steps:=clampi(ceili((c[0]-b[0])*.65),3,9)
		for k in steps:
			var row:=[]
			var t:=float(k)/steps
			row.append(lerpf(b[0],c[0],t))
			for j in [1,2,3]:
				var dy: float=c[j]-b[j]
				var u:=_slope(b[j]-a[j],dy)
				var w:=_slope(dy,d[j]-c[j])
				row.append(b[j]+t*(u+t*(3.*dy-2.*u-w+t*(u+w-2.*dy))))
			result.append(row)
	result.append(profile.back())
	return result

static func sew(m,node: Node3D,rows: Array,shade := 1.,patch := Rect2(),depth := 0.,light := 0.) -> void:
	var part := MeshInstance3D.new()
	node.add_child(part)
	part.material_override=m.complexion if node.name==&"Head" else m.surface
	var key := str(node.name)+str(node.get_child_count())
	var face := node.name==&"Head"
	var skirt:=node.name==&"Pelvis"
	var bag:=node.name==&"Satchel"
	var leg:=String(node.name).begins_with("Leg")
	var sleeve:=String(node.name).begins_with("Sleeve")
	var upper:=String(node.name).begins_with("Arm")
	if skirt or bag or leg or upper or sleeve:
		part.material_override=m.finish
	if meshes.has(key):
		part.mesh=meshes[key]
		return
	rows=_rings(rows)
	var xyz := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	var pivot: Vector3=node.get_meta("pivot")
	var y0: float=rows.front()[0]
	var height: float=rows.back()[0]-y0
	for row in rows.size():
		var r: Array=rows[row]
		var y: float=r[0]
		var w: float=(r[2]-r[1])*.5
		var center: float=r[1]+w
		var radius: float=r[3]
		var fraction := (y-y0)/height
		for j in N:
			var a := TAU*j/N
			var x := center+w*cos(a)
			var z := radius*sin(a)
			var hem:=0.
			if skirt:
				var flow:=smoothstep(0.,1.,fraction)
				var fold:=sin(11*a+.46*fraction)+.3*sin(17*a-.65*fraction)
				x+=flow*fold*cos(a)*2.1
				z+=flow*fold*sin(a)*2.4
				hem=flow*flow*(3.4*cos(a)+1.7*fold-7.*pow(maxf(0.,cos(a)),16.))
			if face and y>=57 and y<=76 and cos(a)<0:
				# A narrow nasal bridge, not a ridge circling the face.
				x+=maxf(0.,164-r[1])*smoothstep(.0,.36,absf(sin(a)))*(-cos(a))
			var edge := .95 if height>18. else .82
			var u := Vector2(center+(x-center)*edge,y)
			if patch.has_area():
				u=patch.position+patch.size*Vector2(.5+.48*cos(a),fraction)
			var turn:=.5+.488*cos(a)
			if skirt: uv.append(Vector2(.006+turn*.482,.004+fraction*.486))
			elif leg: uv.append(Vector2(.08+turn*.321,.545+fraction*.436))
			elif bag: uv.append(Vector2(.526+turn*.444,.511+fraction*.458))
			elif upper: uv.append(Vector2(.511+fraction*.221,.036+.242*turn))
			elif sleeve: uv.append(Vector2(.725+.086*fraction+.15*turn,.169+.299*fraction))
			elif face:
				var pixel := (u-Vector2(146,24))/.071
				uv.append(pixel/preload("res://art/keeper_face.png").get_size())
			else: uv.append(u/Vector2(1536,1024))
			var shade_local := shade*(.87+.13*absf(sin(a)))
			colors.append(Color(shade_local,shade_local,shade_local,.65+.35*fraction if skirt else light))
			xyz.append(Vector3(x-193,487-y-hem,depth+z)-pivot)
			if row==0: continue
			var k := N*row+j
			var b := N*row+(j+1)%N
			faces.append_array(PackedInt32Array([k-N,k,b,b,b-N,k-N]))
	for i in xyz.size():
		var j := i%N
		var prev := i-N if i>=N else i
		var next := i+N if i<xyz.size()-N else i
		var tangent := xyz[i-j+(j+1)%N]-xyz[i-j+(j+N-1)%N]
		var normal := tangent.cross(xyz[next]-xyz[prev]).normalized()
		if face:
			var point := xyz[i]
			normal=normal.lerp(Vector3(point.x*.7,(point.y-34.)*.7,point.z).normalized(),.87).normalized()
		normals.append(normal)
	for j in range(1,N-1):
		var end := xyz.size()-N
		faces.append_array(PackedInt32Array([0,j,j+1,end,end+j+1,end+j]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[key]=mesh
	part.mesh=mesh

static func dress(m) -> void:
	m.hips=m.joint(m.root,"Pelvis",193,247,0)
	m.spine=m.joint(m.hips,"Spine",192,218,0)
	m.head=m.joint(m.spine,"Head",191,91,0)
	m.satchel=m.joint(m.hips,"Satchel",222,213,38)
	sew(m,m.spine,[[90,182,205,17],[98,169,219,35],[112,160,228,47],[129,154,227,49],[153,150,223,45],[164,152,220,43],[184,155,218,39],[201,152,219,41],[220,151,225,45],[242,147,228,49],[258,150,227,49]],.92)
	sew(m,m.spine,[[79,186,206,15],[86,176,213,23],[95,169,215,23],[101,164,209,26],[111,165,191,20],[118,163,174,7]],.98,Rect2(173,94,21,12),0,.52)
	sew(m,m.head,[
		[25,183,201,8],[28,175,207,15],[34,166,214,22],[41,164,219,26],
		[47,163,224,28],[52,162,225,28],[55,163,226,27],[57,163,227,27],
		[63,159,226,26],[65,157,225,25],[67,158,225,25],[69,161,224,25],
		[71,161,223,24],[73,160,221,23],[75,161,218,22],[77,161,216,21],
		[79,162,214,21],[82,161,208,20],[85,163,202,18],[86,175,201,16],
		[89,178,200,14],[94,180,201,13]],1.04,Rect2(),0,.27)
	# Scarf fold, hem, buckled bag and strap. The coat overlaps the legs at the hip.
	sew(m,m.hips,[[212,155,216,40],[226,151,221,44],[248,150,226,48],[269,149,227,51],[299,146,231,53],[332,142,235,55],[340,141,236,56],[344,142,235,55]],.92,Rect2(155,305,74,32))
	sew(m,m.satchel,[[210,213,234,6],[215,203,245,12],[225,203,250,18],[249,211,254,16],[261,217,249,13],[267,224,243,9]],1.,Rect2(218,216,29,42),39)
	sew(m,m.spine,[[106,169,177,3],[128,157,167,5],[146,163,173,5],[170,181,192,5],[203,210,219,5],[221,216,223,4]],.67,Rect2(224,225,8,24),41)
	for side: int in [-1,1]:
		var id:=str(side)
		var z:=side*22.
		var thigh: Node3D=m.joint(m.hips,"Thigh"+id,193,247,z)
		var leg: Node3D=m.joint(thigh,"Leg"+id,193,357,z)
		var boot: Node3D=m.joint(leg,"Boot"+id,193,467,z)
		var tint:=1. if side>0 else .72
		sew(m,thigh,[[233,182,208,14],[255,163,224,23],[296,168,217,22],[335,172,213,21],[356,171,213,21],[366,176,205,17]],tint,Rect2(170,353,32,44),z)
		sew(m,leg,[[344,179,207,15],[356,172,212,18],[387,175,218,19],[407,174,214,18],[421,171,211,19],[429,167,213,20],[435,173,213,18],[443,175,210,17],[450,181,202,12]],tint,Rect2(174,356,31,81),z)
		sew(m,boot,[[435,179,207,12],[446,174,209,15],[459,172,210,15],[466,163,210,17],[472,148,210,18],[475,144,211,18],[482,144,211,18],[487,150,209,16]],tint,Rect2(),z)
		z=side*51.
		var arm: Node3D=m.joint(m.spine,"Arm"+id,195,119,z)
		var fore: Node3D=m.joint(arm,"Sleeve"+id,195,196,z)
		var hand: Node3D=m.joint(fore,"Hand"+id,193,266,z)
		sew(m,arm,[[104,189,202,7],[108,182,210,14],[119,178,216,18],[134,176,216,20],[175,178,211,17],[186,176,216,18],[191,178,214,18],[199,180,210,15],[206,184,206,11]],tint,Rect2(186,112,24,79),z)
		sew(m,fore,[[185,181,209,11],[194,175,210,18],[205,176,215,19],[212,173,210,18],[230,175,210,17],[251,175,210,16],[263,173,209,16],[269,177,206,14]],tint,Rect2(179,193,21,69),z)
		sew(m,hand,[[261,184,201,7],[277,181,202,9],[285,181,203,8],[290,182,201,7]],tint,Rect2(179,273,13,16),z,.38)
		for n in 4:
			var x:=181.+5.*n
			var end:=305.-absf(n-1.25)*2.
			sew(m,hand,[[285,x,x+5.,5],[292,x+.6,x+5.3,4],[end-2,x+1.,x+5.2,3],[end,x+2.,x+4.,1]],tint,Rect2(179+n*3,286,3,12),z,.3)
		sew(m,hand,[[274,182,188,3],[282,177,184,4],[291,177,181,2]],tint,Rect2(180,277,5,12),z-4*side,.4)
		var lamp: Node3D=m.joint(hand,"Light"+id,190,284,z)
		sew(m,lamp,[[259,187,198,5],[297,186,198,6],[305,183,202,9],[317,182,203,11],[321,183,202,10]],1.,Rect2(1229,204,41,11),z+6*side,.95)
