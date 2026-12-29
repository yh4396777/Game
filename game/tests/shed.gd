extends SceneTree
## 无窗口时也核对按键、失电与姿态。带窗口另存合成前的实机机位。
const Stage=preload("res://world/inspection_shed.gd")
const Phone=preload("res://world/shed_handset.gd")
var failed:=0
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,why:String)->void:
	checks+=1
	if ok: return
	failed+=1
	push_error(why)

func _dial(set3d:Stage)->void:
	var phone:=set3d.handset
	for i in Phone.DIGITS.size():
		var t:float=Phone.DIGITS[i]
		set3d.pose(t)
		var id:=Phone.KEYBOARD.find(Phone.NUMBER[i])
		check(phone.pressed==id,"按下 "+Phone.NUMBER[i])
		check(phone.digits.text.replace("-","")==Phone.NUMBER.left(i+1),"屏幕跟着落指")
		for k in phone.keys.size():
			var key:=phone.keys[k]
			var height:=key.position.y+.004
			if k==id:
				var top:=key.position+Vector3.UP*.004
				check(top.distance_to(phone.finger.position)<.0002,"指腹和键帽接触")
				check(absf(height-Phone.RISE+Phone.PRESS)<.0001,"键帽到底")
			else:
				check(absf(height-Phone.RISE)<.0001,"其他键保持回弹")
		set3d.pose(t+.1)
		check(phone.pressed==-1,"下个数字前抬指")
	set3d.pose(14.16)
	check(phone.digits.text=="573" and phone.pressed==-1,"米洛停一口气")
	set3d.pose(15.59)
	check(phone.digits.text=="573-0914" and not phone.contact.visible,"报后四位前已经按完")
	set3d.pose(16.4)
	check(phone.contact.visible and phone.contact.text=="MOM","号码归到同一人")
	set3d.pose(18.16)
	check(phone.pressed==11,"按下免提")
	set3d.pose(22.89)
	check(phone.pressed==-1 and phone.finger.position.distance_to(phone._key(3))<.01,"手移向挂断，没有压下")
	for at in Phone.RINGS:
		set3d.pose(at+.1)
		check(phone.ring>.9,"回铃 "+str(at))
	set3d.pose(29.32)
	check(phone.ring==0.,"接起后铃停")
	set3d.pose(53.06)
	check(not phone.contact.visible and not phone.digits.visible and phone.glass.get_shader_parameter("light")<.01,"断线后熄屏")
	set3d.pose(53.49)
	check(set3d.pilot.albedo_color.r>.96,"电台先亮红灯")
	set3d.pose(13.77,true)
	check(not phone.finger.visible and phone.digits.text=="573","减弱动态仍读得到号码")
	set3d.pose(56.16)
	check(set3d.badge.clamped and set3d.badge.palm.visible,"摘牌前手先接近")
	set3d.pose(57.48)
	check(not set3d.badge.clamped and set3d.badge.reach>.98,"松夹后牌在手里")
	set3d.pose(59.93)
	check(set3d.badge.clamped and set3d.badge.position.distance_to(set3d.milo.spine.global_position)<.42,"单牌留在米洛胸前")
	set3d.pose(8.9)
	check(not phone.visible and not set3d.cuff.visible,"倒回报号前不留手或电话")

func run()->void:
	var set3d:=Stage.new()
	root.add_child(set3d)
	_dial(set3d)
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	var photos:=DisplayServer.get_name()!="headless" and not folder.is_empty()
	if photos:
		var view:=TextureRect.new()
		view.texture=set3d.get_texture()
		view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		view.position=Vector2(0,100)
		view.size=Vector2(1600,660)
		root.add_child(view)
		check(DirAccess.make_dir_recursive_absolute(folder)==OK,"创建试镜目录")
	var times:=[4.51,5.32,6.43,7.85,9.86,10.18,10.99,11.55,12.18,13.41,14.17,15.38,16.48,18.16,19.1,22.83,24.,26.44,29.4,30.14,32.51,35.84,40.6,43.21,45.2,49.7,52.81,53.58,55.7,56.64,57.92,58.98,59.67]
	for time in times:
		set3d.pose(time)
		check(set3d.milo.head.global_position.is_finite() and set3d.camera.transform.is_finite(),"相机与面部姿态 "+str(time))
		check(set3d.rail.position.distance_to(set3d.vic.joints.Hand1.global_position)<.001,"炮口跟腕关节 "+str(time))
		var lens:=set3d.camera.transform
		var hand:Vector3=set3d.vic.joints["Hand-1"].global_position
		set3d.pose(time)
		check(lens.is_equal_approx(set3d.camera.transform) and set3d.vic.joints["Hand-1"].global_position.distance_to(hand)<.0001,"重复进镜没有累计位移 "+str(time))
		if photos:
			await process_frame
			await RenderingServer.frame_post_draw
			var path:=folder.path_join("%04d.png"%roundi(time*10))
			check(root.get_texture().get_image().save_png(path)==OK,"保存机位")
	set3d.queue_free()
	await process_frame
	print("Inspection shed · ",times.size()," marks · ",checks," checks · ",failed," failed")
	quit(int(failed>0))
