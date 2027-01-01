extends "res://world/bench_cast.gd"
## Fitting coordinates in cabinet space, with +Z towards the shopkeeper.
## Only the controller can move a fitting. Animation stays below its pivot.
const BRASS := "d2a15e"
const BRONZE := "946139"
const STEEL := "adb9b9"
const CREAM := "e4d1ac"
const INK := "16161c"
const IRON := "3b3b40"
const BAKELITE := "282327"
const DARK := "100f13"
const RED := "ae3a22"
const SEA := "42716d"
const WOOD_DARK := "542c22"

var pieces := {}
# 操作台以实际压到的键帽命中。其他展示机仍用装配时的原深度。
var caps:Dictionary={}
var plate := Vector3.ZERO
var plate_size := Vector2.ZERO
var floor_y := -1.34
const DISC_RADIUS := 1.116
const DISC_TRAVEL := Vector3(3.18,.78,0.)
var disc_center := Vector3(-.487,.638,0.)
var _parts: Dictionary
var _model: String
var _case_serial: String
var _body: Node3D
var _pilot: ShaderMaterial
var _dial: ShaderMaterial
var _scale_marks: Array[Label3D] = []
var _lamp_state := -1
var _needle: Node3D
var revolutions:=0.
var _spin: Node3D
var _arm: Node3D
var _speed := 0.
var _angle := 0.
var _pressings: Array[Node3D] = []
var _lifted := false
var _last_mode := -1
var _heads := []
var _fan_nodes := []
var _phase := 0.
var _sway := 0.
const HUB := Vector3(0,.39,0)

func build(model: String, parts: Dictionary, serial: String="", pressing_title: String="") -> void:
	for child in get_children(): child.free()
	pieces.clear()
	caps.clear()
	_finishes.clear()
	_model=model
	_case_serial=serial
	_parts=parts
	_spin=null
	_arm=null
	_needle=null
	_dial=null
	_scale_marks.clear()
	_lamp_state=-1
	_pressings.clear()
	_lifted=false
	_speed=0.
	_angle=0.
	_last_mode=-1
	_heads.clear()
	_fan_nodes.clear()
	_sway=0.
	_phase=0.
	_body=_part("body",Vector3.ZERO)
	match model:
		"radio": _radio()
		"record": _turntable(pressing_title)
		"box": _music_box()
		"fan": _fan()
	animate(0.,false,0,false)

func _part(slot: String, at: Vector3) -> Node3D:
	var p:=_pivot(self,at)
	p.name=slot
	pieces[slot]=p
	return p

func _punch(parent:Node3D,at:Vector3,r:float,slot:="") -> void:
	# 同一台机器的铭牌和背盖留同一组冲点，换件保留原来的印记。
	var stamp:=_case_serial if slot=="" else str(_parts.get(slot,{}).get("serial","")).get_slice("-",0)
	if stamp=="": return
	var pattern:=hash(stamp)
	for i in 3:
		var shift:=float((pattern>>(i*2))&3)-1.5
		_disc(parent,at+Vector3((i-1)*r*3.5,r*shift,r*.12),r,r*.6,"805533",MATTE)

func _original(slot: String) -> bool:
	return _parts.get(slot,{}).get("variant","original")=="original"

func _fault(slot: String) -> bool:
	return _parts.get(slot,{}).get("broken",false)

func set_tuning(ratio: float) -> void:
	if _needle: _needle.position.x=1.76*(clampf(ratio,0.,1.)-.5)

func screw_heads(assembly:Node3D=null)->Array:
	if not assembly: return _heads
	# 风扇的螺钉跟着机头摇摆，和普通机身相比多一层转轴。
	var holder:Node3D=assembly.get_child(0) if _model=="fan" else assembly
	return holder.get_children()

func set_turn(turn: float) -> void:
	for head: Node3D in _heads:
		head.rotation.z=-turn
		head.position.z=-turn*.019

func set_disc_lift(height: float, offset: float) -> void:
	if _model!="record" or not _spin: return
	_lifted=height>.001 or offset>.001
	_spin.position=disc_center+DISC_TRAVEL*Vector3(clampf(offset,0.,1.),clampf(height,0.,1.),0.)
	if _lifted:
		_speed=0.
		_arm.rotation.y=0.
		_arm.position.y=.849

