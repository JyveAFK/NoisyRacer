extends SceneTree
## Checks the roads for one or more seeds, without a display: every junction joined up, no road in
## the sea, crossing another or doubling back into itself, corners and climbs within limits, the
## ground just under the tarmac everywhere, how long each route is, a ride round each, and the roads
## it closes. Exits with code 1 if anything fails. --picture=FOLDER also draws the roads on a map of each seed.
## godot --headless --path . -s tools/road_check.gd [-- --seeds=1,2,3 --picture=FOLDER --saving --profile]
## Seeds from 1000001 and 2000001 are the round and the long lakes (LandStyle).
## --saving also checks the saved file, with its own seeds (900002 and that of a lake), removed afterwards;
## --profile lists the heights along every road.

const INT_TEST_SEED: int = 900002
const INT_TEST_LAKE: int = 2900002
const FLT_PICTURE: float = 24.0 # Metres to a dot.

var _intFailed: int = 0


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var intSeeds: PackedInt32Array = PackedInt32Array([1])
	var strPicture: String = ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seeds="):
			intSeeds.clear()
			for strSeed: String in strArg.trim_prefix("--seeds=").split(",", false):
				intSeeds.append(int(strSeed))
		elif strArg.begins_with("--picture="):
			strPicture = strArg.trim_prefix("--picture=")
	for intSeed: int in intSeeds:
		var resIsland: IslandSettings = _settings(intSeed)
		await resIsland.prepare()
		_check(resIsland)
		_check_rides(resIsland)
		if strPicture != "":
			_draw(resIsland, strPicture.path_join("roads_%d.png" % intSeed))
	if OS.get_cmdline_user_args().has("--saving"):
		await _check_saving(INT_TEST_SEED)
		await _check_saving(INT_TEST_LAKE)
	print("[road_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _settings(intSeed: int) -> IslandSettings:
	return IslandBuilder.settings_for(intSeed)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[road_check]   %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1


func _check(resIsland: IslandSettings) -> void:
	print("[road_check] seed %d" % resIsland.seed)
	var objNet: RoadNet = resIsland.objRoads
	var fltAll: float = 0.0
	var fltOverTarmac: float = -INF
	var fltUnderTarmac: float = INF
	var strOver: String = ""
	for objRoad: RoadLine in objNet.arrRoads:
		fltAll += objRoad.length()
		var fltTightest: float = INF
		var fltSteepest: float = 0.0
		var fltLowest: float = INF
		var fltDeepest: float = 0.0
		var vc3Tight: Vector3 = Vector3.ZERO
		var intSize: int = objRoad.vc3Points.size()
		for intPoint: int in range(2, intSize - 2):
			var vc3At: Vector3 = objRoad.vc3Points[intPoint]
			var fltRadius: float = 1.0 / maxf(absf(RoadPlanner.bend(objRoad.vc3Points[intPoint - 2], vc3At, objRoad.vc3Points[intPoint + 2])), 0.00001)
			if fltRadius < fltTightest:
				fltTightest = fltRadius
				vc3Tight = vc3At
			fltSteepest = maxf(fltSteepest, absf(vc3At.y - objRoad.vc3Points[intPoint - 1].y) / objRoad.fltStep)
			fltLowest = minf(fltLowest, vc3At.y)
			var bolBridge: bool = RoadLine.is_in(objRoad.vc2Bridges, float(intPoint) * objRoad.fltStep, 0.0)
			if not bolBridge: # (On a causeway from the water's surface.)
				var fltLand: float = resIsland.natural_height(vc3At.x, vc3At.z)
				fltDeepest = maxf(fltDeepest, absf((maxf(fltLand, 0.0) if resIsland is LakeSettings else fltLand) - vc3At.y))
			var vc3Along: Vector3 = objRoad.vc3Points[intPoint + 1] - objRoad.vc3Points[intPoint - 1]
			var vc3Right: Vector3 = Vector3(-vc3Along.z, 0.0, vc3Along.x).normalized()
			for fltSide: float in [-objRoad.half(float(intPoint) * objRoad.fltStep), 0.0, objRoad.half(float(intPoint) * objRoad.fltStep)]:
				var vc3Edge: Vector3 = vc3At + vc3Right * fltSide
				var fltOff: float = resIsland.height(vc3Edge.x, vc3Edge.z) - vc3At.y
				if bolBridge: # The land stays far below.
					continue
				if fltOff > fltOverTarmac:
					fltOverTarmac = fltOff
					strOver = "%s at %.0f m" % [objRoad.strName, float(intPoint) * objRoad.fltStep]
				fltUnderTarmac = minf(fltUnderTarmac, fltOff)
		var strPieces: String = "%d chicanes, %d jumps" % [_count(objRoad, RoadLine.Piece.CHICANE), _count(objRoad, RoadLine.Piece.JUMP)]
		_expect(fltTightest > 13.0 and fltSteepest < 0.21 and fltLowest > 3.0 and fltDeepest < 40.0,
				"%s: %.1f km, tightest corner %.0f m (%.0f, %.0f), steepest %.0f%%, lowest %.0f m, most cut or raised %.0f m, %s" % [
				objRoad.strName, objRoad.length() / 1000.0, fltTightest, vc3Tight.x, vc3Tight.z, fltSteepest * 100.0, fltLowest, fltDeepest, strPieces])
	if OS.get_cmdline_user_args().has("--profile"):
		for objRoad: RoadLine in objNet.arrRoads:
			print(objRoad.strName)
			for intPoint: int in range(0, objRoad.vc3Points.size(), 40):
				var vc3At: Vector3 = objRoad.vc3Points[intPoint]
				print("   %5.0f m: road %.0f, land %.0f" % [float(intPoint) * objRoad.fltStep, vc3At.y, resIsland.natural_height(vc3At.x, vc3At.z)])
	_expect(fltOverTarmac < -0.02, "the ground is always under the tarmac (closest %.2f m, %s; lowest %.2f m)" % [fltOverTarmac, strOver, fltUnderTarmac])
	_check_apart(objNet)
	print("[road_check]   %.0f km of public road" % (fltAll / 1000.0))
	for objRoute: RoadRoute in objNet.every_route():
		objRoute.use_pace(objNet.objPace)
		var fltGap: float = 0.0
		var fltJump: float = 0.0
		for intPoint: int in objRoute.vc3Points.size():
			fltGap = maxf(fltGap, objRoute.vc3Points[intPoint].distance_to(objRoute.vc3Points[(intPoint + 1) % objRoute.vc3Points.size()]))
			fltJump = maxf(fltJump, objRoute.fltSpeeds[intPoint])
		_expect(fltGap < RoadRoute.FLT_STEP * 1.5, "%s: %.1f km (%.1f miles), about %d:%02d a lap, top speed %.0f mph" % [
				objRoute.strName, objRoute.length() / 1000.0, objRoute.length() / 1609.34, floori(objRoute.fltLapTime / 60.0), floori(fmod(objRoute.fltLapTime, 60.0)), fltJump * ViewHud.FLT_MPH])
	for objRoute: RoadRoute in objNet.arrRoutes:
		var objBack: RoadRoute = objRoute.objBack
		_expect(objBack != null and objBack.bolBack and objBack.at(0.0).distance_to(objRoute.at(0.0)) < 80.0 and absf(objBack.length() - objRoute.length()) < 200.0
				and (objBack.at(8.0) - objBack.at(0.0)).dot(objRoute.at(0.0) - objRoute.at(-60.0)) < 0.0 and objNet.can_follow(objBack), "%s can be ridden backwards, from the same place" % objRoute.strName)
	if resIsland is LakeSettings:
		_expect(objNet.arrRoutes[0].fltLapTime > 150.0 and objNet.arrRoutes[0].fltLapTime < (600.0 if resIsland is LakeSettings else 480.0) and objNet.arrRoutes.size() >= 5, "the first lap takes 3 to 8 minutes (10 at a lake), and there are %d" % objNet.arrRoutes.size())
		return
	_expect(objNet.arrRoutes[0].fltLapTime > 270.0 and objNet.arrRoutes[0].fltLapTime < 450.0, "the test lap takes 5 to 7 minutes")
	_expect(absf(objNet.arrRoutes[1].length() - 64000.0) < 6000.0, "the full course is about 40 miles")


## Rides a lap of every route at 60 steps a second: no jolts, jumps that land again, and as long as
## the route says. Then checks that every road the route passes but does not use is closed.
func _check_rides(resIsland: IslandSettings) -> void:
	var nodTerrain: NoiseTerrain = NoiseTerrain.new() # Never in the tree: only asked where its origin is.
	nodTerrain.settings = resIsland
	var nodRide: RideCamera = RideCamera.new()
	nodRide.nodTerrain = nodTerrain
	root.add_child(nodRide)
	for objRoute: RoadRoute in resIsland.objRoads.every_route():
		nodRide.start(objRoute)
		var fltTime: float = 0.0
		var fltHighest: float = 0.0
		var fltMostTurn: float = 0.0
		var fltMostStep: float = 0.0
		var fltUnder: float = INF
		var fltBefore: float = -1.0
		while nodRide.fltAlong > fltBefore and fltTime < 3000.0:
			fltBefore = nodRide.fltAlong
			var vc3Facing: Vector3 = -nodRide.global_basis.z
			var vc3At: Vector3 = nodRide.global_position
			nodRide.step(1.0 / 60.0)
			fltTime += 1.0 / 60.0
			fltHighest = maxf(fltHighest, nodRide.fltAir)
			fltMostTurn = maxf(fltMostTurn, rad_to_deg(vc3Facing.angle_to(-nodRide.global_basis.z)))
			fltMostStep = maxf(fltMostStep, vc3At.distance_to(nodRide.global_position))
			fltUnder = minf(fltUnder, nodRide.global_position.y - resIsland.height(nodRide.global_position.x, nodRide.global_position.z))
		_expect(absf(fltTime - objRoute.fltLapTime) < 5.0 and fltMostTurn < 5.0 and fltMostStep < 1.8 and fltHighest < 6.0 and fltUnder > 1.0,
				"riding %s: %.0f s, %d jumps, highest %.1f m, fastest turn %.0f degrees a second, eyes never below %.1f m" % [objRoute.strName, fltTime, nodRide.intJumps, fltHighest, fltMostTurn * 60.0, fltUnder])
		var arrClosed: Array[Dictionary] = RaceBarriers.closed_ends(resIsland.objRoads, objRoute)
		_expect(not arrClosed.is_empty() and arrClosed.all(func(dicEnd: Dictionary) -> bool: return not objRoute.uses(int(dicEnd.road))), "%d side roads closed" % arrClosed.size())
	nodRide.free()
	nodTerrain.free()


func _count(objRoad: RoadLine, intKind: int) -> int:
	return objRoad.arrPieces.filter(func(dicPiece: Dictionary) -> bool: return int(dicPiece.kind) == intKind).size()


## No two stretches of road come near each other, except beside a junction they share.
func _check_apart(objNet: RoadNet) -> void:
	var dicSquares: Dictionary = {}
	var intClose: int = 0
	var strWhere: String = ""
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
			var fltAlong: float = float(intPoint) * objRoad.fltStep
			var vc3At: Vector3 = objRoad.vc3Points[intPoint]
			var bolEnd: bool = fltAlong < 75.0 or fltAlong > objRoad.length() - 75.0
			var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / 25.0), floori(vc3At.z / 25.0))
			var bolClose: bool = false
			for intDown: int in range(-1, 2):
				for intOver: int in range(-1, 2):
					for arrOther: Array in dicSquares.get(vc2iSquare + Vector2i(intOver, intDown), []):
						var vc3Other: Vector3 = arrOther[1]
						var bolSame: bool = int(arrOther[0]) == intRoad
						if Vector2(vc3At.x - vc3Other.x, vc3At.z - vc3Other.z).length() > 20.0 or (bolSame and fltAlong - float(arrOther[2]) < 60.0):
							continue
						if not bolSame and bolEnd and bool(arrOther[3]):
							continue
						bolClose = true
						strWhere = "%s and %s at %.0f, %.0f" % [objRoad.strName, objNet.arrRoads[int(arrOther[0])].strName, vc3At.x, vc3At.z]
			if bolClose:
				intClose += 1
			if not dicSquares.has(vc2iSquare):
				dicSquares[vc2iSquare] = []
			(dicSquares[vc2iSquare] as Array).append([intRoad, vc3At, fltAlong, bolEnd])
	_expect(intClose == 0, "no road runs into another away from a junction%s" % (": %d points, such as %s" % [intClose, strWhere] if intClose > 0 else ""))


