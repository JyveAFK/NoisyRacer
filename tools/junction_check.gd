extends SceneTree
## Checks the junctions (RoadJunction): that every closed road has barriers right across it, that they and
## everything at the start stand clear of the route and of the tarmac, that kerbs and lines are where they
## should be, and that the bike finds the pavement there. Works on any seeds.
## godot --headless --path . -s tools/junction_check.gd [-- --seeds=1,7 --place=FILE --streets]
## --place looks at the map file of a real place instead (and leaves out how much of everything an island has);
## and where a big city's map shuts stubs on a free ride too, at the barriers there;
## with --streets only at the traffic lights of all its streets, as on a free ride.

const STR_START: String = "res://game/roads/start_line.tscn"

var _intBad: int = 0
var _bolPlace: bool = false
var _bolLake: bool = false


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[junction_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	await process_frame
	var intSeeds: PackedInt32Array = PackedInt32Array([1])
	var strPlace: String = ""
	var bolStreets: bool = false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--place="):
			strPlace = strArg.trim_prefix("--place=")
		if strArg == "--streets":
			bolStreets = true
		if strArg.begins_with("--seeds="):
			intSeeds.clear()
			for strSeed: String in strArg.trim_prefix("--seeds=").split(",", false):
				intSeeds.append(int(strSeed))
	_check_any_shape()
	_check_priority()
	for intSeed: int in intSeeds:
		print("[junction_check] seed %d" % intSeed)
		var resIsland: IslandSettings = IslandBuilder.settings_for(intSeed)
		_bolPlace = not strPlace.is_empty()
		_bolLake = LandStyle.is_lake(intSeed) and not _bolPlace
		if _bolPlace:
			var objPlace: PlaceMap = PlaceMap.open(strPlace, bolStreets)
			_expect(objPlace.strFault.is_empty(), "%s can be used %s" % [strPlace.get_file(), objPlace.strFault])
			resIsland = PlaceSettings.make(resIsland, objPlace)
		await resIsland.prepare()
		_check_lights(resIsland.objRoads)
		_check_middles(resIsland.objRoads)
		_check_main_roads(resIsland.objRoads)
		_check_bridges(resIsland.objRoads, resIsland)
		if resIsland.objRoads.bolStreets:
			continue
		_check_shapes(resIsland.objRoads)
		_check_rounds(resIsland.objRoads)
		_check_stubs(resIsland.objRoads)
		for objRoute: RoadRoute in resIsland.objRoads.every_route():
			_check_barriers(resIsland.objRoads, objRoute)
			_check_start(resIsland.objRoads, objRoute)
			if _bolPlace:
				_check_detours(resIsland.objRoads, objRoute)
		_check_paint(resIsland.objRoads)
		_check_duals(resIsland.objRoads)
		_check_middles(resIsland.objRoads)
	print("[junction_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


static func _from_route(objRoute: RoadRoute, vc3At: Vector3) -> float:
	var fltNear: float = INF
	for intPoint: int in objRoute.vc3Points.size():
		var vc3A: Vector3 = objRoute.vc3Points[intPoint]
		if absf(vc3A.x - vc3At.x) > 60.0 or absf(vc3A.z - vc3At.z) > 60.0:
			continue
		var vc3B: Vector3 = objRoute.vc3Points[(intPoint + 1) % objRoute.vc3Points.size()]
		fltNear = minf(fltNear, Geometry2D.get_closest_point_to_segment(Vector2(vc3At.x, vc3At.z), Vector2(vc3A.x, vc3A.z), Vector2(vc3B.x, vc3B.z)).distance_to(Vector2(vc3At.x, vc3At.z)))
	return fltNear


func _check_shapes(objNet: RoadNet) -> void:
	var bolWhole: bool = true
	var bolOnRoute: bool = true
	var fltSlope: float = 0.0
	var intPainted: int = 0
	for objJunction: RoadJunction in objNet.arrJunctions:
		if Geometry2D.triangulate_polygon(objJunction.outline(0.0)).is_empty():
			print("[junction_check]     no tarmac at %s" % objJunction.vc3At)
			bolWhole = false
		for intEnd: int in objJunction.arrEnds.size():
			intPainted += 1 if objJunction.is_painted(intEnd) else 0
			fltSlope = maxf(fltSlope, absf(objJunction.vc3Ways[intEnd].y - objJunction.vc3At.y))
			# The kerb between this road and the next is pavement just outside, tarmac just inside.
			var vc3Inside: PackedVector3Array = objJunction.edge(intEnd, objJunction.next(intEnd), -0.1)
			var vc3In: Vector3 = vc3Inside[vc3Inside.size() >> 1]
			var vc3Out: Vector3 = objJunction.edge(intEnd, objJunction.next(intEnd), 0.1)[vc3Inside.size() >> 1]
			if objJunction.surface(vc3In.x, vc3In.z) != RoadJunction.Surface.TARMAC or objJunction.surface(vc3Out.x, vc3Out.z) != RoadJunction.Surface.PATH:
				print("[junction_check]     no kerb at %s, end %d of %d" % [objJunction.vc3At, intEnd, objJunction.arrEnds.size()])
			bolWhole = bolWhole and objJunction.surface(vc3In.x, vc3In.z) == RoadJunction.Surface.TARMAC and objJunction.surface(vc3Out.x, vc3Out.z) == RoadJunction.Surface.PATH
		for objRoute: RoadRoute in objNet.every_route():
			for vc3Point: Vector3 in objRoute.vc3Points:
				if Vector2(vc3Point.x - objJunction.vc3At.x, vc3Point.z - objJunction.vc3At.z).length() < objJunction.fltTurn - 1.0:
					if objJunction.surface(vc3Point.x, vc3Point.z) != RoadJunction.Surface.TARMAC:
						print("[junction_check]     %s leaves the tarmac at %s, at the junction at %s" % [objRoute.strName, vc3Point, objJunction.vc3At])
						bolOnRoute = false
	_expect(bolWhole, "%d junctions are whole, with a kerb at every corner" % objNet.arrJunctions.size())
	_expect(bolOnRoute, "every route stays on their tarmac")
	_expect(fltSlope < 0.02, "all level (%.3f m)" % fltSlope)
	_expect(intPainted > 8, "%d corners with black and white kerbs" % intPainted)


## Roundabouts that no island here has: three to eight roads, unevenly spread, and other sizes.
func _check_any_shape() -> void:
	var rngWays: RandomNumberGenerator = RandomNumberGenerator.new()
	rngWays.seed = 5
	var intMade: int = 0
	var strBad: PackedStringArray = PackedStringArray()
	for fltSize: float in [0.0, 17.0, 21.0, 26.0, 34.0, 45.0]: # 0 is a small one.
		for intWays: int in range(3, 9):
			var fltLeast: float = RoadJunction.closest_ways(fltSize) if fltSize > 0.0 else deg_to_rad(42.0)
			if fltLeast * float(intWays) > TAU - 0.05:
				continue
			for intTry: int in 6:
				intMade += 1
				var objNet: RoadNet = RoadNet.new()
				objNet.objSides = RoadSides.new()
				objNet.arrNodes.append({"at": Vector3.ZERO, "round": "large" if fltSize > 0.0 else "small", "turn": RoadJunction.turn_for(fltSize) if fltSize > 0.0 else 26.0, "size": fltSize})
				var fltSpare: PackedFloat32Array = PackedFloat32Array()
				var fltAll: float = 0.0
				for intWay: int in intWays:
					fltSpare.append(rngWays.randf() + 0.01)
					fltAll += fltSpare[intWay]
				var fltAngle: float = rngWays.randf() * TAU
				for intWay: int in intWays:
					var objRoad: RoadLine = RoadLine.new()
					objRoad.intTo = intWay + 1
					objRoad.intWhole = intWay
					objRoad.vc2iLanes[0] = Vector2i(rngWays.randi_range(1, 3), rngWays.randi_range(1, 3))
					for intPoint: int in 60:
						objRoad.vc3Points.append(Vector3(cos(fltAngle), 0.0, sin(fltAngle)) * float(intPoint) * objRoad.fltStep)
					objNet.arrNodes.append({"at": objRoad.vc3Points[-1], "end": true})
					objNet.arrRoads.append(objRoad)
					objNet.objSides.arrStretches.append([{"from": 0.0, "to": 240.0, "kind": RoadSides.Kind.FARMLAND}] as Array[Dictionary])
					fltAngle += fltLeast + fltSpare[intWay] / fltAll * (TAU - fltLeast * float(intWays))
				var strWhy: String = _look_at(objNet, fltSize)
				if strWhy != "":
					strBad.append("%.0f m with %d roads: %s" % [fltSize, intWays, strWhy])
	_expect(strBad.is_empty(), "%d roundabouts of other shapes: 3 to 8 roads, up to 45 m, small and large %s" % [intMade, strBad.slice(0, 5)])


## Which of the roads at one junction have priority. Each is [degrees, name, rank, does one give way there].
func _check_priority() -> void:
	var dicCases: Dictionary[String, Array] = {
		"the bigger road, though the side street is straighter": [[[0.0, "Main", 1, false], [90.0, "Side", 5, false], [170.0, "Main", 1, false], [270.0, "Side", 5, false]], [0, 2]],
		"the bigger road round a corner": [[[0.0, "Main", 1, false], [90.0, "Road", 1, false], [180.0, "Side", 5, false]], [0, 1]],
		"the road that keeps its name": [[[0.0, "Side", 5, false], [30.0, "Main", 5, false], [180.0, "Main", 5, false]], [1, 2]],
		"the straight one, not a corner of the same name": [[[0.0, "Side", 5, false], [90.0, "Crescent", 5, false], [180.0, "Crescent", 5, false]], [0, 2]],
		"those where nobody gives way": [[[0.0, "Main", 3, true], [90.0, "Side", 5, false], [180.0, "Main", 3, true], [270.0, "Side", 5, false]], [1, 3]],
		"the bigger road where everyone gives way": [[[0.0, "Side", 5, true], [90.0, "Main", 3, true], [180.0, "Side", 5, true], [270.0, "Main", 3, true]], [1, 3]],
		"the straightest where nothing is known": [[[0.0, "Side", -1, false], [90.0, "Main", -1, false], [180.0, "Side", -1, false], [260.0, "Main", -1, false]], [0, 2]],
	}
	for strCase: String in dicCases:
		var objNet: RoadNet = RoadNet.new()
		objNet.objSides = RoadSides.new()
		objNet.arrNodes.append({"at": Vector3.ZERO, "turn": 14.0})
		for arrWay: Array in dicCases[strCase][0]:
			var objRoad: RoadLine = RoadLine.new()
			objRoad.intTo = objNet.arrNodes.size()
			objRoad.intWhole = objNet.arrRoads.size()
			objRoad.strName = arrWay[1]
			objRoad.intRanks[0] = arrWay[2]
			objRoad.bolGives[0] = arrWay[3]
			for intPoint: int in 60:
				objRoad.vc3Points.append(Vector3(cos(deg_to_rad(arrWay[0])), 0.0, sin(deg_to_rad(arrWay[0]))) * float(intPoint) * objRoad.fltStep)
			objNet.arrNodes.append({"at": objRoad.vc3Points[-1], "end": true})
			objNet.arrRoads.append(objRoad)
			objNet.objSides.arrStretches.append([{"from": 0.0, "to": 240.0, "kind": RoadSides.Kind.FARMLAND}] as Array[Dictionary])
		var objJunction: RoadJunction = RoadJunction.new()
		objJunction.setup(objNet, 0)
		var arrMain: Array = [int(objJunction.arrEnds[objJunction.intMainA].road), int(objJunction.arrEnds[objJunction.intMainB].road)]
		arrMain.sort()
		_expect(arrMain == dicCases[strCase][1], "priority for %s" % strCase)


## No two roads give way to a smaller one, and none has priority where one really gives way, but for what else is known.
func _check_main_roads(objNet: RoadNet) -> void:
	var intKnown: int = 0
	var intSigns: int = 0
	var strBad: PackedStringArray = PackedStringArray()
	for objJunction: RoadJunction in objNet.arrJunctions:
		if objJunction.intRound != RoadJunction.Round.NONE or objJunction.arrEnds.size() < 3:
			continue
		var intMain: int = -1
		var intBigger: int = 0
		var intFree: int = 0
		var bolSign: bool = false
		for intPass: int in 2:
			for intEnd: int in objJunction.arrEnds.size():
				var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
				var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
				var intSide: int = 0 if bool(dicEnd.start) else 1
				if intPass == 0:
					intFree += 0 if objRoad.bolGives[intSide] else 1
					if not objJunction.gives_way(intEnd):
						intMain = maxi(intMain, objRoad.intRanks[intSide])
						bolSign = bolSign or objRoad.bolGives[intSide]
				elif objRoad.intRanks[intSide] < intMain:
					intBigger += 1
		if intMain < 0:
			continue
		intKnown += 1
		var bolSigns: bool = intFree < objJunction.arrEnds.size() and intFree >= 2
		intSigns += 1 if bolSigns else 0
		var bolDual: bool = objJunction.fltReserves[objJunction.intMainA] > 0.0 and objJunction.fltReserves[objJunction.intMainB] > 0.0
		if (bolSigns and bolSign) or (not bolSigns and not bolDual and intBigger > 1):
			strBad.append("%s" % objJunction.vc3At)
	_expect(strBad.is_empty(), "the right road has priority at %d junctions where that is known, %d of them by their signs %s" % [intKnown, intSigns, strBad.slice(0, 5)])


## What is wrong with the one junction of this network, if anything.
func _look_at(objNet: RoadNet, fltSize: float) -> String:
	var objJunction: RoadJunction = RoadJunction.new()
	objJunction.setup(objNet, 0)
	if Geometry2D.triangulate_polygon(objJunction.outline(0.0)).is_empty():
		return "no tarmac"
	if RoadPaint.new().build(objJunction, objNet).is_empty() or RoadIslandMesh.new().build_corners(objJunction).is_empty():
		return "nothing to show"
	for intEnd: int in objJunction.arrEnds.size():
		var vc3Inside: PackedVector3Array = objJunction.edge(intEnd, objJunction.next(intEnd), -0.1)
		var vc3In: Vector3 = vc3Inside[vc3Inside.size() >> 1]
		var vc3Out: Vector3 = objJunction.edge(intEnd, objJunction.next(intEnd), 0.1)[vc3Inside.size() >> 1]
		if objJunction.surface(vc3In.x, vc3In.z) != RoadJunction.Surface.TARMAC or objJunction.surface(vc3Out.x, vc3Out.z) != RoadJunction.Surface.PATH:
			return "no kerb"
		if fltSize == 0.0:
			continue
		for intOther: int in objJunction.arrEnds.size():
			if intOther == intEnd:
				continue
			for vc3Ride: Vector3 in RoadJunction.way_round(Vector3.ZERO, objJunction.way_out(intEnd), objJunction.way_out(intOther), fltSize, objJunction.fltTurn):
				if objJunction.surface(vc3Ride.x, vc3Ride.z) != RoadJunction.Surface.TARMAC or objJunction.room_at(vc3Ride.x, vc3Ride.z) < 0.8:
					return "the way round leaves the tarmac or meets an island at %s" % vc3Ride
	return ""


## The lanes into and out of every large roundabout: on tarmac, wide enough, each with its own arrow, and the road is
## wider for them if it is long enough.
func _check_ways_in(objNet: RoadNet) -> void:
	var intLanes: int = 0
	var intWider: int = 0
	var fltLeast: float = INF
	var strBad: PackedStringArray = PackedStringArray()
	var objPaint: RoadPaint = RoadPaint.new()
	for objJunction: RoadJunction in objNet.arrJunctions:
		for intEnd: int in objJunction.arrEnds.size() if objJunction.intRound == RoadJunction.Round.LARGE else 0:
			var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
			var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
			var vc2Way: Vector2 = objRoad.vc2Ways[0 if bool(dicEnd.start) else 1]
			intWider += 1 if vc2Way.y > 0.0 else 0
			var strArrows: PackedStringArray = objJunction.arrows(intEnd)
			if strArrows.size() != objJunction.vc2iLanes[intEnd].x or (strArrows.size() > 1 and strArrows.has("") and not objRoad.strArrows.has("|".join(strArrows))):
				strBad.append("arrows %s at %s" % [strArrows, objJunction.vc3At])
			for bolIn: bool in [true, false]:
				var intHere: int = objJunction.vc2iLanes[intEnd].x if bolIn else objJunction.vc2iLanes[intEnd].y
				intLanes += intHere
				for fltAway: float in [objJunction.fltSize + 4.0, objJunction.fltSize + 12.0, objJunction.fltTurn + vc2Way.x * 0.5]:
					var vc2Sides: Vector2 = objPaint._lane_sides(objJunction, objNet, intEnd, bolIn, fltAway)
					if fltAway < objJunction.fltTurn or vc2Way.y > 0.0:
						fltLeast = minf(fltLeast, (vc2Sides.y - vc2Sides.x) / float(intHere))
					for intLane: int in intHere if fltAway < objJunction.fltTurn else 0:
						var vc3In: Vector3 = objPaint._in_lane(objJunction, objNet, intEnd, bolIn, fltAway, (float(intLane) + 0.5) / float(intHere))
						if objJunction.surface(vc3In.x, vc3In.z) != RoadJunction.Surface.TARMAC or objJunction.on_island(vc3In.x, vc3In.z):
							strBad.append("a lane off the tarmac at %s" % vc3In)
	var bolNone: bool = _bolPlace and not objNet.arrJunctions.any(func(objEach: RoadJunction) -> bool: return objEach.intRound == RoadJunction.Round.LARGE)
	_expect(strBad.is_empty() and (bolNone or (fltLeast > 2.4 and intWider > 0)), "%d lanes in and out of large roundabouts, at least %.2f m wide, on %d roads that are wider for them %s" % [intLanes, fltLeast, intWider, strBad.slice(0, 5)])


## Roundabouts and turning lanes: how many, that the helpers' line keeps clear of every island and wall and
## goes round clockwise, and that they are solid. Then the gravel.
func _check_rounds(objNet: RoadNet) -> void:
	var intRounds: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var intLanes: int = 0
	for objJunction: RoadJunction in objNet.arrJunctions:
		intRounds[objJunction.intRound] += 1
		intLanes += 1 if objJunction.dicNode.has("lane") else 0
	_expect(_bolPlace or intRounds[RoadJunction.Round.LARGE] == (1 if _bolLake else 2) and intRounds[RoadJunction.Round.SMALL] in ([1] if _bolLake else [2, 4]) and intLanes >= 3, "%d large roundabouts, %d small ones (4 where there is room for the pair), %d turning lanes" % [intRounds[RoadJunction.Round.LARGE], intRounds[RoadJunction.Round.SMALL], intLanes])
	_check_ways_in(objNet)
	for objRoute: RoadRoute in objNet.every_route():
		var fltNear: float = INF
		var fltOff: float = 0.0
		var fltStep: float = 0.0
		var intHits: int = 0
		var intPast: int = 0
		for objJunction: RoadJunction in objNet.arrJunctions:
			if objJunction.arrIslands.is_empty():
				continue
			var vc3Before: Vector3 = Vector3.INF
			var fltRound: float = 0.0
			for intPoint: int in objRoute.vc3Points.size():
				var vc3Point: Vector3 = objRoute.vc3Points[intPoint]
				if absf(vc3Point.x - objJunction.vc3At.x) > 62.0 or absf(vc3Point.z - objJunction.vc3At.z) > 62.0:
					vc3Before = Vector3.INF
					continue
				var vc3Ride: Vector3 = objRoute.beside(float(intPoint) * RoadRoute.FLT_STEP)
				fltNear = minf(fltNear, objJunction.room_at(vc3Ride.x, vc3Ride.z))
				if objJunction.surface(vc3Ride.x, vc3Ride.z) == RoadJunction.Surface.PATH:
					fltOff += 1.0
				if vc3Before != Vector3.INF:
					intPast += 1
					fltStep = maxf(fltStep, absf(objRoute.aside(float(intPoint) * RoadRoute.FLT_STEP, 0.0) - objRoute.aside(float(intPoint - 1) * RoadRoute.FLT_STEP, 0.0)))
					intHits += 1 if objJunction.hit(vc3Before, vc3Ride, 0.0) != Vector2.ZERO else 0
					fltRound += (Vector2(vc3Before.x - objJunction.vc3At.x, vc3Before.z - objJunction.vc3At.z)).angle_to(Vector2(vc3Ride.x - objJunction.vc3At.x, vc3Ride.z - objJunction.vc3At.z))
				vc3Before = vc3Ride
			if objJunction.intRound == RoadJunction.Round.LARGE and fltRound < 0.0:
				_expect(false, "%s goes the wrong way round at %s" % [objRoute.strName, objJunction.vc3At])
		if intPast > 0:
			_expect(fltNear > 0.75 and fltOff == 0.0 and intHits == 0 and fltStep < 0.8, "%s: helpers pass islands and walls with %.2f m to spare, moving over at most %.2f m in %.0f" % [objRoute.strName, fltNear, fltStep, RoadRoute.FLT_STEP])
	var intSolid: int = 0
	var intTried: int = 0
	for objJunction: RoadJunction in objNet.arrJunctions:
		for dicIsland: Dictionary in objJunction.arrIslands:
			var vc3Post: Vector3 = dicIsland.a
			intTried += 1
			intSolid += 1 if objJunction.hit(vc3Post + Vector3(0.9, 0.0, 0.9), vc3Post + Vector3(-0.9, 0.0, -0.9), 0.0) != Vector2.ZERO else 0
		if objJunction.intRound == RoadJunction.Round.LARGE:
			for intEnd: int in objJunction.arrEnds.size():
				var vc2Way: Vector2 = objJunction.way_out(intEnd).rotated(objJunction.between(intEnd, objJunction.next(intEnd)) * 0.5)
				var vc3Way: Vector3 = Vector3(vc2Way.x, 0.0, vc2Way.y)
				intTried += 2
				intSolid += 1 if objJunction.hit(objJunction.vc3At + vc3Way * (objJunction.fltWall + 1.2), objJunction.vc3At + vc3Way * (objJunction.fltWall - 0.2), 0.4) != Vector2.ZERO else 0
				var bolWall: bool = false
				for intStep: int in 50:
					bolWall = bolWall or objJunction.hit(objJunction.vc3At + vc3Way * (objJunction.fltSize - 1.0 + float(intStep)), objJunction.vc3At + vc3Way * (objJunction.fltSize + float(intStep)), 0.1) != Vector2.ZERO
				intSolid += 1 if bolWall else 0
	_expect(intSolid == intTried, "%d of %d bollards and walls are solid" % [intSolid, intTried])
	var fltGravel: float = 0.0
	var intParts: int = 0
	var bolWhere: bool = true
	for intRoad: int in objNet.arrRoads.size():
		for fltSide: float in [-1.0, 1.0]:
			for vc2Part: Vector2 in RoadWidths.gravel_parts(objNet.arrRoads[intRoad], fltSide):
				intParts += 1
				fltGravel += vc2Part.y - vc2Part.x
				var intKind: RoadSides.Kind = objNet.objSides.kind_at(intRoad, (vc2Part.x + vc2Part.y) * 0.5)
				bolWhere = bolWhere and not intKind in [RoadSides.Kind.TOWN, RoadSides.Kind.VILLAGE, RoadSides.Kind.ESTATE, RoadSides.Kind.TUNNEL]
	_expect((_bolPlace or intParts > (30 if _bolLake else 60)) and bolWhere, "gravel in %d places, %.1f km in all, none of it in towns or woods" % [intParts, fltGravel / 1000.0])


## The barriers of a free ride in a big city's map: across every road that no route uses, and clear of every route.
func _check_stubs(objNet: RoadNet) -> void:
	var intShut: int = 0
	var intOpen: int = 0
	var fltNear: float = INF
	for objJunction: RoadJunction in objNet.arrJunctions:
		var arrLines: Array[PackedVector3Array] = RaceBarriers.lines_for(objJunction, objNet.arrRoutes)
		for intEnd: int in objJunction.arrEnds.size():
			if not objNet.is_shut(int(objJunction.arrEnds[intEnd].road)):
				continue
			intShut += 1
			var vc2Out: Vector2 = objJunction.way_out(intEnd)
			# From the middle of each route's own bend, as in _check_barriers().
			for objRoute: RoadRoute in objNet.arrRoutes:
				var vc3Bend: Vector3 = objRoute.vc3Points[0]
				for vc3Point: Vector3 in objRoute.vc3Points:
					if vc3Point.distance_squared_to(objJunction.vc3At) < vc3Bend.distance_squared_to(objJunction.vc3At):
						vc3Bend = vc3Point
				if vc3Bend.distance_to(objJunction.vc3At) > objJunction.fltTurn:
					continue
				if objJunction.intRound == RoadJunction.Round.LARGE:
					vc3Bend = objJunction.vc3At
				for fltAcross: float in [-3.4, 0.0, 3.4]:
					var vc2Far: Vector2 = Vector2(objJunction.vc3Ways[intEnd].x, objJunction.vc3Ways[intEnd].z) + vc2Out.orthogonal() * fltAcross
					var bolStopped: bool = false
					for vc3Line: PackedVector3Array in arrLines:
						for intPoint: int in vc3Line.size() - 1:
							bolStopped = bolStopped or Geometry2D.segment_intersects_segment(vc2Far, Vector2(vc3Bend.x, vc3Bend.z), Vector2(vc3Line[intPoint].x, vc3Line[intPoint].z), Vector2(vc3Line[intPoint + 1].x, vc3Line[intPoint + 1].z)) != null
					if not bolStopped:
						intOpen += 1
						print("[junction_check]     open on a free ride at %s %s, %.1f m across, from %s" % [objJunction.dicNode.name, objJunction.vc3At, fltAcross, objRoute.strName])
		if objJunction.arrEnds.any(func(dicEnd: Dictionary) -> bool: return objNet.is_shut(int(dicEnd.road))):
			for vc3Line: PackedVector3Array in arrLines:
				for vc3At: Vector3 in vc3Line:
					for objRoute: RoadRoute in objNet.every_route():
						fltNear = minf(fltNear, _from_route(objRoute, vc3At))
	if intShut == 0:
		_expect(not CityLook.bolOn, "a free ride has every road open")
		return
	_expect(intOpen == 0, "a free ride: %d stubs, all barred from kerb to kerb (%d gaps)" % [intShut, intOpen])
	_expect(fltNear > 4.0, "and their barriers at least %.1f m from every route's middle" % fltNear)


func _check_barriers(objNet: RoadNet, objRoute: RoadRoute) -> void:
	var fltNear: float = INF
	var fltFar: float = 0.0
	var intOpen: int = 0
	var intClosed: int = 0
	for objJunction: RoadJunction in objNet.arrJunctions:
		var arrLines: Array[PackedVector3Array] = RaceBarriers.lines(objJunction, objRoute)
		for vc3Line: PackedVector3Array in arrLines:
			for vc3At: Vector3 in vc3Line:
				fltNear = minf(fltNear, _from_route(objRoute, vc3At))
				fltFar = maxf(fltFar, Vector2(vc3At.x - objJunction.vc3At.x, vc3At.z - objJunction.vc3At.z).length() - (objJunction.fltSize - RoadJunction.FLT_LARGE if objJunction.intRound == RoadJunction.Round.LARGE else 0.0))
		for dicEnd: Dictionary in RaceBarriers.closed_ends(objNet, objRoute):
			var intEnd: int = objJunction.end_of(int(dicEnd.road))
			if intEnd < 0 or bool(objJunction.arrEnds[intEnd].start) != bool(dicEnd.start):
				continue
			intClosed += 1
			# From the middle of the route's bend into the closed road, along its middle and near both kerbs.
			var vc3Bend: Vector3 = objRoute.vc3Points[0]
			for vc3Point: Vector3 in objRoute.vc3Points:
				if vc3Point.distance_squared_to(objJunction.vc3At) < vc3Bend.distance_squared_to(objJunction.vc3At):
					vc3Bend = vc3Point
			if objJunction.intRound == RoadJunction.Round.LARGE: # (Taking the first way out, one never gets to the circle.)
				vc3Bend = objJunction.vc3At
			for fltAcross: float in [-3.4, 0.0, 3.4]:
				var vc2Out: Vector2 = objJunction.way_out(intEnd)
				var vc2Far: Vector2 = Vector2(objJunction.vc3Ways[intEnd].x, objJunction.vc3Ways[intEnd].z) + vc2Out.orthogonal() * fltAcross
				var bolStopped: bool = false
				for vc3Line: PackedVector3Array in arrLines:
					for intPoint: int in vc3Line.size() - 1:
						bolStopped = bolStopped or Geometry2D.segment_intersects_segment(vc2Far, Vector2(vc3Bend.x, vc3Bend.z), Vector2(vc3Line[intPoint].x, vc3Line[intPoint].z), Vector2(vc3Line[intPoint + 1].x, vc3Line[intPoint + 1].z)) != null
				intOpen += 0 if bolStopped else 1
				if not bolStopped:
					print("[junction_check]     open at %s %s, %.1f m across, %d roads" % [objJunction.dicNode.name, objJunction.vc3At, fltAcross, objJunction.arrEnds.size()])
	_expect(intClosed > 0 and intOpen == 0, "%s: %d closed roads, all barred from kerb to kerb (%d gaps)" % [objRoute.strName, intClosed, intOpen])
	_expect(fltNear > RoadNet.FLT_HALF_WIDTH + (1.0 if _bolPlace else 1.2) and fltFar < (32.0 if _bolPlace else 26.0), "%s: barriers at least %.1f m from the route's middle, and at most %.0f m out" % [objRoute.strName, fltNear, fltFar])


## The yellow signs of a real place: one for every closed road that riders come past, off the route, facing them.
func _check_detours(objNet: RoadNet, objRoute: RoadRoute) -> void:
	var arrSigns: Array[Dictionary] = RaceBarriers.detours(objNet, objRoute)
	var fltNear: float = INF
	var intTurns: int = 0
	for dicSign: Dictionary in arrSigns:
		fltNear = minf(fltNear, _from_route(objRoute, dicSign.at as Vector3))
		intTurns += 0 if float(dicSign.turn) == 0.0 else 1
	var intClosed: int = RaceBarriers.closed_ends(objNet, objRoute).size()
	_expect(fltNear > RoadNet.FLT_HALF_WIDTH + 2.0 and arrSigns.size() > intClosed >> 1 and arrSigns.size() <= intClosed, "%s: %d signs for %d closed roads, %d of them for a turn, at least %.1f m from the route's middle" % [objRoute.strName, arrSigns.size(), intClosed, intTurns, fltNear])


## Everything solid at the start, corner by corner.
func _check_start(objNet: RoadNet, objRoute: RoadRoute) -> void:
	var nodLine: Node3D = (load(STR_START) as PackedScene).instantiate() as Node3D
	var vc3At: Vector3 = objRoute.at(0.0)
	var vc3Way: Vector3 = objRoute.at(3.0) - vc3At
	var trnLine: Transform3D = Transform3D(Basis.looking_at(Vector3(vc3Way.x, 0.0, vc3Way.z)), vc3At)
	var strBad: PackedStringArray = PackedStringArray()
	var fltNear: float = INF
	for nodShape: Node in nodLine.get_node("Solid").get_children():
		var vc3Size: Vector3 = ((nodShape as CollisionShape3D).shape as BoxShape3D).size
		for vc2Corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var vc3Corner: Vector3 = trnLine * ((nodShape as Node3D).position + Vector3(vc3Size.x * vc2Corner.x, 0.0, vc3Size.z * vc2Corner.y))
			var fltOff: float = _from_route(objRoute, vc3Corner) - RoadNet.FLT_HALF_WIDTH
			fltNear = minf(fltNear, fltOff)
			var objJunction: RoadJunction = objNet.junction_near(vc3Corner.x, vc3Corner.z)
			if fltOff < 0.8 or (objJunction != null and objJunction.surface(vc3Corner.x, vc3Corner.z) == RoadJunction.Surface.TARMAC):
				strBad.append("%s %.1f m" % [nodShape.name, fltOff])
				break
	nodLine.free()
	_expect(strBad.is_empty(), "%s: nothing at the start is on the tarmac, the nearest is %.1f m off it %s" % [objRoute.strName, fltNear, strBad])


## Dual carriageways: every route keeps to the middle of its own side, clear of the grass.
func _check_duals(objNet: RoadNet) -> void:
	var fltLong: float = 0.0
	var intPast: int = 0
	var intGaps: int = 0
	for objRoad: RoadLine in objNet.arrRoads:
		for vc2Part: Vector2 in objRoad.vc2Reserves:
			fltLong += vc2Part.y - vc2Part.x
	for objJunction: RoadJunction in objNet.arrJunctions:
		if objJunction.intRound == RoadJunction.Round.NONE and objJunction.arrEnds.size() > 2 and objJunction.fltReserves[objJunction.intMainA] > 0.0 and objJunction.fltReserves[objJunction.intMainB] > 0.0:
			intPast += 1 if objJunction.goes_on() else 0
			intGaps += 0 if objJunction.goes_on() else 1
	var strBad: PackedStringArray = PackedStringArray()
	var intOn: int = 0
	var fltNear: float = INF
	var fltEdge: float = INF
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for objRoute: RoadRoute in objNet.every_route():
		var fltTight: float = 0.0
		var fltWhere: float = 0.0
		for intPoint: int in objRoute.vc3Points.size():
			var fltAlong: float = float(intPoint) * RoadRoute.FLT_STEP
			var fltBend: float = absf(RoadPlanner.bend(objRoute.at(fltAlong - 6.0), objRoute.at(fltAlong), objRoute.at(fltAlong + 6.0)))
			if fltBend > fltTight:
				fltTight = fltBend
				fltWhere = fltAlong
			var vc3Ride: Vector3 = objRoute.beside(fltAlong)
			objNet.objSides.find(vc3Ride, objSpot)
			if objSpot.intRoad < 0 or not objRoute.uses(objSpot.intRoad):
				continue
			var objRoad: RoadLine = objNet.arrRoads[objSpot.intRoad]
			var fltHalf: float = objRoad.reserve(objSpot.fltAlong)
			if fltHalf == 0.0:
				continue
			var fltAcross: float = objSpot.across(vc3Ride.x, vc3Ride.z)
			var vc3On: Vector3 = objRoute.at(fltAlong + 2.0) - objRoute.at(fltAlong - 2.0)
			intOn += 1
			fltNear = minf(fltNear, absf(fltAcross) - fltHalf)
			fltEdge = minf(fltEdge, objRoad.half(objSpot.fltAlong) - absf(fltAcross))
			if objSpot.vc2Right.orthogonal().dot(Vector2(vc3On.x, vc3On.z)) * fltAcross > 0.0 or absf(fltAcross) < fltHalf:
				strBad.append("%s at %.0f m, on %s" % [objRoute.strName, fltAlong, objRoad.strName])
		_expect(fltTight < 1.0 / 4.5, "%s: no corner tighter than %.0f m, at %.0f m %s" % [objRoute.strName, 1.0 / maxf(fltTight, 0.0001), fltWhere, objRoute.at(fltWhere)])
	if not _bolPlace and not _bolLake: # (A lake has none.)
		var dicDuals: Dictionary[int, float] = {}
		for objRoad: RoadLine in objNet.arrRoads:
			for vc2Part: Vector2 in objRoad.vc2Reserves:
				dicDuals[objRoad.intWhole] = dicDuals.get(objRoad.intWhole, 0.0) + vc2Part.y - vc2Part.x
		_expect(dicDuals.size() == IslandRoads.ARR_DUALS.size() and dicDuals.values().min() > 400.0, "a dual carriageway on both roads that get one, with grass for so many metres: %s" % dicDuals)
		var strDual: PackedStringArray = PackedStringArray()
		for objRoute: RoadRoute in objNet.arrRoutes:
			if objRoute.bolDual:
				strDual.append(objRoute.strName)
		_expect(strDual == PackedStringArray(["Full course", "Full course and southern hills", "West hills lap"]) or strDual == PackedStringArray(["Full course", "Full course and southern hills"]), "only these routes ride one: %s" % ", ".join(strDual))
	if fltLong > 0.0:
		_expect(strBad.is_empty() and (intOn == 0 or fltNear > 1.0 and fltEdge > 1.3), "%.1f km of dual carriageway, %d junctions with a gap and %d without; routes ride %.1f km of it on the left, %.1f m from the grass and %.1f from the edge %s" % [fltLong * 0.001, intGaps, intPast, float(intOn) * RoadRoute.FLT_STEP * 0.001, fltNear, fltEdge, strBad.slice(0, 5)])


## The barrier on the grass of dual carriageways: it stands on it, stops a bike from both sides and is open where one can
## cross; and the signs before large roundabouts, on grass or beside the road, and those who come see them.
func _check_middles(objNet: RoadNet) -> void:
	var fltLong: float = 0.0
	var strBad: PackedStringArray = PackedStringArray()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		for vc2Part: Vector2 in objRoad.vc2Reserves:
			var fltAlong: float = vc2Part.x + 0.5
			while fltAlong < vc2Part.y:
				var vc2Rails: Vector2 = objRoad.barrier(fltAlong)
				if vc2Rails.y >= 1.0:
					fltLong += 5.0
					var vc3At: Vector3 = objRoad.at(fltAlong)
					var vc2Right: Vector2 = RoadSides._right(objRoad, fltAlong)
					var vc3Right: Vector3 = Vector3(vc2Right.x, 0.0, vc2Right.y)
					var objSpot: RoadSides.Spot = RoadSides.Spot.new()
					objSpot.intRoad = intRoad
					objSpot.fltAlong = fltAlong
					objSpot.vc2Middle = Vector2(vc3At.x, vc3At.z)
					objSpot.vc2Right = vc2Right
					for fltSide: float in [-1.0, 1.0]:
						var vc3From: Vector3 = vc3At + vc3Right * fltSide * (vc2Rails.x + 0.5)
						if objNet.objSides.hit(objSpot, vc3From, vc3At + vc3Right * fltSide * (vc2Rails.x + 0.1), 0.1).dot(vc2Right * fltSide) < 0.9 or objNet.objSides.hit(objSpot, vc3From, vc3From, 0.1) != Vector2.ZERO:
							strBad.append("%s at %s lets a bike through" % [objRoad.strName, vc3At.round()])
					if vc2Rails.x + 0.06 > objRoad.apart(fltAlong) - 0.3:
						strBad.append("%s at %s is too near the road" % [objRoad.strName, vc3At.round()])
				fltAlong += 5.0
	for objJunction: RoadJunction in objNet.arrJunctions:
		var fltA: float = objJunction.fltReserves[objJunction.intMainA]
		var fltB: float = objJunction.fltReserves[objJunction.intMainB]
		if objJunction.intRound == RoadJunction.Round.NONE and objJunction.arrEnds.size() > 2 and fltA > 0.0 and fltB > 0.0:
			if not objJunction.goes_on():
				if not objJunction.arrReserves.is_empty():
					strBad.append("no gap at %s" % objJunction.vc3At.round())
				continue
			var vc3Line: PackedVector3Array = objJunction.arrReserves[0].line
			var intPoint: int = vc3Line.size() >> 1
			var vc3Way: Vector3 = (vc3Line[intPoint] - vc3Line[intPoint - 1]).normalized()
			var fltRail: float = RoadWidths.rail((objJunction.arrReserves[0].halves as PackedFloat32Array)[intPoint])
			for fltSide: float in [-1.0, 1.0]:
				var vc3Off: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x) * fltSide
				if objJunction.hit(vc3Line[intPoint] + vc3Off * (fltRail + 0.5), vc3Line[intPoint] + vc3Off * (fltRail + 0.1), 0.1).dot(Vector2(vc3Off.x, vc3Off.z)) < 0.9:
					strBad.append("open at %s" % objJunction.vc3At.round())
	var intMiddle: int = 0
	var intLeft: int = 0
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort != RoadPlaces.Sort.ROUNDABOUT:
			continue
		var objRoad: RoadLine = objNet.arrRoads[objPlace.intRoad]
		var fltNear: float = objRoad.edge(objPlace.fltSide, objPlace.fltAlong) + objPlace.fltOut
		if objPlace.fltOut > 0.0:
			intLeft += 1
		else:
			intMiddle += 1
			if absf(fltNear + objPlace.vc3Size.z * 0.5) > 0.01 or objRoad.reserve(objPlace.fltAlong) < RoadPlaces.VC3_ROUNDABOUT.x * 0.5:
				strBad.append("the sign on %s at %.0f m" % [objRoad.strName, objPlace.fltAlong])
		if objPlace.fltSide != -float(objPlace.intFacing):
			strBad.append("the sign on %s at %.0f m is on the right" % [objRoad.strName, objPlace.fltAlong])
	if fltLong > 0.0:
		_expect(strBad.is_empty() and intLeft <= intMiddle, "%.1f km of barrier on them, %d signs of roundabouts in the middle and %d on the left %s" % [fltLong * 0.001, intMiddle, intLeft, strBad.slice(0, 5)])


## Traffic lights: a place to stop on every road, poles off the tarmac, and never two turns green at once.
func _check_lights(objNet: RoadNet) -> void:
	var intLit: int = 0
	var intPoles: int = 0
	var fltNear: float = INF
	var strBad: PackedStringArray = PackedStringArray()
	for objJunction: RoadJunction in objNet.arrJunctions:
		if objJunction.objLights == null:
			if bool(objJunction.dicNode.get("lights", false)):
				strBad.append("%s has none after all" % objJunction.vc3At)
			continue
		var objLights: RoadLights = objJunction.objLights
		intLit += 1
		intPoles += objLights.arrPoles.size()
		var intSeen: int = 0 # Ends with a pole to look at.
		for objPole: RoadLights.Pole in objLights.arrPoles:
			intSeen |= 1 << objPole.intEnd
			for intSide: int in 32:
				for fltOff: float in [0.1, 0.2, 0.3, 0.4, 0.6, 0.8] as Array[float]:
					var vc3Near: Vector3 = objPole.vc3At + Vector3(fltOff, 0.0, 0.0).rotated(Vector3.UP, float(intSide) * TAU / 32.0)
					if objJunction.surface(vc3Near.x, vc3Near.z) == RoadJunction.Surface.TARMAC:
						fltNear = minf(fltNear, fltOff)
			for objRoad: RoadLine in objNet.arrRoads:
				if objRoad.vc3Points[0].distance_to(objPole.vc3At) > objRoad.length() + 50.0:
					continue
				for intPoint: int in objRoad.vc3Points.size():
					var fltAlong: float = float(intPoint) * objRoad.fltStep
					if objRoad.vc3Points[intPoint].distance_to(objPole.vc3At) < objRoad.half(fltAlong) and objNet.junction_of(objRoad.intFrom) != objJunction and objNet.junction_of(objRoad.intTo) != objJunction:
						strBad.append("%s: a pole on %s" % [objJunction.vc3At, objRoad.strName])
						break
			var vc3Back: Vector3 = objPole.vc3At + objPole.vc3Facing * 0.5 # (Another may stand 1 m away.)
			if objJunction.hit(vc3Back, objPole.vc3At - objPole.vc3Facing * 0.5, 0.0).dot(Vector2(objPole.vc3Facing.x, objPole.vc3Facing.z)) < 0.9:
				strBad.append("%s: one rides through a pole" % objJunction.vc3At)
		for intEnd: int in objJunction.arrEnds.size():
			if intSeen & (1 << intEnd) == 0 and (objNet.bolStreets or objNet.arrRoutes.any(func(objRoute: RoadRoute) -> bool: return objRoute.uses(int(objJunction.arrEnds[intEnd].road)))): # (Nobody comes from a road that is barred.)
				strBad.append("%s: nothing to look at from end %d" % [objJunction.vc3At, intEnd])
			if objLights.fltStops[intEnd] < 4.0 or objLights.fltStops[intEnd] > objJunction.mouth(intEnd):
				strBad.append("%s: stops at %.1f m" % [objJunction.vc3At, objLights.fltStops[intEnd]])
		var intWas: PackedInt32Array = PackedInt32Array()
		for intTick: int in ceili(objLights.fltRound * 2.0) + 1:
			var intOpen: int = -1
			for intEnd: int in objJunction.arrEnds.size():
				var enmNow: RoadLights.Lamps = objLights.shown(intEnd, float(intTick) * 0.5)
				if enmNow != RoadLights.Lamps.RED:
					if intOpen >= 0 and intOpen != objLights.intTurns[intEnd]:
						strBad.append("%s: two turns at once" % objJunction.vc3At)
					intOpen = objLights.intTurns[intEnd]
				if intTick > 0 and enmNow != intWas[intEnd] and enmNow != posmod(intWas[intEnd] + 1, 4) and not (CityLook.bolOn and enmNow == RoadLights.Lamps.GREEN and intWas[intEnd] == RoadLights.Lamps.RED): # (No red and amber in Japan.)
					strBad.append("%s: %d after %d" % [objJunction.vc3At, enmNow, intWas[intEnd]])
				if intTick == 0:
					intWas.append(enmNow)
				intWas[intEnd] = enmNow
	_expect(_bolPlace or intLit == (1 if _bolLake else 2), "traffic lights at the crossroads of the towns that have one (%d)" % intLit)
	if intLit > 0:
		_expect(strBad.is_empty() and fltNear > 0.35, "%d junctions with traffic lights, %d poles, %.1f m from the tarmac or more %s" % [intLit, intPoles, fltNear, strBad.slice(0, 8)])


func _check_paint(objNet: RoadNet) -> void:
	var intKinds: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0]) # As RoadPaint.Middle.
	var intSharp: int = 0
	var intSharpDouble: int = 0
	var intStart: int = Time.get_ticks_msec()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		var bytMiddles: PackedByteArray = RoadPaint.middles(objRoad, RoadView.built_up(objNet, intRoad), true, true)
		for intPoint: int in range(20, bytMiddles.size() - 20):
			intKinds[bytMiddles[intPoint]] += 1
			if bytMiddles[intPoint] < RoadPaint.Middle.DUAL and absf(RoadSides._bend(objRoad, float(intPoint) * objRoad.fltStep)) > 1.0 / 60.0:
				intSharp += 1
				intSharpDouble += 1 if bytMiddles[intPoint] == RoadPaint.Middle.DOUBLE else 0
	var fltAll: float = float(intKinds[0] + intKinds[1] + intKinds[2]) * 0.01
	_expect(float(intSharpDouble) > float(intSharp) * (0.9 if _bolPlace else 0.95), "%d of %d sharp places have double white lines" % [intSharpDouble, intSharp])
	_expect(intKinds[2] < roundi(fltAll * 35.0) and intKinds[0] > roundi(fltAll * 30.0), "middle lines: %.0f%% dashes, %.0f%% longer dashes, %.0f%% double (%d ms)" % [intKinds[0] / fltAll, intKinds[1] / fltAll, intKinds[2] / fltAll, Time.get_ticks_msec() - intStart])
	var intMost: int = 0
	var bolGood: bool = true
	for objJunction: RoadJunction in objNet.arrJunctions:
		var arrMesh: Array = RoadPaint.new().build(objJunction, objNet)
		var vc3Points: PackedVector3Array = arrMesh[Mesh.ARRAY_VERTEX]
		intMost = maxi(intMost, vc3Points.size())
		for vc3Point: Vector3 in vc3Points:
			bolGood = bolGood and vc3Point.is_finite() and absf(vc3Point.y) < (0.1 if objJunction.dicNode.get("lane") == null and objJunction.intRound == RoadJunction.Round.NONE else 8.0) # (A strip goes on up the road.)
	_expect(bolGood and intMost < 9000, "junction lines lie flat, at most %d corners" % intMost)


