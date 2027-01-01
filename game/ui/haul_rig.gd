extends RefCounted
## 卷筒、三台小车与索共用一套坐标，靠近的货仍留在地段库存里。
const T=preload("res://ui/theme.gd")
const Chalk=preload("res://ui/charcoal.gd")
const Boxes=preload("res://world/receptacle_props.gd")
const Bay=preload("res://art/haul_bay.png")
const Hook=preload("res://art/pilot_hook.png")
const Slip=preload("res://art/freight_slip.png")
const R=preload("res://raid/receptacles.gd")
const CENTRES:=[Vector2(1016,693),Vector2(1243,739),Vector2(1467,467)]
const SOLO:=Vector2(1142,528)
const RAIL:=99.
const BLACK:=Color("171c1e")
const GOLD:=Color("d2ad73")

static func position(slot:int,single:bool)->Vector2:
	return SOLO if single else CENTRES[slot]

static func reach(slot:int,single:bool)->Rect2:
	var at:=position(slot,single)
	return Rect2(at.x-112.,RAIL-28.,224.,at.y-RAIL+186.)

# 鼠标只认索、钩、吊带和箱体，空钩下面的水面不能换索。
class Pickup extends Button:
	var empty:=false
	func _has_point(p:Vector2)->bool:
		if not Rect2(Vector2.ZERO,size).has_point(p): return false
		var gap:=size.y-p.y
		var half:=44.
		if empty:
			if gap<184.: return false
		elif gap<49.:
			return false
		elif gap<339.:
			half=105.
		return absf(p.x-size.x*.5)<=half

static func _rope(c:CanvasItem,a:Vector2,b:Vector2,w:float,deflect:Vector2,tint:Color,turn:=0.)->void:
	var edge:=PackedVector2Array()
	var seam:=PackedVector2Array()
	var marks:=PackedVector2Array()
	var side:=(b-a).orthogonal().normalized()
	var span:=maxi(8,ceili(a.distance_to(b)/11.))
	for i in span+1:
		var t:=float(i)/span
		var at:=a.lerp(b,t)+deflect*(4.*t*(1.-t))
		edge.append(at)
		seam.append(at+side*(w*.28))
		var phase:=(float(i)-fposmod(turn,1.))/span
		if phase<=0.: continue
		at=a.lerp(b,phase)+deflect*(4.*phase*(1.-phase))
		marks.append(at+side*(w*.38))
		marks.append(at-side*(w*.38)+(b-a).normalized()*w*.42)
	c.draw_polyline(edge,BLACK,w+2.,true)
	c.draw_polyline(edge,tint,w,true)
	c.draw_polyline(seam,tint.lightened(.23),w*.2,true)
	c.draw_multiline(marks,Color("150f0c68"),1.5,true)

static func _sheave(c:CanvasItem,at:Vector2,r:float,angle:float,lit:bool)->void:
	var tone:=GOLD if lit else Color("7b756a")
	c.draw_circle(at+Vector2(1,4),r+2.,BLACK)
	c.draw_circle(at,r,tone.darkened(.47))
	c.draw_arc(at,r-2.,0.,TAU,44,tone,2.,true)
	c.draw_circle(at,r*.7,BLACK)
	for i in 4:
		var arm:=Vector2.RIGHT.rotated(angle+i*PI*.5)
		c.draw_line(at,at+arm*r*.73,tone.darkened(.32),r*.19,true)
	c.draw_circle(at,r*.32,tone)
	c.draw_circle(at,r*.17,BLACK)

static func _body(c:CanvasItem,kind:String,pos:Vector2,scale:float,tone:Color)->Rect2:
	var dim:Vector2={"locker":Vector2(111,189),"bin":Vector2(164,147),"parcel":Vector2(184,138)}.get(kind,Vector2(185,135))
	dim*=scale
	var body:=Rect2(pos-dim*.5,dim)
	if kind=="locker":
		var model:Vector2=R.SIZE.locker
		c.draw_set_transform(pos+Vector2(0,dim.y*.5),0.,dim/model)
		Boxes._cabinet(c,model,true,false,tone,false)
		c.draw_set_transform(Vector2.ZERO)
	else:
		var src:Rect2=Boxes.SLATS[0]
		if kind=="parcel": src=Boxes.CARDBOARD[0]
		if kind=="bin": src=Boxes.ENAMEL_LIDS[0]
		c.draw_texture_rect_region(Boxes.SHELLS,body,src,tone)
	return body

