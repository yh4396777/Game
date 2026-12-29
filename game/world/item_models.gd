extends "res://world/bench_cast.gd"
## 检视用的实物。所有可选网格归属同名部件，正面为 +Z。
## 饮品按实际容器建模，瓶贴、磨损、颜色都不读取水质。
const Stock=preload("res://pack/consumables.gd")
const Surface=preload("res://world/item_surface.gdshader")
const Glass=preload("res://world/item_glass.gdshader")
const TIN:="adaba0"
const BRASS:="bc8750"
const DARK:="342e2c"
const BLUE:="183d57"
const PAPER:="ead6a0"
var parts:Dictionary={}
var notes:Dictionary={}

static func supports(item:Dictionary)->bool:
	var kind:String=item.get("kind","")
	return kind in ["cup","beef","empty_beef","lantern","cell","test_cell","lockpick"] or kind in Stock.BOTTLES or ("@" in kind and kind.get_slice("@",1) in Stock.BOTTLES)

func build(item:Dictionary)->void:
	for child in get_children(): child.free()
	parts.clear()
	notes.clear()
	_finishes.clear()
	if not supports(item): return
	_finish(TIN,METAL)
	var kind:String=item.kind
	match kind:
		"cup": _mug()
		"lockpick": _pick_roll()
		"lantern": _lantern()
		"cell","test_cell": _battery(item)
		"beef","empty_beef","soda","empty_can": _can(item)
		_:
			var shell:String=kind.get_slice("@",1) if "@" in kind else kind
			var vessel:String=item.get("vessel",Stock.BOTTLES[shell][2])
			if vessel in ["empty_jug","flask"]: _jug(item,vessel=="flask")
			else: _bottle(item,vessel)

func _part(title:String,detail:String)->Node3D:
	var p:=_pivot(self,Vector3.ZERO)
	p.name=title
	parts[title]=p
	notes[title]=detail
	return p

func _coat(color:String,opacity:=1.) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Surface if opacity>=1. else Glass
	m.set_shader_parameter("patina",_patina)
	if opacity>=1.: m.set_shader_parameter("enamel",Color(color))
	else:
		m.set_shader_parameter("tint",Color(color))
		m.set_shader_parameter("opacity",opacity)
	return m

# 车削剖面从底心沿外壁向上，再从内沿回到底心。顶面可留空。
# UV 保留车床磨损坐标，UV2 给绕瓶一周的封签。
func _turn(p:Node3D,profile:Array,mat:Material,flutes:=0,depth:=.0)->MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps:=maxi(80,flutes*4)
	var section:=PackedVector2Array()
	for i in range(0,profile.size(),2): section.append(Vector2(profile[i],profile[i+1]))
	for j in section.size():
		var q:=section[j]
		var prev:=section[maxi(0,j-1)]
		var next:=section[mini(j+1,section.size()-1)]
		var tangent:=(prev.direction_to(q)+q.direction_to(next)).normalized()
		var edge:=1.-absf(prev.direction_to(q).dot(q.direction_to(next)))
		for i in steps+1:
			var t:=float(i)/steps
			var theta:=TAU*(t-.5)
			var r:=q.x+depth*cos(theta*flutes)
			var outward:=Vector3(sin(theta),0,cos(theta))
			var slope:=depth*flutes*sin(theta*flutes)/maxf(.01,q.x)
			var norm:=(outward+Vector3(cos(theta),0,-sin(theta))*slope)*tangent.y-Y*tangent.x
			st.set_normal(norm.normalized())
			st.set_uv(Vector2(edge,t))
			st.set_uv2(Vector2(t,1.-float(j)/(section.size()-1)))
			st.add_vertex(outward*r+Y*q.y)
			if j==0 or i==0: continue
			var k:=(j-1)*(steps+1)+i-1
			for idx in [k,k+steps+1,k+1,k+1,k+steps+1,k+steps+2]: st.add_index(idx)
	var node:=MeshInstance3D.new()
	node.mesh=st.commit()
	node.material_override=mat
	if mat is ShaderMaterial and mat.shader==Glass and mat.get_shader_parameter("opacity")<.5:
		node.set_meta("inspect_glass",true)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(node)
	return node

