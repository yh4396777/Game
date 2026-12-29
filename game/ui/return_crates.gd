extends RefCounted
## 伙房车从船坞还箱。按住铜把手向车头拉，半途松手，门扇回到门框里。
const T=preload("res://ui/theme.gd")
const Art=preload("res://world/bakery_art.gd")
const Stop=preload("res://raid/return_crates.gd")

class Cab extends Control:
	const HINGE:=173.
	const GRIP:=Vector2(559,376)
	const EDGE:=[Vector2(173,311),Vector2(267,104),Vector2(298,79),Vector2(577,79),
		Vector2(618,110),Vector2(618,486),Vector2(436,486),Vector2(348,500),
		Vector2(287,546),Vector2(235,651),Vector2(173,651)]
	var held:=false
	var start:Vector2
	var swing:=0.
	var ride:Callable
	var _stage:Node2D

	func follow(stage:Node2D)->void:
		_stage=stage
		_process(0.)

	func _process(_delta:float)->void:
		if not _stage or held: return
		# 直接命中街上的乘客门。机位退让和宽屏缩放也沿用同一变换。
		var box:Rect2=_stage.get_global_transform_with_canvas()*Art.PARKED
		var local:Rect2=get_parent().get_global_transform_with_canvas().affine_inverse()*box
		position=local.position
		size=local.size

	func _zoom()->float:
		return size.x/Art.TRUCK.get_width()

	func _handle(at:Vector2)->bool:
		return (at-GRIP*_zoom()).abs().x<51. and absf(at.y-GRIP.y*_zoom())<40.

	func release()->void:
		held=false
		swing=0.
		queue_redraw()

	func _notification(what:int)->void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: release()

	func _gui_input(e:InputEvent)->void:
		if e is InputEventMouseMotion:
			mouse_default_cursor_shape=CURSOR_DRAG if held or _handle(e.position) else CURSOR_ARROW
			if not held: return
			accept_event()
			if not (e.button_mask&MOUSE_BUTTON_MASK_LEFT):
				release()
				return
			swing=clampf((start.x-e.position.x)/(287.*_zoom()),0.,1.)
			queue_redraw()
		elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				if not _handle(e.position): return
				accept_event()
				start=e.position
				held=true
			elif held:
				accept_event()
				var delta:Vector2=start-e.position
				var leaving:bool=swing>=.7 and delta.x>=201.*_zoom() and absf(delta.y)<76.
				release()
				if leaving: ride.call()

	func _draw()->void:
		var tex:Texture2D=Art.TRUCK
		if swing==0.: return
		# 铜把手、半落的玻璃、门边和踏脚同属门扇，绕前铰链动。门内仍是空座。
		var shut:=PackedVector2Array()
		var door:=PackedVector2Array()
		var uv:=PackedVector2Array()
		for point:Vector2 in EDGE:
			var span:float=(point.x-HINGE)*swing
			shut.append(point*_zoom())
			door.append((point+Vector2(-span*.748,span*.066))*_zoom())
			uv.append(point/tex.get_size())
		draw_colored_polygon(shut,Color("111315"))
		var k:=_zoom()
		draw_texture_rect_region(tex,Rect2(310*k,111*k,286*k,148*k),Rect2(310,111,286,148))
		draw_texture_rect_region(tex,Rect2(363*k,248*k,230*k,154*k),Rect2(460,195,130,62),Color("998675"))
		draw_line(Vector2(262,472)*k,Vector2(592,472)*k,Color("716452"),2.6)
		draw_polyline(door,Color("130f0d"),6.,true)
		draw_polygon(door,PackedColorArray([Color.WHITE.lerp(Color("c4cee6"),swing*.75)]),uv,tex)

static func present(p)->void:
	var ticket:=Stop.ticket(p.s)
	if ticket.is_empty():
		p._choice("伙房车","车门关上了。","","back")
		return
	var height:=181 if p.large_type else 155
	p._area(98,871-height,1404,height)
	p.card.set_meta("truck_receipt",ticket)
	p._label("司机　「西巷？我得给九号还箱子。」",45,15,798,61,T.px(24)).add_theme_font_override("font",T.story())
	p._label("老雷　「我就是九号。」",45,height-76,796,60,T.px(24)).add_theme_font_override("font",T.story())
	p._label("上车就结束今晚的夜探。",878,13,499,50,T.px(20),T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var cancel:Button=p._btn("先不走","back",887,height-89,186,false,76,T.px(T.BODY))
	cancel.set_meta("entry",true)
	cancel.grab_focus()
	p._btn("上车回店",Stop.RIDE,1105,height-89,248,true,76,T.px(T.ACTION))
	var visor:=Cab.new()
	visor.name="CabDoor"
	visor.ride=p.command.emit.bind(Stop.RIDE)
	p.card.add_child(visor)
