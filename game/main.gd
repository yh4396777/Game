extends Node2D
const SpringJaw=preload("res://ui/spring_jaw.gd")
## The sole scene controller. Views dispatch intent. Clocks run only here.
const KeyMap=preload("res://ui/keymap.gd")
const Locomotion=preload("res://world/locomotion.gd")
const Session = preload("res://core/session.gd")
const Workshop = preload("res://shop/workshop.gd")
const Sites = preload("res://shop/placement.gd")
const T = preload("res://ui/theme.gd")
const KEYS := {KEY_M:"atlas",KEY_A:"left",KEY_D:"right",KEY_W:"up",KEY_S:"down",KEY_E:"use",KEY_B:"bag",
	KEY_SPACE:"evade",KEY_K:"pulse",KEY_P:"mobile",KEY_J:"bulletin",KEY_Q:"call",KEY_L:"light",KEY_F:"light",KEY_R:"echo",KEY_T:"clock",KEY_C:"camera",KEY_TAB:"bag",KEY_H:"markers",KEY_CTRL:"sneak",KEY_F1:"help",KEY_ESCAPE:"back"}
const Phone = preload("res://shop/terminal.gd")
var voice=preload("res://core/voice.gd").new()
const Pages=preload("res://ui/storefront.gd")
const Actions=preload("res://ui/store_actions.gd")
const Threshold=preload("res://world/threshold.gd")
const Handset=preload("res://ui/handset.gd")
var record_desk=preload("res://ui/record_desk.gd").new()
var beat_hud=preload("res://ui/beat_hud.gd").new()
var s = Session.new()
var saves = preload("res://core/save_store.gd").new()
var world = preload("res://world/map.gd").new()
var audio = preload("res://world/sound.gd").new()
var beam = preload("res://world/beam.gd").new()
var halls = preload("res://world/halls.gd").new()
var work_action = preload("res://world/station_action.gd").new()
var hud = preload("res://ui/hud.gd").new()
var opening = preload("res://ui/opening.gd").new()
var film=preload("res://ui/last_cigar.gd").new()
var overnight=preload("res://world/overnight.gd").new()
var _film_done:=false
var _bedroom_cut:=preload("res://ui/bedroom_cut.gd").new()
var prologue = preload("res://ui/prologue.gd").new()
var _has_resume:=false
var _title_slots:=false
var _launch_warning:=""
var _stored_turn:={}
var panel = preload("res://ui/panels.gd").new()
var layout = preload("res://ui/placement.gd").new()
var overlay := CanvasLayer.new()
var _night_frame := preload("res://world/night_frame.gd").new()
var _scene_ui:=Node2D.new()
var grip:=preload("res://ui/shop_hands.gd").new()
var _notice_layer:=Node2D.new()
var notice=preload("res://ui/notice.gd").new()
var _notice_area:=Rect2()
var _overhead_notice:=false
var countdown := 0.0
var autosave := 0.0
var paused := false
var focus_lost := false
var sandbox := false
var _loaded := false
var _auto_failure := false
var _holding_surface := false
var _use_held:=0
var harbor_cursor:=preload("res://ui/cursor.gd").new()
var _sneak_pending:=false
var field_wheel=preload("res://ui/field_wheel.gd").new()
var _saved_settings := {}
var _preferences=preload("res://core/preferences.gd").new()
var _previous := ""
var _arrival_bell := false
var _closing:=false
var _container := ""
var _inspected := ""
var _yard_breach:=preload("res://raid/yard_breach.gd").new()
var _bag_source := {}
var _echo_source := {}

var keepsake_audio:=preload("res://world/keepsake_audio.gd").new()

func _ready() -> void:
	add_child(keepsake_audio)
	sandbox = sandbox or (OS.is_debug_build() and OS.get_cmdline_user_args().has("--test"))
	for key in KEYS:
		var name_id: String = "harbor_"+KEYS[key]
		if not InputMap.has_action(name_id):
			InputMap.add_action(name_id)
			var ev := InputEventKey.new()
			ev.keycode = key
			InputMap.action_add_event(name_id,ev)
	var state: Dictionary = {} if sandbox else saves.load_latest()
	if not s.restore(state):
		if not state.is_empty():
			saves.warning = "库存存档无效，未覆盖原档"
		s = Session.new()
		s.start(2 if sandbox else randi())
	else:
		_saved_settings = state.get("settings",{})
		if state.get("reading") is Dictionary: _stored_turn=state.reading
		_has_resume=true
	if not sandbox:
		var local:Dictionary=_preferences.read()
		_saved_settings.merge(local.get("options",{}),true)
		s.inv.window_layout.merge(local.get("layout",{}),false)
	add_child(world)
	world.setup(s)
	add_child(halls)
	halls.request.connect(command)
	halls.footfall.connect(_footfall)
	if DisplayServer.get_name()!="headless": world.closeup.prewarm()
	world.arrived.connect(interact)
	world.markers = _saved_settings.get("markers",true)
	world.quiet = _saved_settings.get("quiet",false)
	add_child(audio)
	world.closeup.rolling.connect(audio.cue.bind("shutter"))
	world.player.planted.connect(_footfall)
	if _saved_settings.has("volumes"):
		for n in mini(audio.levels.size(),_saved_settings.volumes.size()):
			audio.volume(n,float(_saved_settings.volumes[n]))
	add_child(overlay)
	overlay.add_child(_bedroom_cut)
	overlay.add_child(_scene_ui)
	_scene_ui.add_child(beam)
	_scene_ui.add_child(beat_hud)
	beat_hud.setup(self)
	_scene_ui.add_child(grip)
	_scene_ui.add_child(hud)
	hud.setup(s,world)
	hud.command.connect(command)
	overlay.add_child(field_wheel)
	overlay.add_child(prologue)
	prologue.act.connect(_lesson)
	overlay.add_child(opening)
	opening.choose.connect(_title_action)
	opening.moved.connect(audio.focus_tick)
	overlay.add_child(panel)
	panel.setup(s,audio)
	panel.store = saves
	_apply_access(_saved_settings)
	panel.command.connect(command)
	panel.preview.connect(world.closeup.select_item)
	overlay.add_child(record_desk)
	record_desk.setup(self)
	overlay.add_child(layout)
	layout.setup(self)
	overlay.add_child(_notice_layer)
	overlay.add_child(overnight)
	film.doorway=audio.doorway
	if "rain" in film: film.rain=audio._players.rain
	overlay.add_child(film)
	add_child(harbor_cursor)
	film.finished.connect(_after_film)
	_notice_layer.add_child(notice)
	world._curtain.visibility_changed.connect(_sync_transition)
	get_window().size_changed.connect(_window_resized)
	_loaded = true
	_sync()
	_launch_warning=saves.warning
	if not sandbox:
		show_title()
		if not saves.terminal.is_empty():
			s.ending=saves.terminal.duplicate(true)
			_leave_title()
			show_page("end")

func _window_resized() -> void:
	if _night_frame.expanded: _night_frame.resize(self)

func _exit_tree() -> void:
	_night_frame.restore(get_window())

func show_title() -> void:
	_film_done=false
	_bedroom_cut.hide()
	_title_slots=false
	panel.clear()
	world.hide()
	_night_frame.sync(self)
	world.process_mode=Node.PROCESS_MODE_DISABLED
	beam.hide()
	hud.hide()
	prologue.hide()
	notice.hide()
	keepsake_audio.suspend(true)
	audio.title_mode(true)
	opening.present(_has_resume,_title_slots,panel.large_type,panel.quiet_motion)

func _leave_title() -> void:
	if not opening.visible: return
	opening.close()
	beam.show()
	panel.clear()
	world.show()
	hud.show()
	world.process_mode=Node.PROCESS_MODE_INHERIT
	keepsake_audio.suspend(focus_lost or paused)
	audio.title_mode(false)
	_sync(true)

func _title_action(id: String) -> void:
	if not opening.visible or film.visible: return
	match id:
		"resume":
			if not _has_resume: return
			_leave_title()
			if _launch_warning!="":
				_save_failure(_launch_warning)
				_launch_warning=""
			elif not s.flow.report.is_empty(): show_page("report")
			elif s.day.pressure>=5: show_page("end")
			elif s.coast.landing!="": show_page("quay")
			elif s.trade.serving:
				panel.reopen_speech(_stored_turn,show_page)
				_stored_turn={}
			# Never advance a saved night until the player explicitly resumes.
			elif s.away() or s.day.shop=="open": command("pause")
			else: checkpoint()
		"begin":
			if _has_resume or _launch_warning!="": show_page("reset","title")
			else: command("new")
		"load_menu": show_page("load_menu")
		"settings": show_page("settings")
		"exit_game":
			if not OS.has_feature("web") and not sandbox: get_tree().quit()
			else: opening.reveal()

func _after_film()->void:
	if not opening.visible: return
	_film_done=true
	audio.suspend(false)
	command("new")
	if not opening.visible and film.elapsed>=film.DURATION and not film.quiet:
		_bedroom_cut.reveal()

func _lesson(id: String) -> void:
	if not prologue.active(s) or opening.visible or panel.visible or layout.visible or paused or focus_lost: return
	match id:
		"skip":
			prologue.finish(s)
			checkpoint()
		"stairs": world.stairs(-1)
		"bag": command("bag")
		"book","till":
			if world.nearby()==id: interact(id)
			else: world.request(id)

func _footfall() -> void:
	audio.footfall(world.stair != 0, world.quiet)
	if world.street.visible and not world.stair and (not s.harbor.roaming or s.harbor.trail.at==s.harbor.trail.HOME): s.harbor.lines.listen(self,true)

func _save_failure(reason: String) -> void:
	if overnight.visible: overnight.finish(self)
	if s.flow.modern and s.trade.serving:
		var place:Dictionary=panel.speech_position()
		if place: _stored_turn=place
	_closing=false
	_auto_failure=true
	_freeze(true)
	show_page("save_error","请检查保存位置能否写入。" if reason in ["",saves.RETRY] else reason)

func _leave_save_failure() -> void:
	_auto_failure=false
	# 打烊报告会拦下暂停菜单，不能靠退出暂停菜单来恢复场景。
	if s.flow.modern and not s.flow.report.is_empty():
		_freeze(false)
		show_page("report")
	elif s.flow.modern and s.trade.serving:
		_freeze(false)
		panel.reopen_speech(_stored_turn,show_page)
		_stored_turn={}
	else:
		show_page("pause")

func _end_run() -> void:
	audio.end_run()
	_has_resume=false
	_auto_failure=false
	_save_preferences()
	if not sandbox and not saves.seal(s.ending):
		_save_failure("终局尚未写入。请检查磁盘，然后重试。")
		return
	if layout.visible: layout.end()
	if halls.visible: halls.leave()
	record_desk.hide()
	panel.sale_ids.clear()
	notice.hide()
	_freeze(true)
	show_page("end")

func _save_preferences() -> void:
	if not sandbox and _loaded and not _preferences.store(_options(),s.inv.window_layout):
		toast("界面设置未能保存。")

func checkpoint() -> void:
	_save_preferences()
	if not s.ending.is_empty():
		if not sandbox and _loaded and not opening.visible and panel.page!="end": _end_run()
		return
	if sandbox or not _loaded or opening.visible or saves.auto_blocked() or _auto_failure: return
	if not saves.save(_snapshot()):
		_save_failure(saves.warning)
	autosave = 0.0

func _notification(what: int) -> void:
	if not _loaded or sandbox: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_background(true)
		checkpoint()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_background(false)
	elif what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED]:
		checkpoint()