func animate(delta: float, active: bool, mode: int, lit: bool) -> void:
	if _lamp_state!=int(lit):
		_lamp_state=int(lit)
		if _pilot:
			_pilot.set_shader_parameter("pigment",Color("f48430" if lit else "4a2019"))
			_pilot.set_shader_parameter("glow",2.6 if lit else 0.)
		if _dial:
			_dial.set_shader_parameter("pigment",Color("bc7934" if lit else "393632"))
			_dial.set_shader_parameter("glow",.58 if lit else 0.)
			for mark in _scale_marks: mark.modulate=Color(BAKELITE if lit else "c5aa7c")
	if not _pressings.is_empty() and _last_mode!=mode:
		for i in _pressings.size(): _pressings[i].visible=i==mode
		_last_mode=mode
		_angle=0.
		_speed=0.
	if _lifted: active=false
	if _arm:
		# Lift before crossing the rim, settle the stylus into the groove.
		_arm.rotation.y=move_toward(_arm.rotation.y,-.69 if active else 0.,delta*1.43)
		_arm.position.y=.849+.075*sin(-_arm.rotation.y*4.55)+.096*_arm.rotation.y
	if not _spin: return
	var rate: float={"fan":11.+7.*mode,"record":3.49,"box":1.54}.get(_model,0.)
	_speed=move_toward(_speed,rate if active else 0.,delta*(23. if _model=="fan" else 6.))
	if active and _model=="record": revolutions+=_speed*delta/TAU
	_angle=fposmod(_angle+_speed*delta,TAU)
	match _model:
		"fan":
			_spin.rotation.z=-_angle
			_phase+=delta*1.52
			var swinging: bool=active and pieces.swing.visible and _parts.has("swing") and not _fault("swing")
			_sway=lerpf(_sway,.42*sin(_phase) if swinging else 0.,1.-exp(-delta*9.))
			for node: Node3D in _fan_nodes:
				node.rotation.y=_sway
				var offset: Vector3=node.get_parent().position-HUB
				node.position=offset.rotated(Y,_sway)-offset
		"record": _spin.rotation.y=-_angle
		"box": _spin.rotation.x=_angle

func _pilot_lamp(at: Vector3) -> void:
	_disc(_body,at,.087,.059,BRONZE)
	_pilot=_disc(_body,at+Z*.031,.06,.045,"f48430",ENAMEL).material_override

func _badge(at: Vector3, size: Vector2, title: String) -> void:
	_block(_body,at,Vector3(size.x,size.y,.04),BRASS,.034,METAL)
	_block(_body,at+Z*.021,Vector3(size.x-.046,size.y-.04,.009),WOOD_DARK,.012)
	_ink(_body,at+Z*.03+Y*size.y*.077,title,size.y*.388,CREAM)
	_punch(_body,at+Z*.026-Y*size.y*.255,size.y*.043)
	for s in [-1,1]: _disc(_body,at+Vector3(s*(size.x*.5-.056),0,.028),.018,.012,BRASS)
	plate=at+Z*.039
	plate_size=size

func _dial_knob(at: Vector3, r: float) -> void:
	_disc(_body,at-Z*.07,r*1.12,.045,BRONZE)
	_disc(_body,at-Z*.043,r*.66,.042,DARK)
	_disc(_body,at-Z*.012,r*.17,.095,STEEL)
	var wheel:=_part("knob",at)
	_disc(wheel,Z*.046,r,.169,INK,MATTE)
	_disc(wheel,Z*.131,r*.88,.035,BRASS)
	_disc(wheel,Z*.148,r*.779,.033,BAKELITE,ENAMEL)
	for i in 28:
		var v:=i*TAU/28.
		var p:=Vector3(cos(v),sin(v),0)
		var ridge:=_block(wheel,p*r+Z*.041,Vector3(.024,r*.112,.116),IRON,.008,METAL)
		ridge.rotation.z=v
	_block(wheel,Vector3(0,r*.636,.172),Vector3(.023,r*.28,.01),CREAM)
	_disc(wheel,-Z*.045,r*.26,.014,BRONZE,METAL,r*.1)

