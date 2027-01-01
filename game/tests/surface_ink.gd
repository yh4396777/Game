extends "res://tests/production_ui.gd"
## 从游戏视口取墨色。保留背景、按钮、光照、阴影与排版，另拍一帧去字，
## 只采真正落笔的像素。脚本字与物件烫印另看对应的实机图。
const Keys=["font_color","font_shadow_color","font_outline_color","font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_disabled_color"]
var live:=false
var part:=""
var _out:=""
var _rows:=PackedStringArray()
var _pages:=0
var _sampled:=0
var _readable:=0
var _texels:=0

func _style(node:Control)->String:
	if node is Label: return "font_color"
	if node.disabled: return "font_disabled_color"
	if node.button_pressed: return "font_pressed_color"
	if node.is_hovered(): return "font_hover_color"
	if node.has_focus(): return "font_focus_color"
	return "font_color"

func _controls(parent:Node,rows:Array,clip:Rect2)->void:
	for c in parent.get_children():
		if not c is CanvasItem or not c.is_visible_in_tree() or c.is_queued_for_deletion(): continue
		var frame:=clip
		if c is Control and c.clip_contents: frame=clip.intersection(c.get_global_rect())
		if (c is Button or c is Label) and c.text.strip_edges()!="":
			var style:=_style(c)
			var ink:Color=c.get_theme_color(style)
			var px:int=c.get_theme_font_size("font_size")
			var face:Font=c.get_theme_font("font")
			var area:Rect2=c.get_global_rect().intersection(frame)
			if area.has_area() and ink.a>0.:
				var tone:Color=c.get_theme_color("font_shadow_color") if c is Label else Color.TRANSPARENT
				if ink.get_luminance()<.48: check(tone.a<.01,"暗墨带投影 "+part+" "+c.text)
				var overrides:={}
				for k in Keys:
					if c.has_theme_color_override(k): overrides[k]=c.get_theme_color(k)
				rows.append({"node":c,"ink":ink,"style":style,"px":px,"area":area,"face":face.get_font_name(),"old":overrides})
		_controls(c,rows,frame)

func _contrast(a:Color,b:Color)->float:
	var x:=a.srgb_to_linear().get_luminance()
	var y:=b.srgb_to_linear().get_luminance()
	return (maxf(x,y)+.05)/(minf(x,y)+.05)

func _crop(row:Dictionary,front:Image,back:Image)->void:
	var transform:=Vector2(back.get_size())/Vector2(1600,900)
	var r:Rect2=row.area
	var box:=Rect2i((r.position*transform).floor(),(r.size*transform).ceil()).intersection(Rect2i(Vector2i.ZERO,back.get_size()))
	var ratios:=PackedFloat32Array()
	var tint:Color=row.ink
	for y in range(box.position.y,box.end.y,2):
		for x in range(box.position.x,box.end.x,2):
			var bg:=back.get_pixel(x,y)
			var fg:=front.get_pixel(x,y)
			# 只取字心，滤掉阴影、动态场景的细微色差与远处抗锯齿。
			if absf(fg.r-tint.r)+absf(fg.g-tint.g)+absf(fg.b-tint.b)>.42: continue
			if absf(fg.r-bg.r)+absf(fg.g-bg.g)+absf(fg.b-bg.b)<.10: continue
			ratios.append(_contrast(tint,bg))
	if ratios.size()<4: return
	ratios.sort()
	var low:=ratios[floori(ratios.size()*.1)]
	_texels+=ratios.size()
	var limit:=3. if row.style=="font_disabled_color" else 4.5
	_rows.append("%s\t%s\t%s\t%s\t%d\t%.2f\t%d\t%s"%[part,row.face,tint.to_html(false),row.style,row.px,low,ratios.size(),row.node.text.replace("\n","/")])
	check(low>=limit,"%s %s %s %.2f"%[part,row.node.text,row.style,low])
	_readable+=1

