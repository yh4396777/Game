extends RefCounted
## 夜探内院剖面。门、灯、调查物与梯井均以同一个楼面为基准。
const Shell = preload("res://world/wing_shell.gd")
const Depth=preload("res://world/harbor_depth.gd")
const Vertical=preload("res://raid/vertical_routes.gd")
const Mark = preload("res://world/waymarks.gd")
const Harbor = preload("res://art/port.png")
const Hills = preload("res://art/far.png")
const Pier = preload("res://art/pier.png")
const Food = preload("res://art/provisions.png")
const Stone = preload("res://art/salvage.png")
const Hull = preload("res://art/below_deck.png")
const Bed = preload("res://art/room.png")
const Mill = preload("res://art/mill.png")
const Goods = preload("res://art/counter_goods.png")
const Gear = preload("res://art/fixtures.png")
const Furniture = preload("res://art/harbor_furniture.png")
const Fittings = preload("res://art/harbor_fittings.png")
const Wood = preload("res://art/harbor_props.png")
const TOOLBOX:=Rect2(6,874,383,327)
const Apron = preload("res://art/apron.png")
const Lock = preload("res://art/locker.png")
const Pages = preload("res://art/terminal.png")
const People = preload("res://art/people.png")
const Residents = preload("res://art/residents.png")
const Layout = preload("res://raid/trail_layout.gd")
const Portals=preload("res://world/street_portals.gd")
const CaseArt = preload("res://world/case_props.gd")
const DARK := Color("080e15")
const IRON := Color("222b2c")
const SOCKET := Color("ad8050")
const CLEAR := Color("9ee2c5")
const LAMPS := {
	"villa":Color("ffd394"), "dorm":Color("ffb773"), "mill":Color("ffd077"),
	"sewer":Color("99e3ce"), "salon":Color("ffac70"), "tower":Color("a6dbfc")
}

static func entrance(gate:Dictionary) -> bool:
	var id:String=gate.dest
	return LAMPS.has(id.get_slice("_",0)) and not gate.axis

static func lamp(wing:String) -> Color:
	return LAMPS[wing]

static func _progress(t) -> int:
	return t._s.harbor.trail.cases.get(t._row.wing,0)

static func _mounted(t,x:float,y:float,hue:Color,radius:float,power:float)->void:
	var p:Dictionary=t._profile
	if p.top>p.base and y<t._floor:
		var landing:float=p.stair-Vertical.SPAN[p.climb]
		if absf(landing-x)<51.:
			x=landing-69. if landing-69.>t._row.left-22. else landing+69.
		for fixed in t.lights:
			if fixed.y==y and absf(fixed.x-x)<53.: return
	t._add(x,y,hue,radius,power)

static func sources(t) -> void:
	var row:Dictionary=t._row
	var y:float=t._floor
	var hue:=Color("e67755") if row.id=="villa_secret" else lamp(row.wing)
	for gate in t._gates.values():
		if gate.get("hidden",false): continue
		var fy:=765.-150.*Layout.floor_at(row.id,gate)
		var light:=hue if gate.open else Color("e78961")
		_mounted(t,gate.x+(33 if gate.axis==0 else 0),fy,light,136,.69)
	if t._profile.top>t._profile.base:
		_mounted(t,t._profile.stair-Vertical.SPAN[t._profile.climb],y-150,hue,176,.72)
	if row.bin!="": _mounted(t,row.box+55,765.-150.*t._profile.box,hue,160,.73)
	match row.role:
		"verdict":
			t._add(805,y,CLEAR if t._s.harbor.trail.Cases.solved(_progress(t)) else hue,207,.9)
		"listen","evidence": t._add(820,y,hue,216,.98)
		_:
			if row.id=="salon_stage" or row.id=="salon_roof":
				_mounted(t,810,y-150 if t._profile.top>t._profile.base else y,hue,220,.76)
				return
			var center:=float(712+posmod(row.name.hash(),224))
			for source in t.lights:
				if source.y==y and absf(source.x-center)<125.: return
			t._add(center,y,hue,261,.61)

static func room(t) -> void:
	var c:Node2D=t._scene
	var row:Dictionary=t._row
	var p:Dictionary=t._profile
	var span:=Shell.bounds(row)
	var y:float=t._floor
	var two:bool=p.top>p.base
	var high:=y-(150. if two else 0.)
	var ceiling:=Shell.ceiling(row,high)
	Shell.draw(t,span,high,ceiling)
	if row.id=="dorm_roof":
		var line:=PackedVector2Array()
		for j in 33:
			var u:=j/32.
			line.append(Vector2(lerpf(span.x,span.y,u),ceiling+sin(PI*u)*21.))
		c.draw_polyline(line,DARK,2.2,true)
	c.draw_line(Vector2(span.x,y),Vector2(span.y,y),Color(lamp(row.wing),.45),1.5)
	_landmark(t,row.id,y,high)
	for gate in t._gates.values():
		var fy:=765.-150.*Layout.floor_at(row.id,gate)
		if gate.axis:
			var dx:float=gate.x+gate.axis*29.
			c.draw_rect(Rect2(dx-28,fy-126,56,126),Color("0b151ada"))
			c.draw_texture_rect_region(Hull,Rect2(dx+gate.axis*20-8,fy-134,16,134),Rect2(950,269,42,241))
			c.draw_line(Vector2(dx-29,fy-128),Vector2(dx+29,fy-128),IRON,9.)
		else: portal(t,gate,fy,row.wing)
	for source in t.lights:
		if row.id in ["salon_stage","salon_roof"] and source.x==810: continue
		var mount:=high+12. if two and source.y>high else ceiling
		if row.id=="dorm_roof":
			mount+=sin(PI*(source.x-span.x)/(span.y-span.x))*21.
			c.draw_circle(Vector2(source.x,mount),3.5,IRON,true,-1,true)
		c.draw_line(Vector2(source.x,source.y-128),Vector2(source.x,mount),IRON,1.4)
		match row.wing:
			"villa","salon": t._picture(Furniture,Rect2(27,334,426,337),source.x-3,source.y-101,36,29,source.tint)
			"sewer","mill":
				var lamp_pos:=Vector2(source.x,source.y-115)
				c.draw_rect(Rect2(lamp_pos-Vector2(15,11),Vector2(30,12)),DARK)
				c.draw_rect(Rect2(lamp_pos-Vector2(13,7),Vector2(26,6)),source.tint.darkened(.14))
				for k in [-9,-3,3,9]: c.draw_rect(Rect2(lamp_pos+Vector2(k,-8),Vector2(1.1,8)),IRON)
			_: t._picture(Furniture,Rect2(567,344,415,323),source.x,source.y-106,32,25,source.tint)
	t._container()
	match row.role:
		"evidence": _desk(t,y)
		"verdict":
			CaseArt.draw(t,y)
		"listen":
			if row.wing in ["sewer","villa"]:
				_speaking_pipe(t,y,ceiling)
			elif row.wing in ["tower","dorm"]:
				_receiver(t,y)
			else:
				t.light_at(Vector2(820,y)).shade(c,Vector2(820,y),120,101,"metal")
				c.draw_texture_rect_region(Lock,Rect2(753,y-103,134,101),Rect2(18,328,302,468))
			_whispers(t,0.,c)
	for obj in t._props.values(): t._relic(obj)

