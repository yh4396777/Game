extends SceneTree
## 只在空工程运行。检查独立资源包与 Windows 嵌入包，不能从工作目录补齐缺件。

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0]):
		printerr("无法读取已导出的游戏包。")
		quit(1)
		return
	if DirAccess.dir_exists_absolute("res://tests") or ResourceLoader.exists("res://tests/record_replay.gd"):
		printerr("游戏包中混入测试文件。")
		quit(1)
		return
	for path in ["res://main.tscn", "res://main.gd", "res://ui/record_desk.gd",
			"res://ui/record_quay.gd", "res://raid/record_beats.gd", "res://art/seat_b.wav"]:
		if not ResourceLoader.exists(path):
			printerr("游戏包缺少资源 ", path)
			quit(1)
			return
	print("FOG_RELEASE_CONTENT_OK")
	quit(0)
