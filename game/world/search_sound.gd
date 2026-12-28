extends RefCounted
## 实物开合和摸索走动作音量，认出货时的反馈走界面音量。检视只响应打开时的一次动作。
const Lids=preload("res://raid/receptacles.gd")
const Grade=preload("res://raid/find_grade.gd")
const SAMPLES:={
	"open_crate":preload("res://art/foley/crate.wav"),
	"open_parcel":preload("res://art/foley/parcel.wav"),
	"open_locker":preload("res://art/foley/locker.wav"),
	"open_safe":preload("res://art/foley/safe.wav"),
	"open_bin":preload("res://art/foley/bin.wav"),
	"open_manhole":preload("res://art/foley/iron_cover.wav"),
	"open_fridge":preload("res://art/foley/icebox.wav"),
	"open_net":preload("res://art/foley/netting.wav"),
	"open_cupboard":preload("res://art/foley/cupboard.wav"),
	"rummage":preload("res://art/foley/rummage.wav")
}
const REVEAL:=["find_plain","find_green","find_blue","find_purple","find_gold","find_red"]
const INSPECT:={"tide_chronometer":"clockwork","pilot_lantern":"beacon_wick","harbor_compass":"needle"}
const VOICES:={"manhole":"manhole","fridge":"fridge","cold":"fridge","cupboard":"cupboard",
	"wardrobe":"cupboard","greenhouse":"cupboard","drinks":"fridge","hanging_net":"net","catch_basket":"net"}
const GAIN:={"open_crate":-12.,"open_parcel":-13.,"open_locker":-8.,"open_safe":-11.,
	"open_bin":-9.,"open_manhole":-11.,"open_fridge":-12.,"open_net":-12.,"open_cupboard":-12.,"rummage":-15.}

static func opening(loc:String) -> String:
	if loc=="trunk": return "trunk"
	return "open_"+str(VOICES.get(Lids.style(loc),Lids.kind(loc)))

static func stop_case(sound) -> void:
	for key in SAMPLES: sound._players[key].stop()
	for key in REVEAL: sound._players[key].stop()

static func inspect(sound,kind:String) -> void:
	if INSPECT.has(kind): sound.cue(INSPECT[kind])

static func stop_inspect(sound) -> void:
	for key in INSPECT.values(): sound._players[key].stop()

static func step(sound,search,s,delta:float,quiet:bool,found:bool) -> void:
	if search.kind=="": return
	var danger:bool=s.run.last_alert or s.run.last_hit or Time.get_ticks_msec()-sound._last.get("warn",-2000)<850
	if danger:
		stop_case(sound)
		return
	if search.holding_lid:
		sound._players.rummage.stop()
		return
	if found:
		sound._players.rummage.stop()
		sound.cue(REVEAL[Grade.rank_of(s.inv.items[search.latest])])
		search.next_sound=1.05
	elif search.current(s.inv)!="":
		search.next_sound-=delta
		if search.next_sound<=0.:
			sound._players.rummage.volume_db=GAIN.rummage-(7. if quiet else 0.)
			sound.cue("rummage")
			search.next_sound=2.24+.19*posmod(Time.get_ticks_msec(),5)
