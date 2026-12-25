extends SceneTree
## Rides the bike round a route with a simple automatic rider, at different frame rates, and checks
## that it gets round on the tarmac; then crashes it on purpose and checks it comes back.
## godot --headless --path . -s tools/bike_check.gd -- [--route=0 --rate=60 --pace=0.92 --from=metres --metres=METRES]
## Without --metres it rides the whole lap. The world is run by hand, so this is quicker than real time.

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var dicSet: Dictionary = {"route": 0.0, "rate": 60.0, "pace": 0.92, "from": 0.0, "metres": 0.0}
	for strArg: String in OS.get_cmdline_user_args():
		var strParts: PackedStringArray = strArg.trim_prefix("--").split("=")
		if strParts.size() == 2 and dicSet.has(strParts[0]):
			dicSet[strParts[0]] = float(strParts[1])
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false) # The ground's shape is enough; none of it needs building.
	nodMain.choose_route(int(dicSet.route))
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	_lap(nodMain, dicSet)
	_crashes(nodMain)
	print("[bike_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[bike_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _lap(nodMain: Main, dicSet: Dictionary) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var fltDelta: float = 1.0 / float(dicSet.rate)
	var fltGoal: float = float(dicSet.metres) if float(dicSet.metres) > 0.0 else objRoute.length()
	var dicSeen: Dictionary = {"crashes": 0, "jumps": [], "grass": 0.0, "wide": 0.0, "top": 0.0, "lean": 0.0, "high": 0.0}
	var cbCrashed: Callable = func(strWhy: String) -> void:
		dicSeen.crashes += 1
		print("[bike_check]     crash at %.0f m: %s, %.0f mph" % [nodBike.fltAlong, strWhy, nodBike.fltSpeed * ViewHud.FLT_MPH])
	var cbLanded: Callable = func(fltFall: float) -> void:
		dicSeen.jumps.append("%.0f m: %.1f s, landing %.1f m/s" % [nodBike.fltAlong, nodBike.fltAirTime, fltFall])
	nodBike.crashed.connect(cbCrashed)
	nodBike.landed.connect(cbLanded)
	nodMain.ride_bike(true)
	nodBike.start(objRoute, float(dicSet.from))
	nodBike.set_process(false)
	nodBike.bolUseOverride = true
	var fltDone: float = 0.0
	var fltTime: float = 0.0
	var intWork: int = 0
	var intSteps: int = 0
	while fltDone < fltGoal and fltTime < objRoute.fltLapTime * 2.0:
		_steer(nodBike, objRoute, float(dicSet.pace))
		var fltBefore: float = nodBike.fltAlong
		var intFrom: int = Time.get_ticks_usec()
		nodBike._process(fltDelta)
		intWork += Time.get_ticks_usec() - intFrom
		intSteps += 1
		fltDone += wrapf(nodBike.fltAlong - fltBefore, -objRoute.length() * 0.5, objRoute.length() * 0.5)
		fltTime += fltDelta
		dicSeen.top = maxf(dicSeen.top, nodBike.fltSpeed)
		dicSeen.lean = maxf(dicSeen.lean, absf(nodBike.fltLean))
		dicSeen.wide = maxf(dicSeen.wide, absf(nodBike.fltAcross))
		dicSeen.high = maxf(dicSeen.high, nodBike.fltAir)
		if nodBike.fltGrip < 0.95:
			dicSeen.grass += fltDelta
	nodBike.crashed.disconnect(cbCrashed)
	nodBike.landed.disconnect(cbLanded)
	print("[bike_check] %s at %d fps: %.1f miles in %s, top %.0f mph, most lean %.0f°, %.2f ms a frame" % [
		objRoute.strName, int(dicSet.rate), fltDone / ViewHud.FLT_MILE, ViewHud.clock(fltTime), float(dicSeen.top) * ViewHud.FLT_MPH, rad_to_deg(dicSeen.lean), float(intWork) / float(intSteps) / 1000.0])
	print("[bike_check]   %d jumps, highest %.1f m: %s" % [dicSeen.jumps.size(), dicSeen.high, "; ".join(PackedStringArray(dicSeen.jumps.slice(0, 40)))])
	_expect(fltDone >= fltGoal, "gets there")
	_expect(dicSeen.crashes == 0, "without crashing (%d)" % dicSeen.crashes)
	_expect(dicSeen.grass < 1.0, "on the tarmac (%.1f s on grass, widest %.1f m)" % [dicSeen.grass, dicSeen.wide])


## The automatic rider: aims at the road a moment ahead and keeps to the route's racing speed.
func _steer(nodBike: RoadBike, objRoute: RoadRoute, fltPace: float) -> void:
	var fltAhead: float = 7.0 + nodBike.fltSpeed * 0.45
	var vc3To: Vector3 = objRoute.at(nodBike.fltAlong + fltAhead) - nodBike.nodTerrain.to_world(nodBike.global_position)
	var vc3Way: Vector3 = nodBike.forward()
	var fltRight: float = vc3To.z * vc3Way.x - vc3To.x * vc3Way.z
	var fltBend: float = 2.0 * fltRight / maxf(vc3To.x * vc3To.x + vc3To.z * vc3To.z, 1.0)
	var fltLean: float = atan(nodBike.fltSpeed * nodBike.fltSpeed * fltBend / MotorbikeController.FLT_GRAVITY)
	nodBike.fltSteerOverride = clampf(fltLean / deg_to_rad(nodBike.fltMaxLeanDeg) + (fltLean - nodBike.fltLean) * 0.8, -1.0, 1.0)
	var fltWanted: float = objRoute.speed_at(nodBike.fltAlong + nodBike.fltSpeed * 0.25) * fltPace
	nodBike.fltThrottleOverride = clampf((fltWanted - nodBike.fltSpeed) * 0.6 + 0.3, 0.0, 1.0)
	nodBike.fltBrakeOverride = clampf((nodBike.fltSpeed - fltWanted) * 0.5, 0.0, 1.0)


func _crashes(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.get_net().arrRoutes[nodMain.intRoute]
	var arrSeen: Array[String] = []
	nodBike.crashed.connect(func(strWhy: String) -> void: arrSeen.append(strWhy))
	nodBike.recovered.connect(func() -> void: arrSeen.append("back"))
	# Off the road on purpose: full lean, flat out, straight onto grass with no hedge in the way.
	var cbWall: Callable = nodBike.cbWall
	nodBike.cbWall = Callable()
	nodBike.start(objRoute, _bare(nodMain, objRoute), 50.0)
	nodBike.fltThrottleOverride = 1.0
	nodBike.fltBrakeOverride = 0.0
	nodBike.fltSteerOverride = 1.0
	_pass(nodBike, 4.0)
	nodBike.cbWall = cbWall
	_expect(arrSeen.has("lost grip"), "full lean onto the grass is a crash: %s" % [arrSeen])
	nodBike.fltSteerOverride = 0.0
	_pass(nodBike, 3.2)
	_expect(arrSeen.has("back") and not nodBike.bolCrashed, "and it is back on after 3 seconds")
	# Straight at a barrier, then along it.
	var nodClosed: Node3D = nodMain.nodBarriers.get_child(nodMain.nodBarriers.get_child_count() - 1) as Node3D
	var vc3Out: Vector3 = nodClosed.global_basis.z
	arrSeen.clear()
	nodBike.fltAlong = nodBike._search(nodBike.nodTerrain.to_world(nodClosed.global_position))
	nodBike.fltAcross = 0.0
	nodBike.place(Transform3D(Basis.looking_at(-vc3Out), nodClosed.global_position + vc3Out * 12.0), 20.0)
	nodBike.fltThrottleOverride = 0.3
	_pass(nodBike, 1.5)
	_expect(arrSeen == (["hit a wall"] as Array[String]), "a barrier head on is a crash: %s" % [arrSeen])
	_pass(nodBike, 2.6)
	_expect(not nodBike.bolCrashed and absf(nodBike.fltAcross) < 3.0, "and it is back on the route (%.1f m off the middle)" % nodBike.fltAcross)
	# The sea.
	arrSeen.clear()
	nodBike.place(Transform3D(Basis.IDENTITY, Vector3(IslandMap.FLT_HALF_X, 0.0, 0.0)), 10.0)
	_pass(nodBike, 0.1)
	_expect(arrSeen == (["in the sea"] as Array[String]), "the sea is a crash: %s" % [arrSeen])
	_pass(nodBike, 3.2)
	_expect(not nodBike.bolCrashed and absf(nodBike.fltAcross) < 3.0, "and it is back on the route")
	# The brakes, and a turn at walking pace.
	nodBike.start(objRoute, _bare(nodMain, objRoute), 44.7)
	nodBike.fltThrottleOverride = 0.0
	nodBike.fltBrakeOverride = 1.0
	nodBike.fltSteerOverride = 0.0
	var vc3Start: Vector3 = nodBike.global_position
	var fltTook: float = 0.0
	while nodBike.fltSpeed > 0.5 and fltTook < 6.0:
		nodBike._process(1.0 / 60.0)
		fltTook += 1.0 / 60.0
	var fltStopped: float = nodBike.global_position.distance_to(vc3Start)
	_expect(fltStopped < 65.0, "100 mph to a stop in %.1f s and %.0f m" % [fltTook, fltStopped])
	nodBike.start(objRoute, 3000.0) # In the middle of the road, with room on both sides.
	nodBike.fltBrakeOverride = 0.0
	nodBike.fltSteerOverride = 1.0
	var fltLeft: float = -INF
	var fltRight: float = INF
	for intFrame: int in 600: # Kept at 4 mph, right round.
		nodBike.fltThrottleOverride = 0.6 if nodBike.fltSpeed < 1.8 else 0.0
		nodBike._process(1.0 / 60.0)
		if intFrame > 120:
			fltLeft = maxf(fltLeft, nodBike.global_position.x)
			fltRight = minf(fltRight, nodBike.global_position.x)
	_expect(not nodBike.bolCrashed and fltLeft - fltRight > 3.0 and fltLeft - fltRight < 5.0 and nodBike.nodModel._fltUpright > 0.9, "at 4 mph, stood up, it turns round in %.1f m" % (fltLeft - fltRight))
	# A moving origin must not be felt.
	nodBike.start(objRoute, objRoute.length() * 0.5, 40.0)
	nodBike.fltSteerOverride = 0.0
	_pass(nodBike, 0.5)
	var vc3Before: Vector3 = nodBike.nodTerrain.to_world(nodBike.global_position)
	var fltBefore: float = nodBike.fltAcross
	nodBike.nodTerrain._shift_origin(nodBike.nodCamera)
	_expect(nodBike.nodTerrain.to_world(nodBike.global_position).distance_to(vc3Before) < 0.01, "the origin moves and the bike stays put")
	nodBike._process(1.0 / 60.0)
	_expect(nodBike.bolGrounded and absf(nodBike.fltAcross - fltBefore) < 0.5 and nodBike.nodCamera.global_position.distance_to(nodBike.global_position) < 12.0, "and rides on, with its camera")
	nodMain.ride_bike(false)
	_expect(nodMain.nodCamera.current and not nodBike.visible, "getting off goes back to the fly camera")


## Somewhere on the route with level ground, and neither a path nor posts beside the road, for the
## next 150 m.
func _bare(nodMain: Main, objRoute: RoadRoute) -> float:
	var objSides: RoadSides = nodMain.get_net().objSides
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var fltBareFor: float = 0.0
	var fltAlong: float = 1000.0
	while fltAlong < objRoute.length() - 500.0:
		objSpot.intRoad = -1
		objSides.find(objRoute.at(fltAlong), objSpot)
		fltBareFor += 10.0
		for fltSide: float in [-1.0, 1.0]:
			for intPart: RoadSides.Part in [RoadSides.Part.PATH, RoadSides.Part.POSTS]:
				if objSides.part_at(objSpot, fltSide, intPart) != null:
					fltBareFor = 0.0
		var vc3Here: Vector3 = objRoute.at(fltAlong)
		for fltFar: float in [-25.0, -10.0, 10.0, 25.0]:
			var vc2Beside: Vector2 = Vector2(vc3Here.x, vc3Here.z) + objSpot.vc2Right * fltFar
			if absf(nodMain.nodTerrain.settings.height(vc2Beside.x, vc2Beside.y) - vc3Here.y) > 1.5:
				fltBareFor = 0.0
		if fltBareFor > 150.0:
			return fltAlong - 150.0
		fltAlong += 10.0
	return 3000.0


func _pass(nodBike: RoadBike, fltSeconds: float) -> void:
	for intFrame: int in roundi(fltSeconds * 60.0):
		nodBike._process(1.0 / 60.0)