func _back(at: Vector3, w: float, h: float, tint: String, mark: String) -> void:
	var cover:=_part("cover",at)
	var corner:=.427 if _model=="fan" else .105
	_block(cover,Vector3.ZERO,Vector3(w,h,.115),tint,corner,WOOD if _model in ["record","box"] else ENAMEL)
	_block(cover,Z*.071,Vector3(w-.115,h-.115,.061),IRON,corner-.024,METAL,.047)
	_block(cover,-Z*.058,Vector3(w*.47,h*.36,.022),BRONZE,.02,METAL)
	_block(cover,-Z*.071,Vector3(w*.47-.048,h*.36-.041,.007),BAKELITE)
	_ink(cover,Vector3(0,0,-.079),mark,minf(.14,w*.048),CREAM,true)
	var paper:=_pivot(cover,Vector3(.065,0,.065))
	paper.rotation.z=-.077
	_block(paper,Vector3.ZERO,Vector3(w*.59,h*.48,.011),"cfad7f")
	_ink(paper,Vector3(0,h*.077,.012),{
		"record":"旧港码头   ·   纪念演出","fan":"南堤  /  检修",
		"box":"旧港工房   ·   试听机","radio":"港务台   93.6"}[_model],w*.045,WOOD_DARK)
	var signoff:String={"record":"调音　沈","fan":"南楼维修班","box":"校音　沈","radio":"值班室留用"}[_model]
	_ink(paper,Vector3(-w*.054,-h*.095,.012),signoff if _original("cover") else "补配新盖",w*.035,WOOD_DARK)
	_punch(paper,Vector3(w*.132,-h*.093,.006),w*.009,"cover")
	_block(paper,Vector3(0,h*.24,.012),Vector3(w*.22,.101,.008),"c38c50").rotation.z=.06
	var x:=w*.5-.16
	var screw:=_part("screw",Vector3(-x,at.y,at.z-.086))
	for side in [-1,1]:
		var dx: float=side*x
		var head:=_pivot(screw,X*(x+dx))
		_heads.append(head)
		_disc(cover,Vector3(dx,0,-.058),.113,.024,DARK)
		_disc(head,Vector3.ZERO,.097,.043,BRASS)
		_disc(head,Z*.068,.042,.117,STEEL)
		var slot:=_block(head,-Z*.023,Vector3(.169,.023,.008),INK)
		slot.rotation.z=.55
		for i in 5:
			var p:=Vector3(side*w*(.27+.032*i),h*.24,-.059)
			_block(cover,p,Vector3(w*.015,h*.26,.012),DARK,.026)
			_block(cover,p+X*w*.007,Vector3(.008,h*.233,.01),BRONZE)
	for side in [-1,1]:
		_block(cover,Vector3(side*w*.34,-h*.32,-.06),Vector3(w*.16,.052,.012),DARK,.026)

func _cabinet(w: float, h: float, d: float, y: float, tint: String, finish: int, trim: String, mark: String) -> void:
	var mid:=Vector3(0,y,0)
	var size:=Vector3(w,h,d)
	var face:=d*.5
	_block(_body,mid,size,tint,.209,finish,.141,.079)
	# The front baffle is recessed. Rails, feet and seams remain on the shell.
	_block(_body,mid+Z*(face-.113),Vector3(w-.213,h-.213,.187),IRON,.096,METAL)
	_block(_body,mid+Z*(face-.02),Vector3(w-.268,h-.268,.048),trim,.095,ENAMEL)
	_block(_body,mid+Z*face,Vector3(w-.198,h-.198,.043),BRASS,.131,METAL,.033)
	_block(_body,mid-Z*(face-.084),Vector3(w-.265,h-.265,.041),DARK,.066,MATTE,.062)
	_block(_body,mid-Z*(face-.207),Vector3(w-.271,h-.265,.158),BRONZE,.069,METAL,.053)
	for sx in [-1,1]:
		for sz in [-1,1]:
			var foot:=_disc(_body,Vector3(sx*(w*.5-.4),y-h*.5-.063,sz*(face-.27)),.141,.132,BAKELITE,MATTE)
			foot.rotation.x=PI*.5
	floor_y=y-h*.5-.129
	_back(mid-Z*(face-.015),w-.302,h-.302,tint,mark)

