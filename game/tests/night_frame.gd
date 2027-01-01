extends "res://tests/trail_access.gd"
## 运行中调整窗口，向根视口注入像素坐标。附加 -- --shots 保存不同宽高比的实机画面。
const Frame = preload("res://world/night_frame.gd")

func pixel_click(point:Vector2) -> void:
	for pressed in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.global_position = point
		ev.pressed = pressed
		ev.button_index = MOUSE_BUTTON_LEFT
		root.push_input(ev)

func touch(point:Vector2) -> void:
	for pressed in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.pressed=pressed
		ev.position=point
		ev.window_id=root.get_window_id()
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame

func resize_window(size:Vector2i) -> void:
	root.size = size
	for i in 3: await process_frame

func measure(label:String) -> void:
	var m = g.world
	var b = m.building
	var frame := Frame.rect(m)
	var fit := root.get_final_transform()
	var pixels := Vector2(root.size)
	var physical := fit*frame
	print(label," ",root.size," visible ",frame," viewport ",b.view.size," transform ",fit)
	check(absf(fit.get_scale().x/fit.get_scale().y - 1.) < .001,"保持比例")
	check((fit*m.CENTER).distance_to(pixels*.5)<1.,"操作区居中")
	check(physical.position.length()<1. and physical.end.distance_to(pixels)<1.,"全屏可见")
	check(m._finish.get_rect()==frame and m._curtain.get_rect()==frame and g.beam.field.get_rect()==frame,"色调、转场和手电覆盖视口")
	for p:Vector2 in [frame.position,frame.get_center(),frame.end]:
		var pt:Vector2=m.stage.to_local(p)
		var image:Vector2=b.screen_point(b.point(pt.x,pt.y,0.))
		check(image.distance_to(p)<.01,"人物与画面投影一致 "+str(image.distance_to(p)))
	check(is_equal_approx(b._image.scale.x,b._image.scale.y),"三维纹理无拉伸")
	var target:Vector2=m.stage.to_global(m.pin("path_site"))
	print("door ", target," nearest ",m.nearby())
	check(frame.has_point(target) and m.at_pointer(m.stage.to_local(target))=="path_site","公寓入口在画面里")
	var bag:Button=g.hud.get_node("bag")
	check(bag.is_visible_in_tree(),"背包可见")
	check((frame.end-bag.get_global_rect().end).distance_to(Vector2(74,40))<1.,"背包在右下角")
	var bar:Rect2=g.hud.reserves.get_global_rect()
	check(absf(bar.position.x-frame.position.x-49.)<1. and absf(bar.end.y-frame.end.y+31.)<2.,"滤罐在左下角")
	var at:Vector2=fit*bag.get_global_rect().get_center()
	pixel_click(at)
	check(g.panel.page=="pack" and m.goal=="","点击背包不穿透街道")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"键盘收起背包")
	key(KEY_TAB)
	check(g.panel.page=="pack","键盘打开同一背包")
	key(KEY_ESCAPE)
	await touch(at)
	check(g.panel.page=="pack" and m.goal=="","触摸背包不穿透")
	key(KEY_ESCAPE)
	if m.nearby()!="path_site" and frame.has_point(target):
		pixel_click(fit*target)
		check(m.goal=="path_site","点选同一扇门")
		m.cancel_walk()

func check_light() -> void:
	var b=g.world.building
	var frame := Frame.rect(g.world)
	var source:Vector2=g.beam.material_light.get_shader_parameter("source")
	var lamp:Vector2=b.camera.unproject_position(b.keeper.emitter_tip())
	var pixel:Vector2=Vector2(b.view.size)*.5+(source-frame.get_center())*b.view.size.y/frame.size.y
	check(g.beam.field.visible and lamp.distance_to(pixel)<.1,"光束来自灯筒")