# 陈设使用物件脚点计算接地与投影，悬挂物和桌上小物由支承处的光源着色。
static func _piece(t,art:Texture2D,src:Rect2,x:float,y:float,w:float,h:float,tint:Color,material:="wood") -> void:
	var p:=Vector2(x,y)
	var light=t.light_at(p)
	if art==Wood and src==TOOLBOX:
		# 同一张图里，铁箱底比齿轮盒高出四分之一箱高。用铆接矮座接到地板。
		var base:=x-.092*w
		light.shade(t._scene,Vector2(base,y),w*.84,h,"metal")
		t._picture(Depth.Frame,Rect2(532,161,471,137),base,y,w*.84,h*.315,
			light.tint(tint.darkened(.09),"metal"))
		Mark._glow(t._scene,Vector2(base,y-.26*h),Vector2(w*.93,h*.12),Color("080c10ca"))
		light.shade(t._scene,p+Vector2(.17*w,0.),w*.61,h*.53,"metal")
		material="metal"
	else: light.shade(t._scene,p,w,h,material)
	t._picture(art,src,x,y,w,h,light.tint(tint,material))

static func _model(t,x:float,y:float,width:float,tint:Color)->void:
	var h:=width*.32
	_piece(t,Depth.Frame,Depth.CABINET,x,y+1.,width,h,tint.darkened(.12))
	var foot:=y-h+5.
	Mark._glow(t._scene,Vector2(x,foot),Vector2(width*.8,8),Color("0a0e11ef"))
	t._picture(Furniture,Rect2(12,704,464,303),x,foot,width*.87,width*.57,
		t.light_at(Vector2(x,y)).tint(tint,"wood"))