func _radio() -> void:
	_cabinet(4.,2.14,1.41,-.105,"262930",ENAMEL,"302e2b","R • 88")
	_block(_body,Vector3(-1.063,-.104,.724),Vector3(1.46,1.747,.046),BRONZE,.074,CLOTH)
	_block(_body,Vector3(-1.063,-.104,.748),Vector3(1.477,1.768,.038),BRASS,.08,METAL,.032)
	for i in 3:
		_block(_body,Vector3(-1.062,-.608-i*.095,.77),Vector3(1.464,.037,.034),BRASS,.016,METAL)
	_badge(Vector3(-1.061,.342,.766),Vector2(1.17,.332),"雾港  ·  R  88")
	var dial:=_pivot(_body,Vector3(.733,.345,.734))
	_block(dial,Vector3.ZERO,Vector3(2.05,.748,.081),BRASS,.09,METAL)
	_block(dial,Z*.04,Vector3(1.974,.675,.041),DARK,.066)
	_dial=_block(dial,Z*.059,Vector3(1.886,.606,.023),"bc7934",.039,SCALE).material_override
	_block(dial,Vector3(0,-.031,.071),Vector3(1.811,.018,.007),WOOD_DARK)
	for n in 41:
		var ht:=.091 if n%5==0 else .037
		_block(dial,Vector3((n-20)*.044,-.047-ht*.5,.074),Vector3(.012,ht,.005),INK)
		if n%10==0: _scale_marks.append(_ink(dial,Vector3((n-20)*.043,.047,.078),str(88+n/2),.09,BAKELITE))
	_scale_marks.append(_ink(dial,Vector3(0,.193,.078),"F M    /    H A R B O R",.069,WOOD_DARK))
	_needle=_block(dial,Vector3(0,0,.085),Vector3(.024,.581,.014),RED)
	set_tuning(.2)
	_dial_knob(Vector3(.733,-.471,.801),.367)
	_disc(_body,Vector3(1.455,-.552,.746),.185,.086,BRONZE)
	caps.band=_disc(_body,Vector3(1.455,-.552,.82),.155,.12,BAKELITE,ENAMEL)
	_pilot_lamp(Vector3(1.453,-.236,.739))
	_ink(_body,Vector3(.025,-.55,.736),"FM",.127,BRASS)
	for sx in [-1,1]:
		_block(_body,Vector3(sx*1.232,.987,0),Vector3(.192,.085,.266),BRONZE,.04,METAL)
		_block(_body,Vector3(sx*1.227,1.12,0),Vector3(.113,.291,.184),IRON,.042,METAL)
		_disc(_body,Vector3(sx*1.227,1.238,0),.12,.213,BRASS)
	_rod(_body,Vector3(-1.227,1.243,0),Vector3(1.227,1.243,0),.083,BRASS)
	_rod(_body,Vector3(-.94,1.243,0),Vector3(.94,1.243,0),.111,WOOD_DARK,MATTE)
	_audio_parts(1.,-.106,-.329,false)

func _plug(at: Vector3) -> void:
	var plug:=_part("plug",at)
	_block(plug,Vector3.ZERO,Vector3(.48,.21,.162),CREAM,.038,ENAMEL)
	_block(plug,-Z*.089,Vector3(.35,.095,.02),WOOD_DARK if _fault("plug") else RED,.024)
	for n in 4:
		var x:=n*.103-.1545
		_rod(plug,Vector3(x,0,.057),Vector3(x,0,.196),.024,BRASS)
		var shift:=.02 if n%2==1 else .0
		var tip:=Vector3(x,-.264,.017)
		if _fault("plug") and n==1: tip=Vector3(x+.037,-.162,-.026)
		_rod(plug,Vector3(x,-.079,shift),tip,.018,RED if n%2==0 else IRON,MATTE)

