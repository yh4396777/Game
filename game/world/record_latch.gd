extends "res://world/bench_cast.gd"
## 海燕侧边的双路接片闸，握柄带着两根铜闸刀同行。灯和触点都等真实落闸。
const BRASS:="997541"
const COPPER:="a56640"
const IRON:="475151"
const BLACK:="1b1c1a"
const CHINA:="bcb18d"
var slider:Node3D
var bulb:ShaderMaterial
var lamp:OmniLight3D
var lever:Node3D
var down:=false
var travel:=-1.

func install(engaged:bool)->void:
	down=engaged
	var cam:=Camera3D.new()
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.27
	cam.position=Vector3(.44,-2.66,10)
	cam.look_at(Vector3.ZERO)
	cam.current=true
	var air:=Environment.new()
	air.background_mode=Environment.BG_COLOR
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color=Color("cddee5")
	air.ambient_light_energy=.52
	cam.environment=air
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(39,-31,0)
	sun.light_color=Color("ffe1bd")
	sun.light_energy=.92
	sun.shadow_enabled=true
	var rim:=DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees=Vector3(-47,54,0)
	rim.light_color=Color("b8d5eb")
	rim.light_energy=.32
	_block(self,Vector3(0,0,-.16),Vector3(4.16,1.59,.29),"3a2822",.168,WOOD)
	_block(self,Vector3(0,0,-.012),Vector3(4.,1.47,.103),"382c25",.148,METAL)
	_block(self,Vector3(0,0,.024),Vector3(3.96,1.42,.085),"193334",.135,ENAMEL)
	_block(self,Vector3(0,0,.06),Vector3(3.92,1.37,.035),BRASS,.135,METAL,.028)
	for side in [-1.,1.]:
		for edge in [-1.,1.]:
			var screw:=Vector3(side*1.788,edge*.51,.074)
			_disc(self,screw,.094,.034,"44362c")
			_disc(self,screw+Z*.024,.071,.035,BRASS)
			_block(self,screw+Z*.042,Vector3(.102,.016,.011),BLACK).rotation.z=.21+edge*.5+side
		# 黄铜压线帽和两排瓷座接点。
		var y:float=side*.22
		_block(self,Vector3(0,y,.091),Vector3(2.485,.227,.047),BLACK,.106)
		_block(self,Vector3(.1,y,.103),Vector3(1.803,.077,.024),"835335",.031,METAL)
		for end in [-1.,1.]:
			var cap:=Vector3(end*.98,y,.147)
			_disc(self,cap,.151,.105,CHINA,ENAMEL)
			_disc(self,cap+Z*.061,.117,.045,BRASS)
			_disc(self,cap+Z*.085,.054,.027,BLACK)
	for i in 2:
		_block(self,Vector3(0,(i-.5)*1.1,.092),Vector3(2.46,.027,.025),BRASS,.012,METAL)
	_disc(self,Vector3(-1.53,0,.081),.171,.019,CHINA,MATTE,.029)
	_disc(self,Vector3(1.53,0,.114),.231,.111,BRASS)
	_disc(self,Vector3(1.53,0,.17),.184,.088,BLACK)
	bulb=_finish("e8b75b" if engaged else "5b4331",ENAMEL)
	_disc(self,Vector3(1.53,0,.225),.145,.058,"dab261",ENAMEL).material_override=bulb
	bulb.set_shader_parameter("glow",1.26 if engaged else 0.)
	_disc(self,Vector3(1.486,.047,.259),.029,.008,"f6deb3" if engaged else "8a8072",ENAMEL)
	lamp=OmniLight3D.new()
	lamp.omni_range=.94
	lamp.light_color=Color("ffb94b")
	lamp.light_energy=1.35 if engaged else 0.
	lamp.position=Vector3(1.53,0,.54)
	add_child(lamp)
	slider=_pivot(self,Vector3(-1.,0,.16))
	for side in [-1.,1.]:
		_block(slider,Vector3(0,side*.22,.09),Vector3(.59,.118,.083),COPPER,.046,METAL)
		_disc(slider,Vector3(.235,side*.22,.146),.047,.038,BRASS)
		_disc(slider,Vector3(-.235,side*.22,.146),.047,.038,BRASS)
	_block(slider,Vector3(0,0,.14),Vector3(.38,.83,.186),"1e1816",.14,ENAMEL)
	lever=_pivot(slider,Vector3(0,0,.3))
	_block(lever,Vector3.ZERO,Vector3(.346,.97,.23),"873520",.116,ENAMEL)
	_block(lever,Z*.092,Vector3(.296,.88,.112),"93452b",.102,ENAMEL)
	for i in range(-4,5):
		_block(lever,Vector3(0,i*.077,.143),Vector3(.268,.027,.039),"73311f",.012,ENAMEL)
	for side in [-1.,1.]:
		_block(lever,Vector3(0,side*.392,.139),Vector3(.148,.039,.034),CHINA,.018,ENAMEL)
	move_to(float(down),false)

func move_to(phase:float,touch:bool)->void:
	travel=clampf(phase,0.,1.)
	slider.position.x=lerpf(-.974,.974,travel)
	lever.position.z=.258 if touch else .30
