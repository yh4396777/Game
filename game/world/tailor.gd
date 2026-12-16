extends RefCounted
## Anatomical cross-sections: height on the cutting pattern, front and back
## extents, half breadth. Each joint carries its own closed indexed surface.
const Guests = preload("res://world/guest_tailor.gd")
static var meshes := {}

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
	var part := MeshInstance3D.new()
	node.add_child(part)
	var torso:=node.name==&"Spine" and not patch.has_area()
	part.material_override=m.surface
	var guest: bool = m.role!=""
	var key := str(m.role)+str(node.name)+str(node.get_child_count())
	var face := node.name==&"Head"
	var neck:=torso and light>0.
	var belt:=node.name==&"Pelvis"
	var bag:=node.name==&"Satchel"
	var leg:=String(node.name).begins_with("Leg") or String(node.name).begins_with("Thigh")
	var sleeve:=String(node.name).begins_with("Sleeve")
	var upper:=String(node.name).begins_with("Arm")
	var prosthetic:=node.name==&"Sleeve1" or node.name==&"Hand1"
	var fabric:=belt or bag or leg or upper or sleeve or torso
	if guest and not patch.has_area():
		if face: part.name="Skull"
		elif belt: part.name="Hem"
		elif torso and light==0.: part.name="Coat"
	if fabric:
		part.material_override=m.finish
	if face or neck: part.material_override=m.complexion
	if guest and fabric and not neck:
		var pattern: String = "long" if belt and m.role in ["vendor","tao"] else "street"
		key=pattern+"/"+String(node.name)+"/"+str(node.get_child_count())
	if meshes.has(key):
		part.mesh=meshes[key]
		return
	# At counter magnification a finger spans only a few pixels. Reserve the
	# dense loops for the face and the larger curved coat silhouette.
	var small:=String(node.name).begins_with("Finger") or (light>0. and not face)
	var segments:=40 if face else (28 if torso or belt else (10 if small else 18))
	rows=_rings(rows,.63,6) if face else _rings(rows,.27,3) if small else _rings(rows)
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
			if face and cos(a)<0:
				# A narrow nasal bridge, not a ridge circling the face.
				var bridge:=smoothstep(54.,63.,y)*(1.-smoothstep(66.,73.,y))
				x+=maxf(0.,(159. if guest else 164.)-r[1])*smoothstep(.0,.36,absf(sin(a)))*(-cos(a))*bridge
				var jaw:=smoothstep(66.,81.,y)*(1.-smoothstep(85.,90.,y))
				x+=jaw*(-cos(a))*(4. if guest else 2.)
			if face and guest:
				# Taper the lower jaw towards the ear, rather than extruding
				# a horizontal ring beneath the mouth. Keep the lips in front.
				var mandible:=smoothstep(70.,87.,y)
				z*=1.-.29*mandible
				x+=(1.6*smoothstep(55.,72.,y)+1.9*mandible)*(-cos(a))
				x+=.35*smoothstep(44.,56.,y)*(1.-smoothstep(56.,61.,y))*(-cos(a))
				x-=1.65*smoothstep(56.,65.,y)*(1.-smoothstep(65.,70.,y))*(1.-smoothstep(0.,7.5,absf(z)))
				x+=smoothstep(79.,89.,y)*(1.-smoothstep(89.,95.,y))*3.2*maxf(0.,-cos(a))
			var edge := .95 if height>18. else .82
			var u := Vector2(center+(x-center)*edge,y)
			if patch.has_area():
				u=patch.position+patch.size*Vector2(.5+.48*cos(a),fraction)
			var turn:=.5+.488*cos(a)
			if neck:
				# Bare skin under a turned collar. Sample the shaded cheek on the same
				# atlas tile as the face; a neck must never inherit a zipped jacket.
				if guest:
					var area:Rect2=Guests.FACES[m.role]
					uv.append((area.position+area.size*Vector2(.59-.09*turn,.67+.10*fraction))/Vector2(1774,887))
				else:
					uv.append(Vector2(.47+.17*turn,.681+.070*fraction))
			elif guest and not fabric:
				uv.append(Guests.sample(m.role,String(node.name),u,turn,fraction,patch,z))
			elif guest and (torso or belt or sleeve or upper):
				# Keep trousers, boots and leather bags in the base atlas.
				# Encode the unwrapped coat separately, front to rear.
				var seam:=acos(clampf(-cos(a),-1.,1.))/PI
				var pattern:=Vector2(seam,clampf((y-90.)/181.,0.,1.))
				if torso and height<80.:
					pattern=Vector2(.18+.64*seam,fraction*.20)
				elif sleeve or upper:
					pattern=Vector2(.54+turn*.44,.18+.81*clampf((y-104.)/163.,0.,1.))
				uv.append(Vector2(2.,0.)+pattern)
			elif torso:
				var seam:=acos(-cos(a))/PI
				uv.append(Vector2(.025+.46*seam,.012+.478*fraction))
			elif belt: uv.append(Vector2(.006+turn*.482,.004+fraction*.486))
			elif leg: uv.append(Vector2(.08+turn*.321,.545+fraction*.436))
			elif bag: uv.append(Vector2(.526+turn*.444,.511+fraction*.458))
			elif upper: uv.append(Vector2(.511+fraction*.221,.036+.242*turn))
			elif sleeve: uv.append(Vector2(.725+.086*fraction+.15*turn,.169+.299*fraction))
			elif face:
				# The source is a profile. Open up the cheek on either side
				# of the nose so the frontal view doesn't stretch the bridge.
				var centerline:=smoothstep(38.,51.,y)*(1.-smoothstep(82.,91.,y))
				var pixel := (u-Vector2(146,24))/.071
				var cheek:=absf(z)*.50
				pixel.x+=centerline*cheek*maxf(0.,-cos(a))/.071
				if y>65. and y<89.:
					z*=1.-.20*smoothstep(66.,84.,y)
				uv.append(pixel/preload("res://art/vic.png").get_size())
			else: uv.append(u/Vector2(1536,1024))
			var shade_local := shade*(.87+.13*absf(sin(a)))
			var tint:=Color(shade_local,shade_local,shade_local,light)
			if neck: tint=Color(.73,.67,.60,.0)
			elif guest: tint*=Color(1.52,1.17,.89) if face and m.role!="patrol" else Color(1.03,1.10,1.19)
			elif prosthetic: tint*=Color(.82,1.15,1.4)
			elif upper or sleeve or torso: tint*=Color(1.67,.54,.63)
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
		if face:
			var point := xyz[i]
			normal=normal.lerp(Vector3(point.x*.7,(point.y-34.)*.7,point.z).normalized(),.77).normalized()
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
	if guest and part.name in [&"Skull",&"Coat",&"Hem"]:
		# Keep only the three patterns that need a second fitting. Avoid a
		# synchronous readback of the GPU buffer on a new customer's arrival.
		mesh.set_meta("cutting_pattern",arrays)
	meshes[key]=mesh
	part.mesh=mesh

