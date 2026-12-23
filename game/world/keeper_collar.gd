extends RefCounted
## The keeper's jacket is worn open. All pieces use the spine coordinates,
## including their raised threads and the shanks of the press studs.
const Seams=preload("res://world/keeper_seams.gd")
const THREAD=Color(.217,.106,.052,0.)

static func cut(st:SurfaceTool,dye:Color)->void:
	_rib(st)
	_stand(st,dye)
	for side:float in [-1.,1.]:
		# Height, front, inner and outer breadth, retreat around the shoulder.
		_panel(st,dye,side,[
			[127.7,-18.,11.2,17.,6.],[126.4,-20.,10.7,20.,7.5],
			[123.,-24.9,11.4,24.,9.8],[118.,-31.5,12.3,28.,11.2],
			[112.,-37.8,13.7,32.,11.5],[106.,-41.5,15.3,36.,12.7],
			[101.,-43.8,16.5,39.,13.],[96.,-45.2,17.3,41.,12.4],
			[93.5,-46.,17.7,40.3,11.5],[92.,-46.6,18.,38.,10.5],
			[91.,-46.9,18.3,33.,7.5],[89.5,-47.,18.5,27.,4.5],
			[88.,-46.6,18.9,23.,2.],[87.45,-46.,19.6,21.8,1.],
			[87.25,-44.,20.,21.4,.75]],true)
		_panel(st,dye*.84,side,[
			[94.,-42.4,18.,29.,5.],[91.,-43.4,18.6,36.,9.7],
			[88.,-44.2,19.1,39.,12.],[85.,-44.6,20.,39.5,12.],
			[78.,-45.2,20.6,36.5,10.],[67.,-45.3,21.,32.,7.],
			[56.,-44.5,21.,29.,5.],[42.,-44.,20.,25.,3.],
			[32.,-42.,20.,22.,1.]],false)
		_epaulet(st,dye,side)

static func _hide(p:Vector3,tint:Color,wear:float,lining:=false)->Array:
	tint.a=0.
	return [p,tint,Vector2(2 if lining else 1,wear),Vector2(.637+.0019*p.z,.31-.0016*p.y+.0004*p.x)]

static func _rib(st:SurfaceTool)->void:
	# Wrap the jersey from the top (y=125) back to the throat. Both ends
	# curve under the jacket rather than stopping against a moving neck.
	var rows:=[]
	for band in [[-25.1,121.7,.46],[-26.4,122.6,.59],[-26.7,123.,.78],
			[-26.2,123.6,.64],[-25.7,123.9,.91],[-24.8,124.7,.86],
			[-23.1,125.5,.87],[-21.8,125.93,.72],[-20.,126.1,.60],
			[-16.3,126.35,.45],[-6.,126.6,.27]]:
		var row:=[]
		for i in 49:
			var z:=(i-24)*.625
			var slip:=.33*sin(.42*z-1.7)+.14*sin(.73*z+.18)
			var p:=Vector3(band[0]+.014*z*z+6.3*smoothstep(10.,15.,absf(z))+slip,
				band[1]+.008*z*z+.13*cos(.71*z),z)
			row.append([p,Color(.047,.058,.067,0.)*band[2],Vector2(7,.23),Vector2(-1,0)])
		rows.append(row)
	var normals:=Seams.sew(st,rows,1.)
	Seams.stitch(st,rows,normals,3,Color(.073,.072,.068),1.35,true)

static func _stand(st:SurfaceTool,dye:Color)->void:
	var rows:=[]
	# Flared lower edge, stitch channel, soft rolled crown and dark return.
	for band in [[31.,109.,.59,.17],[28.,115.,.73,.28],[25.,121.,.87,.34],
			[24.,125.,.89,.41],[23.75,127.7,.94,.36],[23.69,128.55,.83,.24],
			[23.53,128.95,.65,.16],[23.65,129.37,.91,.37],[23.73,129.91,1.,.48],
			[23.64,130.24,.89,.34],[23.5,130.56,.80,.28],[23.2,130.84,.67,.21],
			[22.87,130.99,.56,.16],[22.46,131.01,.48,.11],[22.12,130.91,.39,.09],
			[21.83,130.68,.34,.07],[21.55,130.34,.32,.06],[21.1,129.3,.35,.08],
			[20.4,125.5,.36,.06],[16.,119.,.26,.04]]:
		var row:=[]
		for i in 81:
			var angle:=.456+(TAU-.912)*i/80.
			var raised:=smoothstep(109.,131.,band[1])
			var roll:=.4*sin(3.*angle+.4)+.17*sin(7.*angle+band[1]*.12)
			var radius:float=band[0]+roll+.74*raised*(1.-cos(angle))
			var y:float=band[1]-(3.6+2.7*raised)*cos(angle)+2.3*raised+.43*sin(2.*angle)
			# The joined halves of the leather leave a crease at the nape.
			var back:=exp(-pow((angle-PI)*12.,2.))
			var fold:=smoothstep(124.,130.,band[1])*(1.-cos(angle))*.5
			radius+=fold*(.73+.19*sin(6.*angle))-.28*back
			y+=fold*(.31*cos(6.*angle)-.38*back)
			var p:=Vector3(1.-radius*cos(angle),y,radius*sin(angle))
			row.append(_hide(p,dye*band[2]*(1.-.18*back),band[3],rows.size()>=11))
		rows.append(row)
	var normals:=Seams.sew(st,rows,1.)
	Seams.stitch(st,rows,normals,6,THREAD,1.98,true)