static func _landmark(t,id:String,y:float,high:float) -> void:
	var c:Node2D=t._scene
	var warm:=Color("dac39f")
	var cold:=Color("a4b6bb")
	var plants:=Rect2(1104,337,338,333)
	var couch:=Rect2(14,29,484,269)
	var office:=Rect2(4,68,411,337)
	var picture:=Rect2(522,711,483,305)
	var crates:=Rect2(10,570,491,401)
	var lathe:=Rect2(4,351,495,330)
	var motor:=Rect2(514,382,506,277)
	var pump:=Rect2(372,747,345,324)
	var radio:=Rect2(635,43,307,268)
	var reel:=Rect2(5,962,288,280)
	var sink:=Rect2(516,48,495,242)
	var rim:=Rect2(238,477,121,134)
	match id:
		"villa_store":
			for x in [548,644,929,1174]:
				var size:=83.+22.*sin(x)
				_piece(t,Furniture,plants,x,y+1.,size,size,Color("a8c399"))
			for x in [643,868,985]:
				_piece(t,Depth.Frame,Depth.TROUGH,x,high+1.,79.,29.,Color("849a8e"),"metal")
				t._picture(Furniture,plants,x,high-24.,66.,66.,Color("8bb69e"))
		"villa_hall":
			_piece(t,Furniture,couch,809,y,144.,76.,warm)
			_piece(t,Furniture,plants,538,y,88.,88.,cold)
			_model(t,789,high,116.,warm)
		"villa_entry":
			_piece(t,Wood,Rect2(412,890,428,269),518,y,144.,90.,warm)
			_model(t,829,y,128.,warm)
			_piece(t,Furniture,plants,1123,y,89.,89.,cold)
		"villa_watch":
			for x in [565.,844.,1082.]:
				_chandelier(t,x,high,131.)
			_piece(t,Apron,Rect2(13,75,465,419),1089,y,94.,83.,warm)
			_piece(t,Furniture,couch,553,y,148.,77.,warm)
		"villa_gallery":
			for base in [y,high]:
				for x in [581,665,899,983,1194]:
					_bookcase(t,x,base,Color("b69878") if base==y else Color("8f908d"))
			_piece(t,Wood,office,742,y,89.,70.,warm)
		"villa_link":
			for i in 5:
				var x:=664.+i*127.
				var py:=y-58.+i%2*9.
				t._picture(Furniture,picture,x,py,97.,61.,warm)
				if i!=1:
					var image:Texture2D=[Pier,Harbor,Hills,Harbor,Pier][i]
					t._picture(image,Rect2(35+201*i,184,712,443),x,py-8.,76.,44.,warm.darkened(.25))
			_piece(t,Furniture,plants,827,y,74.,74.,cold)
		"villa_evidence":
			_bookcase(t,569,y,cold)
			_easel(t,680,y)
			t._picture(Furniture,picture,984,y-39.,126.,79.,warm)
			t._picture(Pier,Rect2(41,117,1263,642),984,y-49.,102.,56.,warm.darkened(.12))
			_piece(t,Wood,TOOLBOX,975,y,59.,48.,warm)
		"villa_cellar","salon_store":
			for x in [741.,927.] if id=="villa_cellar" else [476.,621.,1174.]:
				_rack(t,x,y,111.,4)
		"villa_secret":
			for j in 2:
				var wire:=y-136.+j*36.
				c.draw_line(Vector2(652,wire),Vector2(1133,wire-8.),IRON,1.6,true)
				for i in 7:
					var p:=Vector2(711+i*52.,wire-1.-i*.9)
					c.draw_set_transform(p,sin(i*7.+j)*.13)
					c.draw_rect(Rect2(-15,0,30,24),Color("9b7461"))
					c.draw_texture_rect_region(Harbor,Rect2(-14,1,28,20),Rect2(127*i,206,623,437),Color("ae5541"))
					c.draw_rect(Rect2(-2,-3,4,7),SOCKET)
					c.draw_set_transform(Vector2.ZERO)
			_piece(t,Wood,office,722,y,102.,78.,Color("de837a"))
		"villa_roof":
			_piece(t,Apron,crates,704,y,129.,103.,warm)
			_model(t,1036,y,104.,cold)
		"dorm_hall":
			_piece(t,Fittings,motor,503,y,162.,91.,warm,"metal")
			for x in [798,974,1136]:
				_table(t,x,y,false)
			for x in [816.,1026.]: _table(t,x,high,false)
		"dorm_watch":
			for x in [657.,748.,839.]:
				_bookcase(t,x,y,warm)
				for i in (2 if x==748. else 3):
					t._picture(Wood,Rect2(475,504,330,284),x-20+i*17.,y-39.,16.,14.,cold)
				if x!=657.: t._picture(Gear,Rect2(35,777,333,266),x,y-87.,28.,19.,warm)
			_table(t,1057,y,false)
		"dorm_link","dorm_evidence","salon_evidence":
			for x in [560.,696.] if id=="dorm_evidence" else [719.,1006.]:
				_piece(t,Furniture,sink,x,y,128.,61.,cold)
				t._picture(Wood,Rect2(481,505,322,282),x+5,y-42.,19.,16.,cold)
			if id!="dorm_link": _piece(t,Gear,pump,946,y,85.,82.,cold,"metal")
			if id=="dorm_evidence":
				for x in [585.,674.,984.]:
					c.draw_line(Vector2(x,y-179),Vector2(x,y-122),IRON,6.)
					c.draw_line(Vector2(x-1,y-179),Vector2(x-1,y-122),Color("829390"),1.)
					c.draw_arc(Vector2(x,y-115),10.,PI,TAU,15,IRON,5.,true)
		"dorm_entry","dorm_secret","mill_entry":
			var x:=821. if id=="mill_entry" else 677.
			_piece(t,Wood,office,x,y,100.,79.,warm)
			t._picture(Goods,radio,x+29,y-48.,29.,25.,cold)
			if id=="dorm_entry": _bookcase(t,820,high,warm)
			elif id=="dorm_secret":
				t._picture(Pages,Rect2(1092,218,494,458),775,y-46.,71.,65.,Color("967c5f"))
				_piece(t,Apron,Rect2(512,529,481,452),820,y,70.,67.,cold)
			else:
				_piece(t,Apron,Rect2(13,75,465,419),700,y,102.,92.,cold)
		"dorm_gallery","dorm_store","dorm_clinic":
			var clinic:=id=="dorm_clinic"
			if clinic:
				_piece(t,Gear,pump,642,y,82.,79.,cold,"metal")
				_piece(t,Wood,office,663,high,99.,72.,cold)
				t._picture(Gear,Rect2(30,792,319,230),642,high-44.,45.,34.,warm)
			else:
				for x in [816,1180] if id=="dorm_gallery" else [889]:
					_bunk(t,x,y,true)
					_bunk(t,x,high,true)
				if id=="dorm_store": _bunk(t,540,high,true)
		"dorm_roof","salon_entry":
			var laundry:=id=="dorm_roof"
			var start:=623. if laundry else 738.
			var end:=846. if laundry else 968.
			for x in [start,end]:
				c.draw_line(Vector2(x,y-135),Vector2(x,y),IRON,4.)
				c.draw_line(Vector2(x+1,y-135),Vector2(x+1,y),SOCKET,1.)
			c.draw_line(Vector2(start,y-122),Vector2(end,y-131),IRON,2.,true)
			for i in 4:
				var x:=start+29.+i*56.
				var yy:=y-122.-i*2.25
				c.draw_line(Vector2(x,yy),Vector2(x,yy+10),SOCKET,2.)
				if laundry and i%2:
					# 毛巾从绳上翻过来，底边顺着折痕起伏。
					var towel:=Color("878e84") if i==1 else Color("866453")
					for j in range(-17,18):
						var grain:=sin(j*.7+i)*.9+cos(j*.33)*.9
						var top:=Vector2(x+j,yy-1.-j*.04)
						var hem:=top+Vector2(2.*sin(j*.16),39.+i*4.+grain)
						c.draw_line(top,hem,towel.darkened(.24+grain*.11),1.6,true)
						c.draw_line(hem-Vector2(0,5),hem-Vector2(0,3),Color("e3ccb995"),1.4)
					for pin in [-13.,13.]: c.draw_rect(Rect2(x+pin,yy-4,2.7,9),SOCKET)
				else:
					t._picture(Goods,Rect2(6,5,299,301),x,yy+70.,61.,65.,warm if i%2 else cold)
			_piece(t,Furniture,sink if laundry else couch,1018 if laundry else 526,y,124.,61.,cold)
		"dorm_cellar","mill_slag":
			_scrap(t,639.,y,id=="mill_slag")
			_scrap(t,857.,y,id=="mill_slag")
			_piece(t,Apron,crates,994,y,103.,82.,cold)
		"mill_watch","mill_roof","mill_link","mill_press":
			var x:=954. if id=="mill_link" else 727.
			_hook(t,x,high,id=="mill_press")
			if id=="mill_watch":
				for k in [0,1,3,4]:
					t._picture(Gear,Rect2(383,392,306,291),485.+k*155.,y-53.,58.,43.,cold)
				t._picture(Goods,reel,834.,y-53.,39.,36.,warm)
			elif id=="mill_link":
				_piece(t,Apron,crates,549,y,97.,78.,warm)
				_piece(t,Wood,TOOLBOX,812,y,64.,54.,cold)
			elif id=="mill_roof":
				_piece(t,Apron,Rect2(490,194,537,292),945,y,113.,61.,cold)
			else:
				_piece(t,Fittings,lathe,954,y,180.,121.,cold,"metal")
		"mill_quench":
			_trough(t,807.,y)
			_piece(t,Gear,pump,1098.,y,98.,93.,cold,"metal")
		"mill_hall","mill_gallery":
			var x:=813. if id=="mill_hall" else 601.
			_piece(t,Fittings,lathe,x,y,192.,126.,cold,"metal")
			# 工台上方留出检修门和门灯，门前开箱时不会把滑轮看成锁。
			_hook(t,827. if id=="mill_hall" else 747.,high,false)
			if id=="mill_gallery":
				_piece(t,Apron,Rect2(1024,76,509,407),901,y,135.,108.,warm)
		"mill_secret","mill_store","mill_cellar","salon_cellar":
			var x:=645. if id=="salon_cellar" else 748.
			_piece(t,Fittings,motor,x,y,166.,92.,cold,"metal")
			if id=="mill_store":
				# 备模架和虎钳留在二层，楼梯口不堆箱。可搜的料箱仍在下面。
				_piece(t,Gear,Rect2(737,764,343,293),653.,high,112.,96.,cold)
				_piece(t,Apron,Rect2(1024,76,509,407),802.,high,134.,107.,cold,"metal")
				_piece(t,Wood,TOOLBOX,884.,high,63.,53.,cold)
			elif id=="mill_cellar": _trough(t,934.,y)
			elif id=="salon_cellar":
				for k in 3: _piece(t,Gear,pump,853.+k*96.,y,91.,99.,cold,"metal")
		"mill_evidence":
			for i in 4:
				var x:=544.+i*42.
				c.draw_line(Vector2(x,y-152),Vector2(x,y-99),IRON,2.)
				t._picture(Goods,Rect2(617,628,291,296),x,y-67.,34.,35.,Color("86725d"))
			_piece(t,Apron,Rect2(1024,76,509,407),992,y,132.,106.,warm)
		"sewer_entry","sewer_watch","sewer_sump","sewer_hall","sewer_cellar":
			if id in ["sewer_entry","sewer_watch"]:
				t._picture(Fittings,rim,898,y-29.,55.,61.,warm)
			if id!="sewer_hall": _water_mark(c,655 if id=="sewer_watch" else 932,y)
			if id=="sewer_sump":
				_piece(t,Apron,Rect2(490,194,537,292),603,y,127.,69.,cold)
		"sewer_link","tower_link":
			var x:=704. if id=="sewer_link" else 565.
			t._picture(Apron,Rect2(996,527,530,485),x,high-14.,146.,135.,cold)
			_piece(t,Apron,Rect2(489,196,534,290),x,y,132.,71.,cold)
		"sewer_store","sewer_evidence","sewer_gallery","sewer_roof","sewer_secret":
			var x:=716. if id=="sewer_roof" else 635.
			for j in 2:
				var dx:=x-j*53.
				var top:=Shell.ceiling(t._row,high)
				c.draw_texture_rect_region(Hull,Rect2(dx,top,37,y-top),Rect2(56,2,83,211),cold)
			_piece(t,Gear,pump,x+34,y,96.,91.,cold,"metal")
			t._picture(Fittings,rim,x+34,y-22.,48.,53.,warm)
			if id=="sewer_roof":
				_piece(t,Wood,office,878,y,109.,86.,warm)
			elif id=="sewer_gallery": _trough(t,831,y)
			elif id=="sewer_store": _piece(t,Apron,crates,958,y,118.,96.,warm)
			else: _water_mark(c,x+107,y)
		"salon_hall","salon_secret":
			var x:=682. if id=="salon_hall" else 776.
			_piece(t,Fittings,Rect2(1045,16,481,322),x,y,152.,102.,warm,"metal")
			_piece(t,Furniture,plants,x+177,y,80.,80.,cold)
			if id=="salon_hall": _chandelier(t,809,high,161.)
		"salon_link","salon_watch":
			var x:=772. if id=="salon_link" else 651.
			_piece(t,Fittings,Rect2(10,7,473,333),x,y,160.,112.,warm)
			_piece(t,Furniture,plants,x+186,y,81.,81.,cold)
		"salon_stage":
			_piano(t,825,y)
			_chandelier(t,806,high,145.)
			_piece(t,Furniture,couch,815,high,164.,82.,warm)
		"salon_roof":
			_chandelier(t,806,high,145.)
			_piece(t,Furniture,couch,822,y,147.,77.,warm)
			_piece(t,Apron,Rect2(13,75,465,419),993,y,109.,96.,warm)
			t._picture(Goods,radio,1019,y-58.,37.,32.,warm)
		"salon_gallery":
			for x in [526.,894.,1146.]: _table(t,x,y,true)
			for x in [552.,897.]:
				_chandelier(t,x,high,111.)
				_table(t,x,high,true)
		"tower_gallery": _lens(t,y)
		"tower_roof": _lantern(t,y)
		"tower_watch","tower_entry","tower_secret":
			var x:=751. if id=="tower_secret" else (671. if id=="tower_watch" else 796.)
			_piece(t,Apron,Rect2(1024,76,509,407),x,y,121.,97.,cold)
			t._picture(Goods,radio,x,y-57.,36.,31.,warm)
			if id=="tower_secret":
				c.draw_line(Vector2(x+21,y-63),Vector2(x+54,y-141),SOCKET,1.,true)
				_piece(t,Wood,office,862,y,95.,75.,cold)
			else: _piece(t,Apron,Rect2(512,529,481,452),796,high,78.,74.,cold)
		"tower_store","tower_evidence":
			if id=="tower_store":
				# 卷带与备件靠舷窗一侧，重锤井的门扇两边都要让开。
				_piece(t,Wood,TOOLBOX,778.,high,64.,54.,cold)
				_piece(t,Goods,reel,838.,high,43.,42.,warm)
			else:
				_piece(t,Gear,pump,995,y,101.,96.,cold,"metal")
				for i in 4: _piece(t,Goods,reel,556.+i*52.,y,54.,54.,warm)
		"tower_weights":
			for i in 4:
				t._picture(Fittings,rim,689.+i*19.,high-21.,16.,17.,warm)
		"tower_hall","tower_cellar":
			_piece(t,Fittings,motor,765,y,161.,89.,cold,"metal")
			if id=="tower_cellar":
				_trough(t,575.,y)
				_piece(t,Gear,pump,931,y,74.,72.,cold,"metal")

