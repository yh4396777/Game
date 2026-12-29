extends SceneTree
## Godot --path game --audio-driver Dummy --script ../tools/bake_pack.gd -- <输出路径>
## 从检视镜头取一帧。图集只装有实体的物件，格位和可见数量仍由背包决定。
const View=preload("res://ui/item_view.gd")
const Stock=preload("res://pack/consumables.gd")
const KINDS:=[
	"water","water_small","water_large","juice","milk","nutrition","beer","spirits",
	"wine","bottle","empty_bottle","empty_tall","raw","flask","soda","empty_can",
	"beef","empty_beef","peach","cell","test_cell","cup","lantern","flashlight",
	"archive_reel","lullaby","shades","medicine","satchel","spare_filter","compass","brass",
	"lockpick","screw","receiver","turntable","port_box","desk_fan","pilot_lantern","harbor_compass",
	"tide_chronometer"
]
const PITCH:=176
const COLS:=8
const RESOLUTION:=640

func _initialize()->void:
	_bake.call_deferred()

func _bake()->void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or args.size()!=1:
		push_error("需要图形渲染器和输出路径。")
		quit(1)
		return
	var kinds:=KINDS.duplicate()
	for drink in Stock.DRINKS:
		for vessel in ["empty_bottle","empty_tall","bottle"]:
			kinds.append(drink+"@"+vessel)
	var sheet:=Image.create(COLS*PITCH,ceili(kinds.size()/float(COLS))*PITCH,false,Image.FORMAT_RGBA8)
	var cuts:=""
	var path:=args[0].path_join("pack_goods")
	for i in kinds.size():
		var kind:String=kinds[i]
		var item:={"kind":kind.get_slice("@",1) if "@" in kind else kind,"id":"stock","q":60,"origin":"雾港"}
		Stock.fresh(item)
		if "@" in kind:
			item.merge({"kind":kind,"liquid":kind.get_slice("@",0),"ml":item.capacity,"refilled":true},true)
		var view:=View.new()
		root.add_child(view)
		view.setup(item,Rect2(0,0,RESOLUTION,RESOLUTION),912)
		view.set_process(false)
		view.scene.msaa_3d=Viewport.MSAA_4X
		view.camera.environment.ambient_light_energy=.54
		view.camera.environment.ambient_light_color=Color("d3e5ec")
		for child in view.scene.get_children():
			if child is DirectionalLight3D: child.light_energy*=1.42
		view.angle=Vector2(-.19,.32)
		match kind:
			"raw": view.angle=Vector2(-.044,.138)
			"shades","archive_reel","lullaby","medicine","satchel","lockpick": view.angle=Vector2(-.175,.213)
			"turntable","port_box": view.angle=Vector2(-.25,.72)
			"brass","screw","compass","harbor_compass": view.angle=Vector2(-.2,.32)
			"beef","empty_beef","peach","cup","soda","spare_filter","flashlight": view.angle=Vector2(-.115,.448)
		view._pose()
		if kind=="brass": view.pivot.rotate_z(.54)
		if kind=="screw": view.pivot.rotate_z(-.49)
		if kind=="compass": view.pivot.rotate_z(-.23)
		if kind=="lockpick": view.pivot.rotate_z(-.34)
		view.scene.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for j in 3: await RenderingServer.frame_post_draw
		var full:=view.scene.get_texture().get_image()
		var bounds:=full.get_used_rect()
		view.free()
		if not bounds.has_area() or not Rect2i(1,1,RESOLUTION-2,RESOLUTION-2).encloses(bounds):
			push_error(kind+" 没拍全。")
			quit(1)
			return
		var image:=full.get_region(bounds)
		image.convert(Image.FORMAT_RGBA8)
		if kind=="archive_reel" and image.save_png(path+"_reel.png")!=OK:
			quit(1)
			return
		var output:=Vector2i((Vector2(bounds.size)*((PITCH-12.)/maxi(bounds.size.x,bounds.size.y))).round())
		image.resize(output.x,output.y,Image.INTERPOLATE_LANCZOS)
		var at:=Vector2i(i%COLS,floori(i/float(COLS)))*PITCH+Vector2i((Vector2.ONE*PITCH-Vector2(output))*.5)
		sheet.blit_rect(image,Rect2i(Vector2i.ZERO,output),at)
		cuts+='\t"%s":Rect2(%d,%d,%d,%d),\n'%[kind,at.x,at.y,output.x,output.y]
	if sheet.save_png(path+".png")!=OK:
		quit(1)
		return
	var index:=FileAccess.open(path+".gd",FileAccess.WRITE)
	if not index:
		quit(1)
		return
	index.store_string("extends RefCounted\n## 由 tools/bake_pack.gd 从检视模型生成。\nconst CROPS:={\n"+cuts+"}\n")
	index.close()
	print("实物图集 · ",kinds.size()," 件")
	quit(0)