# A monotone Hermite curve preserves the narrow tip and the lapel notch.
static func _slope(a:float,b:float)->float:
	return 0. if a*b<=0. else 2.*a*b/(a+b)

static func _interpolate(pattern:Array,i:int,t:float)->Array:
	var a:Array=pattern[maxi(0,i-1)]
	var b:Array=pattern[i]
	var c:Array=pattern[i+1]
	var d:Array=pattern[mini(i+2,pattern.size()-1)]
	var result:=[]
	for j in b.size():
		var delta:float=c[j]-b[j]
		var u:=_slope(b[j]-a[j],delta)
		var v:=_slope(delta,d[j]-c[j])
		result.append(b[j]+t*(u+t*(3.*delta-2.*u-v+t*(u+v-2.*delta))))
	return result

# The long edges both turn back into the coat. The depressed tracks either
# side of the crown carry their stitches even where a lapel turns under.
const ROLL=[
	[.08,4.5,.30,.06],[.025,2.3,.47,.16],[0.,1.,.61,.22],
	[.008,.32,.76,.29],[.028,-.16,1.03,.52],[.055,-.35,1.18,.63],
	[.081,-.30,.99,.36],[.103,-.24,.70,.18],[.127,-.55,.94,.30],
	[.195,-1.04,1.,.35],[.29,-1.53,1.,.44],[.41,-1.82,1.,.46],
	[.55,-1.8,.95,.40],[.69,-1.45,.89,.35],[.79,-1.13,.93,.29],
	[.862,-.83,.90,.22],[.895,-.56,.61,.14],[.922,-.71,.87,.35],
	[.955,-.70,1.13,.58],[.982,-.36,1.,.46],[1.,.18,.74,.28],
	[1.,.85,.57,.18],[.985,1.78,.47,.12],[.946,3.55,.41,.08],
	[.90,7.8,.32,.07]]

static func _panel(st:SurfaceTool,dye:Color,side:float,pattern:Array,top:bool)->void:
	var rows:=[]
	var steps:=3 if top else 2
	for i in (pattern.size()-1)*steps+1:
		var at:=mini(floori(float(i)/steps),pattern.size()-2)
		var band:=_interpolate(pattern,at,float(i)/steps-at)
		var breadth:float=band[3]-band[2]
		var strength:=smoothstep(0.,8.,breadth)*.81+.19
		var row:=[]
		for edge in ROLL:
			var u:float=edge[0]
			var z:float=(band[2]+breadth*u)*side
			var return_fold:=smoothstep(1.,7.8,edge[1])
			var crease:=sin(PI*u)*(.42*sin(.33*band[0]-.19*z)+.17*sin(.64*band[0]+.22*z))
			var x:float=band[1]+band[4]*u+strength*(edge[1]+crease)+.24*sin(.19*band[0]+.13*z)
			var y:float=band[0]+strength*(.36*sin(.24*z+side*1.6)-3.3*return_fold)
			var rub:=.087*sin(.54*y-.81*z)*smoothstep(.25,.64,edge[3])
			row.append(_hide(Vector3(x,y,z),dye*(edge[2]+rub),edge[3]+rub,return_fold>.4))
		rows.append(row)
	var normals:=Seams.sew(st,rows,-side)
	Seams.stitch(st,rows,normals,7,THREAD)
	if top:
		Seams.stitch(st,rows,normals,16,THREAD)
		Seams.snap(st,rows[21][15][0],normals[21*ROLL.size()+15],2.12)

static func _epaulet(st:SurfaceTool,dye:Color,side:float)->void:
	# Pass under the bag strap and over the sleeve cap. The brass snap sits
	# proud of the leather beyond the strap, on the shoulder's own incline.
	var path:=[[26.,116.,-12.,3.],[29.,116.3,-11.,5.],[34.,115.6,-10.,6.],
		[39.,114.4,-9.,6.6],[44.,112.7,-8.,6.8],[48.,111.,-6.5,6.9],
		[52.,109.,-5.,6.6],[55.,106.3,-4.,6.3],[57.,102.6,-3.,5.9],
		[58.,99.,-2.,5.1],[57.,96.,-1.,3.8]]
	var rows:=[]
	for i in 21:
		var at:=mini(floori(i*.5),9)
		var band:=_interpolate(path,at,i*.5-at)
		var prev:Array=path[maxi(0,at-1)]
		var next:Array=path[mini(10,at+2)]
		var out:=Vector3(0,next[0]-prev[0],side*(prev[1]-next[1])).normalized()
		var row:=[]
		for edge in ROLL:
			var x:float=band[2]+band[3]*(edge[0]*2.-1.)
			var p:Vector3=Vector3(x,band[1]-.009*x*x,band[0]*side)-out*.56*edge[1]
			row.append(_hide(p,dye*edge[2]*.77,edge[3]))
		rows.append(row)
	var normals:=Seams.sew(st,rows,-side)
	Seams.stitch(st,rows,normals,7,THREAD)
	Seams.stitch(st,rows,normals,16,THREAD)
	Seams.snap(st,rows[8][11][0],normals[8*ROLL.size()+11],2.57)
