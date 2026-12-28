extends "res://world/item_models.gd"
## 北汐罗盘。正面朝 +Z，北指 +Y。磁针和磷光只存在于本次检视。
const Dial=preload("res://world/harbor_compass.gdshader")
const GOLD:="f9c676"
const AMBER:="bc773b"
const OXIDE:="5a361f"
const INK:="0a2330"
static var _chart:ImageTexture
var _needle:Node3D
var _scale_ink:ShaderMaterial

func build(_item:Dictionary) -> void:
	for child in get_children(): child.free()
	parts.clear()
	notes.clear()
	_finishes.clear()
	_housing(_part("盘壳","黄铜壳沿上有两圈细槽，常握的地方已经磨亮了。"))
	_bow(_part("挂环","绳子早没了，铜环上还留着一道浅浅的勒痕。"))
	_face(_part("星盘","深蓝釉上嵌着星图，星点间连着细细的金线。"))
	_scale_ring(_part("刻度圈","每隔十度，刻槽里就填了一道海蓝色的夜光漆。"))
	_needle=_part("磁针","红漆只涂了北端。针轴上压着一粒暗红的宝石。")
	_blade()
	animate(0.,false)

func animate(time:float,reduced:bool) -> void:
	if not _needle: return
	var t:=maxf(0.,time)
	_needle.rotation.z=0. if reduced or t>=3.6 else -.74*exp(-1.82*t)*(cos(8.4*t)+.217*sin(8.4*t))
	_scale_ink.set_shader_parameter("elapsed",3. if reduced else minf(t,3.))

func _lathe(p:Node3D,profile:Array,material:Material,teeth:=0,depth:=0.) -> MeshInstance3D:
	var lathe:=_turn(p,profile,material,teeth,depth)
	lathe.rotation.x=PI*.5
	return lathe

func _bead(p:Node3D,r:float,z:float,w:float,tint:String) -> MeshInstance3D:
	var ring:=_rim(p,r,z,w,tint)
	ring.rotation.x=PI*.5
	return ring

func _housing(p:Node3D) -> void:
	_lathe(p,[0.,-.221, .98,-.221, 1.10,-.217, 1.176,-.19, 1.203,-.14,
		1.203,.115, 1.14,.136, 1.067,.108, 1.066,-.025, 0.,-.025],_finish(AMBER,METAL))
	_lathe(p,[1.173,-.136,1.208,-.127,1.226,-.112,1.226,-.087,1.203,-.075,
		1.203,.062,1.24,.073,1.24,.111,1.178,.131],_finish(OXIDE,METAL))
	_lathe(p,[1.196,-.065,1.232,-.046,1.232,.04,1.202,.057],_finish("dba95f",METAL),112,.012)
	_bead(p,1.19,-.157,.023,GOLD)
	_bead(p,1.203,-.075,.009,"f7d797")
	_bead(p,1.207,.063,.008,"ead599")
	_lathe(p,[1.19,.085,1.239,.103,1.242,.148,1.226,.177,1.205,.189,
		1.123,.189,1.09,.176,1.068,.144,1.068,.109],_finish("d89e52",METAL))
	_bead(p,1.216,.176,.014,GOLD)
	_bead(p,1.189,.189,.005,OXIDE)
	_bead(p,1.145,.189,.005,OXIDE)
	_bead(p,1.119,.184,.011,"ffdd91")
	_bead(p,1.078,.145,.012,INK)
	for i in 8:
		var a:float=TAU*(i+.5)/8.
		var pin:=_pivot(p,Vector3(sin(a)*1.166,cos(a)*1.166,.19))
		_disc(pin,Vector3.ZERO,.041,.007,OXIDE)
		_disc(pin,Z*.004,.032,.014,"f1be76")
		var cut:=_block(pin,Z*.011,Vector3(.049,.008,.002),"39251e",.003)
		cut.rotation.z=.6+i*1.68
	var back:=_pivot(p,-Z*.219)
	back.rotation.y=PI
	_disc(back,Vector3.ZERO,1.05,.019,"91592d")
	_disc(back,Z*.012,.989,.02,"103544",ENAMEL)
	for r in [.95,.9,.81]: _bead(back,r,.022,.009,GOLD)
	for i in 32:
		var a:=TAU*i/32.
		var engraved:=_block(back,Vector3(sin(a)*.858,cos(a)*.858,.024),Vector3(.024,.043,.005),GOLD,.004,METAL)
		engraved.rotation.z=-a+.21
	_bead(back,.125,.043,.029,GOLD).position.y=.50
	_block(back,Z*.045-Y*.078,Vector3(.082,.953,.039),GOLD,.027,METAL)
	_block(back,Z*.044+Y*.249,Vector3(.70,.07,.036),GOLD,.033,METAL)
	for side in [-1.,1.]:
		var curve:=[Vector3(-side*.016,-.533,.045),Vector3(side*.18,-.496,.045),Vector3(side*.33,-.416,.045),Vector3(side*.464,-.207,.045)]
		_bend(back,curve,.047,.022,GOLD)
		_bend(back,[Vector3(.29*side,-.27,.045),Vector3(.491*side,-.169,.045),Vector3(.552*side,-.344,.045)],.036,.02,GOLD)
		_disc(back,Vector3(side*.336,.25,.04),.055,.044,AMBER)
	# 玻璃的实体曲面保留反射，射线可穿过玻璃点到下方的实物。
	_lathe(p,[1.077,.131,1.035,.152,.968,.173,.78,.193,.53,.21,.24,.219,0.,.221],_coat("639db0",.032))

