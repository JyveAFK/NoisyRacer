extends SceneTree
## Checks what is built along the roads (RoadPlaces): that houses stand clear of the roads, dry and not in
## each other, that nothing hangs low over the tarmac, that houses and signs are solid and the road is not,
## that towns and villages have their signs, and that corners have names. Works on any seeds.
## godot --headless --path . -s tools/place_check.gd [-- --seeds=1,7 --list]
## --list prints the named corners along every route, in miles.

var _intBad: int = 0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[place_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	await process_frame
	var intSeeds: PackedInt32Array = PackedInt32Array([1])
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seeds="):
			intSeeds.clear()
			for strSeed: String in strArg.trim_prefix("--seeds=").split(",", false):
				intSeeds.append(int(strSeed))
	for intSeed: int in intSeeds:
		print("[place_check] seed %d" % intSeed)
		var resIsland: IslandSettings = (load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings
		resIsland.seed = intSeed
		await resIsland.prepare()
		_check_houses(resIsland)
		_check_shapes(resIsland.objRoads)
		_check_solid(resIsland.objRoads)
		_check_signs(resIsland.objRoads)
	print("[place_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _check_houses(resIsland: IslandSettings) -> void:
	var objPlaces: RoadPlaces = resIsland.objRoads.objPlaces
	var fltNearest: float = INF
	var fltLowest: float = INF
	var fltUneven: float = 0.0
	for objHouse: RoadPlaces.House in objPlaces.arrHouses:
		for vc2Corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var vc3At: Vector3 = objHouse.trnAt * Vector3(objHouse.vc3Size.x * vc2Corner.x, 0.0, objHouse.vc3Size.z * vc2Corner.y)
			var fltGround: float = resIsland.height(vc3At.x, vc3At.z)
			fltNearest = minf(fltNearest, resIsland.objRoads.objGround.distance(vc3At.x, vc3At.z) - RoadNet.FLT_HALF_WIDTH)
			fltLowest = minf(fltLowest, fltGround - resIsland.sea_level)
			fltUneven = maxf(fltUneven, absf(fltGround - vc3At.y))
	_expect(objPlaces.arrHouses.size() > 1500, "%d houses" % objPlaces.arrHouses.size())
	_expect(fltNearest > 2.2, "none nearer than %.1f m to the tarmac" % fltNearest)
	_expect(fltLowest > 1.0 and fltUneven < RoadPlaces.FLT_FOOT, "all dry (%.1f m up), and none stands off the ground (%.1f m at most)" % [fltLowest, fltUneven])


func _check_shapes(objNet: RoadNet) -> void:
	var intMost: int = 0
	var fltHead: float = INF
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var bolGood: bool = true
	for intRoad: int in objNet.arrRoads.size():
		for intPiece: int in range(0, floori(objNet.arrRoads[intRoad].length() / RoadSideView.FLT_PIECE), 3):
			var objMesh: RoadPlaceMesh = RoadPlaceMesh.new()
			for intPlace: int in objNet.objPlaces.places_in(intRoad, intPiece):
				objMesh.arrPlaces.append(objNet.objPlaces.arrPlaces[intPlace])
			var arrNone: Array[RoadSides.Run] = []
			var arrMesh: Array = objMesh.build(objNet.arrRoads[intRoad], arrNone, float(intPiece) * RoadSideView.FLT_PIECE, float(intPiece + 1) * RoadSideView.FLT_PIECE)
			if arrMesh.is_empty():
				continue
			var vc3Points: PackedVector3Array = arrMesh[Mesh.ARRAY_VERTEX]
			@warning_ignore("integer_division") # Three corners to a triangle.
			intMost = maxi(intMost, vc3Points.size() / 3)
			for intPoint: int in range(0, vc3Points.size(), 7):
				var vc3At: Vector3 = vc3Points[intPoint] + objMesh.vc3Middle
				bolGood = bolGood and vc3At.is_finite()
				if objNet.objSides.find(vc3At, objSpot) and absf(objSpot.fltAcross) < objNet.arrRoads[objSpot.intRoad].half(objSpot.fltAlong) + 0.3:
					fltHead = minf(fltHead, vc3At.y - objSpot.fltRoadHeight)
	_expect(bolGood and intMost < 6000, "at most %d triangles for 100 m of road" % intMost)
	_expect(fltHead > 4.5, "nothing lower than %.1f m over the tarmac" % fltHead)


## Goes at every solid place from the road, from behind and along the road, and past it on the tarmac.
func _check_solid(objNet: RoadNet) -> void:
	var objPlaces: RoadPlaces = objNet.objPlaces
	var intTried: int = 0
	var intMissed: int = 0
	var intWrong: int = 0
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for intPlace: int in range(0, objPlaces.arrPlaces.size(), 3):
		var objPlace: RoadPlaces.Place = objPlaces.arrPlaces[intPlace]
		if objPlace.vc3Size == Vector3.ZERO:
			continue
		var objRoad: RoadLine = objNet.arrRoads[objPlace.intRoad]
		var vc3Way: Vector3 = RoadPlaces.way(objRoad, objPlace.fltAlong)
		var vc3Out: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * objPlace.fltSide
		var vc3Road: Vector3 = objRoad.at(objPlace.fltAlong)
		var fltNear: float = objRoad.edge(objPlace.fltSide, objPlace.fltAlong) + objPlace.fltOut
		var vc3Middle: Vector3 = vc3Road + vc3Out * (fltNear + objPlace.vc3Size.z * 0.5)
		objSpot.intRoad = -1
		if not objNet.objSides.find(vc3Road, objSpot) or objSpot.intRoad != objPlace.intRoad:
			continue
		intTried += 1
		var vc3In: Vector3 = vc3Road + vc3Out * (fltNear + 0.1)
		var vc2Push: Vector2 = objPlaces.blocked(objSpot, vc3In - vc3Out * 0.6, vc3In, 0.0, 0.35)
		if vc2Push.dot(Vector2(vc3Out.x, vc3Out.z)) > -0.9:
			intMissed += 1
		var vc3Before: Vector3 = vc3Middle - vc3Way * (objPlace.vc3Size.x * 0.5 + 0.6)
		if objPlaces.blocked(objSpot, vc3Before, vc3Before, 0.0, 0.35) != Vector2.ZERO:
			continue # Next door's wall is there already.
		vc2Push = objPlaces.blocked(objSpot, vc3Before, vc3Middle - vc3Way * (objPlace.vc3Size.x * 0.5 - 0.1), 0.0, 0.35)
		if vc2Push.dot(Vector2(vc3Way.x, vc3Way.z)) > -0.9:
			intMissed += 1
		if objPlaces.blocked(objSpot, vc3Road + vc3Out * 3.0, vc3Road + vc3Out * 3.0 + vc3Way, 0.0, 0.35) != Vector2.ZERO:
			intWrong += 1
	_expect(intTried > 500 and intMissed == 0, "%d houses, poles and signs stop a bike from the road and along it (%d misses)" % [intTried, intMissed])
	_expect(intWrong == 0, "none of them stops one on the tarmac")


func _check_signs(objNet: RoadNet) -> void:
	var intSorts: PackedInt32Array = PackedInt32Array()
	intSorts.resize(RoadPlaces.Sort.size())
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		intSorts[objPlace.intSort] += 1
	_expect(intSorts[RoadPlaces.Sort.LIMIT] > 5 and intSorts[RoadPlaces.Sort.LIMIT] == intSorts[RoadPlaces.Sort.LIMIT_END], "%d speed limits begin and as many end" % intSorts[RoadPlaces.Sort.LIMIT])
	_expect(intSorts[RoadPlaces.Sort.ARROWS] > 0 and intSorts[RoadPlaces.Sort.POLE] > 100 and intSorts[RoadPlaces.Sort.BUNTING] > 3 and intSorts[RoadPlaces.Sort.BUNTING] < 60, "%d arrow boards, %d telegraph poles, %d lines of bunting" % [intSorts[RoadPlaces.Sort.ARROWS], intSorts[RoadPlaces.Sort.POLE], intSorts[RoadPlaces.Sort.BUNTING]])
	var dicNames: Dictionary = {}
	for dicCorner: Dictionary in objNet.objPlaces.arrCorners:
		dicNames[dicCorner.name] = true
	_expect(dicNames.size() == objNet.objPlaces.arrCorners.size() and dicNames.size() > 10, "%d named corners, all different" % dicNames.size())
	for objRoute: RoadRoute in objNet.arrRoutes:
		var arrCorners: Array[Dictionary] = objNet.objPlaces.corners_on(objRoute)
		_expect(arrCorners.size() >= 3, "%s: %d named corners" % [objRoute.strName, arrCorners.size()])
		if OS.get_cmdline_user_args().has("--list"):
			for dicCorner: Dictionary in arrCorners:
				print("[place_check]     %5.1f  %s" % [float(dicCorner.at) / ViewHud.FLT_MILE, dicCorner.name])
