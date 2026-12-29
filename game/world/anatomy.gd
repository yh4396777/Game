extends RefCounted
## Single-surface head meshes baked by Blender. Pigment, cloth and the two
## bendable hands share the same rain, lamps and fill as the animation rig.
const KEEPER=preload("res://art/anatomy/lei.res")
const BASE_HEAD=preload("res://art/anatomy/vic.res")
const LEFT=preload("res://art/anatomy/left.res")
const RIGHT=preload("res://art/anatomy/right.res")
const Visitors=preload("res://world/visitor_profiles.gd")

# Face, height in cm, shoulder/hip width ratio, beard, grey, sun, feminine.
# Only stable casting keys enter this collection, never order/visit numbers.
const CAST:={
	"first":[preload("res://art/anatomy/first.res"),176,1.00,.38,.06,.12,0.],
	"tao":[preload("res://art/anatomy/tao.res"),164,.97,.46,.63,.15,0.],
	"vendor":[preload("res://art/anatomy/vendor.res"),171,1.12,.68,.20,.17,0.],
	"porter":[preload("res://art/anatomy/porter.res"),181,1.06,.43,.19,.24,0.],
	"john":[preload("res://art/anatomy/john.res"),178,1.02,.35,.94,.02,0.],
	"bar":[preload("res://art/anatomy/bar.res"),165,1.02,.0,.08,.05,1.],
	"office":[preload("res://art/anatomy/office.res"),177,.94,.15,.04,.03,0.],
	"broker":[preload("res://art/anatomy/broker.res"),184,.91,.39,.14,.21,0.],
	"engineer":[preload("res://art/anatomy/engineer.res"),166,1.06,.1,.87,.1,0.],
	"collector":[preload("res://art/anatomy/collector.res"),159,.95,.0,.91,.01,1.],
	"dockworker":[preload("res://art/anatomy/dockworker.res"),173,.98,.58,.08,.21,0.],
	"notice":[preload("res://art/anatomy/notice.res"),164,1.00,.0,.1,.04,1.],
	"cen":[preload("res://art/anatomy/cen.res"),167,.95,.0,.03,.13,1.],
	"liang":[preload("res://art/anatomy/liang.res"),168,1.04,.45,.52,.23,0.],
	"lan":[preload("res://art/anatomy/lan.res"),163,.94,.0,.04,.0,1.],
	"steward":[preload("res://art/anatomy/steward.res"),171,.91,.27,.89,.16,0.],
	"baker":[preload("res://art/anatomy/baker.res"),162,1.14,.0,.13,.07,1.],
	"tailor":[preload("res://art/anatomy/tailor.res"),161,.95,.0,.44,.03,1.],
	"clerk":[preload("res://art/anatomy/clerk.res"),175,.94,.16,.02,.12,0.],
	"keeper":[preload("res://art/anatomy/keeper.res"),169,1.17,.22,.39,.18,0.],
	"family":[preload("res://art/anatomy/family.res"),160,.97,.0,.16,.12,1.],
	"dealer":[preload("res://art/anatomy/dealer.res"),167,.9,.43,.81,.20,0.],
	"patrol1":[preload("res://art/anatomy/patrol1.res"),182,1.09,.27,.08,.12,0.],
	"patrol2":[preload("res://art/anatomy/patrol2.res"),170,.97,.0,.07,.07,1.],
	"xiaoman":[preload("res://art/anatomy/xiaoman.res"),157,.90,.0,.0,.01,1.],
	"announcer":[preload("res://art/anatomy/announcer.res"),179,.94,.34,.16,.05,0.],
	"buyer":[preload("res://art/anatomy/buyer.res"),171,.97,.12,.05,.06,0.],
	"rain":[preload("res://art/anatomy/rain.res"),177,1.03,.52,.19,.13,0.]
}

static func bind(m,parent:Node3D,id:String,mesh:Mesh) -> void:
	var obj:=MeshInstance3D.new()
	obj.name=id
	obj.mesh=mesh
	obj.material_override=m.complexion
	parent.add_child(obj)

static func guest(m,look:String) -> void:
	var key:String=look if CAST.has(look) else m.role
	if key=="patrol": key="patrol1" if look.hash()%2 else "patrol2"
	if look=="rain_return": key="rain"
	Visitors.clear_hair(m)
	var data:Array=Visitors.fit(m,look,CAST) if Visitors.PORTRAITS.has(look) else CAST[key]
	if look=="dockworker" and (m.guest_name in ["dockworker","dockreturn"] or m.guest_name.begins_with("pickup")):
		# 码头老工人保留出工和取货时的旧模，鬓角、下巴与晒痕跟片头的年轻人有别。
		data=[data[0],data[1],data[2],.78,.61,.24,0.]
	var part:MeshInstance3D=m.head.get_node("Skull")
	part.mesh=data[0]
	m.complexion.set_shader_parameter("features",Vector4(data[3],data[4],data[5],data[6]))
	var build:Vector3=m.Cast.BUILD.get(look,Vector3.ONE)
	var stature:float=float(data[1])/171.
	var width:float=lerpf(stature,float(data[2]),.53)
	# The origin stays at the sole, preventing tall performers from sinking
	# into the boards. The collar follows the torso, the head scales separately.
	m.root.scale=Vector3(width,stature,width)*m.UNIT
	m.spine.scale=build
	m.head.scale=Vector3(1./width,.94/stature,1./width)/build*lerpf(1.,stature,.29)
