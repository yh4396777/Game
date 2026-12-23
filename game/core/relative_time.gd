extends RefCounted
## 玩家在做安排时看还需等多久。原始日期只用于存档、跨日结算和有日期的历史记录。
static func when(date:int,today:int)->String:
	match date-today:
		0: return "今天"
		1: return "明天"
		-1: return "昨天"
		_: return "%d 天后"%(date-today) if date>today else "%d 天前"%(today-date)