func _rim(p:Node3D,r:float,h:float,w:float,tint:String,coat:=METAL)->MeshInstance3D:
	var profile:=[]
	for i in 13:
		var t:=TAU*i/12.
		profile.append_array([r+w*cos(t),h+w*sin(t)])
	return _turn(p,profile,_finish(tint,coat))

func _plate(p:Node3D,h:float,r:float,d:float,tint:String,coat:=METAL)->MeshInstance3D:
	var plate:=_disc(p,Y*h,r,d,tint,coat)
	plate.rotation.x=-PI/2
	return plate

# 平面弯管，剖面可压扁成带。网格有连续法线，适合近看手把和提带。
func _bend(p:Node3D,points:Array,w:float,d:float,tint:String,coat:=METAL)->MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in points.size():
		var a:Vector3=points[maxi(0,j-1)]
		var b:Vector3=points[mini(j+1,points.size()-1)]
		var side:=a.direction_to(b).cross(Z).normalized()
		for n in 17:
			var t:=TAU*n/16.
			st.set_normal((side*cos(t)/w+Z*sin(t)/d).normalized())
			st.set_uv(Vector2(pow(absf(cos(t)),6.),0))
			st.add_vertex(points[j]+side*cos(t)*w+Z*sin(t)*d)
			if j and n:
				var k:=(j-1)*17+n-1
				for idx in [k,k+1,k+17,k+1,k+18,k+17]: st.add_index(idx)
	return _shape(p,Vector3.ZERO,st.commit(),tint,coat)

func _text_arc(p:Node3D,text:String,r:float,h:float,size:float,tint:String,angle:=.0)->void:
	for i in text.length():
		var a:=angle+(i-(text.length()-1)*.5)*size*.99/r
		var letter:=_ink(p,Vector3(sin(a)*r,h,cos(a)*r),text[i],size,tint)
		letter.rotation.y=a

func _label(p:Node3D,r:float,h:float,span:float,theme:String,caption:String,bg:String,ink:String,trim:String)->void:
	var art:='<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="384"><rect width="1536" height="384" fill="#'+bg+'"/>'
	art+='<path fill="#'+trim+'" d="M0 0H1536V30H0ZM0 354H1536V384H0ZM0 40H1536V45H0ZM0 339H1536V344H0Z"/>'
	art+='<g fill="#'+ink+'">'
	for i in [140,350,1186,1396]:
		for n in 3:
			art+='<path d="M%d %d q45 -35 90 0 t90 0" fill="none" stroke="#%s" stroke-width="6"/>'%[i-90,166+22*n,trim]
	art+='<path d="M500 199l25 -12 25 12-25 12zm486 0 25-12 25 12-25 12z"/>'
	match theme:
		"beef":
			art+='<path d="M660 100l36 18 18-29 89 5 32 19 27-21 21 9-7-30 19 35-4 27-19 4-16 26-21-4-9-21-23 21 6 37h-13l-17-41-47 3-17 41h-14l8-46-20-23-4 47-7 6z"/>'
		"wine":
			art+='<path d="M768 120q-60-3-63-48 39-10 63 43 20-48 68-46-13 38-68 51z"/>'
			for j in 3:
				for x in 3-j: art+='<circle cx="%d" cy="%d" r="15"/>'%[734+j*17+x*34,137+j*29]
		"cell":
			art+='<path d="M774 61l-66 93h47l-12 53 74-94h-48l26-52z"/>'
		_:
			art+='<circle cx="706" cy="113" r="25" fill="#'+trim+'"/><path d="M751 84l18-15 19 15v12h-37zM756 102h26l9 66h-42zM661 159q52 27 106 7t109 0q-51-6-107 13t-108-20M680 189q46 15 86 0t87 0q-43-5-86 11t-87-11"/>'
	art+='</g></svg>'
	var img:=Image.new()
	if img.load_svg_from_string(art)!=OK: return
	img.generate_mipmaps()
	var m:=_coat("ffffff")
	m.set_shader_parameter("paper",true)
	m.set_shader_parameter("print_tex",ImageTexture.create_from_image(img))
	_turn(p,[r,h-span*.5,r,h+span*.5],m)
	_text_arc(p,caption,r+.008,h-span*.2,minf(span*.22,r*.36),ink)
	_block(p,Vector3(0,h,-r),Vector3(.027,span,.012),trim,.005,MATTE)

