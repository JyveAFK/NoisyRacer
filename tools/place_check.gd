extends SceneTree
## Checks what is built along the roads (RoadPlaces): that houses stand clear of the roads, dry and not in
## each other, that nothing hangs low over the tarmac, that houses and signs are solid and the road is not,
## that towns and villages have their signs and their pub, church and so on, and that corners have names. Works on any
## seeds.
## godot --headless --path . -s tools/place_check.gd [-- --seeds=1,7 --list]
## --list prints the named corners along every route, in miles, and where every pub, church and so on stands.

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
		var resIsland: IslandSettings = IslandBuilder.settings_for(intSeed)
		await resIsland.prepare()
		_check_houses(resIsland)
		_check_shapes(resIsland.objRoads)
		_check_solid(resIsland.objRoads)
		_check_signs(resIsland.objRoads)
		_check_specials(resIsland)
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


## The pubs, churches, petrol stations and so on of the towns and villages (TownPlaces).
func _check_specials(resIsland: IslandSettings) -> void:
	var intWanted: int = 0
	for dicNode: Dictionary in resIsland.objRoads.arrNodes:
		if not dicNode.has("trunk") and not dicNode.has("end"):
			intWanted += TownPlaces.has_kinds(str(dicNode.name)).size()
	var intFound: int = 0
	var intPetrol: int = 0
	var intRoofs: int = 0
	var intFood: int = 0
	var intParks: int = 0
	var intOver: int = 0
	var dicNames: Dictionary[String, bool] = {}
	var bolNames: bool = true
	for objHouse: RoadPlaces.House in resIsland.objRoads.objPlaces.arrHouses:
		if objHouse.intKind == RealHouses.Kind.CANOPY:
			intRoofs += 1
			continue
		if objHouse.intKind == RealHouses.Kind.CARPARK:
			intParks += 1
			continue
		if not objHouse.bolMain:
			continue
		intFound += 1
		intPetrol += 1 if objHouse.intKind == RealHouses.Kind.PETROL else 0
		intFood += 1 if objHouse.intKind == RealHouses.Kind.FASTFOOD else 0
		if not objHouse.strName.is_empty():
			bolNames = bolNames and not dicNames.has(objHouse.strName)
			dicNames[objHouse.strName] = true
		var vc3At: Vector3 = objHouse.trnAt.origin
		if "--list" in OS.get_cmdline_user_args():
			print("[place_check]     %s %s at %.0f, %.0f, front to %.0f degrees" % [RealHouses.Kind.keys()[objHouse.intKind], objHouse.strName, vc3At.x, vc3At.z, rad_to_deg(objHouse.trnAt.basis.get_euler().y)])
		for objOther: RoadPlaces.House in resIsland.objRoads.objPlaces.arrHouses:
			if objOther != objHouse and objOther.trnAt.origin.distance_to(vc3At) < 60.0:
				if _overlap(objHouse, objOther):
					intOver += 1
					print("[place_check]     %s at %.0f, %.0f stands in %s of %v" % [RealHouses.Kind.keys()[objHouse.intKind], vc3At.x, vc3At.z, RealHouses.Kind.keys()[objOther.intKind], objOther.vc3Size])
	print("[place_check]     %d of %d wanted found room" % [intFound, intWanted])
	_expect(intFound >= ceili(float(intWanted) * 0.8), "%d pubs, churches and so on" % intFound)
	_expect(intPetrol > 0 and intPetrol == intRoofs, "%d petrol stations, each with a roof over its pumps" % intPetrol)
	_expect(intFood > 0 and intFood == intParks, "%d fast food places, each with its car park" % intFood)
	_expect(bolNames, "no two have the same name")
	_expect(intOver == 0, "none stands in another house (%d do)" % intOver)


## Whether two houses stand in each other (seen from above).
func _overlap(objA: RoadPlaces.House, objB: RoadPlaces.House) -> bool:
	return not Geometry2D.intersect_polygons(_outline(objA), _outline(objB)).is_empty()


func _outline(objHouse: RoadPlaces.House) -> PackedVector2Array:
	var vc2Points: PackedVector2Array = PackedVector2Array()
	for vc2Corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var vc3At: Vector3 = objHouse.trnAt * Vector3(objHouse.vc3Size.x * vc2Corner.x, 0.0, objHouse.vc3Size.z * vc2Corner.y)
		vc2Points.append(Vector2(vc3At.x, vc3At.z))
	return vc2Points


func _check_shapes(objNet: RoadNet) -> void:
	var intMost: int = 0
	var fltHead: float = INF
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	var bolGood: bool = true
	for intRoad: int in objNet.arrRoads.size():
		for intPiece: int in range(0, floori(objNet.arrRoads[intRoad].length() / RoadSideView.FLT_PIECE), 3):
			var objMesh: RoadPlaceMesh = RoadCivicMesh.new()
			var fltBeside: float = 0.3
			for intPlace: int in objNet.objPlaces.places_in(intRoad, intPiece):
				if objNet.objPlaces.arrPlaces[intPlace].intSort == RoadPlaces.Sort.STOP: # Right behind the kerb.
					fltBeside = -0.1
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
				if not objNet.objSides.find(vc3At, objSpot):
					continue
				var objOn: RoadLine = objNet.arrRoads[objSpot.intRoad]
				# (Not the grass in the middle of a dual carriageway.)
				if absf(objSpot.fltAcross) < objOn.half(objSpot.fltAlong) + fltBeside and (objOn.fltApart.is_empty() or absf(objSpot.fltAcross) > objOn.apart(objSpot.fltAlong) + 0.3):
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


