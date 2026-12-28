extends RefCounted
## Anatomical cross-sections: height on the cutting pattern, front and back
## extents, half breadth. Each joint carries its own closed indexed surface.
const Anatomy=preload("res://world/anatomy.gd")
const Guests = preload("res://world/guest_tailor.gd")
static var meshes := {}
const FieldKit:MeshLibrary=preload("res://art/anatomy/keeper_cut.res")
static var base_pattern:=OS.get_environment("FOG_KEEPER_BASE")=="1"
const Field=preload("res://world/keeper_model.gd")
static var master:=OS.is_debug_build() and OS.get_environment("FOG_KEEPER_MASTER")=="1"

static func field(m) -> bool:
	return m.role=="" and not base_pattern and not master

static func _detail(m,parent:Node3D,id:String) -> void:
	var part:=MeshInstance3D.new()
	part.name=id
	part.material_override=m.complexion if id=="Auricle" else m.surface
	part.mesh=FieldKit.get_item_mesh(FieldKit.find_item_by_name(id))
	parent.add_child(part)

# Monotone interpolation keeps the nose, hem and soles on their authored
# contours while providing continuous normals across the intermediate loops.
static func _slope(a: float, b: float) -> float:
	return 0. if a*b<=0. else 2.*a*b/(a+b)

static func _rings(profile: Array,detail:=.46,limit:=6) -> Array:
	var result: Array=[]
	for i in range(profile.size()-1):
		var a: Array=profile[maxi(0,i-1)]
		var b: Array=profile[i]
		var c: Array=profile[i+1]
		var d: Array=profile[mini(profile.size()-1,i+2)]
		var steps:=clampi(ceili((c[0]-b[0])*detail),2,limit)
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
	if field(m): return
	var part := MeshInstance3D.new()
	node.add_child(part)
	var torso:=node.name==&"Spine" and not patch.has_area()
	part.material_override=m.surface
	var guest: bool = m.role!=""
	var key := str(m.role)+str(node.name)+str(node.get_child_count())
	var belt:=node.name==&"Pelvis"
	var bag:=node.name==&"Satchel"
	var leg:=String(node.name).begins_with("Leg") or String(node.name).begins_with("Thigh")
	var sleeve:=String(node.name).begins_with("Sleeve")
	var upper:=String(node.name).begins_with("Arm")
	var prosthetic:=node.name==&"Sleeve1" or node.name==&"Hand1"
	var shoe:=String(node.name).begins_with("Boot")
	var fabric:=belt or bag or leg or upper or sleeve or torso
	if guest and not patch.has_area():
		if belt: part.name="Hem"
		elif torso and light==0.: part.name="Coat"
	if fabric:
		part.material_override=m.finish
		if not guest and not base_pattern:
			var fitted:=FieldKit.find_item_by_name(String(node.name))
			if fitted>=0:
				part.mesh=FieldKit.get_item_mesh(fitted)
				return
	if guest and fabric:
		var pattern: String = "long" if belt and m.role in ["vendor","tao"] else "street"
		key=pattern+"/"+String(node.name)+"/"+str(node.get_child_count())
	if meshes.has(key):
		part.mesh=meshes[key]
		return
	var small:=light>0.
	var segments:=32 if torso or belt else (12 if small else 24)
	rows=_rings(rows,.27,3) if small else _rings(rows)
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
		for j in segments:
			var a := TAU*j/segments
			var x := center+w*cos(a)
			var z := radius*sin(a)
			# Creases follow the bend at elbow, knee and waist. Give the
			# two sides slightly different folds so stacked legs read separately.
			if leg or upper or sleeve or belt:
				var phase:=.12*y+3.*a+signf(depth)*.87
				var near_joint:=exp(-pow((y-(356. if leg else 193.))/21.,2.))
				var fold:=sin(phase)*.59+sin(phase*2.+.35*a)*near_joint*.83
				x+=fold*cos(a)
				z+=fold*sin(a)
			if shoe:
				# Broad at the ball, drawn in under the arch, narrower at the heel.
				y=r[0]
				var along:=.5-.5*cos(a)
				z*=.84+.22*smoothstep(.35,.76,along)
				if y>480.:
					y=r[0]-smoothstep(480.,487.,r[0])*(2.1*smoothstep(.87,1.,along)+1.55*exp(-pow((along-.39)/.14,2.)))
			var edge := .95 if height>18. else .82
			var u := Vector2(center+(x-center)*edge,y)
			if patch.has_area():
				u=patch.position+patch.size*Vector2(.5+.48*cos(a),fraction)
			var turn:=.5+.488*cos(a)
			if guest and not fabric:
				uv.append(Guests.sample(m.role,String(node.name),u,turn,fraction,patch,z))
			elif guest and (torso or belt or sleeve or upper):
				# Keep trousers, boots and leather bags in the base atlas.
				# Encode the unwrapped coat separately, front to rear.
				var seam:=acos(clampf(-cos(a),-1.,1.))/PI
				var pattern:=Vector2(pow(seam,.73),clampf((y-90.)/181.,0.,1.))
				if sleeve or upper:
					pattern=Vector2(.62+turn*.36,.18+.81*clampf((y-104.)/163.,0.,1.))
				uv.append(Vector2(2.,0.)+pattern)
			elif torso:
				var seam:=acos(clampf(-cos(a),-1.,1.))/PI
				uv.append(Vector2(.025+.46*seam,.012+.478*fraction))
			elif belt: uv.append(Vector2(.018+turn*.394,.353+fraction*.131))
			elif leg: uv.append(Vector2(.08+turn*.321,.545+.436*clampf((y-233.)/217.,0.,1.)))
			elif bag: uv.append(Vector2(.526+turn*.444,.511+fraction*.458))
			elif upper: uv.append(Vector2(.534+fraction*.24,.051+.209*turn))
			elif sleeve: uv.append(Vector2(.778+.046*fraction+.129*turn,.194+.283*fraction))
			else: uv.append(u/Vector2(1536,1024))
			var shade_local := shade*(.87+.13*absf(sin(a)))
			if shoe:
				shade_local*=1.-.50*smoothstep(480.,482.,r[0])+.16*exp(-pow((r[0]-480.)/.8,2.))
			var tint:=Color(shade_local,shade_local,shade_local,light)
			if guest: tint*=Color(1.03,1.10,1.19)
			elif prosthetic: tint*=Color(.82,1.15,1.4)
			elif upper or sleeve or torso: tint*=Color(1.43,.54,.59)
			elif belt: tint*=Color(1.30,.55,.59)
			colors.append(tint)
			xyz.append(Vector3(x-193,487-y,depth+z)-pivot)
			if row==0: continue
			var k := segments*row+j
			var b := segments*row+(j+1)%segments
			faces.append_array(PackedInt32Array([k-segments,k,b,b,b-segments,k-segments]))
	for i in xyz.size():
		var j := i%segments
		var prev := i-segments if i>=segments else i
		var next := i+segments if i<xyz.size()-segments else i
		var tangent := xyz[i-j+(j+1)%segments]-xyz[i-j+(j+segments-1)%segments]
		var normal := tangent.cross(xyz[next]-xyz[prev]).normalized()
		if upper and xyz[i].y> -12.:
			var crease:=smoothstep(-12.,10.,xyz[i].y)
			var shoulder:=Vector3(xyz[i].x,xyz[i].y+24.,depth*.48+xyz[i].z*.4)
			normal=normal.lerp(shoulder.normalized(),crease*.74).normalized()
		normals.append(normal)
	for j in range(1,segments-1):
		var end := xyz.size()-segments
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
	if guest and part.name in [&"Coat",&"Hem"]:
		# Keep only the coat and hem patterns that need a second fitting. Avoid a
		# synchronous readback of the GPU buffer on a new customer's arrival.
		mesh.set_meta("cutting_pattern",arrays)
	meshes[key]=mesh
	part.mesh=mesh