static func _hang(c:CanvasItem,line:Dictionary,tag:Dictionary,active:bool,focus:bool,amount:float,single:bool)->void:
	var slot:int=line.slot
	var pos:=position(slot,single)
	var empty:bool=tag.text==""
	var moving:=amount if active and not empty else 0.
	# 先提到能越过停放的箱子，再沿前轨收近，最后在手边下放。
	# 这样交错时后箱下方的吊钩和吊带仍然可见，不会看成两只箱子串在一起。
	var travel:=smoothstep(.16,.85,moving)
	var rise:=0. if empty else (30. if active else 0.)
	pos.y-=rise
	pos.x=lerpf(pos.x,812.,travel)
	var high:=minf(pos.y,385.)
	pos.y=lerpf(lerpf(pos.y,high,smoothstep(0.,.36,moving)),524.,smoothstep(.77,1.,moving))
	var tint:=Color(1.09,1.03,.90) if active else Color(.70,.77,.83).darkened(.32*smoothstep(.05,.46,amount))
	if focus: tint=tint.lightened(.13)
	var f:=1.+travel*.23
	var kind:=R.kind(line.loc)
	var bottom:=pos-Vector2(0.,(116. if kind=="locker" else 94.)*f)
	if empty: bottom.y-=13.
	var pulley:=Vector2(pos.x,RAIL+slot*6.)
	var hook:=bottom-Vector2(0.,28.*f if not empty else 0.)
	var top:=hook-Vector2(0.,96.*f)
	# 吊钩始终垂在导轮下。长柜提升到梁底后只沿轨道平移。
	var stop:=maxf(0.,pulley.y+37.-top.y)
	pos.y+=stop
	hook.y+=stop
	top.y+=stop
	var slack:=0. if active and not empty else 13.
	var rope:=Color("9e825e") if active else Color("69614f")
	var winding:=0. if T.reduced else moving
	var lift:=winding*15.
	_rope(c,Vector2(432,RAIL+slot*6.),pulley,5.,Vector2(0,slack*2.),rope,lift)
	for sign_x in [-1.,1.]:
		_rope(c,pulley+Vector2(sign_x*18.,8.),top+Vector2(sign_x*10.,3.),6.,Vector2(sign_x*slack,0),rope,lift*sign_x)
	_sheave(c,pulley,27.,winding*TAU*2.,active)
	c.draw_texture_rect(Hook,Rect2(hook-Vector2(37.,103.)*f,Vector2(74.,111.)*f),false,tint)
	if empty:
		# 空钩只拖着一截开裂的吊带。
		_rope(c,hook-Vector2(5,7),hook+Vector2(5,52),6.,Vector2(-7.,0.),Color("784838"))
	else:
		var body:=_body(c,kind,pos,f,tint)
		for side in [-1.,1.]:
			var half:float=body.size.x*.395*side
			var start:=Vector2(pos.x+half,body.position.y+8.*f)
			var end:=Vector2(start.x,body.end.y-6.*f)
			var sling:=Color("ba945e") if active else Color("71634d")
			_rope(c,hook-Vector2(2,6)*f,start,6.*f,Vector2.ZERO,sling)
			_rope(c,start,end,7.*f,Vector2.ZERO,sling.darkened(.17))
			c.draw_circle(end,5.*f,BLACK)
			c.draw_circle(end,3.*f,GOLD)
		# 只有明写在本站货签上的普通货才配图。没拆的夹层不现形。
		if tag.sample!="":
			var label:=Rect2(pos+Vector2(-51.,-24.)*f,Vector2(102,92)*f)
			c.draw_texture_rect(Slip,Rect2(label.position+Vector2(3,5),label.size),false,Color("00000087"))
			c.draw_texture_rect(Slip,label,false,tint)
			c.draw_circle(label.get_center()-Vector2(0,36.)*f,3.*f,BLACK)
			Chalk.item(c,tag.sample,label.grow(-12.*f),tint)
	var number:=hook-Vector2(0.,71.)*f
	c.draw_circle(number,16.*f,BLACK)
	c.draw_arc(number,16.*f,0.,TAU,36,GOLD if active else Color("968672"),1.6,true)
	c.draw_string(T.FONT,number+Vector2(-14.,8.)*f,str(slot+1),HORIZONTAL_ALIGNMENT_CENTER,28.*f,roundi(22.*f),Color("fff3d8"))
	if active or focus:
		c.draw_arc(pulley,24.,PI*1.04,PI*1.89,24,Color("e5cf94"),3.,true)

static func paint(c:CanvasItem,lines:Array,tags:Dictionary,selected:int,point:int,motion:float,powered:bool)->void:
	c.draw_texture_rect(Bay,Rect2(0,0,1600,900),false)
	T.shade(c,Rect2(222,584,416,104),Vector2(.5,.5),.75)
	for foot in [304.,571.]:
		T.shade(c,Rect2(foot-82.,600,172,58),Vector2(.5,.5),.95)
	var one:=lines.size()==1
	var on:Dictionary
	for line in lines:
		if line.slot==selected: on=line
		else: _hang(c,line,tags[line.slot],false,line.slot==point,motion,false)
	var winding:=0. if T.reduced else motion
	_rope(c,Vector2(413,354),Vector2(432,RAIL),10.,Vector2(-10.,0.),Color("be9865"),winding*17.)
	_sheave(c,Vector2(431,RAIL),35.,-winding*TAU*3.,true)
	if on: _hang(c,on,tags[selected],true,selected==point,motion,one)
	if not one:
		T.shade(c,Rect2(60,584,198,47),Vector2(.5,.5),.85)
		Chalk.item(c,"receiver",Rect2(74,453,172,180),Color(1.11,1.02,.84))
	if powered:
		var lamp:=Vector2(226,607)
		_rope(c,Vector2(0,646),lamp,8.,Vector2(0,15),Color("473c2e"))
		c.draw_circle(lamp,22.,BLACK)
		c.draw_circle(lamp,17.,Color("776950"))
		c.draw_circle(lamp,13.,Color("8ecbae"))
		c.draw_circle(lamp+Vector2(-3,-5),7.,Color("e5fbd3"))
