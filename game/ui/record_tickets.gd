extends "res://ui/record_surface.gd"
## 旧磅房的餐桌与轮渡的值班簿。松手前只有纸动，碰到背包后才把这一件移走。
const STOCK=preload("res://ui/icons.gd")
const WOOD=preload("res://art/sort_bench.png")
const TIN=preload("res://art/ferry_meal.png")
const KIT=preload("res://art/night_kit.png")
const CARD:=Rect2(9,181,605,261)
const LOG:=Rect2(629,74,620,541)
const BOX:=Rect2(5,728,622,441)
const CLIP:=Rect2(652,723,574,420)
const BAG:=Rect2(1187,326,331,367)
const SHEAF:=Rect2(546,366,551,237)
const RECORD:=Rect2(641,286,365,365)
const OPEN:=Rect2(313,98,966,842)
var ferry:=false
var uncovered:=false
var _pull:=0.
var _more:=0.
var _visible:={}
var _state:={}
var _alert:=""
var _back:=false
var _flap:=0.
var _stub:=false
var _reading:=-1

func _readings()->Array:
	if ferry:
		var rows:=[["夜班码头",Rect2(-417,-231,323,51)],["六份饭",Rect2(-418,-168,239,57)],["值班簿",Rect2(32,-231,262,51)]]
		if _back:
			rows.append(["七号　梁",Rect2(30,85,213,52)])
			rows.append(["旧磅房",Rect2(-404,40,336,101)])
		return rows
	if _stub: return [["给司机留一份。　梁",Rect2(558,361,525,228)]]
	if not uncovered: return [["轮渡食堂",Rect2(716,298,248,141)]]
	return []

func _read_here()->String:
	if grabbed or held_key: return ""
	var rows:=_readings()
	if by_key and _reading>=0 and _reading<rows.size(): return rows[_reading][0]
	var where:=at
	if ferry: where=(at-Vector2(792,438))/(1.+_more*.55)
	for row in rows:
		if row[1].has_point(where): return row[0]
	return ""

func _speak_reading()->void:
	if buttons.has("wipe"): buttons.wipe.accessibility_description=_read_here()
	queue_redraw()

func mount(d)->void:
	place(d)
	ferry=d.r.near(d.s,"ferry")
	_state={"serial":d.r.serial,"custody":d.r.custody,"trip":d.r.trip}
	uncovered=d.r.flags.has("seal") and d.r.custody!="lost" and d.r.serial!=""
	_back=d.r.flags.has("date")
	_stub=not ferry and d.r.flags.has("stubs")
	_flap=1. if _back else 0.
	if ferry:
		target("wipe",Rect2(790,165,469,555),"值班簿。翻看页角下的字。",true)
	elif _stub:
		target("wipe",SHEAF,"没有座号的餐票。老梁写着，给司机留一份。",true)
	elif not uncovered:
		target("wipe",SHEAF,"一摞餐票，纸边翘了起来。",true)
	else:
		var first:=true
		for unit in d.s.inv.list_at("manifest"):
			var id:String="take:"+unit.id
			if unit.kind not in ["disc_seat","cup","cloth"] or _visible.values().any(func(v):return v.kind==unit.kind): continue
			if unit.kind=="disc_seat" and unit.id!=d.r.serial: continue
			_visible[id]=unit.duplicate(true)
			var r:Rect2={"disc_seat":RECORD,"cloth":Rect2(368,517,208,182),"cup":Rect2(157,514,134,161)}[unit.kind]
			var desc:String=d.s.inv.info(unit.kind).name
			target(id,r,"%s，%d 克。装进背包。带回店才能留下。"%[desc,d.s.inv.grams_of(unit)],first or unit.kind=="disc_seat")
			first=false
		if _visible.is_empty(): d.focus_btn=null
	_alert=d.notes
	d.notes=""
	if _alert.begins_with("一摞空票") or "已放进背包" in _alert: _alert=""
	if ferry or _stub: _alert=""
	queue_redraw()

func current(id:String)->bool:
	if not _live() or not buttons.has(id): return false
	if not desk.r.near(desk.s,"ferry" if ferry else "depot"): return false
	if _state!={"serial":desk.r.serial,"custody":desk.r.custody,"trip":desk.r.trip}: return false
	if id=="wipe": return true
	return _visible.has(id) and desk.s.inv.items.get(id.get_slice(":",1),{})==_visible[id]

func _activate(id:String)->void:
	if not _live() or grabbed or held_key: return
	if _stub:
		_reading=0
		by_key=true
		_speak_reading()
		return
	if ferry and _back:
		_reading=-1
		_back=false
		_speak_reading()
		_alert=""
		_flap=0.
		queue_redraw()
		return
	if not current(id):
		_alert="东西挪过了。"
		queue_redraw()
		return
	desk._act(id)

func interrupt()->void:
	super.interrupt()
	_pull=0.
	_more=0.
	_flap=float(_back)
	_reading=-1
	_speak_reading()

