extends RefCounted
## 回放固定输入只供六种配片的差异性回归。实际游戏由夜探遭遇给出动作。
const Beat=preload("res://raid/record_beats.gd")
const CASES:=[["hit","hit","hit","hit"],["reply","carry","hit","hit","interrupt","carry"]]

static func replay(pair:Array,room:bool,scene:int)->Array:
	var beat:=Beat.new()
	beat.begin(pair,room,4 if scene==0 else 6)
	var rows:=[]
	for act in CASES[scene]:
		if beat.marks<=0: break
		rows.append([beat.apply(act),beat.points])
	return rows
