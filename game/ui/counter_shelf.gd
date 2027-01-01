extends RefCounted
## 货架与格子从同一批原件取货，只有在台上确认后才移动库存。
const Study=preload("res://ui/charcoal.gd")
const T=preload("res://ui/theme.gd")
const Props=preload("res://ui/counter_props.gd")
const Goods=preload("res://ui/till_goods.gd")
const Rack=preload("res://art/walnut_case.png")
const AREA:=Rect2(0,32,582,834)
const TOGGLE:=Rect2(14,43,173,62)
const UP:=Rect2(309,46,90,56)
const DOWN:=Rect2(464,46,90,56)
const LAST:=Rect2(35,762,507,78)
const COUNT:=9
var active:=false
var _turn:=0.
var _page:=0
var _slots:Array=[]
var _hot:=-1
var _chosen:=""
var _press:=Vector2.ZERO
var _dragging:=false
var _items:Array=[]
var _point:=Vector2.ZERO

func open(g,on:bool)->void:
	active=on
	g.p.set_meta("prefer_rack",on)
	_turn=0. if T.reduced else 1.
	g._clip.visible=not on
	g._hover=""
	g._cursor=""
	g._drag=""
	abort()
	refresh(g)
	if g.p.sound: g.p.sound.cue("paper")
	g._redraw()

func abort()->void:
	_hot=-1
	_chosen=""
	_dragging=false

func refresh(g)->void:
	if not active: return
	_items.clear()
	var seen:={}
	for item in g._stock:
		if not g.s.inv.items.has(item.id) or seen.has(item.id): continue
		var units:Array=g.s.inv.stack(item.id)
		for uid in units: seen[uid]=true
		var order:=0 if g._eligible(item.id) else 1
		var index:=_items.size()
		_items.append({"id":item.id,"units":units,"order":order,"index":index})
	_items.sort_custom(func(a,b):return a.order<b.order if a.order!=b.order else a.index<b.index)
	_page=clampi(_page,0,_pages()-1)
	_slots=_items.slice(_page*COUNT,(_page+1)*COUNT)

func _pages()->int:
	return maxi(1,ceili(_items.size()/float(COUNT)))

func _position(i:int)->Rect2:
	return Rect2(42+168*(i%3)-123.*_turn*_turn,135.+185*floori(i/3.),151,143)

func _item_at(point:Vector2)->int:
	for i in _slots.size():
		if _position(i).has_point(point): return i
	return -1

func _flip(g,delta:int)->void:
	abort()
	_page=wrapi(_page+delta,0,_pages())
	refresh(g)
	g._redraw()

func _hover(g,i:int)->void:
	if _hot==i: return
	_hot=i
	if i>=0:
		var item:Dictionary=g.s.inv.items.get(_slots[i].id,{})
		if item: g.accessibility_description=_facts(g,item)
	g._redraw()

func _facts(g,item:Dictionary)->String:
	var title:String=g.s.inv.info(item.kind).name
	var label:String=g.TITLES[item.loc] if item.loc in g.TITLES else g.s.inv.bin_name(item.loc)
	var price:String=T.money(int(g._prices[item.id])) if g._eligible(item.id) else "客人不收"
	if g._guest.has("shift_limit"):
		var note:String=g._batch_note(item)
		var chosen:String=g._picked_as(item.id)
		if chosen!="": title+="　"+chosen
		if note!="" and g._eligible(item.id): return title+"　"+price+"\n"+note
		if not g._eligible(item.id) and item.kind==g._guest.kind:
			price="留用" if item.has("material") else "只收店里做的"
	return "%s　%s　%s"%[label,title,price]

func key(g,e:InputEventKey)->bool:
	if not active: return false
	if _chosen!="":
		if e.keycode==KEY_ESCAPE: abort()
		return true
	match e.keycode:
		KEY_UP,KEY_DOWN,KEY_RIGHT,KEY_LEFT:
			if not _slots: return true
			var by:int={KEY_UP:-3,KEY_DOWN:3,KEY_LEFT:-1,KEY_RIGHT:1}[e.keycode]
			var j:int=_hot+by if _hot>=0 else 0
			if j<0 or j>=_slots.size():
				_flip(g,-1 if j<0 else 1)
				j=_slots.size()-1 if j<0 else 0
			_hover(g,j)
		KEY_PAGEUP,KEY_PAGEDOWN: _flip(g,1 if e.keycode==KEY_PAGEDOWN else -1)
		KEY_SPACE:
			if not e.echo and _slots:
				if _hot<0: _hover(g,0)
				else: g._click(_slots[_hot].id,e.shift_pressed)
		KEY_HOME: _page=0; refresh(g); _hover(g,0 if _slots else -1)
		_: return false
	return true

