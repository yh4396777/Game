extends Control
## Landmarks are etched once. Routes, signatures and labels only use current knowledge.
const T=preload("res://ui/theme.gd")
const PRINT=preload("res://art/harbor_etching.png")
const SHEET=Rect2(0,0,458,366)
const PORTS:={"L":Vector2(313,86),"R":Vector2(108,112),"T":Vector2(342,248)}
const PIER:=Vector2(180,310)
const CHALK:=Color("e5d9bb")
const INK:=Color("162229")
var path:=""
var tide:=""
var paid:=0
var seals:Dictionary={}
var active:=""
var local:=false
var large:=false
var selected_only:=false
var waybill:=false

func attach(p,route:String,highlight:String,hand:bool)->void:
	var state=p.s.coast
	var frame:=Control.new()
	frame.position=Vector2(45,134)
	frame.size=Vector2(458,366)
	frame.clip_contents=false
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	p.card.add_child(frame)
	size=Vector2(458,366)
	frame.scale=Vector2.ONE*(1.28 if p.large_type else 1.06)
	large=p.large_type
	path=route
	active=highlight
	paid=state.voyage.get("paid",0)
	seals=p.s.local_trade.progress if hand else state.stamps
	local=hand
	selected_only=not hand and (p.arg in ["cargo","account"] or p.arg=="sea" and (state.voyage or state.receipt))
	if not hand and path.is_empty() and p.arg.get_slice(":",0) not in ["flags","charter"]:
		tide=state.tide(p.s,p.s.day.day+p.get_meta("voyage_delay",0))
	mouse_filter=MOUSE_FILTER_IGNORE
	frame.add_child(self)

# On a signed draft the map itself is the packing list. The print and its
# annotations turn together. The adjacent bill remains upright for reading.
func manifest(p,rows:Array)->void:
	waybill=true
	path=p.s.coast.route(rows)
	selected_only=true
	large=p.large_type
	mouse_filter=MOUSE_FILTER_IGNORE
	size=SHEET.size
	scale=Vector2.ONE*(1.76 if large else 1.51)
	rotation=-.048
	position=Vector2(5.,roundf((p.card.size.y-size.y*scale.y)*.5+20))
	p.card.add_child(self)
	for row in rows:
		var k:String=row.port
		var port:String=p.s.coast.PORTS[k].name
		var cargo:String=p.s.inv.info(row.kind).name
		var at:Vector2={"L":Vector2(210,19),"R":Vector2(10,138),"T":Vector2(258,279)}[k]
		for i in 2:
			# Print at final pixel size, outside the tilted texture transform.
			var center:Vector2=position+((at+Vector2(49,12+23*i))*scale).rotated(rotation)
			var item_size:=T.px(T.BODY if i else T.LINE_ITEM)
			var rect:=Rect2(center.round()-Vector2(129,25),Vector2(258,50))
			var label:=T.label(p.card,port if not i else cargo,rect,item_size,CHALK if not i else T.FOCUS,HORIZONTAL_ALIGNMENT_CENTER)
			label.add_theme_font_override("font",T.story())
			label.add_theme_color_override("font_outline_color",Color("111a2199"))
			label.add_theme_constant_override("outline_size",3)
			label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
			if i: label.accessibility_name="第%d站，%s，%s"%[path.find(k)+1,port,cargo]

func caption(word:String,pos:Vector2,bright:bool)->void:
	var px:=roundi(T.px(T.LINE_ITEM)/get_global_transform().get_scale().x)
	var face:=T.story()
	var at:=pos-Vector2(face.get_string_size(word,0,-1,px).x*.5,0)
	draw_string_outline(face,at,word,0,-1,px,5,Color("121a20bd"))
	draw_string(face,at,word,0,-1,px,T.FOCUS if bright else T.SHEET)

func _passage(a:Vector2,b:Vector2,color:Color)->void:
	var axis:=a.direction_to(b)
	var normal:=axis.orthogonal()
	var length:=a.distance_to(b)
	var bend:=minf(14.,length*.06)
	# A soft sweep of the navigator's pencil. Break the stroke before each port.
	var last:=a
	for i in 41:
		var t:=i/40.
		var point:=a.lerp(b,t)+normal*(sin(t*PI)*bend+.45*sin(t*32.))
		if i>2 and i<39 and i%4!=0:
			draw_line(last,point,color,1.2+sin(i*1.3)*.28,true)
		if i==22:
			for side in [-1.,1.]:
				draw_line(point,point-axis*7.+normal*side*3.,color,1.35,true)
		last=point

func _course()->void:
	var prev:=PIER
	var line:=path if path else tide
	for i in line.length():
		var target:Vector2=PORTS[line[i]]
		_passage(prev,target,Color(CHALK,.62) if path.is_empty() else (T.MINT if i<paid else CHALK))
		prev=target
	for k in PORTS:
		if selected_only and k not in path: continue
		var pos:Vector2=PORTS[k]
		var lit:bool=k in path or k==active or k in seals
		if k in path:
			var num:=str(path.find(k)+1)
			draw_circle(pos,10,INK,true,-1.,true)
			draw_arc(pos,10.,-.9,5.12,32,CHALK,1.1,true)
			draw_string(T.story(),pos+Vector2(-10,5.5),num,HORIZONTAL_ALIGNMENT_CENTER,20,15,T.PAPER)
		else:
			draw_circle(pos,4 if lit else 3,CHALK,true,-1.,true)
			if lit: draw_arc(pos,8,0,TAU,24,CHALK,1.,true)
		if waybill: continue
		var label:String=({"L":"广播室","R":"邮局","T":"旅店"} if local else {"L":"白塔礁","R":"苇湾","T":"剧场"})[k]
		caption(label,{"L":Vector2(244,54),"R":Vector2(61,157),"T":Vector2(305,288)}[k],lit)
	draw_circle(PIER,4.5,CHALK,true,-1.,true)
	if not waybill: caption("老雷的店",Vector2(213,344),true)

func _draw()->void:
	T.shade(self,SHEET.grow(38),Vector2(.54,.55),.97)
	draw_texture_rect(PRINT,Rect2(2,4,458,366),false,Color(0,0,0,.65))
	draw_texture_rect(PRINT,SHEET,false,Color(.89,.9,.91))
	_course()