## Bridges: nothing of the land shows through them, a bank carries the road at both ends, their walls hold from both
## sides, and no other road is in the way.
func _check_bridges(objNet: RoadNet, resIsland: IslandSettings) -> void:
	var intBridges: int = 0
	var intOpen: int = 0
	var strBad: PackedStringArray = PackedStringArray()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		for vc2Bridge: Vector2 in objRoad.vc2Bridges:
			intBridges += 1
			var strWhere: String = "%s at %s" % [objRoad.strName, objRoad.at((vc2Bridge.x + vc2Bridge.y) * 0.5).round()]
			var fltRoom: float = 0.0
			var fltAlong: float = vc2Bridge.x - 10.0
			while fltAlong < vc2Bridge.y + 10.0:
				var vc3At: Vector3 = objRoad.at(fltAlong)
				var vc2Right: Vector2 = RoadSides._right(objRoad, fltAlong)
				var fltHalf: float = objRoad.half(fltAlong)
				for fltShare: float in [-1.05, -0.5, 0.0, 0.5, 1.05]:
					var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z) + vc2Right * fltShare * fltHalf
					var fltBelow: float = vc3At.y - resIsland.height(vc2At.x, vc2At.y)
					if fltAlong > 0.0 and fltAlong < objRoad.length() and fltBelow < 0.03:
						strBad.append("%s: the land shows through, %.2f m" % [strWhere, -fltBelow])
					if (fltAlong < vc2Bridge.x - 5.0 or fltAlong > vc2Bridge.y + 5.0) and fltBelow > 0.7:
						strBad.append("%s: no bank under it, %.1f m, %.0f m along" % [strWhere, fltBelow, fltAlong])
					fltRoom = maxf(fltRoom, fltBelow)
				if fltAlong > maxf(vc2Bridge.x, 3.0) and fltAlong < minf(vc2Bridge.y, objRoad.length() - 3.0):
					for fltSide: float in [-1.0, 1.0]:
						var vc3In: Vector3 = vc3At + Vector3(vc2Right.x, 0.0, vc2Right.y) * fltSide * (fltHalf + RoadSides.FLT_PARAPET - 0.7)
						var vc3Out: Vector3 = vc3At + Vector3(vc2Right.x, 0.0, vc2Right.y) * fltSide * (fltHalf + RoadSides.FLT_PARAPET - 0.1)
						var vc3Far: Vector3 = vc3At + Vector3(vc2Right.x, 0.0, vc2Right.y) * fltSide * (fltHalf + RoadSides.FLT_PARAPET + 2.0)
						var objSpot: RoadSides.Spot = RoadSides.Spot.new()
						objNet.objSides.find(vc3At, objSpot)
						if objSpot.intRoad != intRoad:
							var objThat: RoadLine = objNet.arrRoads[objSpot.intRoad]
							if minf(fltAlong, objRoad.length() - fltAlong) > 10.0 or not (objThat.intFrom in [objRoad.intFrom, objRoad.intTo] or objThat.intTo in [objRoad.intFrom, objRoad.intTo]): # (The next length of it may be, at its very end.)
								strBad.append("%s: %s is as near" % [strWhere, objThat.strName])
							break
						if absf(objSpot.fltAlong - fltAlong) > 10.0:
							strBad.append("%s: %.0f m along one is taken to be %.0f m along, above or below" % [strWhere, fltAlong, objSpot.fltAlong])
							break
						if objNet.objSides.hit(objSpot, vc3In, vc3Out, 0.0).dot(vc2Right * fltSide) > -0.9:
							strBad.append("%s: one rides off it, %.0f m along" % [strWhere, fltAlong])
						if objNet.objSides.hit(objSpot, vc3Far, vc3Far.lerp(vc3In, 0.8), -5.0).dot(vc2Right * fltSide) < 0.9:
							strBad.append("%s: one rides in under it, %.0f m along" % [strWhere, fltAlong])
				fltAlong += 3.0
			intOpen += 1 if fltRoom > 3.5 else 0
			for objOther: RoadLine in objNet.arrRoads:
				if objOther == objRoad or objOther.intFrom in [objRoad.intFrom, objRoad.intTo] or objOther.intTo in [objRoad.intFrom, objRoad.intTo]:
					continue
				for intPoint: int in objOther.vc3Points.size():
					var vc3There: Vector3 = objOther.vc3Points[intPoint]
					if vc3There.distance_squared_to(objRoad.at((vc2Bridge.x + vc2Bridge.y) * 0.5)) > pow((vc2Bridge.y - vc2Bridge.x) * 0.5 + 30.0, 2.0):
						continue
					var fltOn: float = vc2Bridge.x
					while fltOn < vc2Bridge.y:
						var vc3Here: Vector3 = objRoad.at(fltOn)
						if Vector2(vc3Here.x - vc3There.x, vc3Here.z - vc3There.z).length() < objRoad.half(fltOn) + objOther.half(float(intPoint) * objOther.fltStep) + 1.0:
							strBad.append("%s: %s is in the way" % [strWhere, objOther.strName])
							break
						fltOn += 4.0
	var dicSeen: Dictionary = {}
	for strOne: String in strBad:
		dicSeen[strOne] = true
	for strOne: String in dicSeen.keys().slice(0, 20):
		print("[junction_check]     %s" % strOne)
	print("[junction_check] %d bridges, %d with room to look through below" % [intBridges, intOpen])
	_expect(strBad.is_empty(), "bridges stand clear, on banks at both ends, and their walls hold")
