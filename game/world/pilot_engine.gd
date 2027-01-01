extends AudioStreamPlayer
## 一圈一个脉冲，四缸的点火不均和短舱回声。转速跟车钟，水声跟航速。
const RATE:=12000
const PERIOD:=2*RATE
const SEAM:=500
static var _motor:AudioStreamWAV
static var _foam:AudioStreamWAV
var spray:=AudioStreamPlayer.new()

func start(sound)->void:
	add_child(spray)
	if not sound or DisplayServer.get_name()=="headless": return
	if not _motor:
		var pcm:=PackedFloat32Array()
		var water:=PackedFloat32Array()
		pcm.resize(PERIOD+SEAM)
		water.resize(pcm.size())
		var rng:=RandomNumberGenerator.new()
		rng.seed=17
		var felt:=0.
		var spray_high:=0.
		for i in pcm.size():
			var t:=float(i)/RATE
			var f:=t*24.+.034*sin(t*TAU*2.)+.012*sin(t*TAU*4.)
			var p:=f*TAU
			var n:=rng.randf_range(-1.,1.)
			felt=lerpf(felt,n,.035)
			spray_high=lerpf(spray_high,n,.36)
			var air:=exp(-fposmod(f,1.)*12.)*(1.+.12*sin(p*.25))
			pcm[i]=.24*sin(p*2.+.14)+.077*cos(p*3.)+.12*sin(p*4.)+.05*sin(p*8.+.9)+.04*sin(p*.5)+air*(.38*felt+.11*spray_high+.07*cos(p*14.))
			water[i]=(.27*spray_high+.52*felt)*(.75+.14*sin(t*TAU*2.)+.11*cos(t*PI))
		# 多算一圈点火，让下一轮开头沿用刚结束时的舱内回声和水噪滤波状态。
		for i in SEAM:
			var f:=smoothstep(0.,SEAM-1.,i)
			pcm[i]=lerpf(pcm[i+PERIOD],pcm[i],f)
			water[i]=lerpf(water[i+PERIOD],water[i],f)
		pcm.resize(PERIOD)
		water.resize(PERIOD)
		_motor=sound._pcm(pcm,true)
		_foam=sound._pcm(water,true)
	bus=&"HarborMotion"
	stream=_motor
	spray.bus=&"HarborAmbience"
	spray.stream=_foam
	mix_engine(0.,0.)
	spray.play()
	play()

func mix_engine(revs:float,speed:float)->void:
	if not stream: return
	pitch_scale=.79+.75*absf(revs)+speed*.23
	volume_db=-19.+absf(revs)*5.+speed*1.8
	spray.pitch_scale=.79+speed*.48
	spray.volume_db=-34.+speed*22.

func pause_engine(value:bool)->void:
	if stream:
		stream_paused=value
		spray.stream_paused=value
