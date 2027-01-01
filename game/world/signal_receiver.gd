extends Node2D
## 下边按，货道上边响。锤帽上晃过的光和巡逻员回头看的位置相同。
const RACK=preload("res://art/west_lane/receivers.png")
const Post=preload("res://raid/signal_post.gd")
const Ways=preload("res://world/waymarks.gd")
const T=preload("res://ui/theme.gd")
const PARTS:={
	"crane":[Rect2(159,9,422,627),54.,Vector2(346,123),104.],
	"tunnel":[Rect2(735,89,650,531),40.,Vector2(1305,260),148.],
	"roofbar":[Rect2(1628,0,367,721),67.,Vector2(1912,310),102.]
}
var _key:=""
var _s
var _start:=-2.
var _animated:=false
var _level:=0

func bind(s)->void:
	var where:=Post.site(s)
	var key:String="" if not where else s.harbor.trail.at
	if _s!=s or key!=_key: _start=-2.
	_key=key
	_s=s if key!="" else null
	visible=not where.is_empty()
	if not visible: return
	_level=s.harbor.TrailRun.Layout.sections[key].box
	position=Vector2(where.x,765.-150.*_level)
	queue_redraw()

func strike()->void:
	if not visible or not _s: return
	_start=_s.run.elapsed_trip
	_animated=true
	queue_redraw()

func frame()->void:
	if not visible or not _animated: return
	_animated=_s.run.elapsed_trip-_start<1.05
	queue_redraw()

func _draw()->void:
	if not visible or _key=="": return
	var part:Array=PARTS[_key]
	var src:Rect2=part[0]
	var k:float=part[1]/src.size.y
	var at:=Vector2(0.,-float(part[3]))
	var box:=Rect2(at-src.size*k*.5,src.size*k)
	if _key=="tunnel":
		Ways._bar(self,Vector2(16,-171),at+Vector2(16,0),6.)
	elif _key=="roofbar":
		Ways._bar(self,Vector2.ZERO,at-Vector2(0,12),11.)
		Ways._bar(self,Vector2(-11,-2),Vector2(11,-2),6.)
	else: Ways._bar(self,at+Vector2(0,48),at,7.)
	var time:float=_s.run.elapsed_trip-_start
	var strength:=clampf(1.-time/.93,0.,1.)
	var d:=Vector2(0.,0.) if T.reduced else Vector2(strength*1.2*sin(time*46.),0.)
	draw_texture_rect_region(RACK,Rect2(box.position+Vector2(2,2),box.size),src,Color("07080c9a"))
	draw_texture_rect_region(RACK,Rect2(box.position+d,box.size),src,Color("d1ccbe"))
	if strength==0.: return
	var lamp:Vector2=box.position+d+(part[2]-src.position)*k
	Ways._glow(self,lamp,Vector2(82,62),Color(1.,.58,.15,.51*strength))
	Ways._glow(self,lamp,Vector2(17,19),Color(1.,.87,.57,.98*strength))
	Ways._glow(self,Vector2.ZERO,Vector2(101,14),Color(1.,.66,.36,.2*strength))