func _check_saving(intTest: int) -> void:
	print("[road_check] saved roads, seed %d" % intTest)
	var strPath: String = RoadNet.path_for(intTest)
	DirAccess.remove_absolute(strPath)
	var resFirst: IslandSettings = _settings(intTest)
	await resFirst.prepare()
	_expect(not resFirst.objRoads.bolWasSaved and FileAccess.file_exists(strPath), "planned and saved the first time")
	var resSecond: IslandSettings = _settings(intTest)
	await resSecond.prepare()
	var bolSame: bool = resSecond.objRoads.arrRoads.size() == resFirst.objRoads.arrRoads.size()
	for intRoad: int in resFirst.objRoads.arrRoads.size():
		bolSame = bolSame and resFirst.objRoads.arrRoads[intRoad].vc3Points == resSecond.objRoads.arrRoads[intRoad].vc3Points and resFirst.objRoads.arrRoads[intRoad].vc2Bridges == resSecond.objRoads.arrRoads[intRoad].vc2Bridges
	bolSame = bolSame and resSecond.objRoads.arrRoutes.map(func(objRoute: RoadRoute) -> String: return objRoute.strName) == resFirst.objRoads.arrRoutes.map(func(objRoute: RoadRoute) -> String: return objRoute.strName)
	_expect(resSecond.objRoads.bolWasSaved and bolSame, "the same roads when loaded")
	var objAgain: RoadNet = RoadNet.new()
	resFirst.bolSaveMap = false
	await resFirst.prepare()
	bolSame = resFirst.objRoads.arrRoads[1].vc3Points == resSecond.objRoads.arrRoads[1].vc3Points
	_expect(bolSame and not resFirst.objRoads.bolWasSaved, "and when planned again")
	var bytFile: PackedByteArray = FileAccess.get_file_as_bytes(strPath)
	bytFile[bytFile.size() >> 1] ^= 0xFF
	var objFile: FileAccess = FileAccess.open(strPath, FileAccess.WRITE)
	objFile.store_buffer(bytFile)
	objFile.close()
	await objAgain.fetch(resSecond, true)
	_expect(not objAgain.bolWasSaved, "planned again when the file is damaged")
	DirAccess.remove_absolute(strPath)
	DirAccess.remove_absolute(IslandMap.path_for(intTest))


