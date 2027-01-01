extends Node2D
## 纸图只读藏品。铺门是独立的实景，不能从地图或手机操作。
const T = preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Sketch = preload("res://ui/harbor_sketch.gd")
const PaperIndex = preload("res://ui/paper_index.gd")
const Keys = preload("res://ui/keymap.gd")
const Threshold=preload("res://ui/night_threshold.gd")
const SHEET := Rect2(250,120,1100,660)
const COPY_WIDTH:=344
var _papers: Array[Dictionary]
var _index := 0
var _paper: ShaderMaterial
var _lift: Tween
var _tabs: Array[Button] = []
var _clip: Button
var _clip_page := -1
var _book: RefCounted
var _mark := -1
var _run_id:String
var _folio:=Sketch.new()
var _panel
var _outside:=false
var _held:=false
var _down:=Vector2.ZERO
var _rest:=Vector2.ZERO
var _tilt:=0.
const TAB_INK:=Color("263637")
const LONG_NOTE:=23
const HEADING:=32

static func render(p) -> void:
	if not p.s.away() and p.arg!="papers":
		p.set_meta("map_phone",false)
		Threshold.new().setup(p)
		return
	var pages: Array[Dictionary] = p.s.harbor.trail.stories.maps()
	if pages.is_empty():
		p.clear()
		return
	p._area(SHEET.position.x,SHEET.position.y,SHEET.size.x,SHEET.size.y)
	p.card.pivot_offset = SHEET.size * .5
	var ink := new()
	ink._papers = pages
	ink._panel=p
	ink._rest=p.card.position
	ink._paper = _background(p.card, OLD_PAPER)
	p.card.add_child(ink)
	ink.add_child(ink._folio)
	ink.get_window().focus_exited.connect(ink._cancel)
	var initial:=-1
	if pages.size() > 1:
		initial=ink._index_pages(p)
	ink._turn(initial)

# 纸夹随本次翻阅保留。只挂在这一本旧纸图上，不写入存档或改动公用纸样。
func _index_pages(p) -> int:
	_run_id=p.s.run_id
	_book = p.s.harbor.trail.stories
	var clip: Dictionary = _book.get_meta("paperclip",{})
	for i in _papers.size():
		var page := _papers[i]
		if clip.get("id")==page.id and clip.get("run")==_run_id: _mark=i
		var tab := _tool(p,"paper/"+page.id,Rect2(1090,62+i*84,157,72),_open.bind(i))
		p.card.move_child(tab,0)
		tab.set_meta("title",page.title)
		tab.draw.connect(PaperIndex.tab.bind(tab,i,page.motif,p.show_keys and Keys.key(KEY_M)!=KEY_1+i))
		_tabs.append(tab)
	_clip = _tool(p,"clip_paper",Rect2(418,4,105,84),_release_clip)
	_clip.button_down.connect(func(): _clip_page=_index)
	_clip.draw.connect(PaperIndex.clip.bind(_clip,p.show_keys and Keys.key(KEY_M)!=KEY_C))
	if _mark>=0:
		# 新捡的图先摊开一次，下次再回到夹住的地方。
		if clip.get("latest")==_papers.back().id: return _mark
		clip.latest=_papers.back().id
	return -1