func _bow(p:Node3D) -> void:
	_bead(p,.201,0.,.035,"e7b565").position.y=1.55
	_bead(p,.201,.017,.014,"ffe49f").position.y=1.55
	_turn(p,[.0,1.194,.148,1.194,.158,1.23,.139,1.264,.094,1.276,
		.08,1.32,.093,1.375,.112,1.393,.095,1.41,0.,1.41],_finish(AMBER,METAL))
	_turn(p,[.071,1.273,.116,1.282,.116,1.345,.076,1.36],_finish(GOLD,METAL),28,.0065)
	_rim(p,.128,1.25,.015,GOLD)
	_rim(p,.096,1.37,.012,"ffe4a1")

func _dial_material(scale_ring:bool) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Dial
	m.set_shader_parameter("grain",_patina)
	m.set_shader_parameter("graduated",scale_ring)
	if not scale_ring:
		if not _chart: _chart=_star_chart()
		m.set_shader_parameter("chart",_chart)
	return m

func _face(p:Node3D) -> void:
	var enamel:=_disc(p,Z*.011,1.071,.056,INK)
	enamel.material_override=_dial_material(false)
	_bead(p,.247,.049,.008,"e4a755")
	_bead(p,.221,.049,.005,"ffdd91")
	for i in 16:
		var ray:=_pivot(p,Z*(.05 if i%2 else .063))
		ray.rotation.z=TAU*i/16.
		var span:=.67 if i%4==0 else (.565 if i%2==0 else .397)
		var width:=.105 if i%4==0 else (.084 if i%2==0 else .062)
		_facet(ray,span,width,"ffe8ae" if i%2==0 else "e7af63","a56432" if i%2==0 else "7f522c",.022)

func _scale_ring(p:Node3D) -> void:
	_scale_ink=_dial_material(true)
	_lathe(p,[1.068,.037,1.068,.088,1.041,.088,.881,.056,.878,.035],_scale_ink)
	_bead(p,1.052,.086,.014,GOLD)
	_bead(p,.881,.052,.01,"edb764")