func _audio_parts(scale_x: float, y: float, z: float, extra: bool) -> void:
	var base:=Vector3(0,y,z)
	var h:=.828 if extra else 1.282
	# The carrier, cable clips and empty contacts stay on the chassis.
	for s in [-1.,1.]:
		var mount:=base+Vector3(0,s*h*.42,.269)
		_block(_body,mount,Vector3(3.78*scale_x,.088,.106),BRONZE,.018,METAL)
		for i in 7:
			var peg:=mount+X*((i-3)*.48*scale_x)
			_disc(_body,peg-Z*.093,.044,.219,BRASS)
			_disc(_body,peg-Z*.203,.024,.012,DARK)
	var speaker:=_part("speaker",base+Vector3(-.971*scale_x,0,0))
	var r:=.424 if extra else .677
	_disc(_body,speaker.position+Z*.171,r*.978,.063,IRON,METAL,r*.082)
	_disc(speaker,Z*.093,r,.084,STEEL)
	_disc(speaker,Z*.038,r*.88,.07,IRON,MATTE)
	_disc(speaker,Z*.018,r*.997,.074,BAKELITE,MATTE,r*.08)
	for n in 6:
		var v:=n*TAU/6.
		var p:=Vector3(cos(v),sin(v),0.)
		_rod(speaker,p*r*.91,p*r*.34-Z*.122,.039,BRONZE)
	_disc(speaker,-Z*.102,r*.55,.191,INK)
	_disc(speaker,-Z*.197,r*.43,.038,BRONZE)
	_disc(speaker,-Z*.218,r*.387,.013,"ba996a",MATTE)
	_ink(speaker,Vector3(0,.02,-.228),"春城电声",r*.138,INK,true)
	_disc(speaker,Z*.146,r*.79,.057,BAKELITE,MATTE)
	_disc(speaker,Z*.183,r*.39,.073,IRON)
	if _fault("speaker"):
		_block(speaker,Vector3(-r*.47,0,-.201),Vector3(.041,r*.65,.025),DARK).rotation.z=.61
	var board_center:=base+X*((.175 if extra else .73)*scale_x)
	var board:=_part("board",board_center)
	var w:=(1.087 if extra else 1.817)*scale_x
	_block(_body,board_center+Z*.143,Vector3(w*.966,h*.997,.142),IRON,.032,METAL,.056)
	_block(board,Vector3.ZERO,Vector3(w,h,.094),"23544a",.048,ENAMEL)
	_block(board,Z*.051,Vector3(w-.044,h-.039,.019),"54463b")
	_block(board,Vector3(0,-h*.23,-.049),Vector3(.53,.248,.079),BAKELITE,.018)
	for i in 4:
		_disc(board,Vector3(i*.103-.1545,-h*.23,-.088),.036,.014,BRASS,METAL,.012)
	for i in 5:
		var trace:=Vector3(-w*.41+i*.044,.009,-.052)
		_block(board,trace,Vector3(.013,h*.809,.012),BRASS,.005,METAL)
		_disc(board,trace+Y*h*.411,.02,.021,BRASS)
		_block(board,Vector3(0,h*(i*.176-.345),.064),Vector3(w*.829,.027,.014),BRASS)
	for row in 2:
		var line:=Vector3(w*.355,h*(.164+row*.212),-.055)
		_disc(board,line,.071,.154,IRON)
		_disc(board,line-Z*.077,.059,.018,STEEL)
		_block(board,line-Z*.086,Vector3(.078,.014,.008),DARK)
	for i in 7:
		_block(board,Vector3(-.214+i*.071,h*.228,-.065),Vector3(.029,.297,.019),STEEL)
	_block(board,Vector3(0,h*.228,-.089),Vector3(.496,.195,.06),INK)
	var mark:String={"radio":"FM","record":"海燕","box":"旧港"}[_model]
	_ink(board,Vector3(0,h*.228,-.126),mark if _original("board") else "春城",.08,CREAM,true)
	_disc(board,Vector3(w*.364,-h*.329,-.058),.065,.035,BRASS)
	if not extra:
		for i in 3:
			var bridge:=Vector3(0,.018-i*.041,-.053)
			_block(board,bridge,Vector3(1.279-i*.151,.013,.011),BRONZE,.004,METAL)
			_disc(board,bridge+X*(.639-i*.075),.019,.026,BRASS)
		_disc(board,Vector3(-w*.31,h*.12,-.13),.184,.122,BRONZE)
		for i in 5:
			_disc(board,Vector3(-w*.31,h*.12,-.132-.026*i),.194-i*.016,.024,"b96438",METAL,.038)
	if _fault("board"):
		_disc(board,Vector3(w*.22,h*.149,-.137),.088,.014,WOOD_DARK,MATTE)
		_disc(board,Vector3(w*.246,h*.116,-.147),.061,.009,DARK,MATTE)
	_plug(board_center+Vector3(0,-h*.23,-.16))
	if not extra: return
	var tone:=_part("tone",base+X*(1.213*scale_x))
	_block(_body,tone.position+Z*.147,Vector3(.676,.869,.143),IRON,.031,METAL,.049)
	var rail:=tone.position+Vector3(0,-.411,.025)
	_block(_body,rail,Vector3(.706,.106,.189),BAKELITE,.029)
	var is_old:=_original("tone")
	_block(tone,Vector3.ZERO,Vector3(.657,.853,.097),SEA if is_old else IRON,.035,ENAMEL)
	for i in 7:
		_block(_body,rail+Vector3((i-3)*.082,.058,0),Vector3(.043,.021,.063),BRASS,.007,METAL)
		_block(tone,Vector3((i-3)*.082,-.367,0.),Vector3(.054,.127,.105),BRASS,.007,METAL)
	_block(tone,Vector3(0,.168,-.075),Vector3(.558,.251,.082),BAKELITE,.034)
	_ink(tone,Vector3(0,.168,-.125),"回潮" if is_old else "T 2",.104,CREAM,true)
	_ink(tone,Vector3(0,-.161,-.055),"合唱　沈" if is_old else "春城电声",.077,CREAM,true)
	_block(tone,Z*.056,Vector3(.534,.51,.025),CREAM,.023)
	_ink(tone,Z*.075,"旧港 · 合唱\n沈  手制" if is_old else "春城电声",.087,WOOD_DARK)

