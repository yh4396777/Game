extends RefCounted
## A sample contains the seam position, dye, finish/wear and atlas coordinate.
## Each row runs across a fold. Share normals around both sides of a rolled edge.
static func sew(st:SurfaceTool,rows:Array,face:float,closed:=false) -> PackedVector3Array:
	var count:int=rows[0].size()
	var normals:=PackedVector3Array()
	for i in rows.size():
		var row:Array=rows[i]
		var above:Array=rows[maxi(0,i-1)]
		var below:Array=rows[mini(rows.size()-1,i+1)]
		for j in count:
			var before:int=(j-1+count)%count if closed else maxi(0,j-1)
			var after:int=(j+1)%count if closed else mini(count-1,j+1)
			var p:Vector3=row[j][0]
			var across:Vector3=p.direction_to(row[after][0])-p.direction_to(row[before][0])
			var along:=p.direction_to(below[j][0])-p.direction_to(above[j][0])
			normals.append(across.cross(along).normalized()*face)
	var order:=[0,2,1,1,2,3] if face>0. else [0,1,2,1,3,2]
	for i in rows.size()-1:
		for j in (count if closed else count-1):
			for k:int in order:
				var x:=(j+k%2)%count
				var y:=i+(k>>1)
				var sample:Array=rows[y][x]
				st.set_normal(normals[y*count+x])
				st.set_color(sample[1])
				st.set_uv2(sample[2])
				st.set_uv(sample[3])
				st.add_vertex(sample[0])
	return normals

# Pick up the actual surface and its normals. Stitches are evenly spaced
# in model units, including on the tightly sampled shoulder curves.
static func stitch(st:SurfaceTool,rows:Array,normals:PackedVector3Array,track:int,
		tint:Color,pitch:=1.85,transverse:=false)->void:
	var cols:int=rows[0].size()
	var pts:=PackedVector3Array()
	var axes:=PackedVector3Array()
	var lengths:=PackedFloat32Array()
	for i in (cols if transverse else rows.size()):
		var y:=track if transverse else i
		var x:=i if transverse else track
		var p:Vector3=rows[y][x][0]
		lengths.append(0. if i==0 else lengths[-1]+p.distance_to(pts[-1]))
		pts.append(p)
		axes.append(normals[y*cols+x])
	var steps:=floori(lengths[-1]/pitch)
	if steps<1: return
	var k:=1
	for i in steps:
		var strip:=[]
		for f:float in [.12,.5,.88]:
			var distance:=lengths[-1]*(i+f)/steps
			while k<lengths.size()-1 and distance>lengths[k]: k+=1
			var t:=inverse_lerp(lengths[k-1],lengths[k],distance)
			var p:=pts[k-1].lerp(pts[k],t)
			var out:=axes[k-1].lerp(axes[k],t).normalized()
			var across:Vector3=pts[k-1].direction_to(pts[k]).cross(out).normalized()
			var section:=[]
			var middle:=f==.5
			for u:float in [-1.,0.,1.]:
				var width:=.147 if middle else .074
				var h:float=(.215 if middle else .03)-.12*absf(u)
				var dye:=tint*(1.-.25*absf(u)+.08*sin(7.2*i))
				dye.a=0.
				section.append([p+across*u*width+out*h,dye,Vector2(3,.29),Vector2(-1.,0.)])
			strip.append(section)
		sew(st,strip,1.)

# A pressed brass snap, with rolled lip, fine annular recess and convex cap.
static func snap(st:SurfaceTool,base:Vector3,out:Vector3,r:float)->void:
	var u:=out.cross(Vector3.UP if absf(out.y)<.9 else Vector3.RIGHT).normalized()
	var v:=out.cross(u)
	var rows:=[]
	for ring in [[.98,-.28,.16],[1.,.02,.34],[.99,.12,.69],[.93,.17,.86],
			[.87,.17,.48],[.82,.145,.36],[.76,.18,.64],[.55,.221,.61],[.24,.25,.53]]:
		var row:=[]
		for j in 28:
			var a:=TAU*j/28.
			var p:Vector3=base+(out*ring[1]+(u*cos(a)+v*sin(a))*ring[0])*r
			var tint:Color=Color(.47,.315,.166,0.)*(ring[2]+.044*sin(a*7.3))
			row.append([p,tint,Vector2(5,.41),Vector2(-1.,0.)])
		rows.append(row)
	var normals:=sew(st,rows,1.,true)
	for j in 28:
		for k:int in [-1,(j+1)%28,j]:
			st.set_normal(out if k<0 else normals[normals.size()-28+k])
			st.set_color(Color(.25,.17,.09,0.) if k<0 else rows.back()[k][1])
			st.set_uv2(Vector2(5,.41))
			st.set_uv(Vector2(-1.,0.))
			st.add_vertex(base+out*.255*r if k<0 else rows.back()[k][0])