func _mug()->void:
	var p:=_part("搪瓷","白釉底下是薄铁皮，杯脚磕出了几点锈。")
	_turn(p,[0,-.966,.73,-.966,.81,-1.,.88,-.99,.935,-.94,.96,-.86,.975,.86,1.,.97,.94,.97,.92,.83,.906,-.785,.88,-.851,.78,-.89,0,-.89],_coat("d8d6c8"))
	_rim(p,.84,-.984,.028,"80593b")
	var rim:=_part("蓝边","杯口卷了两层，蓝釉在接缝处积得最厚。")
	_rim(rim,.984,.946,.058,BLUE,ENAMEL)
	_rim(rim,.974,.851,.017,BLUE,ENAMEL)
	var handle:=_part("杯耳","两头焊在杯壁上，拇指常按的地方磨亮了。")
	var points:=[Vector3(.94,.68,0)]
	for i in 25:
		var t:=PI*i/24.
		points.append(Vector3(1.1+.55*sin(t),.05+.63*cos(t),0))
	points.append(Vector3(.94,-.58,0))
	_bend(handle,points,.067,.156,"e7dfc8",ENAMEL)
	for h in [.68,-.58]:
		_block(handle,Vector3(.962,h,0),Vector3(.064,.296,.36),"eee4ca",.029,ENAMEL)
	for i in 11:
		var a:=i*2.31
		var h:=.888 if i%4==0 else -.85+.072*cos(i)
		var nick:=_disc(p,Vector3(sin(a)*.961,h,cos(a)*.961),.015+.012*absf(sin(a)),.019,"714633")
		nick.rotation.y=a

func _can(item:Dictionary)->void:
	var beef:bool=item.kind in ["beef","empty_beef"]
	var opened:bool=item.kind in ["empty_can","empty_beef"] or (item.has("ml") and item.ml<item.capacity)
	var r:=1.22 if beef else .72
	var h:=.91 if beef else 1.32
	var lip:=r if beef else r*.87
	var p:=_part("罐身","薄铁皮压出加强筋，底下留着一道卷边。" if beef else "罐身很薄，两头往里收了一圈。")
	_turn(p,[0,-h+.06,lip-.13,-h+.058,lip-.055,-h,lip,-h+.01,r,-h+.15,r,h-.18,lip,h-.016,lip-.034,h-.016,r-.045,h-.19,r-.045,-h+.17,lip-.094,-h+.096,0,-h+.096],_finish(TIN,METAL))
	for side in [-1,1]:
		_rim(p,lip,side*h,.042,TIN)
		_rim(p,r-.001,side*(h-.2),.022,TIN)
	var label:=_part("罐标","红底纸签上印着一头牛。" if beef else "罐子上的海浪已经晒褪色了。")
	if beef: _label(label,r+.009,0,1.29,"beef","合成牛肉","963329",PAPER,"da9a50")
	else: _label(label,r+.008,0,2.16,"soda","海风","376974","f1e5c6","e9a14e")
	if beef and opened:
		_rim(p,lip-.029,h-.03,.016,"5b493b")
		return
	var lid:=_part("拉环" if not opened else "开口","拉环压在铆钉底下。" if not opened else "薄薄的罐口已经拉开了。")
	_plate(lid,h-.045,lip,.048,TIN)
	for i in 3 if beef else 1: _rim(lid,lip-.112-i*.092,h-.019,.012,"938577")
	if opened:
		var hole:=_disc(lid,Vector3(0,h-.016,.267),.145,.018,"201c1a",MATTE)
		hole.rotation.x=PI*.5
		hole.scale.y=1.32
	_block(lid,Vector3(0,h+.009,-.136),Vector3(.285,.531,.053),"dedcd4",.136,METAL,.057).rotation.x=PI*.5
	_plate(lid,h+.027,.068,.037,"c4beb3")