static func dress(m) -> void:
	m.hips=m.joint(m.root,"Pelvis",193,247,0)
	m.spine=m.joint(m.hips,"Spine",192,218,0)
	m.head=m.joint(m.spine,"Head",191,91,0)
	m.head.position.y+=3.
	m.satchel=m.joint(m.hips,"Satchel",222,213,38)
	sew(m,m.spine,[[96,177,205,18],[103,165,221,36],[111,156,228,48],[119,154,230,53],[137,150,229,53],[153,148,227,50],[164,148,226,48],[184,150,225,45],[201,150,223,45],[220,147,228,48],[230,149,226,47],[237,153,224,46]],1.23)
	if not field(m): Anatomy.bind(m,m.head,"Skull",Anatomy.BASE_HEAD if base_pattern else Anatomy.KEEPER)
	# Cropped flight jacket above a worn belt. Leave both legs free on stairs.
	if m.role in ["vendor","tao"]:
		sew(m,m.hips,[[212,157,218,39],[230,149,225,44],[251,148,230,49],[278,145,232,51],[289,147,234,53]],.94)
	else:
		sew(m,m.hips,[[210,150,224,43],[226,149,223,45],[238,147,226,47],[245,146,227,48],[255,145,228,49],[269,145,228,50],[274,149,225,49]],.92)
	sew(m,m.satchel,[[210,213,234,6],[215,203,245,12],[225,203,250,18],[249,211,254,16],[261,217,249,13],[267,224,243,9]],1.,Rect2(218,216,29,42),39)
	for side: int in [-1,1]:
		var id:=str(side)
		var z:=side*22.
		var thigh: Node3D=m.joint(m.hips,"Thigh"+id,193,247,z)
		var leg: Node3D=m.joint(thigh,"Leg"+id,193,357,z)
		var boot: Node3D=m.joint(leg,"Boot"+id,193,467,z)
		var tint:=.97
		sew(m,thigh,[[233,182,208,14],[255,163,224,23],[296,168,217,22],[335,174,210,18],[356,176,208,16],[366,179,204,13]],tint,Rect2(170,353,32,44),z)
		sew(m,leg,[[344,181,205,12],[356,175,209,16],[387,176,216,18],[407,174,214,18],[421,171,211,19],[429,167,213,20],[435,173,213,18],[443,175,210,17],[450,181,202,12]],tint,Rect2(174,356,31,81),z)
		sew(m,boot,[[436,180,206,12],[447,177,207,14],[451,176,207,14],[459,175,206,13],
			[464,170,206,14],[468,164,207,14],[471,154,207,15],[473,149,207,15],
			[476,148,207,15],[479,148,207,15],[480,147,208,16],[482,147,208,16],
			[485,148,207.5,15],[487,151,206,14]],tint,Rect2(),z)
		z=side*48.
		var arm: Node3D=m.joint(m.spine,"Arm"+id,195,119,z)
		var fore: Node3D=m.joint(arm,"Sleeve"+id,195,196,z)
		var hand: Node3D=m.joint(fore,"Hand"+id,193,266,z)
		sew(m,arm,[[109,190,202,7],[114,182,209,13],[123,178,214,17],[138,176,214,18],[175,178,211,17],[186,176,216,18],[191,178,214,18],[199,180,210,15],[206,184,206,11]],tint,Rect2(186,112,24,79),z)
		if side==1 and m.role=="":
			sew(m,fore,[[185,181,209,11],[194,176,212,18],[205,179,210,15],[210,176,212,17],[227,179,207,13],[246,181,206,12],[254,179,207,14],[266,184,202,9]],tint,Rect2(),z)
		else:
			sew(m,fore,[[185,181,209,11],[194,175,210,18],[205,176,215,19],[212,173,210,18],[230,176,210,17],[251,177,208,15],[257,179,207,14],[267,182,205,11]],tint,Rect2(179,193,21,69),z)
		if not field(m): Anatomy.bind(m,hand,"Palm",Anatomy.LEFT if side>0 else Anatomy.RIGHT)
		for n in 4:
			m.joint(hand,"Finger"+id+"_"+str(n),185.5+5.4*n,287,z)
		var lamp: Node3D=m.joint(hand,"Light"+id,190,284,z)
		if m.role=="" and side==m.TORCH_SIDE:
			# The barrel rides ahead of the thumb. Move the joint with the
			# lens to keep the beam aligned during turns and stair transitions.
			lamp.position+=Vector3(-19,0,-17*side)
			preload("res://world/keeper_fittings.gd").lamp(m,lamp,side)
	if field(m):
		Field.fit(m)
		return
	if m.role!="":
		m.satchel.visible=m.role=="vendor"
		if m.role=="tao":
			Guests.basket(m)
	else:
		if base_pattern: _shirt(m)
		else: _detail(m,m.spine,"Concert")
		preload("res://world/keeper_fittings.gd").attach(m)
		if not base_pattern:
			var grain=preload("res://art/anatomy/oiled_hide.png")
			m.complexion.set_shader_parameter("lei_skin",preload("res://art/anatomy/lei_front.png"))
			m.finish.set_shader_parameter("hide_grain",grain)
			m.surface.set_shader_parameter("hide_grain",grain)
			_detail(m,m.head,"Salt")
			_detail(m,m.head,"Auricle")
			_detail(m,m.head.get_node("Glasses"),"Copper")
			_detail(m,m.satchel.get_child(0),"Mend")

