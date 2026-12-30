extends SceneTree
## 用真实格位、旋转与重量枚举旧挎包的摆法，不向磁盘写存档。
const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const Chords = preload("res://pack/chords.gd")
var failed := 0
var layouts := 0
var sounded := 0

func _initialize() -> void:
	_check(_contacts(),"接触测试须跑完")
	_check(_retune(),"吸振测试须跑完")
	_check(_search(),"枚举须跑完")
	print("PACK CHORDS  layouts=",layouts,"  sounded=",sounded,"  failures=",failed)
	quit(int(failed>0))

func _check(ok:bool, description:String) -> void:
	if ok: return
	failed+=1
	if failed<=10: push_error(description)

func _contacts() -> bool:
	var inv := Inventory.new()
	_check(inv.starter_bag()=="" and inv.dimensions("bag")==Vector2i(5,4),"初始挎包")
	var ship := inv.add("sailboat","bag",60,"试摆")
	var cup := inv.add("cup","bag",60,"试摆")
	_check(inv.move(cup,"bag",2,1)=="" and Chords.strike(inv).is_empty(),"帆船右下空角不能撞杯")
	var original:=inv.dump().duplicate(true)
	var proposal:=Chords.trial(inv,ship,Vector2i.ZERO,4)
	_check(not proposal.is_empty() and proposal.pair.get("notes")=="wm","镜像试摆时船尾已经贴到杯")
	_check(Chords.trial(inv,ship,Vector2i.ZERO,0).pair.is_empty(),"不翻转时空角仍不发声")
	_check(Chords.trial(inv,ship,Vector2i(2,1),4).is_empty() and Chords.trial(inv,cup,Vector2i(-1,0),0).is_empty(),"压住别件或超出包边都不预报")
	_check(inv.dump()==original and Chords.strike(inv).is_empty(),"试放与离开都不动库存")
	_check(inv.move(ship,"bag",0,0,4)=="","左右翻转帆船")
	var seam := Chords.strike(inv)
	_check(seam==proposal.pair,"松手后的实际碰撞和镜像试摆一致")
	_check(seam.notes=="wm" and seam.edge==Vector2i(1,1),"镜像后船尾碰杯")
	_check(inv.hold(cup)=="" and Chords.strike(inv).is_empty(),"拿在手里就不会碰响")
	_check(Chords.trial(inv,cup,Vector2i(2,1),0).is_empty() and Chords.trial(inv,ship,Vector2i.ZERO,4).pair.is_empty(),"手持物不能试摆，也不作为别件的碰撞体")
	_check(inv.hold(cup)=="","杯子放回")
	var copy := Inventory.new()
	_check(copy.restore(JSON.parse_string(JSON.stringify(inv.dump()))) and Chords.strike(copy)==seam,"镜像格位读档")
	inv.remove(ship)
	var water := inv.add("water_large","fridge",50,"公寓冰箱")
	_check(inv.move(water,"bag",0,1,1)=="","水瓶横放")
	var before := inv.dump()
	var contact := Chords.strike(inv)
	_check(contact.notes=="gm" and is_equal_approx(contact.power,1550.*250./1800.),"水瓶与杯的单边冲击")
	_check(Chords.strike(inv,-1).notes=="mg" and inv.dump()==before,"转身倒序，库存与退货位不变")
	var cloth := inv.add("cloth","bag",50,"衣柜")
	_check(Chords.trial(inv,cloth,Vector2i(1,2),0).pair.is_empty(),"垫料试放时先看到消音")
	_check(inv.move(cloth,"bag",1,2)=="" and Chords.strike(inv).is_empty(),"下方垫布")
	_check(Chords.trial(inv,cloth,Vector2i(3,2),0,-1).pair.notes=="mg","移走垫料后按人物朝向预报")
	_check(inv.move(cloth,"bag",3,2)=="" and Chords.strike(inv)==contact,"对角的布不吸振")
	_check(inv.move(water,"bag",0,2,1)=="" and inv.move(cup,"bag",2,2)=="","两件一起下移")
	_check(inv.move(cloth,"bag",1,0,2)=="" and Chords.strike(inv).is_empty(),"上方贴布")
	inv.remove(cloth)
	inv.finish_run(false)
	_check(Chords.strike(inv).is_empty() and inv.items[water].loc=="fridge","归还后无残响")
	# 故意先放右边的瓶子。重量相同、接触边相同，不能按发号先后选音。
	var right := inv.add("water_large","bag",50,"试摆")
	_check(inv.move(right,"bag",3,2)=="","右瓶")
	var left := inv.add("water_large","bag",50,"试摆")
	_check(inv.move(left,"bag",1,2)=="" and Chords.strike(inv).left==left,"等强度按格位裁决")
	_check(inv.move(cup,"bag",4,0)=="" and inv.move(right,"bag",2,2)=="","瓶身贴齐")
	_check(is_equal_approx(Chords.strike(inv).power,775.*sqrt(2.)),"两条接边共同传振")
	inv.items[left].ml=700
	_check(is_equal_approx(Chords.strike(inv).power,750.*1550./2300.*sqrt(2.)),"余量改变撞击重量，不改变接边")
	return true

