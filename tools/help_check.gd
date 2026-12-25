extends SceneTree
## Checks what rides, or helps to: easy mode and the auto ride round a route, the first ghost, and the
## route map. godot --headless --path . -s tools/help_check.gd [-- --route=0 --part=easy|auto|ghost]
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


func _check_ghost(nodMain: Main) -> void:
	var nodGhost: GhostRider = nodMain.nodGhost
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	nodGhost.set_process(false)
	nodGhost.bolOn = true
	nodGhost._clear() # A new recording, whatever is on the disk.
	var intFrames: int = 0
	var intMost: int = 0
	while not nodGhost.bolDone and intFrames < 60 * 180:
		var intStart: int = Time.get_ticks_usec()
		nodGhost._record(GhostRider.INT_BUDGET)
		intMost = maxi(intMost, Time.get_ticks_usec() - intStart)
		intFrames += 1
	var intNotes: int = floori(float(nodGhost.fltNotes.size()) / GhostRider.INT_EACH)
	_expect(nodGhost.bolDone and is_finite(nodGhost.fltLapAt), "ghost: recorded in %.0f s of frames, at most %.1f ms in one, pace %.2f: laps of %s and %s" % [float(intFrames) / 60.0, float(intMost) / 1000.0, nodGhost._fltPace, ViewHud.clock(nodGhost.fltLapAt), ViewHud.clock(float(intNotes) * GhostRider.FLT_EVERY - nodGhost.fltLapAt)])
	var fltBefore: float = -1.0
	var bolOnwards: bool = true
	for intNote: int in intNotes:
		bolOnwards = bolOnwards and nodGhost._note(intNote, 5) >= fltBefore - 0.5
		fltBefore = nodGhost._note(intNote, 5)
	_expect(bolOnwards and absf(fltBefore - objRoute.length() * 2.0) < 30.0, "ghost: always onwards, for two laps")
	var fltKept: PackedFloat32Array = nodGhost.fltNotes.duplicate()
	nodGhost._clear()
	nodGhost._load()
	_expect(nodGhost.bolDone and nodGhost.fltNotes == fltKept, "ghost: kept on the disk (%.0f KB)" % (float(fltKept.size()) * 4.0 / 1024.0))
	# Racing it: on the bike at the start, then far round.
	nodMain.ride_bike(true)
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
	nodBike.fltAlong = nodGhost._note(floori((nodGhost.fltLapAt + 50.0) / GhostRider.FLT_EVERY), 5) - objRoute.length()
	nodGhost._show()
	_expect(nodGhost.visible and absf(nodGhost.gap() - 10.0) < 0.3, "ghost: on a flying lap, 10 s in front (%.1f s)" % nodGhost.gap())
	nodBike.intHelp = RoadBike.Help.AUTO
	nodGhost._show()
	_expect(not nodGhost.visible and is_inf(nodGhost.gap()), "ghost: not there on an auto ride")
	nodBike.intHelp = RoadBike.Help.NONE
	nodBike.start(objRoute, 2000.0)
	nodBike.set_process(false)
	nodGhost._show()
	_expect(not nodGhost.visible, "ghost: not there after getting on half way")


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