func _background(lost: bool) -> void:
	if lost:
		if record_desk.visible: record_desk.interrupt()
		grip.cancel(self)
		world.gate_work={}
		if panel.page=="lock" and panel.get_child_count()>0: panel.get_child(0).release_lock()
		if panel.page=="desk" and panel.card and panel.card.has_meta("radio_deal"):
			panel.card.get_meta("radio_deal").interrupt()
		if panel.page=="hands" and panel.get_child_count()>0 and panel.get_child(0).has_method("interrupt"):
			panel.get_child(0).interrupt()
		if panel.page in ["family_print","pickup_visit"]: panel.get_child(0).put_down()
		if panel.page=="retreat" and panel.arg=="crates" and panel.card.has_node("CabDoor"):
			panel.card.get_node("CabDoor").release()
		if panel.salvage: panel.salvage.cancel()
		if panel.card is SpringJaw: panel.card.interrupt()
		if panel.page=="neighbours" and panel.card and panel.card.has_meta("trace_desk"):
			panel.card.get_meta("trace_desk").interrupt()
		if panel.page=="barrier": panel.card.cancel()
		if panel.antique: panel.antique.interrupt()
		panel.look.finish(panel)
		if panel.counter_tools: panel.counter_tools.interrupt()
		if panel.page=="market" and panel.arg.begins_with("freight") and panel.card and panel.card.has_meta("freight_surface"):
			panel.card.get_meta("freight_surface").interrupt()
		_use_held=0
		_sneak_pending=false
		for action in ["harbor_left","harbor_right","harbor_run","harbor_sprint"]:
			Input.action_release(action)
		field_wheel.cancel()
		world.cancel_walk()
	if lost==focus_lost: return
	if panel.page=="field_detail" and panel.get_child_count()>0:
		var detail:=panel.get_child(0)
		if detail.has_method("suspend"): detail.suspend(lost)
	focus_lost=lost
	if record_desk.visible and record_desk.needle.pending: record_desk.needle.sync(record_desk)
	keepsake_audio.suspend(lost or paused or opening.visible)
	if overnight.visible:
		audio.suspend(lost)
		world.process_mode=Node.PROCESS_MODE_DISABLED if lost else Node.PROCESS_MODE_INHERIT
		return
	if lost: s.harbor.city.cancel()
	if opening.visible:
		if film.visible: film.suspend(lost)
		else: audio.suspend(lost)
		return
	if lost:
		if paused or panel.page=="end": return
		# 翻页、拉铃和退票由原物的 suspend 收手。回来时不替玩家选立场。
		# Keep the actual container and its selected item on the stack. Losing
		# focus cancels a drag, never the player's independent pause reason.
		if panel.card is SpringJaw or (panel.page=="market" and panel.arg.begins_with("freight")) or (panel.page=="night" and panel.arg in ["","filter"] and panel.card and panel.card.name=="NightThreshold") or panel.page in preload("res://ui/handset.gd").PAGES or panel.page in ["report","pack","family_print","field_detail","field_talk","pickup_visit","inspect","echo","lock","radio","trunk","hold","desk","hands","sew","foley","parcel","vitrine","neighbours","quay","pilot","listening","salvage","stall_talk","street_talk"]:
			_holding_surface=true
			panel.process_mode=Node.PROCESS_MODE_DISABLED
			audio.suspend(true)
			world.process_mode=Node.PROCESS_MODE_DISABLED
		else: command("pause")
	elif _holding_surface:
		_holding_surface=false
		panel.process_mode=Node.PROCESS_MODE_INHERIT
		_freeze(paused)

func _sync(reset := false) -> void:
	if reset:
		grip.cancel(self)
		world.closeup.leave_desk()
		field_wheel.cancel()
	if reset:
		world.gate_work={}
		if panel.get_meta("basket_session",0)!=s.get_instance_id():
			panel.set_meta("basket_session",s.get_instance_id())
			panel.set_meta("cart",[])
			panel.set_meta("catalog_page",0)
			panel.set_meta("supplier_index",-1)
		if work_action.active: work_action.finish(self,false)
		_bag_source={}
		_echo_source={}
	if reset or not voice.tracked_session: voice.observe(s)
	_night_frame.sync(self)
	world.refresh(reset)
	_sync_transition()
	audio.scene(s.away(),s.day.hour>=18)
	hud.refresh(panel.visible,panel.page)

func _sync_transition() -> void:
	_night_frame.sync(self)
	if overnight.visible:
		_scene_ui.hide()
		_notice_layer.hide()
		return
	# 只收起场景上的信息，保留各按钮原有的解锁状态和提示的剩余阅读时间。
	# 同层连街只有来路侧的阴影。手电、滤罐和背包在经过门楣时保持可见。
	_scene_ui.visible=not world.transitioning() or (world.passage.continuous and not is_instance_valid(world._insert))
	_notice_layer.visible=_scene_ui.visible or panel.visible or layout.visible

func _remark(id: String,reason := "") -> void:
	var phrase: String=voice.take(s,id)
	if phrase!="": toast((reason+"　" if reason!="" else "")+phrase)
	elif reason!="": toast(reason)

func toast(text: String,above:=false) -> void:
	if text.is_empty() or _auto_failure and panel.page=="save_error": return
	_overhead_notice=above
	_place_notice(text,_notice_region())
	_sync_transition()
	notice.show()
	countdown=maxf(2.4,text.length()*.09)

func _notice_region() -> Rect2:
	var region:=Rect2(62,591,1476,150) if s.flow.modern else Rect2(62,644,1476,204)
	if Session.Air.active(s): region=Rect2(62,75,1476,125) if _overhead_notice else Rect2(62,520,1476,150)
	if panel.visible or layout.visible:
		region=Rect2(64,44,1472,134)
		if panel.page=="pack" and panel.pack and panel.pack.in_container():
			return Rect2(62,78,1476,82)
		# 手机可拖动，没有常规卡片。在机身外留白较多的一侧放提示。
		if panel.visible and s.flow.modern and panel.page in Handset.PAGES:
			for child in panel.get_children():
				if child is Handset and child.is_visible_in_tree() and not child.is_queued_for_deletion():
					var body:Rect2=child.bezel.get_global_rect()
					var left:=body.position.x
					var right:=1600.-body.end.x
					return Rect2(58. if left>=right else body.end.x+46.,208,maxf(left,right)-104.,604)
		if panel.visible and is_instance_valid(panel.card):
			if panel.card.has_meta("notice_region"): return panel.card.get_meta("notice_region")
			var rect: Rect2=panel.card.get_rect()
			if rect.position.x>=425: region=Rect2(58,208,rect.position.x-104,604)
			elif rect.end.y<=780: region=Rect2(62,rect.end.y+12,1476,844-rect.end.y)
			elif rect.position.y<134: region=Rect2(62,20,1476,70)
	return region

func _place_notice(text:String,region:Rect2) -> void:
	_notice_area=region
	var bottom:=741. if s.flow.modern and not panel.visible else 851.
	notice.note(text,region,bottom)

func farewell(who:String,body:String)->void:
	if body.is_empty() or panel.visible or _auto_failure: return
	notice.farewell(who,body,panel.speaker)
	_sync_transition()
	countdown=clampf(body.length()*.128,2.6,7.)


func _process(delta: float) -> void:
	if not _loaded: return
	var axis:=int(Input.is_action_pressed("harbor_right"))-int(Input.is_action_pressed("harbor_left"))
	var mode:=Locomotion.WALK
	if Input.is_action_pressed("harbor_sprint"): mode=Locomotion.SPRINT
	elif not axis or Input.is_action_pressed("harbor_run"): mode=Locomotion.RUN
	step(delta,axis,mode)

