extends RefCounted
## 柜面按实物最长边摆放。数值是画面用的厘米估计，和背包格、重量、售价无关。
const Icons=preload("res://ui/icons.gd")
const Studies=preload("res://ui/workbench_studies.gd")
const Charcoal=preload("res://ui/charcoal.gd")
# 柜面高约一米，距镜头约 1.85 米。机身宽约 46 厘米，桌铃底座约 19 厘米。
const PX_CM:=6.85
const CM:={
	"water_small":16,"water":21,"water_large":31,"distilled":21,"rainwater":21,"raw":24,
	"empty_bottle":21,"empty_tall":31,"empty_jug":24,"empty_can":12,"empty_beef":11,
	"bottle":26,"beer":24,"spirits":28,"wine":30,"juice":17,"milk":17,"soda":12,"nutrition":19,
	"apple":8,"bread":21,"cracker":13,"grape":16,"vegetable":17,"meat":19,"fish":27,"soup":12,
	"dinner":22,"meal":16,"paste":15,"beef":11,"grain":23,"leaf":17,"coffee":13,"cup":12,
	"cigar":14,"tobacco":13,"synthetic":17,"packaging":20,"grain_seed":10,"grape_seed":10,"leaf_seed":10,
	"tester_basic":12,"tester":17,"tester_pro":21,"test_cell":5,"cell":6,"lens":6,"spring":8,"bulb":10,
	"wire":13,"cord":16,"screw":7,"wax":11,"seal":8,"filter":18,"spare_filter":12,"lockpick":14,
	"cloth":22,"tin":15,"kit":25,"patch":10,"electronic":17,"chem":8,"medicine":11,
	"industrial_part":23,"insulation":21,"sealed_container":19,"fitting":11,"pipe":24,"coil":13,
	"plank":66,"wood":78,"metal":45,"crate":40,"raincoat":38,"boots":31,"cap":23,"gloves":23,
	"umbrella":76,"satchel":34,"travel_set":35,"oilskin":26,"soap":9,"shades":15,
	"fire_axe":43,"slug_pistol":25,"pellet":3,"flashlight":19,"flask":19,"lantern":26,"lamp":24,
	"receiver":23,"echo":20,"turntable":40,"desk_fan":39,"port_box":26,"port_tone":12,"scrap_radio":25,
	"clock":24,"chime":28,"musicbox":17,"sailboat":26,"glass_ship":29,"bird_neon":30,
	"ledger":25,"clue":21,"brass":7,"relic":8,"design":30,"card":9,"document":29,"old_map":30,"lab_record":25,
	"watch":14,"compass":10,"craft":25,"custom":18,"star_tide":24,"star_legacy":24,"star_night":26,
	"archive_reel":17,"peach":11,"lullaby":10,
	"disc_night":30,"disc_boat":30,"disc_seat":30,"open_plate":21,"old_lcd":10,"dock_badge":8,
	"pocket_radio":14,"memory_ring":2.4,"company_pin":4,"energy":5,"tide_chronometer":31,
	"pilot_lantern":34,"harbor_compass":19,
	"dynamo":30,"field_dynamo":30,"pocket_watch":7,"plate_camera":18,"lamp_oil":30,"old_print":15
}

# 板在习作中斜放，两端分落在对角。回灌后按容器保持外形。
const PLANK:=Rect2(639,34,292,277)
static func _model(kind:String)->String:
	var shell:=kind.get_slice("@",1)
	if shell in ["empty_bottle","empty_tall","empty_jug","bottle","flask"]: return shell
	return kind.get_slice("@",0)

static func size_for(kind:String)->Vector2:
	var key:=_model(kind)
	var side:float=CM.get(key,15)*PX_CM
	if key=="plank": return PLANK.size.normalized()*side
	if key in ["raw","empty_jug"]: return Vector2.ONE*side
	if key in ["water_small","water_large","distilled","rainwater"]: key="water"
	if key=="empty_tall": key="empty_bottle"
	if key=="umbrella": return Vector2(side,side*.204)
	for sheet:Dictionary in [Studies.CROPS,Charcoal.CROPS,Charcoal.POCKET_CROPS,Icons.FOOD_ICONS,Icons.SUNDRIES,Icons.CARRIED,Icons.CROPS]:
		if sheet.has(key):
			var size:Vector2=sheet[key].size
			return size*(side/maxf(size.x,size.y))
	return Vector2.ONE*side

# 从最近摆下的货开始。摆不下的仍在左侧清单计件，不让原来的物件越摆越小。
static func place(items:Array,wood:Rect2)->Array[Rect2]:
	var boxes:Array[Rect2]=[]
	var used:=0.
	for i in range(items.size()-1,-1,-1):
		var size:=size_for(items[i].kind)
		var gap:=13. if used>0 else 0.
		if used+gap+size.x>wood.size.x: break
		used+=gap+size.x
		boxes.push_front(Rect2(wood.end-Vector2(used,size.y),size))
	for i in boxes.size(): boxes[i].position.x-=(wood.size.x-used)*.5
	return boxes

static func draw(c:CanvasItem,kind:String,box:Rect2)->void:
	if Charcoal.Indigo.CUTS.has(kind):
		Charcoal.Indigo.draw(c,kind,box,Color.WHITE,false,0,true)
		return
	kind=_model(kind)
	if kind=="empty_tall": kind="empty_bottle"
	if kind=="plank":
		c.draw_texture_rect_region(preload("res://art/sort_parts.png"),box,PLANK,Color("f5e6d0"))
	elif kind in ["raw","empty_jug"]:
		Icons.draw_jug(c,box,Color.WHITE,false,0)
	elif Studies.CROPS.has(kind):
		Studies.draw(c,kind,box,Color("f5e6d0"))
	elif Charcoal.CROPS.has(kind) or Charcoal.POCKET_CROPS.has(kind):
		Charcoal.item(c,kind,box,Color("f5e6d0"))
	else:
		Icons.draw_item(c,kind,box,Color.WHITE,false,0,true)
