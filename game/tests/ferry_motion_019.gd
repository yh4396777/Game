extends "res://tests/district_depth_019.gd"
## Recreate the first alert on the restaurant deck, including the frames
## immediately following key release. Use -- --reel for a 30 fps inspection.
var clip:=""
var frames:=0

func capture()->void:
	if not clip: return
	await process_frame
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_jpg(clip.path_join("walk%04d.jpg"%frames),.97)==OK,"capture")
	frames+=1

func play()->void:
	if DisplayServer.get_name()!="headless" and "--reel" in OS.get_cmdline_user_args():
		clip=OS.get_environment("APPDATA").path_join("frames")
		DirAccess.make_dir_recursive_absolute(clip)
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	setup(s,4)
	verify(s.enter("walk_factory")=="","enter")
	g._sync(true)
	var k=g.world.building.keeper
	for i in 181:
		g.step(1./60.,int(i<141))
		if i%2: await capture()
	verify(s.harbor.area=="ferry","arrival")
	var held:=0
	var peak:=0.
	var recovery:=0.
	var release:=0
	var alerts:=0
	for i in 150:
		var move:int=int(s.feet.x<695. and i<60)
		if alerts==24: key(g,KEY_SPACE)
		g.step(1./60.,move)
		if move: held+=1
		else:
			release+=1
			if release<=18:
				peak=maxf(peak,k.steps.carry)
				verify(k.steps.carry>=0. and k.steps.carry<=32.1,"pelvis within support")
				verify(k.spine.rotation.z<.21,"no waist fold")
			elif release==23: recovery=absf(k.hips.position.x)
		if s.run.danger(s) or alerts:
			alerts+=1
			if alerts==1:
				await shot("braking")
				verify(k.steps.carry>15. and minf(k.steps.up.x,k.steps.up.y)<.5,"advance over the planted foot")
			if alerts==18: await shot("guard")
		if i%2: await capture()
	verify(held>40 and alerts>=24 and peak>16. and recovery<.5,"release and settle")
	verify(s.run.health==3,"evade")
	print("Peak pelvis travel ",peak," of 461, remaining ",recovery,"; ",held," frames to release")
	g.queue_free()
	await process_frame
	print("Ferry motion ", count," checks, ",failed," failed")
	quit(int(failed>0 or count<40))