func edge_and_room() -> void:
	var m=g.world
	var s=g.s
	place("laundry",966,1)
	settle(150)
	if s.carried("flashlight").is_empty(): s.inv.add("flashlight","bag",55,"备品")
	if not s.lit(): key(KEY_F)
	settle(30)
	check_light()
	await shot("night-edge")
	var target:Vector2=m.stage.to_global(m.pin("path_site"))
	var outside:Vector2=Frame.rect(m).position-Vector2(1,1)
	check(target.x<0 and m._on_screen(m.pin("path_site")),"门位于超宽屏多出的画面 "+str(target))
	check(m.at_pointer(m.stage.to_local(outside))=="","窗外不可点击")
	pixel_click(root.get_final_transform()*target)
	check(m.goal=="path_site","超宽屏左侧点门")
	for i in 480:
		g.step(1./60.)
		if m.goal=="": break
	settle(150)
	check(s.harbor.area=="apartment" and m.places.has("to_street"),"点门入公寓")
	if s.harbor.area!="apartment": return
	for size in [Vector2i(1680,720),Vector2i(960,720)]:
		await resize_window(size)
		settle(12)
		check_light()
		check(m._on_screen(s.feet),"入门脚点可见")
		await shot("night-apartment-%dx%d"%[size.x,size.y])
	if m.nearby()=="to_street": key(KEY_E)
	else: approach("to_street")
	settle(60)
	check(s.harbor.area=="street" and m.nearby()=="path_site","原门返回")

func panels() -> void:
	var fit := root.get_final_transform()
	var down := InputEventMouseButton.new()
	down.position=fit*Vector2(800,450)
	down.global_position=down.position
	down.pressed=true
	down.button_index=MOUSE_BUTTON_RIGHT
	root.push_input(down)
	var move := InputEventMouseMotion.new()
	move.position=fit*Vector2(650,450)
	move.global_position=move.position
	root.push_input(move)
	check(g.field_wheel.visible and g.field_wheel.selected==3,"按住右键向左移动选中手电")
	await shot("night-wheel")
	key(KEY_ESCAPE)
	down.pressed=false
	root.push_input(down)
	check(not g.field_wheel.visible,"取消轮盘")
	pick("laundry","story_coat")
	settle(48)
	key(KEY_P)
	check(g.panel.page=="mobile","打开手机")
	await resize_window(Vector2i(1680,720))
	await shot("night-mobile")
	key(KEY_M)
	check(page_is("lanes"),"从手机翻看刚捡到的旧纸图")
	await shot("night-map")
	await resize_window(Vector2i(960,720))
	check(not button("back"),"图外留空，收起不再单列按钮")
	pixel_click(root.get_final_transform()*Vector2(79,443))
	check(g.panel.page=="mobile","改窗口后点纸外回到手机")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"键盘收起手机")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"开场保留原视口")
	start(8)
	place("laundry",905,1)
	settle(150)
	for size in [Vector2i(1280,720),Vector2i(1680,720),Vector2i(1280,800),Vector2i(960,720)]:
		await resize_window(size)
		settle(8)
		var label:="night-%dx%d"%[size.x,size.y]
		await shot(label)
		await measure(label)
	key(KEY_ESCAPE)
	var feet:Vector2=g.s.feet
	# 固定湿地状态，检查暂停期间重建的三维纹理，避免依赖当天随机降雨。
	var m=g.world
	var b=m.building
	var wet:float=m.player._film
	var mirror:bool=m.player._mirror
	m.player._film=1.
	m.player._mirror=true
	b._projected.sync(m,m.player,b.keeper,m.stair_depth)
	await resize_window(Vector2i(1680,720))
	check(g.paused and feet==g.s.feet,"暂停改尺寸不会移动人物")
	var uv:Vector4=b._projected.ink.get_shader_parameter("sample_uv")
	var foot_uv:Vector2=(m.stage.to_global(feet)-Frame.rect(m).position)/Frame.rect(m).size
	check(foot_uv.distance_to(Vector2(uv.x*uv.z,uv.y*uv.w))<.001,"倒影对应新视口脚点")
	var zone:Vector4=m._grade.get_shader_parameter("stage_frame")
	var landed:=Vector2(zone.x,zone.y)+Vector2(zone.z,zone.w)*foot_uv
	check(landed.distance_to(feet)<.01,"暂停重排后夜灯仍落在原街面")
	m.player._film=wet
	m.player._mirror=mirror
	b._projected.sync(m,m.player,b.keeper,m.stair_depth)
	await shot("night-pause")
	key(KEY_ESCAPE)
	settle(6)
	await measure("resume")
	await edge_and_room()
	await panels()
	g.show_title()
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP and root.global_canvas_transform==Transform2D.IDENTITY,"标题恢复原视口")
	await shot("night-title")
	g._leave_title()
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"返回夜探恢复宽高比")
	g.queue_free()
	await process_frame
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP and root.global_canvas_transform==Transform2D.IDENTITY,"关闭夜探恢复视口")
	print("Night frame ",checks," checks, ",failed," failures")
	quit(int(failed>0))
