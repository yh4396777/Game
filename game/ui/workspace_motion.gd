extends RefCounted
## Only position, scale and the pin enter the layout. The machine and material
## draft remain owned by the original panel while the pointer is captured.
const Bag=preload("res://ui/facility_bag.gd")
const EDGE:=Vector2(1600,900)
const PAD:=Vector2(10,14)
var panes:={}
var captured:Control
var corner:=Vector2.ZERO
var initial:=Vector2.ZERO
var ratio:=1.
var press:=Vector2.ZERO

static func saved(layout:Dictionary,key:String,fallback:Vector2) -> Array:
	var entry=layout.get(key,[])
	if entry is Array and entry.size()==5 and entry[3] is bool and entry[4] is bool:
		if entry.slice(0,3).all(func(n):return (n is int or n is float) and is_finite(n)):
			return [Vector2(entry[0],entry[1]),float(entry[2]),entry[3]]
	return [fallback,1.,false]

static func store(layout:Dictionary,key:String,window:Control,pinned:=false) -> void:
	layout[key]=[window.position.x,window.position.y,window.scale.x,pinned,true]

func attach(p) -> void:
	var mode:String=p.arg.get_slice(":",0)
	var setting:="upgrade" if mode=="fill" and p.arg.get_slice(":",2)=="upgrade" else "production"
	if mode in ["shop","furniture","expand","pending","unlocked","stored","owned","plan"]: setting="catalogue"
	_bind(p,p.card,setting+"/machine")
	for node in p.get_children():
		if node is Bag: _bind(p,node,setting+"/pouch")

func _bind(p,win:Control,key:String) -> void:
	var layout:Dictionary=p.s.inv.window_layout
	panes[win]={"key":key,"home":win.position}
	var position_key:=key
	if win is Bag and layout.has("machine/pins/pouch"): position_key="machine/pins/pouch"
	var entry:=saved(layout,position_key,win.position)
	if win is Bag: win.pinned=entry[2]
	_set_rect(p,win,entry[0],entry[1])

func _set_rect(p,win:Control,at:Vector2,scale_factor:float) -> void:
	win.scale=Vector2.ONE*(clampf(scale_factor,.8,1.35) if win is Bag else 1.)
	var old:=win.position
	win.position=at.clamp(PAD,(EDGE-PAD-win.size*win.scale).max(PAD))
	if win==p.card and p._wash: p._wash.position+=win.position-old
	win.queue_redraw()

func _save(p,win:Control) -> void:
	var layout:Dictionary=p.s.inv.window_layout
	var key:String=panes[win].key
	if win is Bag:
		store(layout,key,win,win.pinned)
		if win.pinned: store(layout,"machine/pins/pouch",win,true)
		else:
			layout.erase("machine/pins/pouch")
			for name in ["production/pouch","upgrade/pouch"]:
				if layout.get(name) is Array and layout[name].size()==5: layout[name][3]=false
	else: store(layout,key,win)

func cancel(p) -> void:
	if not is_instance_valid(captured): return
	_set_rect(p,captured,initial,ratio)
	captured=null

func _move(p,point:Vector2) -> void:
	var delta:=point-press
	if corner!=Vector2.ZERO:
		var extent:=captured.size
		var zoom:=clampf(ratio+delta.dot(corner)/(extent.x+extent.y),.8,1.35)
		var offset:=extent*(ratio-zoom)*Vector2(float(corner.x<0),float(corner.y<0))
		_set_rect(p,captured,initial+offset,zoom)
		return
	var at:=initial+delta
	if p.s.inv.window_layout.get("snap",true)!=false:
		for other in panes:
			if other==captured: continue
			var box:Rect2=other.get_global_rect()
			for x in [box.end.x+10.,box.position.x-captured.size.x*ratio-10.]:
				if absf(at.x-x)<=10.: at.x=x
			if absf(at.y-box.position.y)<=10.: at.y=box.position.y
	_set_rect(p,captured,at,ratio)

# 拖动前按这次按下的实际位置核对。鼠标上次经过的控件可能属于被遮住的另一窗。
static func _header_control(parent:Node,point:Vector2)->bool:
	for node in parent.get_children():
		if node is CanvasItem and not node.is_visible_in_tree(): continue
		if node is Control:
			var local:Vector2=node.get_global_transform_with_canvas().affine_inverse()*point
			var inside:=Rect2(Vector2.ZERO,node.size).has_point(local)
			if inside and node.mouse_filter!=Control.MOUSE_FILTER_IGNORE: return true
			if not inside and node.clip_contents: continue
		if node.get_child_count() and _header_control(node,point): return true
	return false

func handle(p,ev:InputEvent) -> bool:
	if captured:
		if ev is InputEventKey and ev.pressed and ev.keycode==KEY_ESCAPE: cancel(p)
		elif ev is InputEventMouseButton:
			if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed: cancel(p)
			elif ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
				_move(p,ev.position)
				_save(p,captured)
				captured=null
		elif ev is InputEventMouseMotion: _move(p,ev.position)
		return true
	if not ev is InputEventMouseButton or ev.button_index!=MOUSE_BUTTON_LEFT or not ev.pressed: return false
	var hit:Control
	for win in panes:
		if win.get_global_rect().has_point(ev.position) and (not hit or win.get_index()>hit.get_index()): hit=win
	if not hit: return false
	if hit==p.card and p._wash: p.move_child(p._wash,-1)
	p.move_child(hit,-1)
	var offset:Vector2=(ev.position-hit.position)/hit.scale
	corner=Vector2.ZERO
	if hit is Bag and (offset.x<17 or hit.size.x-offset.x<17) and (offset.y<17 or hit.size.y-offset.y<17):
		corner=(offset-hit.size*.5).sign()
	elif hit is Bag and hit.PIN.has_point(offset):
		hit.pinned=not hit.pinned
		hit.queue_redraw()
		_save(p,hit)
		return true
	elif offset.y>77 or _header_control(hit,ev.position): return false
	elif ev.double_click:
		_set_rect(p,hit,panes[hit].home,1.)
		_save(p,hit)
		return true
	captured=hit
	initial=hit.position
	ratio=hit.scale.x
	press=ev.position
	return true
