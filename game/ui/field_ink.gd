extends RefCounted
## 物证上的一行字只有一套坐标。字距和斜度由落笔时的字体与纸面决定。
const T = preload("res://ui/theme.gd")
var lines:Array[Dictionary]=[]
var frame:=Transform2D.IDENTITY

func clear() -> void:
	lines.clear()
	frame=Transform2D.IDENTITY

func at(position:Vector2,angle:=0.) -> void:
	frame=Transform2D(angle,position)

func write(point:Vector2,words:String,zh:String,px:int,tone:Color,font:Font=null) -> void:
	var face:=font if font else (T.display() if words==words.to_upper() else T.story())
	var baseline:=frame.translated_local(point)
	var width:=face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var bounds:=Rect2(0,-face.get_ascent(px),width,face.get_height(px)).grow(2.)
	lines.append({"place":baseline,"rect":bounds,"face":face,"size":px,"color":tone,"text":words,"zh":zh})

func draw(c:CanvasItem,outer:=Transform2D.IDENTITY) -> void:
	for line in lines:
		c.draw_set_transform_matrix(outer*line.place)
		c.draw_string(line.face,Vector2.ZERO,line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.size,line.color)
	c.draw_set_transform(Vector2.ZERO)

func hit(point:Vector2) -> int:
	for i in lines.size():
		var line:=lines[i]
		if line.zh!="" and line.rect.has_point(line.place.affine_inverse()*point): return i
	return -1

func center(index:int) -> Vector2:
	var line:=lines[index]
	return line.place*line.rect.get_center()

func step(index:int,direction:int) -> int:
	if index<0 and direction<0: index=0
	for i in lines.size():
		index=wrapi(index+direction,0,lines.size())
		if lines[index].zh!="": return index
	return -1