func step(delta: float, axis := 0, mode:=Locomotion.RUN) -> void:
	if overnight.visible:
		if not focus_lost: overnight.advance(self,delta)
		return
	_sync_transition()
	if countdown > 0 and notice.is_visible_in_tree():
		var region:=_notice_region()
		if not notice.line and region!=_notice_area: _place_notice(notice.text,region)
		countdown -= delta
		if countdown <= 0: notice.hide()
	if film.visible:
		film.advance(delta)
		return
	if not focus_lost:
		_bedroom_cut.advance(delta,axis!=0 or panel.visible or world.goal!="" or s.flow.stage!="intro")
	if opening.visible or paused or focus_lost or field_wheel.visible or s.day.pressure >= 5: return
	if not s.ending.is_empty():
		_end_run()
		return
	if s.coast.landing!="" or panel.page=="pilot":
		if not panel.visible and s.coast.landing!="": show_page("quay")
		return
	if _closing:
		world.update_view(delta,false)
		audio.exposure(world.closeup.exposure)
		audio.sync(s,world,"")
		if world.closeup.shutter_down():
			_closing=false
			show_page("report")
		return
	if world.closeup.next_visit!="" and not panel.visible:
		_wait_at_counter(delta,axis)
		return
	if world.building.opening.scene=="well": axis=0
	elif axis!=0 or panel.visible: world.building.opening.stop()
	keepsake_audio.advance(self,delta)
	if record_desk.visible: return
	if not s.flow.modern: prologue.sync(self,delta)
	if s.run.carrying(): axis=0
	world.building.keeper.examining=panel.page in ["inspect","lock","radio","trunk","echo"]
	halls.actor.examining=world.building.keeper.examining
	world.building.keeper.study_kind=s.inv.items.get(panel.arg,{}).get("kind",panel.page) if world.building.keeper.examining else ""
	halls.actor.study_kind=world.building.keeper.study_kind
	if world.gate_work and (axis or world.goal!="" or panel.visible or layout.visible): world.gate_work={}
	var at_gate:bool=not world.gate_work.is_empty()
	var searching:bool=panel.visible and panel.page=="pack" and panel.pack and panel.pack.in_container()
	var working: bool=work_action.advance(self,delta)
	if working:
		pass # The clip has advanced the hall or the shop actor once.
	elif halls.visible:
		halls.tick(delta,axis,panel.visible,mode)
	elif not panel.visible and not layout.visible:
		# 行走前扣本帧的空气。楼梯、站台、出入口即使在移动回调中换区，也不会跳过耗时。
		var running:bool=world._moving and (axis!=0 or world.destination>=0) and not world.stair and not world.quiet
		if Session.Air.active(s) and not world.transitioning() and s.run.breathe(Session.Air.cost(s,delta,mode,running)):
			world.quiet=false
			Actions.done(self,s.finish(false),true)
			return
		if at_gate:
			world._moving=false
			world.player.pose(world.facing,false)
			world.player.travel("reach",0)
		else: world.navigate(delta,axis,world.quiet,mode)
		if world.road_seam:
			world.road_seam=false
			if s.harbor.trail.road.get("index",0)%10==0: checkpoint()
		if s.away() and axis and not world.gate_work:
			var passage:String=s.harbor.Passages.through(world,axis)
			if passage!="":
				# Clamp a long frame to the threshold before the same proximity
				# validation as E. Never take a shortcut from another floor.
				var gate_x:float=world.places[passage][0]
				s.feet.x=clampf(s.feet.x,gate_x-44.,gate_x+44.)
				_crossing(passage)
				return
		if world.street.visible and (not s.harbor.roaming or s.harbor.trail.at==s.harbor.trail.HOME): s.harbor.lines.listen(self,false)
		if s.away():
			var line:String=s.records.pass_by(s)
			if line!="": toast(line)
	else:
		world.player.pose(world.facing,false)
	var can_speak:bool=not s.away() and not (panel.visible or layout.visible or halls.visible or notice.visible or working or _arrival_bell)
	if s.flow.modern and s.trade.dialogue_pending(): can_speak=false
	var remark:=""
	if s.flow.modern and can_speak and voice.quiet<=0.:
		remark=s.body.remark(s.day.day,s)
		if remark!="": voice.quiet=5.
	var moving:bool=can_speak and remark=="" and world._moving and not world.quiet
	var walking:String=voice.move_line(s,delta,moving,false)
	if remark=="": remark=walking
	if remark!="":
		toast(remark)
		if s.flow.modern: checkpoint()
	# 个人背包仍可停表整理。在现场翻找或动手拆取时，巡逻和滤罐共用这一帧。
	var taking:bool=panel.salvage and panel.salvage.holding()
	var forcing:bool=panel.visible and panel.page=="barrier" and panel.card.holding()
	if forcing and not panel.card.current(self):
		panel.clear()
		return
	var field_running:bool=(not panel.visible or panel.page=="pack" or taking or forcing) if s.flow.modern else panel.page not in ["pack","inspect","echo","hold"]
	if s.run.untimed and not s.run.patrols.is_empty() and world.transitioning(): field_running=false
	if s.away() and s.flow.stage!="walk" and field_running:
		var elapsed:float=panel.salvage.step_time(delta) if taking else delta
		if forcing: elapsed=panel.card.step_time(delta)
		if (taking or searching or forcing) and s.run.breathe(elapsed):
			world.quiet=false
			Actions.done(self,s.finish(false),true)
			return
		if searching:
			var lid=panel.pack._crate
			panel.pack.search.holding_lid=lid!=null and lid.pulling and lid.phase<1.
			panel.pack.search.rustle(s,world.quiet)
		var outcome: String = s.run.tick(elapsed,world.player.position.x,s.level if not world.stair else -1,world.quiet,false)
		if s.run.last_alert:
			audio.cue("warn")
			if s.run.snatch_warning!="": toast(s.run.snatch_warning)
			elif searching or (panel.captions and (not s.run.untimed or panel.visible)): toast("脚步声靠近")
		if s.run.last_hit:
			audio.cue("warn")
			if s.run.spill_line!="": toast(s.run.spill_line)
		if s.run.lethal or not s.ending.is_empty():
			s.die(["探索事故"])
			_end_run()
			return
		if outcome != "":
			var result: String = s.finish(outcome=="escaped")
			world.quiet = false
			panel.clear()
			_sync(true)
			toast(result)
			checkpoint()
		elif s.run.committed: checkpoint()
		if at_gate and world.gate_work: _advance_gate(elapsed)
		elif forcing and panel.page=="barrier": _advance_gate(elapsed)
		if panel.page=="pack" and panel.pack and s.harbor.roaming:
			if s.run.last_hit or (searching and s.run.shaken>0.):
				panel.pack.cancel_move()
				panel.clear()
				if s.run.spill_line=="": toast("来人了，先松手！")
				checkpoint()
			elif searching:
				var revealed:bool=panel.pack.search_step(elapsed,world.quiet)
				audio.SearchSound.step(audio,panel.pack.search,s,elapsed,world.quiet,revealed)
				if revealed: checkpoint()
		if taking and panel.salvage:
			if s.run.last_hit or s.run.shaken>0.:
				panel.clear()
				if s.run.spill_line=="": toast("手一松，东西还在原处。")
			elif panel.salvage.advance(elapsed):
				var pickup=panel.salvage
				var silent:bool=pickup.quiet()
				var freight:String=pickup.loc if pickup.hauling() else ""
				var error:String=pickup.take()
				if error!="":
					panel.clear()
					toast(error)
				else:
					if not silent: audio.cue("latch")
					Actions.done(self,pickup.receipt)
					if freight!="": show_page("pack",freight)
	elif s.day.shop == "open":
		var msg: String = s.trade.tick(s.day,delta)
		if msg=="" and s.trade.patience<=57 and not s.trade.serving:
			var kind: String = s.delegate_sale()
			if kind!="":
				world.closeup.handover(kind)
				if not world.closeup.visible: audio.cue("coin")
				_next_guest()
				_sync()
				if not s.flow.report.is_empty(): show_page("report")
				checkpoint()
		if msg != "":
			toast(msg)
			_next_guest()
			_sync()
			checkpoint()
	autosave += delta
	if autosave >= 2.0:
		autosave = 0
		if s.day.shop=="open" or s.away() or _previous != str(s.feet) or panel.page in ["hands","sew"]:
			checkpoint()
			_previous = str(s.feet)
	if halls.visible:
		hud.refresh(true,panel.page)
		audio.sync(s,world,panel.page)
		return
	match panel.page:
		"stall_talk": world.lens.speaker="stall"
		"baker": world.lens.speaker="road_folk"
		"listening": world.lens.speaker="listening"
		"field_talk": world.lens.speaker="wing_person"
		"street_talk": world.lens.speaker="street_contact_"+panel.arg.get_slice(":",0)
		_: world.lens.speaker=""
	world.update_view(delta,not panel.visible and not layout.visible and not working)
	grip.advance(self,delta,axis)
	beam.sync(world,delta,panel.visible or layout.visible)
	audio.exposure(world.closeup.exposure)
	audio.sync(s,world,panel.page)
	if _arrival_bell and not world.closeup.departing() and (not world.closeup.visible or world.closeup._lift>=.97):
		_arrival_bell = false
		if s.day.shop=="open": _door_bell()
	hud.refresh(panel.visible or layout.visible,panel.page)

func _input(ev: InputEvent) -> void:
	if film.visible: return
	if overnight.visible:
		get_viewport().set_input_as_handled()
		if not focus_lost and overnight.skip_requested(ev): overnight.finish(self)
		return
	if grip.handle(self,ev):
		get_viewport().set_input_as_handled()
		return
	# Physical use may open a window immediately. Re-arm on release even
	# when focus is now on that window or the player rebound the key.
	if ev is InputEventKey and _use_held!=0 and ev.physical_keycode==_use_held:
		if not ev.pressed: _use_held=0
		else: get_viewport().set_input_as_handled()
		return
	if _closing:
		get_viewport().set_input_as_handled()
		return
	if not _loaded or focus_lost: return
	if panel.visible and panel.page=="barrier":
		if not paused and panel.card.handle(ev): get_viewport().set_input_as_handled()
		return
	if world.closeup.next_visit!="" and not panel.visible:
		# 离柜只撤下镜头，排在前面的客人仍在等。旧的点击不能穿过交接。
		var key_id:int=KeyMap.resolve(ev.keycode) if ev is InputEventKey else 0
		if ev is InputEventKey and ev.pressed and not ev.echo and key_id in [KEY_ESCAPE,KEY_B,KEY_TAB,KEY_P,KEY_J,KEY_F1]:
			world.closeup.leave_desk()
			hud.refresh(false)
		if key_id not in [KEY_B,KEY_TAB,KEY_P,KEY_J,KEY_F1]:
			get_viewport().set_input_as_handled()
			return
	if world.gate_work:
		if ev is InputEventKey and ev.pressed:
			if ev.echo or KeyMap.resolve(ev.keycode)==KEY_E:
				get_viewport().set_input_as_handled()
				return
			world.gate_work={}
			if ev.keycode==KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				return
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			world.gate_work={}
			get_viewport().set_input_as_handled()
			return
	# Ctrl 单独轻按才切换静步。组合键留给窗口、背包和系统。
	if ev is InputEventKey:
		if _sneak_pending and not ev.pressed and ev.keycode==KEY_CTRL:
			_sneak_pending=false
			if not (panel.visible or layout.visible or field_wheel.visible or opening.visible): command("sneak")
			return
		if ev.pressed and ev.keycode!=KEY_CTRL: _sneak_pending=false
		if ev.alt_pressed and ev.keycode==KEY_TAB: return
		if ev.pressed and (ev.meta_pressed or (ev.ctrl_pressed and ev.keycode!=KEY_CTRL)):
			if ev.is_action("harbor_left"): Input.action_release("harbor_left")
			if ev.is_action("harbor_right"): Input.action_release("harbor_right")
			return
	elif ev is InputEventMouseButton and ev.pressed: _sneak_pending=false
	if field_wheel.handle(self,ev):
		get_viewport().set_input_as_handled()
		return
	if not ev is InputEventKey or ev.echo or not ev.pressed: return
	if record_desk.visible: return
	var key: int = ev.keycode
	if not layout.visible and (not panel.visible or panel.page in ["pack","mobile","bulletin","help","night","routes"]): key=KeyMap.resolve(key)
	if work_action.active and not panel.visible:
		if key in [KEY_ESCAPE,KEY_ENTER,KEY_E,KEY_SPACE]: work_action.finish(self,true)
		get_viewport().set_input_as_handled()
		return
	if opening.visible and not panel.visible: return
	if not panel.visible and not layout.visible and key==KEY_E: _use_held=ev.physical_keycode
	if not s.flow.modern and prologue.visible and not panel.visible and key==KEY_SPACE:
		_lesson("skip")
		get_viewport().set_input_as_handled()
		return
	if layout.visible:
		layout.key(key)
	elif panel.visible:
		if key==KEY_ESCAPE and panel.page=="pack" and panel.pack._held!="":
			panel.pack.cancel_move()
		elif key==KEY_ESCAPE or (key==KEY_M and panel.page in ["night","routes"]) or (key in [KEY_B,KEY_TAB] and panel.page=="pack") or (key==KEY_P and panel.page=="mobile") or (key==KEY_J and panel.page=="bulletin"):
			command("back")
		elif key==KEY_M and panel.page=="mobile": command("atlas")
		elif panel.shortcuts.has(key):
			command(panel.shortcuts[key])
		elif key==KEY_F1 and panel.page=="help":
			command("back")
		else: return
	else:
		if halls.visible:
			match key:
				KEY_ESCAPE: command("hall/exit")
				KEY_E,KEY_ENTER: halls.use()
				KEY_B,KEY_TAB: command("bag")
				KEY_P: command("mobile")
				KEY_J: command("bulletin")
				KEY_M: command("atlas")
				KEY_L,KEY_F: command("light")
				KEY_H: world.toggle_markers()
				KEY_F1: command("help")
				_: return
			get_viewport().set_input_as_handled()
			return
		if not KEYS.has(key): return
		match KEYS[key]:
			"left","right": return
			"evade":
				if s.away() and not world.stair:
					var before:float=s.run.slip
					world.evade()
					if s.flow.modern and before<=0 and s.run.slip>0: checkpoint()
			"pulse":
				if s.away() and not world.stair:
					if _yard_breach.press(self):
						get_viewport().set_input_as_handled()
						return
					if s.run.pulse(s.feet.x,s.level,world.quiet)=="":
						world.facing=s.run.pulse_dir
						if not s.flow.modern: audio.cue("warn")
						checkpoint()
			"call":
				if s.away() and not world.stair:
					var before: int = s.echo_left()
					s.run.confront(s.feet.x,s.level,s)
					world.building.keeper.playing_echo=before>s.echo_left()
					checkpoint()
			"up": world.stairs(1)
			"down": world.stairs(-1)
			"use":
				var near:String=world.nearby()
				if grip.start(self,near,false):
					_use_held=0
				elif near=="" and s.flow.guiding(s) and not s.away(): _follow_lesson()
				else: interact(near)
			"markers":
				if s.away(): return
				world.toggle_markers()
			"sneak":
				if ev.keycode==KEY_CTRL: _sneak_pending=s.away()
				else: command("sneak")
			"back": command("pause")
			_: command(KEYS[key])
	get_viewport().set_input_as_handled()