static func _bookcase(t,x:float,y:float,tint:Color) -> void:
	_piece(t,Bed,Rect2(41,152,259,548),x,y,82.,139.,tint)
	var c:Node2D=t._scene
	for j in 5:
		var shelf:=y-15.-j*24.
		c.draw_rect(Rect2(x-39,shelf,78,2),Color("76573dc4"))
		if t._row.id=="dorm_watch": continue
		var key:=x*.54+y*.86+j*12.7
		if cos(key)>.86:
			for i in 4:
				var p:=Vector2(x-19+sin(i*2.)*5.,shelf-4.-i*4.)
				c.draw_rect(Rect2(p,Vector2(32.,3.5)),Color("75533e") if i%2 else Color("51483b"))
				c.draw_line(p+Vector2(3.,1.),p+Vector2(31.,1.),Color("b0987b"),.88)
			continue
		for i in 11:
			var slant:=sin(key+i*3.83)
			if slant<-.83 or (i>7 and sin(key)<-.25): continue
			var h:=15.+slant*5.
			var w:=4.45+sin(key*8.+i*5.53)
			var pos:=Vector2(x-34.+i*6.4,shelf)
			c.draw_set_transform(pos,slant*.067)
			var color:=Color("704932").lerp(Color("36444c"),.5+.5*sin(key+i*3.5))
			c.draw_rect(Rect2(0,-h,w,h),color)
			c.draw_line(Vector2(0,-h),Vector2(0,0),Color("cfb59553"),.7)
			c.draw_rect(Rect2(.6,2.-h,w-1.,.8),Color("b8986b"))
			c.draw_set_transform(Vector2.ZERO)

