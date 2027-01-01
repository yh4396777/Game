extends Sprite2D
## 六处地标都是整幅钢笔画。浅色部分透出旧纸纤维与页折。
const SHEET=preload("res://art/quay_studies.png")
const MOTIFS:=["yard","wharf","mill","rail","hill","mast"]
const AREA:=Rect2(40,95,652,435)

func _init()->void:
	texture=SHEET
	region_enabled=true
	region_filter_clip_enabled=true
	var paper:=CanvasItemMaterial.new()
	paper.blend_mode=CanvasItemMaterial.BLEND_MODE_MUL
	material=paper
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position=AREA.get_center()

func open(motif:String)->void:
	var n:=MOTIFS.find(motif)
	if n<0:
		hide()
		return
	var cell:=Vector2(SHEET.get_size())/Vector2(2,3)
	region_rect=Rect2(Vector2(n%2,n/2)*cell,cell).grow(-2)
	scale=Vector2.ONE*minf(AREA.size.x/region_rect.size.x,AREA.size.y/region_rect.size.y)
	show()
