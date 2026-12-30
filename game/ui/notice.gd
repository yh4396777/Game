extends Label
## 柜台最后一句随人离开，不添一个确认框。普通的物品与错误提示仍避开操作区。
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Read=preload("res://ui/reading.gd")
var line:=false
var _byline:Label
var _wash:Control

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	add_theme_color_override("font_color",T.PAPER)
	add_theme_color_override("font_shadow_color",Color("030506dc"))
	add_theme_constant_override("shadow_offset_y",1)
	_wash=Control.new()
	add_child(_wash)
	_wash.show_behind_parent=true
	_wash.mouse_filter=MOUSE_FILTER_IGNORE
	resized.connect(_wash.queue_redraw)
	_wash.draw.connect(_paint)
	_byline=Band.speaker(self,"",0.)
	hide()

func _paint()->void:
	if line:
		_wash.draw_set_transform(-position)
		Band.paint(_wash,position.y,T.deep)
		_wash.draw_set_transform(Vector2.ZERO)
	else:
		T.shade(_wash,Rect2(Vector2.ZERO,size).grow(27),Vector2(.5,.5),.87)
		T.carbon(_wash,Rect2(Vector2.ZERO,size),.985 if T.deep else .75)

func farewell(who:String,body:String,names:bool)->void:
	line=true
	autowrap_mode=TextServer.AUTOWRAP_OFF
	horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var px:=T.px(T.SPEECH)
	add_theme_font_size_override("font_size",px)
	Read.typeset(self,px,Band.line())
	var rows:=Read.rows(body,Band.WIDTH,px)
	text="\n".join(rows)
	var y:=Band.top(rows.size())
	position=Band.words_rect(y,rows.size()).position
	size=Band.words_rect(y,rows.size()).size
	_byline.text=who
	_byline.visible=names
	_byline.add_theme_font_size_override("font_size",T.px(T.TAB))
	_byline.position=Band.name_rect(y).position-position
	_byline.size=Band.name_rect(y).size
	_wash.queue_redraw()
	show()

func note(body:String,region:Rect2,bottom:float)->void:
	line=false
	_byline.hide()
	horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_override("font",T.FONT)
	remove_theme_constant_override("line_spacing")
	var px:=T.px(22)
	var w:=minf(region.size.x,T.FONT.get_multiline_string_size(body,0,-1,px).x+40)
	var h:=T.FONT.get_multiline_string_size(body,0,w-2,px).y+19
	add_theme_font_size_override("font_size",px)
	size.x=w
	text=body
	size=Vector2(w,h)
	position=Vector2(region.get_center().x-w*.5,clampf(region.end.y-size.y,32,bottom-size.y))
	_wash.queue_redraw()