static func _tool(p, id:String, area:Rect2, action:Callable) -> Button:
	var b:=T.button(p.card,"",area,action,false,T.px(T.LINE_ITEM))
	b.set_meta("intent",id)
	b.set_meta("custom_focus",true)
	for state in ["hover","pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)
	return b

func _open(i:int) -> void:
	if i!=_index: _turn(i-_index)

func _release_clip() -> void:
	# 同一只夹子会随纸页重画。按下后翻过页，即使又翻回也不延续上次的手势。
	if _clip_page==_index: _toggle_clip()

func _toggle_clip() -> void:
	_clip_page=-1
	if _mark==_index:
		_mark=-1
		_book.remove_meta("paperclip")
	else:
		_mark=_index
		_book.set_meta("paperclip",{"run":_run_id,"id":_papers[_mark].id,"latest":_papers.back().id})
	_refresh_tabs()

func _refresh_tabs() -> void:
	if not _clip: return
	for i in _tabs.size():
		var tab:=_tabs[i]
		tab.set_meta("current",i==_index)
		tab.set_meta("marked",i==_mark)
		tab.accessibility_name=("正在看" if i==_index else "翻至")+str(tab.get_meta("title"))+("，夹着纸夹" if i==_mark else "")
		tab.queue_redraw()
	_clip.set_meta("marked",_mark==_index)
	_clip.set_meta("distant",_mark>=0 and _mark!=_index)
	_clip.accessibility_name="取下纸夹" if _mark==_index else ("夹住这张" if _mark<0 else "移到这张")
	_clip.queue_redraw()

func _cancel()->void:
	_held=false
	_outside=false
	_clip_page=-1
	if _lift: _lift.kill()
	var card:=get_parent() as Control
	if not card: return
	card.position=_rest
	card.rotation=_tilt

func _over_tool(at:Vector2)->bool:
	for tab in _tabs:
		if tab.get_rect().has_point(at): return true
	return _clip and _clip.get_rect().has_point(at)

func handle_cursor(point:Vector2)->int:
	if _held: return Input.CURSOR_DRAG
	var at:Vector2=get_parent().get_global_transform().affine_inverse()*point
	if _over_tool(at): return Input.CURSOR_POINTING_HAND
	if _papers.size()>1 and Rect2(Vector2.ZERO,SHEET.size).has_point(at): return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _close()->void:
	_cancel()
	_panel.command.emit("back")

func _release(step:int)->void:
	_held=false
	if step: _turn(step)
	else: _return_to_desk()

func _return_to_desk()->void:
	var card:=get_parent() as Control
	if _lift: _lift.kill()
	if T.reduced:
		card.position=_rest
		card.rotation=_tilt
		return
	_lift=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift.set_parallel()
	_lift.tween_property(card,"position",_rest,.16)
	_lift.tween_property(card,"rotation",_tilt,.16)

func _mouse(ev:InputEventMouse)->bool:
	var card:=get_parent() as Control
	var at:Vector2=card.get_global_transform().affine_inverse()*ev.position
	var in_sheet:=Rect2(Vector2.ZERO,SHEET.size).has_point(at)
	var delta_x:float=ev.position.x-_down.x
	if ev is InputEventMouseMotion:
		if not _held: return false
		if not T.reduced:
			var d:=clampf(delta_x,-155.,155.)
			card.position=_rest+Vector2(d*.58,absf(d)*-.038)
			card.rotation=_tilt+d*.00034
		return true
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		if _held or _outside: _cancel()
		else: _close()
		return true
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if ev.pressed and in_sheet and not _held and _papers.size()>1: _turn(-1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return false
	if not ev.pressed:
		if not get_viewport_rect().has_point(ev.position):
			_cancel()
			return true
		if _clip and not _clip.get_rect().has_point(at): _clip_page=-1
		if _held:
			_release(-signi(roundi(delta_x)) if absf(delta_x)>=91. else 0)
			return true
		if _outside:
			_outside=false
			if not in_sheet and not _over_tool(at): _close()
			return true
		return false
	if _over_tool(at): return false
	_outside=not in_sheet
	if in_sheet and _papers.size()>1:
		_held=true
		_down=ev.position
		if _lift: _lift.kill()
	return true

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or get_parent().is_queued_for_deletion(): return
	var viewport:=get_viewport()
	if ev is InputEventMouse:
		if _mouse(ev): viewport.set_input_as_handled()
		return
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	if ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed: return
	if _held or _outside:
		if ev.keycode==KEY_ESCAPE: _cancel()
		viewport.set_input_as_handled()
		return
	if Keys.resolve(ev.keycode)==KEY_M or _papers.size()<2: return
	if ev.keycode>=KEY_1 and ev.keycode<KEY_1+_papers.size(): _open(ev.keycode-KEY_1)
	elif ev.keycode==KEY_C:
		if not _clip.button_pressed: _toggle_clip()
	elif ev.keycode in [KEY_LEFT,KEY_PAGEUP]: _turn(-1)
	elif ev.keycode in [KEY_RIGHT,KEY_PAGEDOWN]: _turn(1)
	else: return
	viewport.set_input_as_handled()

func _turn(step: int) -> void:
	_clip_page=-1
	_index = posmod(_index+step,_papers.size())
	_refresh_tabs()
	var page := _papers[_index]
	var card := get_parent() as Control
	card.accessibility_name = "%s。%s。%s" % [page.title,page.source,page.note]
	var seed_value := posmod(hash(page.id),997)
	_paper.set_shader_parameter("offset",float(seed_value))
	_paper.set_shader_parameter("perforated",page.motif=="rail")
	_folio.open(page.motif)
	_tilt=-.022+.004*(seed_value%10)
	if not T.reduced:
		card.rotation=_tilt+.025*signi(step)
		if card.position==_rest: card.position.x+=signi(step)*12.
	_return_to_desk()
	queue_redraw()

static func _background(card: Control, code: String) -> ShaderMaterial:
	var page := ColorRect.new()
	card.add_child(page)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = card.size * Vector2(1180.0 / 1100, 740.0 / 660)
	page.position = (card.size - page.size) * .5
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	page.material = mat
	return mat

# 每张旧纸的破口、渍圈、地图底纹和描线只随纸张变化。翻回同一页笔迹不抖动。
const OLD_PAPER := """
shader_type canvas_item;
render_mode unshaded;
uniform float offset;
uniform bool perforated;
float hash2(vec2 p) {
	vec3 k=fract(p.xyx*vec3(.1031,.1030,.0973));
	k+=dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}
float grain(vec2 p) {
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p)), i=floor(p);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}
float crease(float d) {
	return sign(d)*.09*exp(-abs(d)*.11)+.13*exp(-abs(d)*.8)-.035*exp(-abs(d)*.03);
}
void fragment() {
	vec2 p=UV*vec2(1180.,740.)-40.;
	vec2 q=p+offset;
	vec2 dist=min(p,vec2(1100.,660.)-p);
	float pulp=hash2(floor(q));
	float dust=grain(q/4.);
	float tide=grain(q/75.);
	float tear=grain(q/16.)*6.+dust*3.+pulp*1.7;
	float edge=min(min(dist.x,dist.y),dist.x+dist.y-12.-27.*grain(p/170.+offset));
	if (perforated) edge=min(edge,length(vec2(dist.x,mod(p.y,22.)-11.))-8.);
	float fold=min(abs(p.x-354.),abs(p.x-722.));
	edge=min(edge,dist.y+fold*.55-7.-20.*grain(p/112.+offset));
	edge=min(edge,dist.x+.53*abs(p.y-328.)-4.-21.*grain(p/91.+offset))-tear;
	float ripple=tear*.3+grain(q/34.)*2.;
	float light=crease(p.x-354.+ripple)+crease(722.-p.x+ripple)+crease(p.y-328.+ripple);
	float ring=length((p-vec2(1022.-mod(offset,114.),580.))*vec2(.93,1.))+ripple;
	float stain=(1.-smoothstep(0.,8.,abs(ring-85.)))*.24*grain(q/17.)+.13*smoothstep(.60,.89,tide);
	float worn=(1.-smoothstep(0.,53.,edge))*(.06+.20*dust);
	vec3 tint=mix(vec3(.86,.81,.71),vec3(.80,.81,.76),hash2(vec2(offset)));
	vec3 paper=tint-vec3(.74,.90,1.)*(worn+stain+length(p-vec2(520.,332.))*.00019);
	paper+=light+.077*(pulp-.5)+.055*(dust-.5)+.078*(tide-.5);
	float mask=smoothstep(-.67,.67,edge);
	float shade=.76*smoothstep(-30.,2.,edge+p.y*.014-4.);
	COLOR=vec4(mix(vec3(.038,.025,.015),paper,mask),mix(shade,1.,mask));
}
"""

func _draw() -> void:
	var page:=_papers[_index]
	# 稿纸横折穿过第 328 行，题签与铅笔记事各在一边。
	var ink:=Color("10191b") if T.deep else TAB_INK
	var title_size:=T.px(HEADING)
	var body_size:=T.px(LONG_NOTE)
	draw_set_transform(Vector2(751,252),-.047)
	draw_string(T.PENCIL,Vector2.ZERO,page.title,0,COPY_WIDTH,title_size,ink)
	var end:=T.PENCIL.get_string_size(page.title,0,-1,title_size).x
	draw_polyline(PackedVector2Array([Vector2(-4,12),Vector2(end*.51,16),Vector2(end+8,13)]),Color("7b3227ce"),1.9,true)
	var rows:=Reading.rows(page.note.replace("，","，\n"),COPY_WIDTH,body_size,T.PENCIL)
	for j in rows.size():
		var at:=Vector2(749+5*sin(float(j)*3.9),391+j*T.px(36))
		draw_set_transform(at,-.031+.006*j)
		draw_string(T.PENCIL,Vector2.ZERO,rows[j],0,COPY_WIDTH,body_size,ink)
	draw_set_transform(Vector2.ZERO)
	# 抄图的出处压在图下，签名和页夹不占第二份位置。
	draw_string(T.story(),Vector2(63,581),page.source,0,540,T.px(T.LINE_ITEM),T.print_ink(T.Ink.INFO))
