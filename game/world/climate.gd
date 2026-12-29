extends RefCounted
## 海雾、降雨与地面水膜共用游戏时间。天气取自存档种子，不消耗货物和顾客的随机序列。
## 室外温表仍以经营规则为准。四个各 14 天的季节只影响景物和人物受光。

static func hour_for(s) -> float:
	var h := float(s.day.hour)
	if s.away() and not s.run.untimed: h = lerpf(h,22.,clampf(1.-s.run.remaining/480.,0.,1.))
	return h

static func noise(t: float, key: int) -> float:
	var n := floorf(t)
	var a := fposmod(sin((n+key)*12.9898)*43758.5453,1.)
	var b := fposmod(sin((n+1.+key)*12.9898)*43758.5453,1.)
	return lerpf(a,b,smoothstep(0.,1.,t-n))

static func rain(t: float, seed: int) -> float:
	var coast := noise(t/8.3,seed)
	var shower := noise(t/2.7,seed+41)
	var water := smoothstep(.27,.84,coast*.66+shower*.34)
	# 第十六、十七日断供风暴。雨带在船期改变前已逼近，离港后才完全退去。
	var surge := smoothstep(15.*24.-6.,15.*24.+4.,t)*(1.-smoothstep(17.*24.,17.*24.+6.,t))
	return maxf(water,surge*(.83+.17*shower))

# 预报由日期和城市种子唯一决定。景深、屋顶和手记不再各算一种天气。
static func forecast(date:int,seed:int) -> String:
	# 七点那拨工人刚在铺檐下拧过外套。首日窗外和片中是同一场雨。
	if date in [1,9,10,11]: return "雨天"
	if date in [16,17]: return "暴雨"
	match date%14:
		7: return "寒潮"
		9: return "酸雨"
		12: return "高温"
	if date%5==0: return "浓雾"
	var noon:=rain((date-1)*24.+12.,seed)
	return "暴雨" if noon>.72 else ("雨天" if noon>.28 else "晴天")

static func precipitation(t:float,seed:int,modern:bool) -> float:
	var shower:=rain(t,seed)
	if not modern: return shower
	match forecast(maxi(1,1+floori(t/24.)),seed):
		"暴雨": return .78+.22*shower
		"雨天": return .26+.40*shower
		"酸雨": return .18+.25*shower
	return 0.

static func sample(s, hour: float) -> Dictionary:
	var seed: int = posmod(s.draw_seed,65521)
	var t: float = (s.day.day-1)*24.+hour
	var sun := smoothstep(6.,12.,hour)*(1.-smoothstep(14.,20.,hour))
	var warmth := sin(TAU*(t/24.-13.)/56.)
	var temperature: float = s.day.outside+5.*warmth+sun*4.-smoothstep(16.,22.,hour)*1.7
	var cold := 1.-smoothstep(0.,17.,temperature)
	var air := noise(t/10.3,seed+509)*2.-1.
	var rainfall := precipitation(t,seed,s.flow.modern)
	# 取过去九小时的雨史，晴朗、温暖、有风时干得快。跨地图或读档仍能恢复雨后的水膜。
	var drying := .10+.19*sun+.11*absf(air)+.14*(1.-cold)
	var surface := 0.
	for i in 10:
		var past := rainfall if i==0 else precipitation(t-i,seed,s.flow.modern)
		surface = maxf(surface,sqrt(past)*exp(-drying*i))
	var mist := noise(t/5.9,seed+827)
	var humidity := clampf(.20+.24*surface+.27*rainfall+.24*mist+.13*cold-.10*sun,0.,1.)
	var bank := smoothstep(.35,.93,humidity)*(.57+.43*cold)*(1.-.48*absf(air))
	if s.flow.modern and forecast(s.day.day,seed)=="浓雾": bank=maxf(bank,.82+.18*mist)
	var clarity := clampf(1.-.54*bank-.23*rainfall-.13*mist,.2,1.)
	return {"temperature":temperature,"rain":rainfall,"humidity":humidity,
		"wetness":surface,"visibility":clarity,"wind":air*.26}

# 以脚点向上逆风追到屋檐。阵风只会吹进边缘，完整屋顶内部不下雨。
static func exposure(area: String,p: Vector2,wind: float) -> float:
	if area=="pier":
		if p.y<385. or p.y>647.: return 1.
		return smoothstep(969.,1004.,p.x-(p.y-385.)*wind)
	if area=="street":
		if p.y<460. or p.y>648.: return 1.
		var x := p.x-(p.y-460.)*wind
		# 透空栈桥下有缝隙，靠近三扇门的实心雨棚遮得更严。
		var gap := minf(absf(x-362.),minf(absf(x-780.),absf(x-1400.)))
		var canopy:=smoothstep(47.,99.,gap)*(.37+.34*smoothstep(0.,1.,sin(x*.066)))
		return lerpf(1.,canopy,smoothstep(178.,208.,x)*(1.-smoothstep(1536.,1566.,x)))
	if p.x<211. or p.y<157.: return 1.
	if p.x<=1315.: return 0.
	if area=="shop" and p.y>=405.:
		return smoothstep(1540.,1578.,p.x-(p.y-405.)*wind)
	return 1.