func _battery(item:Dictionary)->void:
	var test:bool=item.kind=="test_cell"
	var p:=_part("外皮","检测器用的电池，外皮标了正负极。" if test else "纸皮还干着，接缝处有点起毛。")
	_plate(p,0,.578,2.6,DARK,MATTE)
	_label(p,.583,0,2.17,"cell","检测电池" if test else "干电池","355855" if test else "7d312c",PAPER,"c69154")
	var tip:=_part("正极","凸起的一头是正极。")
	_plate(tip,1.308,.55,.091,BRASS)
	_plate(tip,1.382,.215,.13,TIN)
	_plate(tip,1.352,.318,.039,DARK,MATTE)
	_text_arc(p,"+",.592,1.197,.197,PAPER)
	var base:=_part("负极","平底那一面是负极。")
	_plate(base,-1.31,.54,.068,TIN)
	_rim(base,.481,-1.348,.027,BRASS)
	_text_arc(p,"−",.592,-1.192,.186,PAPER)

func _cap(p:Node3D,h:float,r:float,tint:String)->void:
	_turn(p,[r,h,r,h+.19],_finish(tint,ENAMEL),32,.007)
	_plate(p,h+.185,r,.042,tint,ENAMEL)
	_rim(p,r-.017,h+.19,.018,tint,ENAMEL)
	_rim(p,r-.017,h-.037,.023,tint,ENAMEL)

func _jug(item:Dictionary,wrapped:bool)->void:
	var p:=_part("壶身","布贴裹住了搪瓷内杯。" if wrapped else "壶底撞出一圈磨痕，壶身还能盛水。")
	_turn(p,[0,-1.24,.72,-1.24,.81,-1.2,.864,-1.07,.864,.69,.84,.811,.715,.929,.464,1.,.418,1.11,.408,1.2,0,1.2],_finish("a6a39c",METAL))
	_rim(p,.809,-1.163,.035,"7b604e")
	if wrapped:
		_turn(p,[.877,-1.03,.877,.688],_finish("74644e",CLOTH))
		for h in [-1.041,.698]: _rim(p,.858,h,.04,"594131")
	else:
		for h in [-.859,-.776,.485,.568]: _rim(p,.863,h,.018,TIN)
		_text_arc(p,"%d"%item.get("capacity",500),.873,0,.201,"67523a")
		var handle:=_part("壶把","折弯的铁条铆在壶身两侧。")
		_bend(handle,[Vector3(.82,.553,0),Vector3(1.17,.57,0),Vector3(1.35,.423,0),Vector3(1.35,-.47,0),Vector3(1.17,-.66,0),Vector3(.82,-.66,0)],.055,.152,TIN)
	var lid:=_part("壶盖","螺纹外沿磨得发亮。")
	_cap(lid,1.105,.48,BLUE if wrapped else "5a5950")

