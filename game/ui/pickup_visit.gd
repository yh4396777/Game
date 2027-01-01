extends Control
## 营业中的来客与长途共用镜头、字幕和答话。只给当前一句和此刻能做的事。
const T=preload("res://ui/theme.gd")
const Band=preload("res://ui/dialogue_band.gd")
const Lines=preload("res://story/pickup_lines.gd")
const Reading=preload("res://ui/reading.gd")
const Leaf=preload("res://ui/paper_leaf.gd")
const Form=preload("res://ui/pickup_form.gd")
const Ink=preload("res://ui/field_ink.gd")
const Gloss=preload("res://ui/print_gloss.gd")
const Book=preload("res://ui/milo_book.gd")
const Prop=preload("res://ui/archive_art.gd")
const VISIT=preload("res://art/pickup/visits.png")
const CROSSING=preload("res://art/pickup/crossing.png")
const DIAL=preload("res://art/pickup/dial.png")
const WIRE=preload("res://art/pickup/wire.png")
const PEACH=preload("res://art/pickup/peaches.png")
const SHOTS:={
	"collar":[VISIT,0],"pair":[VISIT,1],"sailor":[VISIT,2],"tape":[VISIT,3],"lan_door":[VISIT,4],"print":[VISIT,5],
	"together":[CROSSING,0],"alone":[CROSSING,1],"dealer":[CROSSING,2],"box":[CROSSING,3],"patient":[CROSSING,4],"sun":[CROSSING,5],
	"caller":[WIRE,0],"vic_smile":[WIRE,1],"lan":[WIRE,2],"smile":[WIRE,3],"knuckle":[WIRE,4],"tram":[WIRE,5],
	"dial":[Prop.ARCHIVE,1],"shoes":[Prop.ARCHIVE,2],"boots":[Prop.ARCHIVE,5],
	"strikes":[Prop.LOST,1],"still":[Prop.LOST,2],"truck":[Prop.LOST,3],"hand":[Prop.LOST,4],"till":[Prop.LOST,5],
	"badge":[DIAL,4],"window":[DIAL,5],
	"ice":[PEACH,0],"crack":[PEACH,1],"buyer":[PEACH,2],"buyer_away":[PEACH,3],"rain":[PEACH,4],
	"bid_front":[PEACH,3],"bid_back":[PEACH,3]
}
const FRAME:=Rect2(0,31,1600,671)
const DECK:=Rect2(0,0,1600,900)
var _panel
var visit:=""
var pages:={}
var beat:={}
var path:=[]
var outcome:=""
var _frame:=""
var _age:=0.
var _shot:Node2D
var _veil:Node2D
var _ink:ShaderMaterial
var _speech:Label
var _who:Label
var _rows:Control
var _look:=preload("res://ui/dialogue_look.gd").new()
var _asks:=false
var _flat:=false
var _book:Book
var _offer:Leaf
var _offer_inks:Array[Ink]=[]
var _gloss:=Gloss.new()
var _printed:=Ink.new()
var _direct:=false
var _flash:=false
var _locked:=false
var _serial:=0
var _guest:Dictionary
var _cue_at:=-1.
var _point:=Vector2(.5,.5)

func setup(p,id:String)->void:
	_panel=p
	visit=id
	pages=Lines.scene(p.s,id)
	if visit!="call":
		_guest=p.s.trade.queue[0]
		path=_guest.path
	mouse_filter=MOUSE_FILTER_STOP
	size=DECK.size
	_flat=p.quiet_motion
	_shot=Node2D.new()
	add_child(_shot)
	_ink=ShaderMaterial.new()
	_ink.shader=preload("res://art/pickup/negative.gdshader")
	_ink.set_shader_parameter("ink",.76)
	_shot.material=_ink
	_shot.draw.connect(_picture)
	if id in ["raincoat","shipmates"]:
		_book=Book.new()
		add_child(_book)
		_book.revealed.connect(_exposed)
		_book.reframed.connect(_readable)
	_veil=Node2D.new()
	add_child(_veil)
	_veil.draw.connect(_shade)
	_speech=T.label(self,"",Band.words_rect(0,1),T.px(T.SPEECH))
	_who=Band.speaker(self,"",0)
	_rows=Control.new()
	_rows.size=size
	_rows.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_rows)
	add_child(_gloss)
	get_window().focus_exited.connect(put_down)
	_reveal()

