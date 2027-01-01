extends RefCounted
## System pages use the same type, focus and paper surface as the shop.
const T=preload("res://ui/theme.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Reading=preload("res://ui/reading.gd")
const HELP=[
	["场景",[["A  D","行走"],["W  S","上下楼"],["E","就近互动"],["左键","售货区默认操作"],["H","店内交互提示"],["C / 滚轮","视角 / 缩放"],["T","床边就寝"],["Esc","返回 / 暂停"],["F1","操作"]]],
	["背包",[["Tab / B","背包与装备"],["右键","物品操作"],["R / 滚轮","拖动时旋转"],["F / Shift + F","拖动时镜像"],["Ctrl + 右键","快捷补货"],["Ctrl + A","全选当前容器"],["P / J","手机 / 日志"],["V","查看物品"],["Esc","放回 / 关闭"]]],
	["对白",[["E / 点台词","补全 / 下一句"],["1 — 4","选回答"],["方向键 / 回车","选择 / 确认"],["滚轮 / PgUp","回看"],["空格","送客"],["C / 鼠标中键","按住看现场"]]],
	["夜探",[["Ctrl","静步开关"],["F / L","手电筒"],["R","检视回声匣"],["Q","回声 / 喝止"],["空格","侧闪"],["K","近身回应 / 远程射击"]]]
]

static func render(p) -> void:
	var big:bool=p.large_type
	var px:=T.px(T.BODY)
	match p.page:
		"pause":
			var w:=778 if big else 640
			p._card("雾港杂货铺",w,620,false)
			p._btn("继续","back",42,117,w-84,true,64,T.px(24))
			var entries:={"help":"操作","sound":"声音","journal":"日志","keymap":"场景键位","access":"显示与辅助","license":"制作与许可"}
			if p.s.flow.stage=="intro": entries.erase("journal")
			var i:=0
			var half:=int((w-100)*.5)
			for cmd in entries:
				var span:=w-84 if entries.size()%2==1 and i==entries.size()-1 else half
				p._btn(entries[cmd],cmd,42+i%2*(half+16),198+(i>>1)*79,span,false,64,px)
				i+=1
			p._line(471)
			p._btn("重新开始","reset",42,507,w-84,false,63,T.px(20))
		"settings":
			var w:=644 if big else 560
			p._card("设置",w,516)
			p.card.position=Vector2(76,192)
			var entries:={"access":"显示与辅助","sound":"声音","help":"操作","keymap":"场景键位","license":"制作与许可"}
			var i:=0
			for cmd in entries:
				p._btn(entries[cmd],cmd,46,113+i*74,w-92,false,62,px)
				i+=1
		"access":
			var w:=852 if big else 704
			p._card("显示与辅助",w,716)
			var index:=0
			for key in p.OPTIONS:
				var opt:Array=p.OPTIONS[key]
				var enabled:=bool(p.get(opt[0]))
				var y:=109+69*index+(18 if index>=6 else 0)
				var b:Button=p._btn("","option/"+key,45,y,w-90,false,64)
				var state:String=("开" if enabled else "关") if opt.size()==3 else opt[3 if enabled else 4]
				p._label(opt[1],64,y,w-320,64,px)
				T.label(p.card,state,Rect2(w-284,y,220,64),px,T.PAPER if enabled else T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
				b.accessibility_name=opt[1]+"　"+state
				if key==p.arg: b.grab_focus()
				index+=1
			p._line(528)
		"slots","load_menu":
			var w:=1096 if big else 860
			p._card("读取存档" if p.page=="load_menu" else "存档",w,486)
			for n in range(1,4):
				var y:=127+98*(n-1)
				var title:String=p.store.slot_info(n)
				var blocked:=title in ["空档","存档损坏",p.store.WRONG_VERSION]
				p._label("%02d"%n,44,y,55,62,T.px(20),T.SOFT)
				p._label(title,110,y,w-475,62,px,T.SOFT if blocked else T.PAPER)
				var read:Button=p._btn("读取","slot_read/"+str(n),w-354,y,146,false,62,px)
				read.disabled=blocked
				read.focus_mode=Control.FOCUS_NONE if blocked else Control.FOCUS_ALL
				if p.page=="slots": p._btn("写入","slot_write/"+str(n),w-191,y,149,false,62,px).disabled=p.s.day.pressure>=5 or (blocked and title!="空档")
			if p.page=="slots" and p.s.day.pressure>=5: p._label("已离港，无法写入。",44,415,w-88,48,T.px(20),T.RUST)
		"save_error": _save_error(p,px)
		"keymap": KeyMap.new().setup(p)
		"sound": _sound(p)
		"help": _help(p)
		"license": _license(p)

static func _save_error(p,px:int)->void:
	var paused:bool=p.store.auto_blocked()
	var repair:bool=paused and p.s.flow.modern and p.store.can_repair()
	var title:="已读取另一份存档" if repair else ("自动保存已暂停" if paused else "进度还没保存")
	var w:=908 if p.large_type else 704
	var step:=T.px(34)
	var note:String=p.arg
	if repair: note+="\n恢复时，无法读取的原档会改名留在原文件夹。"
	var lines:=Reading.rows(note,w-96,px)
	var height:=maxi(1,lines.size())*step
	var top:=104 if p.large_type else 88
	var gap:=34 if p.large_type else 28
	var y:=top+height+gap
	var button_h:=76 if p.large_type else 60
	p._card(title,w,y+button_h+30,false)
	var text:Label=p._label("\n".join(lines),44,top,w-88,height,px,T.PAPER)
	Reading.typeset(text,px,step)
	var back:Button=p._btn("返回","back",44,y,160,false,button_h,T.px(T.ACTION))
	back.accessibility_description=title+"。"+note
	back.grab_focus()
	if not p.s.flow.modern: p._btn("另存","slots",int(w*.5)-80,y,160,false,button_h,T.px(T.ACTION))
	if not paused:
		p._btn("重试","retry",w-204,y,160,true,button_h,T.px(T.ACTION))
	elif repair:
		var retry:Button=p._btn("恢复自动保存","retry",w-358,y,314,true,button_h,T.px(T.ACTION))
		retry.accessibility_description="无法读取的原档会改名留在原文件夹，随后保存眼前的进度。"

static func _sound(p) -> void:
	var w:=850 if T.large else 704
	p._card("声音",w,660)
	var thumb:=GradientTexture1D.new()
	thumb.width=9
	thumb.gradient=Gradient.new()
	thumb.gradient.colors=PackedColorArray([T.SOFT,T.FOCUS])
	var sliders:Array[HSlider]=[]
	for i in p.sound.LABELS.size():
		var y:int=114+i*83
		var value:float=p.sound.levels[i]
		p._label(p.sound.LABELS[i],44,y,153,58,T.px(22))
		var digits:=T.label(p.card,"%d%%"%roundi(value*100.),Rect2(w-148,y,104,58),T.px(20),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
		var slider:=HSlider.new()
		p.card.add_child(slider)
		sliders.append(slider)
		slider.accessibility_name=p.sound.LABELS[i]
		slider.position=Vector2(206 if T.large else 167,y)
		slider.size=Vector2(w-slider.position.x-165,58)
		slider.max_value=1.
		slider.step=.01
		slider.value=value
		for k in ["grabber","grabber_highlight","grabber_disabled"]: slider.add_theme_icon_override(k,thumb)
		for state in ["slider","grabber_area","grabber_area_highlight"]:
			var track:=T.box(T.RULE if state=="slider" else T.SOFT)
			track.content_margin_top=2
			track.content_margin_bottom=1
			slider.add_theme_stylebox_override(state,track)
		slider.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		slider.draw.connect(func():
			var x:float=5+(slider.size.x-10.)*slider.value
			slider.draw_line(Vector2(x,19),Vector2(x,39),T.FOCUS,3.)
			if slider.has_focus(): T.pointer(slider,Vector2(-13,29),T.FOCUS,4.))
		slider.focus_entered.connect(p._focus_tick)
		slider.value_changed.connect(func(v):
			p.sound.volume(i,v)
			digits.text="%d%%"%roundi(v*100.))
		slider.drag_ended.connect(func(changed):
			if changed and i==2: p.sound.focus_tick())
	for i in sliders.size():
		sliders[i].focus_neighbor_top=sliders[i].get_path_to(sliders[wrapi(i-1,0,sliders.size())])
		sliders[i].focus_neighbor_bottom=sliders[i].get_path_to(sliders[(i+1)%sliders.size()])
	sliders.front().grab_focus()

static func _help(p) -> void:
	var f=p.s.flow
	var intro:bool=f.stage=="intro"
	var trading:bool=not f.modern or f.stage=="trading"
	var sections:=[0]
	if f.pocket("bag"): sections.append(1)
	if trading: sections.append(2)
	if trading and (not f.modern or p.s.away() or f.acknowledged>=2): sections.append(3)
	var page:=int(p.get_meta("help_section",0))
	if page not in sections: page=0
	var keys:Array=HELP[page][1].duplicate(true)
	if page==0:
		keys[0][0]=KeyMap.label(KEY_A)+"  "+KeyMap.label(KEY_D)
		keys[1][0]=KeyMap.label(KEY_W)+"  "+KeyMap.label(KEY_S)
		for pair in [[2,KEY_E],[4,KEY_H],[6,KEY_T],[8,KEY_F1]]: keys[pair[0]][0]=KeyMap.label(pair[1])
		keys[5][0]=KeyMap.label(KEY_C)+" / 滚轮"
	elif page==1:
		keys[0][0]=KeyMap.label(KEY_TAB)+" / "+KeyMap.label(KEY_B)
		keys[6][0]=KeyMap.label(KEY_P)+" / "+KeyMap.label(KEY_J)
	elif page==3:
		for pair in [[0,KEY_CTRL],[2,KEY_R],[3,KEY_Q],[4,KEY_SPACE],[5,KEY_K]]: keys[pair[0]][0]=KeyMap.label(pair[1])
		keys[1][0]=KeyMap.label(KEY_F)+" / "+KeyMap.label(KEY_L)
		if trading:
			var inv=p.s.inv
			if f.modern:
				if inv.count_kind("slug_pistol")==0: keys[5][1]="近身回应"
				if inv.count_kind("echo")==0:
					keys[3][1]="接话"
					keys.remove_at(2)
				if inv.count_kind("flashlight")+inv.count_kind("lamp_oil")==0: keys.remove_at(1)
				elif inv.count_kind("lamp_oil")>0: keys[1][1]="开灯 / 熄灯"
			if inv.held!="" or inv.equipped.has("武器") or inv.list_at("bag").any(func(it):return it.kind=="lamp_oil" or it.kind in preload("res://ui/field_wheel.gd").KINDS):
				keys.append([KeyMap.label(KEY_1)+" / 右键","按住换手持，松开选定"])
			if not p.s.harbor.trail.stories.maps().is_empty(): keys.append([KeyMap.label(KEY_M),"翻看旧纸图"])
			if p.s.Air.active(p.s):
				keys.append([KeyMap.label(KEY_T),"按住查看滤罐余量"])
				keys.append(["心脏","当前伤势"])
	if page==0:
		if not trading: keys.remove_at(3)
		if intro:
			keys.remove_at(5)
			if f.pocket("mobile"): keys.insert(3,[KeyMap.label(KEY_P),"手机"])
		keys.insert(1,[KeyMap.label(KEY_SHIFT),"按住跑步"])
		keys.insert(2,[KeyMap.label(KEY_ALT),"按住加速跑"])
	elif page==1:
		if not trading:
			keys.remove_at(7)
			keys[0][1]="背包"
		if intro: keys.remove_at(6)
		if not trading: keys.remove_at(4)
	elif page==2:
		keys[5][0]=KeyMap.label(KEY_C)+" / 鼠标中键"
		if f.modern: keys.append([KeyMap.label(KEY_TAB)+" / "+KeyMap.label(KEY_B),"柜台前翻包"])
	var w:=1020 if T.large else 908
	var top:=180 if sections.size()>1 else 106
	var line:=54 if keys.size()>10 else 61
	p._card("操作",w,top+keys.size()*line+38)
	if sections.size()>1:
		var step:=float(w-96)/sections.size()
		for slot in sections.size():
			var i:int=sections[slot]
			var b:=T.button(p.card,HELP[i][0],Rect2(48+slot*step,98,step-6,58),_section.bind(p,i),false,T.px(20))
			p._choices.append(b)
			if i==page:
				b.grab_focus()
				b.draw.connect(func():
					var x:=b.size.x*.5
					b.draw_line(Vector2(x-20,56),Vector2(x+20,56),T.PAPER,2.))
	for n in keys.size():
		var y:=top+n*line
		p._label(keys[n][0],72,y,412,54,T.px(20),T.SOFT)
		p._label(keys[n][1],int(w*.52),y,int(w*.46),54,T.px(22))

static func _section(p,section:int) -> void:
	p.set_meta("help_section",section)
	p.view("help",p.arg)

static func _license(p) -> void:
	var w:=1312 if T.large else 1080
	p._card("制作与许可",w,742)
	var text:=TextEdit.new()
	p.card.add_child(text)
	text.position=Vector2(44,112)
	text.size=Vector2(w-88,590)
	text.editable=false
	text.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	text.add_theme_font_override("font",T.FONT)
	text.add_theme_font_size_override("font_size",T.px(20))
	for key in ["normal","read_only","focus"]: text.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	text.add_theme_color_override("font_readonly_color",T.PAPER)
	text.text=preload("res://ui/attribution.gd").body()
	text.grab_focus()