func _facet(p:Node3D,span:float,w:float,light:String,dark:String,h:float) -> void:
	# 两侧磨面在轴心上方会合。以不同法线迎光，转到侧面仍能看见厚度。
	var a:=Vector3(.0,.028,0.)
	var b:=Vector3(.0,span,0.)
	var peak:=Vector3(0.,span*.285,h)
	for side in [-1.,1.]:
		var edge:=Vector3(side*w,span*.285,0.)
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in [[a,peak,edge],[peak,b,edge],[a,edge,b]]:
			if side<0.: tri.reverse()
			var n:Vector3=(tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
			for v in tri:
				st.set_normal(n)
				st.add_vertex(v)
		_shape(p,Vector3.ZERO,st.commit(),light if side<0. else dark,ENAMEL)

func _blade() -> void:
	var shaft:=_pivot(_needle,Z*.115)
	_facet(shaft,.724,.108,"ff5741","d31614",.033)
	var tail:=_pivot(shaft,Vector3.ZERO)
	tail.rotation.z=PI
	_facet(tail,.657,.078,"faf5d3","87b6b9",.027)
	_lathe(_needle,[0.,.068,.09,.07,.1,.103,.114,.145,.103,.162,.086,.17,.08,.174,0.,.174],_finish(GOLD,METAL))
	_bead(_needle,.077,.172,.012,OXIDE)
	_bead(_needle,.056,.176,.007,"ffde89")
	_lathe(_needle,[.05,.169,.052,.18,.037,.194,.015,.198,0.,.198],_finish("b51426",ENAMEL))

func _star_chart() -> ImageTexture:
	var art:='<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="1536" viewBox="-1080 -1080 2160 2160">'
	art+='<defs><radialGradient id="sea"><stop stop-color="#24677c"/><stop offset=".45" stop-color="#134464"/><stop offset="1" stop-color="#040f28"/></radialGradient></defs>'
	art+='<circle r="1080" fill="url(#sea)"/>'
	for i in 12:
		art+='<g transform="rotate(%d)" fill="none" stroke="#578292" stroke-width="2">'%(i*30)
		art+='<path d="M0 -690V-216 M-312 -610 Q180 -460 -110 -220"/></g>'
	for r in [305,430,555,691,707,861]:
		art+='<circle r="%d" fill="none" stroke="%s" stroke-width="%d"/>'%[r,"#e7c581" if r>680 else "#5b8b9d",5 if r>680 else 3]
	var rng:=RandomNumberGenerator.new()
	rng.seed=1387
	for i in 156:
		var pos:=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(262.,675.)
		art+='<circle cx="%d" cy="%d" r="%d" fill="#a9d8df"/>'%[pos.x,pos.y,rng.randi_range(2,6)]
	for i in 4:
		art+='<g transform="rotate(%d)">'%(90*i)
		var path:=""
		var stars:=""
		for j in 7:
			var pos:=Vector2.from_angle(-1.29+j*.164)*rng.randf_range(426.,648.)
			path+=("M" if j==0 else "L")+"%d %d "%[pos.x,pos.y]
			stars+='<path transform="translate(%d %d)" d="M0 -24L5 -5 20 0 5 5 0 24 -5 5 -20 0 -5 -5Z" fill="#ffe6a8"/>'%[pos.x,pos.y]
			stars+='<circle cx="%d" cy="%d" r="9" fill="#fff6d6"/>'%[pos.x,pos.y]
		art+='<path d="'+path+'" fill="none" stroke="#dfb575" stroke-width="4"/>'+stars+'</g>'
	art+='<g fill="#ffe1a0">'
	art+='<path transform="translate(0 -784)" d="M-52 51h35v-7h-13v-73l67 82h9v-96h12v-7H21v7h13v61l-54-66h-32v7h11v87h-11z"/>'
	art+='<path transform="translate(783 0)" d="M-42 -50H40v23h-6l-7-14H-11v35H9l4-10h6v32h-6l-4-12H-11v37h40l8-18h6v27h-85v-7h11v-86h-11z"/>'
	art+='<path transform="translate(0 783)" d="M26-46l7-6v29h-7q-6-19-25-19q-25 0-20 16c3 18 57 17 57 49C38 48 4 61-26 47l-7 6v-32h6q9 24 31 22q19-1 16-17C16 10-37 8-37-24q3-39 63-22z"/>'
	art+='<path transform="translate(-783 0)" d="M-66-50h42v7h-10l18 63L1-50h10l20 69 15-62h-11v-7h32v7H57L30 53h-9L1-12-18 53h-9L-56-43h-10z"/>'
	for i in 32:
		if i%8==0: continue
		var k:=25 if i%4==0 else (14 if i%2==0 else 7)
		art+='<path transform="rotate(%s) translate(0 -782) scale(%d)" d="M0-2L1 0 0 2-1 0Z"/>'%[i*11.25,k]
	art+='</g></svg>'
	var img:=Image.new()
	if img.load_svg_from_string(art)!=OK: return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
