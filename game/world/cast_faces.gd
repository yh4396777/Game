extends RefCounted
## Shared identity for a painted portrait and its 3D head. A returning
## storyteller must keep the same face when their visit id changes.
const PAINT=preload("res://art/regulars.png")
const CELLS := {
	"john":0, "bar":1, "office":2, "broker":3, "engineer":4, "collector":5,
	"dockworker":6, "dockreturn":6, "notice":7, "cen":8, "liang":9, "lan":10,
	"steward":11, "baker":12, "tailor":13, "clerk":14, "keeper":15
}
# Fraction of the source study occupied by the head above the collar.
const CHINS := [.90,.88,.92,.92,.93,.86,.90,.92,.88,.91,.86,.89,.91,.90,.91,.87]

static func crop(id:String) -> Rect2:
	var idx:int=CELLS[id]
	var extent:=PAINT.get_size()/4.
	return Rect2(Vector2(idx%4,idx>>2)*extent,extent).grow(-3.)

static func key(g:Dictionary) -> String:
	var id:String=g.get("id","")
	if not g.has("pickup"): return "dockworker" if id=="dockreturn" else id
	var people:Dictionary=preload("res://shop/trade.gd")._guests()
	if g.pickup=="tao" or g.name==people.tao.name: return "tao"
	for code in people.regulars:
		if g.name==people.regulars[code].name: return code
	for b in people.buyers:
		if g.name==b.name: return b.id
	return id

static func bind_head(actor,role:String,id:String) -> void:
	var face: ShaderMaterial=actor.complexion
	if role not in ["buyer","vendor"] or not CELLS.has(id):
		face.set_shader_parameter("portrait",Vector4(0.,0.,1.,1.))
		face.set_shader_parameter("canvas",preload("res://art/keeper_face.png") if role=="patrol" else preload("res://art/portraits.png"))
		return
	var original: Rect2=preload("res://world/guest_tailor.gd").FACES[role]
	var tile:=crop(id).grow(-3.)
	# Keep the shared mesh UVs. Rebase only this material instance.
	var w:float=tile.size.x*.955
	var ratio:=Vector2(-w,tile.size.y*CHINS[CELLS[id]])/original.size
	var offset:Vector2=(tile.position+Vector2(w,1.)-original.position*ratio)/PAINT.get_size()
	ratio*=Vector2(1774,887)/PAINT.get_size()
	face.set_shader_parameter("canvas",PAINT)
	face.set_shader_parameter("portrait",Vector4(offset.x,offset.y,ratio.x,ratio.y))