func _button(title:String,rect:Rect2,index:int)->Button:
	var respond:=_advance.bind(index,_serial)
	var b:=Band.reply(_rows,title,rect,index,_panel.show_keys,respond) if _asks else T.button(_rows,title,rect,respond,false,T.px(T.REPLY))
	var intent:String=Lines.exits(beat.row)[index][1]
	b.set_meta("intent","respond/"+(intent if intent!="" else "next"))
	_panel._choices.append(b)
	if index==0:
		b.set_meta("entry",true)
		b.grab_focus()
	return b

func _reveal()->void:
	beat=Lines.locate(pages,path)
	if beat.is_empty():
		_panel.command.emit("back")
		return
	outcome=""
	_serial+=1
	var row:Array=beat.row
	if _book: _book.present(beat,_flat)
	var name_card:String=row[0]
	var changed:=name_card!=_frame
	if changed:
		_age=0.
		_cue_at=-1.
		_flash=(name_card=="print" and beat.stage=="snap" and beat.i==0) or name_card=="window"
		_frame=name_card
		_point=Vector2(.5,.5)
		if _frame=="together": _point=Vector2(.55,.08)
		if _frame=="caller" or _frame=="vic_smile": _point.x=.88
		if _frame=="lan" or _frame=="smile": _point.x=.34
		if _panel.sound:
			match _frame:
				"drawn","weigh": _panel.sound.cue("leaf")
				"brass": _panel.sound.cue("enamel")
				"wood": _panel.sound.cue("timber")
				"float": _panel.sound.cue("paper")
				"strikes":
					_panel.sound.cue("tick")
					_cue_at=.4
				"rain": _panel.sound.cue("timber")
				"print":
					if _flash: _panel.sound.cue("click")
				"tape","box","bid_front": _panel.sound.cue("leaf")
				"badge": _panel.sound.cue("clip")
				"crack": _panel.sound.cue("ceramic")
				"boots": _panel.sound.cue("sole")
				"lan":
					if visit=="call" and beat.stage=="start" and beat.i<=4: _panel.sound.cue("dial")
	_panel._choices.clear()
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	var px:=T.px(T.SPEECH)
	var pieces:=Reading.speech(row[2],px)
	var asks:=Lines.exits(row)
	_asks=asks[0][0]!=""
	_direct=name_card=="bid_front" or (_book and _book.direct())
	var y:=Band.top(pieces.size(),asks.size() if _asks and not _direct else 0)
	var words:=Band.words_rect(y,pieces.size())
	_speech.position=words.position
	_speech.size=words.size
	_speech.text="\n".join(pieces)
	Reading.typeset(_speech,px,Band.line())
	var speaker:=Band.name_rect(y)
	_who.text=row[1]
	_who.position=speaker.position
	_who.size=speaker.size
	accessibility_name=_who.text+"　"+row[2]
	accessibility_description=""
	match _frame:
		"book": accessibility_description="米洛的西岸康复手册，右手，2082 年。扣在台上。"
		"drawn","brass","wood": accessibility_description="铁皮上两颗铆钉，右灯只露半个。下半页压着张领货票。"
		"float": accessibility_description=Book.Art.DESCRIPTION
		"weigh": accessibility_description="七号仓过磅联。船名黎明四号，废铜，三吨半。"
	if _direct:
		accessibility_description+="　"+asks[0][0]
	elif _asks:
		for j in asks.size(): _button(asks[j][0],Band.answer_rect(j,asks.size()),j)
	else:
		# 点击正在说的话继续，柜台、人物和证物不再是无形的全屏翻页键。
		var next:=_button("",words.grow_individual(32,6,46,6),0)
		next.accessibility_name="听下去"
		next.set_meta("custom_focus",true)
		for state in ["normal","hover","pressed","focus"]: next.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		var last:=T.story().get_string_size(pieces[-1],0,-1,px).x if pieces else 0.
		next.draw.connect(func(): T.pointer(next,Vector2(last+55.,next.size.y-6.-Band.line()*.5),T.GOLD,5.))
	_veil.queue_redraw()
	var wants_offer:=_frame.begins_with("bid_")
	var back:=_frame=="bid_back"
	if _offer and (not wants_offer or _offer.back!=back):
		_offer.cancel()
		_offer.hide()
		_offer.queue_free()
		_offer=null
	if wants_offer and not _offer:
		_offer_inks=[Form.offer_ink(false,T.large,T.deep),Form.offer_ink(true,T.large,T.deep)]
		_offer=Leaf.new()
		add_child(_offer)
		move_child(_offer,_veil.get_index())
		_offer.setup(Vector2(826,316),Form.OFFER_SIZE,_quote,_flat,.041,back)
		_offer.tap_to_turn=true
		_offer.set_process_input(false)
		_offer.settled.connect(_turned)
		_offer.magnified.connect(func(_near:bool): _readable())
	_readable()
	_refresh()

