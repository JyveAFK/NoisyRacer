extends SceneTree
## Checks what stands beside the roads: that every road is split into stretches from end to end, that
## nothing stands on the tarmac or near a junction, that every kind and part can be built, that the trees
## planted along the road leave room to ride; then rides
## the bike into hedges, up kerbs and at marker posts, and checks what happens.
## godot --headless --path . -s tools/side_check.gd [-- --list]
## --list prints the stretches along every route, in miles.

var _intBad: int = 0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[side_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
	if not bolGood:
		_intBad += 1


func _run() -> void:
	var nodMain: Main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	nodMain.bolShowTitle = false
	root.add_child(nodMain)
	while nodMain.get_net() == null or nodMain.get_net().arrRoutes.is_empty() or nodMain.nodTerrain.get_cell_count() == 0:
		await process_frame
	nodMain.nodTerrain.set_process(false)
	var objNet: RoadNet = nodMain.get_net()
	if OS.get_cmdline_user_args().has("--list"):
		for objRoute: RoadRoute in objNet.arrRoutes:
			_list(objNet, objRoute)
	_check_stretches(objNet)
	_check_shapes(objNet)
	_check_trees(nodMain)
	_check_bike(nodMain)
	print("[side_check] %s" % ("all passed" if _intBad == 0 else "%d FAILED" % _intBad))
	quit(1 if _intBad > 0 else 0)


func _list(objNet: RoadNet, objRoute: RoadRoute) -> void:
	print("[side_check] %s, in miles" % objRoute.strName)
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var intKind: int = -1
	var fltAlong: float = 0.0
	while fltAlong < objRoute.length():
		objNet.objSides.find(objRoute.at(fltAlong), objSpot)
		var intHere: int = objNet.objSides.kind_at(objSpot.intRoad, objSpot.fltAlong)
		if intHere != intKind:
			intKind = intHere
			print("[side_check]   %5.1f  %-14s (road %d, %.0f m along it)" % [fltAlong / ViewHud.FLT_MILE, RoadSides.ARR_KIND_NAMES[intKind], objSpot.intRoad, objSpot.fltAlong])
		fltAlong += 25.0


func _check_stretches(objNet: RoadNet) -> void:
	var bolWhole: bool = true
	var fltKinds: PackedFloat32Array = PackedFloat32Array()
	fltKinds.resize(RoadSides.ARR_KIND_NAMES.size())
	for intRoad: int in objNet.arrRoads.size():
		var fltEnd: float = 0.0
		for dicStretch: Dictionary in objNet.objSides.arrStretches[intRoad]:
			bolWhole = bolWhole and is_equal_approx(float(dicStretch.from), fltEnd) and float(dicStretch.to) > float(dicStretch.from)
			fltEnd = float(dicStretch.to)
			fltKinds[int(dicStretch.kind)] += float(dicStretch.to) - float(dicStretch.from)
		bolWhole = bolWhole and is_equal_approx(fltEnd, objNet.arrRoads[intRoad].length())
	_expect(bolWhole, "every road is split from end to end")
	var strKinds: PackedStringArray = PackedStringArray()
	var bolAll: bool = true
	for intKind: int in fltKinds.size():
		strKinds.append("%s %.1f" % [RoadSides.ARR_KIND_NAMES[intKind], fltKinds[intKind] / ViewHud.FLT_MILE])
		bolAll = bolAll and (fltKinds[intKind] > 0.0) == (intKind != RoadSides.Kind.TRACK) # (Only map files have racetracks.)
	_expect(bolAll, "every kind but racetracks is used, in miles: %s" % ", ".join(strKinds))
	var bolClear: bool = true
	var bolRoom: bool = true
	for objRun: RoadSides.Run in objNet.objSides.arrRuns:
		var objRoad: RoadLine = objNet.arrRoads[objRun.intRoad]
		var fltFirst: float = RoadNet.clear_of(objNet.arrNodes[objRoad.intFrom], objRoad, objRun.fltSide, RoadSides.FLT_JUNCTION)
		var fltLast: float = RoadNet.clear_of(objNet.arrNodes[objRoad.intTo], objRoad, objRun.fltSide, RoadSides.FLT_JUNCTION)
		if objRun.intPart == RoadSides.Part.PATH and RoadSides.is_built_up(objRun.intKind):
			fltFirst = objNet.turn_at(objRoad, true)
			fltLast = objNet.turn_at(objRoad, false)
		if objRun.intPart == RoadSides.Part.PIT: # Flat, like a path: only clear of the corners.
			fltFirst = objNet.turn_at(objRoad, true)
			fltLast = objNet.turn_at(objRoad, false)
		if objRun.fltFrom < fltFirst - 0.01 or objRun.fltTo > objRoad.length() - fltLast + 0.01:
			print("[side_check]     %s from %.0f to %.0f on %s, side %.0f" % [RoadSides.Part.keys()[objRun.intPart], objRun.fltFrom, objRun.fltTo, objRoad.strName, objRun.fltSide])
		bolClear = bolClear and objRun.fltFrom >= fltFirst - 0.01 and objRun.fltTo <= objRoad.length() - fltLast + 0.01
		bolRoom = bolRoom and objRun.fltOut >= (0.0 if objRun.intPart in [RoadSides.Part.PATH, RoadSides.Part.GRAVEL, RoadSides.Part.PIT] else 0.1)
	_expect(bolClear and bolRoom, "junctions and tarmac are clear")


func _check_shapes(objNet: RoadNet) -> void:
	var objSides: RoadSides = objNet.objSides
	var intMost: int = 0
	var intPieces: int = 0
	var bolGood: bool = true
	var dicParts: Dictionary = {}
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for intRoad: int in objNet.arrRoads.size():
		for intPiece: int in range(0, floori(objNet.arrRoads[intRoad].length() / RoadSideView.FLT_PIECE), 5):
			var arrRuns: Array[RoadSides.Run] = []
			for intRun: int in objSides.runs_in(intRoad, intPiece):
				arrRuns.append(objSides.arrRuns[intRun])
				dicParts[objSides.arrRuns[intRun].intPart] = true
			var objMesh: RoadSideMesh = RoadSideMesh.new()
			var arrMesh: Array = objMesh.build(objNet.arrRoads[intRoad], arrRuns, float(intPiece) * RoadSideView.FLT_PIECE, float(intPiece + 1) * RoadSideView.FLT_PIECE)
			if arrMesh.is_empty():
				continue
			intPieces += 1
			var vc3Points: PackedVector3Array = arrMesh[Mesh.ARRAY_VERTEX]
			@warning_ignore("integer_division") # Three corners to a triangle.
			intMost = maxi(intMost, vc3Points.size() / 3)
			for intPoint: int in range(0, vc3Points.size(), 97):
				var vc3At: Vector3 = vc3Points[intPoint] + objMesh.vc3Middle
				objSpot.intRoad = -1
				if not vc3At.is_finite() or not objSides.find(vc3At, objSpot):
					bolGood = false
					continue
				var objOn: RoadLine = objNet.arrRoads[objSpot.intRoad]
				# (The grass in the middle of a dual carriageway, with its kerbs, belongs there.)
				if absf(objSpot.fltAcross) < objOn.half(objSpot.fltAlong) - 1.1 and (objOn.fltApart.is_empty() or absf(objSpot.fltAcross) > objOn.apart(objSpot.fltAlong) + 0.3):
					bolGood = false # (Street lamps reach a metre over the road.)
	_expect(bolGood and intMost < 8000, "%d pieces built, none over the road, at most %d triangles each" % [intPieces, intMost])
	_expect(dicParts.size() == RoadSides.Part.size() - 4, "every part is used (%d), but for the walls of bridges and what a racetrack has: the island has none" % dicParts.size())


## Builds the trees of every third piece of road and looks where each one's leaves and trunk are.
func _check_trees(nodMain: Main) -> void:
	var objNet: RoadNet = nodMain.get_net()
	var resIsland: IslandSettings = nodMain.nodTerrain.settings as IslandSettings
	_expect(nodMain.nodTerrain.get_tree_kinds() == RoadSideTrees.Sort.size(), "the terrain has the kinds of tree that are planted")
	var arrShapes: Array[PackedVector3Array] = []
	for intTree: int in nodMain.nodTerrain.get_tree_kinds():
		arrShapes.append((nodMain.nodTerrain._tree_kinds[intTree].model as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var fltLowest: float = INF
	var fltNearest: float = INF
	var intTrees: int = 0
	var intOver: int = 0
	var fltTunnels: float = 0.0
	var bolSame: bool = true
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for intRoad: int in objNet.arrRoads.size():
		for intPiece: int in range(0, floori(objNet.arrRoads[intRoad].length() / RoadSideView.FLT_PIECE), 3):
			var fltFrom: float = float(intPiece) * RoadSideView.FLT_PIECE
			var objTrees: RoadSideTrees = RoadSideTrees.new()
			objTrees.plant(objNet, resIsland, intRoad, fltFrom, fltFrom + RoadSideView.FLT_PIECE)
			if objNet.objSides.kind_at(intRoad, fltFrom) == RoadSides.Kind.TUNNEL and objNet.objSides.kind_at(intRoad, fltFrom + RoadSideView.FLT_PIECE) == RoadSides.Kind.TUNNEL:
				fltTunnels += RoadSideView.FLT_PIECE
			for intTree: int in arrShapes.size():
				bolSame = bolSame and objTrees.arrPlaces[intTree].size() == objTrees.arrRanks[intTree].size()
				for trnTree: Transform3D in objTrees.arrPlaces[intTree]:
					if objNet.arrNodes.any(func(dicNode: Dictionary) -> bool: return RoadJunction.is_large(dicNode) and trnTree.origin.distance_to(dicNode.at) < RoadJunction.size_of(dicNode) - RoadJunction.FLT_IN_TO_WALL):
						continue # In the middle of a roundabout.
					intTrees += 1
					fltNearest = minf(fltNearest, objNet.objGround.distance(trnTree.origin.x, trnTree.origin.z))
					var bolOver: bool = false
					for intPoint: int in range(0, arrShapes[intTree].size(), 5):
						var vc3At: Vector3 = trnTree * arrShapes[intTree][intPoint]
						if objNet.objSides.find(vc3At, objSpot) and absf(objSpot.fltAcross) < RoadNet.FLT_HALF_WIDTH:
							fltLowest = minf(fltLowest, vc3At.y - objSpot.fltRoadHeight)
							bolOver = true
					intOver += 1 if bolOver else 0
	_expect(bolSame and intTrees > 1000, "%d trees planted in a third of the island's roads" % intTrees)
	_expect(fltNearest >= RoadSideTrees.FLT_CLEAR, "no trunk nearer than %.1f m to the middle of a road" % fltNearest)
	_expect(fltLowest >= RoadSideTrees.FLT_HEADROOM, "nothing hangs lower than %.1f m over the tarmac" % fltLowest)
	_expect(float(intOver) > fltTunnels / 20.0, "%d of them reach over the road, in %.1f miles of tunnel" % [intOver, fltTunnels / ViewHud.FLT_MILE])


## The middle of the longest run of this part, on roads the test lap uses.
func _longest(nodMain: Main, intPart: RoadSides.Part) -> RoadSides.Run:
	var objBest: RoadSides.Run = null
	for objRun: RoadSides.Run in nodMain.get_net().objSides.arrRuns:
		if objRun.intPart == intPart and nodMain.get_net().arrRoutes[0].uses(objRun.intRoad) and (objBest == null or objRun.fltTo - objRun.fltFrom > objBest.fltTo - objBest.fltFrom):
			objBest = objRun
	return objBest


## Sets the bike off from fltOut metres outside the tarmac's edge, turned fltTurnDeg towards the run's
## side, with nobody touching anything (or steering this much), for some seconds. Gives back what it noticed.
func _send(nodMain: Main, objRun: RoadSides.Run, fltAlong: float, fltOut: float, fltTurnDeg: float, fltSpeed: float, fltSeconds: float, fltSteer: float = 0.0) -> Dictionary:
	var nodBike: RoadBike = nodMain.nodBike
	var objNet: RoadNet = nodMain.get_net()
	var objRoad: RoadLine = objNet.arrRoads[objRun.intRoad]
	var vc3At: Vector3 = objRoad.at(fltAlong)
	var vc3Way: Vector3 = objRoad.at(fltAlong + 2.0) - vc3At
	vc3Way = Vector3(vc3Way.x, 0.0, vc3Way.z).normalized()
	var vc3Right: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x)
	nodMain.ride_bike(true)
	nodBike.set_process(false)
	nodBike.bolUseOverride = true
	nodBike.fltSteerOverride = fltSteer
	nodBike.fltThrottleOverride = 0.15
	nodBike.fltBrakeOverride = 0.0
	nodBike.start(objNet.arrRoutes[0], 0.0, fltSpeed)
	nodBike.set_process(false)
	nodBike.fltAlong = nodBike._search(vc3At)
	var vc2Origin: Vector2 = nodMain.nodTerrain.get_origin()
	var vc3Face: Vector3 = vc3Way.rotated(Vector3.UP, -deg_to_rad(fltTurnDeg) * objRun.fltSide)
	nodBike.place(Transform3D(Basis.looking_at(vc3Face), vc3At + vc3Right * objRun.fltSide * (RoadNet.FLT_HALF_WIDTH + fltOut) - Vector3(vc2Origin.x, 0.0, vc2Origin.y)), fltSpeed)
	var dicSeen: Dictionary = {"brushed": 0, "out": -INF, "crashed": "", "speed": 0.0, "jumps": 0}
	var cbBrush: Callable = func(_fltHit: float) -> void: dicSeen.brushed += 1
	var cbCrash: Callable = func(strWhy: String) -> void: dicSeen.crashed = strWhy
	nodBike.wall_brushed.connect(cbBrush)
	nodBike.crashed.connect(cbCrash)
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	for intStep: int in roundi(fltSeconds * 60.0):
		nodBike._process(1.0 / 60.0)
		if str(dicSeen.crashed) != "":
			break
		objNet.objSides.find(nodMain.nodTerrain.to_world(nodBike.global_position), objSpot)
		dicSeen.out = maxf(dicSeen.out, objSpot.fltAcross * objRun.fltSide - RoadNet.FLT_HALF_WIDTH)
	dicSeen.speed = nodBike.fltSpeed
	dicSeen.jumps = nodBike.intJumps
	nodBike.wall_brushed.disconnect(cbBrush)
	nodBike.crashed.disconnect(cbCrash)
	return dicSeen


func _check_bike(nodMain: Main) -> void:
	for intPart: RoadSides.Part in [RoadSides.Part.HEDGE, RoadSides.Part.WALL, RoadSides.Part.RAILING, RoadSides.Part.FENCE]:
		var objRun: RoadSides.Run = _longest_solid(nodMain, intPart)
		var strName: String = str(RoadSides.Part.keys()[intPart]).to_lower()
		var fltAt: float = _straight(nodMain, objRun)
		var dicSeen: Dictionary = _send(nodMain, objRun, fltAt, -1.5, 5.0, 40.0, 1.2)
		_expect(int(dicSeen.brushed) > 0 and str(dicSeen.crashed) == "" and float(dicSeen.out) < objRun.fltOut, "brushing the %s: slowed to %.0f mph, never through it (%.1f of %.1f m)" % [strName, float(dicSeen.speed) * ViewHud.FLT_MPH, float(dicSeen.out), objRun.fltOut])
		dicSeen = _send(nodMain, objRun, fltAt, -2.0, 35.0, 40.0, 1.5)
		_expect(str(dicSeen.crashed) == "hit a wall", "straight at the %s is a crash (%s)" % [strName, dicSeen.crashed])
	_check_banks(nodMain)
	var objPath: RoadSides.Run = _longest(nodMain, RoadSides.Part.PATH)
	var dicPath: Dictionary = _send(nodMain, objPath, _straight(nodMain, objPath), -1.0, 3.0, 30.0, 0.9)
	_expect(str(dicPath.crashed) == "" and float(dicPath.out) > 0.2 and int(dicPath.jumps) == 0, "up a kerb onto the path (%.1f m) without a crash or a jump counted" % float(dicPath.out))
	var objPosts: RoadSides.Run = _longest(nodMain, RoadSides.Part.POSTS)
	var fltBefore: float = RoadSides.post_place(ceili(_straight(nodMain, objPosts) / RoadSides.FLT_POST_EVERY)) - 3.0
	var fltLine: float = objPosts.fltOut + objPosts.fltWide * 0.5
	var dicPost: Dictionary = _send(nodMain, objPosts, fltBefore, fltLine - 0.3, 0.0, 30.0, 0.2)
	_expect(str(dicPost.crashed) == "" and float(dicPost.speed) < 30.0 * 0.96 and nodMain.nodSides._dicDown.size() == 1, "clipping one post costs a little speed: 67 to %.0f mph" % (float(dicPost.speed) * ViewHud.FLT_MPH))
	dicPost = _send(nodMain, objPosts, fltBefore, fltLine - 0.3, 0.0, 30.0, 0.8)
	_expect(str(dicPost.crashed) == "hit two posts", "two within a second is a crash (%s)" % dicPost.crashed)
	dicPost = _send(nodMain, objPosts, fltBefore, fltLine, 0.0, 30.0, 0.2)
	_expect(str(dicPost.crashed) == "hit a post", "one square on is a crash (%s)" % dicPost.crashed)
	dicPost = _send(nodMain, objPosts, fltBefore, -0.6, 0.0, 30.0, 0.8)
	_expect(str(dicPost.crashed) == "" and nodMain.nodSides._dicDown.is_empty(), "riding past them does nothing, and they stand again after a new start")


## Banks are ridden: steered into, leaned into and on the way round corners, and only a hard hit throws
## the rider off.
func _check_banks(nodMain: Main) -> void:
	var objRun: RoadSides.Run = _longest_solid(nodMain, RoadSides.Part.BANK)
	var fltAt: float = _straight(nodMain, objRun)
	var fltTop: float = objRun.fltOut + objRun.fltWide * RoadSides.FLT_CLIMB + 0.1
	for arrTry: Array in [[5.0, 40.0], [20.0, 40.0], [30.0, 27.0], [60.0, 10.0], [90.0, 6.0]]:
		var dicSeen: Dictionary = _send(nodMain, objRun, fltAt, -1.5, float(arrTry[0]), float(arrTry[1]), 1.5)
		_expect(str(dicSeen.crashed) == "" and float(dicSeen.out) > objRun.fltOut and float(dicSeen.out) < fltTop and int(dicSeen.jumps) == 0, "up the bank at %.0f degrees and %.0f mph: ridden, %.1f of %.1f m, %.0f mph after" % [
			float(arrTry[0]), float(arrTry[1]) * ViewHud.FLT_MPH, float(dicSeen.out), fltTop, float(dicSeen.speed) * ViewHud.FLT_MPH])
	var dicHard: Dictionary = _send(nodMain, objRun, fltAt, -2.0, 35.0, 40.0, 1.5)
	_expect(str(dicHard.crashed) == "hit a bank", "35 degrees at 89 mph is a crash (%s)" % dicHard.crashed)
	for fltSteer: float in [1.0, 0.5]: # Held over into it, at any speed.
		for fltSpeed: float in [15.0, 30.0, 45.0, 60.0]:
			var dicSeen: Dictionary = _send(nodMain, objRun, fltAt, -1.0, 1.0, fltSpeed, 2.0, objRun.fltSide * fltSteer)
			_expect(str(dicSeen.crashed) == "" and float(dicSeen.out) < fltTop and float(dicSeen.speed) < fltSpeed, "leaning into the bank (%.0f%%) for 2 s: %.0f to %.0f mph" % [fltSteer * 100.0, fltSpeed * ViewHud.FLT_MPH, float(dicSeen.speed) * ViewHud.FLT_MPH])


func _longest_solid(nodMain: Main, intPart: RoadSides.Part) -> RoadSides.Run:
	var objBest: RoadSides.Run = null
	for objRun: RoadSides.Run in nodMain.get_net().objSides.arrRuns:
		if objRun.bolSolid and objRun.intPart == intPart and objRun.fltOut < 1.62 and nodMain.get_net().arrRoutes[0].uses(objRun.intRoad) and (objBest == null or objRun.fltTo - objRun.fltFrom > objBest.fltTo - objBest.fltFrom):
			objBest = objRun
	return objBest


## A straight and level bit of road in this run.
func _straight(nodMain: Main, objRun: RoadSides.Run) -> float:
	var objRoad: RoadLine = nodMain.get_net().arrRoads[objRun.intRoad]
	var fltBest: float = objRun.fltFrom + 10.0
	var fltLeast: float = INF
	var fltAlong: float = objRun.fltFrom + 10.0
	while fltAlong < objRun.fltTo - 70.0:
		var fltBent: float = 0.0
		for intLook: int in 7:
			fltBent = maxf(fltBent, absf(RoadSides._bend(objRoad, fltAlong + float(intLook) * 10.0)))
		if fltBent < fltLeast:
			fltLeast = fltBent
			fltBest = fltAlong
		fltAlong += 10.0
	return fltBest
