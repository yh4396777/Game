extends AudioStreamPlayer
## A second voice starts on the same bar, from the installed playback path.
const RATE:=16000
static var cache:={}
func play_test(key:String) -> void:
	stop()
	if key=="silent": return
	bus=&"HarborMotion"
	if not cache.has(key): cache[key]=render(key)
	stream=cache[key]
	play()

static func render(key:String) -> AudioStreamWAV:
	var notes:=[220.,277.18,329.63,415.3,369.99,277.18,246.94,329.63]
	if key=="waltz": notes=[392.,493.88,587.33,392.,493.88,587.33,440.,392.]
	var duration:=.54 if key=="beep" else 4.8
	var data:=PackedByteArray()
	var rng:=RandomNumberGenerator.new()
	rng.seed=827
	var count:=int(RATE*duration)
	data.resize(count*2)
	var wind:=0.
	for i in count:
		var t:=float(i)/RATE
		var u:=fmod(t,.32)
		var y:=0.
		var noise:=rng.randf_range(-1.,1.)
		match key:
			"wind","rattle":
				wind=lerpf(wind,noise,.073)
				y=wind*.22+sin(TAU*97*t)*.013
				if key=="rattle": y+=(.08*sin(TAU*119*t)+.038*sin(TAU*231*t))*(1.+.4*cos(TAU*23*t))
			"beep": y=sin(TAU*(660 if t<.32 else 880)*t)*.14*exp(-u*14)
			"noise","radio":
				y=noise*(.065 if key=="noise" else .009)
				if key=="radio" and fmod(t,2.4)<1.6:
					y+=.103*sin(TAU*504*t)*smoothstep(0.,.02,u)*smoothstep(.3,.24,u)
			_:
				var n:=int(t/.32)
				if n<8:
					var phase:float=TAU*notes[n]*u
					y=(.13*sin(phase)+.053*sin(phase*2.01)+.021*sin(phase*3.02))*exp(-u*6)*smoothstep(0.,.006,u)
				elif key=="choir":
					for hz in [164.81,207.65,246.94]:
						var phi:float=TAU*hz*(1. if n<12 else .89)*t+.27*sin(TAU*t*5.1)
						y+=(sin(phi)+.42*sin(2*phi)+.65*sin(3*phi)+.25*sin(5*phi))*.035*smoothstep(0.,.35,t-2.56)
				y+=noise*.0025
		y*=smoothstep(0.,.02,t)*smoothstep(0.,.15,duration-t)
		data.encode_s16(i*2,roundi(y*32767))
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=data
	if key in ["wind","rattle","radio","noise"]:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=count
	return wav
