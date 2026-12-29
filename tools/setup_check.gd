extends SceneTree
## Checks the player's own colours and tuning (BikeSetup), and says what each dial is worth, so that none is simply faster.
## godot --headless --path . -s tools/setup_check.gd [-- --laps --class=0 --route=0]
## The first table is the racing speeds' lap at two places to either side of each dial on every route. --laps also has the automatic rider ride a lap
## of a route with each, which takes a few minutes. The player's own settings are left alone.

const STR_TEST: String = "user://setup_check.cfg"

var _intBad: int = 0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[setup_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	var intClass: int = 0
	var intRoute: int = 0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--class="):
			intClass = int(strArg.trim_prefix("--class="))
		elif strArg.begins_with("--route="):
			intRoute = int(strArg.trim_prefix("--route="))
	_check_kept()
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	_check_bike(nodMain)
	_check_worth(nodMain, intClass)
	if OS.get_cmdline_user_args().has("--laps"):
		await _ride_laps(nodMain, intClass, intRoute)
	nodMain.free()
	print("[setup_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


## In the settings file and out of it again, and nonsense.
func _check_kept() -> void:
	var arrOwn: Array[Color] = [Color.html("112233"), Color.html("ff8800"), Color.html("ffffff"), Color.html("000000")]
	BikeSetup.dicPaint[3] = arrOwn
	BikeSetup.set_dial(3, 0, -0.6)
	BikeSetup.set_dial(3, 2, 1.0)
	BikeSetup.set_dial(1, 1, 0.4)
	BikeSetup.set_dial(1, 1, 0.0)
	var cfgFile: ConfigFile = ConfigFile.new()
	BikeSetup.store(cfgFile)
	cfgFile.save(STR_TEST)
	cfgFile = ConfigFile.new()
	cfgFile.load(STR_TEST)
	BikeSetup.load_from(cfgFile)
	_expect(BikeSetup.paint(3) == arrOwn and BikeSetup.dicPaint.size() == 1 and is_equal_approx(BikeSetup.dial(3, 0), -0.6) and BikeSetup.dial(3, 1) == 0.0 and BikeSetup.dial(3, 2) == 1.0 and BikeSetup.dicDials.size() == 1, "colours and tuning of one class are saved and loaded, and the others stay as they come")
	cfgFile.set_value("bike_colours", "sportbike", ["112233", "nonsense", "ffffff", 3])
	cfgFile.set_value("bike_tuning", "sportbike", [900.0, "fast", NAN, 1.0, 1.0])
	cfgFile.set_value("bike_tuning", "superbike", "very")
	BikeSetup.load_from(cfgFile)
	_expect(BikeSetup.dicPaint.is_empty() and BikeSetup.dicDials.size() == 1 and BikeSetup.dial(3, 0) == 1.0 and BikeSetup.dial(3, 1) == 0.0, "nonsense in the file is ignored")
	BikeSetup.dicDials.clear()
	DirAccess.remove_absolute(STR_TEST)


func _check_bike(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	for intClass: int in MotorbikeController.ARR_CLASS_NAMES.size():
		BikeSetup.dicPaint.erase(intClass)
		nodMain.choose_bike(intClass as MotorbikeController.Class)
		var fltTop: float = nodBike.fltTopSpeed
		var dicPlain: Dictionary = {}
		for strNumber: String in ["fltTopSpeed", "fltPower", "fltTiredPower", "fltLaunch", "fltTyreGrip", "fltRolling", "fltTipPull", "fltDownforce"]:
			dicPlain[strNumber] = nodBike.get(strNumber)
		var fltGrip: float = nodBike.fltTyreGrip
		var fltTips: float = nodBike.fltTipPull
		var fltWings: float = nodBike.fltDownforce
		var objPlain: RoadRoute.Pace = nodBike.pace()
		var arrPlain: Array[Color] = nodBike.nodModel.colours()
		var arrOwn: Array[Color] = [Color.html("112233"), Color.html("ff8800"), Color.html("ffffff"), Color.html("445566")]
		BikeSetup.dicPaint[intClass] = arrOwn
		BikeSetup.set_dial(intClass, 0, 1.0)
		BikeSetup.set_dial(intClass, 2, -1.0)
		nodMain.choose_bike(intClass as MotorbikeController.Class)
		var bolTuned: bool = nodBike.fltTyreGrip < fltGrip or nodBike.fltTipPull < fltTips or nodBike.fltDownforce < fltWings
		for strNumber: String in BikeSetup.times(intClass):
			bolTuned = bolTuned and is_equal_approx(float(nodBike.get(strNumber)), float(dicPlain[strNumber]) * BikeSetup.times(intClass)[strNumber])
		bolTuned = bolTuned and nodBike.nodModel.colours() == arrOwn
		var nodRival: RivalBike = RivalBike.new()
		nodRival.nodTerrain = nodMain.nodTerrain
		nodRival.nodSides = nodMain.nodSides
		nodRival.set_like(nodBike)
		nodMain.add_child(nodRival)
		var bolRival: bool = is_equal_approx(nodRival.fltTopSpeed, fltTop) and is_equal_approx(nodRival.fltTyreGrip, fltGrip) and nodRival.nodModel.colours() == arrPlain
		nodRival.free()
		BikeSetup.dicPaint.clear()
		BikeSetup.dicDials.clear()
		nodMain.choose_bike(intClass as MotorbikeController.Class)
		_expect(bolTuned and bolRival and nodBike.pace().same_as(objPlain) and nodBike.nodModel.colours() == arrPlain, "%s: tuned and in other colours, rivals as it comes, and back again" % MotorbikeController.ARR_CLASS_NAMES[intClass])


func _set_only(nodMain: Main, intClass: int, intDial: int, fltAt: float) -> void:
	BikeSetup.dicDials.clear()
	BikeSetup.set_dial(intClass, intDial, fltAt)
	nodMain.choose_bike(intClass as MotorbikeController.Class)


func _check_worth(nodMain: Main, intClass: int) -> void:
	print("[setup_check]     %s, share of the racing lap that each dial saves at two places to either side (less than 0: costs)" % MotorbikeController.ARR_CLASS_NAMES[intClass])
	for objRoute: RoadRoute in nodMain.get_net().arrRoutes:
		BikeSetup.dicDials.clear()
		nodMain.choose_bike(intClass as MotorbikeController.Class)
		objRoute.use_pace(nodMain.nodBike.pace())
		var fltPlain: float = objRoute.fltLapTime
		var arrWords: Array[String] = []
		for intDial: int in BikeSetup.ARR_DIALS.size():
			for fltEnd: float in [-1.0, -0.4, 0.4, 1.0]:
				_set_only(nodMain, intClass, intDial, fltEnd)
				objRoute.use_pace(nodMain.nodBike.pace())
				arrWords.append("%s %+.2f%%" % [BikeSetup.dial_text(intClass, intDial, fltEnd), (1.0 - objRoute.fltLapTime / fltPlain) * 100.0])
		print("[setup_check]     %-24s %s  %s" % [objRoute.strName, RideStats.time_text(fltPlain), "  ".join(arrWords)])
	BikeSetup.dicDials.clear()
	nodMain.choose_bike(intClass as MotorbikeController.Class)


func _ride_laps(nodMain: Main, intClass: int, intRoute: int) -> void:
	nodMain.choose_route(intRoute)
	nodMain.ride_bike(true)
	nodMain.nodBike.set_process(false)
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	var fltPlain: float = _lap(nodMain)
	print("[setup_check]     the automatic rider on %s: %s" % [nodMain.nodBike.objRoute.strName, RideStats.time_text(fltPlain)])
	for intDial: int in BikeSetup.ARR_DIALS.size():
		for fltEnd: float in [-1.0, 1.0]:
			_set_only(nodMain, intClass, intDial, fltEnd)
			var fltLap: float = _lap(nodMain)
			print("[setup_check]     %s: %s, saves %+.2f%%" % [BikeSetup.dial_text(intClass, intDial, fltEnd), RideStats.time_text(fltLap), (1.0 - fltLap / fltPlain) * 100.0])
			_expect(absf(1.0 - fltLap / fltPlain) < 0.03, "which is not too much")


## A lap from a standing start (s), or INF if it does not get round.
func _lap(nodMain: Main) -> float:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodBike.objRoute
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodBike.fltHelp = RoadBike.FLT_AUTO
	var fltTime: float = 0.0
	while nodBike.intLap < 2 and fltTime < objRoute.fltLapTime * 2.0:
		nodBike._process(1.0 / 60.0)
		fltTime += 1.0 / 60.0
		if nodBike.bolCrashed:
			print("[setup_check]     crash at %.0f m" % nodBike.fltAlong)
			return INF
	return fltTime if nodBike.intLap >= 2 else INF