static func dress(m) -> void:
	m.hips=m.joint(m.root,"Pelvis",193,247,0)
	m.spine=m.joint(m.hips,"Spine",192,218,0)
	m.head=m.joint(m.spine,"Head",191,91,0)
	m.head.position.y+=1.
	m.satchel=m.joint(m.hips,"Satchel",222,213,38)
	sew(m,m.spine,[[96,177,205,18],[103,168,222,41],[111,156,231,52],[119,151,233,56],[137,148,231,54],[153,148,229,50],[164,148,226,48],[184,150,225,45],[201,150,223,45],[220,147,228,48],[230,149,226,47],[237,153,224,46]],1.23)
	sew(m,m.spine,[[74,183,205,14],[81,176,210,19],[90,175,213,20],[98,173,211,21],[104,170,208,21],[112,168,193,13]],1.06,Rect2(),0,.52)
	sew(m,m.head,[
		[24,190,194,2],[25,183,201,8],[28,175,207,15],[34,166,214,22],[41,164,219,26],
		[47,161,224,28],[52,159,225,28],[55,160,226,27],[57,161,227,27],
		[63,159,226,26],[65,157,225,25],[67,158,225,25],[69,161,224,25],
		[71,158,223,26],[73,158,221,26],[75,159,218,25],[77,159,216,25],
		[79,158,214,24],[82,157,211,23],[85,158,208,22],[87,161,204,19],
		[89,176,204,17],[95,179,205,15]],1.10,Rect2(),0,.27)
	# Cropped flight jacket above a worn belt. Leave both legs free on stairs.
	if m.role in ["vendor","tao"]:
		sew(m,m.hips,[[212,157,218,39],[230,149,225,44],[251,148,230,49],[278,145,232,51],[289,147,234,53]],.94)
	else:
		sew(m,m.hips,[[210,150,224,43],[226,149,223,45],[238,149,226,46],[245,148,226,48],[255,153,223,48],[268,161,220,45],[277,169,211,40]],.72)
	sew(m,m.satchel,[[210,213,234,6],[215,203,245,12],[225,203,250,18],[249,211,254,16],[261,217,249,13],[267,224,243,9]],1.,Rect2(218,216,29,42),39)
	if m.role in ["","vendor"]:
		sew(m,m.spine,[[106,169,177,3],[128,157,167,5],[146,163,173,5],[170,181,192,5],[203,210,219,5],[221,216,223,4]],.67,Rect2(224,225,8,24),41)
	for side: int in [-1,1]:
		var id:=str(side)
		var z:=side*22.
		var thigh: Node3D=m.joint(m.hips,"Thigh"+id,193,247,z)
		var leg: Node3D=m.joint(thigh,"Leg"+id,193,357,z)
		var boot: Node3D=m.joint(leg,"Boot"+id,193,467,z)
		var tint:=.97
		sew(m,thigh,[[233,182,208,14],[255,163,224,23],[296,168,217,22],[335,172,213,21],[356,171,213,21],[366,176,205,17]],tint,Rect2(170,353,32,44),z)
		sew(m,leg,[[344,179,207,15],[356,172,212,18],[387,175,218,19],[407,174,214,18],[421,171,211,19],[429,167,213,20],[435,173,213,18],[443,175,210,17],[450,181,202,12]],tint,Rect2(174,356,31,81),z)
		sew(m,boot,[[435,179,207,12],[446,174,209,15],[459,172,210,15],[466,163,210,17],[472,148,210,18],[475,144,211,18],[482,144,211,18],[487,150,209,16]],tint,Rect2(),z)
		z=side*51.
		var arm: Node3D=m.joint(m.spine,"Arm"+id,195,119,z)
		var fore: Node3D=m.joint(arm,"Sleeve"+id,195,196,z)
		var hand: Node3D=m.joint(fore,"Hand"+id,193,266,z)
		sew(m,arm,[[101,189,202,8],[107,182,210,15],[119,178,216,19],[134,176,216,20],[175,178,211,17],[186,176,216,18],[191,178,214,18],[199,180,210,15],[206,184,206,11]],tint,Rect2(186,112,24,79),z)
		if side==1 and m.role=="":
			sew(m,fore,[[185,181,209,11],[194,176,212,18],[205,179,210,15],[210,176,212,17],[227,179,207,13],[246,181,206,12],[254,179,207,14],[266,184,202,9]],tint,Rect2(),z)
		else:
			sew(m,fore,[[185,181,209,11],[194,175,210,18],[205,176,215,19],[212,173,210,18],[230,175,210,17],[251,175,210,16],[257,175,210,15],[267,182,205,11]],tint,Rect2(179,193,21,69),z)
		sew(m,hand,[[261,184,201,7],[277,181,202,9],[285,181,203,8],[290,182,201,7]],tint,Rect2(179,273,13,16),z,.38)
		for n in 4:
			var x:=181.+5.*n
			var end:=305.-absf(n-1.25)*2.
			var finger: Node3D=m.joint(hand,"Finger"+id+"_"+str(n),x+2.5,285,z)
			sew(m,finger,[[285,x,x+5.,5],[292,x+.6,x+5.3,4],[end-2,x+1.,x+5.2,3],[end,x+2.,x+4.,1]],tint,Rect2(179+n*3,286,3,12),z,.3)
		sew(m,hand,[[274,182,188,3],[282,177,184,4],[291,177,181,2]],tint,Rect2(180,277,5,12),z-4*side,.4)
		var lamp: Node3D=m.joint(hand,"Light"+id,190,284,z)
		sew(m,lamp,[[259,187,198,5],[297,186,198,6],[305,183,202,9],[317,182,203,11],[321,183,202,10]],1.,Rect2(1229,204,41,11),z+6*side,.95)
	if m.role!="":
		m.satchel.visible=m.role=="vendor"
		if m.role=="tao":
			sew(m,m.head,[[42,161,168,12],[47,144,168,22],[50,142,164,19],[52,149,164,13]],1.05,Rect2(230,568,18,5))
			Guests.basket(m)
	else:
		_shirt(m)
		preload("res://world/keeper_fittings.gd").attach(m)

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
	var rows:=_rings([[97,163,22,7],[109,152,27,18],[127,146,30,28],[144,144,30,33],[164,145,29,31],[187,147,31,25],[211,146,30,22],[229,146,24,20]])
	var columns:=19
	for i in rows.size():
		var row: Array=rows[i]
		for j in columns:
			var t:=float(j)/(columns-1)
			var z:float=(2.*t-1.)*row[3]
			var x:float=row[1]+.008*z*z
			var line:float=clampf((row[0]-97.)/56.,0.,1.)
			var uv:=Vector2(.253+.21*t,.878+.114*line)
			uv=uv.lerp(Vector2(.343+.067*t,.906-.011*sin((row[0]-153.)*.15)),smoothstep(145.,172.,row[0]))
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
