extends SceneTree
## Godot --headless --path game --script res://tests/climate.gd
## 去掉 --headless 可在 build/city-qa 拍摄晴雨、檐下与跨时段对比。只运行内存沙盒。
const Main = preload("res://main.gd")
const Climate = preload("res://world/climate.gd")
var game
var passed := 0
var failed := 0
var directory := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool,label: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(label)

func _frame(name_id: String) -> void:
	if DisplayServer.get_name()=="headless": return
	game.hud.refresh(false,"")
	await create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(picture.save_png(directory.path_join(name_id+".png"))==OK,name_id)

func _model(s) -> void:
	var wet_after_rain := false
	var coldest := 99.
	var hottest := -99.
	var strongest := 0.
	var clearest := 0.
	var thickest := 1.
	for day in range(1,57):
		s.day.day=day
		for hour in [7.,12.,18.,21.75]:
			var sample := Climate.sample(s,hour)
			if sample.rain<.02 and sample.wetness>.30: wet_after_rain=true
			coldest=minf(coldest,sample.temperature)
			hottest=maxf(hottest,sample.temperature)
			strongest=maxf(strongest,sample.rain)
			clearest=maxf(clearest,sample.visibility)
			thickest=minf(thickest,sample.visibility)
			_check(sample==Climate.sample(s,hour),"同日同时气候可复现")
			for key in ["humidity","wetness","rain","visibility"]:
				_check(sample[key]>=0. and sample[key]<=1.,"气候取值 "+key)
			if day in [16,17]: _check(sample.rain>.8,"断供风暴")
	_check(wet_after_rain,"雨停以后地面仍湿")
	_check(coldest+12.<hottest,"季节与昼夜温差")
	_check(strongest>.99 and clearest-thickest>.35,"雨量和能见度变化")
	_check(s.day.outside==10 and s.day.temperature==14,"不改经营温表")
	_check(Climate.exposure("pier",Vector2(580,615),.2)==0.,"候船室遮雨")
	_check(Climate.exposure("pier",Vector2(990,615),.25)<Climate.exposure("pier",Vector2(990,615),-.25),"侧风卷过屋檐")
	_check(Climate.exposure("street",Vector2(780,615),.2)==0.,"栈桥雨棚")
	_check(Climate.exposure("street",Vector2(780,455),.2)==1.,"上层露天")
	_check(Climate.exposure("shop",Vector2(1425,615),-.3)==0.,"后院顶棚")
	_check(Climate.exposure("shop",Vector2(835,465),.1)==0.,"室内挡雨")
	_check(Climate.exposure("apartment",Vector2(1380,615),.1)==1.,"公寓后巷无遮蔽")

func _sequence(s,w) -> void:
	var air = w.weather
	air.set_process(false)
	s.day.day = 2
	s.day.hour = 12
	s.feet=Vector2(1325,615)
	s.level=1
	game._sync(true)
	w.markers=false
	w.update_view(.9,true)
	await _frame("yard-noon")
	s.day.hour=18
	w.refresh()
	air._process(.19)
	_check(air.hour>12 and air.hour<18,"跳时后光照渐变")
	air._process(5.)
	_check(absf(air.hour-18)<.02,"跳时结束")
	_check(s.enter("street")=="","从港湾街出发")
	for day in [2,16]:
		s.day.day=day
		s.day.scarce=day==16
		s.feet=Vector2(740,465)
		s.level=2
		s.run.remaining=480.
		game._sync(true)
		air._process(.05)
		w.update_view(.93,true)
		w.update_view(.6,true)
		_check(air.intensity<.1 if day==2 else air.intensity>.6,"街口晴雨差异")
		await _frame("street-clear" if day==2 else "street-storm")
		s.feet=Vector2(740,615)
		s.level=1
		game._sync(true)
		w.update_view(.93,true)
		w.update_view(.6,true)
		await _frame("road-clear" if day==2 else "road-storm")
		var film: float = air.wetness
		var intensity: float = air.intensity
		var wind: float = air.wind
		s.feet=Vector2(s.harbor.LANDING,465)
		s.level=2
		s.harbor.cross(s,"boat")
		game._sync(true)
		_check(s.harbor.area=="pier" and air.wind==wind and air.wetness==film and air.intensity==intensity,"换区延续天气")
		_check(air.rain_at(Vector2(571,615))==0.,"檐下无雨")
		if day==16: _check(air.rain_at(Vector2(1210,615))>.35,"登船板有雨")
		s.feet=Vector2(952,615)
		game._sync(true)
		w.update_view(.93,true)
		await _frame("pier-clear" if day==2 else "pier-storm")
		var prior: float = air.wind
		s.run.remaining=120.
		air._process(6.)
		w.update_view(.34,true)
		_check(absf(air.hour-21.)<.03 and not is_equal_approx(air.wind,prior),"连续时钟与风向")
		if day==16: await _frame("pier-late")
		s.feet=Vector2(s.harbor.BACK_DOORS.pier,615)
		s.harbor.cross(s,"to_street")
		_check(s.harbor.area=="street" and s.run.remaining==120.,"天气不消耗时间")
	s.finish(true)
	s.feet=Vector2(1300,615)
	game._sync(true)
	air._process(4.)
	w.update_view(.9,true)
	await _frame("yard-storm")

func _run() -> void:
	directory=ProjectSettings.globalize_path("res://../build/city-qa/").simplify_path()
	DirAccess.make_dir_recursive_absolute(directory)
	game = Main.new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	_model(game.s)
	await _sequence(game.s,game.world)
	_check(game.s.harbor.area=="street" and not game.s.away(),"走完测试流程")
	game.queue_free()
	await create_timer(.3).timeout
	print("Climate: %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)