static func _easel(t,x:float,y:float) -> void:
	var c:Node2D=t._scene
	for side in [-1.,1.]:
		c.draw_line(Vector2(x+side*37.,y),Vector2(x,y-134.),Color("624330"),5.,true)
	c.draw_rect(Rect2(x-52,y-42,104,6),SOCKET)
	t._picture(Furniture,Rect2(522,711,483,305),x,y-42.,98.,62.,Color("edd4b2"))

static func _rack(t,x:float,y:float,width:float,count:int) -> void:
	var c:Node2D=t._scene
	c.draw_rect(Rect2(x-width*.5,y-127,width,127),Color("191c1c"))
	for i in count:
		var base:=y-5.-i*117./count
		for j in 6:
			var fullness:=sin(x*.74+j*1.57+i*7.44)
			if fullness<-.71: continue
			var shade:=Color("818f70") if (j*3+i)%5 else Color("af6f54")
			t._picture(Gear,Rect2(405,11,235,336),x-width*.5+12.+j*17.,base,16.,23.+fullness*4.,shade)
		c.draw_rect(Rect2(x-width*.5,base,width,4),Color("77503a"))
	for j in [-1.,1.]:
		c.draw_rect(Rect2(x+j*width*.5-3,y-126,6,126),Color("563c2b"))

static func _bunk(t,x:float,y:float,double:bool) -> void:
	var c:Node2D=t._scene
	var height:=121. if double else 58.
	t.light_at(Vector2(x,y)).shade(c,Vector2(x,y),157,height,"metal")
	for side in [-1.,1.]:
		var p:=Vector2(x+side*76.,y)
		c.draw_line(p,p-Vector2(0,height),IRON,6.)
		c.draw_line(p+Vector2.RIGHT,p+Vector2.RIGHT-Vector2(0,height),Color("728280"),1.)
		c.draw_circle(p-Vector2(0,height),4.,SOCKET)
	for i in (2 if double else 1):
		var bed:=y-11.-i*62.
		var which:=posmod(roundi(x/11.)+roundi(y/150.)*2+i,4)
		var cloth:Color=[Color("aec0c1"),Color("b89e82"),Color("96a9ac"),Color("9d9e95")][which]
		c.draw_set_transform(Vector2(x,bed),0.,Vector2(-1. if which%2 else 1.,1.))
		c.draw_texture_rect_region(Bed,Rect2(-73.,-50.,146.,50.),Rect2(368,539,495,171),cloth if double else Color("def4f9"))
		c.draw_set_transform(Vector2.ZERO)
		if which==0:
			t._picture(Gear,Rect2(747,401,307,278),x+31,bed-6.,43.,24.,Color("c1af9b"))
		elif which==3:
			t._picture(Gear,Rect2(34,792,314,222),x+39,bed-7.,24.,18.,Color("abb5b3"))
		c.draw_rect(Rect2(x-76,bed,152,5),IRON)
		c.draw_rect(Rect2(x-76,bed,152,1),Color("829091"))
		if i==1: c.draw_line(Vector2(x-74,bed-25),Vector2(x-22,bed-25),IRON,4.)

static func _table(t,x:float,y:float,banquet:bool) -> void:
	_piece(t,Furniture,Rect2(1045,14,468,291),x,y,138.,86.,Color("dab892"))
	t._picture(Wood,Rect2(473,490,340,299),x+19,y-52.,14.,13.,Color("d8d3bc"))
	if banquet:
		if x>850.:
			t._picture(Gear,Rect2(403,18,231,331),x-9,y-52.,17.,29.,Color("d7bfa4"))
			t._picture(Food,Rect2(324,1,300,308),x+7,y-53.,24.,15.,Color("bc8173"))
		elif x<548.:
			t._picture(Wood,Rect2(856,439,370,410),x-8,y-52.,31.,35.,Color("edbc96"))
		else:
			t._picture(Food,Rect2(22,319,280,294),x-12,y-51.,34.,24.,Color("e0c5ae"))
	else:
		t._picture(Food,Rect2(659,0,294,297),x-13,y-50.,33.,24.,Color("d2b086"))

static func _chandelier(t,x:float,y:float,w:float) -> void:
	var c:Node2D=t._scene
	var base:=Vector2(x,y-131.)
	var ceiling:=Shell.ceiling(t._row,y)
	var crown:=Vector2(x,ceiling+15.)
	Mark._bar(c,Vector2(x,ceiling),base+Vector2(0,28),4.,Color("907757"))
	c.draw_arc(crown+Vector2(0,3),9.,PI,TAU,23,SOCKET,2.3,true)
	var cradle:=PackedVector2Array()
	for j in 39:
		var z:=j/19.-1.
		cradle.append(base+Vector2(z*w*.46,24.*(1.-z*z)))
	c.draw_polyline(cradle,DARK,4.1,true)
	c.draw_polyline(cradle,Color("a37e48"),1.9,true)
	c.draw_circle(base+Vector2(0,27),4.4,IRON,true,-1,true)
	c.draw_arc(base+Vector2(0,27),3.7,.25,2.6,13,SOCKET,1.2,true)
	for k in range(-3,4):
		var z:=k/3.
		var p:=base+Vector2(z*w*.46,24.*(1.-z*z))
		if absi(k)==3:
			var link:=PackedVector2Array()
			for j in 17:
				var u:=j/16.
				link.append(crown.lerp(p,u)-Vector2(z*7.,-5.)*sin(u*PI))
			c.draw_polyline(link,IRON,2.,true)
			c.draw_polyline(link,SOCKET,.9,true)
		c.draw_arc(p-Vector2(0,4),4.,.06,PI-.06,14,Color("896438"),1.9,true)
		c.draw_line(p-Vector2(0,3),p-Vector2(0,8),Color("907951"),2.)
		var bulb:=p-Vector2(0,10)
		c.draw_circle(bulb,2.4,Color("816448") if t.blackout else Color("f8c783"),true,-1.,true)
		if not t.blackout:
			Mark._glow(c,bulb,Vector2(21,32),Color("f5be738a"))
			Mark._glow(c,bulb,Vector2(50,55),Color("f5be7337"))