func _picture_pair(page:String,node:Node)->void:
	_pages+=1
	if not node:
		check(false,"没有画面 "+page)
		return
	part=page
	var rows:=[]
	if live:
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
	_controls(node,rows,Rect2(0,0,1600,900))
	_sampled+=rows.size()
	if not live: return
	var front:=root.get_texture().get_image()
	check(front.save_png(_out.path_join(page+".png"))==OK,"留图 "+page)
	for item in rows:
		for key_name in Keys: item.node.add_theme_color_override(key_name,Color.TRANSPARENT)
	await process_frame
	await RenderingServer.frame_post_draw
	var back:=root.get_texture().get_image()
	for item in rows:
		for key_name in Keys:
			if item.old.has(key_name): item.node.add_theme_color_override(key_name,item.old[key_name])
			else: item.node.remove_theme_color_override(key_name)
		_crop(item,front,back)

func _round(mode:String)->bool:
	_reset()
	g._apply_access({"show_keys":false,"large":mode.begins_with("large"),"ink":mode.ends_with("ink"),"quiet_motion":true})
	g.world.markers=false
	g.panel.instant=true
	var s=g.s
	s.flow.flags.sale_days=1
	s.inv.opening_kit=false
	g._sync(true)
	for screen in ["pause","settings","access","sound","help","journal","sleep","shutter","mobile","pack"]:
		g.show_page(screen)
		check(g.panel.page==screen,screen+" 入口")
		await _picture_pair(mode+"-"+screen,g.panel)
		g.panel.clear()
	var id:=_build_at("stove",1164)
	_at(1164)
	var f=s.facilities
	s.power.energy=4
	g.show_page("facilities","use:"+id)
	await _picture_pair(mode+"-stove",g.panel)
	check(f.start(s,id,"bread",supply(C.LINES.bread[0]))=="","投料")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	await _picture_pair(mode+"-tray",g.panel)
	hit("facility/claim:"+id)
	for kind in ["grain","grain","energy"]: check(s.inv.add(kind,"kitchen",60,"前街")!="","备 "+kind)
	hit("facility/auto_open:"+id)
	await _picture_pair(mode+"-blank",g.panel)
	_number(5)
	await _picture_pair(mode+"-ready",g.panel)
	key(KEY_ESCAPE)
	g.panel.clear()
	_at(624)
	var ship:String=s.inv.add("glass_ship","bag",75,"开店")
	var trip=preload("res://tests/pilot_approach.gd")
	if not trip.visit(g,"T"): return false
	await _picture_pair(mode+"-wharf",g.panel)
	if not trip.meet(g): return false
	await _picture_pair(mode+"-buyer",g.panel)
	if not trip.offer(g,ship): return false
	await _picture_pair(mode+"-cash",g.panel)
	check(not g.panel._choices and g.panel.card.trade.quote.row.uid==ship,"栈桥只递原物，无遥控运单")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	if not trip.visit(g,""): return false
	s.day.shop="closed"
	s.market.day_start=s.day.cash
	s.day.post(28,"零售","热面包","bread",2)
	s.day.post(-15,"采购","盐")
	s.flow.close(s)
	g.show_page("report")
	await _picture_pair(mode+"-receipt",g.panel)
	hit("ack")
	return true

func run()->void:
	live=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	_out=OS.get_environment("FOG_TRAIL_SHOTS")
	if live:
		if _out=="": _out=OS.get_environment("APPDATA").path_join("ink")
		DirAccess.make_dir_recursive_absolute(_out)
	_rows.append("页面\t字族\t颜色\t状态\t字号\t对比度P10\t采样\t文字")
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large","ink","large-ink"]:
		check(await _round(mode),"完成 "+mode)
	if live:
		var file:=FileAccess.open(_out.path_join("ink.tsv"),FileAccess.WRITE)
		file.store_string("\n".join(_rows))
		file.close()
		check(_readable>=_sampled*.72,"大部分字心得到实际底色")
	check(_pages==72 and _sampled>420,"完成四套相同路径")
	g.queue_free()
	await process_frame
	print("Surface ink ",checks," checks, ",_pages," views, ",_sampled," text controls, ",_readable," sampled, ",_texels," pixels, ",errors," failed")
	quit(int(errors>0))