func _bottle(item:Dictionary,vessel:String)->void:
	var glass:=vessel=="bottle"
	var base:String=item.kind.get_slice("@",0)
	var default_data:Array=Stock.BOTTLES.get(item.kind,Stock.BOTTLES[vessel])
	var cap:int=item.get("capacity",default_data[0])
	var ml:int=item.get("ml",0 if base==vessel else cap)
	var drink:String=item.get("liquid","water" if base in Stock.WATER else base)
	var r:=.55 if glass else (.71 if cap>=1000 else (.66 if cap<=400 else .6))
	var shoulder:=.341 if glass else .769
	var neck:=.193 if glass else .26
	if glass and base=="spirits":
		r=.69
		neck=.272
	if glass and base=="beer": shoulder=.512
	var color:String={"beer":"864426","wine":"365444","spirits":"85a698"}.get(base,"46816a" if glass else "a6d0d1")
	var shell:=_part("玻璃瓶" if glass else "瓶身","瓶底厚，中央有个浅浅的凹陷。" if glass else "肩部和底部各压着几圈防滑棱。")
	var shoulder_end:=shoulder+(.468 if glass else .35)
	var section:=[0,-1.39,r*.66,-1.45,r*.82,-1.48,r*.94,-1.45,r,-1.35,r,shoulder,r*.98,shoulder+.08,r*.9,shoulder+.157,neck+.06,shoulder_end-.078,neck,shoulder_end,neck,1.291,neck+.024,1.33,neck+.025,1.4,neck,1.427,neck-.043,1.406,neck-.043,1.16]
	_turn(shell,section,_coat(color,.33 if glass else .15))
	_turn(shell,[r*.8,-1.472,r*.93,-1.437,r-.011,-1.354,r-.021,-1.322,r-.058,-1.311,r*.74,-1.352,0,-1.347],_coat(color,.44))
	_rim(shell,r*.871,-1.449,.022,"456457" if glass else "699598",ENAMEL)
	if not ml and glass:
		var mouth:=_part("瓶口","厚唇下有一道接缝，顺着它能摸到瓶肩。")
		_rim(mouth,neck+.024,1.37,.018,color,ENAMEL)
		_rim(mouth,neck,.926,.012,color,ENAMEL)
	if not glass:
		for h in [-1.21,-1.071,-.932,.589,.704]:
			_turn(shell,[r-.005,h-.048,r+.025,h-.023,r+.033,h,r+.025,h+.023,r-.005,h+.048],_coat(color,.28))
	if ml>0:
		var liquid:=_part("液面","瓶中还装着 %d mL。"%ml)
		var tint:String={"juice":"dd8b39","milk":"f6ead1","nutrition":"cca45d","beer":"984311","wine":"641f31","spirits":"b48458"}.get(drink,"82b4bd")
		var top:=lerpf(-1.302,shoulder+.113,clampf(float(ml)/cap,0.,1.))
		var fill:=_coat(tint,.915 if drink not in ["milk","water","spirits"] else (.992 if drink=="milk" else .59))
		fill.render_priority=-1
		var level:=[0,-1.327,r-.063,-1.327,r-.036,-1.307,r-.036,minf(shoulder,top)]
		if top>shoulder: level.append_array([r-.036-(top-shoulder)*.64,top])
		level.append_array([0,top-.005])
		_turn(liquid,level,fill)
	if ml or not glass:
		var lid:=_part("瓶盖","盖沿有一道道细齿，拧盖时指腹正好卡住。")
		_cap(lid,1.29,neck+.049,{"beer":"a06937","wine":"802f31","spirits":"356576"}.get(base,"295064"))
	if vessel=="empty_tall":
		var handle:=_part("提带","塑料提带扣在瓶颈下方。")
		_rim(handle,.274,1.168,.047,BLUE,MATTE)
		_bend(handle,[Vector3(.247,1.16,0),Vector3(.56,1.185,0),Vector3(.92,.903,0),Vector3(.92,.471,0),Vector3(.682,.308,0)],.048,.086,BLUE,MATTE)
	if ml and not item.get("refilled",false):
		var wrap:=_part("瓶签","瓶签上还留着酒坊的潮汐纹。" if glass else "纸签绕了一圈，粘合处略微翘起。")
		if drink=="wine": notes["瓶签"]="纸签上印着一串葡萄。"
		var caption:String={"beer":"啤酒","spirits":"烈酒","wine":"葡萄酒","juice":"果汁","milk":"鲜奶","nutrition":"营养饮品"}.get(drink,"雾港")
		var dye:String={"wine":"742729","beer":"724e2c","juice":"d67225","milk":"2b505e"}.get(drink,"255061")
		_label(wrap,r+.008,-.44 if glass else -.152,.967 if glass else 1.123,drink,caption,"e8d4aa",dye,"be8644")

