extends ColorRect
## Presentation only. A page owns this layer, never a second set of hit targets.
const T = preload("res://ui/theme.gd")
const INK = preload("res://ui/ledger_ink.gdshader")
const ART = preload("res://art/ledger.png")
var _reveal: Tween

func lay(area: Rect2, at: Vector2, paint: int, window: Rect2, seconds: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position=area.position-Vector2(84,64)
	size=area.size+Vector2(168,128)
	var mat:=ShaderMaterial.new()
	mat.shader=INK
	material=mat
	mat.set_shader_parameter("scenes",ART)
	mat.set_shader_parameter("ink",T.INK)
	mat.set_shader_parameter("extent",area.size)
	mat.set_shader_parameter("opacity",.994 if T.deep else .943)
	mat.set_shader_parameter("spread",1. if area.size.y>=400 else .48)
	mat.set_shader_parameter("origin",(at-area.position).clamp(Vector2.ZERO,area.size))
	mat.set_shader_parameter("still",T.reduced)
	mat.set_shader_parameter("subject",paint)
	if paint>=0:
		# Let the painting reach into the ragged left edge. Preserve its aspect.
		var side:=minf(window.size.x+40.,window.size.y+28.)
		var center:=window.get_center()-Vector2(minf(16.,window.position.x+16.),0)
		mat.set_shader_parameter("crop",Vector4(center.x-side*.5,center.y-side*.5,side,side))
	if not T.reduced and seconds>0.:
		mat.set_shader_parameter("progress",.012)
		_reveal=create_tween()
		_reveal.tween_method(_progress,.012,1.,seconds)

func _progress(t:float) -> void:
	material.set_shader_parameter("progress",t)

func retire() -> void:
	if _reveal: _reveal.kill()
	var fade:=create_tween()
	fade.tween_property(self,"modulate:a",0.,.105).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(queue_free)