static func _shirt(m) -> void:
	# A separate curved panel follows the front of the spine from throat to
	# waistband, leaving the sleeves and sides free to catch the shop light.
	var part:=MeshInstance3D.new()
	m.spine.add_child(part)
	part.material_override=m.complexion
	if meshes.has("shirt"):
		part.mesh=meshes.shirt
		return
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:=_rings([[93,170,22,11],[100,160,25,19],[110,151,27,21],[127,146,30,23],[144,144,30,27],[164,145,29,26],[187,147,31,23],[211,146,30,22],[229,146,24,20]])
	var columns:=19
	for i in rows.size():
		var row: Array=rows[i]
		for j in columns:
			var t:=float(j)/(columns-1)
			var z:float=(2.*t-1.)*row[3]
			var x:float=row[1]+.008*z*z+.65*sin(z*.44+row[0]*.036)
			var uv:=Vector2(14.,(row[0]-97.)/132.)
			var shade:=1.-.4*smoothstep(153.,229.,row[0])
			mesh.set_color(Color(shade,shade,shade,0))
			mesh.set_normal(Vector3(-1.,0.,z*.017).normalized())
			mesh.set_uv(uv)
			mesh.add_vertex(Vector3(x-192.,218.-row[0],z))
			if i==0 or j==0: continue
			var k:=i*columns+j
			for idx in [k,k-1,k-columns,k-1,k-columns-1,k-columns]: mesh.add_index(idx)
	part.mesh=mesh.commit()
	meshes.shirt=part.mesh
