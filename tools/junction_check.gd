extends SceneTree
## Checks the junctions (RoadJunction): that every closed road has barriers right across it, that they and
## everything at the start stand clear of the route and of the tarmac, that kerbs and lines are where they
## should be, and that the bike finds the pavement there. Works on any seeds.
## godot --headless --path . -s tools/junction_check.gd [-- --seeds=1,7]

const STR_START: String = "res://game/roads/start_line.tscn"

var _intBad: int = 0


func _init() -> void:
	_run()


func _expect(bolGood: bool, strWhat: String) -> void:
	print("[junction_check]   %s %s" % ["ok  " if bolGood else "FAIL", strWhat])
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
		print("[junction_check] seed %d" % intSeed)
		var resIsland: IslandSettings = (load("res://game/island/island.tres") as IslandSettings).duplicate() as IslandSettings
		resIsland.seed = intSeed
		await resIsland.prepare()
		_check_shapes(resIsland.objRoads)
		for objRoute: RoadRoute in resIsland.objRoads.arrRoutes:
			_check_barriers(resIsland.objRoads, objRoute)
			_check_start(resIsland.objRoads, objRoute)
		_check_paint(resIsland.objRoads)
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
		bolWhole = bolWhole and not Geometry2D.triangulate_polygon(objJunction.outline(0.0)).is_empty()
		for intEnd: int in objJunction.arrEnds.size():
			intPainted += 1 if objJunction.is_painted(intEnd) else 0
			fltSlope = maxf(fltSlope, absf(objJunction.vc3Ways[intEnd].y - objJunction.vc3At.y))
			# The kerb between this road and the next is pavement just outside, tarmac just inside.
			var vc3In: Vector3 = objJunction.edge(intEnd, objJunction.next(intEnd), -0.1)[12]
			var vc3Out: Vector3 = objJunction.edge(intEnd, objJunction.next(intEnd), 0.1)[12]
			if objJunction.surface(vc3In.x, vc3In.z) != RoadJunction.Surface.TARMAC or objJunction.surface(vc3Out.x, vc3Out.z) != RoadJunction.Surface.PATH:
				print("[junction_check]     no kerb at %s, end %d of %d" % [objJunction.vc3At, intEnd, objJunction.arrEnds.size()])
			bolWhole = bolWhole and objJunction.surface(vc3In.x, vc3In.z) == RoadJunction.Surface.TARMAC and objJunction.surface(vc3Out.x, vc3Out.z) == RoadJunction.Surface.PATH
		for objRoute: RoadRoute in objNet.arrRoutes:
			for vc3Point: Vector3 in objRoute.vc3Points:
				if Vector2(vc3Point.x - objJunction.vc3At.x, vc3Point.z - objJunction.vc3At.z).length() < objJunction.fltTurn - 1.0:
					bolOnRoute = bolOnRoute and objJunction.surface(vc3Point.x, vc3Point.z) == RoadJunction.Surface.TARMAC
	_expect(bolWhole, "%d junctions are whole, with a kerb at every corner" % objNet.arrJunctions.size())
	_expect(bolOnRoute, "every route stays on their tarmac")
	_expect(fltSlope < 0.02, "all level (%.3f m)" % fltSlope)
	_expect(intPainted > 8, "%d corners with black and white kerbs" % intPainted)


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
				fltFar = maxf(fltFar, Vector2(vc3At.x - objJunction.vc3At.x, vc3At.z - objJunction.vc3At.z).length())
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
			for fltAcross: float in [-3.4, 0.0, 3.4]:
				var vc2Out: Vector2 = objJunction.way_out(intEnd)
				var vc2Far: Vector2 = Vector2(objJunction.vc3Ways[intEnd].x, objJunction.vc3Ways[intEnd].z) + vc2Out.orthogonal() * fltAcross
				var bolStopped: bool = false
				for vc3Line: PackedVector3Array in arrLines:
					for intPoint: int in vc3Line.size() - 1:
						bolStopped = bolStopped or Geometry2D.segment_intersects_segment(vc2Far, Vector2(vc3Bend.x, vc3Bend.z), Vector2(vc3Line[intPoint].x, vc3Line[intPoint].z), Vector2(vc3Line[intPoint + 1].x, vc3Line[intPoint + 1].z)) != null
				intOpen += 0 if bolStopped else 1
	_expect(intClosed > 0 and intOpen == 0, "%s: %d closed roads, all barred from kerb to kerb (%d gaps)" % [objRoute.strName, intClosed, intOpen])
	_expect(fltNear > RoadNet.FLT_HALF_WIDTH + 1.2 and fltFar < 26.0, "%s: barriers at least %.1f m from the route's middle, and at most %.0f m out" % [objRoute.strName, fltNear, fltFar])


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


func _check_paint(objNet: RoadNet) -> void:
	var intKinds: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var intSharp: int = 0
	var intSharpDouble: int = 0
	var intStart: int = Time.get_ticks_msec()
	for intRoad: int in objNet.arrRoads.size():
		var objRoad: RoadLine = objNet.arrRoads[intRoad]
		var bytMiddles: PackedByteArray = RoadPaint.middles(objRoad, RoadView.built_up(objNet, intRoad), true, true)
		for intPoint: int in range(20, bytMiddles.size() - 20):
			intKinds[bytMiddles[intPoint]] += 1
			if absf(RoadSides._bend(objRoad, float(intPoint) * objRoad.fltStep)) > 1.0 / 60.0:
				intSharp += 1
				intSharpDouble += 1 if bytMiddles[intPoint] == RoadPaint.Middle.DOUBLE else 0
	var fltAll: float = float(intKinds[0] + intKinds[1] + intKinds[2]) * 0.01
	_expect(float(intSharpDouble) > float(intSharp) * 0.95, "%d of %d sharp places have double white lines" % [intSharpDouble, intSharp])
	_expect(intKinds[2] < roundi(fltAll * 35.0) and intKinds[0] > roundi(fltAll * 30.0), "middle lines: %.0f%% dashes, %.0f%% longer dashes, %.0f%% double (%d ms)" % [intKinds[0] / fltAll, intKinds[1] / fltAll, intKinds[2] / fltAll, Time.get_ticks_msec() - intStart])
	var intMost: int = 0
	var bolGood: bool = true
	for objJunction: RoadJunction in objNet.arrJunctions:
		var arrMesh: Array = RoadPaint.new().build(objJunction)
		var vc3Points: PackedVector3Array = arrMesh[Mesh.ARRAY_VERTEX]
		intMost = maxi(intMost, vc3Points.size())
		for vc3Point: Vector3 in vc3Points:
			bolGood = bolGood and vc3Point.is_finite() and absf(vc3Point.y) < 0.1
	_expect(bolGood and intMost < 9000, "junction lines lie flat, at most %d corners" % intMost)