static func _scrap(t,x:float,y:float,slag:bool) -> void:
	var c:Node2D=t._scene
	var tint:=Color("71442e") if slag else Color("202528")
	for row in (4 if x<730. else 6):
		for i in range(-6+row,7-row):
			var p:=Vector2(x+i*14.+sin(i*5.+row)*3.,y-9.-row*11.+sin(i*8.+row*4.)*4.)
			var j:=sin(i*6.73+row+x)
			c.draw_set_transform(p,j*.51)
			c.draw_texture_rect_region(Stone,Rect2(-16,-11,32,24),Rect2(805,518,581,441),tint.lightened(j*.09))
			c.draw_set_transform(Vector2.ZERO)
			if slag and j>.55:
				t._street._glow(c,p,18.,9.,Color("ff813c94"))

static func _hook(t,x:float,high:float,chains:bool) -> void:
	var c:Node2D=t._scene
	var ceiling:=Shell.ceiling(t._row,high)
	var level:=ceiling+(36. if t._row.id=="mill_roof" else 27.)
	if chains:
		t._picture(Apron,Rect2(996,527,530,485),x,level+121.,148.,135.,Color("a89e8e"))
	else:
		Mark.Hoist.tackle(c,x,level,clampf(high-level-42.,78.,127.))

static func _trough(t,x:float,y:float) -> void:
	var c:Node2D=t._scene
	var p:=Vector2(x,y)
	t.light_at(p).shade(c,p,156,54,"metal")
	t._picture(Hull,Rect2(435,535,456,184),x,y,155.,47.,Color("708889"))
	c.draw_rect(Rect2(x-83,y-53,166,11),IRON)
	c.draw_rect(Rect2(x-80,y-52,160,3),Color("8ec2c7"))
	c.draw_line(Vector2(x-72,y-6),Vector2(x+72,y-6),IRON,3.)
	t._street._glow(c,p-Vector2(0,51),155.,19.,Color("9adce36b"))

static func _water_mark(c:Node2D,x:float,y:float) -> void:
	c.draw_rect(Rect2(x-4,y-116,11,115),Color("542b21"))
	for i in 11:
		c.draw_line(Vector2(x-4,y-7-i*10),Vector2(x+(2 if i%2 else 7),y-7-i*10),Color("ddbc88"),2.)

static func _piano(t,x:float,y:float) -> void:
	var c:Node2D=t._scene
	var light=t.light_at(Vector2(x,y))
	light.shade(c,Vector2(x,y),150.,98.)
	for dx in [-59.,59.]:
		c.draw_rect(Rect2(x+dx-4,y-51,8,51),Color("291b16"))
		c.draw_circle(Vector2(x+dx,y-4),3.,SOCKET)
	t._picture(Wood,Rect2(418,914,402,199),x,y-42.,139.,61.,light.tint(Color("816451")))
	c.draw_rect(Rect2(x-72,y-59,144,16),Color("231916"))
	for i in 42:
		var key:=Vector2(x-63+i*3,y-58)
		c.draw_rect(Rect2(key,Vector2(2.8,8)),Color("d9c8ab"))
		if i%7 not in [2,6]: c.draw_rect(Rect2(key+Vector2(2,0),Vector2(1.9,5)),DARK)
	for i in 2:
		c.draw_set_transform(Vector2(x,y-69),-.05 if i else .05)
		c.draw_rect(Rect2(i*20-20,-24,20,24),Color("d4c2a1"))
		for j in 5: c.draw_line(Vector2(i*20-17,-21+j*4),Vector2(i*20-3,-21+j*4),Color("574a37"),.7)
		c.draw_set_transform(Vector2.ZERO)
	_piece(t,Apron,Rect2(515,606,256,351),x-37,y,44.,61.,Color("bd9e80"))

static func _lantern(t,y:float) -> void:
	var c:Node2D=t._scene
	var x:=843.
	for i in 19:
		var z:=i/18.
		var h:=y-119.+4.6*i
		var half:=38.+7.*sin(z*PI)
		c.draw_line(Vector2(x-half,h),Vector2(x+half,h),Color("254458"),5.)
		c.draw_line(Vector2(x-half+1,h-1),Vector2(x+half-1,h-1),Color("94baca"),1.5)
	for dx in [-46.,46.]:
		c.draw_line(Vector2(x+dx,y-137),Vector2(x+dx,y),IRON,6.)
		c.draw_line(Vector2(x+dx-2,y-137),Vector2(x+dx-2,y),SOCKET,1.2)
	for dh in [122.,31.]:
		c.draw_rect(Rect2(x-51,y-dh-4,102,8),IRON)
		c.draw_line(Vector2(x-50,y-dh-3),Vector2(x+50,y-dh-3),SOCKET,1.)
	t._street._glow(c,Vector2(x,y-78),58.,88.,Color("d3f4ff9c"))


static func _lens(t,y:float) -> void:
	var c:Node2D=t._scene
	var warm:=Color("c8b192")
	var cold:=Color("91acb8")
	# 铜箍聚光镜。玻璃从斜照向的那一边泛出冷色。
	for dx in [-42.,42.]:
		c.draw_line(Vector2(821+dx,y),Vector2(821+dx*.52,y-55),DARK,7.,true)
	var center:=Vector2(821,y-76)
	c.draw_circle(center,55.,IRON,true,-1.,true)
	c.draw_circle(center,50.,Color("2c4552"),true,-1.,true)
	for i in 10:
		var ring:=49.-i*4.4
		c.draw_arc(center,ring,0.,TAU,64,Color("132733"),2.5,true)
		c.draw_arc(center,ring,-2.9,-1.4,24,Color(cold,.68),1.4,true)
		c.draw_arc(center,ring,.51,1.86,24,Color(SOCKET,.74),1.3,true)
	c.draw_arc(center,52.,0.,TAU,64,SOCKET,2.,true)
	for i in 8:
		var screw:=center+Vector2.from_angle(i*TAU/8.)*52.
		c.draw_circle(screw,2.4,DARK)
		c.draw_circle(screw-Vector2(.4,.45),1.45,warm)
	for side in [-1.,1.]:
		var x:float=821.+side*49.
		c.draw_line(Vector2(x,y-144),Vector2(x,y-17),IRON,6.)
		c.draw_line(Vector2(x-2,y-144),Vector2(x-2,y-17),SOCKET,1.)
	c.draw_line(Vector2(760,y-141),Vector2(882,y-141),IRON,10.)
	c.draw_line(Vector2(760,y-15),Vector2(882,y-15),IRON,10.)
	t._street._glow(c,center,129.,129.,Color("aeddff70"))
	t._street._glow(c,center,36.,36.,Color("fff9e2af"))

