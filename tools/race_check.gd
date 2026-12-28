extends SceneTree
## Checks events: the countdown, a time trial and what is kept of it, cutting across, a race against the computer riders at any
## skill, riders touching, getting back on among others, the slipstream, and the rivals' own lines.
## godot --headless --path . -s tools/race_check.gd [-- --part=start|trial|cut|touch|tow|lines|race --route=4 --class=0 --seed=1 --skill=0,0.5,1 --laps=1 --wet --place=FILE --no-tow --no-lines]
## Without --part it does them all. The world is run by hand, so this is quicker than real time. --route=all races on every
## route in turn; with --part=race that is the way to see how rivals of a skill get round.

const FLT_FRAME: float = 1.0 / 60.0

var _intBad: int = 0
var _strPart: String = ""
var _intLaps: int = 1
var _bolWet: bool = false
## Off to see what the slipstream, or the rivals' habits and covering, change in a race.
var _bolTow: bool = true
var _bolLines: bool = true
var _fltSkills: PackedFloat64Array = PackedFloat64Array([0.0, 0.5, 1.0])
## What the signals said.
var _arrSaid: Array[String] = []
var _arrSplits: Array[String] = []
var _intFinished: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var strRoute: String = "4"
	var strPlace: String = ""
	var intClass: int = 0 # MotorbikeController.Class: 4 is the sidecar.
	var intSeed: int = 1
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			_strPart = strArg.trim_prefix("--part=")
		elif strArg.begins_with("--route="):
			strRoute = strArg.trim_prefix("--route=")
		elif strArg.begins_with("--class="):
			intClass = int(strArg.trim_prefix("--class="))
		elif strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		elif strArg.begins_with("--laps="):
			_intLaps = int(strArg.trim_prefix("--laps="))
		elif strArg.begins_with("--skill="):
			_fltSkills = strArg.trim_prefix("--skill=").split_floats(",")
		elif strArg.begins_with("--place="):
			strPlace = strArg.trim_prefix("--place=")
		elif strArg == "--wet":
			_bolWet = true
		elif strArg == "--no-tow":
			_bolTow = false
		elif strArg == "--no-lines":
			_bolLines = false
	RaceRecords.strFolder = "user://race_check_%d" % OS.get_process_id()
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.strPlacePath = strPlace
	nodMain.nodTerrain.settings = nodMain.nodTerrain.settings.duplicate() as NoiseTerrainSettings
	nodMain.nodTerrain.settings.seed = intSeed
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	nodMain.nodWeather.set_process(false)
	nodMain.nodRace.set_process(false)
	nodMain.nodRace.objRecords.prepare(nodMain.get_net(), "check")
	nodMain.nodRace.counted.connect(func(strSays: String) -> void: _arrSaid.append(strSays))
	nodMain.nodRace.split.connect(func(strWhere: String, fltBehind: float, strWhom: String) -> void: _arrSplits.append("%s %.2f %s" % [strWhere, fltBehind, strWhom]))
	nodMain.nodRace.finished.connect(func() -> void: _intFinished += 1)
	if not _bolTow:
		nodMain.nodRace.fltSlipstream = 0.0
	if not _bolLines:
		nodMain.nodRace.fltCovers = 0.0
		nodMain.nodRace.arrHabits = [0.0]
	nodMain.nodBike.fltSurface = 0.75 if _bolWet else 1.0
	nodMain.nodBike.bolTyreWarmth = true
	nodMain.choose_bike(intClass as MotorbikeController.Class)
	var intRoutes: PackedInt32Array = PackedInt32Array(range(nodMain.get_net().arrRoutes.size())) if strRoute == "all" else PackedInt32Array([int(strRoute)])
	for intRoute: int in intRoutes:
		nodMain.choose_route(intRoute)
		for intFrame: int in 3: # The barriers need to be in the physics world.
			await physics_frame
		if _strPart in ["", "start"]:
			_check_start(nodMain)
		if _strPart in ["", "trial"]:
			_check_trial(nodMain)
		if _strPart in ["", "cut"]:
			_check_cut(nodMain)
		if _strPart in ["", "touch"]:
			_check_touch(nodMain)
		if _strPart in ["", "tow"]:
			_check_tow(nodMain)
		if _strPart in ["", "lines"]:
			_check_lines(nodMain)
		if _strPart in ["", "race"]:
			for fltSkill: float in _fltSkills:
				_check_race(nodMain, fltSkill)
	nodMain.nodRace.stop()
	if DirAccess.dir_exists_absolute(RaceRecords.strFolder):
		for strFile: String in DirAccess.get_files_at(RaceRecords.strFolder):
			DirAccess.remove_absolute(RaceRecords.strFolder.path_join(strFile))
		DirAccess.remove_absolute(RaceRecords.strFolder)
	print("[race_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[race_check] %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


## On the grid, with everything that is counted here from zero.
func _line_up(nodMain: Main, enmKind: RaceEvent.Kind, intLaps: int, fltSkill: float = 0.5) -> void:
	_arrSaid.clear()
	_arrSplits.clear()
	_intFinished = 0
	nodMain.nodRace.stop()
	nodMain.nodBike.stop()
	nodMain.nodBike.fltHelp = 0.0
	nodMain.ride_bike(true)
	nodMain.nodRace.prepare(enmKind, intLaps, fltSkill)
	nodMain.nodRace.go()
	for objOne: RaceEvent.Rider in nodMain.nodRace.arrRiders:
		objOne.nodRides.set_process(false)
	nodMain.nodBike.bolUseOverride = true
	nodMain.nodBike.fltThrottleOverride = 0.0
	nodMain.nodBike.fltBrakeOverride = 0.0
	nodMain.nodBike.fltSteerOverride = 0.0


## One frame of everybody. The player rides at this pace, or with NAN as the overrides are.
func _frame(nodMain: Main, fltPace: float = NAN) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	if not is_nan(fltPace) and not nodMain.nodBike.bolCrashed:
		nodMain.nodBike.ride_among(fltPace, 0.0, FLT_FRAME)
	for objOne: RaceEvent.Rider in nodRace.arrRiders:
		objOne.nodRides._process(FLT_FRAME)
	nodRace.step(FLT_FRAME)


## The countdown holds everybody, and the clock.
func _check_start(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	_line_up(nodMain, RaceEvent.Kind.RACE, 1)
	var arrSpots: Array[String] = []
	var bolOnRoad: bool = true
	for objOne: RaceEvent.Rider in nodRace.arrRiders:
		arrSpots.append("%.1f m %.1f" % [objOne.nodRides.fltAlong, objOne.nodRides.fltAcross])
		bolOnRoad = bolOnRoad and objOne.nodRides.fltGrip > 0.9 and objOne.nodRides.fltAlong <= 20.0
	_expect(nodRace.arrRiders.size() == 4 and bolOnRoad, "four on the grid: %s" % ", ".join(arrSpots))
	_expect(nodRace.place_of(nodRace.objPlayer) == 4, "the player last")
	nodMain.nodBike.fltThrottleOverride = 1.0
	var vc3At: Vector3 = nodMain.nodBike.global_position
	var intFrames: int = 0
	while nodRace.enmState == RaceEvent.State.COUNTING and intFrames < 600:
		_frame(nodMain)
		intFrames += 1
	_expect(absf(float(intFrames) * FLT_FRAME - 3.0) < 0.1 and _arrSaid == ["3", "2", "1", "GO!"], "3, 2, 1, Go in %.2f s: %s" % [float(intFrames) * FLT_FRAME, " ".join(_arrSaid)])
	_expect(nodMain.nodBike.global_position == vc3At and nodMain.nodBike.fltClock == 0.0 and nodMain.nodBike.fltRevs > 0.4, "full throttle until then: it revs, stays put, and the clock stands still")
	for intFrame: int in 60:
		_frame(nodMain)
	_expect(nodMain.nodBike.fltSpeed > 5.0 and is_equal_approx(nodMain.nodBike.fltClock, 1.0), "and then it goes: %.1f m/s and %.2f s on the clock a second later" % [nodMain.nodBike.fltSpeed, nodMain.nodBike.fltClock])
	var arrGoing: Array[String] = []
	for objOne: RaceEvent.Rider in nodRace.arrRiders:
		arrGoing.append("%.1f" % objOne.nodRides.fltSpeed)
	_expect(nodRace.arrRiders.all(func(objOne: RaceEvent.Rider) -> bool: return objOne.nodRides.fltSpeed > 2.0), "so do the rivals: %s m/s" % ", ".join(arrGoing))
	_frame(nodMain)
	_expect(_arrSaid[-1] == "", "GO! goes away")
	nodRace.stop()
	_expect(nodRace.get_child_count() == 0 and nodMain.nodBike.arrOthers.is_empty() and not nodMain.nodBike.bolEvent, "leaving takes the rivals away")


## A time trial by hand of the automatic rider (which counts, as the help is off): twice, the second quicker.
func _check_trial(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltTotals: PackedFloat64Array = PackedFloat64Array()
	for fltPace: float in [0.8, 0.95]:
		_line_up(nodMain, RaceEvent.Kind.TRIAL, 2)
		var intSteps: int = 0
		while nodRace.enmState != RaceEvent.State.FINISHED and intSteps < 200000:
			_frame(nodMain, fltPace)
			intSteps += 1
		var objYou: RaceEvent.Rider = nodRace.objPlayer
		fltTotals.append(objYou.fltTotal)
		_expect(_intFinished == 1 and objYou.fltLaps.size() == 2 and absf(objYou.fltLaps[0] + objYou.fltLaps[1] - objYou.fltTotal) < 0.001 and absf(float(intSteps) * FLT_FRAME - 3.0 - objYou.fltTotal) < 0.1,
				"two laps, %s and %s, make %s" % [RideStats.time_text(objYou.fltLaps[0]), RideStats.time_text(objYou.fltLaps[1]), RideStats.time_text(objYou.fltTotal)])
		_expect(_arrSplits.size() == 7 and _arrSplits[3].begins_with("Lap 1"), "seven split times on the way: %s" % "; ".join(_arrSplits))
		_expect(nodRace.intScore == RideStats.score(objRoute.length() * 2.0, objYou.fltTotal, 0.0) and nodRace.bolNewBest, "a score of %d, and a new best" % nodRace.intScore)
	_expect(_arrSplits.all(func(strSplit: String) -> bool: return strSplit.contains(" -")), "ahead of the first ride at every split of the second")
	_expect(absf(nodRace.objPlayer.fltTotal - nodRace.objBest.fltTotal - (fltTotals[1] - fltTotals[0])) < 0.001, "%.1f s quicker" % (fltTotals[0] - fltTotals[1]))
	_expect(nodMain.nodBike.is_auto() and not nodMain.nodBike.bolInputEnabled, "over the line the bike rides on by itself")
	nodMain.nodBike.bolUseOverride = false
	for intStep: int in 600:
		_frame(nodMain)
	_expect(nodMain.nodBike.fltSpeed > 5.0 and not nodMain.nodBike.bolCrashed and _intFinished == 1, "and is still going ten seconds later")
	nodRace.stop()
	_expect(not nodMain.nodBike.is_helped() and nodMain.nodBike.bolInputEnabled, "the help and the controls are as before after it")
	# From the file.
	var objAgain: RaceRecords = RaceRecords.new()
	objAgain.prepare(nodMain.get_net(), "check")
	var strKind: String = RaceRecords.name_for(nodMain.nodBike.enmClass, _bolWet, 2)
	_expect(absf(objAgain.trial(objRoute.strName, strKind).fltTotal - fltTotals[1]) < 0.001 and objAgain.trial(objRoute.strName, strKind).intFinished == 2, "the best is in the file")
	_expect(not is_finite(objAgain.trial(objRoute.strName, RaceRecords.name_for(nodMain.nodBike.enmClass, _bolWet, 3)).fltTotal), "and not for three laps")
	# On auto it is no result.
	_line_up(nodMain, RaceEvent.Kind.TRIAL, 1)
	nodMain.nodBike.bolUseOverride = false
	nodMain.nodBike.fltHelp = 1.0
	for intStep: int in 200000:
		_frame(nodMain)
		if nodRace.enmState == RaceEvent.State.FINISHED:
			break
	objAgain.prepare(nodMain.get_net(), "check")
	_expect(nodRace.objPlayer.is_done() and not nodRace.has_result() and not is_finite(objAgain.trial(objRoute.strName, RaceRecords.name_for(nodMain.nodBike.enmClass, _bolWet, 1)).fltTotal), "a trial on auto is not kept")
	nodRace.stop()


## Set down further on, as if across the fields.
func _check_cut(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	_line_up(nodMain, RaceEvent.Kind.TRIAL, 1)
	while nodBike.fltAlong < 300.0:
		_frame(nodMain, 0.8)
	var fltLeft: float = nodBike.fltAlong
	var fltRound: float = nodBike.fltRound
	var fltFar: float = nodBike.objRoute.length() * 0.4
	var intBack: Array[int] = [0]
	nodBike.put_back.connect(func() -> void: intBack[0] += 1)
	nodBike.global_transform = nodBike._on_route(fltFar)
	for intStep: int in 90:
		_frame(nodMain, 0.8)
	_expect(intBack[0] == 1 and nodBike.fltAlong > fltLeft - 5.0 and nodBike.fltAlong < fltLeft + 120.0 and nodBike.fltRound < fltRound + 120.0 and nodBike.intLap == 1,
			"cut from %.0f m to %.0f m: back at %.0f m, and the lap goes on" % [fltLeft, fltFar, nodBike.fltAlong])
	# A short cut over a field is no matter.
	fltLeft = nodBike.fltAlong
	nodBike.global_transform = nodBike._on_route(fltLeft + 120.0)
	for intStep: int in 30:
		_frame(nodMain, 0.8)
	_expect(intBack[0] == 1 and nodBike.fltAlong > fltLeft + 100.0, "120 m is let off")
	# Turned round and ridden back: it is not put back, and gains nothing.
	nodBike.fltHeading += PI
	fltRound = nodBike.fltRound
	nodBike.fltSpeed = 15.0
	nodBike.fltThrottleOverride = 0.3
	nodBike.fltBrakeOverride = 0.0
	nodBike.fltSteerOverride = 0.0
	for intStep: int in 60:
		_frame(nodMain)
	_expect(nodBike.fltRound < fltRound - 5.0 and intBack[0] == 1, "riding back only takes away: %.0f m" % (nodBike.fltRound - fltRound))
	nodMain.nodRace.stop()


## Set beside and behind one another.
func _check_touch(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	for arrTry: Array in [ # What, metres behind, metres to the right, m/s faster, crash?
		["a nudge from behind", 1.7, 0.0, 3.0, false],
		["hard into the back", 1.7, 0.1, 20.0, true],
		["side by side", 0.2, 0.4, 0.0, false],
		["just clear", 0.2, 1.4 + nodMain.nodBike.fltWider * 2.0, 0.0, false],
	]:
		_line_up(nodMain, RaceEvent.Kind.RACE, 1)
		while nodRace.enmState == RaceEvent.State.COUNTING:
			_frame(nodMain)
		var nodBike: RoadBike = nodMain.nodBike
		var nodOther: RoadBike = nodRace.arrRiders[1].nodRides
		for objOne: RaceEvent.Rider in nodRace.arrRiders:
			objOne.nodRides.start(objOne.nodRides.objRoute, 900.0 if objOne.nodRides in [nodBike, nodOther] else 200.0 + 30.0 * float(nodRace.arrRiders.find(objOne)), 30.0)
			objOne.nodRides.set_process(false)
		nodBike.global_position = nodOther.global_position - nodOther.forward() * float(arrTry[1]) + nodOther.forward().cross(Vector3.UP) * float(arrTry[2])
		nodBike.fltHeading = nodOther.fltHeading
		nodBike.fltSpeed = nodOther.fltSpeed + float(arrTry[3])
		var bolTouch: Array[bool] = [false]
		var cbTouch: Callable = func() -> void: bolTouch[0] = true
		nodRace.touched.connect(cbTouch)
		nodRace.step(FLT_FRAME)
		var bolCrash: bool = nodBike.bolCrashed
		var fltFaster: float = nodBike.fltSpeed - nodOther.fltSpeed
		for intStep: int in 40:
			nodRace.step(FLT_FRAME)
		nodRace.touched.disconnect(cbTouch)
		var fltBeside: float = absf((nodBike.global_position - nodOther.global_position).dot(nodOther.forward().cross(Vector3.UP)))
		var bolGood: bool = bolCrash == bool(arrTry[4]) and not nodOther.bolCrashed
		if not bolCrash and float(arrTry[2]) < 1.0:
			bolGood = bolGood and bolTouch[0] and fltBeside > 0.6 + nodBike.fltWider * 2.0 and fltFaster < 1.0
		elif not bolCrash:
			bolGood = bolGood and not bolTouch[0]
		_expect(bolGood, "%s: %s, then %.1f m apart" % [arrTry[0], "a crash" if bolCrash else ("they touch" if bolTouch[0] else "nothing"), fltBeside])
	# Back on, where somebody else is already.
	var nodDown: RoadBike = nodMain.nodBike
	var nodThere: RoadBike = nodRace.arrRiders[1].nodRides
	nodDown.start(nodDown.objRoute, 900.0, 0.0)
	nodThere.start(nodThere.objRoute, 901.0, 0.0)
	var trnBack: Transform3D = nodDown._back_on(nodDown.global_position)
	_expect(trnBack.origin.distance_to(nodThere.global_position) > 1.5, "back on after a crash %.1f m from who is there" % trnBack.origin.distance_to(nodThere.global_position))
	nodRace.stop()


## Flat out down the longest straight, alone and with somebody kept just ahead, and then out from behind them.
func _check_tow(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	_line_up(nodMain, RaceEvent.Kind.RACE, 1)
	while nodRace.enmState == RaceEvent.State.COUNTING:
		_frame(nodMain)
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodBike.objRoute
	var fltFrom: float = 0.0
	var fltLongest: float = 0.0
	var fltStart: float = 0.0
	for intPoint: int in objRoute.vc3Points.size():
		var fltPlace: float = float(intPoint) * RoadRoute.FLT_STEP
		if absf(objRoute.bend_at(fltPlace)) * 80.0 * 80.0 > 6.0:
			fltStart = fltPlace
		elif fltPlace - fltStart > fltLongest:
			fltLongest = fltPlace - fltStart
			fltFrom = fltStart
	var nodAhead: RoadBike = nodRace.arrRiders[1].nodRides
	for intRider: int in range(2, 4):
		nodRace.arrRiders[intRider].nodRides.fltAlong = objRoute.keep_on(fltFrom + objRoute.length() * 0.5)
	var fltEnds: PackedFloat64Array = PackedFloat64Array()
	for bolTowed: bool in [false, true]:
		nodBike.start(objRoute, fltFrom + 5.0, nodBike.fltTopSpeed * 0.75)
		nodBike.set_process(false)
		while nodBike.ahead(nodAhead) < 1.0e9 and wrapf(nodBike.fltAlong - fltFrom, -500.0, objRoute.length() - 500.0) < fltLongest - 20.0 and nodBike.fltClock < 60.0:
			nodAhead.fltAlong = objRoute.keep_on(nodBike.fltAlong + (12.0 if bolTowed else 300.0))
			nodAhead.fltAcross = nodBike.fltAcross
			nodAhead.fltSpeed = nodBike.fltSpeed
			nodBike.fltSteerOverride = RoadRider.steer(nodBike, objRoute)
			nodBike.fltThrottleOverride = 1.0
			nodBike.fltBrakeOverride = 0.0
			nodBike._process(FLT_FRAME)
		fltEnds.append(nodBike.fltSpeed * ViewHud.FLT_MPH)
	_expect(fltEnds[1] - fltEnds[0] > 2.0 and fltEnds[1] - fltEnds[0] < 16.0, "%.0f m flat out: %.1f mph alone, %.1f mph in the slipstream" % [fltLongest, fltEnds[0], fltEnds[1]])
	var fltIn: float = nodBike.fltTow
	nodAhead.fltAcross = nodBike.fltAcross + 2.5 + nodAhead.fltWider
	for intStep: int in 40:
		nodAhead.fltAlong = objRoute.keep_on(nodBike.fltAlong + 12.0)
		nodAhead.fltAcross = nodBike.fltAcross + 2.5 + nodAhead.fltWider
		nodBike.fltThrottleOverride = 1.0
		nodBike._process(FLT_FRAME)
	_expect(fltIn > nodRace.fltSlipstream * 0.8 and nodBike.fltTow == 0.0, "gone after swinging out, still at %.1f mph" % (nodBike.fltSpeed * ViewHud.FLT_MPH))
	nodRace.stop()
	_expect(nodBike.fltTowMost == 0.0, "none outside a race")


## Into a bend with the player close behind (it may cover the inside), and with the player alongside on the inside (it must not).
func _check_lines(nodMain: Main) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var fltAt: PackedFloat64Array = PackedFloat64Array()
	var intCovered: PackedInt32Array = PackedInt32Array()
	for arrTry: Array in [[0.0, 0.0, 12.0], [0.0, 1.0, 12.0], [-1.2, 1.0, 2.5]]: # Habit, chance to cover, and how far behind the player is (m).
		_line_up(nodMain, RaceEvent.Kind.RACE, 1, 0.9)
		while nodRace.enmState == RaceEvent.State.COUNTING:
			_frame(nodMain)
		var nodRival: RivalBike = nodRace.arrRiders[1].nodRides as RivalBike
		var objRoute: RoadRoute = nodRival.objRoute
		var fltBend: float = 1200.0
		while absf(objRoute.bend_at(fltBend)) < 0.008 or range(1, 40).any(func(intBack: int) -> bool: return absf(objRoute.bend_at(fltBend - 10.0 - float(intBack) * 4.0)) > RivalBike.FLT_LINE_BEND):
			fltBend += 4.0
		var fltInside: float = signf(objRoute.bend_at(fltBend))
		nodRival.start(objRoute, fltBend - 150.0, minf(objRoute.speed_at(fltBend - 150.0), 40.0))
		nodRival.set_process(false)
		nodRival._fltWaited = 9.0
		nodRival.fltHabit = float(arrTry[0])
		nodRival.fltCovers = float(arrTry[1])
		nodRival.fltMistakes = 0.0
		var nodYou: RoadBike = nodMain.nodBike
		var fltNearest: float = INF
		for intRider: int in range(2, 4):
			nodRace.arrRiders[intRider].nodRides.fltAlong = objRoute.keep_on(fltBend + objRoute.length() * 0.5)
		while nodRival.fltAlong < fltBend and nodRival.fltClock < 20.0:
			nodYou.fltAlong = nodRival.fltAlong - float(arrTry[2])
			nodYou.fltAcross = nodRival.objRoute.aside(nodRival.fltAlong, 9.0 * fltInside)
			nodYou.fltSpeed = nodRival.fltSpeed
			nodRival._process(FLT_FRAME)
			if nodRival.fltClock > 1.2:
				fltNearest = minf(fltNearest, absf(nodYou.fltAcross - nodRival.fltAcross))
		fltAt.append((nodRival.fltAcross - objRoute.shift_at(nodRival.fltAlong)) * fltInside)
		intCovered.append(nodRival.intCovers)
		if float(arrTry[2]) < 5.0:
			_expect(fltNearest > RaceEvent.FLT_BIKE_WIDE + nodYou.fltWider * 2.0 and intCovered[-1] == 0, "with somebody alongside it leaves them room: never nearer than %.1f m" % fltNearest)
	_expect(intCovered[0] == 0 and intCovered[1] == 1 and fltAt[1] > fltAt[0] + 0.4, "somebody close behind: covers the inside once, %.1f m further in than its line (%.1f m without)" % [fltAt[1], fltAt[0]])
	nodRace.stop()


## A whole race, with the player about as quick as auto.
func _check_race(nodMain: Main, fltSkill: float) -> void:
	var nodRace: RaceEvent = nodMain.nodRace
	var intStart: int = Time.get_ticks_msec()
	_line_up(nodMain, RaceEvent.Kind.RACE, _intLaps, fltSkill)
	var intTouches: Array[int] = [0]
	var cbTouch: Callable = func() -> void: intTouches[0] += 1
	nodRace.touched.connect(cbTouch)
	for objOne: RaceEvent.Rider in nodRace.arrRiders:
		objOne.nodRides.crashed.connect(func(strWhy: String) -> void:
			if nodRace.enmState == RaceEvent.State.RUNNING:
				var nodDown: RoadBike = objOne.nodRides
				print("[race_check]      %s crashed at %.0f m: %s, %.0f mph (%s, %.1f m aside to get round somebody, %.0f%% of the slipstream)" % [objOne.strName, nodDown.fltAlong, strWhy, nodDown.fltSpeed * ViewHud.FLT_MPH,
						"own line %.1f m%s" % [(nodDown as RivalBike)._fltOwnLine, ", a mistake" if (nodDown as RivalBike)._fltMistake > 0.0 else ""] if nodDown is RivalBike else "the player", nodDown._fltPass, nodDown.fltTow / maxf(nodRace.fltSlipstream, 0.01) * 100.0]))
	var fltLong: float = nodMain.nodBike.objRoute.fltLapTime * float(_intLaps)
	var fltClock: float = 0.0
	var fltGrass: float = 0.0
	var intChanges: int = 0
	var strOrder: String = ""
	var fltWorstGap: float = 0.0
	var fltTowed: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var fltOutside: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0]) # Where each is in bends, from the racing line,
	var fltInBends: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0]) # and for how long.
	while fltClock < fltLong * 2.0 and not nodRace.arrRiders.all(func(objOne: RaceEvent.Rider) -> bool: return objOne.is_done()):
		_frame(nodMain, RoadRider.FLT_PACE)
		fltClock += FLT_FRAME
		if fltClock > 15.0 and floori(fltClock * 60.0) % 30 == 0:
			var strNow: String = ""
			for objOne: RaceEvent.Rider in nodRace.order():
				strNow += objOne.strName.left(1)
			intChanges += int(strNow != strOrder and not strOrder.is_empty())
			strOrder = strNow
			# The gaps on the screen, against how far apart they are now at the speed of the one behind.
			var arrOrder: Array[RaceEvent.Rider] = nodRace.order()
			for intAt: int in range(1, arrOrder.size()):
				var nodBack: RoadBike = arrOrder[intAt].nodRides
				var fltApart: float = arrOrder[intAt - 1].progress() - arrOrder[intAt].progress()
				if fltApart > 5.0 and fltApart < 60.0 and nodBack.fltSpeed > 20.0 and not arrOrder[intAt - 1].is_done() and not arrOrder[intAt - 1].nodRides.bolCrashed:
					var fltGap: float = nodRace.gap(arrOrder[intAt], arrOrder[intAt - 1])
					fltWorstGap = maxf(fltWorstGap, absf(fltGap - fltApart / nodBack.fltSpeed)) if not is_nan(fltGap) else INF
		for intRider: int in nodRace.arrRiders.size():
			var nodOne: RoadBike = nodRace.arrRiders[intRider].nodRides
			fltTowed[intRider] += FLT_FRAME if nodOne.fltTow > nodRace.fltSlipstream * 0.5 else 0.0
			var fltBend: float = nodOne.objRoute.bend_at(nodOne.fltAlong)
			if absf(fltBend) > 0.006 and not nodOne.bolCrashed:
				fltInBends[intRider] += FLT_FRAME
				fltOutside[intRider] += (nodOne.fltAcross - nodOne.objRoute.shift_at(nodOne.fltAlong)) * -signf(fltBend) * FLT_FRAME
		for objOne: RaceEvent.Rider in nodRace.arrRiders:
			if not objOne.nodRides.bolCrashed and objOne.nodRides.fltGrip < 0.9 and not objOne.bolPlayer:
				fltGrass += FLT_FRAME
	nodRace.touched.disconnect(cbTouch)
	var arrTold: Array[String] = []
	var intCrashes: int = 0
	var fltBest: float = INF
	var fltLast: float = 0.0
	for objOne: RaceEvent.Rider in nodRace.order():
		arrTold.append("%s %s%s" % [objOne.strName, RideStats.time_text(objOne.fltTotal), " (%d wrong, %d crashes)" % [(objOne.nodRides as RivalBike).intMistakes, objOne.intCrashes] if not objOne.bolPlayer else " (%d crashes)" % objOne.intCrashes])
		if not objOne.bolPlayer:
			intCrashes += objOne.intCrashes
			fltBest = minf(fltBest, objOne.fltTotal)
			fltLast = maxf(fltLast, objOne.fltTotal)
	print("[race_check]      %s" % ", ".join(arrTold))
	arrTold.clear()
	for intRider: int in nodRace.arrRiders.size():
		var nodOne: RoadBike = nodRace.arrRiders[intRider].nodRides
		arrTold.append("%s %.0f s in a slipstream, %.1f m outside the line in bends%s" % [nodRace.arrRiders[intRider].strName, fltTowed[intRider], fltOutside[intRider] / maxf(fltInBends[intRider], 0.01),
				", covered %d" % (nodOne as RivalBike).intCovers if nodOne is RivalBike else ""])
	print("[race_check]      %s" % "; ".join(arrTold))
	_expect(is_finite(fltLast) and is_finite(nodRace.objPlayer.fltTotal), "%s, skill %.2f%s: all home, the best rival at %.0f%% of a lap at auto's speeds, %d touches, %d changes of order, %.0f s on the grass (%.0f s)" % [
			nodRace.objRoute.strName, fltSkill, ", wet" if _bolWet else "", fltBest / fltLong * 100.0, intTouches[0], intChanges, fltGrass, float(Time.get_ticks_msec() - intStart) * 0.001])
	_expect(fltWorstGap < 1.5, "gaps between those close together are right within %.2f s" % fltWorstGap)
	_expect(intCrashes <= 2 + floori(nodRace.objRoute.length() * float(_intLaps) / 30000.0), "%d crashes of rivals" % intCrashes) # (More on a long way.)
	nodRace.stop()
