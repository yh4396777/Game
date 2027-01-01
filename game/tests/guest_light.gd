extends "res://tests/counter_growth_ui.gd"
## 先逐人查实际打包的裁片。带 -- --shots 时从代买现场留相同机位和关节动作。
const Actor=preload("res://world/keeper_3d.gd")
const Apparel=preload("res://world/guest_tailor.gd")
const FRAME=Rect2i(456,65,360,430)
const HEAD=Rect2i(546,70,158,176)
var _folder:=OS.get_environment("FOG_TRAIL_SHOTS")
var _scale:=1.

func _role(id:String)->String:
	if id in ["tao","vendor"]: return id
	return "patrol" if id.begins_with("patrol") else "buyer"

func _inspect(piece:MeshInstance3D,id:String)->void:
	var surface:Array=piece.mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=surface[Mesh.ARRAY_TEX_UV]
	var mark:PackedVector2Array=surface[Mesh.ARRAY_TEX_UV2]
	var normals:PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=surface[Mesh.ARRAY_INDEX]
	var label:=id+"/"+String(piece.name)
	var joined:={}
	var split:=0
	var inverted:=0
	var valid:=true
	var fasteners:=0
	for i in xyz.size():
		var at:=xyz[i].snapped(Vector3.ONE*.001)
		if joined.has(at):
			if joined[at].angle_to(normals[i])>deg_to_rad(12.): split+=1
		else: joined[at]=normals[i]
		if mark[i].x==5.:
			fasteners+=1
			valid=valid and uv[i].x<0.
		elif piece.name==&"Layers":
			valid=valid and mark[i].x==4. and Rect2(0,0,1,1).has_point(uv[i])
		else:
			valid=valid and mark[i].x==4. and uv[i].x>=2. and uv[i].x<=3.
		valid=valid and normals[i].is_normalized() and xyz[i].is_finite()
	for j in range(0,indices.size(),3):
		var a:=indices[j]
		var b:=indices[j+1]
		var c:=indices[j+2]
		var n:=(xyz[b]-xyz[a]).cross(xyz[c]-xyz[a])
		if n.length_squared()<.000001 or n.dot(normals[a]+normals[b]+normals[c])>=0.: inverted+=1
	check(valid,label+" 裁片、扣子各用自己的坐标")
	check(split==0,label+" 同一衣面法线跳变 "+str(split))
	check(inverted==0,label+" 退化或反向的面 "+str(inverted))
	if piece.name==&"Layers":
		check(indices.size()<=2200 and piece.mesh.get_surface_count()==1,label+" 单表面和原索引预算")
		if id=="porter":
			check(fasteners>0,"搬运工保留铜扣")
			print("Porter layers: ",xyz.size()," vertices, ",indices.size()/3," faces, ",split," split normals")

func _wardrobe()->void:
	var actor:=Actor.new("buyer")
	root.add_child(actor)
	var looks:={}
	for id:String in Apparel.CUTS:
		actor.as_guest(_role(id),id,id)
		for piece in [actor.spine.get_node("Layers"),actor.hips.get_node("Hem"),actor.spine.get_node("Coat")]:
			_inspect(piece,id)
		var head:MeshInstance3D=actor.head.get_node("Skull")
		var material:ShaderMaterial=head.material_override
		var bounds:Vector4=material.get_shader_parameter("face_bounds")
		check(material==actor.complexion and bounds.w>0. and material.get_shader_parameter("canvas")!=null,id+" 肤色在来客头模")
		looks[id]=[head.mesh,actor.spine.get_node("Layers").mesh,material.get_shader_parameter("features"),material.get_shader_parameter("portrait")]
	for id:String in looks:
		# 老码头工回店取货有自己的身份，不能借用米洛共用头模时的年轻鬓色。
		actor.as_guest(_role(id),"dockreturn" if id=="dockworker" else "return-"+id,id)
		var face:ShaderMaterial=actor.complexion
		check([actor.head.get_node("Skull").mesh,actor.spine.get_node("Layers").mesh,face.get_shader_parameter("features"),face.get_shader_parameter("portrait")]==looks[id],id+" 换装后回访仍是原人")
	actor.free()

func _frame()->Image:
	for f in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _rect(area:Rect2i)->Rect2i:
	return Rect2i(Rect2(Vector2(area.position)*_scale,Vector2(area.size)*_scale))

