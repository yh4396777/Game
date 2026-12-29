extends RefCounted
## 物种决定稀有度。品相、入手地、修理和交易都不能把同一件货变成另一档。
const RED:=["tide_chronometer","pilot_lantern","harbor_compass"]
const NAMES:=["常见","少见","稀有","珍品","典藏","绝品"]
const EXTRA:=[0.,.32,.86,1.8,3.45,6.4]
const TIERS:=[
	[],
	["wax","lens","spring","wire","electronic","bulb","seal","fitting","cap","gloves","boots","coil","lockpick",
	"grain_seed","leaf_seed","grape_seed","beef","coffee","cell","scrap_radio","umbrella","oilskin"],
	["tester_basic","clock","kit","lamp","raincoat","lantern","flask","compass","chime","satchel","chem",
	"receiver","flashlight","echo","wine","medicine","sealed_container","spare_filter","watch","cigar"],
	["industrial_part","dynamo","field_dynamo","tester","desk_fan","bird_neon","fire_axe","travel_set","dock_badge","company_pin","old_lcd","pocket_radio"],
	["turntable","musicbox","glass_ship","sailboat","memory_ring","tester_pro","slug_pistol","relic","design","port_box","port_tone"],
	RED
]

static func is_red(kind:String) -> bool:
	return kind in RED

static func rank_of(item:Dictionary) -> int:
	var kind:String=item.get("kind","")
	for rank_id in range(1,TIERS.size()):
		if kind in TIERS[rank_id]: return rank_id
	return 0

static func name_of(item:Dictionary) -> String:
	return NAMES[rank_of(item)]
