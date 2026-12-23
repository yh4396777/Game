extends RefCounted
## 统一世界取色。运行时只在切换地段时合并覆盖，原始贴图、存档和界面均不变。
const Content = preload("res://core/content.gd")
const Layout = preload("res://raid/trail_layout.gd")
const Roads = preload("res://raid/avenues.gd")
const COLORS := ["ambient","lamp","floor"]
const NUMBERS := ["light","saturation","exposure"]
static var _table := {}
static var _cache := {}

static func pick(s) -> Dictionary:
	if _table.is_empty(): _table=Content.table("scene_light")
	var area:String=s.harbor.area if s.away() else "shop"
	var key:="area/"+area
	var profile:String="shop" if area=="shop" else _table.areas.get(area,"interior")
	if area=="street" and s.harbor.roaming:
		var t=s.harbor.trail
		if t.road.is_empty():
			key="trail/"+t.at
			profile=Layout.sections[t.at].scene
		else:
			key="road/%d/%d"%[t.road.line,floori(t.road.index/float(Roads.SPAN))]
			profile=_table.roads[t.road.line]
	if not _cache.has(key):
		var row:Dictionary=_table.profiles[profile].duplicate()
		row.merge(_table.overrides.get(key,{}),true)
		for field in COLORS: row[field]=Color(row[field])
		row.id=key
		row.make_read_only()
		_cache[key]=row
	return _cache[key]

static func validate(data:Dictionary, sections:Dictionary, places:Dictionary) -> String:
	for field in ["profiles","areas","overrides"]:
		if not data.get(field) is Dictionary: return "scene_light 缺少 "+field
	if not data.get("roads") is Array or data.roads.size()!=Roads.LINKS.size(): return "长街配色数量错误"
	var keys:=["area/shop"]
	var types:=["shop","interior"]
	for key in places: keys.append("area/"+key)
	for area in data.areas:
		if not places.has(area): return "无此建筑 "+area
		types.append(data.areas[area])
	for section in sections:
		keys.append("trail/"+section)
		types.append(sections[section].get("scene",""))
	for line in data.roads.size():
		types.append(data.roads[line])
		for stop in range(0,Roads.COUNT,Roads.SPAN): keys.append("road/%d/%d"%[line,stop/Roads.SPAN])
	for type in types:
		if not data.profiles.has(type): return "缺少配色 "+str(type)
	for group in ["profiles","overrides"]:
		for id in data[group]:
			if group=="overrides" and id not in keys: return "无此场景 "+id
			var row=data[group][id]
			if not row is Dictionary: return "配色格式错误 "+id
			if group=="profiles" and row.size()!=COLORS.size()+NUMBERS.size(): return "配色字段不齐 "+id
			for field in row:
				var value=row[field]
				if field in COLORS:
					if not value is String or value.length()!=6 or not value.is_valid_html_color(): return "色值错误 "+id+"/"+field
				elif field in NUMBERS:
					if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or value<.5 or value>1.4: return "光照数值越界 "+id+"/"+field
				else: return "未知配色字段 "+field
	return ""