func _turntable(pressing_title: String="") -> void:
	_cabinet(4.,1.48,2.707,-.333,"75422d",WOOD,"392824","H Y  2")
	_audio_parts(1.,-.333,-.961,true)
	_pilot_lamp(Vector3(.782,-.346,1.385))
	_dial_knob(Vector3(1.356,-.33,1.442),.308)
	_badge(Vector3(.012,-.331,1.385),Vector2(1.148,.37),"海燕   /   HY 2")
	_block(_body,Vector3(-1.137,-.331,1.372),Vector3(1.107,.888,.06),BRONZE,.063,CLOTH)
	for i in 5: _block(_body,Vector3(-1.137,-.615+i*.14,1.407),Vector3(1.089,.046,.034),BRASS,.023,METAL)
	# The spindle stays in the cabinet when a record is lifted from the felt.
	var bed:=_pivot(_body,Vector3(0,.433,0))
	bed.rotation.x=-PI*.5
	_block(bed,Vector3.ZERO,Vector3(3.769,2.489,.09),INK,.168,METAL)
	_block(bed,Z*.039,Vector3(3.74,2.469,.073),"3c4441",.153,ENAMEL)
	var centre:=Vector3(-.487,0,.104)
	_disc(bed,centre,1.146,.09,BRASS)
	_disc(bed,centre+Z*.049,1.132,.086,BAKELITE,MATTE)
	_disc(bed,centre+Z*.096,1.116,.012,INK,MATTE)
	_disc(bed,centre+Z*.144,.034,.14,STEEL)
	_spin=_pivot(_body,disc_center)
	var record:=_pivot(_spin,Vector3.ZERO)
	record.rotation.x=-PI*.5
	_disc(record,Vector3.ZERO,DISC_RADIUS,.025,"0e0c14",VINYL,DISC_RADIUS-.042)
	for i in 2:
		var pressing:=_pivot(record,Vector3.ZERO)
		_pressings.append(pressing)
		var shade:="92351e" if i==0 else "19544d"
		var bands:=[1.048,.727,.46] if i==0 else [1.042,.915,.857,.539,.466]
		for r: float in bands:
			_disc(pressing,Z*.013,r,.005,IRON if i==0 else "575359",METAL,.01)
		_disc(pressing,Z*.017,.391,.012,shade,MATTE,.348)
		_disc(pressing,-Z*.017,.391,.012,shade,MATTE,.348)
		_disc(pressing,Z*.025,.368,.005,CREAM,METAL,.009)
		_disc(pressing,Z*.025,.091,.005,BRONZE,METAL,.042)
		_ink(pressing,Vector3(0,.167,.028),(pressing_title if pressing_title!="" else ("白  帆" if i==0 else "旧港纪念")),.145 if i==0 else .119,CREAM)
		_ink(pressing,Vector3(0,-.17,.028),"S  3 3" if i==0 else "H Y   0 7",.077,CREAM)
		_ink(pressing,Vector3(0,.149,-.026),"S 33" if i==0 else "HY 07",.104,CREAM,true)
		if i==0:
			_block(pressing,Vector3(.239,-.02,.028),Vector3(.096,.014,.005),CREAM)
			_block(pressing,Vector3(.245,.033,.028),Vector3(.053,.078,.005),CREAM,.015).rotation.z=.24
		else:
			for j in 3:
				_block(pressing,Vector3(-.217,(j-1)*.041,.028),Vector3(.17-j*.023,.013,.005),BRASS)
	var tower:=Vector3(1.308,.687,.17)
	_disc(bed,tower,.271,.179,BRONZE)
	_disc(bed,tower+Z*.129,.224,.207,BAKELITE,METAL)
	_disc(bed,tower+Z*.24,.149,.068,STEEL)
	_arm=_pivot(_body,Vector3(tower.x,.849,-tower.y))
	_rod(_arm,-Z*.449,Z*1.021,.051,STEEL)
	_rod(_arm,-Z*.392,-Z*.216,.147,IRON)
	_rod(_arm,Z*1.021,Vector3(-.133,0,1.267),.051,STEEL)
	_block(_arm,Vector3(-.193,0,1.379),Vector3(.144,.118,.309),BRONZE,.039,METAL).rotation.y=-.52
	_block(_arm,Vector3(-.218,-.088,1.431),Vector3(.087,.071,.119),RED,.026).rotation.y=-.52
	_rod(_arm,Vector3(-.218,-.11,1.431),Vector3(-.226,-.131,1.439),.012,STEEL)
	_rod(bed,Vector3(tower.x,-.092,.074),Vector3(tower.x,-.092,.371),.041,BRASS)
	_block(bed,Vector3(tower.x,-.092,.372),Vector3(.23,.074,.026),IRON,.021,METAL)
	for i in 3:
		var keycap:=_block(bed,Vector3(1.079+i*.203,-.873,.132),Vector3(.159,.367,.108),CREAM if i!=2 else RED,.031,ENAMEL)
		caps[["record:0","record:1","power"][i]]=keycap

