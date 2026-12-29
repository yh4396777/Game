extends RefCounted
## 容器外观和开法随原用途固定。内容、归还地点、补给周期仍由既有库存管理。
const Night = preload("res://raid/night_catalog.gd")
const Trail = preload("res://raid/trail.gd")

# 每项依次为开法、外形与颜色。用地段 ID 标注，和建筑里的同名货位（如 relay）分开。
const STREET := {
	"shop":["salvage","canvas","rust"], "photo":["salvage","camera","rust"],
	"berth":["salvage","winch","blue"], "drydock":["salvage","saw","blue"],
	"forge":["salvage","vise","rust"], "ridge":["salvage","sewing","honey"],
	"booth":["salvage","punch","honey"], "vent":["salvage","fan","teal"],
	"lobby":["salvage","cart","honey"], "trestle":["salvage","float","rust"],
	"cable":["salvage","spool","rust"], "tower_hall":["salvage","cells","green"],
	"laundry":["parcel","table","honey"], "pump":["locker","tall","teal"],
	"kite":["parcel","flat","rust"], "rooftank":["bin","drum","blue"],
	"fish":["crate","net","blue"], "silo":["crate","slats","honey"],
	"sluice":["locker","short","rust"], "chain":["crate","net","rust"],
	"turntable":["bin","skip","rust"], "crane":["locker","pair","blue"],
	"spool":["parcel","table","green"], "gantry":["bin","skip","blue"],
	"loom":["parcel","flat","teal"], "rail":["bin","drum","rust"],
	"tunnel":["locker","pair","green"], "drain":["bin","wheels","green"],
	"plaza":["locker","pair","honey"], "annex":["safe","recess","blue"],
	"signboard":["locker","short","blue"], "roofbar":["crate","slats","green"],
	"court":["parcel","table","plain"], "relay":["crate","band","teal"],
	"beacon":["locker","tall","rust"], "turbine":["crate","band","rust"],
	"underlight":["crate","slats","blue"],
	"villa_store":["crate","greenhouse","honey"], "villa_secret":["safe","recess","teal"],
	"dorm_store":["locker","wardrobe","green"], "dorm_secret":["parcel","flat","honey"],
	"mill_store":["crate","band","rust"], "mill_secret":["locker","pair","blue"],
	"sewer_store":["bin","hanging_net","green"], "sewer_secret":["crate","catch_basket","teal"],
	"salon_store":["crate","drinks","green"], "salon_secret":["safe","recess","honey"],
	"tower_store":["locker","short","blue"], "tower_secret":["locker","tall","teal"]
}
const TINTS := {
	"rust":Color(1.14,.82,.68), "green":Color(.78,1.,.85), "blue":Color(.8,.91,1.12),
	"teal":Color(.72,1.,1.04), "honey":Color(1.10,.96,.76), "plain":Color.WHITE
}
# 五条露天长街从本地常见实物中选取，不消耗补给或剧情的随机序列。
const LINES := [
	["laundry","kite","rooftank","fish","drain"], ["fish","chain","silo","crane","turntable"],
	["spool","gantry","rail","turbine","sluice"], ["loom","drain","plaza","laundry","roofbar"],
	["beacon","relay","signboard","court","rooftank"]
]
const ROOMS := {
	"pantry":"crate",
	"tools":"crate", "fridge":"locker", "tank":"crate", "closet":"locker",
	"locker":"locker", "relief":"parcel", "trunk":"crate", "shore":"crate",
	"cold":"locker", "office":"safe", "galley":"crate", "unload":"crate",
	"sealed":"safe", "manifest":"locker", "shipment":"crate", "lathe":"crate",
	"counterfeit":"locker", "barter":"locker", "circuit":"crate", "relay":"locker", "vault":"safe"
}
const OLD_NAMES := {
	"tools":"工具箱", "fridge":"冰箱", "tank":"水箱", "closet":"衣柜",
	"locker":"铁柜", "relief":"救济箱", "trunk":"旧车后备箱", "shore":"潮滩货箱", "shipment":"补给船"
}
const LABELS := {"crate":"木箱", "locker":"储物柜", "safe":"保险箱", "parcel":"快递盒", "bin":"垃圾箱","salvage":"旧料"}
const ROOM_STYLES := {"fridge":"fridge","cold":"cold","galley":"cupboard","pantry":"cupboard","closet":"wardrobe"}
const LOCAL_NAMES := {
	"greenhouse":"花房养护柜", "wardrobe":"衣柜", "hanging_net":"污渠挂网",
	"catch_basket":"拦污筐", "drinks":"饮品柜", "manhole":"检修井盖"
}
const Salvage=preload("res://raid/salvage.gd")
const SIZE := {
	"crate":Vector2(72,54), "locker":Vector2(54,98), "safe":Vector2(62,59),
	"parcel":Vector2(60,42), "bin":Vector2(58,70)
}
const SHAPES := {
	"slats":Vector2(61,44), "band":Vector2(73,38), "short":Vector2(61,72), "pair":Vector2(78,97),
	"table":Vector2(51,36), "flat":Vector2(66,34), "drum":Vector2(46,65), "skip":Vector2(76,54),
	"manhole":Vector2(96,23), "hanging_net":Vector2(82,104), "catch_basket":Vector2(84,72),
	"wardrobe":Vector2(68,111), "greenhouse":Vector2(76,72), "drinks":Vector2(74,85)
}
const LIFT := {"table":39, "recess":24}

static func _entry(loc: String) -> Array:
	if loc in preload("res://raid/avenues.gd").MANHOLES: return ["bin","manhole","teal"]
	if loc.begins_with("waybox_"):
		var curb:=Trail.Roads.curb(loc)
		if curb: return STREET[curb[1]]
		var fields := loc.split("_")
		if fields.size() == 3 and fields[1].is_valid_int() and fields[2].is_valid_int():
			var line := fields[1].to_int()
			if line >= 0 and line < LINES.size():
				var pool: Array = LINES[line]
				return STREET[pool[posmod(loc.hash(),pool.size())]]
	return STREET.get(Trail.BINS.get(loc,""),[])

static func kind(loc: String) -> String:
	var entry := _entry(loc)
	return ROOMS.get(loc,"crate") if entry.is_empty() else entry[0]

static func tint(loc: String) -> Color:
	if loc.begins_with("waybox_"):
		var shades := TINTS.keys()
		return TINTS[shades[posmod((loc + "/paint").hash(),shades.size())]]
	var entry := _entry(loc)
	return Color.WHITE if entry.is_empty() else TINTS[entry[2]]

static func style(loc: String) -> String:
	var entry := _entry(loc)
	return ROOM_STYLES.get(loc,"") if entry.is_empty() else entry[1]

static func label(loc: String) -> String:
	if loc==Trail.LAUNDRY_BOX: return "旧料自取盒"
	if ROOMS.has(loc): return Night.INDEX.rooms.get(loc,OLD_NAMES.get(loc,""))
	if kind(loc)=="salvage": return Salvage.PARTS[style(loc)].name
	return LOCAL_NAMES.get(style(loc),LABELS[kind(loc)])

## 街景绘制和鼠标命中都从脚点向上量，柜门上沿也能点到。
static func bounds(loc: String, foot: Vector2) -> Rect2:
	var variant := style(loc)
	if kind(loc)=="salvage": return Salvage.bounds(variant,foot)
	var size: Vector2 = SHAPES.get(variant,SIZE[kind(loc)])
	size.y += LIFT.get(variant,0)
	return Rect2(foot - Vector2(size.x * .5, size.y), size)