func _draw(resIsland: IslandSettings, strPath: String) -> void:
	var intWide: int = int(IslandMap.FLT_HALF_X * 2.0 / FLT_PICTURE)
	var intLong: int = int(IslandMap.FLT_HALF_Z * 2.0 / FLT_PICTURE)
	var imgMap: Image = Image.create_empty(intWide, intLong, false, Image.FORMAT_RGB8)
	for intV: int in intLong:
		var fltZ: float = float(intV) * FLT_PICTURE - IslandMap.FLT_HALF_Z
		var fltBefore: float = 0.0
		for intU: int in intWide:
			var fltH: float = resIsland.natural_height(float(intU) * FLT_PICTURE - IslandMap.FLT_HALF_X, fltZ)
			var colAt: Color = Color(0.2, 0.42, 0.5).lerp(Color(0.08, 0.2, 0.34), clampf(-fltH / 60.0, 0.0, 1.0))
			if fltH > 0.0:
				var fltLight: float = clampf(1.0 + (fltH - fltBefore) * 0.05, 0.5, 1.5)
				colAt = Color(0.42, 0.55, 0.26).lerp(Color(0.42, 0.33, 0.25), smoothstep(120.0, 260.0, fltH)).lerp(Color(0.8, 0.76, 0.7), smoothstep(300.0, 620.0, fltH)) * fltLight
			fltBefore = fltH
			imgMap.set_pixel(intU, intV, colAt)
	var objNet: RoadNet = resIsland.objRoads
	for objRoad: RoadLine in objNet.arrRoads:
		_draw_line(imgMap, objRoad.vc3Points, Color(0.95, 0.95, 0.95) if objRoad.vc2Bridges.is_empty() else Color(0.6, 0.9, 1.0), 3)
	_draw_line(imgMap, objNet.arrRoutes[1].vc3Points, Color(1.0, 0.8, 0.1), 5)
	_draw_line(imgMap, objNet.arrRoutes[0].vc3Points, Color(1.0, 0.25, 0.15), 3)
	for intRoute: int in range(4, objNet.arrRoutes.size()):
		_draw_line(imgMap, objNet.arrRoutes[intRoute].vc3Points, Color.from_hsv(0.42 + 0.12 * float(intRoute), 0.7, 1.0), 2)
	for dicNode: Dictionary in objNet.arrNodes:
		if not dicNode.has("trunk") and not dicNode.has("end"):
			_draw_line(imgMap, PackedVector3Array([dicNode.at]), Color.BLACK, 15)
	print("[road_check]   picture %s: %s" % [strPath, error_string(imgMap.save_png(strPath))])


func _draw_line(imgMap: Image, vc3Points: PackedVector3Array, colLine: Color, intThick: int) -> void:
	for vc3At: Vector3 in vc3Points:
		imgMap.fill_rect(Rect2i(roundi((vc3At.x + IslandMap.FLT_HALF_X) / FLT_PICTURE) - (intThick >> 1), roundi((vc3At.z + IslandMap.FLT_HALF_Z) / FLT_PICTURE) - (intThick >> 1), intThick, intThick), colLine)
