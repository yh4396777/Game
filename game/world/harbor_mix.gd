extends RefCounted
## Only the wet street goes through glass. Door hardware and the warning
## in the listener's own room must remain intelligible with the door closed.
const PATHS := {
	"HarborBasin":0,"HarborFerry":0,"HarborHoist":0,"HarborSignal":1,
	"HarborRain":0, "HarborPlant":0, "HarborDoor":1, "HarborThreat":1, "HarborStrike":4, "HarborFar":0
}
const SOURCES := {
	"basin":&"HarborBasin",
	"shift_gong":&"HarborSignal","stand_mic":&"HarborSignal","service_gong":&"HarborSignal",
	"rain":&"HarborRain","drip":&"HarborPlant","ratchet":&"HarborPlant",
	"shutter":&"HarborDoor","bell":&"HarborDoor","knock":&"HarborDoor",
	"wire":&"HarborFar","rope":&"HarborFar","pipe":&"HarborFar","plate":&"HarborFar",
	"warn":&"HarborThreat","impact":&"HarborStrike","muffled":&"HarborStrike","echo_hit":&"HarborStrike"
}
var _filters := {}
var _position := {}
var _hatch := 1.
var _wall := 0.
var _distance := -48.

func _bus(id:StringName,to:StringName,index:=-1) -> int:
	var i:=AudioServer.get_bus_index(id)
	if i<0:
		AudioServer.add_bus(index)
		i=index if index>=0 else AudioServer.bus_count-1
		AudioServer.set_bus_name(i,id)
	AudioServer.set_bus_send(i,to)
	return i

func _effect(index:int,fx:AudioEffect) -> AudioEffect:
	for i in AudioServer.get_bus_effect_count(index):
		var existing:=AudioServer.get_bus_effect(index,i)
		if existing.get_class()==fx.get_class(): return existing
	AudioServer.add_bus_effect(index,fx)
	return fx

func setup(groups:Array) -> void:
	# In Godot the send destination precedes its children in the mixer.
	var master:=_bus(&"HarborMix",&"Master",1)
	var guard:AudioEffectHardLimiter=_effect(master,AudioEffectHardLimiter.new())
	guard.ceiling_db=-2.
	guard.pre_gain_db=11.
	guard.release=.17
	for i in groups.size():
		var bus:=_bus(groups[i],&"HarborMix")
		# Raise the musical bed and the tiny paper sounds at the source,
		# keeping the six user gains independent and the event bus clear.
		var lift:AudioEffectAmplify=_effect(bus,AudioEffectAmplify.new())
		lift.volume_db=[3.,0.,2.,5.,1.,0.][i]
	for id in PATHS:
		var bus:=_bus(id,groups[PATHS[id]])
		if id in ["HarborRain","HarborPlant","HarborFar","HarborFerry"]:
			var muffled:AudioEffectLowPassFilter=_effect(bus,AudioEffectLowPassFilter.new())
			muffled.db=AudioEffectFilter.FILTER_12DB
			muffled.resonance=.35
			muffled.cutoff_hz=2350. if id=="HarborFar" else 5500.
			_filters[id]=muffled
		if id=="HarborFar": AudioServer.set_bus_volume_db(bus,-7.)
		var spatial:AudioEffectPanner=_effect(bus,AudioEffectPanner.new())
		spatial.pan=0.
		_position[id]=spatial
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("HarborPlant"),_distance)

func pan(id:String,side:float) -> void:
	_position[id].pan=clampf(side,-.72,.72)

func aperture(open:float,wind:float,delta:float) -> void:
	_hatch=lerpf(_hatch,clampf(open,0.,1.),1.-exp(-delta*9.))
	_filters.HarborRain.cutoff_hz=lerpf(540.,5500.,_hatch*_hatch)
	_filters.HarborFerry.cutoff_hz=lerpf(270.,1900.,_hatch)
	pan("HarborRain",lerpf(_position.HarborRain.pan,wind*.25,1.-exp(-delta*2.)))

func machine(side:float,walls:float,db:float,delta:float) -> void:
	_wall=lerpf(_wall,walls,1.-exp(-delta*8.))
	_filters.HarborPlant.cutoff_hz=lerpf(5200.,740.,_wall)
	pan("HarborPlant",lerpf(_position.HarborPlant.pan,side,1.-exp(-delta*7.)))
	_distance=move_toward(_distance,db,delta*110.)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("HarborPlant"),_distance)