func _unhandled_input(ev: InputEvent) -> void:
	if overnight.visible: return
	if focus_lost or record_desk.visible or opening.visible or panel.visible or layout.visible or not ev is InputEventMouseButton or not ev.pressed: return
	if work_action.active:
		if ev.button_index==MOUSE_BUTTON_LEFT: work_action.finish(self,true)
		return
	if halls.visible:
		if ev.button_index==MOUSE_BUTTON_RIGHT and halls.hall=="roof": halls.manage(ev.position)
		elif not s.flow.modern and ev.button_index==MOUSE_BUTTON_LEFT: halls.click(ev.position)
		return
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP: world.camera(0.1)
		MOUSE_BUTTON_WHEEL_DOWN: world.camera(-0.1)
		MOUSE_BUTTON_RIGHT:
			if world.goal!="":
				world.cancel_walk()
				return
			var target:String=world.at_pointer(world.stage.to_local(ev.position))
			if target.begins_with("unit_"):
				if s.facilities.near(s,target): show_page("facilities","manage:"+target)
				else: toast("走到设备旁再管理。")
			elif target in ["till","shelf"] and s.flow.stage=="trading" and not s.away() and not world.stair and preload("res://shop/growth.gd").allows(s,"facilities"):
				if s.facilities.fixed_near(s,target): show_page("facilities","fixed:"+target)
				else: toast("请靠近设施。")
		MOUSE_BUTTON_LEFT:
			var id: String = world.at_pointer(world.stage.to_local(ev.position))
			if id!="" and grip.applies(self,id):
				if not grip.start(self,id,true,ev.position): world.request(id)
				return
			if s.flow.stage=="walk" and world.places.has(id):
				if world.nearby()==id: interact(id)
				else: world.request(id)
			elif id!="" and s.flow.guiding(s) and id==Threshold.guide(s):
				_follow_lesson()
			elif s.flow.modern and not s.away() and not world.stair and world.places.has(id) and id in ["handbench","bed","closet_home","build","family_print"]:
				if world.nearby()==id: interact(id)
				else: world.request(id)
			elif id.begins_with("unit_"):
				if s.facilities.remote(s,id): _open_unit(id)
				elif not s.facilities.near(s,id): toast("够不着这台设备。")
			elif s.flow.modern and not s.away() and s.level==1 and world.places.has(id) and (
				(s.feet.x<=820 and id in ["door","sign","board","shelf","till","counter_phone"]) or
				(id=="kitchen" and s.flow.stage=="trading" and (s.feet.x<=820 or world.nearby()==id))):
				if world.stair: return
				world.cancel_walk()
				if Actions.interact(self,id): return
				if id=="till": _serve_counter()
				else: show_page("pack",id)
			elif id=="district_event" and s.away() and s.flow.modern and not world.stair and world.nearby()==id:
				interact(id)
			elif id != "" and s.away() and (s.harbor.roaming or id=="handover") and not world.stair:
				if world.nearby()==id: interact(id)
				else: world.request(id)
			elif id != "" and not s.flow.modern: world.request(id)
			elif id!="" and not s.away() and not world.stair:
				if world.nearby()==id: interact(id)
				elif id in ["door","sign","kitchen"]: world.request(id)
				else: toast("离得太远了。")

func _follow_lesson() -> void:
	if s.away() or not s.flow.guiding(s) or panel.visible or world.stair or world.building.opening.scene in ["mobile","bag"]: return
	if s.flow.objective_key()==KEY_P:
		command("mobile")
		return
	var target:=Threshold.guide(s)
	if not world.places.has(target): return
	if world.nearby()==target: interact(target)
	else: world.request(target)

func _wait_at_counter(delta:float,axis:int)->void:
	var c=world.closeup
	if axis or world.goal!="" or c.next_visit!=s.trade.visit_key() or s.day.shop!="open":
		c.leave_desk()
		return
	world.update_view(delta,false)
	audio.exposure(c.exposure)
	audio.sync(s,world,"")
	if _arrival_bell and not c.departing():
		_arrival_bell=false
		_door_bell()
	if c.next_visit!="" and not c.between_guests() and not notice.visible:
		_serve_counter()

func _serve_counter()->void:
	world.closeup.next_visit=""
	var error:String=s.trade.start_service()
	if error=="":
		show_page("dialog")
		audio.awning.speak(s,panel,world.closeup.desk_view)
		checkpoint()
	else: toast(error)

func _open_unit(id:String) -> void:
	if s.facilities.units.get(id,{}).get("plan","")=="cot":
		command("clock")
		return
	if s.inv.is_bin(id): show_page("pack",id)
	else: show_page("facilities","use:"+id)

func _advance_gate(delta:float) -> void:
	if panel.visible and panel.page=="barrier":
		if s.run.last_hit or not panel.card.current(self):
			panel.clear()
			checkpoint()
		elif panel.card.advance(delta):
			_crossing(panel.arg,panel.card.action,true)
		return
	var work:Dictionary=world.gate_work
	if not work: return
	if s.run.last_hit or s.run.shaken>0. or not s.run.active(s) or world.nearby()!=work.id or s.harbor.trail.at!=work.from:
		world.gate_work={}
		return
	work.elapsed+=delta
	if work.elapsed+.00001<work.seconds: return
	world.gate_work={}
	_crossing(work.id,work.action,true)

func _crossing(id:String,action:="",worked:=false) -> void:
	if world.gate_work: return
	if s.harbor.roaming and preload("res://pack/return_load.gd").overload(s):
		toast("背包超重，先放下些东西。")
		return
	var origin:String=s.harbor.area
	var previous:String=s.harbor.trail.at
	var before_road:Dictionary=s.harbor.trail.road.duplicate()
	if s.harbor.roaming and id in s.harbor.trail.Routes.WORN_PATHS:
		if action.begins_with("wade/") or action.begins_with("grip/"):
			if grip.committing!=id or world.nearby()!=id or paused or focus_lost or panel.visible: return
		elif action=="" and s.harbor.trail.Routes.wear_offer(s,id):
			grip.attend(self,id)
			return
	if previous=="pump" and id=="trail_booth" and origin=="street" and not worked and preload("res://raid/dynamo.gd").start(self,id): return
	var access:Dictionary=s.harbor.TrailRun.Access.routes(s).get(id,{})
	var barrier:bool=not access.is_empty() and access.state=="" and id.begins_with("trail_")
	if barrier:
		if paused or focus_lost or not Session.Air.active(s) or not s.run.active(s) or s.run.carrying() or world.nearby()!=id: return
		if not worked:
			if action=="" and not panel.visible: show_page("barrier",id)
			return
		if panel.page!="barrier" or not panel.card.ready_for(self,id,action): return
		panel.clear()
		audio.cue("impact" if action=="smash" else "latch")
	elif action in ["pry","smash","bolt"]: return
	elif Session.Air.active(s) and access and access.state=="" and not worked:
		if world.nearby()!=id or not s.run.active(s) or s.run.carrying(): return
		var method:String=access.kind
		var reason:String=s.harbor.TrailRun.Access.blocked(s,access,method)
		if reason!="":
			if method=="drain": world.building.keeper.blocked_load(s,access)
			toast(reason,method=="drain")
			return
		var job:Array=s.harbor.TrailRun.Access.WORK[method]
		world.cancel_walk()
		world.gate_work={"id":id,"action":method,"from":previous,"elapsed":0.,"seconds":job[0],"label":job[1]}
		return
	var walk:bool=s.harbor.roaming and (id in ["road_west","road_east"] or s.harbor.trail.gates().get(id,{}).get("kind")=="walk")
	var result:String=s.harbor.cross(s,id) if action=="" else s.harbor.TrailRun.cross(s,id,action)
	if s.harbor.roaming and origin==s.harbor.area and previous==s.harbor.trail.at and before_road==s.harbor.trail.road:
		if result!="":
			audio.cue("latch")
			toast(result)
		return
	if s.harbor.roaming and origin=="street" and s.harbor.area=="street" and (previous!=s.harbor.trail.at or before_road!=s.harbor.trail.road):
		world.facing=1 if s.feet.x<800 else -1
		_sync(true)
		world._fade=0.0 if panel.quiet_motion else (0.21 if walk else 0.29)
		if not panel.quiet_motion and access.get("state","open")=="":
			world.passage_insert(action+"/"+access.id if barrier else access.kind)
			world._fade=.51
		world.update_view(0.,not panel.visible)
		checkpoint()
		return
	if origin!=s.harbor.area and s.away() and s.flow.modern:
		# Face into the next section. Walking away from this threshold must
		# never send the player straight back down the same passage.
		world.facing=1 if s.feet.x<800 else -1
	_sync(true)
	if origin!=s.harbor.area and s.away() and s.flow.modern:
		world.cross_guard=("to_"+origin if s.harbor.area=="street" else ("to_street" if origin=="street" else "via_"+origin))
		if not world.places.has(world.cross_guard): world.cross_guard=""
		world._fade=.0 if panel.quiet_motion else .18
		world.update_view(0.,not panel.visible)
	checkpoint()
	if result!="" and not s.away(): toast(result)

