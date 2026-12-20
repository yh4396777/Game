extends RefCounted
## One volume per prop. A low or high aperture illuminates the same group
## through the frosted glass (z=0). Projection also drives picking and grading.
const FOCAL:=154.
const SLOPE:=0.72
const FRAME:=Vector2(100,52)
const STUDY:={
	"umbrella":[53,51,47,0],
	"desk_fan":[19,40,37,0],
	"crate":[53,49,58,0],
	"bottle":[48,48,73,0],
	"lamp":[76,45,49,0]
}
static var _models:={}
static var _targets:={}

static func study()->Dictionary:
	var rows:={}
	for kind in STUDY:
		var v:Array=STUDY[kind]
		rows[kind]={"kind":kind,"x":v[0],"y":v[1],"z":v[2],"rot":v[3]}
	return rows

static func center(row:Dictionary)->Vector3:
	return Vector3(row.x,row.y*0.52,(row.z-50.)*0.56)

static func _source(light:float,view:float)->Vector3:
	return Vector3(light,26.+SLOPE*view*FOCAL,-FOCAL)

static func _project(v:Vector3,source:Vector3)->Vector2:
	var q:=source+(v-source)*FOCAL/(FOCAL+v.z)
	return Vector2(q.x,q.y)

static func pivot(row:Dictionary,light:float,view:float)->Vector2:
	return _project(center(row),_source(light,view))

static func at_depth(point:Vector2,z:float,light:float,view:float)->Vector2:
	var source:=_source(light,view)
	var pos:=source+(Vector3(point.x,point.y,0.)-source)*(1.+(z-50.)*0.56/FOCAL)
	return Vector2(pos.x,pos.y/0.52)

## Jig measurements along two skew axes locate a *single* point in space.
## The parts are convex solids, not two images swapped by the view selector.
static func _part(parts:Array,c:Vector3,vertices:Array)->void:
	var volume:=PackedVector3Array()
	for v in vertices:
		var d:float=(v[1]-v[2])/(2.*SLOPE)
		var offset:=Vector3(v[0]-50.,(v[1]+v[2])*.5-26.,d)
		volume.append(Vector3(50,26,0)+offset*(FOCAL/(FOCAL-d))-c)
	parts.append(volume)

static func _box(parts:Array,at:Vector3,extent:Vector3)->void:
	var volume:=PackedVector3Array()
	for i in 8:
		var corner:=Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
		volume.append(at+corner*extent)
	parts.append(volume)

static func _round(parts:Array,at:Vector3,r:Vector3)->void:
	var volume:=PackedVector3Array()
	for i in 24:
		var v:=Vector2.from_angle(i*TAU/24.)
		for k in [-1.,1.]: volume.append(at+Vector3(v.x*r.x,v.y*r.y,k*r.z))
	parts.append(volume)

