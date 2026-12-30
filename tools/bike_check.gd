extends SceneTree
## Rides the bike round a route with a simple automatic rider, at different frame rates, and checks
## that it gets round on the tarmac; then crashes it on purpose and checks it comes back.
## godot --headless --path . -s tools/bike_check.gd -- [--route=0 --rate=60 --pace=0.92 --from=metres --metres=METRES --surface=1 --warmth=0 --class=0 --seed=1 --only=lap --place=FILE --back]
## Without --metres it rides the whole lap. --surface is the share of the grip a wet road leaves (0.75), and
## --warmth=1 starts it on cold tyres. The world is run by hand, so this is quicker than real time.
## --class is the bike, by MotorbikeController.Class (4 is the sidecar, 5 the go-kart, 6 roller skates, 7 the shopping trolley, 8 the Grand Prix car and 9 the stock car, which pass only the
## lap: they do not fall over or stand up; class_check.gd has the rest), --seed another island, and --only=lap leaves out
## the crashes. --place rides on the map file of a real place, --back the other way round.

var _intBad: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	var dicSet: Dictionary = {"route": 0.0, "rate": 60.0, "pace": 0.92, "from": 0.0, "metres": 0.0, "surface": 1.0, "warmth": 0.0, "class": 0.0, "seed": 1.0}
	var strPlace: String = ""
	var bolLapOnly: bool = OS.get_cmdline_user_args().has("--only=lap")
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--place="):
			strPlace = strArg.trim_prefix("--place=")
		var strParts: PackedStringArray = strArg.trim_prefix("--").split("=")
		if strParts.size() == 2 and dicSet.has(strParts[0]):
			dicSet[strParts[0]] = float(strParts[1])
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	nodMain.strPlacePath = strPlace
	nodMain.nodTerrain.settings = nodMain.nodTerrain.settings.duplicate() as NoiseTerrainSettings
	nodMain.nodTerrain.settings = IslandBuilder.for_seed(nodMain.nodTerrain.settings as IslandSettings, int(dicSet.seed))
	nodMain.bolBack = OS.get_cmdline_user_args().has("--back")
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false) # The ground's shape is enough; none of it needs building.
	nodMain.choose_route(int(dicSet.route))
	nodMain.choose_bike(int(dicSet["class"]) as MotorbikeController.Class)
	for intFrame: int in 3: # The barriers need to be in the physics world.
		await physics_frame
	_lap(nodMain, dicSet)
	if not bolLapOnly:
		_beam(nodMain)
		_crashes(nodMain)
	print("[bike_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[bike_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _lap(nodMain: Main, dicSet: Dictionary) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.chosen_route()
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
	nodBike.bolTyreWarmth = float(dicSet.warmth) > 0.5
	nodBike.fltSurface = float(dicSet.surface)
	objRoute.prepare_slower()
	nodBike.start(objRoute, float(dicSet.from))
	var fltHeats: PackedStringArray = PackedStringArray()
	nodBike.set_process(false)
	nodBike.bolUseOverride = true
	var fltDone: float = 0.0
	var fltTime: float = 0.0
	var intWork: int = 0
	var intSteps: int = 0
	while fltDone < fltGoal and fltTime < objRoute.fltLapTime * 2.0:
		RoadRider.ride(nodBike, objRoute, float(dicSet.pace))
		var fltBefore: float = nodBike.fltAlong
		var intFrom: int = Time.get_ticks_usec()
		nodBike._process(fltDelta)
		intWork += Time.get_ticks_usec() - intFrom
		intSteps += 1
		fltDone += wrapf(nodBike.fltAlong - fltBefore, -objRoute.length() * 0.5, objRoute.length() * 0.5)
		fltTime += fltDelta
		if fltTime >= float(fltHeats.size()) * 20.0:
			fltHeats.append("%d" % roundi(nodBike.fltTyreHeat * 100.0))
		dicSeen.top = maxf(dicSeen.top, nodBike.fltSpeed)
		dicSeen.lean = maxf(dicSeen.lean, absf(nodBike.fltLean))
		dicSeen.wide = maxf(dicSeen.wide, absf(nodBike.fltAcross))
		dicSeen.high = maxf(dicSeen.high, nodBike.fltAir)
		if nodBike.fltGrip < 0.95:
			dicSeen.grass += fltDelta
	nodBike.crashed.disconnect(cbCrashed)
	nodBike.landed.disconnect(cbLanded)
	if nodBike.bolTyreWarmth:
		print("[bike_check]   tyre warmth every 20 s (%%): %s" % " ".join(fltHeats))
	nodBike.bolTyreWarmth = false
	nodBike.fltSurface = 1.0
	print("[bike_check] %s, %s at %d fps: %.1f miles in %s (racing speeds: %s), top %.0f mph, most lean %.0f°, %.2f ms a frame" % [
		objRoute.strName, MotorbikeController.ARR_CLASS_NAMES[nodBike.enmClass], int(dicSet.rate), fltDone / ViewHud.FLT_MILE, ViewHud.clock(fltTime), ViewHud.clock(objRoute.fltLapTime), float(dicSeen.top) * ViewHud.FLT_MPH, rad_to_deg(dicSeen.lean), float(intWork) / float(intSteps) / 1000.0])
	print("[bike_check]   %d jumps, highest %.1f m: %s" % [dicSeen.jumps.size(), dicSeen.high, "; ".join(PackedStringArray(dicSeen.jumps.slice(0, 40)))])
	_expect(fltDone >= fltGoal, "gets there")
	_expect(dicSeen.crashes == 0, "without crashing (%d)" % dicSeen.crashes)
	_expect(dicSeen.grass < 1.0, "on the tarmac (%.1f s on grass, widest %.1f m)" % [dicSeen.grass, dicSeen.wide])


## The headlight points to the side the bike leans to, and stays level with the road.
func _beam(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	nodBike.start(nodMain.chosen_route(), 1000.0, 30.0)
	nodBike.set_process(false)
	nodBike.nodModel.bolHeadlight = true
	var nodBeam: SpotLight3D = nodBike.nodModel.find_child("MainBeam", true, false) as SpotLight3D
	var arrRight: Array[float] = []
	var arrUp: Array[float] = []
	for fltLean: float in [-0.8, 0.0, 0.8]:
		nodBike.nodModel.pose({"lean": fltLean, "slope": 0.0, "wheelie": 0.0, "dip": 0.0, "dive": 0.0, "tuck": 0.0, "air": false, "standing": false, "speed": 30.0, "steer": 0.0}, 2.0) # Long enough for the bars to straighten.
		var vc3Aim: Vector3 = nodBike.nodModel.global_basis.inverse() * -nodBeam.global_basis.z
		arrRight.append(rad_to_deg(asin(vc3Aim.x)))
		arrUp.append(rad_to_deg(asin(vc3Aim.y)))
	nodBike.nodModel.bolHeadlight = false
	_expect(arrRight[0] < -5.0 and absf(arrRight[1]) < 0.5 and arrRight[2] > 5.0 and arrUp.max() - arrUp.min() < 0.5, "the headlight swings into the bend: %.0f°, %.0f°, %.0f°" % [arrRight[0], arrRight[1], arrRight[2]])


func _crashes(nodMain: Main) -> void:
	var nodBike: RoadBike = nodMain.nodBike
	var objRoute: RoadRoute = nodMain.chosen_route()
	var arrSeen: Array[String] = []
	nodBike.crashed.connect(func(strWhy: String) -> void: arrSeen.append(strWhy))
	nodBike.recovered.connect(func() -> void: arrSeen.append("back"))
	# Off the road on purpose: full lean, flat out, straight onto grass with no hedge in the way.
	var cbWall: Callable = nodBike.cbWall
	nodBike.cbWall = Callable()
	var fltBare: float = _bare(nodMain, objRoute)
	nodBike.start(objRoute, maxf(fltBare, 1000.0), 50.0)
	nodBike.fltThrottleOverride = 1.0
	nodBike.fltBrakeOverride = 0.0
	nodBike.fltSteerOverride = 1.0
	_pass(nodBike, 4.0)
	nodBike.cbWall = cbWall
	_expect(fltBare < 0.0 or arrSeen.has("lost grip"), "full lean onto the grass is a crash: %s" % (str(arrSeen) if fltBare >= 0.0 else "no open grass on this route to try it"))
	nodBike.fltSteerOverride = 0.0
	_pass(nodBike, 3.2)
	_expect(fltBare < 0.0 or (arrSeen.has("back") and not nodBike.bolCrashed), "and it is back on after 3 seconds")
	# Straight at a row of barriers, not at its end.
	var arrBarriers: Array[Node] = nodMain.nodBarriers.get_children().filter(func(nodPart: Node) -> bool: return nodPart.has_node("Solid")) # (Not the signs.)
	var nodClosed: Node3D = arrBarriers[-6] as Node3D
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
	_slow_turns(nodBike, objRoute)
	# A moving origin must not be felt.
	nodBike.start(objRoute, objRoute.length() * 0.3, 40.0)
	nodBike.fltSteerOverride = 0.0
	_pass(nodBike, 0.5)
	var vc3Before: Vector3 = nodBike.nodTerrain.to_world(nodBike.global_position)
	var fltBefore: float = nodBike.fltAcross
	nodBike.nodTerrain._shift_origin(nodBike.nodCamera)
	_expect(nodBike.nodTerrain.to_world(nodBike.global_position).distance_to(vc3Before) < 0.01, "the origin moves and the bike stays put")
	nodBike._process(1.0 / 60.0)
	_expect(nodBike.bolGrounded and absf(nodBike.fltAcross - fltBefore) < 0.5 and nodBike.nodCamera.global_position.distance_to(nodBike.global_position) < 12.0, "and rides on, with its camera (%.2f m over, %.1f m behind)" % [absf(nodBike.fltAcross - fltBefore), nodBike.nodCamera.global_position.distance_to(nodBike.global_position)])
	nodMain.ride_bike(false)
	_expect(nodMain.nodCamera.current and not nodBike.visible, "getting off goes back to the fly camera")


## Slowing down into a tight turn, stopping, and pulling away again.
func _slow_turns(nodBike: RoadBike, objRoute: RoadRoute) -> void:
	for fltBrake: float in [0.0, 1.0]:
		nodBike.start(objRoute, 3000.0, 4.0) # In the middle of the road, with room on both sides.
		nodBike.fltThrottleOverride = 0.0
		nodBike.fltBrakeOverride = fltBrake
		nodBike.fltSteerOverride = 1.0
		_pass(nodBike, 3.0)
		var fltFrom: float = nodBike.fltHeading
		var fltLeast: float = INF
		var fltTurned: float = 0.0
		var recRound: Rect2 = Rect2(nodBike.global_position.x, nodBike.global_position.z, 0.0, 0.0)
		for intFrame: int in 480:
			nodBike._process(1.0 / 60.0)
			fltLeast = minf(fltLeast, nodBike.fltSpeed)
			fltTurned += absf(wrapf(nodBike.fltHeading - fltFrom, -PI, PI))
			fltFrom = nodBike.fltHeading
			recRound = recRound.expand(Vector2(nodBike.global_position.x, nodBike.global_position.z))
		_expect(fltLeast > 1.5 and fltTurned > TAU and recRound.size.x < 5.0 and nodBike.bolStanding and nodBike.nodModel._fltUpright > 0.9, "slowing into a turn%s: stood up, never under %.1f mph, right round in %.1f m" % [" on the brakes" if fltBrake > 0.0 else "", fltLeast * ViewHud.FLT_MPH, recRound.size.x])
	nodBike.fltSteerOverride = 0.0
	nodBike.fltBrakeOverride = 0.0
	_pass(nodBike, 4.0)
	_expect(nodBike.fltSpeed < 0.05 and not nodBike.bolStanding, "straightening up lets it stop, and the rider sits down")
	nodBike.fltSteerOverride = 1.0
	nodBike.fltThrottleOverride = 0.3
	var bolStood: bool = false
	for intFrame: int in 240:
		nodBike._process(1.0 / 60.0)
		bolStood = bolStood or nodBike.bolStanding
	_expect(not bolStood and nodBike.fltSpeed > nodBike.fltStandSpeed, "pulling away in a turn, the rider stays seated (%.0f mph)" % (nodBike.fltSpeed * ViewHud.FLT_MPH))
	nodBike.start(objRoute, 3000.0, 4.0)
	nodBike.fltSteerOverride = 0.0
	nodBike.fltThrottleOverride = 0.0
	nodBike.fltBrakeOverride = 1.0
	bolStood = false
	for intFrame: int in 60:
		nodBike._process(1.0 / 60.0)
		bolStood = bolStood or nodBike.bolStanding
	_expect(not bolStood and nodBike.fltSpeed < 0.1, "braking in a straight line stops it, seated")
	nodBike.fltBrakeOverride = 0.0


## Somewhere straight on the route with level ground, and neither a path nor posts beside the road, for the
## next 150 m. Below 0: nowhere.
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
		if absf(objRoute.bend_at(fltAlong)) > 1.0 / 900.0:
			fltBareFor = 0.0
		var vc3Here: Vector3 = objRoute.at(fltAlong)
		for fltFar: float in [-25.0, -10.0, 10.0, 25.0]:
			var vc2Beside: Vector2 = Vector2(vc3Here.x, vc3Here.z) + objSpot.vc2Right * fltFar
			if absf(nodMain.nodTerrain.settings.height(vc2Beside.x, vc2Beside.y) - vc3Here.y) > 1.5:
				fltBareFor = 0.0
		if fltBareFor > 150.0:
			return fltAlong - 150.0
		fltAlong += 10.0
	return -1.0


func _pass(nodBike: RoadBike, fltSeconds: float) -> void:
	for intFrame: int in roundi(fltSeconds * 60.0):
		nodBike._process(1.0 / 60.0)
