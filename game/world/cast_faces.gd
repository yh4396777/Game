extends RefCounted
## Shared identity for a painted portrait and its 3D head. A returning
## storyteller must keep the same face when their visit id changes.
const PAINT=preload("res://art/regulars.png")
# Bodies share an articulated skeleton. GuestTailor bakes separate coat,
# hem and cranium volumes, reused only on the same character's return.
# Depth, torso length, shoulder breadth. Counter-scale adjustments
# stop at the neck, so a wide overcoat doesn't widen the wearer's face.
const BUILD := {
	"milo":Vector3(.91,1.02,.96), "patient":Vector3(.88,1.01,.91),
	"suqiu":Vector3(1.02,.99,1.05), "daughter":Vector3(.93,.98,.90),
	"andre":Vector3(1.01,1.03,1.04), "tape_dealer":Vector3(1.07,.96,1.03),
	"aunt_lan":Vector3(.98,.95,.91), "coffee_rush":Vector3(.97,1.,.98),
	"porter":Vector3(1.09,.99,1.08), "john":Vector3(1.05,.97,1.04),
	"bar":Vector3(1.04,.97,.96), "office":Vector3(.93,1.03,.95),
	"broker":Vector3(.95,1.06,1.02), "engineer":Vector3(1.01,.94,.96),
	"collector":Vector3(.98,.94,.91), "dockworker":Vector3(.91,1.02,.96),
	"notice":Vector3(.94,1.,.92), "cen":Vector3(.91,.98,.93),
	"baker":Vector3(1.08,.97,1.01), "tailor":Vector3(.95,.95,.93),
	"clerk":Vector3(.93,1.04,.98), "keeper":Vector3(1.1,1.03,1.08),
	"liang":Vector3(1.04,.99,1.06), "lan":Vector3(.91,.95,.92),
	"family":Vector3(.95,.95,.91), "steward":Vector3(.97,1.02,.97),
	"dealer":Vector3(.92,.95,.94), "patrol1":Vector3(1.01,1.,1.035),
	"patrol2":Vector3(.94,1.,.94),
	"xiaoman":Vector3(.94,.97,.90),"announcer":Vector3(.98,1.03,.96)
}
const CUTS = preload("res://art/cuts.png")
const CLOTHES := {
	"milo":[3,.73,-.015], "patient":[0,.73,-.035],
	"suqiu":[6,1.08,.018], "daughter":[5,.81,-.025],
	"andre":[5,.84,.02], "tape_dealer":[8,.71,.067],
	"aunt_lan":[8,.94,-.015], "coffee_rush":[8,1.08,.045],
	"porter":[0,.89,.06], "liang":[0,.83,.09], "dockworker":[0,.68,-.02],
	"office":[1,1.13,-.08], "steward":[1,.85,.00], "keeper":[1,1.08,.08],
	"john":[2,.90,.09], "family":[2,.88,.01], "broker":[3,.96,-.07],
	"bar":[4,1.02,.03], "baker":[4,1.26,.07], "engineer":[5,.64,.06],
	"lan":[5,.77,-.01], "clerk":[6,1.26,-.03], "notice":[6,1.02,-.06],
	"collector":[7,1.24,-.02], "tailor":[7,1.06,-.06],
	"tao":[8,.84,.02], "cen":[8,.98,-.09], "dealer":[8,.79,.09],
	"vendor":[4,.82,.12],
	"xiaoman":[4,1.13,-.085],"announcer":[7,.93,.06]
}

static func dress(material:ShaderMaterial,id:String,role:String) -> void:
	var data:Array=CLOTHES.get(id,[6,1.01,.05] if role=="patrol" else [3,.92,.0])
	var cell:int=data[0]
	material.set_shader_parameter("cuts",CUTS)
	material.set_shader_parameter("pattern",Vector4(cell%3,cell/3,data[1],data[2]))

