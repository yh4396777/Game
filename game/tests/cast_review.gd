extends SceneTree
## The actual trading camera and model, sampled after each change of guest.
const Main=preload("res://main.gd")
const Cast=preload("res://world/cast_faces.gd")
const Keeper=preload("res://world/keeper_3d.gd")
var bad:=0

func geometry(model: Node3D) -> Vector2i:
	var cost:=Vector2i.ZERO
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree(): continue
		cost.x+=1
		cost.y+=mesh.mesh.surface_get_array_index_len(0)/3
	return cost

func measure(game):
	for i in 20:
		game.step(1./60.)
		await process_frame
	var times: Array[float]=[]
	for i in 90:
		var start:=Time.get_ticks_usec()
		game.step(1./60.)
		await process_frame
		times.append((Time.get_ticks_usec()-start)*.001)
	times.sort()
	print("Counter 90 frames p50=%.2f ms p95=%.2f ms, calls=%d"%[times[45],times[85],RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func _initialize():
	run.call_deferred()

func check(ok:bool,note:String):
	if not ok:
		bad+=1
		push_error(note)

func run():
	var render:=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	var studio:="--studio" in OS.get_cmdline_user_args()
	var out:=ProjectSettings.globalize_path("res://../build/cast-qa" if studio else "res://../build/visitor-stage").simplify_path()
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	s.level=1
	s.feet=Vector2(524,615)
	game._sync(true)
	game.step(.4)
	game.interact("till")
	game.command("open")
	game.step(1.)
	var v=game.world.closeup
	var t=s.trade
	var guest:Dictionary=t.current().duplicate(true)
	var cohort:=["tao","vendor","porter","john","bar","office","broker","engineer","collector",
		"dockworker","notice","cen","baker","tailor","clerk","keeper","dockreturn","pickup","pickup-tao","unknown"]
	var sheet:Image
	var peak:=Vector2i.ZERO
	var samples: Array[int]=[]
	var clothes:Dictionary={}
	var shapes:Dictionary={}
	check(v.caster.head.has_node("Glasses"),"Vic glasses follow the head")
	for worn in [false,true,false,true]:
		v.caster.wear_glasses(worn)
		check(v.caster.head.get_node("Glasses").visible==worn and v.caster.complexion.get_shader_parameter("bare_eyes")!=worn,"face and frames change together")
	for i in cohort.size():
		var person:String=cohort[i]
		var g:=guest.duplicate(true)
		g.id=person
		g.seller=person=="vendor"
		if person in ["pickup","pickup-tao","unknown"]:
			g.pickup="tao" if person=="pickup-tao" else "held-5"
			g.name="酒吧老板" if person=="pickup" else "港口"
		t.queue=[g]
		t.arrived+=1
		t.serving=true
		var started:=Time.get_ticks_usec()
		v.present_speaker(game.world)
		samples.append(Time.get_ticks_usec()-started)
		for j in 20: game.step(1./30)
		var cost:=geometry(v.visitor)
		peak=Vector2i(maxi(peak.x,cost.x),maxi(peak.y,cost.y))
		var who:String={"dockreturn":"dockworker","pickup":"bar","pickup-tao":"tao"}.get(person,person)
		check(v.visitor.visible and v.visitor.appearance==who,"identity "+person)
		var body=v.visitor
		var pattern:=[body.head.get_node("Skull").mesh,body.spine.get_node("Coat").mesh,body.hips.get_node("Hem").mesh]
		if clothes.has(who):
			check(clothes[who]==pattern,"return visitor changed geometry "+person)
		else:
			for other in clothes:
				for j in 3:
					check(pattern[j]!=clothes[other][j],"repeated mesh "+person+" and "+other)
			clothes[who]=pattern
		var bounds:Array=[]
		for mesh in pattern:
			check(mesh.get_surface_count()==1 and mesh.get_aabb().has_volume(),"solid volume "+person)
			bounds.append(mesh.get_aabb())
		shapes[who]=bounds
		if Cast.CELLS.has(who):
			check(v.visitor.complexion.get_shader_parameter("canvas")==Cast.PAINT,person)
		else:
			check(v.visitor.complexion.get_shader_parameter("portrait")==Vector4(0,0,1,1),"reset "+person)
		if render:
			for j in 3: await process_frame
			await RenderingServer.frame_post_draw
			var pic:=root.get_texture().get_image()
			var scale:=float(pic.get_width())/1600.
			var rect:=Rect2i(Rect2(Vector2(426,194)*scale,Vector2(284,300)*scale))
			if not sheet: sheet=Image.create(rect.size.x*5,rect.size.y*4,false,pic.get_format())
			sheet.blit_rect(pic,rect,rect.size*Vector2i(i%5,i/5))
	samples.sort()
	check(shapes.john!=shapes.bar and shapes.cen!=shapes.clerk and shapes.porter!=shapes.dockworker,"duplicate cuts")
	print("Guest draws / tris peak ",peak," keeper ",geometry(v.caster)," visit setup p50 ",samples[samples.size()/2]," us max ",samples.back()," us")
	if render:
		DirAccess.make_dir_recursive_absolute(out)
		check(sheet.save_png(out.path_join("cast.png"))==OK,"save")
		if "--timing" in OS.get_cmdline_user_args(): await measure(game)
	game.queue_free()
	await create_timer(.65).timeout
	print("Cast review ",cohort.size()," identities and return visits, ",bad," errors")
	quit(int(bad>0))
