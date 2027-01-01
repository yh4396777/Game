extends RefCounted
## 一份料样，只读补货单这一次的柜存报价。纸上的淡印是未凑齐的料。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Chalk=preload("res://ui/charcoal.gd")
const Catalog=preload("res://shop/facility_catalog.gd")

var kind:String
var used:int
var available:int
var missing:int
var art:Rect2
var caption:Label
var shortage:Label
var reading:Label
var _area:Rect2
var _title:String
var _across:bool
var _side:int
var _warning:Color

func _init(slip,key:String,area:Rect2,count:int)->void:
	kind=key
	_area=area
	_title=Catalog.material_name(slip._panel.s.inv,key)
	_across=count<=2
	_warning=T.print_ink(T.Ink.WARNING)
	var ink:=T.print_ink()
	var text_h:=T.px(28)
	var y:=roundi(area.position.y)
	var x:=roundi(area.position.x)
	var w:=roundi(area.size.x)
	var bottom:=roundi(area.end.y)-text_h
	if _across:
		_side=mini(roundi(area.size.y)-18,T.px(78))
		var start:=x+_side+18
		var mid:=roundi(area.get_center().y)
		caption=slip._label("",start,mid-text_h,w-_side-24,text_h,18,ink)
		shortage=slip._label("",start,mid,w-_side-24,text_h,18,_warning)
	else:
		_side=bottom-y-10
		caption=slip._label("",x,bottom,w,text_h,18,ink,HORIZONTAL_ALIGNMENT_CENTER)
		shortage=slip._label("",x,y,T.px(48),text_h,18,_warning,HORIZONTAL_ALIGNMENT_CENTER)
	reading=slip._label("",x,y,w,text_h,18,T.print_ink(T.Ink.INFO),HORIZONTAL_ALIGNMENT_CENTER)

func reset()->void:
	caption.text=""
	shortage.text=""
	reading.text=""
	caption.accessibility_description=""

func quote(quantity:int,usable:int)->String:
	used=quantity
	available=usable
	missing=maxi(0,used-available)
	caption.text="%s ×%d"%[_title,used]
	shortage.text="缺 %d"%missing if missing else ""
	reading.text=""
	var mid:=_area.get_center()
	var spot:=Vector2(_area.position.x,mid.y-_side*.5)
	var reach:=Rect2(_area.position,Vector2(_side,_area.size.y))
	if _across:
		caption.position.y=roundf(mid.y-caption.size.y*(1. if missing else .5))
	else:
		# 四种料挤在同一行时只给缺口让位，名称、用量与字级都不变。
		var extra:=shortage.size.x+6. if missing else 0.
		spot=Vector2(mid.x-(_side+extra)*.5,_area.position.y+2.)
		shortage.position=Vector2(spot.x+_side+6.,spot.y+(_side-shortage.size.y)*.5).round()
		reach=Rect2(_area.position,Vector2(_area.size.x-extra,_side))
	art=Rect2(spot.round(),Vector2.ONE*_side)
	reading.size.x=maxf(reach.size.x,T.px(66))
	reading.position=(art.get_center()-reading.size*.5).round()
	var words:="%s需 %d，可用 %d"%[_title,used,available]
	if missing: words+="，缺 %d"%missing
	caption.accessibility_description=words
	return words

func inspect(at:Vector2)->bool:
	var look:=caption.text!="" and art.grow(4.).has_point(at)
	if look==(reading.text!=""): return false
	reading.text="可用 %d"%available if look else ""
	return true

func paint(c:CanvasItem)->void:
	if caption.text=="": return
	var tint:=Color.WHITE
	if missing: tint=Color(.91,.92,.94,.64 if T.deep else .51)
	if reading.text!="": tint=Color(.16,.16,.16,.12)
	Icons.stock(c,kind,art,tint)
	if missing:
		var r:=shortage.get_rect()
		var start:=Vector2(r.position.x,r.end.y-2.)
		if not _across: start.x+=5.
		Chalk.line(c,start,start+Vector2(T.px(37),-1.),Color(_warning,.68),1.4)
