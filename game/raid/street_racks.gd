extends RefCounted
## 库存和场景只共享货位的物理类型。该表不加载动作、交易或界面脚本。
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
