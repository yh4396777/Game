extends RefCounted
## 机器旁的粉板只管这一台。左边放成本，右边拿实物，烤坏的这一盘仍须另作决定。
const T=preload("res://ui/theme.gd")
const Tray=preload("res://art/bench_tray.png")
const Art=preload("res://art/galley_slate.png")
const Icons=preload("res://ui/icons.gd")

# 木台上的托盘能整盘提起。移出盘面、切走窗口或按返回都不算取货。
class Hold extends Node2D:
	var slip:=Vector2.ZERO
	var origin:=Vector2.ZERO
	var down:=false
	var row:Button
	var still:=false

	func mount(b:Button,freeze:bool)->void:
		row=b
		row.add_child(self)
		still=freeze
		row.gui_input.connect(_on_input)
		row.button_up.connect(release)

	func release()->void:
		down=false
		slip=Vector2.ZERO
		row.queue_redraw()

	func _on_input(event:InputEvent)->void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin=event.position
				down=true
			else: release()
		elif down and event is InputEventMouseMotion and not still:
			slip=(event.position-origin).limit_length(19.)
			row.queue_redraw()

	func _notification(code:int)->void:
		if code in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and down:
			release()
			row.disabled=true
			row.disabled=false

static func hang(p)->void:
	var board:=NinePatchRect.new()
	board.name="WorkSlate"
	board.texture=Art
	board.mouse_filter=Control.MOUSE_FILTER_IGNORE
	board.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var edge:=roundi(Art.get_width()*.105)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: board.set_patch_margin(side,edge)
	board.scale=Vector2.ONE*(630./Art.get_width())
	board.size=p.card.size/board.scale
	p.card.add_child(board)
	p.card.move_child(board,0)
	p.card.set_meta("own_surface",true)

static func sample(row:Button,kind:String,area:Rect2,still:bool)->void:
	var active:=row.has_focus() or row.is_hovered()
	var lift:=0. if still else (-2. if row.button_pressed else 2.5 if active else 0.)
	area.position.y-=lift
	Icons.stock(row,kind,area,Color.WHITE,false,0,lift)

static func _ready_batch(row:Button,hand:Hold,verb:Label)->void:
	var held:bool=hand.down and not hand.still
	var hot:bool=row.has_focus() or row.is_hovered()
	var tray:=Rect2(hand.slip+Vector2(0,-5 if held else 0),Vector2(row.size.x,250))
	hand.position=tray.position
	var shadow:=tray
	shadow.position+=Vector2(2,14 if held else 8)
	row.draw_texture_rect(Tray,shadow,false,Color(.01,.015,.022,.56))
	row.draw_texture_rect(Tray,tray,false)
	if hot:
		var w:=verb.get_theme_font("font").get_string_size(verb.text,0,-1,verb.get_theme_font_size("font_size")).x
		var point:=verb.position-row.position+Vector2((verb.size.x-w)*.5,verb.size.y*.5+25.)
		row.draw_line(point+Vector2(0,1),point+Vector2(w,0),T.GOLD,1.8,true)

static func _stock(hand:Hold,out:Dictionary,lots:int)->void:
	var kind:String=out.keys()[0]
	var units:=int(out[kind]/lots)
	var group_gap:=26.
	var across:=hand.row.size.x-124.
	var side:=minf(172.,(across-(lots-1)*group_gap)/(lots*(1.+.70*(units-1))))
	var span:=side*(1.+.70*(units-1))
	var start:=(hand.row.size.x-span*lots-(lots-1)*group_gap+side)*.5
	var art:=Rect2(-side*.5,-side*.5,side,side)
	for lot in lots:
		for i in units:
			# 图标自身有局部变换。每件物品都用独立支点，只跟托盘整盘移动。
			var piece:=Node2D.new()
			piece.position=Vector2(start+lot*(span+group_gap)+i*.70*side,128.-(i%2)*6.)
			if kind=="bread": piece.rotation=[-.076,.081,.027,-.042,-.117,.098][(lot*units+i)%6]
			hand.add_child(piece)
			piece.draw.connect(Icons.stock.bind(piece,kind,art))

static func claim(p,id:String,out:Dictionary,lots:int,basis:int)->void:
	var row:Button=p._btn("","facility/claim:"+id,56,308,754,true,331,T.px(20))
	row.set_meta("entry",true)
	row.set_meta("custom_focus",true)
	row.set_meta("tray",true)
	for state in ["hover","pressed"]: row.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	row.accessibility_name="整批领取，"+p.s.inv.info(out.keys()[0]).name+" ×"+str(out.values()[0])
	var x:=577 if basis>0 else 325
	var verb:Label=p._label("整批领取",x,568,216,58,T.px(21))
	verb.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if basis>0:
		var cost:Label=p._label("材料成本　%d G"%basis,67,568,452,58,T.px(19),T.SOFT)
		cost.mouse_filter=Control.MOUSE_FILTER_STOP
	var hand:=Hold.new()
	hand.mount(row,p.quiet_motion)
	_stock(hand,out,lots)
	row.draw.connect(_ready_batch.bind(row,hand,verb))
