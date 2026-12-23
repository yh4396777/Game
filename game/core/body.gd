extends RefCounted
## 今天吃饱、喝足就能恢复步速。前几天落下的亏空，每天各自最多补回半天。
const FOOD := 100.0
const WATER := 1500.0
const RECOVERY := .5
const Goods=preload("res://pack/consumables.gd")
var food := 0.0
var water := 0.0
var hunger := 0.0
var thirst := 0.0
var illness := 0
var stamina := 100.0
var injury := 0
var last_sleep := 0
var spoken := {}

func consume(nutrition:float, hydration:float, severity:int=0) -> void:
	var ate:=food>=FOOD
	var drank:=water>=WATER
	food=minf(FOOD,food+maxf(0,nutrition))
	water=minf(WATER,water+maxf(0,hydration))
	if FOOD-food<1e-9:
		food=FOOD
		if not ate: hunger=maxf(0.,hunger-FOOD*RECOVERY)
	if WATER-water<1e-9:
		water=WATER
		if not drank: thirst=maxf(0.,thirst-WATER*RECOVERY)
	illness=maxi(illness,clampi(severity,0,2))

func forecast() -> Dictionary:
	var h:=hunger+(FOOD-food)
	var t:=thirst+(WATER-water)
	var causes:=[]
	if h>=4*FOOD: causes.append("长期饥饿")
	if t>=4*WATER: causes.append("长期缺水")
	return {"hunger":h,"thirst":t,"causes":causes}

func hungry()->bool:
	return hunger>0 and food<FOOD

func thirsty()->bool:
	return thirst>0 and water<WATER

func daily_need()->String:
	var missing:=[]
	if food<FOOD: missing.append("饱腹 %d"%ceili(FOOD-food))
	if water<WATER: missing.append("饮水 %d mL"%ceili(WATER-water))
	return "还缺"+"、".join(missing) if missing else "今天已吃饱喝足"

func status(preview:=false) -> String:
	var need:=forecast() if preview else {}
	var words:=[]
	if (need.hunger>0 if preview else hungry()): words.append("饥饿")
	if (need.thirst>0 if preview else thirsty()): words.append("口渴")
	return "  ".join(words)

func pace() -> float:
	var count:=int(hungry() and hunger>=3*FOOD)+int(thirsty() and thirst>=2*WATER)
	return [1.0,0.8,0.6][count]

const ILLNESS_LINES:=["","这水可真有个性。","操，肚子里开工厂了。"]

func illness_remark(date:int) -> String:
	if illness==0: return ""
	var key:="severe" if illness==2 else "mild"
	if spoken.get(key,0)==date: return ""
	spoken[key]=date
	return ILLNESS_LINES[illness]

func remark(date:int,s=null) -> String:
	var lines:={}
	var critical:bool=thirsty() and forecast().thirst>=4*WATER
	var starving:bool=hungry() and forecast().hunger>=4*FOOD
	if thirsty() and spoken.get("thirst",0)!=date:
		lines.thirst="再找不到水，明天这家店就该换老板了。" if critical else "嗓子干得跟那帮企业狗的良心一样。"
	if hungry() and spoken.get("hunger",0)!=date:
		var flags:Dictionary=s.market.flags if s!=null else {}
		lines.hunger="少吃一顿，省笔钱。"
		if starving:
			lines.hunger="再省这顿饭，明早就别指望起床了。"
		elif flags.get("sold_last_can",-1)==date-1:
			lines.hunger="昨天那个买走罐头的混蛋，现在应该吃得挺香吧。"
		elif flags.get("sold_last_food",-1)==date-1 and not has_food(s.inv):
			lines.hunger="操，我居然把自己店里的吃的全卖了。"
	var sickness:=illness_remark(date)
	# 同时出现的状态只说一句，不把没选中的话留到下一帧。
	for key in lines: spoken[key]=date
	if critical and lines.has("thirst"): return lines.thirst
	if starving and lines.has("hunger"): return lines.hunger
	if sickness!="": return sickness
	if lines.is_empty(): return ""
	if lines.size()==1 or s==null: return lines.values().front()
	return lines.values()[posmod(hash([s.draw_seed,date]),lines.size())]

func has_food(inv) -> bool:
	return inv.owned().any(func(i):return Goods.FOOD.has(i.kind) and Goods.factor(i)>0)

func sleep(date:int) -> bool:
	var next:=forecast()
	if date<=last_sleep or not next.causes.is_empty(): return false
	last_sleep=date
	hunger=next.hunger
	thirst=next.thirst
	food=0
	water=0
	stamina+=(100.0-stamina)*[1.0,0.5,0.0][illness]
	illness=maxi(0,illness-1)
	injury=maxi(0,injury-1)
	return true

func dump() -> Dictionary:
	return {"food":food,"water":water,"hunger":hunger,"thirst":thirst,"illness":illness,
		"stamina":stamina,"injury":injury,"last_sleep":last_sleep,"spoken":spoken.duplicate()}

func restore(data:Dictionary,date:int) -> bool:
	var limits:={"food":FOOD,"water":WATER,"hunger":4*FOOD,"thirst":4*WATER,
		"illness":2,"stamina":100,"injury":100,"last_sleep":date-1}
	if not data.get("spoken") is Dictionary: return false
	var reminders:={}
	for key in data.spoken:
		var when=data.spoken[key]
		if key not in ["hunger","thirst","mild","severe"]: return false
		if not (when is int or when is float) or not is_finite(when) or when<1 or when>date or when!=int(when): return false
		reminders[key]=int(when)
	for key in limits:
		var n=data.get(key)
		if not (n is int or n is float) or not is_finite(n) or n<0 or n>limits[key]: return false
		if key in ["illness","injury","last_sleep"] and n!=int(n): return false
		set(key,n)
	spoken=reminders
	# 今天刚吃饱或喝足时，本日那一次恢复已经入账，读档不再重复抵扣。
	return hunger<(4.-(RECOVERY if food>=FOOD else 0.))*FOOD and thirst<(4.-(RECOVERY if water>=WATER else 0.))*WATER