func _find(where:Vector2)->String:
	if ferry and Rect2(356,124,884,618).has_point(where): return "wipe"
	for id in buttons:
		if buttons[id].get_rect().has_point(where): return id
	return ""

func handle(ev:InputEvent)->bool:
	if not _live(): return false
	if not ev is InputEventMouse:
		var k:=_input_key(ev)
		if k in [KEY_T,KEY_Q] and buttons.has("wipe") and not grabbed and not held_key:
			if ev.pressed and not (ev is InputEventKey and ev.echo):
				by_key=true
				at=Vector2.INF
				_reading=wrapi(_reading+1,-1,_readings().size())
				_speak_reading()
			return true
		if k and k not in [KEY_T,KEY_Q]:
			_reading=-1
			at=Vector2.INF
			_speak_reading()
		return keys(ev)
	if held_key: return true
	at=ev.position
	by_key=false
	_reading=-1
	hot=_find(at)
	_speak_reading()
	if grabbed=="wipe":
		var distance:=at-down
		_pull=clampf(maxf(absf(distance.x)*.94,absf(distance.y))/223.,0.,1.)
		if ferry: _flap=1.-_pull if _back else _pull
	if ev is InputEventMouseMotion:
		if hot=="" and not grabbed: _more=0.
		return grabbed!="" or hot!=""
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		if grabbed or _more: interrupt()
		else: desk.close()
		return true
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if hot and not grabbed and ev.pressed: _more=clampf(_more+(.13 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -.13),0.,.39)
		return hot!=""
	if ev.button_index!=MOUSE_BUTTON_LEFT: return false
	if ev.pressed:
		if grabbed or ev.double_click: return true
		if not hot: return false
		down=at
		grabbed=hot
		_speak_reading()
		_more=0.
		_alert=""
		return true
	if not grabbed: return false
	var id:=grabbed
	var done:=(_pull>=.52 if id=="wipe" else BAG.grow(16).has_point(at)) and Rect2(Vector2.ZERO,size).has_point(at)
	interrupt()
	if done: _activate(id)
	return true

func handle_cursor(pos:Vector2)->int:
	if grabbed: return Input.CURSOR_DRAG
	return Input.CURSOR_MOVE if _find(pos)!="" else -1

func _paper(src:Rect2,area:Rect2,light:bool,tone:=Color("d9d7cf"),depth:=8.)->void:
	draw_texture_rect_region(TIN,Rect2(area.position+Vector2(4,depth),area.size),src,Color("030506c9"))
	draw_texture_rect_region(TIN,area,src,Color("fffcea") if light else tone)

func _voucher(n:int,centre:Vector2,width:float,angle:float,lit:bool)->void:
	draw_set_transform(centre,angle,Vector2.ONE*width/551.)
	_paper(CARD,Rect2(-275,-118,550,237),lit,Color("c4c3b6"),6.)
	var shade:=T.print_ink()
	draw_string(T.display(),Vector2(-107,0),"FERRY",HORIZONTAL_ALIGNMENT_CENTER,211,36,shade)
	draw_string(T.story(),Vector2(-113,53),"MESS",HORIZONTAL_ALIGNMENT_CENTER,214,32,shade)
	if n!=7: draw_string(T.display(),Vector2(155,8),"%02d"%n,HORIZONTAL_ALIGNMENT_CENTER,80,36,shade)
	draw_set_transform(Vector2.ZERO)

func _bridge()->void:
	var z:=1.+_more*.55 if who()=="wipe" else 1.
	var pivot:=Vector2(792,438)
	draw_set_transform(pivot,0.,Vector2.ONE*z)
	_paper(LOG,Rect2(OPEN.position-pivot,OPEN.size),true)
	var brown:=Color("493a30")
	var iron:=Color("353832")
	draw_string(T.display(),Vector2(-394,-193),"NIGHT   /   QUAY",HORIZONTAL_ALIGNMENT_LEFT,366,29,brown)
	draw_string(T.story(),Vector2(-397,-126),"Six meals",HORIZONTAL_ALIGNMENT_LEFT,324,38,iron)
	draw_string(T.display(),Vector2(50,-196),"DUTY  LOG",HORIZONTAL_ALIGNMENT_LEFT,320,29,brown)
	if _flap>.42:
		for i in 7:
			draw_string(T.story(),Vector2(48,-134+i*42),["01   R. C.","02   S. H.","03   H. G.","04   J. W.","05   M. L.","06   K. V.","07   Liang"][i],HORIZONTAL_ALIGNMENT_LEFT,330,28,iron)
		draw_set_transform(pivot+Vector2(-237,82)*z,-.16,Vector2.ONE*z)
		draw_string(T.display(),Vector2(-151,15),"WEIGH HOUSE",HORIZONTAL_ALIGNMENT_CENTER,299,33,Color("833026"))
	else:
		for i in 6:
			draw_string(T.story(),Vector2(58,-134+i*43),"%02d     /    1"%(i+1),HORIZONTAL_ALIGNMENT_LEFT,230,32,iron)
	if _flap>0. and _flap<1.:
		draw_set_transform(pivot,0.,Vector2.ONE*z)
		var w:=cos(_flap*PI)*403.
		draw_texture_rect_region(TIN,Rect2(-3,-299,w,604),Rect2(966,119,205,360))
	draw_set_transform(Vector2.ZERO)
	var reading:=_read_here()
	if reading: Props.caption(self,reading,Vector2(804,813),353.,T.BODY)