## Wires go straight from one pole to another that is there.
func _check_wires(objNet: RoadNet) -> void:
	var dicPoles: Dictionary[Vector2i, bool] = {}
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort == RoadPlaces.Sort.POLE:
			dicPoles[Vector2i(objPlace.intRoad, roundi(objPlace.fltAlong))] = true
	var intWires: int = 0
	var intLoose: int = 0
	var intHouse: int = 0
	var dicNear: Dictionary[Vector2i, Array] = objNet.objPlaces.houses_by_square()
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort != RoadPlaces.Sort.POLE or objPlace.intPoints == 0:
			continue
		intWires += 1
		if not dicPoles.has(Vector2i(objPlace.intRoad, roundi(objPlace.fltAlong + RoadPlaces.FLT_POLES))):
			intLoose += 1
		if objNet.objPlaces.wires_hit(objPlace, dicNear):
			intHouse += 1
	_expect(intWires > 100 and intLoose == 0 and intHouse == 0, "wires from %d of %d poles, all to another pole (%d not) and past the houses (%d not)" % [intWires, dicPoles.size(), intLoose, intHouse])


func _check_signs(objNet: RoadNet) -> void:
	var intSorts: PackedInt32Array = PackedInt32Array()
	intSorts.resize(RoadPlaces.Sort.size())
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		intSorts[objPlace.intSort] += 1
	_expect(intSorts[RoadPlaces.Sort.LIMIT] > 5 and intSorts[RoadPlaces.Sort.LIMIT] == intSorts[RoadPlaces.Sort.LIMIT_END], "%d speed limits begin and as many end" % intSorts[RoadPlaces.Sort.LIMIT])
	_expect(intSorts[RoadPlaces.Sort.ARROWS] > 0 and intSorts[RoadPlaces.Sort.POLE] > 100 and intSorts[RoadPlaces.Sort.BUNTING] > 3 and intSorts[RoadPlaces.Sort.BUNTING] < 60, "%d arrow boards, %d telegraph poles, %d lines of bunting" % [intSorts[RoadPlaces.Sort.ARROWS], intSorts[RoadPlaces.Sort.POLE], intSorts[RoadPlaces.Sort.BUNTING]])
	_check_wires(objNet)
	# On the left of its buses, so on both sides of the road; the towns' have shelters.
	var bolLeft: bool = true
	for objPlace: RoadPlaces.Place in objNet.objPlaces.arrPlaces:
		if objPlace.intSort in [RoadPlaces.Sort.STOP, RoadPlaces.Sort.SHELTER]:
			bolLeft = bolLeft and objPlace.fltSide == -float(objPlace.intFacing) and RoadSides.is_built_up(objNet.objSides.kind_at(objPlace.intRoad, objPlace.fltAlong))
	var intTowns: int = 0
	var intVillages: int = 0
	for dicNode: Dictionary in objNet.arrNodes:
		if not dicNode.has("trunk") and (not dicNode.has("end") or RoadSides.is_place(dicNode)):
			intTowns += 1 if str(dicNode.name).contains("town") or str(dicNode.name).contains("port") else 0
			intVillages += 1 if str(dicNode.name).contains("village") else 0
	_expect(bolLeft and intTowns > 0 and intSorts[RoadPlaces.Sort.STOP] == (intTowns + intVillages) * 2 and intSorts[RoadPlaces.Sort.SHELTER] == intTowns * 2, "%d bus stops, a pair in each of %d towns and villages, %d with a shelter" % [intSorts[RoadPlaces.Sort.STOP], intTowns + intVillages, intSorts[RoadPlaces.Sort.SHELTER]])
	var dicNames: Dictionary = {}
	for dicCorner: Dictionary in objNet.objPlaces.arrCorners:
		dicNames[dicCorner.name] = true
	_expect(dicNames.size() == objNet.objPlaces.arrCorners.size() and dicNames.size() > 10, "%d named corners, all different" % dicNames.size())
	for objRoute: RoadRoute in objNet.every_route():
		var arrCorners: Array[Dictionary] = objNet.objPlaces.corners_on(objRoute)
		_expect(arrCorners.size() >= (1 if objRoute.strName.begins_with("Island lap") else 3), # (That is half bridge.)
				 "%s: %d named corners" % [objRoute.strName, arrCorners.size()])
		if OS.get_cmdline_user_args().has("--list"):
			for dicCorner: Dictionary in arrCorners:
				print("[place_check]     %5.1f  %s" % [float(dicCorner.at) / ViewHud.FLT_MILE, dicCorner.name])