func _pick_roll() -> void:
	var wrap:=_part("布卷","两道针脚隔开了弯头和扭杆，卷起来也碰不到一起。")
	var canvas:="414d4f"
	var edge:="69766f"
	var seam:="d2bd98"
	_block(wrap,Vector3(-.06,0,-.095),Vector3(2.91,1.7,.112),canvas,.119,MATTE)
	# 布卷左端没摊平，两头露出套叠的布边。
	var roll:=_pivot(wrap,Vector3(-1.355,0,.055))
	_turn(roll,[.064,-.87,.171,-.877,.212,-.81,.197,-.36,.18,-.09,.188,.16,.218,.75,.192,.852,.072,.891,.064,-.87],_finish(edge,MATTE))
	for y in [-.875,.874]: _rim(roll,.124,y,.009,"363f43",MATTE)
	for y in [-.077,.0,.077]: _rim(roll,.183,y,.034,seam,MATTE)
	_bend(wrap,[Vector3(-1.45,0,.24),Vector3(-1.56,.076,.25),Vector3(-1.73,.104,.27),Vector3(-1.79,.04,.259),Vector3(-1.7,-.04,.256),Vector3(-1.44,-.014,.247),Vector3(-1.62,-.228,.21),Vector3(-1.65,-.59,.143)],.024,.024,seam,MATTE)
	for y in [-.78,0.,.78]:
		_rod(wrap,Vector3(-1.28,y,-.05),Vector3(1.34,y,-.05),.043,edge,MATTE)
		for i in 21:
			var x:=-1.13+.114*i
			_rod(wrap,Vector3(x,y,-.013),Vector3(x+.072,y+.006,-.012),.011,seam,MATTE)
	for wrench in [false,true]:
		var pin:=_part("扭杆","宽头折了个直角，压住锁芯才好试转。") if wrench else _part("探针","发条磨出的细弯头，铜丝缠的柄正好抵住拇指。")
		pin.rotation.z=-.067 if wrench else .064
		pin.position=Vector3(0,-.378 if wrench else .378,.08)
		var grip:=_pivot(pin,Vector3(-1.29,0,0))
		grip.rotation.z=-PI*.5
		_turn(grip,[0,0,.1,0,.115,.033,.115,.973,.081,1.032,0,1.032],_finish("743c23",METAL))
		for j in 17:
			_rim(grip,.114,.048+j*.055,.028,"d38d50" if j%4 else "ba6c38").rotation.x=.084
		_turn(grip,[0,.951,.123,.951,.127,.968,.123,1.054,.098,1.076,0,1.076],_finish(TIN,METAL))
		if wrench:
			_bend(pin,[Vector3(-.31,0,0),Vector3(1.315,0,0),Vector3(1.39,.016,0),Vector3(1.434,.058,0),Vector3(1.538,.326,0)],.078,.034,"bfc5c0")
			_block(pin,Vector3(1.538,.322,0),Vector3(.156,.034,.068),TIN,.012,METAL).rotation.z=-.366
		else:
			_bend(pin,[Vector3(-.31,0,0),Vector3(.54,0,0),Vector3(.743,-.015,0),Vector3(1.22,-.105,0),Vector3(1.359,-.095,0),Vector3(1.459,-.048,0),Vector3(1.534,.039,0),Vector3(1.59,.172,0)],.047,.039,"d4d6cd")
			_disc(pin,Vector3(1.59,.172,0),.047,.071,TIN)
	# 皮袢随两根针杆起伏，锁芯和探针的动作留在实际开锁时。
	var loop:=_pivot(wrap,Vector3(.25,0,0))
	loop.rotation.y=PI*.5
	_bend(loop,[Vector3(0,-.82,0),Vector3(-.075,-.706,0),Vector3(-.164,-.483,0),Vector3(-.159,-.296,0),Vector3(-.035,-.08,0),Vector3(-.033,.05,0),Vector3(-.162,.3,0),Vector3(-.169,.471,0),Vector3(-.084,.692,0),Vector3(0,.81,0)],.03,.159,"9c896f",MATTE)
	_disc(wrap,Vector3(.25,0,.061),.087,.046,"6a4629")
	_disc(wrap,Vector3(.25,0,.091),.046,.029,BRASS)
	for part:Node3D in parts.values():
		part.position=part.position.rotated(Z,.34)
		part.rotate_z(.34)