func _music_box() -> void:
	_cabinet(3.43,1.475,2.018,-.329,"502321",WOOD,SEA,"H B  6")
	_audio_parts(.835,-.329,-.643,true)
	_badge(Vector3(-.23,-.32,1.048),Vector2(1.329,.386),"旧港  ·  八音")
	_dial_knob(Vector3(1.021,-.33,1.111),.252)
	_pilot_lamp(Vector3(-1.17,-.33,1.047))
	var bed:=_pivot(_body,Vector3(0,.42,0.))
	bed.rotation.x=-PI*.5
	_block(bed,Vector3.ZERO,Vector3(3.205,1.812,.131),BRONZE,.122,METAL)
	_block(bed,Z*.068,Vector3(3.116,1.707,.05),"30443b",.091,ENAMEL)
	for s in [-1.,1.]:
		_block(bed,Vector3(s*1.238,.204,.28),Vector3(.165,.737,.389),BRASS,.081,METAL)
		_rod(bed,Vector3(s*.975,.204,.435),Vector3(s*1.407,.204,.435),.093,STEEL)
		_rod(bed,Vector3(s*.954,.204,.435),Vector3(s*1.06,.204,.435),.348,BRONZE)
	_spin=_pivot(_body,Vector3(0,.855,-.204))
	_rod(_spin,-X*.978,X*.978,.302,BRASS)
	for i in 34:
		var a:=i*2.398
		var dir:=Vector3(0.,sin(a),cos(a))
		var u:=X*(.918-i*.0556)
		for j in 2:
			_rod(_spin,u+dir*.286,u+dir*.343,.024,STEEL)
			dir=dir.rotated(X,PI*.82)
	_block(bed,Vector3(0,-.596,.152),Vector3(2.395,.237,.184),IRON,.043,METAL)
	for i in 23:
		_block(bed,Vector3((i-11)*.089,-.367,.262),Vector3(.065,.521-i*.006,.052),STEEL,.018,METAL).rotation.x=.184
	for side in [-1,1]: _disc(bed,Vector3(1.086*side,-.615,.245),.061,.047,BRASS)