func interact(id: String) -> void:
	if overnight.visible or s.coast.landing!="": return
	if world.gate_work: return
	if id=="" or world.nearby()!=id or panel.visible or layout.visible: return
	if world.building.opening.scene=="well": return
	if world.goal!="": world.cancel_walk()
	if id=="family_print":
		show_page(id)
		return
	if s.flow.stage=="intro" and id in ["bedside","closet_home"]:
		if absf(s.feet.x-world.places[id][0])>.1:
			world.request(id)
			return
		var key:="mobile" if id=="bedside" else "bag"
		world.facing=-1 if id=="bedside" else 1
		var line:String=s.flow.do_step(s,key)
		if not panel.quiet_motion: world.building.opening.begin(key)
		Actions.done(self,line)
		return
	if id=="closet_home":
		command("bag")
		return
	if id=="roof_access":
		command("hall/roof")
		return
	if id in ["level_up","level_down","level_drop"]:
		if world.places.has(id) and absf(s.feet.x-world.places[id][0])<=47.:
			world.stairs(1 if id=="level_up" else -1,"drop" if id=="level_drop" else "normal")
		return
	if id=="road_steps":
		world.stairs(s.harbor.TrailRun.Decks.change(s))
		return
	if id in s.harbor.TrailRun.Yards.Puzzles.LEVERS:
		if absf(s.feet.x-world.places[id][0])>1.:
			world.request(id)
			return
		var result:String=s.harbor.TrailRun.Yards.use(s,id)
		if result!="" and world.street.trail_stage.machine.get("ready",false):
			world.building._works.pull(world,id)
		if result!="":
			world.refresh()
			audio.focus_tick()
			checkpoint()
		return
	if id=="street_fixture":
		var row:Dictionary=s.harbor.TrailRun.StreetLife.fixture(s)
		if row.get("kind")=="haul":
			if s.harbor.TrailRun.StreetLife.cable(s): show_page("salvage",id)
			return
		var response:String=s.harbor.TrailRun.StreetLife.use(s,world.facing)
		if response!="":
			world.refresh()
			if row.kind in ["tally","wind","glass"] or (row.kind=="sound" and panel.captions): toast(response)
			elif row.kind=="bell": audio.cue("bell")
			elif row.kind=="steam": audio.cue("latch")
			else: audio.focus_tick()
			checkpoint()
		return
	if id=="wing_person":
		var line:String=s.harbor.trail.People.talk(s)
		if line!="":
			world.facing=1
			world.street.trail_stage.folk.speak()
			panel.set_meta("witness",{"speaker":s.harbor.trail.People.resident(s).label,"line":line})
			show_page("field_talk",id)
			checkpoint()
		return
	if id=="road_folk":
		var line:String=preload("res://raid/road_folk.gd").use(s)
		if line!="":
			world.facing=1
			world.street.trail_stage.folk.speak()
			if preload("res://raid/road_folk.gd").baker_here(s): show_page("baker")
			else: farewell(world.places[id][2],line)
			checkpoint()
		return
	if id=="road_device":
		var bell:String=world.street.trail_stage.device.use(s)
		if bell!="":
			audio.cue("bell")
			if panel.captions: toast(bell)
		return
	if id.begins_with("street_contact_"):
		var key:=id.trim_prefix("street_contact_")
		if preload("res://shop/street_contacts.gd").near(s,key):
			var gap:float=world.places[id][0]-s.feet.x
			if absf(gap)<39.:
				world.request(id)
				return
			world.facing=1 if gap>0 else -1
			world.player.pose(world.facing,false)
			show_page("street_talk",key)
		return
	if s.away() and s.harbor.roaming and id.begins_with("case_"):
		var line:String=s.harbor.trail.Cases.use(s,id,world.quiet)
		if line!="":
			world.refresh()
			audio.cue("latch") if id.begins_with("case_mech_") else audio.focus_tick()
			if line=="@mechanism":
				checkpoint()
				return
			panel.set_meta("field_line",line)
			show_page("field_detail",id)
			checkpoint()
		return
	if s.away() and s.harbor.roaming and id.begins_with("story_"):
		if preload("res://raid/signal_post.gd").use(self,id): return
		var view:Dictionary=s.harbor.trail.stories.preview(s,id)
		if not view.is_empty():
			panel.set_meta("field_line","")
			show_page("field_detail",id)
			return
		var line: String = s.harbor.trail.stories.interact(s,id)
		if line != "":
			world.refresh()
			panel.set_meta("field_line",line)
			show_page("field_detail",id)
			checkpoint()
		return
	if s.away() and s.harbor.roaming and s.harbor.TrailRun.Receptacles.kind(id)=="salvage":
		if s.harbor.TrailRun.Receptacles.Salvage.available(s,id): show_page("salvage",id)
		else: toast("只剩架子了。")
		return
	if s.flow.modern and Actions.interact(self,id): return
	if id.begins_with("unit_"):
		_open_unit(id)
		return
	if not s.flow.modern and s.day.hour==22 and id not in ["kitchen","shelf","store","bed","book","stairs_down","till","closet_home","clock"]:
		toast("22:00    卸货或夜结")
		return
	if s.away():
		if id.begins_with("vertical_"):
			var prior_level:int=s.level
			var obstruction:String=s.harbor.Vertical.use(s,id)
			_sync(prior_level!=s.level)
			if prior_level!=s.level:
				world._fade=.0 if panel.quiet_motion else .22
				notice.hide()
			elif obstruction!="":
				if id=="vertical_apartment_2": world.blocked_ladder()
				toast(obstruction)
				audio.cue("latch")
			checkpoint()
			return
		if s.harbor.is_crossing(id):
			_crossing(id)
			return
		if id=="radio":
			show_page("radio")
			return
		if id=="locker" and not s.unlocked:
			show_page("lock")
			return
		if id=="trunk" and not s.market.flags.get("trunk",false):
			show_page("trunk")
			return
		var msg: String = s.harbor.inspect(s,id)
		world.refresh()
		checkpoint()
		if id=="district_event":
			if s.harbor.city.SITES[s.harbor.area].action=="relay" and msg!="": toast(msg)
			return
		if msg!="":
			toast(msg)
			return
	match id:
		"stairs_down": world.stairs(-1)
		"till":
			if not s.flow.modern and absf(world.player.position.x-world.places.till[0])>6:
				world.request("till")
				return
			world.at_desk = true
			if s.day.shop=="fresh": show_page("open")
			elif s.day.shop=="open": _serve_counter()
			else: show_page("market","counter")
		"bed","clock": command("clock")
		"book":
			if prologue.active(s) and not s.market.flags.get("morning_book",false):
				s.market.flags.morning_book=true
				audio.cue("paper")
				show_page("first_note")
				checkpoint()
			else: show_page("journal")
		"closet_home": command("bag")
		"build": show_page("build")
		"yard": command("hall/garden")
		"waterworks": show_page("industry","item:water")
		"store":
			if s.inv.built:
				work_action.stock=work_action.inventory(self)
				show_page("pack",id)
			elif s.day.hour==22: toast("尚未建仓")
			else: show_page("project","store")
		"door":
			if s.day.hour>=18 and s.day.raid=="fresh": show_page("night")
			else: command("clock")
		"exit": pass
		_: show_page("pack",id)

const RETIRED:=["sew","skills","skill","slots","slot_write","slot_read","load_menu","review","supper","industry","work"]

func show_page(id: String, param := "") -> void:
	if id in ["coast","voyage","chain_grip","sewer_wade"]: return
	if id in ["night","routes"] and s.flow.modern and s.flow.stage=="trading" and not s.away() and param!="papers":
		if id!="night" or param not in ["","filter"] or not preload("res://ui/business_access.gd").at_threshold(self): return
		if param=="filter" and (panel.page!="night" or not s.Air.offered(s) or s.day.cash<s.Air.FEE): return
	if id=="barrier" and (paused or focus_lost or panel.visible or world.stair or world.nearby()!=param or not Session.Air.active(s) or not s.run.active(s) or s.run.carrying()): return
	if id=="pilot":
		if world.stair or paused or focus_lost or opening.visible or not s.coast.launch_ready(s): return
		if s.coast.landing=="":
			if panel.visible or world.nearby()!="pilot": return
		elif panel.page!="quay" or not panel.card.at_boat(): return
	if not opening.visible and s.coast.landing!="" and id not in ["quay","pilot","pause","save_error","settings","sound","access","license","keymap","journal","help","reset"]: return
	if id=="dialog" and s.flow.modern and s.trade.serving and s.trade.current().has("scene_id"):
		param=s.trade.current().scene_id
		id="pickup_visit"
	if id=="pickup_visit":
		if param=="call":
			if not s.pickup.can_call(s) or panel.page!="phone" or panel.arg!=s.pickup.NUMBER: return
		elif not s.pickup.ready(s,param): return
	if id=="retreat" and param=="crates":
		if panel.visible or opening.visible or paused or focus_lost or world.stair: return
		if not s.harbor.TrailRun.Crates.beside(s) or world.nearby()!=s.harbor.TrailRun.Crates.PLACE: return
		if not s.harbor.trail.People.can_talk(s):
			toast("司机摆摆手，顾不上开门。")
			return
		world.facing=1
		world.street.trail_stage.folk.speak()
	if id=="family_print" and (panel.visible or opening.visible or paused or focus_lost or not world.places.has(id) or world.nearby()!=id or s.away() or world.stair): return
	field_wheel.cancel()
	if id=="stall_talk" and panel.page!=id:
		panel.set_meta("paper_right",world.stage.to_global(world.player.position).x<=755.)
	if s.flow.modern and id in RETIRED: return
	if id=="pack" and not s.flow.pocket("bag"): return
	# 旧料用货位保管原件，但不能从背包窗口绕过拆取。
	if id=="pack" and s.harbor.TrailRun.Receptacles.kind(param)=="salvage": return
	if s.flow.stage=="intro":
		if id in ["bulletin","journal","phone","shop_rank","management","supply_log","suppliers","build"]: return
		if id in ["mobile","mail"] and not s.flow.pocket("mobile"): return
		if id=="mail" and param!="opening": return
		if world.building.opening.scene in ["bag","mobile"] and id in ["pack","mobile","mail"]: return
	if id in ["gate","tutorial_build"] or (id=="retreat" and param=="door"): return
	grip.cancel(self)
	if s.flow.modern and not s.flow.report.is_empty() and not opening.visible:
		var recovering:=_auto_failure and id in ["slots","slot_write","slot_read"]
		if not recovering and id not in ["report","save_error","load_menu","reset","settings"]: id="report"
	if _closing and id=="report": return
	if s.flow.modern and not preload("res://ui/business_access.gd").allows(s,id,param): return
	_sneak_pending=false
	if world.goal!="": world.cancel_walk()
	if s.away() and s.harbor.city.preview!="": s.harbor.city.cancel()
	if panel.has_meta("sourcing_order") and id not in ["local_stock","supply","cart","supply_log"]:
		panel.remove_meta("sourcing_order")
	if panel.page=="cart" and id!="cart" and panel.has_meta("facility_cart_back"): panel.remove_meta("facility_cart_back")
	if id in ["cart","supply_log"] and id!=panel.page and panel.page!="local_stock":
		# A notification, letter, or catalogue may all open the same slip.
		var source_page:=str(panel.page)
		var via_catalog:=source_page in ["supply","suppliers"]
		var via_message:=id=="supply_log" and source_page in ["mobile","mail"]
		panel.set_meta("supply_origin",[source_page,panel.arg] if via_catalog or via_message else [])
	if id=="open" and s.flow.modern: id="counter_stock"
	if id not in ["bid","reserve"]: panel.direct_sale=false
	if not s.flow.modern and prologue.active(s):
		prologue.hide()
		if id=="pack" and param=="bag": s.market.flags.morning_bag=true
		if id=="dialog" or s.day.hour>=12: prologue.finish(s)
	if id=="listening" and s.harbor.area=="ferry":
		world.facing=-1 if param in ["message","message:reply","supper"] else 1
		world.player.pose(world.facing,false)
	if notice and panel.page!=id: notice.hide()
	var kind := ""
	if id in ["bid","reserve"] and s.inv.items.has(param):
		kind = s.inv.items[param].kind
	elif id == "purchase":
		kind = s.trade.current().offers[int(param)].kind
	world.closeup.select_item(kind)
	if (id in ["dialog","talk","more"] or (id=="pickup_visit" and param in ["raincoat","shipmates"])) and s.trade.serving: world.closeup.present_speaker(world)
	if not panel.visible and world.visible:
		var near:String=world.nearby()
		if world.closeup.visible and world.closeup._pins.has(near):
			panel.entry_point=world.closeup._pins[near]
		elif world._objects.has(near):
			panel.entry_point=world.stage.to_global(world.pin(near))
	if id=="lock" and s.flow.modern and s.away() and not s.skills.saw_lock and s.flow.stage=="trading" and world.nearby()==("locker" if param=="" else param):
		s.skills.saw_lock=true
		s.day.record("见过这种锁眼。二楼手作台上有一把练习锁，针组也在那儿。")
		checkpoint()
	panel.view(id,param)
	if id=="retreat" and param=="crates" and panel.page==id and panel.card.has_node("CabDoor"):
		panel.card.get_node("CabDoor").follow(world.stage)
	if id=="family_print" and panel.page==id:
		panel.get_child(0).lift(world.house._home)
	if not paused: audio.awning.sync(s,panel.page)
	if id!="pause":
		world.closeup.frame_tray(id in ["retail","antique"],panel.quiet_motion)
	if id=="pack": panel.pack.message.connect(_remark)
	if id=="goods":
		var who: String=s.trade.current().get("id","")
		if who in ["broker","office"]: _remark("bargain" if who=="broker" else "office")
	elif id=="retail" and s.flow.modern and s.trade.current().get("id")=="dealer":
		_remark("dealer")
	hud.refresh(true,panel.page)
	world.active = false
	world.marks.queue_redraw()

func _door_bell() -> void:
	audio.cue("bell")
	if s.flow.modern and panel.captions and not notice.visible and not panel.visible:
		toast("门铃响了。")

