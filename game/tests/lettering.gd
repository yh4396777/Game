extends SceneTree
## 只允许有手写稿的局部换字。直接用游戏的纸张、译文、控件和字号出图。
const T=preload("res://ui/theme.gd")
const Milo=preload("res://ui/milo_sketch.gd")
const Ward=preload("res://ui/ward_sheet.gd")
const Notice=preload("res://ui/pickup_form.gd")
const Post=preload("res://ui/postbag.gd")
var checks:=0
var failed:=0
var canvas:=Control.new()
var kind:=0
var cn:=false
var large:=false

func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		push_error(description)
		failed+=1

func piece(font:Font,words:String,px:int,room:float)->void:
	for j in words.length():
		check(font.has_char(words.unicode_at(j)),words[j]+" 未写入 "+font.get_font_name())
	var extent:=font.get_string_size(words,0,-1,px)
	check(extent.x>0 and extent.x<=room,"%s 越过纸边 %.1f / %.1f"%[words,extent.x,room])

func _initialize()->void:
	go.call_deferred()

func render()->void:
	var area:=root.get_visible_rect()
	canvas.draw_rect(area,Color("182023"))
	var frame:=Rect2(area.get_center()-Vector2(413,272),Vector2(826,544))
	if kind==0: Ward.draw_sheet(canvas,true,frame,large,large,cn)
	elif kind==1: Milo.manual(canvas,frame,false,cn)
	elif kind==2: Notice.draw_sheet(canvas,true,frame,large,large,cn)
	else:
		canvas.draw_set_transform(frame.position+Vector2(28,21))
		Post._photo(canvas,true,true)
		canvas.draw_set_transform(Vector2.ZERO)
		var base:=frame.position+Vector2(300,63)
		for line in ["港区日志    老雷的店","补到  5  件","0123456789","Vic Rane      573-0914","打错了。岚姨　第四晚","拇指先松。纸没响。"]:
			canvas.draw_string(T.LEI,base,line,0,-1,40,T.PAPER)
			base.y+=65
		canvas.draw_string(T.MILO,base,"米洛    Milo    右手    2082",0,-1,40,T.PAPER)

func go()->void:
	piece(T.LEI,"补到 0123456789 件 —",39,580)
	piece(T.LEI,"港区日志",48,321)
	piece(T.LEI,"老雷的店",36,170)
	piece(T.LEI,"Vic Rane",46,244)
	piece(T.LEI,"MOM",57,195)
	piece(T.LEI,"妈",46,80)
	piece(T.LEI,Ward.NUMBER,34,197)
	piece(T.LEI,"Shop    573-0914",39,452)
	piece(T.LEI,"打错了",32,282)
	piece(T.LEI,"Wrong number",32,282)
	piece(T.LEI,"岚姨　　第四晚",36,655)
	piece(T.LEI,"Aunt Lan     /     Night four",36,655)
	piece(T.LEI,"拇指先松。纸没响。",35,710)
	piece(T.LEI,"Thumb first. The paper stayed quiet.",35,710)
	piece(T.MILO,"米洛",43,190)
	piece(T.MILO,"Milo",43,190)
	piece(T.MILO,"右手    2082",34,393)
	piece(T.MILO,"Right hand      2082",34,393)
	piece(T.ALBUM,"新家",39,143)
	piece(T.ALBUM,"十六号",39,143)
	for face in [T.LEI,T.ALBUM,T.MILO]:
		check(not face.has_char("铺".unicode_at(0)),"手写短句不冒充通用字体")
	if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
		canvas.draw.connect(render)
		root.add_child(canvas)
		var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
		if folder=="": folder=ProjectSettings.globalize_path("user://hands")
		DirAccess.make_dir_recursive_absolute(folder)
		for index in 4:
			kind=index
			for option in (1 if index==3 else 4):
				large=option>=2
				cn=option%2==1
				canvas.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				var path:=folder.path_join(["ward","milo","notice","marks"][kind]+("-cn" if cn else "-en")+("-large" if large else "")+".png")
				check(root.get_texture().get_image().save_png(path)==OK,path)
	canvas.free()
	print("Lettering · ",checks," checks, ",failed," failed")
	quit(int(failed>0))