func _item(id:String,held:bool)->void:
	var box:Rect2=buttons[id].get_rect()
	var mid:=at if held else box.get_center()
	var kind:String=_visible[id].kind
	var on:=id==who()
	var scale_up:=1.+(_more if on else 0.)+(.053 if held else 0.)
	draw_set_transform(mid,(-.1 if held else -.032) if kind=="disc_seat" else 0.,Vector2.ONE*scale_up)
	var area:=Rect2(-box.size*.5,box.size)
	if kind=="disc_seat":
		jacket(2,area,on,17. if held else 0.)
		draw_set_transform(mid+Vector2(77,-98)*scale_up,-.19,Vector2.ONE*scale_up)
		draw_string(T.display(),Vector2(-48,12),"VII",HORIZONTAL_ALIGNMENT_CENTER,102,35,Color("a83823"))
	else:
		draw_set_transform(Vector2.ZERO)
		var extent:=box.size*scale_up
		STOCK.stock(self,kind,Rect2(mid-extent*.5,extent),Color.WHITE if on else Color("ddd9cb"),false,0,5. if held else 1.)
	draw_set_transform(Vector2.ZERO)

func _table()->void:
	for i in 6:
		var x:=112.+(i%3)*164.
		var y:=126.+floorf(float(i)/3.)*141.
		draw_set_transform(Vector2(x+76.,y+55.),[-.05,.08,-.125,.024,-.1,.04][i])
		_paper(BOX,Rect2(-79,-54,158,111),false,Color("bdb8aa"),11.)
		draw_set_transform(Vector2.ZERO)
	var pos:=SHEAF.get_center()
	var pull:=_pull if not (uncovered or _stub) else 1.
	var active:=who()=="wipe"
	if not uncovered and desk.r.custody!="lost":
		draw_set_transform(pos+Vector2(0,42),-.038)
		jacket(3,Rect2(-137,-137,274,274),false)
		draw_set_transform(Vector2.ZERO)
	for i in (6 if _stub else 7):
		var start:=pos+Vector2(-26+8*i,49-i*9)
		var end:=Vector2(1123-65*i,196+4*sin(float(i)))
		var shift:=start.lerp(end,pull)
		var wide:float=lerpf(504.+6*i,237.,pull)*(1.+_more if active else 1.)
		_voucher(i+1,shift,wide,lerpf(-.115+.018*i,.05*sin(i*1.7),pull),active and i==6)
	draw_set_transform((pos+Vector2(-170,-102)).lerp(Vector2(746 if _stub else 683,149),pull),-.12)
	_paper(CLIP,Rect2(-64,-47,128,94),active)
	draw_set_transform(Vector2.ZERO)
	if _stub:
		draw_set_transform(pos,-.075,Vector2.ONE*(1.+_more))
		_paper(CARD,Rect2(-275,-118,550,237),true)
		draw_string(T.story(),Vector2(-140,-14),"One for the driver.",HORIZONTAL_ALIGNMENT_LEFT,380,34,T.print_ink())
		draw_string(T.story(),Vector2(42,64),"Liang",HORIZONTAL_ALIGNMENT_RIGHT,126,33,T.print_ink())
		draw_set_transform(Vector2.ZERO)
	elif uncovered:
		var bag_lit:=grabbed!="" and BAG.grow(16).has_point(at)
		var rect:=BAG
		if bag_lit: rect=rect.grow(13.)
		draw_texture_rect_region(KIT,Rect2(rect.position+Vector2(5,16),rect.size),Rect2(27,0,568,650),Color("010308a6"))
		draw_texture_rect_region(KIT,rect,Rect2(27,0,568,650),Color("fffbeb") if bag_lit else Color("c7c6ba"))
		for id in _visible:
			if id!=grabbed: _item(id,false)
		if grabbed and grabbed in _visible: _item(grabbed,true)
		if who() in _visible:
			var piece:Dictionary=_visible[who()]
			var title:String=desk.s.inv.info(piece.kind).name
			var text:="%s　%d 克"%[title,desk.s.inv.grams_of(piece)]
			if grabbed: text+="　撤回会留在这儿。"
			elif T.hints and by_key: text+="　"+Keys.hint(KEY_E,"装包",true)
			Props.caption(self,text,Vector2(800,799),821.,T.BODY)
	var reading:=_read_here()
	if reading: Props.caption(self,reading,Vector2(800,777),438.,T.BODY)
	if _alert and not who(): Props.caption(self,_alert,Vector2(800,789),985.,T.BODY,T.GOLD)

func _draw()->void:
	if not _live(): return
	if ferry: _bridge()
	else: _table()