func _next_guest() -> void:
	var c=world.closeup
	c.next_visit=""
	if s.flow.modern and c.desk_view and c.desk_view.visible:
		# 在执行完原交易、尚未清掉本次面板时，只记下等候的这一次到访。
		# 交接期间不自动应答、取货或再次触碰钱货。
		c.desk_view.frame(false,panel.quiet_motion)
		if s.day.shop=="open": c.next_visit=s.trade.visit_key()
		elif not panel.quiet_motion: c.finishing=true
		else: c.leave_desk()
	_arrival_bell = false
	if s.day.shop=="open":
		# Ring on entry, after the previous customer's receipt and walk back to the door.
		_arrival_bell = world.closeup.visible
		if not _arrival_bell: _door_bell()
	else:
		if s.flow.modern:
			s.flow.close(s)
			if not s.flow.report.is_empty() and world.closeup.visible and not panel.quiet_motion:
				_closing=true
				world.goal=""
				world.closeup.frame_tray(false,false)
				panel.clear()
			return
		toast("收 %d G　付 %d G　·　%s" % [s.trade.received,s.trade.paid,s.market.need_text(s)])

func _freeze(value: bool) -> void:
	if value and panel.page=="barrier": panel.card.cancel()
	if value: s.harbor.city.cancel()
	paused = value
	audio.suspend(value)
	keepsake_audio.suspend(value or focus_lost or opening.visible)
	world.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT

func _restore_item(id:String) -> void:
	# 回到已经打开的箱子，不能让重新播放的盖板挡住实物或接走下一次拖动。
	if panel.pack._crate: panel.pack._crate.interrupt()
	if s.inv.items.has(id) and not s.inv.field.concealed(id) and panel.pack._grids.has(s.inv.items[id].loc):
		panel.pack._selected=id
		panel.pack._center_on(id)
		panel.pack.queue_redraw()

func _back() -> void:
	if panel.page=="pickup_visit":
		if panel.get_child(0).retract(): return
		if panel.arg=="call":
			show_page("phone",s.pickup.NUMBER)
			return
		s.trade.serving=false
		world.closeup.next_visit=""
		world.closeup.leave_desk()
		panel.clear()
		_sync()
		checkpoint()
		return
	if panel.page=="antique":
		if panel.antique and panel.antique.back(): return
		panel.return_to_speaker(show_page)
		return
	if panel.page in ["sound","access","keymap","settings","pack"]: _save_preferences()
	if s.flow.modern and Actions.back(self): return
	if panel.page=="facilities":
		preload("res://ui/facilities.gd").back(self)
		return
	if panel.return_to_speaker(show_page): return
	# 从工位直接打开的第一页应一步回到场景。子页仍沿账本原路返回。
	if halls.visible and panel.page=="industry" and halls.proximity>=0 and halls.proximity<halls.targets.size():
		if halls.targets[halls.proximity][3]=="industry/"+panel.arg:
			panel.clear()
			halls.refresh()
			return
	if panel.page in ["market","industry"] and preload("res://ui/ledger.gd").back(self): return
	if opening.visible:
		match panel.page:
			"slot_read": show_page("load_menu")
			"access","sound","help","keymap","license": show_page("settings")
			_:
				panel.clear()
				opening.present(_has_resume,_title_slots,panel.large_type,panel.quiet_motion)
		return
	if halls.visible and panel.page in ["skills","industry","pack"]:
		panel.clear()
		halls.refresh()
		return
	match panel.page:
		"desk":
			if s.level==2: show_page("build")
			else: show_page("open" if s.day.shop=="fresh" else "market","counter")
			return
		"hands","sew":
			command("bench_exit")
			return
		"pack":
			# 翻开的纸耳和木盖伸出原点击框，合包时一起刷新实物和命中位置。
			if s.flow.stage=="setup" or (s.away() and s.harbor.roaming and s.harbor.area=="street" and s.inv.field.is_box(panel.arg)):
				world.refresh()
			if not _bag_source.is_empty():
				var source:=_bag_source
				_bag_source={}
				show_page(source.page,source.arg)
				return
			if panel.arg=="store":
				panel.clear()
				work_action.unpack(self)
				hud.refresh(false)
				checkpoint()
				return
		"echo":
			if not _echo_source.is_empty():
				var source:=_echo_source
				_echo_source={}
				show_page(source.page,source.arg)
				if panel.pack: _restore_item(source.focus)
				return
		"lock":
			if panel.arg=="practice":
				show_page("desk","practice")
				return
			if s.case_available(panel.arg) and world.nearby()==panel.arg:
				show_page("pack",panel.arg)
				_restore_item(_inspected)
				return
		"inspect","radio":
			if panel.page=="inspect" or panel.arg!="":
				show_page("pack",_container)
				_restore_item(_inspected)
				return
		"phone":
			if panel.arg!="":
				show_page("phone")
			elif s.day.shop=="fresh" and s.day.hour<12: show_page("open")
			else: show_page("market","counter")
			return
		"hold":
			show_page("inspect",panel.arg)
			return
		"talk":
			show_page("more")
			return
		"skills","industry","gear":
			show_page("settle" if s.day.hour==22 else "build")
			return
		"save_error":
			_leave_save_failure()
			return
		"end": return
		"pause":
			_freeze(false)
			if s.coast.landing!="":
				show_page("quay")
				return
			if s.trade.serving:
				panel.resume_conversation(show_page)
				return
		"market":
			match panel.arg:
				"expand": show_page("build")
				"tao": show_page("talk")
				"counter":
					if s.day.hour==22: show_page("settle")
					elif s.day.shop=="fresh" and world.nearby()=="till": show_page("open")
					else:
						panel.clear()
						hud.refresh(false)
				_: show_page("market","counter")
			return
		"slot_write","slot_read":
			show_page("slots")
			return
		"help","keymap","license","sound","reset","journal","slots","access":
			if panel.page=="slots" and _auto_failure:
				_leave_save_failure()
				return
			if panel.page=="help" and panel.arg=="direct":
				_freeze(false)
				panel.clear()
				hud.refresh(false)
				return
			if s.day.pressure>=5:
				show_page("end")
				return
			if paused:
				show_page("pause")
				return
		"bid","purchase":
			if panel.direct_sale:
				panel.direct_sale=false
				show_page("dialog")
				panel._responses_view()
				return
			show_page("goods")
			return
		"reserve":
			show_page("bid",panel.arg)
			return
		"goods","more","booking":
			show_page("dialog")
			return
		"dialog":
			s.trade.serving=false
			world.closeup.leave_desk()
		"skip":
			show_page("time")
			return
		"make","project":
			show_page("build")
			return
	panel.clear()
	checkpoint()
	hud.refresh(false)

