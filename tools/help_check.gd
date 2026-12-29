extends SceneTree
## Checks what rides, or helps to: every amount of riding help, easy and the auto ride round a route, the ghost of the best lap, what
## counts as a lap and the numbers kept of them, and the route map. godot --headless --path . -s tools/help_check.gd [-- --route=0 --part=easy|amount|line|auto|ghost|laps|map --place=FILE --class=0]
## Without --part it does them all. The world is run by hand, so this is quicker than real time.

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var strPart: String = ""
	var intRoute: int = 0
	var strPlace: String = ""
	var intClass: int = 0 # MotorbikeController.Class: 4 is the sidecar, 5 the go-kart, 6 roller skates.
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--place="):
			strPlace = strArg.trim_prefix("--place=")
		if strArg.begins_with("--class="):
			intClass = int(strArg.trim_prefix("--class="))
		if strArg.begins_with("--part="):
			strPart = strArg.trim_prefix("--part=")
		elif strArg.begins_with("--route="):
			intRoute = int(strArg.trim_prefix("--route="))
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.strPlacePath = strPlace
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	nodMain.choose_route(intRoute)
	nodMain.choose_bike(intClass as MotorbikeController.Class)
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	if strPart in ["", "easy"]:
		_check_easy(nodMain)
	if strPart in ["", "amount"]:
		_check_amounts(nodMain)
	if strPart in ["", "line"]:
		_check_lines(nodMain)
		_check_nudge(nodMain)
	if strPart in ["", "auto"]:
		_check_auto(nodMain)
	if strPart in ["", "ghost"]:
		_check_ghost(nodMain)
	if strPart in ["", "laps"]:
		nodMain.nodGhost.objRoute = null # So that it keeps none of these laps.
		_check_line_crossed(nodMain)
		_check_stats(nodMain)
		nodMain.nodGhost.prepare(nodMain.get_net().arrRoutes[nodMain.intRoute])
	if strPart in ["", "map"]:
		_check_map(nodMain)
	print("[help_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[help_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


## Rides until the lap is done, or for some seconds. cbKeys, a func(fltTime), presses the keys.
func _go(nodMain: Main, fltHelp: float, cbKeys: Callable, fltSeconds: float = INF, fltFrom: float = 0.0, fltAtSpeed: float = 0.0) -> Dictionary:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var dicSeen: Dictionary = {"crashes": 0, "why": [], "wide": 0.0, "time": 0.0, "done": false, "top": 0.0}
	var cbCrashed: Callable = func(strWhy: String) -> void:
		dicSeen.crashes += 1
		dicSeen.why.append("%s at %.0f m" % [strWhy, nodBike.fltAlong])
	nodBike.crashed.connect(cbCrashed)
	nodMain.ride_bike(true)
	nodBike.start(objRoute, fltFrom, fltAtSpeed)
	nodBike.set_process(false)
	nodBike.fltHelp = fltHelp
	var intLap: int = nodBike.intLap
	var fltTime: float = 0.0
	while fltTime < minf(fltSeconds, objRoute.fltLapTime * 2.5) and nodBike.intLap == intLap:
		if cbKeys.is_valid():
			cbKeys.call(fltTime)
		nodBike._process(1.0 / 60.0)
		fltTime += 1.0 / 60.0
		if not nodBike.bolCrashed:
			dicSeen.wide = maxf(dicSeen.wide, absf(nodBike.fltAcross))
			dicSeen.top = maxf(dicSeen.top, nodBike.fltSpeed)
	dicSeen.time = fltTime
	dicSeen.done = nodBike.intLap != intLap
	nodBike.crashed.disconnect(cbCrashed)
	nodBike.fltHelp = 0.0
	for strAction: String in ["bike_throttle", "bike_brake", "bike_left", "bike_right"]:
		Input.action_release(strAction)
	return dicSeen


func _check_easy(nodMain: Main) -> void:
	var dicSeen: Dictionary = _go(nodMain, RoadBike.FLT_EASY, func(_fltTime: float) -> void: Input.action_press("bike_throttle"))
	_expect(dicSeen.done and dicSeen.crashes == 0 and dicSeen.wide < RoadNet.FLT_HALF_WIDTH, "easy: only the throttle held gets round in %s, %d crashes %s, widest %.1f m" % [ViewHud.clock(dicSeen.time), dicSeen.crashes, dicSeen.why.slice(0, 4), dicSeen.wide])
	# Steering about at random, as somebody new to it would.
	var rngKeys: RandomNumberGenerator = RandomNumberGenerator.new()
	rngKeys.seed = 5
	var dicKeys: Dictionary = {"next": 0.0, "steer": 0.0}
	dicSeen = _go(nodMain, RoadBike.FLT_EASY, func(fltTime: float) -> void:
		Input.action_press("bike_throttle")
		if fltTime >= float(dicKeys.next):
			dicKeys.next = fltTime + rngKeys.randf_range(0.2, 1.2)
			dicKeys.steer = [0.0, 0.0, 0.0, -0.4, 0.4][rngKeys.randi() % 5]
			Input.action_release("bike_left")
			Input.action_release("bike_right")
			if float(dicKeys.steer) != 0.0:
				Input.action_press("bike_left" if float(dicKeys.steer) < 0.0 else "bike_right", 0.4), 120.0)
	_expect(dicSeen.crashes <= 2, "easy: steering about at random for 2 minutes, %d crashes %s, widest %.1f m" % [dicSeen.crashes, dicSeen.why, dicSeen.wide])
	# It must not fight a player who means it.
	dicSeen = _go(nodMain, RoadBike.FLT_EASY, func(_fltTime: float) -> void: Input.action_press("bike_right"), 2.0, 3000.0, 25.0)
	_expect(dicSeen.wide > 2.0, "easy: full lean still leaves the line (%.1f m)" % dicSeen.wide)
	dicSeen = _go(nodMain, RoadBike.FLT_EASY, Callable(), 4.0)
	_expect(dicSeen.top < 0.5, "easy: it does not set off by itself")


## The help grows with fltHelp: more and more lean and braking up to easy, then throttle as well.
func _check_amounts(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	# A place on a straight where the bends leave far more than the bike can do, and the hardest braking for a bend after it.
	var fltStraight: float = 3000.0
	while fltStraight < objRoute.length() and objRoute.bend_speed_at(fltStraight + 25.0) * nodBike.fltEasyPace < nodBike.fltTopSpeed + 5.0:
		fltStraight += 20.0
	var fltBend: float = fltStraight + 100.0 # (Well past the bend it came out of.)
	while fltBend < objRoute.length() and objRoute.bend_speed_at(fltBend) > nodBike.fltTopSpeed * 0.6:
		fltBend += 4.0
	_expect(fltBend < objRoute.length(), "a straight at %.0f m, and room to brake for a bend at %.0f m" % [fltStraight, fltBend])
	# With nobody steering: how long it stays on the road, from many places. And the brakes when too fast for a bend, but
	# not on a straight.
	var bolFree: bool = true
	var fltStays: Array[float] = []
	var fltBrakes: Array[float] = []
	for fltHelp: float in [0.0, 0.15, 0.3, 0.4, RoadBike.FLT_EASY]:
		var fltSum: float = 0.0
		var intStarts: int = 0
		for intFrom: int in range(500, floori(objRoute.length()) - 500, 1500):
			intStarts += 1
			var arrOff: Array[float] = [15.0]
			_go(nodMain, fltHelp, func(fltTime: float) -> void:
				Input.action_press("bike_throttle", 0.5)
				if absf(nodBike.fltAcross) > RoadNet.FLT_HALF_WIDTH:
					arrOff[0] = minf(arrOff[0], fltTime), 15.0, float(intFrom), objRoute.speed_at(float(intFrom)) * 0.7)
			fltSum += arrOff[0]
		fltStays.append(fltSum / float(intStarts))
		nodBike.start(objRoute, fltBend, objRoute.bend_speed_at(fltBend) + 1.0)
		nodBike.set_process(false)
		nodBike.fltHelp = fltHelp
		nodBike._process(1.0 / 60.0)
		fltBrakes.append(nodBike.fltBrake)
		bolFree = bolFree and _is_free(nodBike, objRoute, fltStraight, fltHelp)
	for fltHelp: float in [0.75, 0.95]:
		bolFree = bolFree and _is_free(nodBike, objRoute, fltStraight, fltHelp)
	_expect(bolFree, "help 0 to 0.95: on a straight at nearly top speed the throttle stays fully open, with no brakes")
	var bolGrows: bool = fltBrakes[0] == 0.0
	for intStep: int in range(1, fltStays.size()):
		bolGrows = bolGrows and fltStays[intStep] > fltStays[intStep - 1] and fltBrakes[intStep] > fltBrakes[intStep - 1]
	_expect(bolGrows, "help 0, 0.15, 0.3, 0.4, 0.5: more and more, hands off it stays on the road for %s s of 15, too fast it brakes %s" % [fltStays.map(func(fltOne: float) -> String: return "%.1f" % fltOne), fltBrakes.map(func(fltOne: float) -> String: return "%.2f" % fltOne)])
	_expect(fltStays[2] < 9.0, "help 0.3: it still needs the player to steer")
	# No keys at all, but rolling: how far it gets in a minute.
	var fltGot: Array[float] = []
	var intCrashes: int = 0
	for fltHelp: float in [0.3, RoadBike.FLT_EASY, 0.6, 0.75, 0.9]:
		var dicRolling: Dictionary = _go(nodMain, fltHelp, Callable(), 60.0, 100.0, 12.0)
		intCrashes += int(dicRolling.crashes)
		fltGot.append(nodBike.fltAlong - 100.0)
	_expect(intCrashes == 0 and fltGot[0] < 100.0 and fltGot[1] < 100.0 and fltGot[1] < fltGot[2] and fltGot[2] < fltGot[3] and fltGot[3] < fltGot[4], "help 0.3, 0.5, 0.6, 0.75, 0.9: no throttle of its own up to 0.5, then more and more: %s m in a minute" % [fltGot.map(func(fltOne: float) -> String: return "%.0f" % fltOne)])
	var dicSeen: Dictionary = _go(nodMain, 0.9, func(fltTime: float) -> void:
		if fltTime < 1.0:
			Input.action_press("bike_throttle")
		else:
			Input.action_release("bike_throttle"))
	_expect(dicSeen.done and dicSeen.crashes == 0, "help 0.9: once set off it gets round by itself in %s, %d crashes" % [ViewHud.clock(dicSeen.time), dicSeen.crashes])
	_go(nodMain, 0.9, func(_fltTime: float) -> void:
		Input.action_press("bike_brake"), 5.9, 3000.0, 30.0)
	_expect(nodBike.fltSpeed < 0.5, "help 0.9: the brakes still stop it")
	dicSeen = _go(nodMain, 0.9, Callable(), 4.0)
	_expect(dicSeen.top < 0.5, "help 0.9: and it does not set off by itself")
	var fltF: Array[float] = []
	for fltNow: float in [0.0, 0.3, 0.5, 0.7, 1.0]:
		fltF.append(RoadBike.next_help(fltNow))
	_expect(fltF == [0.5, 0.5, 1.0, 1.0, 0.0], "F goes from none to easy to auto and back, also from in between")


## Nearly at top speed here with the throttle held: does the help leave it all to the player?
func _is_free(nodBike: RoadBike, objRoute: RoadRoute, fltPlace: float, fltHelp: float) -> bool:
	nodBike.start(objRoute, fltPlace, nodBike.fltTopSpeed * 0.98)
	nodBike.set_process(false)
	nodBike.fltHelp = fltHelp
	Input.action_press("bike_throttle")
	nodBike._process(1.0 / 60.0)
	Input.action_release("bike_throttle")
	nodBike.fltHelp = 0.0
	return nodBike.fltThrottle > 0.999 and nodBike.fltBrake == 0.0


func _check_auto(nodMain: Main) -> void:
	var dicSeen: Dictionary = _go(nodMain, RoadBike.FLT_AUTO, Callable())
	_expect(dicSeen.done and dicSeen.crashes == 0, "auto: gets round by itself in %s, %d crashes %s" % [ViewHud.clock(dicSeen.time), dicSeen.crashes, dicSeen.why.slice(0, 4)])


## Leans for a moment, lets go, and sees that the bike keeps the line it was left on, through whatever
## comes next, without swinging back.
func _check_lines(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	for fltHelp: float in [RoadBike.FLT_EASY, RoadBike.FLT_AUTO]:
		var fltOff: float = 0.0
		var fltBack: float = 0.0
		var fltLeast: float = INF
		var intCrashes: int = 0
		for fltFrom: float in [1000.0, 3000.0, 6000.0, 9000.0, 12000.0, 15000.0]:
			for strKey: String in ["bike_left", "bike_right"]:
				nodMain.ride_bike(true)
				nodBike.start(objRoute, fltFrom, objRoute.speed_at(fltFrom) * 0.7)
				nodBike.set_process(false)
				nodBike.fltHelp = fltHelp
				Input.action_press("bike_throttle")
				var fltSide: float = -1.0 if strKey == "bike_left" else 1.0
				var fltLeftAt: float = 0.0
				for intFrame: int in 1260:
					if intFrame == 60:
						Input.action_press(strKey, 0.5)
					elif intFrame == 100:
						Input.action_release(strKey)
						fltLeast = minf(fltLeast, nodBike.fltLine * fltSide)
						fltLeftAt = nodBike.fltAcross
					nodBike._process(1.0 / 60.0)
					if intFrame > 100 and intFrame < 280: # Straightening up: it should not head back to the middle.
						fltBack = maxf(fltBack, (fltLeftAt - nodBike.fltAcross) * fltSide)
					elif intFrame >= 280:
						fltOff = maxf(fltOff, absf(nodBike.fltAcross - objRoute.aside(nodBike.fltAlong, nodBike.fltLine)))
					if nodBike.bolCrashed:
						intCrashes += 1
						break
				Input.action_release("bike_throttle")
		_expect(intCrashes == 0 and fltLeast > 0.4 and fltOff < 1.1 and fltBack < 0.5, "%s: left alone it keeps its line for 20 s: moved over %.1f m or more, then never more than %.1f m off it, %d crashes %.1f m back at first" % ["easy" if fltHelp == RoadBike.FLT_EASY else "auto", fltLeast, fltOff, intCrashes, fltBack])
	for strKey: String in ["bike_left", "bike_right"]:
		var dicSeen: Dictionary = _go(nodMain, RoadBike.FLT_AUTO, func(_fltTime: float) -> void: Input.action_press(strKey), 60.0, 3000.0, 20.0)
		_expect(dicSeen.crashes == 0 and dicSeen.wide < RoadNet.FLT_HALF_WIDTH and dicSeen.wide > 2.0, "auto: %s held for a minute stays on the road (%.1f m), %d crashes" % [strKey.trim_prefix("bike_"), dicSeen.wide, dicSeen.crashes])


## A short nudge on a straight, in easy and auto: the bike eases straight again, with no hard lean the other
## way and no drift back.
func _check_nudge(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltFrom: float = 1000.0
	while fltFrom < objRoute.length() and range(0, 300, 10).any(func(intOn: int) -> bool: return absf(objRoute.bend_at(fltFrom + intOn)) > 0.0012):
		fltFrom += 20.0
	for fltHelp: float in [RoadBike.FLT_EASY, RoadBike.FLT_AUTO]:
		for fltAtSpeed: float in [15.0, 30.0, 45.0]:
			for strKey: String in ["bike_left", "bike_right"]:
				var fltSide: float = -1.0 if strKey == "bike_left" else 1.0
				var fltMost: float = 0.0
				var fltOther: float = 0.0
				var fltFurthest: float = 0.0
				nodMain.ride_bike(true)
				nodBike.start(objRoute, fltFrom, fltAtSpeed)
				nodBike.set_process(false)
				nodBike.fltHelp = fltHelp
				Input.action_press("bike_throttle", 0.3)
				for intFrame: int in 270:
					if intFrame == 30:
						Input.action_press(strKey)
					elif intFrame == 54:
						Input.action_release(strKey)
					nodBike._process(1.0 / 60.0)
					if intFrame >= 30:
						fltMost = maxf(fltMost, rad_to_deg(nodBike.fltLean) * fltSide)
						fltOther = maxf(fltOther, rad_to_deg(nodBike.fltLean) * -fltSide)
						fltFurthest = maxf(fltFurthest, nodBike.fltAcross * fltSide)
				Input.action_release("bike_throttle")
				var fltBack: float = fltFurthest - nodBike.fltAcross * fltSide
				_expect(fltOther < fltMost * 0.6 and fltBack < 0.3 and fltFurthest < RoadNet.FLT_HALF_WIDTH, "%s: nudged %s at %.0f mph leans %.0f°, then %.0f° the other way; %.1f m across, %.1f m back" % ["easy" if fltHelp == RoadBike.FLT_EASY else "auto", strKey.trim_prefix("bike_"), fltAtSpeed * ViewHud.FLT_MPH, fltMost, fltOther, fltFurthest, fltBack])


## The automatic rider holds the controls as a player would, for this many laps.
func _ride_laps(nodMain: Main, intLaps: int, fltPace: float, fltHelp: float = 0.0, fltCrashAt: float = INF) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	nodMain.ride_bike(true)
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodBike.fltHelp = fltHelp
	nodBike.bolUseOverride = true
	var fltTime: float = 0.0
	while nodBike.intLap <= intLaps and fltTime < objRoute.fltLapTime * 2.5 * float(intLaps):
		RoadRider.ride(nodBike, objRoute, fltPace)
		nodBike._process(1.0 / 60.0)
		fltTime += 1.0 / 60.0
		if fltTime > fltCrashAt:
			fltCrashAt = INF
			nodBike.crash("on purpose")
	nodBike.bolUseOverride = false
	nodBike.fltHelp = 0.0


func _check_ghost(nodMain: Main) -> void:
	var nodGhost: GhostRider = nodMain.nodGhost
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	nodGhost.set_process(false)
	var bytBefore: PackedByteArray = FileAccess.get_file_as_bytes(nodGhost._path()) # The player's own, put back at the end.
	nodGhost.dicBest = {}
	nodGhost.bolOn = true
	nodMain.ride_bike(true)
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodGhost._show()
	_expect(not nodGhost.visible and is_inf(nodGhost.gap()), "ghost: none before the first lap")
	nodGhost.bolOn = false
	_ride_laps(nodMain, 1, 0.8, 0.0, 20.0)
	_expect(nodGhost.dicBest.is_empty(), "ghost: a lap with a crash is not kept")
	_ride_laps(nodMain, 2, 0.85)
	_expect(nodGhost.dicBest.keys() == ["own_standing", "own_flying"], "ghost: a lap from the start and a flying one are kept, even with it off")
	if nodGhost.dicBest.size() < 2:
		return
	var fltStanding: float = nodGhost.dicBest.own_standing.time
	var fltFlying: float = nodGhost.dicBest.own_flying.time
	nodGhost._fltNotes = nodGhost.dicBest.own_standing.notes
	var intNotes: int = floori(float(nodGhost._fltNotes.size()) / GhostRider.INT_EACH)
	var fltBefore: float = -1.0
	var bolOnwards: bool = true
	for intNote: int in intNotes:
		bolOnwards = bolOnwards and nodGhost._note(intNote, 5) >= fltBefore
		fltBefore = nodGhost._note(intNote, 5)
	_expect(bolOnwards and absf(fltBefore - objRoute.length()) < 30.0 and absf(float(intNotes) * GhostRider.FLT_EVERY - fltStanding) < 0.3 and fltFlying < fltStanding, "ghost: always onwards, for the whole lap, %s from the start and %s flying" % [ViewHud.clock(fltStanding), ViewHud.clock(fltFlying)])
	_ride_laps(nodMain, 1, 0.75)
	_expect(nodGhost.dicBest.own_standing.time == fltStanding, "ghost: a slower lap does not take its place")
	_ride_laps(nodMain, 1, 0.88)
	_expect(nodGhost.dicBest.own_standing.time < fltStanding, "ghost: a quicker one does (%.1f s quicker)" % (fltStanding - float(nodGhost.dicBest.own_standing.time)))
	_ride_laps(nodMain, 1, 0.8, RoadBike.FLT_EASY)
	_expect(nodGhost.dicBest.has("easy_standing") and is_equal_approx(nodGhost.dicBest.easy_standing.help, RoadBike.FLT_EASY), "ghost: easy laps are kept apart, with the help they had")
	nodBike.fltSurface = 0.75
	_ride_laps(nodMain, 1, 0.85)
	nodBike.fltSurface = 1.0
	_expect(nodGhost.dicBest.has("wet_own_standing"), "ghost: and so are wet ones")
	_ride_laps(nodMain, 1, 0.92, RoadBike.FLT_AUTO)
	_expect(nodGhost.dicBest.size() == 4, "ghost: a lap the bike rode by itself is not kept")
	# Over the line backwards and forwards again is not a lap.
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodGhost._on_lapped(25.0)
	_expect(nodGhost.dicBest.own_standing.time > 60.0, "ghost: only the whole route counts as a lap")
	var dicKept: Dictionary = nodGhost.dicBest
	nodGhost.dicBest = {}
	nodGhost._load()
	_expect(nodGhost.dicBest == dicKept, "ghost: kept on the disk (%.0f KB)" % (float(FileAccess.get_file_as_bytes(nodGhost._path()).size()) / 1024.0))
	_check_pace(nodMain)
	# Racing it: on the bike at the start, then far round.
	nodGhost.bolOn = true
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodGhost._show()
	_expect(nodGhost.visible and nodGhost._nodModel.global_position.distance_to(nodBike.global_position) < 1.0, "ghost: starts beside the player")
	for intFrame: int in 300:
		nodBike._process(1.0 / 60.0)
	nodGhost._show()
	_expect(nodGhost.visible and absf(nodGhost.gap() - 5.0) < 1.0, "ghost: 5 s in front of a player who stays put (%.1f s)" % nodGhost.gap())
	nodBike.intLap = 2
	nodBike.fltClock = 60.0
	nodGhost._show()
	nodBike.fltAlong = nodGhost._note(500, 5)
	_expect(nodGhost.visible and absf(nodGhost.gap() - 10.0) < 0.3, "ghost: on a flying lap, 10 s in front (%.1f s)" % nodGhost.gap())
	nodBike.fltHelp = RoadBike.FLT_AUTO
	nodGhost._show()
	_expect(not nodGhost.visible and is_inf(nodGhost.gap()), "ghost: not there on an auto ride")
	nodBike.fltHelp = 0.0
	nodBike.start(objRoute, 2000.0)
	nodBike.set_process(false)
	nodGhost._show()
	_expect(not nodGhost.visible, "ghost: not there after getting on half way")
	if bytBefore.is_empty():
		DirAccess.remove_absolute(nodGhost._path())
	else:
		var objFile: FileAccess = FileAccess.open(nodGhost._path(), FileAccess.WRITE)
		objFile.store_buffer(bytBefore)
		objFile.close()


## Puts the bike this many metres round the route, as riding there would, and does one step.
func _step_at(nodBike: RoadBike, fltPlace: float) -> void:
	nodBike.fltAlong = fposmod(fltPlace, nodBike.objRoute.length())
	nodBike.place(nodBike._on_route(nodBike.fltAlong))
	nodBike.step(1.0 / 60.0)


## In steps of 40 m, from one place to another; below 0 is before the line.
func _walk(nodBike: RoadBike, fltFrom: float, fltTo: float) -> void:
	for intStep: int in range(1, ceili(absf(fltTo - fltFrom) / 40.0) + 1):
		_step_at(nodBike, move_toward(fltFrom, fltTo, 40.0 * float(intStep)))


func _check_line_crossed(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltLap: float = objRoute.length()
	var arrLaps: Array[int] = [] # RoadBike.intLap at each time over the line.
	var cbLapped: Callable = func(_fltSeconds: float) -> void: arrLaps.append(nodBike.intLap)
	nodBike.lapped.connect(cbLapped)
	nodBike.fltHelp = 0.0
	nodMain.ride_bike(true)
	nodBike.set_process(false)
	for intTime: int in 3:
		_walk(nodBike, 0.0, -30.0)
		nodBike.fltClock += 30.0
		_walk(nodBike, -30.0, 10.0)
	_expect(arrLaps.is_empty() and nodBike.intLap == 1 and nodBike.fltClock > 90.0, "laps: back over the line and forward again, three times, is none, and the clock runs on")
	_walk(nodBike, 10.0, fltLap + 10.0)
	_expect(arrLaps == [1] and nodBike.intLap == 2 and nodBike.fltClock < 1.0, "laps: all the way round is one, and starts the clock again")
	nodBike.fltClock = 30.0
	_walk(nodBike, 10.0, -30.0)
	_walk(nodBike, -30.0, 10.0)
	_expect(arrLaps == [1] and nodBike.fltClock > 30.0, "laps: nor is rolling back after a whole lap")
	nodBike.crash("on purpose")
	for intFrame: int in 240:
		nodBike._process(1.0 / 60.0)
	_expect(not nodBike.bolCrashed and nodBike.intLap == 2 and arrLaps == [1], "laps: a crash by the line changes nothing")
	_walk(nodBike, nodBike.fltAlong, 3000.0)
	_step_at(nodBike, 6000.0)
	_expect(nodBike.intLap == 0, "laps: cutting out 3 km leaves the lap without a time")
	_walk(nodBike, 6000.0, fltLap + 10.0)
	_expect(arrLaps == [1, 0] and nodBike.intLap == 2 and nodBike.fltClock < 1.0, "laps: the clock starts again at the line")
	_walk(nodBike, 10.0, -fltLap * 0.6)
	_expect(nodBike.intLap == 0 and arrLaps == [1, 0], "laps: nor is there one for riding round the wrong way")
	_walk(nodBike, fltLap * 0.4, fltLap + 10.0)
	_expect(arrLaps == [1, 0, 0] and nodBike.fltClock < 1.0, "laps: from there too it starts at the line")
	nodBike.start(objRoute, 20.0)
	nodBike.set_process(false)
	_walk(nodBike, 20.0, -30.0)
	_walk(nodBike, -30.0, 10.0)
	_expect(arrLaps == [1, 0, 0, 0] and nodBike.intLap == 2, "laps: got on past the line, back and over it starts one")
	nodBike.lapped.disconnect(cbLapped)


func _check_stats(nodMain: Main) -> void:
	var nodStats: RideStats = nodMain.nodStats
	var nodBike: RoadBike = nodMain.nodBike
	var objNet: RoadNet = nodMain.get_net()
	var objRoute: RoadRoute = objNet.arrRoutes[nodMain.intRoute]
	var strWas: String = RideStats.strFolder
	RideStats.strFolder = "user://help_check_stats"
	var strFile: String = RideStats.path((nodMain.nodTerrain.settings as IslandSettings).file_key())
	if FileAccess.file_exists(strFile):
		DirAccess.remove_absolute(strFile)
	_expect(RideStats.time_text(0.0) == "0:00.0" and RideStats.time_text(59.99) == "0:59.9" and RideStats.time_text(372.4) == "6:12.4" and RideStats.time_text(3600.0) == "60:00.0" and RideStats.time_text(INF) == "–", "stats: times as text")
	nodStats.prepare(objNet)
	_expect(nodStats.dicRoutes.size() == objNet.arrRoutes.size() and nodStats.fltMetres == 0.0 and nodStats.intCrashes == 0, "stats: all from zero at first")
	var arrTimes: Array[float] = []
	var cbLapped: Callable = func(fltSeconds: float) -> void: arrTimes.append(fltSeconds)
	nodBike.lapped.connect(cbLapped)
	_ride_laps(nodMain, 2, 0.85, 0.0, 20.0)
	var objDry: RideStats.Laps = nodStats.laps(objRoute.strName, RideStats.STR_DRY)
	var intTop: int = objDry.arrBest[0].intScore
	_expect(arrTimes.size() == 2 and objDry.intCount == 2 and is_equal_approx(objDry.objQuickest.fltSeconds, arrTimes.min()) and intTop == RideStats.score(objRoute.length(), arrTimes.min(), 0.0) and absi(objDry.average() * 2 - intTop - objDry.arrBest[1].intScore) <= 1, "stats: two laps, the first with a crash: quickest %s, score %d, average %d" % [RideStats.time_text(objDry.objQuickest.fltSeconds), intTop, objDry.average()])
	_expect(nodStats.intCrashes == 1 and absf(nodStats.fltMetres - objRoute.length() * 2.0) < objRoute.length() * 0.02, "stats: 1 crash, %.2f miles for 2 laps of %.2f" % [nodStats.fltMetres / ViewHud.FLT_MILE, objRoute.length() / ViewHud.FLT_MILE])
	_ride_laps(nodMain, 1, 0.8, 0.3)
	_expect(objDry.intCount == 3 and objDry.arrBest.size() == 3 and is_equal_approx(objDry.arrBest[2].fltHelp, 0.3) and objDry.arrBest[2].intScore == RideStats.score(objRoute.length(), arrTimes[2], 0.3), "stats: a lap with help is in the same list, for fewer points (%d)" % objDry.arrBest[-1].intScore)
	_check_scores()
	# The most help counts, also when it is gone before the line, but not what was chosen before setting off.
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodBike.fltHelp = 0.9
	nodBike.step(1.0 / 60.0)
	var bolStill: bool = nodBike.fltLapHelp == 0.0
	for fltUsed: float in [0.2, 0.6, 0.1]:
		nodBike.fltHelp = fltUsed
		nodBike.fltSpeed = 20.0
		nodBike.step(1.0 / 60.0)
	_expect(bolStill and is_equal_approx(nodBike.fltLapHelp, 0.6), "stats: the most help used in the lap counts, not what was set before riding off (%.2f)" % nodBike.fltLapHelp)
	nodBike.fltHelp = 0.0
	nodBike.fltSurface = 0.75
	nodBike.bolTyreWarmth = true
	_ride_laps(nodMain, 1, 0.8)
	_expect(objDry.intCount == 3 and nodStats.laps(objRoute.strName, RideStats.STR_WET).intCount == 1 and nodStats.intCrashes == 1, "stats: a lap on a wet road is kept apart, ridden on cold tyres without a crash")
	nodBike.fltSurface = 1.0
	nodBike.bolTyreWarmth = false
	var fltMetres: float = nodStats.fltMetres
	_ride_laps(nodMain, 1, 0.92, RoadBike.FLT_AUTO)
	_expect(objDry.intCount == 3 and nodStats.fltMetres == fltMetres, "stats: auto counts for nothing")
	nodBike.lapped.disconnect(cbLapped)
	for intLap: int in 6:
		objDry.add(1000.0 + float(intLap), 0.0)
	_expect(absi(objDry.average() - RideStats.score(objRoute.length(), 1003.0, 0.0)) <= 1 and objDry.intCount == 9 and objDry.arrBest.size() == RideStats.INT_BEST and objDry.arrBest[0].intScore == intTop, "stats: the average is of the last 5, and the best 5 are kept")
	nodStats._bolChanged = true
	nodStats.save()
	nodStats.prepare(objNet)
	var objLoaded: RideStats.Laps = nodStats.laps(objRoute.strName, RideStats.STR_DRY)
	_expect(objLoaded != objDry and objLoaded.intCount == 9 and objLoaded.objQuickest.fltSeconds == objDry.objQuickest.fltSeconds and RideStats._pack(objLoaded.arrBest) == RideStats._pack(objDry.arrBest) and RideStats._pack(objLoaded.arrLast) == RideStats._pack(objDry.arrLast) and objLoaded.arrBest[0].intScore == intTop and nodStats.laps(objRoute.strName, RideStats.STR_WET).intCount == 1 and is_equal_approx(nodStats.fltMetres, fltMetres) and nodStats.intCrashes == 1, "stats: kept on the disk")
	var cfgFile: ConfigFile = ConfigFile.new()
	cfgFile.load(strFile)
	cfgFile.set_value(objRoute.strName, "key", 5)
	cfgFile.set_value("island", "metres", "far")
	cfgFile.set_value("island", "crashes", -3)
	cfgFile.save(strFile)
	nodStats.prepare(objNet)
	objLoaded = nodStats.laps(objRoute.strName, RideStats.STR_DRY)
	_expect(objLoaded.intCount == 9 and is_inf(objLoaded.objQuickest.fltSeconds) and objLoaded.arrBest.is_empty() and objLoaded.average() == -1, "stats: on a road that has changed the laps stay, the times go")
	_expect(nodStats.fltMetres == 0.0 and nodStats.intCrashes == 0, "stats: nonsense in the file is ignored")
	# From before there were scores.
	cfgFile = ConfigFile.new()
	cfgFile.set_value("island", "version", RideStats.INT_VERSION)
	cfgFile.set_value(objRoute.strName, "key", hash(objRoute.vc3Points))
	for strOld: String in ["alone", "helped", "sidecar_wet_helped"]:
		cfgFile.set_value(objRoute.strName, strOld + "_laps", 7)
		cfgFile.set_value(objRoute.strName, strOld + "_best", 390.0 if strOld == "helped" else 400.0)
		cfgFile.set_value(objRoute.strName, strOld + "_last", PackedFloat64Array([410.0, 420.0]))
	cfgFile.save(strFile)
	for intTime: int in 2: # Read the old way, then as saved the new way.
		nodStats.prepare(objNet)
		objLoaded = nodStats.laps(objRoute.strName, RideStats.STR_DRY)
		var objSide: RideStats.Laps = nodStats.laps(objRoute.strName, "sidecar_wet")
		_expect(objLoaded.intCount == 14 and objLoaded.arrBest.size() == 3 and objLoaded.arrBest[0].intScore == RideStats.score(objRoute.length(), 400.0, 0.0) and objLoaded.objQuickest.fltSeconds == 390.0 and objLoaded.objQuickest.intScore == -1, "stats: older laps ridden alone have scores, those with help only times%s" % (", also once saved again" if intTime == 1 else ""))
		_expect(objSide.intCount == 7 and objSide.arrBest.is_empty() and objSide.average() == -1 and objSide.objQuickest.fltSeconds == 400.0, "stats: and each stays with its bike and road")
		nodStats._bolChanged = true
		nodStats.save()
	nodStats._bolReady = false # (So it is not saved again on the way out.)
	DirAccess.remove_absolute(strFile)
	DirAccess.remove_absolute(RideStats.strFolder)
	RideStats.strFolder = strWas


## The points of a lap, and the order of the list.
func _check_scores() -> void:
	var fltHour: float = ViewHud.FLT_MILE * 100.0 # 100 miles in an hour.
	_expect(RideStats.score(fltHour, 3600.0, 0.0) == 1000 and RideStats.score(fltHour, 3600.0, 0.3) == 700 and RideStats.score(fltHour, 3600.0, 0.9) == 100 and RideStats.score(fltHour, 3600.0, 1.0) == 0, "stats: 100 mph is 1000 points, 700 with 0.3 help, 100 with 0.9 and none on auto")
	var objLaps: RideStats.Laps = RideStats.Laps.new()
	objLaps.fltLong = fltHour
	for arrLap: Array in [[3600.0, 0.3], [3000.0, 0.9], [4000.0, 0.0], [3500.0, RideStats.FLT_UNKNOWN], [2000.0, 0.95]]:
		objLaps.add(arrLap[0], arrLap[1])
	var arrTimes: Array = objLaps.arrBest.map(func(objLap: RideStats.Lap) -> float: return objLap.fltSeconds)
	_expect(arrTimes == [4000.0, 3600.0, 3000.0, 2000.0] and objLaps.objQuickest.fltSeconds == 2000.0 and objLaps.intCount == 5, "stats: ranked by score, not by time")


## The pace of a ghost with another amount of help than the player.
func _check_pace(nodMain: Main) -> void:
	var nodGhost: GhostRider = nodMain.nodGhost
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltNotes: PackedFloat32Array = nodGhost.dicBest.own_standing.notes
	var dicKept: Dictionary = nodGhost.dicBest
	nodGhost.dicBest = {"easy_standing": {"time": 100.0, "help": 0.3, "notes": fltNotes}}
	nodGhost.bolOn = true
	var fltMoments: Array[float] = []
	for fltHelp: float in [0.2, 0.3, 0.0, 0.5]:
		nodBike.start(objRoute)
		nodBike.set_process(false)
		nodBike.fltHelp = fltHelp
		nodGhost._show()
		nodBike.fltClock = 50.0
		nodGhost._show()
		fltMoments.append(snappedf(nodGhost._moment(), 0.01))
	_expect(fltMoments == [45.0, 50.0, 35.0, 60.0], "ghost: ridden with 0.3 help, after 50 s against 0.2, 0.3, none and 0.5 it has come as far as in %s s" % [fltMoments])
	nodBike.fltAlong = nodGhost._note(500, 5)
	_expect(absf(nodGhost.gap() - 10.0 / 1.2) < 0.1, "ghost: and is in front by the player's clock (%.1f s)" % nodGhost.gap())
	# More help on the way: faster from there on, without a jump. Less again changes nothing.
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodBike.fltHelp = 0.3
	nodGhost._show()
	nodBike.fltClock = 50.0
	nodBike.fltHelp = 0.5
	nodBike.fltLapHelp = 0.5
	nodGhost._show()
	var fltThen: float = nodGhost._moment()
	nodBike.fltHelp = 0.3
	nodBike.fltClock = 60.0
	nodGhost._show()
	var fltLater: float = nodGhost._moment()
	nodBike.fltLapHelp = 0.0
	nodBike.fltClock = 1.0
	nodGhost._show()
	_expect(is_equal_approx(fltThen, 50.0) and is_equal_approx(fltLater, 62.0) and is_equal_approx(nodGhost._moment(), 1.0), "ghost: help added on the way speeds it up from there, until the next lap")
	# With and without help: the better score is raced. Of a lap from before, the help is not known.
	nodGhost.dicBest = {"own_standing": {"time": 100.0, "help": 0.0, "notes": fltNotes}, "easy_standing": {"time": 80.0, "help": 0.1, "notes": fltNotes}}
	var bolHelped: bool = nodGhost._lap_raced().time == 80.0
	nodGhost.dicBest.easy_standing.help = 0.4
	var bolAlone: bool = nodGhost._lap_raced().time == 100.0
	nodGhost.dicBest = {"easy_standing": {"time": 80.0, "notes": fltNotes}}
	_expect(bolHelped and bolAlone and nodGhost.pace() == 1.0, "ghost: the lap with the better score is raced, and an old one with help as it was ridden")
	nodBike.fltHelp = 0.0
	nodGhost.dicBest = dicKept


func _check_map(nodMain: Main) -> void:
	var nodMap: RouteMap = nodMain.nodMap
	var bolInside: bool = true
	for intRoute: int in nodMain.get_net().arrRoutes.size():
		nodMap.show_route(nodMain.get_net().arrRoutes[intRoute])
		for vc3Point: Vector3 in nodMain.get_net().arrRoutes[intRoute].vc3Points:
			bolInside = bolInside and Rect2(Vector2.ZERO, nodMap.size).has_point(nodMap.on_map(vc3Point))
		bolInside = bolInside and maxf(nodMap.size.x, nodMap.size.y) < RouteMap.FLT_SIZE + RouteMap.FLT_TIME + 1.0 and nodMap.get_global_rect().end.x < nodMap.get_viewport_rect().size.x
	_expect(bolInside, "map: every route fits")
	nodMain.choose_route(nodMain.intRoute)
	nodMain.ride_bike(true)
	nodMap._process(0.0)
	_expect(nodMap._ctlYou.position.distance_to(nodMap.on_map(nodMain.nodTerrain.to_world(nodMain.nodBike.global_position))) < 0.1, "map: the dot is where the bike is")
	# Zoomed: ahead is up from anywhere on the route, and the top edge is the distance set.
	nodMap.show_view(RouteMap.View.ZOOMED)
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var bolUp: bool = true
	var bolSides: bool = true
	var bolRoads: bool = true
	var intMost: int = 0
	var intSlowest: int = 0
	for intFrom: int in range(0, floori(objRoute.length()), 700):
		nodBike.start(objRoute, float(intFrom))
		nodBike.set_process(false)
		var intBegan: int = Time.get_ticks_usec()
		nodMap._process(1.0 / 60.0)
		intSlowest = maxi(intSlowest, Time.get_ticks_usec() - intBegan)
		var vc3You: Vector3 = nodMain.nodTerrain.to_world(nodBike.global_position)
		var vc3Right: Vector3 = nodBike.forward().cross(Vector3.UP)
		bolUp = bolUp and nodMap.on_zoomed(vc3You + nodBike.forward() * RouteMap.FLT_MILE).distance_to(Vector2(RouteMap.VC2_ZOOMED.x * 0.5, RouteMap.FLT_TIME)) < 1.0
		bolSides = bolSides and nodMap.on_zoomed(vc3You + vc3Right * 300.0).x > nodMap.on_zoomed(vc3You).x + 20.0
		bolRoads = bolRoads and not nodMap._arrNearRoute.is_empty()
		intMost = maxi(intMost, nodMap._arrNearRoute.size())
	_expect(bolUp, "zoomed map: a mile ahead is the middle of its top edge, all round the route")
	_expect(bolSides, "zoomed map: right is right")
	_expect(bolRoads, "zoomed map: at most %d pieces of route, %.2f ms to find them" % [intMost, float(intSlowest) / 1000.0])
	nodMap.fltZoomTimes = 0.5
	nodMap._process(0.0)
	_expect(nodMap.on_zoomed(nodMain.nodTerrain.to_world(nodBike.global_position) + nodBike.forward() * RouteMap.FLT_MILE * 0.5).y < RouteMap.FLT_TIME + 1.0, "zoomed map: half a mile when the options say so")
	nodMap.fltZoomTimes = 1.0
	nodMap.show_view(RouteMap.View.FULL)
