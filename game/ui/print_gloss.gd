extends Control
## 原件上的一行字。译文不盖住所指的字，也不接管鼠标和键盘。
const Ink=preload("res://ui/field_ink.gd")
const T=preload("res://ui/theme.gd")
const SAFE:=Rect2(38,34,1524,832)
var index:=-1
var line:=""
var _anchor:=Vector2.ZERO
var _rows:Array[String]=[]
var _px:=0

func _init()->void:
	name="PrintGloss"
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=12
	hide()

func _ready()->void:
	get_window().mouse_exited.connect(clear)
	get_window().focus_exited.connect(clear)

func read(ink:Ink,i:int,frame:=Transform2D.IDENTITY)->void:
	if i<0 or i>=ink.lines.size():
		clear()
		return
	index=i
	show_line(ink.lines[i].zh,frame*ink.center(i))

func probe(ink:Ink,point:Vector2,frame:=Transform2D.IDENTITY)->void:
	read(ink,ink.hit(frame.affine_inverse()*point),frame)

func cycle(ink:Ink,direction:int,frame:=Transform2D.IDENTITY)->void:
	read(ink,ink.step(index,direction),frame)

func beside(bounds:Rect2)->void:
	if not visible: return
	var right:=bounds.end.x+20.
	var left:=bounds.position.x-size.x-20.
	var room_right:=right+size.x<=SAFE.end.x
	var room_left:=left>=SAFE.position.x
	var y:=clampf(_anchor.y-size.y*.5,SAFE.position.y,SAFE.end.y-size.y)
	if room_right or room_left:
		var use_right:=room_right and (not room_left or _anchor.x>=bounds.get_center().x)
		position=Vector2(right if use_right else left,y).round()
	elif bounds.end.y+size.y+12.<=SAFE.end.y:
		position.y=roundf(bounds.end.y+12.)
	elif bounds.position.y-size.y-12.>=SAFE.position.y:
		position.y=roundf(bounds.position.y-size.y-12.)

func show_line(zh:String,at:Vector2)->void:
	if zh.is_empty():
		clear()
		return
	if line!=zh or _px!=T.px(23):
		line=zh
		_px=T.px(23)
		var font:=T.story()
		_rows=preload("res://ui/reading.gd").rows(zh,670,_px,font)
		var width:=0.
		for row in _rows: width=maxf(width,font.get_string_size(row,0,-1,_px).x)
		size=Vector2(ceilf(width)+46.,ceilf(font.get_height(_px))*_rows.size()+22.)
		accessibility_name=line
		queue_redraw()
	_anchor=at
	var y:=at.y+43.
	if y+size.y>SAFE.end.y: y=at.y-size.y-43.
	position=Vector2(clampf(at.x-size.x*.5,SAFE.position.x,SAFE.end.x-size.x),maxf(y,SAFE.position.y)).round()
	show()

func clear()->void:
	index=-1
	if line.is_empty(): return
	line=""
	_rows.clear()
	accessibility_name=""
	hide()

func _draw()->void:
	T.carbon(self,Rect2(Vector2.ZERO,size),.97)
	var font:=T.story()
	var y:=roundf(10.+font.get_ascent(_px))
	for row in _rows:
		draw_string(font,Vector2(0,y),row,HORIZONTAL_ALIGNMENT_CENTER,size.x,_px,T.PAPER)
		y+=ceilf(font.get_height(_px))