func command(id: String) -> void:
	if _closing or film.visible or overnight.visible: return
	if not s.ending.is_empty() and not opening.visible:
		if panel.page=="save_error":
			if id=="retry": _end_run()
			return
		if id=="title":
			_freeze(false)
			show_title()
			return
		if id!="new": return
	if s.flow.modern and (id.get_slice("/",0) in RETIRED or id in ["market/expand","hall/garden","hall/mill","hall/brew"]): return
	if record_desk.visible: return
	var action_name:=id.get_slice("/",0)
	if action_name in ["coast","voyage"]: return
	if not opening.visible and (s.coast.landing!="" or panel.page=="pilot"):
		if action_name not in ["pilot","quay","pause","back","settings","help","sound","license","access","option","keymap","journal","reset","retry","new","markers"]: return
		if action_name=="new" and panel.page!="reset": return
	if panel.visible and not panel.conversation_allows(id): return
	if id=="salvage_lift":
		if focus_lost or paused or panel.page!="salvage" or not panel.salvage or not panel.salvage.lifting(): return
		var pickup=panel.salvage
		var problem:String=pickup.take()
		if problem!="":
			panel.clear()
			toast(problem)
		else: Actions.done(self,pickup.receipt)
		return
	var op := id.get_slice("/",0)
	var param := id.get_slice("/",1) if "/" in id else ""
	var bed:=Rect2()
	var evening:={}
	var d = s.day
	var t = s.trade
	var err := ""
	if s.flow.stage=="intro" and ((op=="bag" and not s.flow.pocket("bag")) or (op=="mobile" and not s.flow.pocket("mobile")) or op in ["bulletin","journal","atlas"]):
		if not panel.visible: toast(s.flow.objective(s))
		return
	if s.away() and (op=="markers" or (op=="clock" and not panel.visible)): return
	if s.flow.modern and op=="loupe_placed":
		if panel.counter_tools and s.bench.antique.loupe: checkpoint()
		return
	if s.flow.modern and op=="antique":
		if not paused and not focus_lost and preload("res://shop/till_antique.gd").current(s): show_page("antique")
		return
	if s.flow.modern and op=="antique_done":
		if panel.page!="antique" or not panel.antique or not panel.antique.closed or not s.trade.serving or not s.trade.current().has("antique"): return
		var paid:int=panel.counter_cash-s.day.cash
		if param not in ["bought","refused","pass"] or (paid>0)!=(param=="bought"): return
		var kind:String=t.current().antique
		if t.dismiss(d)!="": return
		if paid>0 and world.closeup.desk_view:
			world.closeup.desk_view.exchange([kind],-paid,paid)
			audio.cue("coin")
		_next_guest()
		Actions.done(self)
		return
	if s.flow.modern and Actions.command(self,op,param): return
	if s.flow.modern and s.flow.stage=="trading" and op=="depart" and param!="trail": return
	if op in ["option","next","prev","breakdown","supper_can","light","markers"]: audio.focus_tick()
	match op:
		"baker":
			if not paused and not focus_lost and panel.visible and panel.page=="baker":
				preload("res://ui/baker.gd").act(self,param)
			return
		"call_lan":
			if paused or focus_lost or panel.page!="phone" or panel.arg!=s.pickup.NUMBER or not s.pickup.can_call(s): return
			if not preload("res://ui/business_access.gd").offered(panel,id): return
			show_page("pickup_visit","call")
			return
		"visit_done":
			if paused or focus_lost or panel.page!="pickup_visit" or not panel.visible or not panel.get_child_count(): return
			var dialogue=panel.get_child(0)
			if not dialogue.confirms(s,param): return
			if panel.arg=="call":
				if param!="hang" or not s.pickup.connected(s,dialogue.beat.heard): return
				audio.cue("latch")
				show_page("phone")
				checkpoint()
				return
			var visit:String=panel.arg
			var why:String=s.pickup.resolve(s,visit,param)
			if why!="":
				toast(why)
				return
			if t.serving and t.current().has("sale_visit"):
				panel.sale_ids.clear()
				panel.set_meta("sale_versions",{})
				panel._origin="dialog"
				show_page("retail")
				checkpoint()
				return
			if param in ["ordered","sold"]: audio.cue("coin")
			elif param in ["stored","returned"]: audio.cue("insert")
			_next_guest()
			Actions.done(self)
			return
		"archive_seen":
			if paused or focus_lost or not panel.visible or panel.page!="field_detail" or panel.arg!=param: return
			if panel.get_child_count()==0 or world.nearby()!=param: return
			var surface=panel.get_child(0)
			if surface.get_script()!=preload("res://ui/archive_view.gd") or not surface.witnessed(param): return
			var state:Dictionary=s.harbor.trail.stories.preview(s,param)
			if state.is_empty() or state.done or not state.ready: return
			if s.harbor.trail.stories.interact(s,param)!="":
				world.refresh()
				checkpoint()
			return
		"field_choice":
			if paused or focus_lost or not panel.visible or panel.page!="field_detail" or panel.arg!=param: return
			if param in ["story_supper_bell","story_wage_ticket"]:
				if not panel.get_child_count(): return
				var paper=panel.get_child(0)
				if paper.get_script()!=preload("res://ui/field_detail.gd") or not paper.accepts_choice(param): return
			elif not panel._choices.any(func(b): return b.is_visible_in_tree() and not b.disabled and b.get_meta("intent","")==id): return
			if world.nearby()!=param: return
			var line:String=s.harbor.trail.stories.confirm(s,param)
			if line!="":
				world.refresh()
				audio.cue("bell" if param=="story_supper_bell" else "latch")
				panel.set_meta("field_line",line)
				show_page("field_detail",param)
				checkpoint()
			return
		"street_accept":
			if paused or focus_lost or not panel.visible or panel.page!="street_talk" or panel.shortcuts.get(KEY_1)!="street_accept": return
			if preload("res://shop/street_contacts.gd").accept(s,panel.arg): Actions.done(self)
			return
		"facility":
			if panel.page=="facilities": preload("res://ui/facilities.gd").act(self,param)
			return
		"intake":
			if panel.page!="more" or not panel._responses or not s.bench.visiting(s): return
			err=s.bench.accept(s,true)
			if err!="":
				toast(err)
				return
			world.closeup.receive("turntable")
			show_page("dialog")
			panel._responses_view()
			checkpoint()
			return
		"desk","hands","sew","desk_do","bench_exit":
			if op=="bench_exit":
				if panel.page not in ["hands","sew"]: return
				var resume:="rack:0:"+str(panel.arg) if panel.page=="hands" else "rack"
				s.changed()
				_sync()
				show_page("desk",resume)
				checkpoint()
				return
			if not s.bench.available(s):
				toast(s.bench._closed_reason(s))
				return
			if op=="desk_do":
				if panel.page=="desk": preload("res://ui/work_orders.gd").commit(self,param)
				return
			if op in ["hands","sew"] and (s.level!=2 or not panel.page in ["build","desk","skills"]): return
			if op=="hands" and not s.bench.rack.has(param): return
			show_page(op,param)
			return
		"phone":
			if panel.page not in ["open","market","phone","mobile","mail"] or s.away() or (not s.flow.modern and d.shop=="open"): return
			if param!="" and not Phone.known(s,param): return
			show_page("phone",param)
			return
		"order_call":
			if s.flow.modern: return
			var code := param.get_slice(":",0)
			if panel.page!="phone" or code!=panel.arg: return
			err=Phone.purchase(s,code,param.get_slice(":",1),int(param.get_slice(":",2)))
			if err!="":
				_remark("poor" if err.begins_with("还差") else ("full" if "背包" in err or "超出" in err else ""),err)
				return
			s.changed()
			audio.cue("coin")
			show_page("phone",code)
			_remark(voice.observe(s))
			checkpoint()
			return
		"hold":
			if panel.page!="inspect" or s.away(): return
			show_page("hold",panel.arg)
			return
		"hold_for":
			if panel.page!="hold" or s.away(): return
			if param!="free" and s.flow.modern and not t.regulars(true).has(param): return
			err=t.hold(s.inv,panel.arg,"" if param=="free" else param)
			if err!="": toast(err)
			else:
				show_page("inspect",panel.arg)
				checkpoint()
			return
		"collect_order","conclude":
			if panel.page not in ["dialog","more"] or not t.serving: return
			var guest: Dictionary=t.current()
			if op=="collect_order": err=t.collect(s)
			else:
				if panel.page!="more" or not panel._responses: return
				err=t.conclude(d)
			if err=="":
				if op=="collect_order":
					world.closeup.handover(guest.kind)
					if not world.closeup.visible: audio.cue("coin")
					s.changed()
				_next_guest()
		"hall":
			if param=="roof" and not s.facilities.expansions.has("roof"): return
			if s.away() or paused or layout.visible: return
			if work_action.active: work_action.finish(self,false)
			if param=="exit":
				halls.leave()
				world.show()
				world._fade=.22
				_sync()
			elif halls.PLATES.has(param) and (s.flow.modern or d.hour<22):
				panel.clear()
				world.hide()
				beam.field.hide()
				hud.refresh(true,"")
				halls.visit(param,s,world._bloom)
			return
		"light","echo":
			if paused or layout.visible: return
			if op=="light":
				err = s.switch_light(param)
				if err=="": checkpoint()
			elif s.carried("echo").is_empty(): err = "回声匣不在包里"
			if err!="":
				if not s.away() or panel.visible: toast(err)
			else:
				if op=="echo":
					_echo_source={}
					if panel.page in ["inspect","pack"]:
						_echo_source={"page":panel.page,"arg":panel.arg,"focus":panel.pack._selected if panel.pack else ""}
				if op=="light" and panel.page=="pack" and panel.pack and panel.pack.in_container():
					panel.pack.relight()
				elif panel.page in ["inspect","pack"]:
					panel.clear()
					hud.refresh(false)
				if op=="echo": show_page("echo")
				if not halls.visible:
					world.building.sync(world)
					beam.sync(world,0.016,false)
			return
		"booking":
			if not t.serving: return
			if panel.page!="booking":
				show_page("booking")
				return
			err=s.market.accept_booking(s,t.current())
			if err=="":
				t.dismiss(d)
				_next_guest()
		"gear_commit":
			if panel.page!="gear": return
			err=s.gear.commit(s,param)
			if err!="": toast(err)
			else:
				_sync()
				show_page("gear")
				checkpoint()
			return
		"gear","market","slots","slot_write","slot_read","access":
			show_page(op,param)
			return
		"option":
			if panel.page!="access" or not panel.OPTIONS.has(param): return
			var preferences: Dictionary = _snapshot().settings
			preferences[param] = not preferences[param]
			_apply_access(preferences)
			show_page("access",param)
			checkpoint()
			return
		"retry":
			if panel.page!="save_error": return
			if saves.auto_blocked() and (not s.flow.modern or not saves.recover(s.run_id)):
				_save_failure(saves.warning)
				return
			_leave_save_failure()
			checkpoint()
			return
		"write","load":
			if sandbox: return
			if op=="write" and panel.page=="slot_write":
				var ok: bool = saves.manual_save(int(param),_snapshot())
				if ok and _auto_failure and not s.flow.report.is_empty():
					_leave_save_failure()
					return
				show_page("slots")
				if ok: _auto_failure=false
				else: toast(saves.warning)
			elif op=="load" and panel.page=="slot_read":
				_restore_slot(int(param))
			return
		"claim":
			if panel.page not in ["night","routes"]: return
			var result: String=s.harbor.claim(s)
			show_page(panel.page,panel.arg)
			toast(result)
			checkpoint()
			return
		"reply":
			if not t.serving or t.current().get("id")!="tao": return
			s.market.flags.reply = param
			show_page("dialog")
			checkpoint()
			return
		"deal":
			if panel.page!="market": return
			err = s.market.execute(s,param)
			if err!="":
				toast(err)
				return
			_sync()
			if param.begins_with("deliver:"): t.sync_orders(s.market.orders)
			t.prune(s.inv)
			if param=="supper": show_page("supper")
			elif param=="accept:tao": show_page("dialog")
			elif param.begins_with("accept:"):
				panel.set_meta("order_row",param.trim_prefix("accept:"))
				show_page("market","counter")
			else: show_page("market",panel.arg)
			checkpoint()
			return
		"atlas":
			if not s.flow.modern or s.flow.stage!="trading" or world.stair: return
			if panel.visible and panel.page!="mobile": return
			if not s.away() or s.harbor.roaming:
				if s.harbor.trail.stories.maps().is_empty():
					if not s.away() or panel.visible: toast("还没捡到旧纸图。")
					return
				panel.set_meta("map_phone",panel.page=="mobile")
				show_page("night","papers")
				return
			panel.set_meta("map_phone",panel.page=="mobile")
			var goal:String=s.harbor.marked if s.harbor.marked!="" else s.harbor.area
			show_page("night","street" if goal=="exit" else goal)
			return
		"mark":
			if s.harbor.roaming: return
			if not s.away() or panel.page not in ["night","routes"] or s.flow.stage!="trading": return
			if param not in ["street","exit"] and not s.harbor.open_site(s,param): return
			s.harbor.marked="" if param==s.harbor.area else param
			panel.set_meta("map_phone",false)
			panel.clear()
			world.refresh()
			checkpoint()
			return
		"industry","skills","routes","talk":
			show_page(op,param)
			return
		"work","skill":
			if panel.page not in ["industry","skills"]: return
			var beds: Array=work_action.observe(self,param) if op=="work" else []
			err = s.industry.execute(s,param) if op=="work" else s.skills.execute(s,param)
			if err!="":
				_remark("jam" if param.get_slice(":",0) in ["submit","cycle","collect"] else "",err)
				return
			_sync()
			s.changed()
			audio.cue("build")
			if halls.visible: halls.refresh()
			if op!="work" or not work_action.start(self,param,beds):
				show_page(panel.page,panel.arg)
			checkpoint()
			return
		"inspect":
			if s.flow.modern and s.flow.stage!="trading": return
			if paused or focus_lost or not panel.visible or s.inv.field.concealed(param): return
			if panel.page!="pack" or not s.inv.items.has(param) or s.inv.items[param].loc not in [panel.arg,"bag"]: return
			_container = panel.arg
			_inspected = param
			if s.inv.items[param].kind=="ledger":
				s.harbor.read_ledger(s,param)
				checkpoint()
			show_page("inspect",param)
			return
		"read":
			if panel.page=="inspect" and panel.arg==param and panel.get_child(0).turned and s.inv.items.get(param,{}).get("kind")=="clue":
				s.note = true
				s.market.flags.lid = true
				checkpoint()
			return
		"listen":
			if panel.page=="inspect" and s.inv.items.get(param,{}).get("kind")=="receiver": show_page("radio",param)
			return
		"tune":
			if panel.page!="radio": return
			s.tuning = clampi(int(param),880,1080)
			audio.tune(s.tuning)
			if s.tuning==936:
				if not s.broadcast:
					if s.away(): s.harbor.inspect(s,"radio")
					else:
						s.broadcast = true
						d.record(s.copy["story.radio"])
				if panel.arg!="" and not s.market.flags.get("tuned",false):
					s.skills.practice("assembly")
					s.market.flags.tuned = true
				checkpoint()
			return
		"case":
			if panel.page!="pack" or panel.arg!=param or panel.pack._held!="": return
			if paused or focus_lost or not panel.pack._has_case() or world.nearby()!=param: return
			_inspected=panel.pack._focus_id()
			show_page("lock",param)
			return
		"unbolt","lift":
			if paused or focus_lost or panel.page!=("lock" if op=="unbolt" else "trunk"): return
			var detail = panel.get_child(0)
			if not detail._finished or detail.stage!=1: return
			if op=="unbolt" and param!=("key" if detail.keyed else "pick"): return
			if op=="unbolt" and panel.arg=="practice":
				if param!="pick" or not s.skills.can_rehearse(s): return
				if not s.skills.knows("pick"):
					err=s.skills.learn_pick(s)
					if err=="":
						s.changed()
						checkpoint()
				audio.cue("unlock")
				show_page("desk","practice")
				if err!="": toast(err)
				return
			if not s.away(): return
			if op=="unbolt" and param=="pick" and not s.can_pick(): return
			if op=="unbolt" and panel.arg!="":
				var target: String=panel.arg
				if param!="pick" or world.nearby()!=target or not s.case_available(target): return
				err=s.open_case(target)
				if err=="":
					audio.cue("unlock")
					_sync()
					checkpoint()
				show_page("pack",target)
				if err!="": toast(err)
				elif target in s.CASES:
					for item in s.inv.list_at(target):
						if item.origin==s.CASES[target][1] and not s.inv.field.concealed(item.id): panel.pack._selected=item.id
				else: _restore_item("")
				return
			var loc := "locker" if op=="unbolt" else "trunk"
			if world.nearby()!=loc: return
			if loc=="locker":
				if s.unlocked or panel.page!="lock": return
				if param=="pick" and s.skills.knows("pick"): s.skills.practice("pick")
				elif not s.key_in_bag(): return
				s.unlocked = true
				audio.cue("unlock")
			else:
				if panel.page!="trunk" or s.market.flags.get("trunk",false): return
				s.market.flags.trunk = true
				audio.cue("trunk")
			s.harbor.inspect(s,loc)
			_sync()
			show_page("pack",loc)
			checkpoint()
			return
		"markers":
			world.toggle_markers()
			return
		"sneak":
			if s.away(): world.quiet = not world.quiet
			return
		"action":
			if world.nearby()==hud.tip: interact(hud.tip)
			else: world.request(hud.tip)
			return
		"camera":
			world.camera()
			return
		"back":
			if layout.visible:
				layout.cancel()
				return
			_back()
			return
		"pause":
			if layout.visible: layout.end()
			_freeze(true)
			show_page("pause")
			return
		"help":
			if not paused and not opening.visible:
				_freeze(true)
				show_page("help","direct")
			else: show_page("help")
			return
		"settings","reset","license","sound","keymap","journal","build","make","project","bid","purchase","reserve","dialog":
			show_page(op,param)
			return
		"new":
			if opening.visible and not _film_done:
				if (_has_resume or _launch_warning!="") and panel.page!="reset": return
				# 新故事的确认留在下层，播完再开局。关闭窗口仍然保留原文件。
				panel.hide()
				opening._waiting=true
				opening._group.hide()
				audio.suspend(true)
				film.begin(panel.quiet_motion,panel.large_type,panel.deep_ink,panel.show_keys)
				film.suspend(focus_lost)
				return
			if not sandbox and saves.auto_blocked():
				if panel.page not in ["end","reset"]: return
				if not saves.recover("",true):
					if opening.visible:
						_launch_warning=saves.warning
						show_title()
					toast(saves.warning)
					return
				_launch_warning=""
				_auto_failure=false
			if opening.visible: _leave_title()
			halls.leave()
			world.show()
			_arrival_bell = false
			var remembered:Dictionary=_preferences.select({},s.inv.window_layout).layout
			s = Session.new()
			s.new_game(2 if sandbox else randi())
			s.inv.window_layout=remembered
			_has_resume=true
			panel.sale_ids.clear()
			panel.set_meta("cart",[])
			world.s = s
			hud.s = s
			panel.s = s
			world.quiet = false
			prologue.hide()
			if not world.follow: world.camera()
			audio.reset_session()
			_freeze(false)
			notice.hide()
		"open":
			if s.flow.modern and (grip.committing!="sign" or panel.visible or not grip.applies(self,"sign")): return
			if s.flow.modern: s.prepare_counter()
			err = t.open(d,s.market.orders)
			if err=="":
				if s.flow.modern: d.hour=maxi(d.hour,8)
				s.market.opened(s)
				_next_guest()
				# The sign starts a short walk to the register. Steering cancels it.
				if s.flow.modern: world.request("till")
		"offer_water":
			if not t.serving or t.current().get("id","")!="tao" or panel.page not in ["dialog","more"]: return
			var water: Array=s.inv.owned().filter(func(i):return i.kind=="water" and i.get("order","")=="" and t.held_for(i.id)=="")
			if water.is_empty() or not water.all(func(i):return i.loc==water[0].loc and i.q==water[0].q and i.get("cost",0)==water[0].get("cost",0)):
				command("goods")
				return
			panel.direct_sale=true
			show_page("bid",water[0].id)
			return
		"goods":
			panel.direct_sale=false
			panel.row_page = 0
			show_page("goods")
			return
		"prev","next":
			panel.row_page += 1 if op=="next" else -1
			show_page("goods")
			return
		"more":
			if not t.serving: return
			if t.current().id=="tao": s.tao = true
			show_page("more")
			audio.awning.speak(s,panel,world.closeup.desk_view)
			checkpoint()
			return
		"breakdown":
			if panel.page in ["bid","purchase","reserve"]:
				panel.expanded=not panel.expanded
				show_page(panel.page,panel.arg)
				panel.focus_breakdown()
			return
		"sell","reject","dismiss":
			var who: String=t.current().get("id","")
			var first: bool=s.market.first_trade==""
			if op=="sell":
				if not t.serving or panel.page not in ["bid","reserve"] or panel.arg!=param or not s.inv.items.has(param): return
				var item: Dictionary = s.inv.items[param]
				if s.protected_sale(param) and (panel.page!="reserve" or panel.arg!=param):
					show_page("reserve",param)
					return
				err = s.sell(param)
				if err=="":
					s.changed()
					world.closeup.handover(item.kind)
					if not world.closeup.visible: audio.cue("coin")
			else:
				if not t.serving: return
				if op=="reject": s.shortage()
				err = t.dismiss(d)
			if err=="":
				_next_guest()
				if op=="sell":
					if who=="dockworker": _remark("help")
					elif first: _remark("first")
		"buy":
			if panel.page!="purchase" or panel.arg!=param or not t.current().get("seller",false) or int(param)>=t.current().offers.size(): return
			var purchased: String = t.current().offers[int(param)].kind
			err = t.buy(d,s.inv,int(param))
			if err=="":
				world.closeup.receive(purchased)
				audio.cue("coin")
				show_page("goods")
				checkpoint()
				return
		"bag":
			_bag_source={"page":panel.page,"arg":panel.arg} if panel.page in ["routes","night"] else {}
			show_page("pack","bag")
			return
		"inventory":
			s.changed()
			_remark(voice.observe(s))
			world.fixtures.queue_redraw()
			checkpoint()
			return
		"clock":
			if s.away() or d.shop=="open":
				toast("回店后才能休息。" if s.away() else "先打烊，再歇一会儿。")
			else: show_page("settle" if d.hour==22 else "time")
			return
		"wait","confirm":
			if op=="wait" and (d.shop=="fresh" or int(param)==22):
				show_page("skip",param)
				return
			err = d.wait_until(int(param))
		"depart":
			notice.hide()
			err = s.enter(param)
			if err=="" and s.flow.modern and s.flow.stage=="walk": toast(s.flow.WALK_LINE)
		"aid":
			err = s.seek_aid()
			if err=="": toast("小满给了你一餐一水。")
		"supper_can":
			if panel.page=="settle": show_page("settle","" if panel.arg=="beef" else "beef")
			return
		"settle":
			if s.flow.modern:
				var id_at_bed:String=world.nearby()
				if panel.page!="sleep" or not s.facilities.at_bed(s,id_at_bed): return
				bed=world._objects.get(id_at_bed,Rect2())
			elif d.hour!=22 or panel.page not in ["settle",""]: return
			if s.flow.modern:
				var fatal:bool=not s.body.forecast().causes.is_empty()
				if fatal!=(param=="final"):
					show_page("sleep")
					return
				# 结算会把 18 点打烊和 22 点夜归都写成次晨，先留下入睡时的天色。
				evening=overnight.sky_at(s)
				err=s.close_day()
				if not s.ending.is_empty():
					_end_run()
					return
			else:
				err=s.close_day(panel.arg=="beef",int(param))
		"place":
			layout.begin(param)
			return
		"execute","produce":
			if op=="produce":
				err = Workshop.produce(d,s.inv,param)
			elif not Sites.CHOICES.has(param) or Sites.built(s,param):
				return
			else:
				err = Sites.apply(s,param,Sites.DEFAULT[param],Sites.facing(s,param))
			if err=="":
				audio.cue("build")
		_: return
	if err!="":
		var reason: String="poor" if "现金" in err or "工资" in err else ("jam" if op=="produce" else "")
		_remark(reason,err)
		return
	world.closeup.frame_tray(false,panel.quiet_motion)
	panel.clear()
	# 结算与存档仍在确认这一帧完成。夜景盖住床以后才移动镜头和刷新晨间陈设。
	if op=="settle" and s.flow.modern and d.pressure<5:
		_use_held=0
		notice.hide()
		overnight.begin(self,bed,evening)
	else:
		_sync(op in ["depart","settle","new"])
	if not s.flow.report.is_empty(): show_page("report")
	elif op=="settle" and s.flow.modern and d.day==2:
		if s.inv.list_at(s.inv.SALES_BIN).any(func(item):return item.origin=="阿莫斯的开业礼"):
			# 开业这早只说一次吃喝，避免刚报完位置又随机抱怨没饭吃。
			if s.body.hungry(): s.body.spoken.hunger=d.day
			if s.body.thirsty(): s.body.spoken.thirst=d.day
			toast("阿莫斯送来 100 G。吃的和水在一楼%s里。"%s.inv.bin_name())
			countdown=4.
	if d.pressure>=5 and op!="new": show_page("end")
	elif not s.flow.modern and op=="settle" and d.day==31: show_page("review")
	if op=="new":
		if _launch_warning!="":
			_save_failure(_launch_warning)
			_launch_warning=""
			return
		if not panel.quiet_motion: world.building.opening.begin("intro")
		toast(s.flow.INTRO_LINE)
	checkpoint()

