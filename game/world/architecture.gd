extends RefCounted
## 可见的承重结构。梁柱与梯井沿用 building 的相机和静态实例批次，不改台阶落脚点。
## 每栋楼的柱网让开道具与人物交接区。靠墙的撑杆和前缘的檐口处在不同景深。
const PLAN := {
	# 柱轴，主材，磨边，扶手分格
	"apartment":[[228,363,844,1101,1302],"15191d","525555",8],
	"ferry":[[232,463,825,1107,1299],"101d22","506867",5],
	"depot":[[231,387,843,1108,1296],"1d1a1a","66574a",4],
	"factory":[[232,461,831,1108,1297],"181a1a","675747",4],
	"scrapyard":[[226,370,847,1101,1301],"131b20","495958",6],
	"office":[[228,564,849,1108,1298],"121c23","5b707a",3],
	"club":[[229,321,625,856,1106,1299],"221814","876a43",10],
	"fringe":[[230,378,847,1107,1298],"0f1b21","53656c",3],
	"subway":[[234,357,837,1110,1294],"171d21","495453",6]
}
static func metal(area:String) -> Color:
	return Color(PLAN[area][1]) if PLAN.has(area) else Color("101418")

static func trim(area:String) -> Color:
	return Color(PLAN[area][2]) if PLAN.has(area) else Color("4c5152")

static func sections(area:String) -> int:
	return PLAN[area][3] if PLAN.has(area) else 8

# 正视时与背景相合。移动时背墙、撑杆、翼缘与楼板前口分别在自己的投影深度。
static func _piece(b, x:float, y:float, w:float, h:float, color:Color, z:float=-60., angle:=0.) -> void:
	var k:float=1.-z/b.FOCAL
	var p:Vector2=b.MID+(Vector2(x,y)-b.MID)*k
	b._beam(p.x,p.y,z,w*k,h*k,2.,color,angle)

static func _rod(b,a:Vector2,c:Vector2,w:float,tint:Color,z:float=-58.) -> void:
	var p:=(a+c)*.5
	_piece(b,p.x,p.y,(a-c).length()+.8,w,tint,z,-(c-a).angle())

static func _curve(b,base:Vector2,rx:float,ry:float,body:Color,lip:Color) -> void:
	var prev:=base+Vector2(-rx,0.)
	for n in range(1,17):
		var point:=base+Vector2(-rx*cos(n*PI/16.),-ry*sin(n*PI/16.))
		_rod(b,prev,point,8.,body,-68.)
		_rod(b,prev+Vector2(0.,3.),point+Vector2(0.,3.),1.,lip,-66.)
		prev=point