static func portal(t,gate:Dictionary,y:float,wing:String) -> void:
	var x:float=gate.x
	var c:Node2D=t._scene
	if t._row.id=="laundry" and gate.dest=="villa_entry":
		# 空桥穿过街巷，在两排房子间留一座带玻璃侧窗的旧门房。
		var start:=minf(742.,x-80)
		var end:=maxf(1098.,x+80.)
		var lower:=y-7.
		c.draw_rect(Rect2(x-75,y-145,150,145),DARK)
		c.draw_texture_rect_region(Bed,Rect2(x-74,y-141,148,134),Rect2(546,157,834,344),Color("9e9c96"))
		for dx in [-74.,74.]:
			c.draw_texture_rect_region(Hull,Rect2(x+dx-5,y-142,10,142),Rect2(952,262,40,244),Color("8e8375"))
		c.draw_texture_rect_region(Mill,Rect2(x-87,y-151,174,13),Rect2(28,9,947,33),Color("9da8b1"))
		c.draw_line(Vector2(x-87,y-150),Vector2(x+87,y-150),Color("a49f89"),1.)
		c.draw_line(Vector2(start,lower+19),Vector2(end,lower+19),IRON,9.)
		for side in [-1.,1.]:
			var anchor:=Vector2(start if side<0 else end,y-185)
			c.draw_line(Vector2(x+side*75,y-139),anchor,IRON,2.3,true)
			c.draw_circle(anchor,4.,SOCKET,true,-1.,true)
			c.draw_line(Vector2(x+side*75,lower),Vector2(x+side*51,lower-25),IRON,5.2,true)
	if gate.get("hidden",false):
		# 屏风合拢时，只有拖痕和墙脚的一线漏光。
		if wing in ["sewer","mill","tower"]:
			t._picture(Hull,Rect2(38,8,176,239),x,y,71.,130.,Color("949ba3"))
		else:
			t._picture(Bed,Rect2(41,154,259,544),x,y,68.,124.,Color("868585"))
		c.draw_line(Vector2(x-32,y-2),Vector2(x+12,y-2),Color(lamp(wing),.48),1.5)
		c.draw_arc(Vector2(x+34,y),53.,2.93,PI,12,Color("a28e673d"),2.,true)
		return
	var dest:Dictionary=t._s.harbor.trail.SEGMENTS[gate.dest]
	if Portals.outside(t._row,dest):
		Portals.front(c,Vector2(x,y),wing,t._row.has("wing"),gate.latch!="",gate.open)
		if not t._row.has("wing"):
			t._picture(Furniture,Rect2(27,334,426,337),x+45,y-91.,34.,27.,lamp(wing))
		return
	if gate.kind=="stair" and dest.floor!=t._row.floor:
		Portals.stairs(c,Vector2(x,y),dest.floor>t._row.floor,wing)
		return
	var ceiling:=y-114.
	var trim:=SOCKET if wing in ["villa","salon"] else Color("587577")
	c.draw_rect(Rect2(x-37,ceiling-4,74,118),DARK)
	for side in [-36,36]:
		c.draw_texture_rect_region(Hull,Rect2(x+side-4,ceiling,9,115),Rect2(944,261,43,244),Color("949692"))
		c.draw_line(Vector2(x+side+3,ceiling),Vector2(x+side+3,y),trim,1.)
	t._door(x,y,gate.open,gate.usable)
	c.draw_line(Vector2(x-42,ceiling-3),Vector2(x+42,ceiling-3),IRON,6.)
	c.draw_line(Vector2(x-42,ceiling-6),Vector2(x+42,ceiling-6),trim,1.3)
	# 铰链投下斜光，朝向同一根立柱。
	if gate.open:
		Mark.shaft(c,Vector2(x+20,y),Vector2(x+39,y+18),5.,13.,Color(lamp(wing),.36))

static func _receiver(t,y:float) -> void:
	var c:Node2D=t._scene
	var tower:bool=t._row.wing=="tower"
	var p:=Vector2(820,y)
	var tint:Color=t.light_at(p).tint(Color("d0baa4"))
	t.light_at(p).shade(c,p,140,103)
	if tower:
		t._picture(Wood,Rect2(412,890,428,269),820,y,134.,65.,tint)
		t._picture(Goods,Rect2(635,43,307,268),821,y-50.,76.,65.,tint)
		c.draw_line(Vector2(846,y-99),Vector2(879,y-150),SOCKET,2.,true)
	else:
		t._picture(Wood,Rect2(4,68,411,337),820,y,136.,105.,tint)
		t._picture(Goods,Rect2(635,43,307,268),848,y-62.,43.,37.,tint)
		c.draw_arc(Vector2(784,y-71),18.,-.31,PI+.15,17,IRON,3.,true)
		for i in 2: c.draw_circle(Vector2(772+24*i,y-74),6.,SOCKET,true,-1.,true)
	for i in 9:
		c.draw_arc(Vector2(874,y-86+i*4),4.,-.6,4.,13,IRON,2.,true)

static func _desk(t,y:float) -> void:
	var c:Node2D=t._scene
	var p:=Vector2(820,y)
	var light=t.light_at(p)
	var note:=p+Vector2(-15,-61)
	var read:=bool(_progress(t)&1)
	var brass:Color=light.tint(Color("d4ae70"),"metal")
	light.shade(c,p,119,86)
	match t._row.wing:
		"villa":
			t._picture(Wood,Rect2(4,68,411,337),820,y,122.,93.,light.tint(Color("ddd0be")))
			c.draw_arc(p+Vector2(29,-73),11.,0.,TAU,28,brass,2.5,true)
			c.draw_line(p+Vector2(37,-64),p+Vector2(44,-58),SOCKET,4.,true)
		"dorm":
			# 浴室的点名纸钉在更衣板上，翻看后留在摊开的一面。
			t._picture(Lock,Rect2(9,0,364,901),820,y,59.,110.,light.tint(Color("73898e"),"metal"))
			note=p+Vector2(0,-73)
			c.draw_rect(Rect2(796,y-103,48,37),Color("684633"))
		"mill":
			t._picture(Apron,Rect2(1024,76,509,407),820,y,134.,107.,light.tint(Color("b9a080"),"metal"))
			t._picture(Goods,Rect2(8,647,292,264),859,y-59.,32.,29.,light.tint(Color("b1c3ca"),"metal"))
			note=p+Vector2(6,-62)
		"tower":
			t._picture(Wood,Rect2(412,890,428,269),820,y,133.,72.,light.tint(Color("c2b39d")))
			t._picture(Goods,Rect2(635,43,307,268),851,y-61.,47.,41.,brass)
		"sewer":
			t._picture(Furniture,Rect2(1045,14,468,291),820,y,144.,90.,light.tint(Color("c1cbbe")))
			for i in 3:
				var x:=830.+i*11.
				c.draw_line(Vector2(x,y-86),Vector2(x,y-56),Color("b6eae4"),6.)
				c.draw_line(Vector2(x,y-65-i*4),Vector2(x,y-56),Color("3a8290"),4.)
			c.draw_rect(Rect2(824,y-70,35,4),SOCKET)
		"salon":
			t._picture(Furniture,Rect2(516,48,495,242),820,y,147.,68.,light.tint(Color("ccb998")))
			note=p+Vector2(-13,-47)
			for i in 3:
				var bowl:=p+Vector2(10.+i*13,-65)
				c.draw_arc(bowl,6.,0.,PI,13,brass,2.,true)
				c.draw_line(bowl+Vector2(0,6),bowl+Vector2(0,16),brass,1.5)
				c.draw_line(bowl+Vector2(-4,16),bowl+Vector2(4,16),brass,1.5)
	c.draw_set_transform(note,-.08)
	if read:
		c.draw_texture_rect_region(Pages,Rect2(-13,-25,32,25),Rect2(1090,220,522,509))
		for i in 6: c.draw_line(Vector2(-9,-21+i*3),Vector2(-2+sin(i)*2,-21+i*3),Color("574531"),.9)
	else:
		c.draw_texture_rect_region(Pages,Rect2(-7,-23,22,23),Rect2(1054,96,298,663),Color("d9bf8f"))
		c.draw_circle(Vector2(4,-10),3,Color("af4023"))
	c.draw_set_transform(Vector2.ZERO)