func _quote(page:Node2D,back:bool)->void:
	Form.draw_offer(page,_offer_inks[int(back)])

func _readable()->void:
	_gloss.clear()
	if _offer:
		_printed=_offer_inks[int(_offer.back)]
		accessibility_description="分发清单。南岸三家康复院，东、西两岸的新兵营。晴天版，雨声另存。" if _offer.back else "声音素材收购单。地方声音馆第十一卷，感官记录原带一盘。现付 "+T.money(Form.Pickup.REEL_PRICE)+"。"
	elif _book: _printed=_book.lettering()
	else: _printed=Ink.new()

func _projection()->Transform2D:
	return _offer.sheet_frame() if _offer else Transform2D.IDENTITY

func _margin()->void:
	if not _gloss.visible: return
	if _offer: _gloss.beside(_projection()*Rect2(Vector2.ZERO,Form.OFFER_SIZE))
	elif _book: _book.margin(_gloss)

func _turned(back:bool)->void:
	_readable()
	if back and _frame=="bid_front": _advance(0,_serial)
	elif not back and beat.stage in ["reverse","bid2"] and beat.i==0: previous()

func _exposed()->void:
	_advance(0,_serial,true)

func put_down()->void:
	_look.finish(self)
	_gloss.clear()
	if _book: _book.cancel()
	if _offer: _offer.cancel()

func _advance(index:int,token:int,from_prop:=false)->void:
	if _locked or _look.active() or token!=_serial or not is_visible_in_tree() or not can_process(): return
	if _offer and _offer._moving(): return
	_gloss.clear()
	var list:=Lines.exits(beat.row)
	if index<0 or index>=list.size(): return
	if _book and not from_prop and _book.operate(): return
	var target:String=list[index][1]
	if target=="pictured":
		_panel.command.emit("back")
		return
	if target=="coffee" and _panel.sound: _panel.sound.cue("click")
	if _offer and _frame=="bid_front" and not _offer.back:
		_offer.flip()
		return
	if target=="..":
		previous()
		return
	if target.begins_with("@"):
		outcome=target.substr(1)
		_locked=true
		_panel.command.emit("visit_done/"+outcome)
		_locked=false
		return
	if path.size()>=380:
		# 两次追问回到同一处不必不断延长回放路径。
		_trim_cycles()
	path.append(index)
	if target=="fetch":
		_panel.command.emit("back")
		return
	_reveal()

func _trim_cycles()->void:
	var recent:={}
	var curtailed:=[]
	for pick in path:
		var state:=Lines.locate(pages,curtailed)
		if state.is_empty(): return
		var key:=[state.stage,state.i,state.heard,state.pictured]
		if recent.has(key) and recent[key]<curtailed.size(): curtailed.resize(recent[key])
		recent[key]=curtailed.size()
		curtailed.append(pick)
	if not Lines.locate(pages,curtailed).is_empty(): path.assign(curtailed)

func previous()->bool:
	if _busy():
		put_down()
		return true
	if _locked or not path or beat.stage=="pictured": return false
	put_down()
	path.pop_back()
	_reveal()
	return true

func retract()->bool:
	if _busy():
		put_down()
		return true
	if beat.get("stage","") in ["deposit","pass","keep","refuse","sign","sell","absent"]: return previous()
	return false

func confirms(s,answer:String)->bool:
	if not _locked or not is_visible_in_tree() or answer!=outcome or not _panel.page=="pickup_visit": return false
	if visit!="call" and (s.trade.queue.is_empty() or not is_same(_guest,s.trade.queue.front())): return false
	return Lines.exits(beat.row).any(func(item):return item[1]=="@"+answer)

func _busy()->bool:
	return (_offer and _offer._moving()) or (_book and _book.busy())

func handle_cursor(point:Vector2)->int:
	if _offer:
		if _offer.held: return Input.CURSOR_DRAG
		if _offer._on_sheet(point): return Input.CURSOR_MOVE
	elif _book: return _book.cursor(point)
	return -1

func _mouse(ev:InputEventMouse)->bool:
	var at:=get_global_transform().affine_inverse()*ev.position
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
		_panel.command.emit("back")
		return true
	if _busy() or ev is InputEventMouseButton: _gloss.clear()
	if _offer:
		if _offer.held:
			_offer._input(ev)
			return true
		if _offer._moving(): return true
		if ev is InputEventMouseButton and ev.pressed and _offer._on_sheet(at):
			_offer._input(ev)
			return true
	if _book and _book.handle(ev): return true
	if ev is InputEventMouseMotion:
		if _book and _book._covered(at): _gloss.clear()
		else:
			_gloss.probe(_printed,at,_projection())
			_margin()
	return false

