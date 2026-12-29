extends Node2D
## 片尾的上下遮幅沿着床头镜头退开。只铺在实景上，随时可以接手。
var time:=0.

func _ready()->void:
	hide()

func reveal()->void:
	time=0.
	show()
	queue_redraw()

func advance(delta:float,interrupted:bool)->void:
	if not visible: return
	time+=delta
	if interrupted or time>=1.25: hide()
	else: queue_redraw()

func _draw()->void:
	var h:=1.-smoothstep(.12,1.25,time)
	var film:=Color("060c0f")
	draw_rect(Rect2(0.,0.,1600.,100.*h),film)
	draw_rect(Rect2(0.,900.-140.*h,1600.,140.*h),film)
	if time<.46: draw_rect(Rect2(0.,0.,1600.,900.),Color(Color.BLACK,1.-smoothstep(0.,.46,time)))
