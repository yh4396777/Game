extends AudioStreamPlayer
## 交流电机与卷筒摩擦。和检修灯、守卫听觉共用一个相位，不随开柜或读档重头起转。
const Shift=preload("res://raid/gantry_shift.gd")
const Lamp=preload("res://world/gantry_test.gd")
static var _motor:AudioStreamWAV

func sync(sound,s)->void:
	if sound._headless or not Shift.present(s):
		if playing: stop()
		return
	if not stream:
		if not _motor: _motor=make_motor(sound)
		stream=_motor
		bus=&"HarborHoist"
	var t:=Shift.phase(s)
	var drive:=Shift.power(t)
	var source:float=Lamp.position_at(s)*300.+800.
	sound.stage.pan("HarborHoist",(source-s.feet.x)/870.)
	pitch_scale=.51+.49*drive
	# 断电后轮轴缓一下才静下来。别盖掉守卫脚步和刚翻到物件的声音。
	volume_linear=Shift.spill(s)*(.003+.135*drive+.02*exp(-absf(t-Shift.STOP)*8.))
	if not playing: play()

static func make_motor(sound)->AudioStreamWAV:
	var rpm:=0.
	var rumble:=0.
	var hiss:=0.
	var rng:=RandomNumberGenerator.new()
	rng.seed=10952
	var samples:=PackedFloat32Array()
	samples.resize(sound.RATE)
	for i in samples.size():
		var f:=float(i)/samples.size()
		var grit:=rng.randf_range(-1.,1.)
		rumble=lerpf(rumble,grit,.052)
		hiss=lerpf(hiss,grit,.27)
		rpm=TAU*25.*f+.074*sin(TAU*5.*f)
		var tap:=exp(-fposmod(f*9.,1.)*17.)
		var dry:=smoothstep(0.,.027,minf(f,1.-f))
		samples[i]=(.20*sin(4.*rpm)+.14*sin(3.*rpm)+.083*sin(8.*rpm)+.044*sin(19.*rpm)+.035*cos(33.*rpm))*(.87+.13*cos(TAU*3.*f))+dry*(.27*rumble+.14*hiss+tap*(.1*sin(41.*rpm)+.17*hiss))
	return sound._pcm(samples,true)
