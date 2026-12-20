extends RefCounted

const DOORS=preload("res://art/harbor_props.png")
const SIGNS=preload("res://art/harbor_signs.png")
const FITTINGS=preload("res://art/harbor_fittings.png")
# 店招保留原画中的字、支架、灯管和电线。厂区和拆解场只有旧铭牌。
const PLAQUES:={
	"apartment":Rect2(5,10,500,324),"ferry":Rect2(511,86,506,250),"depot":Rect2(1037,65,498,250),
	"factory":Rect2(6,761,497,236),"office":Rect2(513,356,527,302),"subway":Rect2(1050,374,486,283),
	"scrapyard":Rect2(514,754,507,241),"fringe":Rect2(510,682,515,326),"club":Rect2(1035,705,500,297)
}

static func fixture(c:CanvasItem,site:String,center:Vector2,width:float,light:float) -> void:
	var art:=FITTINGS if site in ["factory","scrapyard"] else SIGNS
	var uv:Rect2=PLAQUES[site]
	var size:=Vector2(width,width*uv.size.y/uv.size.x)
	var r:=Rect2(center-size*.5,size)
	c.draw_texture_rect_region(art,Rect2(r.position+Vector2(1,3),r.size),uv,Color("050b109c"))
	c.draw_texture_rect_region(art,r,uv,Color("798891").lerp(Color("e4dfd5"),light))

static func paint(c:CanvasItem,s) -> void:
	var gates:Dictionary=s.harbor.Passages.gates(s)
	for gate:Dictionary in gates.values():
		var foot:=Vector2(gate.pos[0],765.-gate.pos[1]*150.)
		# 通道按门闩状态区分。目的地只在玩家靠近或查地图时出现。
		var uv:=Rect2(928,810,239,440) if gate.open else (
			Rect2(512,5,230,410) if gate.usable else Rect2(907,3,278,414))
		var size:=Vector2(111.*uv.size.x/uv.size.y,111.)
		var frame:=Rect2(foot-Vector2(size.x*.5,size.y),size)
		c.draw_texture_rect_region(DOORS,frame.grow(3.),uv,Color("040709b3"))
		c.draw_texture_rect_region(DOORS,frame,uv,Color("c6c9c6") if gate.usable else Color("74777b"))

static func guide(m,gate:String) -> void:
	if gate=="" or not m.places.has(gate) or m.stair: return
	var target:Vector2=m.stage.to_global(m.pin(gate)-Vector2(0,87))
	var viewport:=Rect2(72.,100.,1456.,678.)
	var point:=target.clamp(viewport.position,viewport.end)
	var angle:=Vector2.DOWN.angle_to(target-point) if point!=target else 0.
	var pennant:=PackedVector2Array([Vector2(-9,-6),Vector2(0,-2),Vector2(9,-6),Vector2(0,7)])
	m.marks.draw_set_transform(m.stage.to_local(point),angle,Vector2.ONE/m.stage.scale.x)
	m.marks.draw_colored_polygon(pennant,Color("dc7447"))
	m.marks.draw_polyline(pennant,Color("ffdc9c"),1.25,true)
	m.marks.draw_set_transform(Vector2.ZERO,0.)