static func _speaking_pipe(t,y:float,ceiling:float) -> void:
	var c:Node2D=t._scene
	# 收音管穿墙通往别处。尾端的夹箍错开，铜管在同一座阀箱汇合。
	var housing:=Rect2(751,y-133,211,121)
	var trim:=SOCKET if t._row.wing=="villa" else Color("64807e")
	c.draw_rect(housing.grow(3),DARK)
	c.draw_texture_rect_region(Hull,housing,Rect2(18,7,456,237),Color("c1a17f"))
	c.draw_rect(housing,trim,false,1.4)
	t._picture(Hull,Rect2(58,2,89,126),784,y-121.,20.,maxf(y-ceiling-121.,0.),Color("ae9079"))
	for dx in [758.,955.]:
		for dy in [-126.,-19.]:
			c.draw_circle(Vector2(dx,y+dy),2.5,DARK,true,-1.,true)
			c.draw_circle(Vector2(dx,y+dy),1.7,trim,true,-1.,true)
	var center:=Vector2(820,y-74)
	c.draw_set_transform(center,0.)
	for i in 9:
		var r:=float(i)/8.
		var wall:=Color("674531").lerp(Color("dfb97e"),sin(PI*r))
		var h:=6.+r*18.
		c.draw_line(Vector2(3,17-r*20.),Vector2(40,-h),wall,3.25,true)
	c.draw_set_transform(center,-.11,Vector2(.83,1.))
	c.draw_circle(Vector2.ZERO,35.,DARK,true,-1.,true)
	for i in 30:
		var radius:=33.-float(i)
		var lit:=Color("483328").lerp(Color("956835"),.93*exp(-.22*i))
		c.draw_circle(Vector2.ZERO,radius,lit.lerp(DARK,smoothstep(6.,25.,i)),true,-1.,true)
		c.draw_arc(Vector2.ZERO,radius,.24,1.88,25,Color("bd8147",.48*exp(-.13*i)),1.2,true)
	for j in 10:
		var axis:=Vector2.from_angle(TAU*j/10.)
		c.draw_line(axis*8.,axis*32.,Color("2c1e186e"),1.2,true)
		c.draw_line(axis*16.,axis*30.,Color("cfa7663e"),.7,true)
	c.draw_arc(Vector2.ZERO,32.,-3.2,-.67,29,Color("b89d6b"),1.5,true)
	c.draw_circle(Vector2.ZERO,9.,DARK,true,-1.,true)
	for j in 7:
		var v:=Vector2.from_angle(j*TAU/7.)*6.
		c.draw_circle(v,1.1,Color("826241"))
	c.draw_set_transform(Vector2.ZERO)
	t._picture(Fittings,Rect2(238,477,121,134),912,y-13.,39.,41.,Color("d0a889"))

static func ambient(t,time:float) -> void:
	Shell.ambient(t,time)
	if t._row.role=="listen" and absf(t._s.feet.x-820.)>119.: _whispers(t,time,t._spill)
	elif t._row.role=="verdict": CaseArt.ambient(t,time)

static func _whispers(t,time:float,c:Node2D) -> void:
	var y:float=t._floor
	var shade:=Color("202123")
	var heard:=bool(int(t._s.harbor.trail.sources.get(t._row.wing,0))&1)
	if t._row.wing in ["tower","dorm"]:
		var point:=Vector2(848 if t._row.wing=="dorm" else 841,y-83.)
		var tone:=CLEAR if heard else SOCKET
		c.draw_circle(point,2.4,tone,true,-1.,true)
		t._street._glow(c,point,21.,21.,Color(tone,.28+.19*sin(time*2.8)))
		return
	if t._row.wing in ["sewer","villa"]:
		var pivot:=Vector2(912,y-33.)
		var shaft:=Vector2(12.,-8.) if heard else Vector2(-10.,-12.)
		c.draw_line(pivot,pivot+shaft,IRON,4.,true)
		c.draw_circle(pivot+shaft,4.,SOCKET if heard else Color("8f3821"),true,-1.,true)
		return
	c.draw_set_transform(Vector2(820,y-66),0.)
	c.draw_rect(Rect2(-59,-32,118,62),DARK)
	c.draw_texture_rect_region(Hull,Rect2(-57,-30,114,58),Rect2(519,546,490,175),Color("ae9579") if not heard else Color("84a2ad"))
	for i in 2:
		var dx:=sin(time*1.83+4.*i)*1.8
		c.draw_texture_rect_region(People if i else Residents,Rect2(-53.+i*46.+dx,-27.+sin(time*1.1+i),55.,54.),
			Rect2(14,8,345,286),shade)
	for i in 6:
		var dy:=-30.+i*10.
		c.draw_line(Vector2(-58,dy),Vector2(58,dy),IRON,1.8 if heard else 4.5)
		c.draw_line(Vector2(-58,dy-1),Vector2(58,dy-1),Color("80715e"),.8)
	c.draw_set_transform(Vector2.ZERO)
