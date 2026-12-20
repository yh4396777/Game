extends Node3D
## Reuse the actual cabinet in the counter camera, including the dial and rotor.
const Model=preload("res://world/bench_models.gd")
const Device=preload("res://shop/device.gd")
const DISPLAY_LAYER:=128
var mounts:={}
var soft:Texture2D

func setup(blur:Texture2D) -> void:
	soft=blur
	var light:=DirectionalLight3D.new()
	light.light_cull_mask=DISPLAY_LAYER
	light.rotation_degrees=Vector3(-43,-19,0)
	light.light_energy=1.15
	light.light_color=Color("ffecd4")
	add_child(light)
	var bounce:=DirectionalLight3D.new()
	bounce.light_cull_mask=DISPLAY_LAYER
	bounce.rotation_degrees=Vector3(31,35,0)
	bounce.light_color=Color("bdd3db")
	bounce.light_energy=.32
	add_child(bounce)

func sync(counter,dt:float) -> void:
	var b=counter._s.bench
	var ids:={"radio":b.playing,"fan":b.sample.get("id","")}
	for k in ids:
		var id:String=ids[k]
		var d:Dictionary=b.rack.get(id,{})
		if d.is_empty() or not Device.saleable(d) or not Device.state(d).runs or d.owner!="":
			if mounts.has(k):
				mounts[k].hide()
				mounts[k].set_meta("item","")
			continue
		var shell:Node3D
		if not mounts.has(k):
			shell=Node3D.new()
			add_child(shell)
			shell.add_child(Model.new())
			var patch:=Sprite3D.new()
			patch.texture=soft
			patch.modulate=Color("030509db")
			patch.render_priority=9
			shell.add_child(patch)
			mounts[k]=shell
		shell=mounts[k]
		var cabinet=shell.get_child(0)
		shell.show()
		if shell.get_meta("item","")!=id:
			shell.set_meta("item",id)
			cabinet.build(k,d.parts,id)
			for slot in cabinet.pieces:
				cabinet.pieces[slot].visible=slot=="body" or d.parts.has(slot)
			for part in cabinet.find_children("*","GeometryInstance3D",true,false): part.layers=DISPLAY_LAYER
			var scale_per_pixel:float=counter._unit(10.74)
			var unit:=18. if k=="radio" else 21.
			cabinet.scale=Vector3.ONE*(unit*scale_per_pixel)
			cabinet.rotation.y=-.21 if k=="radio" else -.33
			cabinet.position.y=-cabinet.floor_y*unit*scale_per_pixel
			cabinet.set_tuning((d.freq-880.)/200.)
			var shadow:Sprite3D=shell.get_child(1)
			shadow.scale=Vector3(91.,14.,1.)/Vector3(soft.get_width(),soft.get_height(),1)
			shadow.pixel_size=scale_per_pixel
			shadow.position.z=-.074
		var x:=1122. if k=="radio" else 1213.
		if counter._canteen: x=1128. if k=="radio" else 1177.
		shell.position=counter._point(x,488.,10.74)
		cabinet.animate(dt,true,1,true)
