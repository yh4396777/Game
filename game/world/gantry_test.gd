extends Node2D
## 车架上方的检修灯随空钩往复。反光落在这一层的水迹上，切到柜门近景时留一条光边。
const Ways=preload("res://world/waymarks.gd")
const Shift=preload("res://raid/gantry_shift.gd")
const T=preload("res://ui/theme.gd")
var foot:=Vector2.ZERO
var energy:=0.
var travel:=0.
var scale_light:=1.

func follow(stage)->void:
	var s=stage._s
	visible=stage.visible and s!=null and Shift.present(s)
	if not visible: return
	var row:Dictionary=stage._row
	foot=Vector2(row.box if row.box else 815,765.-150.*stage._profile.box if row.box else stage._floor)
	energy=Shift.power(Shift.phase(s))
	travel=position_at(s)
	scale_light=Shift.spill(s)
	queue_redraw()

static func position_at(s)->float:
	if T.reduced: return 0.
	var t:=Shift.phase(s)
	var side:=-1. if fposmod(s.run.elapsed_trip,Shift.PERIOD*2.)>=Shift.PERIOD else 1.
	return side*(smoothstep(.04,Shift.STOP,t)*2.-1.)

func _draw()->void:
	if energy<.005: return
	# 车从梁外开过。主光划过上层，反到地面的光窄，略滞后。
	var amount:=scale_light*energy*(.52 if T.reduced else 1.)
	var top:=foot+Vector2(290.*travel-83.,-632.)
	var patch:=foot+Vector2(travel*116.,0.)
	var beam:=Color(.99,.90,.64,.132*amount)
	Ways.shaft(self,top,patch+(patch-top).normalized()*104.,17.,198.,beam)
	Ways._glow(self,patch-Vector2(0,69),Vector2(294,214),Color(1.,.91,.65,.18*amount))
	Ways._glow(self,patch,Vector2(330,32),Color(1.,.86,.59,.25*amount))
	Ways._glow(self,patch+Vector2(-15,5),Vector2(96,6),Color(1.,.93,.78,.34*amount))

static func on_lid(canvas:CanvasItem,s,box:String,rect:Rect2)->void:
	var power:=Shift.at_case(s,box)
	if power<=.005: return
	var point:=rect.position+Vector2(rect.size.x*(.50+position_at(s)*.36),0)
	var gain:=power*(.50 if T.reduced else 1.)
	Ways._glow(canvas,point,Vector2(rect.size.x*.76,74),Color(.97,.83,.59,.23*gain))
	Ways._glow(canvas,point,Vector2(rect.size.x*.44,6),Color(1.,.90,.67,.55*gain))