const EXTRA=preload("res://art/neighbours.png")
const LOCAL := {"family":0,"dealer":1,"patrol1":2,"patrol2":3}
const CELLS := {
	"john":0, "bar":1, "office":2, "broker":3, "engineer":4, "collector":5,
	"dockworker":6, "dockreturn":6, "notice":7, "cen":8, "liang":9, "lan":10,
	"steward":11, "baker":12, "tailor":13, "clerk":14, "keeper":15,
	"xiaoman":8, "announcer":2
}
# Fraction of the source study occupied by the head above the collar.
const CHINS := [.90,.88,.92,.92,.93,.86,.90,.92,.88,.91,.86,.89,.91,.90,.91,.87]
# Near eye, base of the nose, lip line and underside of the jaw. Measurements
# use the uncropped study, in the same order as CELLS, then LOCAL.
const LEVELS := [
	Vector4(.344,.517,.625,.834), Vector4(.371,.55,.672,.849),
	Vector4(.397,.60,.717,.901), Vector4(.365,.585,.718,.901),
	Vector4(.343,.531,.651,.871), Vector4(.357,.537,.652,.853),
	Vector4(.370,.568,.684,.873), Vector4(.388,.574,.712,.890),
	Vector4(.369,.551,.669,.865), Vector4(.321,.516,.666,.868),
	Vector4(.361,.553,.669,.859), Vector4(.295,.483,.616,.860),
	Vector4(.345,.533,.643,.858), Vector4(.367,.568,.678,.864),
	Vector4(.356,.546,.655,.851), Vector4(.341,.538,.657,.864),
	Vector4(.418,.606,.718,.890), Vector4(.359,.553,.682,.866),
	Vector4(.339,.542,.669,.906), Vector4(.397,.583,.721,.918)
]
# Nose projection and chin projection are measured in the tailor's pattern.
# Cheek and lower jaw widths are relative to the shared skull.
const PROFILE := {
	"john":Vector4(2.,2.5,-.03,.06),"bar":Vector4(-1.,.5,.085,-.05),
	"office":Vector4(.9,1.2,-.06,-.18),"broker":Vector4(2.3,2.,-.08,-.07),
	"engineer":Vector4(1.9,.8,.03,.14),"collector":Vector4(-.5,.15,.04,-.15),
	"dockworker":Vector4(1.5,1.,-.073,-.1),"notice":Vector4(-.4,.0,.0,-.19),
	"cen":Vector4(-1.2,-.5,-.02,-.22),"liang":Vector4(1.6,1.4,.025,.02),
	"lan":Vector4(-1.,-.6,.045,-.18),"steward":Vector4(1.5,.75,-.04,-.1),
	"baker":Vector4(-.9,.2,.13,.08),"tailor":Vector4(-.6,.2,.035,-.08),
	"clerk":Vector4(.4,1.,-.06,-.12),"keeper":Vector4(-1.,1.2,.1,.18),
	"family":Vector4(-1.,-.3,.025,-.12),"dealer":Vector4(2.,1.5,-.03,.025),
	"patrol1":Vector4(.65,1.6,.1,.16),"patrol2":Vector4(-.5,.3,.0,-.09),
	"tao":Vector4(1.8,1.4,-.02,-.1),"vendor":Vector4(.25,1.2,.07,.12),
	"xiaoman":Vector4(.1,-.18,.057,-.08),"announcer":Vector4(1.7,1.9,.038,.03)
}

static func crop(id:String) -> Rect2:
	var idx:int=CELLS[id]
	var extent:=PAINT.get_size()/4.
	return Rect2(Vector2(idx%4,idx>>2)*extent,extent).grow(-3.)

static func key(g:Dictionary) -> String:
	return preload("res://core/cast.gd").face_for(g)

static func bind_head(actor,role:String,id:String) -> void:
	# 眼线和下颌的校准取自同一张底稿。近景的发型、脸形和工装由各人单独绑定。
	id=preload("res://world/visitor_profiles.gd").PORTRAITS.get(id,id)
	var face: ShaderMaterial=actor.complexion
	var paint:Texture2D=PAINT
	var tile:Rect2
	var height:float
	var original: Rect2=preload("res://world/guest_tailor.gd").FACES[role]
	var key:=id
	var levels:Vector4
	var atlas:=Vector2(1774,887)
	face.set_shader_parameter("face_bounds",Vector4(original.position.x,original.position.y,original.size.x,original.size.y)/Vector4(atlas.x,atlas.y,atlas.x,atlas.y))
	if (role=="patrol" and id!="announcer") or LOCAL.has(id):
		paint=EXTRA
		var idx:int=LOCAL.get(id,2 if id.hash()%2 else 3)
		var size:=paint.get_size()*.5
		tile=Rect2(Vector2(idx%2,idx>>1)*size,size).grow(-5.)
		height=[.91,.91,.91,.93][idx]
		key="patrol"+str(idx-1) if idx>=2 else id
		levels=LEVELS[16+idx]
	elif CELLS.has(id):
		tile=crop(id).grow(-3.)
		height=CHINS[CELLS[id]]
		levels=LEVELS[CELLS[id]]
	else:
		face.set_shader_parameter("face_levels",Vector4(.47,.685,.81,.977))
		face.set_shader_parameter("head_shape",PROFILE.get(role,Vector4(.6,1.,0.,.01)))
		face.set_shader_parameter("portrait",Vector4(0.,0.,1.,1.))
		face.set_shader_parameter("canvas",preload("res://art/portraits.png"))
		return
	var source_height:float=paint.get_height()*(.5 if paint==EXTRA else .25)
	var inset:=.5*(source_height-tile.size.y)+1.
	levels=(levels*source_height-Vector4.ONE*inset)/(height*tile.size.y)
	face.set_shader_parameter("face_levels",levels)
	face.set_shader_parameter("head_shape",PROFILE.get(key,Vector4.ZERO))
	var w:float=tile.size.x*.955
	var ratio:=Vector2(-w,tile.size.y*height)/original.size
	var offset:Vector2=(tile.position+Vector2(w,1.)-original.position*ratio)/paint.get_size()
	ratio*=Vector2(1774,887)/paint.get_size()
	face.set_shader_parameter("canvas",paint)
	face.set_shader_parameter("portrait",Vector4(offset.x,offset.y,ratio.x,ratio.y))