func _fan() -> void:
	floor_y=-1.8
	_block(_body,Vector3(0,-1.686,0),Vector3(2.31,.229,1.731),IRON,.109,METAL)
	_block(_body,Vector3(0,-1.541,0),Vector3(2.264,.381,1.678),SEA,.18,ENAMEL)
	_block(_body,Vector3(0,-1.428,0),Vector3(1.845,.297,1.442),"355953",.148,ENAMEL)
	_block(_body,Vector3(0,-.688,-.467),Vector3(.523,1.334,.381),SEA,.232,ENAMEL)
	_rod(_body,Vector3(-.461,-.316,-.467),Vector3(.461,-.316,-.467),.148,BRASS)
	_badge(Vector3(-.201,-1.532,.853),Vector2(1.17,.265),"南  风    02")
	_dial_knob(Vector3(.684,-1.513,.926),.161)
	_pilot_lamp(Vector3(-.926,-1.511,.848))

	# The whole head oscillates together around the neck. Parent fitting
	# coordinates stay unchanged for the tray, reassembly and saved views.
	var housing:=_pivot(_body,Vector3.ZERO)
	_fan_nodes.append(housing)
	_block(housing,HUB-Z*.513,Vector3(2.021,1.536,1.357),SEA,.576,ENAMEL,.12,.078)
	_block(housing,HUB-Z*1.056,Vector3(1.825,1.337,.132),BRONZE,.437,METAL,.072)
	_block(housing,HUB+Z*.092,Vector3(1.907,1.407,.114),SEA,.526,ENAMEL)
	_rod(housing,HUB+Z*.091,HUB+Z*.42,.089,STEEL)
	_disc(housing,HUB+Z*.153,.317,.063,BRONZE)
	_disc(housing,HUB+Z*.153,1.393,.113,SEA,ENAMEL,.063)
	for i in 12:
		var p:=Vector3(cos(i*TAU/12.),sin(i*TAU/12.),0.)
		_rod(housing,HUB+p*.579,HUB+p*1.386+Z*.17,.021,IRON)
	_back(HUB-Z*1.183,1.748,1.277,SEA,"N 02")
	var motor:=_part("board",HUB+Vector3(-.211,0,-.754))
	_disc(housing,motor.position+Z*.297,.388,.421,IRON,METAL,.061)
	_rod(housing,motor.position+Z*.188,HUB+Z*.006,.127,BRONZE)
	var quiet: bool=_parts.get("board",{}).get("variant","")=="quiet"
	_disc(motor,Vector3.ZERO,.486,.278,IRON)
	_disc(motor,-Z*.127,.458,.116,BRONZE)
	for i in 6:
		var v:=i*TAU/6.
		var p:=Vector3(cos(v),sin(v),0)
		_disc(motor,p*.321-Z*.183,.089,.071,"a35834" if quiet else "754331")
	_disc(motor,-Z*.197,.256,.085,SEA if quiet else BAKELITE,ENAMEL)
	_ink(motor,Vector3(0,.042,-.246),"南风 · 静" if quiet else "南风",.072,CREAM,true)
	_plug(motor.position+Vector3(0,-.224,-.247))
	var gear:=_part("swing",HUB+Vector3(.524,.05,-.873))
	_disc(housing,gear.position+Z*.435,.067,.81,STEEL)
	_disc(housing,gear.position+Z*.108,.157,.091,IRON)
	_disc(gear,Vector3.ZERO,.231,.134,BRASS)
	_disc(gear,-Z*.076,.178,.024,IRON)
	_disc(gear,-Z*.097,.069,.094,STEEL)
	for i in 16:
		var a:=i*TAU/16.
		_block(gear,Vector3(cos(a),sin(a),0)*.238,Vector3(.067,.053,.134),BRASS,.011,METAL).rotation.z=a
	_spin=_pivot(_part("blade",HUB+Z*.367),Vector3.ZERO)
	for i in 4:
		var start:=_pivot(_spin,Vector3.ZERO)
		start.rotation.z=i*PI*.5
		var fin:=_disc(start,Vector3(.779,.06,0.),.535,.08,"c18c49",METAL)
		fin.rotation=Vector3(.244,.015,.486)
		fin.scale=Vector3(1.02,.636,1.)
		_block(start,Vector3(.288,-.11,0),Vector3(.468,.194,.082),BRONZE,.09,METAL).rotation.z=-.27
		_disc(start,Vector3(.411,-.117,.054),.034,.047,BRASS)
	_disc(_spin,Vector3.ZERO,.278,.254,SEA,ENAMEL)
	_disc(_spin,Z*.131,.116,.072,STEEL)
	var guard:=_part("grill",HUB+Z*.622)
	_disc(guard,-Z*.233,1.393,.353,SEA,ENAMEL,.045)
	_disc(guard,-Z*.066,1.389,.06,BRASS,METAL,.05)
	for i in 5:
		_disc(guard,Z*(.074-.03*i),.373+.216*i,.033,STEEL,METAL,.021)
	for i in 28:
		var a:=i*TAU/28.
		var p:=Vector3(cos(a),sin(a),0)
		_rod(guard,p*.224+Z*.103,p*1.368-Z*.061,.014,STEEL)
	_disc(guard,Z*.107,.281,.061,BRASS)
	_disc(guard,Z*.141,.234,.038,SEA,ENAMEL)
	_ink(guard,Z*.165,"南风",.141,CREAM)
	for slot in ["grill","board","screw","cover","blade","swing","plug"]:
		var root: Node3D=pieces[slot]
		var swivel:=_pivot(root,Vector3.ZERO)
		for item in root.get_children():
			if item!=swivel: item.reparent(swivel,false)
		_fan_nodes.append(swivel)
