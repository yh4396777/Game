extends RefCounted
## 唱针的起点和声音落下的时刻分开。手指、声道与临时字幕都不写进存档。
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Reading=preload("res://ui/reading.gd")
const Guests=preload("res://ui/record_guests.gd")
var pending:={}
var caption:Label
var _strip:Control

func start(d,via:String)->bool:
	if pending: return false
	var deck:=via=="deck"
	var track:String=d.key if deck else "seat"
	var side:="A" if deck and not d.model.flipped else "B"
	if via in ["deck","bar","engineer"]:
		var refusal:String=d.r.listening_problem(d.s,track,side,via)
		if refusal!="":
			d.notes=refusal
			return false
	var ticket:={"via":via,"track":track,"side":side,"page":d.page,"guest":d.guest,"day":d.s.day.day,
		"serial":d.r.serial,"custody":d.r.custody,"trip":d.r.trip,"cover":{}}
	if deck:
		for it in d.s.inv.owned():
			if it.kind=="disc_"+track and it.home=="" and it.get("order","")=="":
				ticket.cover=it.duplicate(true)
				break
	elif via=="shore": ticket.cover={"route":d.r.route,"next":d.r.booked_for}
	else: ticket.cover=d.guest_quote.duplicate(true)
	pending=ticket
	if not _still_here(d):
		pending={}
		return false
	d.notes=""
	if deck: d.model.playing=true
	d._audio(track,side=="B")
	if not d.sound.playing:
		stop(d)
		return false
	return true

func _still_here(d)->bool:
	if not d.visible or d.host.s!=d.s or d.r!=d.s.records or not pending: return false
	var p:=pending
	var r=d.r
	var s=d.s
	if p.day!=s.day.day or p.page!=d.page or p.guest!=d.guest or p.trip!=r.trip: return false
	if p.serial!=r.serial or p.custody!=r.custody: return false
	if p.via=="shore":
		return r.near(s,"depot") and r.booked!=r.trip and r.bar_at_scales() and p.cover=={"route":r.route,"next":r.booked_for}
	if p.via=="deck":
		if not d.model or d.key!=p.track or d.model.flipped!=(p.side=="B"): return false
		return p.cover and s.inv.items.get(p.cover.id,{})==p.cover and r.listening_problem(s,p.track,p.side)==""
	if d.guest not in Guests._guests(s) or p.cover!=Guests._selection(s,d.guest): return false
	if p.via in ["announcer","collector"]: return d.guest==p.via and r.in_hand(s)
	return d.guest==p.via and r.listening_problem(s,p.track,p.side,p.via)==""

func stop(d)->void:
	pending={}
	d.sound.stop()
	d.sound.stream_paused=false
	if d.model: d.model.playing=false
	if is_instance_valid(_strip): _strip.hide()
	caption=null
	_strip=null

func finished(d)->void:
	if not pending: return
	var p:=pending
	var whole:=_still_here(d) and not _paused(d)
	stop(d)
	if not d.visible or d.host.s!=d.s: return
	if whole:
		match p.via:
			"deck","engineer","bar":
				d.notes=d.r.listen(d.s,p.track,p.side,p.via)
			"announcer": d.notes=d.r.invite(d.s)
			"collector":
				d.r.flags.private=true
				d.r.flags.trim=true
				d.notes="「那把椅子一响，我就听出来了。」"
			"shore": d.notes=d.r.service(d.s,"bar")
	# 表面和持有的报价必须同时更新。旧按钮不能在回调之后再消费一次。
	d._refresh()

func mount(d)->void:
	caption=null
	_strip=null
	if not pending or pending.track!="seat" or pending.side!="B": return
	var y:=Band.top(1)
	_strip=Control.new()
	_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_strip.set_meta("speech_ink",true)
	d.controls.add_child(_strip)
	_strip.draw.connect(Band.paint.bind(_strip,y-8.,T.deep))
	caption=T.label(_strip,"",Band.words_rect(y,1),T.px(T.SPEECH))
	Reading.typeset(caption,T.px(T.SPEECH),Band.line())
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.name="NeedleVoice"
	sync(d)

func _paused(d)->bool:
	return d.host.has_method("_sync") and (d.host.focus_lost or d.host.paused)

func sync(d)->void:
	if not pending: return
	if not d.visible or d.host.s!=d.s:
		stop(d)
		return
	d.sound.stream_paused=_paused(d)
	if d.sound.stream_paused or not is_instance_valid(caption): return
	var pos:float=d.sound.get_playback_position()
	var line:=""
	# 和旧录音同一根时间轴，未数到六时不能把第七份饭写在画面上。
	if pos>=5.09: line="「司机那份呢？」"
	elif pos>=4.15: line="（椅脚擦过地板）"
	elif pos>=3.60: line="「五……六。」"
	elif pos>=2.70: line="「五……」"
	elif pos>=2.14: line="「三、四。」"
	elif pos>=1.55: line="「三……」"
	elif pos>=.95: line="「一、二。」"
	elif pos>=.37: line="「一……」"
	if caption.text!=line:
		caption.text=line
		caption.accessibility_name=line