static func model(kind:String)->Array:
	if _models.has(kind): return _models[kind]
	var parts:=[]
	var c:=Vector3.ZERO
	if kind in STUDY: c=center(study()[kind])
	match kind:
		"umbrella":
			# Curved canopy, bent shaft and ferrule.
			_part(parts,c,[[20,23,26],[23,22,34],[34,19,35],[45,15,36],[59,13,36],[67,14,36],[71,17,34],[72,22,29],[72,29,26],[70,32,26],[63,34,26],[53,35,26],[42,34,26],[32,31,26],[24,27,26]])
			_part(parts,c,[[45,17,32],[45,15,34],[41,13,30],[39,13,29],[40,14,30]])
			_part(parts,c,[[58,32,33],[55,35,33],[50,39,33],[48,40,33],[53,40,31],[57,38,31],[60,34,31]])
		"desk_fan":
			# Three folded vanes, the axle and the splayed foot.
			_part(parts,c,[[16,20,26],[16,16,26],[13,11,26],[9,9,26],[6,9,26],[8,10,29],[10,15,31],[12,18,32],[16,18,33]])
			_part(parts,c,[[16,20,26],[17,15,26],[19,12,26],[24,10,26],[23,12,29],[22,16,33.6],[20,18,33.8],[16,19,33]])
			_part(parts,c,[[16,20,26],[17,21,32],[20,23,34],[25,26,35],[22,22,28],[19,20,26]])
			_part(parts,c,[[14,18,26],[18,17,26],[21,21,26],[29,23,26],[26,27,35],[20,24,33],[16,21,32]])
			_part(parts,c,[[25,22,26],[32,20,26],[32,29,33.9],[28,28,34],[24,27,34]])
		"crate":
			# Slats leave a row of unpainted lights through the case.
			_part(parts,c,[[34,24,23],[63,24,23],[63,32,27],[37,29,27]])
			_part(parts,c,[[36,22,19],[66,22,19],[66,25,20.5],[36,25,20.5]])
			for i in 6:
				var x:=37+i*5
				_part(parts,c,[[x,23,20],[x+2.4,23,20],[x+2.4,26,24],[x,26,24]])
		"bottle":
			_part(parts,c,[[43,22,11],[50,22,11],[53,31,20],[46,30,20]])
			_part(parts,c,[[42,21,10],[50,21,10],[51,23,12],[42,23,12]])
			_part(parts,c,[[45,31,19],[52,33,19],[48,36,19],[45,36,19]])
			_part(parts,c,[[41,38,19],[46,34,19],[49,35,18],[45,38,18]])
		"lamp":
			# Reflector and split casing, with a gap around the switch.
			_part(parts,c,[[64,14,26],[69,13,26],[78,13,24],[81,13.5,24],[83,14.5,23],[84.5,16,22],[85,18,22],[85,21.5,26],[72,21.5,28],[68,23,30]])
			_part(parts,c,[[77,21,25],[85,20,23],[85,24,26],[84,26,27],[77,26,30]])
			_part(parts,c,[[69,22.8,27],[75,23.5,31],[77,23.5,31],[84,27,26],[81,30,31],[78,31,32],[72,33,35],[67,33.5,36]])
			_part(parts,c,[[61,18,26],[75,18,26],[75,24,27],[70,31,31],[61,29,30]])
			_part(parts,c,[[74.5,22,26],[77,20.6,26],[76.8,21.7,26],[76.4,21.6,26],[75.5,21.6,26],[75,21.9,26]])
			_part(parts,c,[[75,23,27],[75.5,23.4,27],[76.5,23.4,27],[77,23,27],[77.3,25,28],[74,25,28]])
			_part(parts,c,[[61,19,19],[61,26,26],[63,27,26],[63,19,16]])
			_part(parts,c,[[60,20,16],[65,19,16],[65,20,19],[60,22,20]])
		"receiver","scrap_radio":
			_box(parts,Vector3.ZERO,Vector3(9,5,2.8))
			_box(parts,Vector3(-6,-9,0),Vector3(.35,5,.3))
			_box(parts,Vector3(1,-6,0),Vector3(4,1,1))
		"watch":
			_round(parts,Vector3.ZERO,Vector3(4,4,.6))
			_box(parts,Vector3.ZERO,Vector3(2.2,9,.3))
			_box(parts,Vector3(4,0,0),Vector3(.5,.7,.4))
		"bird_neon":
			parts.append(PackedVector3Array([Vector3(-11,-7,0),Vector3(-4,-5,1),Vector3(2,2,0),Vector3(1,5,0),Vector3(-5,1,0)]))
			parts.append(PackedVector3Array([Vector3(-2,2,0),Vector3(7,-6,1),Vector3(11,-6,1),Vector3(7,0,1),Vector3(1,5,0)]))
			parts.append(PackedVector3Array([Vector3(-2,1,0),Vector3(-6,7,0),Vector3(3,3,1),Vector3(1,0,0)]))
		"bulb":
			_round(parts,Vector3(0,-1,0),Vector3(3.5,3.5,1))
			_box(parts,Vector3(0,3,0),Vector3(1.5,2,1))
		"cell":
			_box(parts,Vector3.ZERO,Vector3(2,4,1))
			_box(parts,Vector3(0,-4,0),Vector3(1,1,1))
		"tin","cup":
			_box(parts,Vector3.ZERO,Vector3(5,4,2))
			if kind=="cup":
				_box(parts,Vector3(7,0,0),Vector3(.6,2,.3))
				for y in [-2,2]: _box(parts,Vector3(6,y,0),Vector3(1.5,.5,.3))
			else: _box(parts,Vector3(0,-4,0),Vector3(5.5,.6,2.3))
	_models[kind]=parts
	return parts

static func cast(row:Dictionary,light:float,view:float)->Array:
	var polygons:=[]
	var source:=_source(light,view)
	var rot:=Basis(Vector3.BACK,deg_to_rad(row.rot))
	var pos:=center(row)
	for cloud in model(row.kind):
		var points:=PackedVector2Array()
		for q in cloud: points.append(_project(pos+rot*q,source))
		var poly:=Geometry2D.convex_hull(points)
		if poly.size()<4: continue
		poly.resize(poly.size()-1)
		polygons.append(poly)
	return polygons

static func draw(c:CanvasItem,area:Rect2,placements:Dictionary,light:float,view:float,tint:=Color("171f24"))->void:
	var factor:=area.size/FRAME
	for row in placements.values():
		for poly in cast(row,light,view):
			var points:=PackedVector2Array()
			for v in poly:
				points.append(area.position+v*factor)
			var bounds:=Rect2(points[0],Vector2.ZERO)
			for q in points: bounds=bounds.expand(q)
			if not bounds.intersects(area): continue
			var pieces:=[points]
			if not area.encloses(bounds):
				var clip:=PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
				pieces=Geometry2D.intersect_polygons(points,clip)
			for piece in pieces:
				if Geometry2D.triangulate_polygon(piece).size()>0: c.draw_colored_polygon(piece,tint)

## Pixel coverage on a common 200x104 grid, independent of window size/GPU.
## Each scanline has one interval because compound volumes have convex parts.
static func _mask(rows:Dictionary,light:float,view:float)->PackedByteArray:
	var mask:=PackedByteArray()
	mask.resize(20800)
	for row in rows.values():
		for poly in cast(row,light,view):
			for y in 104:
				var lo:=200
				var hi:=0
				var scan:float=(y+0.5)*0.5
				var a:Vector2=poly[-1]
				for point in poly:
					var b:Vector2=point
					if (a.y>=scan)!=(b.y>=scan):
						var x:=roundi(2.*lerpf(a.x,b.x,(scan-a.y)/(b.y-a.y)))
						lo=mini(lo,x)
						hi=maxi(hi,x)
					a=b
				for x in range(maxi(0,lo),mini(200,hi)): mask[y*200+x]=1
	return mask

static func resemblance(rows:Dictionary,light:float,view:int)->int:
	if rows.is_empty(): return 0
	if not _targets.has(view): _targets[view]=_mask(study(),50,view)
	var target:PackedByteArray=_targets[view]
	var mask:=_mask(rows,light,view)
	var both:=0
	var union:=0
	for i in mask.size():
		both+=target[i]&mask[i]
		union+=target[i]|mask[i]
	return roundi(100.*both/maxi(1,union))
