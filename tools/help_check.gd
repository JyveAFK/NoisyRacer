extends SceneTree
## Checks what rides, or helps to: easy mode and the auto ride round a route, the ghost of the best lap, and the
## route map. godot --headless --path . -s tools/help_check.gd [-- --route=0 --part=easy|line|auto|ghost]
## Without --part it does them all. The world is run by hand, so this is quicker than real time.

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var strPart: String = ""
	var intRoute: int = 0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			strPart = strArg.trim_prefix("--part=")
		elif strArg.begins_with("--route="):
			intRoute = int(strArg.trim_prefix("--route="))
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	nodMain.choose_route(intRoute)
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	if strPart in ["", "easy"]:
		_check_easy(nodMain)
	if strPart in ["", "line"]:
		_check_lines(nodMain)
		_check_nudge(nodMain)
	if strPart in ["", "auto"]:
		_check_auto(nodMain)
	if strPart in ["", "ghost"]:
		_check_ghost(nodMain)
	_check_map(nodMain)
	print("[help_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[help_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


## Rides until the lap is done, or for some seconds. cbKeys, a func(fltTime), presses the keys.
func _go(nodMain: Main, intHelp: RoadBike.Help, cbKeys: Callable, fltSeconds: float = INF, fltFrom: float = 0.0, fltAtSpeed: float = 0.0) -> Dictionary:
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
	nodBike.intHelp = intHelp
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
	nodBike.intHelp = RoadBike.Help.NONE
	for strAction: String in ["bike_throttle", "bike_brake", "bike_left", "bike_right"]:
		Input.action_release(strAction)
	return dicSeen


func _check_easy(nodMain: Main) -> void:
	var dicSeen: Dictionary = _go(nodMain, RoadBike.Help.EASY, func(_fltTime: float) -> void: Input.action_press("bike_throttle"))
	_expect(dicSeen.done and dicSeen.crashes == 0 and dicSeen.wide < RoadNet.FLT_HALF_WIDTH, "easy: only the throttle held gets round in %s, %d crashes %s, widest %.1f m" % [ViewHud.clock(dicSeen.time), dicSeen.crashes, dicSeen.why.slice(0, 4), dicSeen.wide])
	# Steering about at random, as somebody new to it would.
	var rngKeys: RandomNumberGenerator = RandomNumberGenerator.new()
	rngKeys.seed = 5
	var dicKeys: Dictionary = {"next": 0.0, "steer": 0.0}
	dicSeen = _go(nodMain, RoadBike.Help.EASY, func(fltTime: float) -> void:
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
	dicSeen = _go(nodMain, RoadBike.Help.EASY, func(_fltTime: float) -> void: Input.action_press("bike_right"), 2.0, 3000.0, 25.0)
	_expect(dicSeen.wide > 2.0, "easy: full lean still leaves the line (%.1f m)" % dicSeen.wide)
	dicSeen = _go(nodMain, RoadBike.Help.EASY, Callable(), 4.0)
	_expect(dicSeen.top < 0.5, "easy: it does not set off by itself")


func _check_auto(nodMain: Main) -> void:
	var dicSeen: Dictionary = _go(nodMain, RoadBike.Help.AUTO, Callable())
	_expect(dicSeen.done and dicSeen.crashes == 0, "auto: gets round by itself in %s, %d crashes %s" % [ViewHud.clock(dicSeen.time), dicSeen.crashes, dicSeen.why.slice(0, 4)])


## Leans for a moment, lets go, and sees that the bike keeps the line it was left on, through whatever
## comes next, without swinging back.
func _check_lines(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	for intHelp: RoadBike.Help in [RoadBike.Help.EASY, RoadBike.Help.AUTO]:
		var fltOff: float = 0.0
		var fltBack: float = 0.0
		var fltLeast: float = INF
		var intCrashes: int = 0
		for fltFrom: float in [1000.0, 3000.0, 6000.0, 9000.0, 12000.0, 15000.0]:
			for strKey: String in ["bike_left", "bike_right"]:
				nodMain.ride_bike(true)
				nodBike.start(objRoute, fltFrom, objRoute.speed_at(fltFrom) * 0.7)
				nodBike.set_process(false)
				nodBike.intHelp = intHelp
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
		_expect(intCrashes == 0 and fltLeast > 0.4 and fltOff < 1.1 and fltBack < 0.5, "%s: left alone it keeps its line for 20 s: moved over %.1f m or more, then never more than %.1f m off it, %d crashes %.1f m back at first" % ["easy" if intHelp == RoadBike.Help.EASY else "auto", fltLeast, fltOff, intCrashes, fltBack])
	for strKey: String in ["bike_left", "bike_right"]:
		var dicSeen: Dictionary = _go(nodMain, RoadBike.Help.AUTO, func(_fltTime: float) -> void: Input.action_press(strKey), 60.0, 3000.0, 20.0)
		_expect(dicSeen.crashes == 0 and dicSeen.wide < RoadNet.FLT_HALF_WIDTH and dicSeen.wide > 2.0, "auto: %s held for a minute stays on the road (%.1f m), %d crashes" % [strKey.trim_prefix("bike_"), dicSeen.wide, dicSeen.crashes])


## A short nudge on a straight, in easy and auto: the bike eases straight again, with no hard lean the other
## way and no drift back.
func _check_nudge(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltFrom: float = 1000.0
	while fltFrom < objRoute.length() and range(0, 300, 10).any(func(intOn: int) -> bool: return absf(objRoute.bend_at(fltFrom + intOn)) > 0.0012):
		fltFrom += 20.0
	for intHelp: RoadBike.Help in [RoadBike.Help.EASY, RoadBike.Help.AUTO]:
		for fltAtSpeed: float in [15.0, 30.0, 45.0]:
			for strKey: String in ["bike_left", "bike_right"]:
				var fltSide: float = -1.0 if strKey == "bike_left" else 1.0
				var fltMost: float = 0.0
				var fltOther: float = 0.0
				var fltFurthest: float = 0.0
				nodMain.ride_bike(true)
				nodBike.start(objRoute, fltFrom, fltAtSpeed)
				nodBike.set_process(false)
				nodBike.intHelp = intHelp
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
				_expect(fltOther < fltMost * 0.6 and fltBack < 0.3 and fltFurthest < RoadNet.FLT_HALF_WIDTH, "%s: nudged %s at %.0f mph leans %.0f°, then %.0f° the other way; %.1f m across, %.1f m back" % ["easy" if intHelp == RoadBike.Help.EASY else "auto", strKey.trim_prefix("bike_"), fltAtSpeed * ViewHud.FLT_MPH, fltMost, fltOther, fltFurthest, fltBack])


## The automatic rider holds the controls as a player would, for this many laps.
func _ride_laps(nodMain: Main, intLaps: int, fltPace: float, intHelp: RoadBike.Help = RoadBike.Help.NONE, fltCrashAt: float = INF) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	nodMain.ride_bike(true)
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodBike.intHelp = intHelp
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
	nodBike.intHelp = RoadBike.Help.NONE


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
	_ride_laps(nodMain, 1, 0.8, RoadBike.Help.NONE, 20.0)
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
	_ride_laps(nodMain, 1, 0.8, RoadBike.Help.EASY)
	_expect(nodGhost.dicBest.has("easy_standing"), "ghost: easy laps are kept apart")
	_ride_laps(nodMain, 1, 0.92, RoadBike.Help.AUTO)
	_expect(nodGhost.dicBest.size() == 3, "ghost: a lap the bike rode by itself is not kept")
	# Over the line backwards and forwards again is not a lap.
	nodBike.start(objRoute)
	nodBike.set_process(false)
	nodGhost._on_lapped(25.0)
	_expect(nodGhost.dicBest.own_standing.time > 60.0, "ghost: only the whole route counts as a lap")
	var dicKept: Dictionary = nodGhost.dicBest
	nodGhost.dicBest = {}
	nodGhost._load()
	_expect(nodGhost.dicBest == dicKept, "ghost: kept on the disk (%.0f KB)" % (float(FileAccess.get_file_as_bytes(nodGhost._path()).size()) / 1024.0))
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
	nodBike.intHelp = RoadBike.Help.AUTO
	nodGhost._show()
	_expect(not nodGhost.visible and is_inf(nodGhost.gap()), "ghost: not there on an auto ride")
	nodBike.intHelp = RoadBike.Help.NONE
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


func _check_map(nodMain: Main) -> void:
	var nodMap: RouteMap = nodMain.nodMap
	var bolInside: bool = true
	for intRoute: int in nodMain.get_net().arrRoutes.size():
		nodMap.show_route(nodMain.get_net().arrRoutes[intRoute])
		for vc3Point: Vector3 in nodMain.get_net().arrRoutes[intRoute].vc3Points:
			bolInside = bolInside and Rect2(Vector2.ZERO, nodMap.size).has_point(nodMap.on_map(vc3Point))
		bolInside = bolInside and maxf(nodMap.size.x, nodMap.size.y) < RouteMap.FLT_SIZE + 1.0 and nodMap.get_global_rect().end.x < nodMap.get_viewport_rect().size.x
	_expect(bolInside, "map: every route fits")
	nodMain.ride_bike(true)
	nodMap._process(0.0)
	_expect(nodMap._ctlYou.position.distance_to(nodMap.on_map(nodMain.nodTerrain.to_world(nodMain.nodBike.global_position))) < 0.1, "map: the dot is where the bike is")