func _lantern()->void:
	var base:=_part("灯座","铜圈扣着电池舱，边缘磨出了底色。")
	_turn(base,[0,-1.55,.626,-1.55,.737,-1.51,.78,-1.459,.78,-1.373,.713,-1.298,.677,-1.144,.646,-1.054,.58,-.996,0,-.996],_finish("345452",METAL))
	for h in [-1.472,-1.368]: _rim(base,.766,h,.031,"946139")
	_plate(base,-1.566,.473,.043,DARK)
	_plate(base,-.965,.671,.087,BRASS)
	_disc(base,Vector3(0,-1.21,.691),.119,.095,"bd8652")
	_disc(base,Vector3(0,-1.21,.751),.082,.058,"5e3027")
	_block(base,Vector3(0,-1.21,.788),Vector3(.026,.103,.016),"e0bd83")
	var shade:=_part("灯罩","弧形玻璃两端都嵌进了铜槽。")
	_turn(shade,[.416,-.925,.525,-.871,.596,-.733,.601,-.553,.561,-.367,.453,.285,.469,.358,.504,.403,.507,.454],_coat("e5dfbc",.12))
	var core:=_part("灯芯","透过玻璃能看见支架间绕着的细铜线。")
	_plate(core,-.873,.359,.138,DARK)
	for i in 5: _rim(core,.239,-.8+i*.045,.025,BRASS)
	_turn(core,[.172,-.66,.181,-.52,.282,-.32,.292,-.22,.273,-.131,.231,-.063,.173,-.02,.086,.01,0,.023],_coat("f8d690",.26))
	for s in [-1.,1.]: _rod(core,Vector3(.035*s,-.695,0),Vector3(.13*s,-.214,0),.012,TIN)
	var coil:=[]
	for i in 68: coil.append(Vector3(-.13+.26*i/67.,-.214+.021*sin(i*.725),.021*cos(i*.725)))
	_bend(core,coil,.006,.006,"e5973d")
	var hood:=_part("灯帽","顶上的散热孔围成一圈。")
	_turn(hood,[0,.427,.698,.427,.742,.46,.725,.504,.652,.545,.478,.626,.425,.724,.38,.754,.373,.957,.331,1.002,0,1.02],_finish("304b4b",METAL))
	_rim(hood,.732,.475,.022,BRASS)
	_rim(hood,.414,.739,.029,BRASS)
	_plate(hood,.981,.431,.058,"78502d")
	_plate(hood,1.03,.158,.094,DARK)
	for i in 20:
		var a:=TAU*i/20.
		_block(hood,Vector3(.378*sin(a),.86,.378*cos(a)),Vector3(.061,.137,.013),"161615",.027).rotation.y=a
	var guard:=_part("护架","两侧铁条从灯座一直绕到灯帽，护住了玻璃。")
	for s in [-1.,1.]:
		_bend(guard,[Vector3(.56*s,-1.21,0),Vector3(.772*s,-1.03,0),Vector3(.857*s,-.818,0),Vector3(.857*s,.343,0),Vector3(.78*s,.545,0),Vector3(.415*s,.713,0)],.067,.082,"4b6860")
		_disc(guard,Vector3(.853*s,.363,.084),.089,.068,BRASS)
		for front in [-1.,1.]:
			var rail:=[]
			for i in 23:
				var t:=PI*i/22.
				rail.append(Vector3(.855*s*cos(t),-.872+1.234*i/22.,.66*front*sin(t)))
			_bend(guard,rail,.014,.014,"9c7344")
	var strap:=_part("提手","油布提手上缠着两圈棉绳。")
	var arch:=[Vector3(-.853,.369,.078)]
	for i in 25:
		var t:=PI*i/24.
		arch.append(Vector3(-.949*cos(t),.798+.753*sin(t),.078))
	arch.append(Vector3(.853,.369,.078))
	_bend(strap,arch,.033,.071,"725735",CLOTH)
	for i in [-1.,1.]:
		_rod(strap,Vector3(.042*i,1.543,.078),Vector3(.084*i,1.543,.078),.089,PAPER,CLOTH)