func _apply_access(prefs: Dictionary) -> void:
	KeyMap.restore(prefs.get("keymap",{}))
	for key in panel.OPTIONS:
		var opt: Array = panel.OPTIONS[key]
		panel.set(opt[0],prefs.get(key,opt[2]))
	T.apply_defaults()
	hud.captions=panel.captions
	for prop in ["show_keys","large_type","deep_ink","auto_zoom"]:
		world.set(prop,panel.get(prop))
	world.auto_zoom=panel.auto_zoom and not panel.quiet_motion
	world.marks.queue_redraw()

func _options()->Dictionary:
	var data:={"markers":world.markers,"volumes":audio.levels.duplicate(),"quiet":world.quiet,"keymap":KeyMap.dump()}
	for key in panel.OPTIONS: data[key]=panel.get(panel.OPTIONS[key][0])
	return data

func _snapshot() -> Dictionary:
	var data: Dictionary = s.dump()
	data.settings=_options()
	if s.flow.modern and s.trade.serving: data.reading=panel.speech_position()
	return data

func _restore_slot(index: int) -> void:
	var state: Dictionary = saves.manual_load(index)
	var loaded := Session.new()
	if state.is_empty() or not loaded.restore(state):
		toast("该存档无法读取，保留当前进度")
		return
	_leave_title()
	panel.clear()
	notice.hide()
	_auto_failure=false
	_arrival_bell = false
	audio.reset_session()
	halls.leave()
	world.show()
	s = loaded
	world.s=s
	hud.s=s
	panel.s=s
	var prefs: Dictionary = state.get("settings",{})
	world.markers=prefs.get("markers",true)
	world.quiet=prefs.get("quiet",false)
	_apply_access(prefs)
	for i in mini(audio.levels.size(),prefs.get("volumes",[]).size()):
		audio.volume(i,prefs.volumes[i])
	world.closeup.update_stage(world,0.0,false)
	_freeze(false)
	_sync(true)
	if not s.flow.report.is_empty(): show_page("report")
	elif s.day.pressure>=5: show_page("end")
	elif s.coast.landing!="": show_page("quay")
	elif s.trade.serving: panel.reopen_speech(state.get("reading",{}),show_page)
	elif s.day.shop=="open" or s.away(): command("pause")
	checkpoint()