func _key(code:int,reverse:bool)->bool:
	if code==KEY_ESCAPE:
		_panel.command.emit("back")
		return true
	if code==KEY_BACKSPACE or (code==KEY_LEFT and not _asks):
		previous()
		return true
	if _busy(): return true
	if code in [KEY_T,KEY_TAB] and _printed.lines.size()>0:
		_gloss.cycle(_printed,-1 if reverse else 1,_projection())
		_margin()
		return true
	if code in [KEY_Z,KEY_PLUS,KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT] and _printed.lines.size()>0:
		var mode:=0 if code==KEY_Z else (-1 if code in [KEY_MINUS,KEY_KP_SUBTRACT] else 1)
		if _offer:
			if mode==0 or _offer.near!=(mode>0): _offer.zoom()
		elif _book: _book.zoom(mode,_printed.center(_gloss.index) if _gloss.index>=0 else Vector2.INF)
		return true
	_gloss.clear()
	if code==KEY_R and _offer: _offer.flip()
	elif _direct and code in [KEY_R,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,_panel.KeyMap.key(KEY_E)]: _advance(0,_serial)
	elif not _asks and code in [KEY_RIGHT,KEY_DOWN,KEY_SPACE,_panel.KeyMap.key(KEY_E)]: _advance(0,_serial)
	elif _asks and not _direct and code>=KEY_1 and code<=KEY_4: _advance(code-KEY_1,_serial)
	elif _asks and code==KEY_SPACE: pass
	else: return false
	return true

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree() or not can_process() or _locked: return
	var root_view:=get_viewport()
	var used:=false
	if (_look.active() or not _busy()) and _look.handle(self,ev,[_veil,_speech,_who,_rows]):
		_gloss.clear()
		used=true
	elif ev is InputEventMouse: used=_mouse(ev)
	elif ev is InputEventKey and ev.pressed and not ev.alt_pressed and not ev.ctrl_pressed and not ev.meta_pressed:
		used=ev.echo or _key(ev.keycode,ev.shift_pressed)
	elif ev is InputEventJoypadButton and ev.pressed:
		var code:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_TAB,
			JOY_BUTTON_LEFT_SHOULDER:KEY_MINUS,JOY_BUTTON_RIGHT_SHOULDER:KEY_PLUS}.get(ev.button_index,0)
		if code: used=_key(code,false)
	if used: root_view.set_input_as_handled()

func _process(delta:float)->void:
	_age+=delta
	if _cue_at>0. and _age>=_cue_at:
		_cue_at=-1.
		if _panel.sound: _panel.sound.cue("tick")
	if not _flat and _age<6.6: _refresh()

func _refresh()->void:
	if _book: return
	_ink.set_shader_parameter("exposure",.36 if _frame.begins_with("bid_") else 1.12)
	_ink.set_shader_parameter("flare",0. if _flat or not _flash else .8*(1.-smoothstep(.04,.43,_age)))
	_ink.set_shader_parameter("grain_frame",0. if _flat else floorf(_age*12.)*1.28)
	_ink.set_shader_parameter("search",-3. if _flat or _frame not in ["tram","window"] else -1.+_age*.93)
	_shot.queue_redraw()

func _picture()->void:
	if _book: return
	var src:Array=SHOTS[_frame]
	var photo:Texture2D=src[0]
	var idx:int=src[1]
	if not _flat and _frame=="strikes" and (_age>.66 or (_age>.21 and _age<.4)): idx=2
	var cell:=photo.get_size()/Vector2(2,3)
	var raw:=Rect2(Vector2(idx%2,idx/2)*cell,cell).grow(-3.)
	var zoom:=1. if _flat else 1.+.043*smoothstep(0.,6.6,_age)
	if _frame=="together": zoom*=1.24
	var crop:=FRAME.size*minf(raw.size.x/FRAME.size.x,raw.size.y/FRAME.size.y)/zoom
	_shot.draw_texture_rect_region(photo,FRAME,Rect2(raw.position+(raw.size-crop)*_point,crop))

func _shade()->void:
	Band.paint(_veil,_speech.position.y,_panel.deep_ink)

func _draw()->void:
	if not _book: draw_rect(DECK,Color("06090b"))