static func storey(b,area:String,y:float,level:int) -> void:
	if not PLAN.has(area): return
	var columns:Array=PLAN[area][0]
	var body:=metal(area)
	var lip:=trim(area)
	var shade:=body.darkened(.49)
	var industrial:=area in ["factory","depot","fringe"]
	var vaulted:=area in ["subway","club"]
	var ceiling:=y-141.
	var thick:=14. if industrial or vaulted else (6. if area in ["apartment","scrapyard"] else 9.)
	var middle:=0
	for x:int in columns:
		_piece(b,x+3,y-70,thick+4,140,shade,-78.)
		_piece(b,x,y-70,thick,140,body,-74.)
		_piece(b,x-1,y-70,thick*.45,140,body.lerp(lip,.23),-72.)
		_piece(b,x-thick*.46,y-70,1.,139.,lip.darkened(.32),-71.)
		for h:int in [8,134]:
			_piece(b,x,y-h,thick+4,12,shade)
			_piece(b,x,y-h-4,thick+6,1.4,lip.darkened(.17),-58.)
		if industrial:
			for side:int in [-1,1]:
				if (x<240 and side<0) or (x>1290 and side>0) or x in [831,843,847] and side>0 or x==1108 and side<0: continue
				var span:=48. if area=="factory" else 71.
				var a:=Vector2(x+side*6,ceiling+36)
				var c:=Vector2(x+side*span,ceiling+2)
				_rod(b,a,c,6.5,shade)
				_rod(b,a,c,3.,body.lerp(lip,.4),-56.)
				if area=="fringe": _rod(b,Vector2(x+side*26,ceiling+25),Vector2(x+side*26,ceiling),3.,body)
			for h:int in [17,40,116]:
				_piece(b,x,ceiling+h,11,6,shade,-58.)
				for off:int in [-3,3]: _piece(b,x+off,ceiling+h,1.6,1.6,lip,-56.)
		elif area=="office":
			for off:int in [-3,0,3]: _piece(b,x+off,y-70,1.,114,lip,-67.)
			for n in 3:
				_piece(b,x,ceiling+4+n*5,39-n*9,5,body.lerp(lip,.34-.11*n),-61.)
				_piece(b,x,ceiling+2+n*5,40-n*9,1,lip,-59.)
		elif area=="apartment" or area=="scrapyard":
			for h in [26,91,108]: _piece(b,x,ceiling+h,10,3,lip.darkened(.3),-58.)
			if area=="scrapyard":
				for h in range(18,135,11): _piece(b,x+2,y-h,2.,3.,shade,-70.)
		elif area=="ferry":
			for h in range(17,132,16): _piece(b,x-1,y-h,1.5,1.5,lip.darkened(.2),-68.)
		if middle>0 and not (middle<874 and x>1093):
			var span:=x-middle
			var cx:=(x+middle)*.5
			if vaulted:
				var rise:=43. if area=="subway" else 23.
				_curve(b,Vector2(cx,ceiling+rise),span*.5-5.,rise,body,lip.darkened(.17))
				_piece(b,cx,ceiling+5,14,13,body,-57.)
				_piece(b,cx,ceiling+10,15,1.,lip,-55.)
			elif area=="ferry":
				for side:int in [-1,1]:
					var edge:=cx+side*(span*.5-7.)
					_rod(b,Vector2(edge,ceiling+23),Vector2(edge-side*22.,ceiling),9.,body)
					_rod(b,Vector2(edge,ceiling+25),Vector2(edge-side*23.,ceiling+2),1.,lip.darkened(.18),-56.)
			elif area=="depot" and span>285:
				for n in 10:
					_rod(b,Vector2(middle+n*span/10.,ceiling+11*(n%2)),Vector2(middle+(n+1)*span/10.,ceiling+11*((n+1)%2)),3.,body)
				_piece(b,cx,ceiling+12,span,3,shade)
			elif area=="fringe" and span>230:
				_piece(b,cx,ceiling+9,span,4,body)
				for xx in range(middle+22,x,25): _piece(b,xx,ceiling+6,3,9,body.darkened(.2))
		middle=x
	# 前缘压线，保持入口、门牌和脚面的净空。
	for section:Vector2 in [Vector2(219,874),Vector2(1094,1310)]:
		var cx:=(section.x+section.y)*.5
		var width:=section.y-section.x
		_piece(b,cx,ceiling,width,5,shade,-14.)
		_piece(b,cx,ceiling+2,width,1,lip.darkened(.32),-12.)
		if area=="office" or area=="club":
			_piece(b,cx,y+4,width,1.25,lip,-1.)
		if area=="factory":
			_piece(b,cx,ceiling+8,width,4,body,-56.)
			_piece(b,cx,ceiling+10,width,1.,lip.darkened(.3),-54.)
	# 楼梯背墙沿梯段贯通。立管置于台阶后侧，不遮挡上下楼人物。
	if level==3: return
	if area=="ferry":
		for x in [933,1034]:
			var p:=Vector2(x,y-82)
			var prev:=p+Vector2(22,0)
			for i in range(1,17):
				var pt:=p+Vector2.from_angle(i*TAU/16.)*22.
				_rod(b,prev,pt,5.,body,-138.)
				_rod(b,prev,pt,1.,lip,-136.)
				prev=pt
	elif area in ["factory","apartment","scrapyard"]:
		for i in (3 if area=="scrapyard" else 2):
			var x:=1054-i*11 if area!="apartment" else 912+i*13
			_piece(b,x,y-75,7,150,body,-138.)
			_piece(b,x-1,y-75,1.2,150,lip.darkened(.32),-136.)
			for h in [37,109]: _piece(b,x,y-h,10,4,shade,-134.)
	elif industrial:
		for side:int in [-1,1]:
			_rod(b,Vector2(988+side*86,y-141),Vector2(988-side*86,y-6),6.,body,-138.)
	else:
		_curve(b,Vector2(988,ceiling+52),92,47,body,lip.darkened(.32))
		for x in [896,1080]:
			_piece(b,x,ceiling+95,8,88,body,-69.)
			_piece(b,x+1,ceiling+95,1,88,lip.darkened(.35),-67.)