func _retune() -> bool:
	# 只挪一只手套，同样四件货可换出两对主音，且较重的接缝未完全消音。
	var inv := Inventory.new()
	_check(inv.starter_bag()=="","试音用旧挎包")
	var board := inv.add("wood","bag",60,"试摆")
	_check(inv.move(board,"bag",2,0,1)=="","木板竖在中间")
	var water := inv.add("water_large","bag",60,"试摆")
	_check(inv.move(water,"bag",1,1)=="","水瓶靠左")
	var cup := inv.add("cup","bag",60,"试摆")
	_check(inv.move(cup,"bag",3,1)=="","杯子靠右")
	var glove := inv.add("gloves","bag",60,"试摆")
	var bare := Chords.strike(inv)
	_check(bare.notes=="gw","双边贴合的水瓶声更响")
	_check(inv.move(glove,"bag",0,1)=="" and Chords.strike(inv).notes=="wm","手套贴瓶，木板碰杯声胜出")
	_check(inv.hold(cup)=="" and Chords.strike(inv).notes=="gw","拿起杯子仍能听到余下的一对")
	_check(is_equal_approx(Chords.strike(inv).power,bare.power*.12),"单侧吸振")
	return true

func _poses(inv:Inventory, kind:String) -> Array[Vector3i]:
	var shape:String = inv.info(kind).shape
	var result:Array[Vector3i] = []
	var seen := {}
	for turn in 8:
		var cells := Grid.cells(shape,turn)
		cells.sort()
		if seen.has(cells): continue
		seen[cells]=true
		var last := inv.dimensions("bag")-Grid.bounds(shape,turn)
		for y in last.y+1:
			for x in last.x+1: result.append(Vector3i(x,y,turn))
	return result

func _search() -> bool:
	# 每种材质取两件常见替代品。所有位置都经 move 判定，旋转、镜像同形只计一次。
	var kinds := {"cup":"m","screw":"m","water_large":"g","lens":"g","wood":"w","plank":"w"}
	var inv := Inventory.new()
	_check(inv.starter_bag()=="","装上旧挎包")
	for a:String in kinds:
		for b:String in kinds:
			if a>=b or kinds[a]==kinds[b]: continue
			var first := inv.add(a,"kitchen",60,"试摆")
			var second := inv.add(b,"kitchen",60,"试摆")
			var options := _poses(inv,b)
			var valid := 0
			var hits := 0
			for p in _poses(inv,a):
				_check(inv.move(first,"bag",p.x,p.y,p.z)=="","移动第一件")
				for q in options:
					if inv.move(second,"bag",q.x,q.y,q.z)!="": continue
					valid+=1
					var result := Chords.strike(inv)
					if result.is_empty(): continue
					hits+=1
					var cells := inv.occupied("bag")
					_check(cells[result.edge]==result.left and cells[result.edge+Vector2i.RIGHT]==result.right,"接触格与实物一致")
					var notes:String = kinds[inv.items[result.left].kind]+kinds[inv.items[result.right].kind]
					_check(result.notes==notes and Chords.strike(inv,-1).notes==notes.reverse(),"两种朝向")
				_check(inv.move(second,"kitchen")=="","暂放第二件")
			layouts+=valid
			sounded+=hits
			_check(hits>0 and hits<valid,"可摆出响与不响的方案 "+a+" "+b)
			print(a," + ",b,"  ",inv.grams_of(inv.items[first])+inv.grams_of(inv.items[second])," g  ",
				Grid.cells(inv.info(a).shape).size()+Grid.cells(inv.info(b).shape).size()," 格  ",hits,"/",valid)
			inv.remove(first)
			inv.remove(second)
	# 独立按两矩形横向相邻、纵向区间相交计数。含左右反放，不重复计算转身。
	_check(layouts==5240 and sounded==748,"12 对货物的可行布局与横向接缝总数")
	return true