func _save(screen:Image,label:String)->void:
	check(screen.save_png(_folder.path_join("guest-"+label+".png"))==OK,label+" 原生截图")

func _strip(label:String,area:Rect2i,cols:int,items:Array,fn:Callable)->Image:
	var screen:Image
	var rect:=_rect(area)
	var at:=0
	for id in items:
		fn.call(id)
		var frame:=await _frame()
		if not screen: screen=Image.create(cols*rect.size.x,ceili(float(items.size())/cols)*rect.size.y,false,frame.get_format())
		screen.blit_rect(frame,rect,Vector2i(at%cols,at/cols)*rect.size)
		at+=1
	_save(screen,label)
	return screen

func _pixels(a:Image,b:Image,offset:int=0)->int:
	var count:=0
	for y in a.get_height():
		for x in a.get_width():
			var p:=a.get_pixel(x,y)
			var q:=b.get_pixel(x+offset,y)
			if maxf(absf(p.r-q.r),maxf(absf(p.g-q.g),absf(p.b-q.b)))>.03: count+=1
	return count

func _expressions(actor:Actor)->void:
	var material:=actor.complexion
	var strip:=await _strip("face",HEAD,5,["","blink","utterance","smile",""],func(k):
		for key_name in ["blink","utterance","smile"]: material.set_shader_parameter(key_name,float(k==key_name)))
	var rect:=_rect(HEAD)
	var rest:=strip.get_region(Rect2i(Vector2i.ZERO,rect.size))
	for i in range(1,5):
		var amount:=_pixels(rest,strip,i*rect.size.x)
		print("Face ",i," delta ",amount)
		check(amount>15 if i<4 else amount==0,"眨眼、说话、微笑、复位 "+str(i))
	var clean:=Image.create(16,16,false,Image.FORMAT_RGBA8)
	clean.fill(Color.WHITE)
	var flat:=ImageTexture.create_from_image(clean)
	var grain=material.get_shader_parameter("paper_tooth")
	material.set_shader_parameter("paper_tooth",flat)
	var no_grain:=await _frame()
	check(_pixels(rest,no_grain.get_region(rect))==0,"替换衣料底纹不影响人的皮肤")
	material.set_shader_parameter("paper_tooth",grain)
	var canvas=material.get_shader_parameter("canvas")
	material.set_shader_parameter("canvas",flat)
	var no_ink:=await _frame()
	var changed:=_pixels(rest,no_ink.get_region(rect))
	print("Portrait brush delta ",changed)
	check(changed>15,"来客肖像留下局部笔触")
	material.set_shader_parameter("canvas",canvas)

func _counter()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _visit_shift("ink")
	g.panel.show_keys=false
	var desk=g.world.closeup.desk_view
	var actor:Actor=desk._lead
	var still:=await _frame()
	_scale=still.get_width()/1280.
	_save(still,"counter")
	check(actor.appearance=="porter" and actor.speaking,"实际代买柜台来客")
	await _expressions(actor)
	var pose:=actor.rotation
	await _strip("angle",FRAME,3,[-.72,0.,.72],func(yaw): actor.rotation=pose+Vector3.UP*float(yaw))
	actor.rotation=pose
	var show_actor:=func(id):
		actor.as_guest(_role(id),id,id)
		desk._pose(actor,Vector3(764,0,975),.045,0.,0.,1.)
		for k in ["blink","utterance","smile"]: actor.complexion.set_shader_parameter(k,0.)
	var sample:=["porter","vendor","john","bar","broker","collector","office","milo","notice","family","tao","steward"]
	await _strip("row",Rect2i(491,44,280,300),4,sample,show_actor)
	await _strip("all",Rect2i(527,44,216,284),6,Apparel.CUTS.keys(),show_actor)
	show_actor.call("porter")
	await _strip("walk",FRAME,3,[0.,.19,.62],func(phase):
		desk._pose(actor,Vector3(764,0,975),.45,.85,phase,1.)
		actor.complexion.set_shader_parameter("blink",0.))
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame

func run()->void:
	_wardrobe()
	if "--shots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		if _folder.is_empty(): _folder=ProjectSettings.globalize_path("user://guest-light")
		DirAccess.make_dir_recursive_absolute(_folder)
		await _counter()
	print("Guest light · ",checks," checks, ",errors," failed")
	quit(int(errors>0))