func mouse(g,e:InputEventMouse)->bool:
	if not active: return false
	_point=e.position
	var i:=_item_at(_point)
	if _chosen!="":
		if e is InputEventMouseMotion:
			_dragging=_dragging or _point.distance_to(_press)>9.
			g._redraw()
		elif e is InputEventMouseButton and not e.pressed:
			var uid:=_chosen
			var take:bool=(_dragging and Rect2(604,457,645,229).has_point(_point)) or (not _dragging and i>=0 and _slots[i].id==uid)
			abort()
			if take and e.button_index==MOUSE_BUTTON_LEFT and g.s.inv.items.has(uid):
				if g._eligible(uid): g._click(uid,false)
				else: _hover(g,i)
			g._redraw()
		return true
	if g._drag!="": return false
	_hover(g,i)
	if not AREA.has_point(_point): return false
	if not e is InputEventMouseButton or not e.pressed: return true
	if e.double_click: return true
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP: _flip(g,-1)
		MOUSE_BUTTON_WHEEL_DOWN: _flip(g,1)
		MOUSE_BUTTON_RIGHT:
			if i>=0: g._click(_slots[i].id,true)
		MOUSE_BUTTON_LEFT:
			if TOGGLE.has_point(_point): open(g,false)
			elif i>=0:
				_chosen=_slots[i].id
				_press=_point
			elif UP.has_point(_point): _flip(g,-1)
			elif DOWN.has_point(_point): _flip(g,1)
			elif LAST.has_point(_point) and g._can_pack(): g.p.command.emit("trade_pack")
	return true

func update(g,dt:float)->void:
	if active and _turn>0.:
		_turn=maxf(0.,_turn-dt*5.)
		g.queue_redraw()

func _timber(g,r:Rect2,y:float,h:float,light:=1.)->void:
	# 同一架子保留三块不同的搁板。图中竖档不压到中间那排货。
	var size:=Rack.get_size()
	var src:=Rect2(0,y*size.y/253.,size.x*.507,h*size.y/253.)
	light*=.78 if T.deep else 1.
	g.draw_texture_rect_region(Rack,r,src,Color(light,light,light))

func draw(g)->void:
	var shift:=-123.*_turn*_turn
	var x:=-4.+shift
	_timber(g,Rect2(x,29,590,96),0,37,.77)
	_timber(g,Rect2(x,113,590,189),0,64,1.15)
	_timber(g,Rect2(x,302,590,185),64,53,1.18)
	_timber(g,Rect2(x,487,590,185),117,48,1.16)
	_timber(g,Rect2(x,672,590,96),165,46,.86)
	_timber(g,Rect2(x,768,590,98),211,42,.78)
	g._button(TOGGLE,"看货簿")
	if _pages()>1:
		g._button(UP,"‹")
		g._button(DOWN,"›")
		g._text(g,Vector2(385,85),"%d / %d"%[_page+1,_pages()],18,T.SOFT,92,HORIZONTAL_ALIGNMENT_CENTER)
	for i in _slots.size():
		var row:Dictionary=_slots[i]
		var item:Dictionary=g.s.inv.items.get(row.id,{})
		if not item: continue
		var r:=_position(i)
		var selected:int=row.units.filter(func(uid):return uid in g.p.sale_ids).size()
		var left:int=row.units.size()-selected
		var size:=Goods.size_for(item.kind)
		size*=minf(1.28,minf(138./size.x,119./size.y))
		var box:=Rect2(Vector2(r.get_center().x-size.x*.5,r.end.y-size.y+7),size)
		if left>0 and not (_dragging and _chosen==row.id and left==1):
			Props.shadow(g,Vector2(r.get_center().x,r.end.y+3),size.x)
			if i==_hot and not T.reduced: box.position.y-=10.
			Goods.draw(g,Study.study(item),box)
		var batch_pick:bool=selected>0 and g._guest.has("shift_limit")
		if row.units.size()>1 or (not left and not batch_pick):
			var field:=Rect2(r.end-Vector2(61,29),Vector2(66,38))
			T.carbon(g,field,.96)
			g._text(g,field.position+Vector2(0,28),"×%d"%left if left else "已取",T.CAPTION,T.PAPER,65,HORIZONTAL_ALIGNMENT_CENTER)
		if batch_pick:
			var mark:=r.position+Vector2(0,15) if left else r.get_center()+Vector2(-r.size.x+12,-12)
			g._pick_mark(g,mark,int(r.size.x),row.units)
		if _hot==i: g.draw_line(Vector2(r.position.x+30,r.end.y+13),Vector2(r.end.x-30,r.end.y+13),T.PAPER,2.)
	if _hot>=0 and _hot<_slots.size() and g.s.inv.items.has(_slots[_hot].id):
		Props.caption(g,_facts(g,g.s.inv.items[_slots[_hot].id]),Vector2(288,729),568,18)
	elif not _items: Props.caption(g,"货架空了",Vector2(288,729),400)
	if g._can_pack(): g._button(LAST,"翻随身包")
	if _dragging and g.s.inv.items.has(_chosen):
		var kind:String=g.s.inv.items[_chosen].kind
		var sz:=Goods.size_for(kind)
		Goods.draw(g,Study.study(g.s.inv.items[_chosen]),Rect2(_point-sz*.5,sz))
