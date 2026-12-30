class_name RoadNet
extends RefCounted
## Every public road on the island, the junctions they meet at, and the routes raced on them.
## Planned once by RoadPlanner, then saved in user://maps beside the island and loaded from there.
##
## Drop it in: IslandSettings.prepare() makes it; read it as IslandSettings.objRoads.
## The saved file holds a mark, a key (the island's and INT_VERSION), a checksum and the roads,
## compressed. With any other key, or if it is damaged, it is ignored and written again.

## Raise this when RoadPlanner gives different roads for the same island.
const INT_VERSION: int = 3
## Raise this instead when RoadFaults finds other faults: the roads of good seeds stay as they are, so lap times and ghosts do too.
const INT_FAULTS_VERSION: int = 1
const INT_MARK: int = 0x4E525231 # "NRR1"
## Tarmac: metres from the middle to the edge.
const FLT_HALF_WIDTH: float = 3.75

# Rough racing limits, for lap times and the ride-along camera.
const FLT_TOP_SPEED: float = 82.0       # m/s, about 183 mph
const FLT_CORNERING: float = 12.0       # m/s2 sideways
const FLT_BRAKING: float = 9.5
const FLT_ACCELERATION: float = 7.5     # from rest, fading towards the top speed

## The routes: name, then road numbers in the order ridden (as listed in RoadPlanner.plan()),
## with a minus sign and one more (-1 is road 0) for a road ridden backwards. A road of
## RoadPlanner.ARR_LINKS goes by its name. Part of a road is [road, from, to], with the names of two
## places on it: towns and villages, or the ends of links ("Hollow lane A"). New routes go last: the
## player's choice is kept as a number. On an island without room for a link, its route is the first one.
const ARR_ROUTES: Array[Array] = [
	["Test lap", 6, 7, 1],
	["Full course", 0, 1, 2, 3, 4, 5],
	["Full course and southern hills", 0, 1, 2, 3, 4, -11, -10],
	["Northern plain lap", 2, 3, 11],
	["Warm-up lap", 7, [0, "Mountain junction", "Hollow lane A"], "Hollow lane", [8, "Hollow lane B", "Coast village"]],
	["Barley lane lap", 2, [3, "Plain village", "Barley lane A"], "Barley lane", [11, "Barley lane B", "Bay town"]],
	["South valley lap", [9, "South town", "Cross valley road A"], "Cross valley road", [5, "Cross valley road B", "South town"]],
	["West hills lap", "West hills road", [5, "West hills road B", "West town"], [4, "West town", "West hills road A"]],
]

## {"name": String, "at": Vector3}, world positions.
var arrNodes: Array[Dictionary] = []
var arrRoads: Array[RoadLine] = []
var objPace: RoadRoute.Pace = RoadRoute.Pace.new() # whose racing speeds new routes get
var arrRoutes: Array[RoadRoute] = []
var objGround: RoadGround = RoadGround.new()
var objSides: RoadSides = RoadSides.new()
var objPlaces: RoadPlaces = RoadPlaces.new()
## The shape of every junction, one for each of arrNodes.
var arrJunctions: Array[RoadJunction] = []
## The railway of a real place, or null.
var objRails: RailNet = null
var bolWasSaved: bool = false
## These are all the streets of a real place, for free riding: far more roads, and no routes. What stands on them
## and the tarmac itself are then built near the player only (StreetView).
var bolStreets: bool = false
var _arrStarts: Array[Dictionary] = []
## The routes as they were planned, where they are not ARR_ROUTES.
var _arrPlans: Array[Array] = []
## For every node, the ends of roads there: a road's number * 2, + 1 where it begins. See roads_at().
var _arrAt: Array[PackedInt32Array] = []
var _vc2iIndexed: Vector2i = Vector2i.ZERO
## The junction of every node, or null.
var _arrOfNode: Array[RoadJunction] = []
## Square of FLT_NEAR metres (no junction reaches further) -> the junctions that could be near a place there.
var _dicNear: Dictionary = {}
## For every road 1 if it is shut on a free ride too (is_shut()), or empty if none is.
var _bytShut: PackedByteArray = PackedByteArray()
const FLT_NEAR: float = 64.0
## Points of a route over which its line moves aside for an island, before it and after (RoadRoute.FLT_STEP apart).
const INT_EASE: int = 40


## Is this place (in the world) in a tunnel, under its roof?
func is_covered(vc3At: Vector3) -> bool:
	for objRoad: RoadLine in arrRoads:
		for vc2Tunnel: Vector2 in objRoad.vc2Tunnels:
			var fltReach: float = maxf(objRoad.half(vc2Tunnel.x) + 1.2, 6.0)
			for intPoint: int in range(floori(vc2Tunnel.x / objRoad.fltStep), ceili(vc2Tunnel.y / objRoad.fltStep) + 1):
				var vc3Point: Vector3 = objRoad.vc3Points[mini(intPoint, objRoad.vc3Points.size() - 1)]
				if absf(vc3At.x - vc3Point.x) < fltReach and absf(vc3At.z - vc3Point.z) < fltReach and vc3At.y < vc3Point.y + TunnelMesh.FLT_HIGH:
					return true
	return false


static func path_for(intSeed: int) -> String:
	return IslandMap.STR_FOLDER.path_join("roads_%d.map" % intSeed)


## Loads or plans the roads. The island must have its map and its view already. objPlanner is for the
## roads of a real place, which are never saved.
func fetch(resIsland: IslandSettings, bolSave: bool, objPlanner: RoadPlanner = null) -> void:
	CityLook.use(resIsland)
	var intStart: int = Time.get_ticks_msec()
	await sketch(resIsland, bolSave, objPlanner)
	RoadWidths.widen(arrRoads, arrNodes)
	if bolStreets: # On a thread: with thousands of streets it takes seconds, and the loading screen would stand still.
		await _wait_for(WorkerThreadPool.add_task(_lay_out.bind(resIsland), false, "Streets"))
	else:
		_lay_out(resIsland)
	if resIsland.real_houses() != null:
		await resIsland.real_houses().clear_roads(objGround)
	if CityLook.bolOn:
		for dicNode: Dictionary in arrNodes:
			if bool(dicNode.get("scramble", false)):
				CityLook.vc2Scramble = Vector2((dicNode.at as Vector3).x, (dicNode.at as Vector3).z)
				objPlaces.dicDistricts[CityLook.DIC_PLACES["Shibuya"]] = CityLook.vc2Scramble
		for objRoute: RoadRoute in arrRoutes:
			for strPlace: String in CityLook.DIC_PLACES:
				if objRoute.strName.contains(strPlace) and not objPlaces.dicDistricts.has(CityLook.DIC_PLACES[strPlace]):
					var vc3Middle: Vector3 = objRoute.at(objRoute.length() * (0.5 if objRoute.strName.begins_with(strPlace) else 0.75))
					objPlaces.dicDistricts[CityLook.DIC_PLACES[strPlace]] = Vector2(vc3Middle.x, vc3Middle.z)
	if CityLook.bolBritish:
		CityLook.mark_shops(arrRoads)
	objPlaces.vc2Starts = PackedVector2Array(starts().map(func(dicStart: Dictionary) -> Vector2: return dicStart.at))
	if bolStreets:
		await _wait_for(WorkerThreadPool.add_task(objPlaces.setup.bind(resIsland, arrRoads, arrNodes, objSides, objGround), false, "Beside the streets"))
	else:
		objPlaces.setup(resIsland, arrRoads, arrNodes, objSides, objGround)
	objPlaces.warn_of_roundabouts(self)
	if objRails != null:
		objPlaces.add_crossings(objRails)
	objSides.objPlaces = objPlaces
	for objRoute: RoadRoute in arrRoutes:
		if objRoute.objBack != null and can_follow(objRoute) and not can_follow(objRoute.objBack):
			print("[RoadNet] %s can't be ridden backwards: it would turn across a dual carriageway" % objRoute.strName)
			objRoute.objBack = null
	for objRoute: RoadRoute in every_route():
		_make_room(objRoute, arrJunctions)
	_shut_stubs()
	print("[RoadNet] %s %d roads in %d ms" % ["loaded" if bolWasSaved else "planned", arrRoads.size(), Time.get_ticks_msec() - intStart])


## Only the roads and routes themselves, without anything on or beside them: all that IslandBuilder needs, and the first half of
## fetch(). Saves them too.
func sketch(resIsland: IslandSettings, bolSave: bool, objPlanner: RoadPlanner = null) -> void:
	var bolIsland: bool = objPlanner == null
	if not bolIsland:
		bolSave = false
	var intKey: int = hash([resIsland.map_key(), INT_VERSION, INT_FAULTS_VERSION, RoadLine.FLT_STEP])
	var strPath: String = path_for(resIsland.seed)
	bolWasSaved = bolSave and _load(strPath, intKey)
	if not bolWasSaved:
		var arrDone: Array[RoadPlanner] = [objPlanner]
		var cbPlan: Callable = (func() -> void: arrDone[0] = RoadPlanner.plan_well(resIsland)) if bolIsland else objPlanner.plan.bind(resIsland)
		var intTask: int = WorkerThreadPool.add_task(cbPlan, false, "Roads")
		var ndeTree: SceneTree = Engine.get_main_loop() as SceneTree
		while not WorkerThreadPool.is_task_completed(intTask):
			await ndeTree.process_frame
		WorkerThreadPool.wait_for_task_completion(intTask)
		objPlanner = arrDone[0]
		arrNodes = objPlanner.arrNodes
		arrRoads = objPlanner.arrRoads
		bolStreets = objPlanner.bolStreets
		_arrStarts = objPlanner.arrStarts
		_arrPlans = objPlanner.arrRoutes
		if bolSave:
			_save(strPath, intKey)
	elif bolIsland:
		objPlanner = resIsland.new_planner() # (Only for what it says of every island.)
	if bolIsland:
		IslandRoads.add(resIsland, arrRoads, arrNodes) # (After saving: it is no part of the saved file.)
		resIsland.roads_ready(arrRoads)
	if not bolStreets:
		TrackSides.bank(arrRoads, objPlanner.vc2Banked)
		_make_routes(ARR_ROUTES if _arrPlans.is_empty() else _arrPlans, objPlanner.dicStarts, objPlanner.dicPits)


func _wait_for(intTask: int) -> void:
	var ndeTree: SceneTree = Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(intTask):
		await ndeTree.process_frame
	WorkerThreadPool.wait_for_task_completion(intTask)


## What follows from the roads: what is beside them, the ground under them and their junctions.
func _lay_out(resIsland: IslandSettings) -> void:
	if not resIsland.real_rails().is_empty():
		objRails = RailNet.new()
		objRails.setup(resIsland.real_rails())
		objRails.cross(arrRoads)
	objSides.setup(resIsland, arrRoads, arrNodes, every_route())
	objGround.setup(arrRoads, arrNodes)
	arrJunctions.clear()
	_dicNear.clear()
	_arrOfNode.clear()
	_arrOfNode.resize(arrNodes.size())
	var intOnward: PackedInt32Array = PackedInt32Array() # At which ends of a road its grass goes on into the junction: 1, 2 or both.
	intOnward.resize(arrRoads.size())
	var intPast: PackedInt32Array = intOnward.duplicate() # And at which it goes on past the junction, in the same way.
	for intNode: int in arrNodes.size():
		if arrNodes[intNode].has("end"): # A lane that ends by itself.
			continue
		var objJunction: RoadJunction = RoadJunction.new()
		objJunction.setup(self, intNode)
		arrJunctions.append(objJunction)
		_arrOfNode[intNode] = objJunction
		for intEnd: int in objJunction.arrEnds.size():
			var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
			arrRoads[int(dicEnd.road)].set_mouth(bool(dicEnd.start), objJunction.fltTurn, objJunction.way_out(intEnd))
			if not objJunction.arrReserves.is_empty() and objJunction.fltReserves[intEnd] > 0.0:
				intOnward[int(dicEnd.road)] += 1 if bool(dicEnd.start) else 2
				if objJunction.goes_on():
					intPast[int(dicEnd.road)] += 1 if bool(dicEnd.start) else 2
		var vc2iSquare: Vector2i = _near_square(objJunction.vc3At.x, objJunction.vc3At.z)
		for intSquare: int in 9:
			@warning_ignore("integer_division") # A row of three: rounding down is meant.
			var vc2iHere: Vector2i = vc2iSquare + Vector2i(intSquare % 3 - 1, intSquare / 3 - 1)
			if not _dicNear.has(vc2iHere):
				_dicNear[vc2iHere] = []
			(_dicNear[vc2iHere] as Array).append(objJunction)
	for intRoad: int in arrRoads.size():
		if not arrRoads[intRoad].fltApart.is_empty():
			RoadWidths.lay_reserves(arrRoads[intRoad], (intOnward[intRoad] & 1) != 0, (intOnward[intRoad] & 2) != 0, (intPast[intRoad] & 1) != 0, (intPast[intRoad] & 2) != 0)


## Is this place on a dual carriageway?
func is_dual_at(vc3At: Vector3) -> bool:
	var objSpot: RoadSides.Spot = RoadSides.Spot.new()
	objSides.find(vc3At, objSpot)
	return objSpot.intRoad >= 0 and arrRoads[objSpot.intRoad].reserve(objSpot.fltAlong) > 0.0


## Which roads meet at a junction: {"road": number, "start": true if it begins there}. Safe on any thread once
## the roads are there.
func roads_at(intNode: int) -> Array[Dictionary]:
	if _vc2iIndexed != Vector2i(arrRoads.size(), arrNodes.size()):
		_index()
	var arrOut: Array[Dictionary] = []
	for intEnd: int in _arrAt[intNode]:
		arrOut.append({"road": intEnd >> 1, "start": (intEnd & 1) == 1})
	return arrOut


func _index() -> void:
	_arrAt.clear()
	_arrAt.resize(arrNodes.size())
	for intRoad: int in arrRoads.size():
		_arrAt[arrRoads[intRoad].intFrom].append(intRoad * 2 + 1)
		_arrAt[arrRoads[intRoad].intTo].append(intRoad * 2)
	_vc2iIndexed = Vector2i(arrRoads.size(), arrNodes.size())


## The junction at this node, or null where a lane just ends.
func junction_of(intNode: int) -> RoadJunction:
	return _arrOfNode[intNode]


## Where a free ride may start: {"name", "at": Vector2, "way": Vector2, which way to set off}. The start lines of the
## routes, or if there are none a long road near the middle.
func starts() -> Array[Dictionary]:
	if not _arrStarts.is_empty():
		return _arrStarts
	var arrOut: Array[Dictionary] = []
	for objRoute: RoadRoute in arrRoutes:
		var vc3At: Vector3 = objRoute.at(0.0)
		var vc3Way: Vector3 = objRoute.at(3.0) - vc3At
		arrOut.append({"name": objRoute.strName, "at": Vector2(vc3At.x, vc3At.z), "way": Vector2(vc3Way.x, vc3Way.z).normalized()})
	if arrOut.is_empty() and not arrRoads.is_empty():
		var fltBest: float = INF
		for objRoad: RoadLine in arrRoads:
			var fltMiddle: float = objRoad.length() * 0.5
			var vc3At: Vector3 = objRoad.at(fltMiddle)
			var fltFar: float = Vector2(vc3At.x, vc3At.z).length() + (0.0 if fltMiddle > 100.0 and not objRoad.bolLane else 1.0e6)
			if fltFar < fltBest:
				fltBest = fltFar
				var vc3Way: Vector3 = objRoad.at(fltMiddle + 3.0) - vc3At
				arrOut = [{"name": objRoad.strName, "at": Vector2(vc3At.x, vc3At.z), "way": Vector2(vc3Way.x, vc3Way.z).normalized()}]
	return arrOut


## A spot this far (m) out of a junction along one of the roads from roads_at().
func out_of(dicEnd: Dictionary, fltOut: float) -> Vector3:
	var objRoad: RoadLine = arrRoads[int(dicEnd.road)]
	return objRoad.at(fltOut if bool(dicEnd.start) else objRoad.length() - fltOut)


## The junction whose tarmac or pavement could be here, or null.
func junction_near(fltX: float, fltZ: float) -> RoadJunction:
	var objNearest: RoadJunction = null
	var fltNearest: float = INF
	for objJunction: RoadJunction in _dicNear.get(_near_square(fltX, fltZ), []):
		var fltFar: float = Vector2(objJunction.vc3At.x - fltX, objJunction.vc3At.z - fltZ).length()
		if fltFar < maxf(objJunction.fltTurn + 4.0, 30.0) and fltFar < fltNearest:
			fltNearest = fltFar
			objNearest = objJunction
	return objNearest


static func _near_square(fltX: float, fltZ: float) -> Vector2i:
	return Vector2i(floori(fltX / FLT_NEAR), floori(fltZ / FLT_NEAR))


## How far from a junction the corners begin and its roads' own strips stop (m); 0 where a lane just ends.
static func turn_of(dicNode: Dictionary) -> float:
	return 0.0 if dicNode.has("end") else float(dicNode.get("turn", RoadRoute.FLT_TURN))


## The same for one end of a road.
func turn_at(objRoad: RoadLine, bolStart: bool) -> float:
	return turn_of(arrNodes[objRoad.intFrom if bolStart else objRoad.intTo])


## How far from one end of a road things may stand on one side of it (m): FLT_GOES_ON where the road runs
## straight past a turning on its other side, a little past the corners at a turning, and fltPlain at the
## junctions of whole roads.
const FLT_GOES_ON: float = -20.0
static func clear_of(dicNode: Dictionary, objRoad: RoadLine, fltSide: float, fltPlain: float) -> float:
	if dicNode.has("end"):
		return 0.0
	if dicNode.has("street"): # No race ever starts there, and there is no room to spare.
		return turn_of(dicNode) + 4.0
	if not dicNode.has("trunk"):
		return maxf(fltPlain, turn_of(dicNode) + 8.0)
	if int(dicNode.trunk) != objRoad.intWhole and float(dicNode.turn) >= RoadRoute.FLT_TURN: # A race may start there.
		return fltPlain
	if int(dicNode.trunk) == objRoad.intWhole and float(dicNode.side) == -fltSide: # (0 is a side road on both.)
		return FLT_GOES_ON
	return float(dicNode.turn) + 4.0


## The lengths a whole road was cut into, in order: numbers in arrRoads.
static func lengths_of(arrAll: Array[RoadLine], intWhole: int) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	for intRoad: int in arrAll.size(): # (They are listed in order.)
		if arrAll[intRoad].intWhole == intWhole:
			intOut.append(intRoad)
	return intOut


## A whole road again, as if nothing met it on its way.
static func whole(arrAll: Array[RoadLine], intWhole: int) -> RoadLine:
	var intLengths: PackedInt32Array = lengths_of(arrAll, intWhole)
	var objOut: RoadLine = RoadLine.new()
	objOut.strName = arrAll[intWhole].strName
	objOut.intWhole = intWhole
	objOut.fltStep = arrAll[intWhole].fltStep
	objOut.intLooks = arrAll[intWhole].intLooks
	objOut.intFrom = arrAll[intWhole].intFrom
	objOut.intTo = arrAll[intLengths[-1]].intTo
	for intRoad: int in intLengths:
		for vc2Bridge: Vector2 in arrAll[intRoad].vc2Bridges:
			objOut.vc2Bridges.append(vc2Bridge + Vector2.ONE * arrAll[intRoad].fltBefore)
		for vc2Tunnel: Vector2 in arrAll[intRoad].vc2Tunnels:
			objOut.vc2Tunnels.append(vc2Tunnel + Vector2.ONE * arrAll[intRoad].fltBefore)
		objOut.vc3Points.append_array(arrAll[intRoad].vc3Points.slice(0 if intRoad == intWhole else 1))
	return objOut


## The turn from one way out of a junction to another: an arc touching both, fltOut from the middle,
## moved fltInside metres towards its own centre. The ends are level and straight there.
static func corner(vc3Node: Vector3, vc3A: Vector3, vc3B: Vector3, fltInside: float, intSteps: int = 12) -> PackedVector3Array:
	var vc3Arc: PackedVector3Array = PackedVector3Array()
	var vc2Node: Vector2 = Vector2(vc3Node.x, vc3Node.z)
	var vc2A: Vector2 = Vector2(vc3A.x, vc3A.z) - vc2Node
	var vc2B: Vector2 = Vector2(vc3B.x, vc3B.z) - vc2Node
	var fltBetween: float = vc2A.angle_to(vc2B)
	if absf(fltBetween) > deg_to_rad(177.0):
		return PackedVector3Array([vc3A, vc3Node, vc3B])
	var fltRadius: float = vc2A.length() * tan(absf(fltBetween) * 0.5)
	fltInside = minf(fltInside, fltRadius * 0.98) # (No further in than the middle of the curve.)
	var vc2Middle: Vector2 = vc2A + vc2A.normalized().rotated(signf(fltBetween) * PI * 0.5) * fltRadius
	var vc2Start: Vector2 = (vc2A - vc2Middle) * ((fltRadius - fltInside) / fltRadius)
	var fltSweep: float = -signf(fltBetween) * (PI - absf(fltBetween))
	for intStep: int in intSteps + 1:
		var vc2At: Vector2 = vc2Node + vc2Middle + vc2Start.rotated(fltSweep * float(intStep) / float(intSteps))
		vc3Arc.append(Vector3(vc2At.x, vc3Node.y, vc2At.y))
	return vc3Arc


# --- Routes ---

func _make_routes(arrPlans: Array[Array], dicStarts: Dictionary[String, Vector2], dicPits: Dictionary[String, Vector2]) -> void:
	arrRoutes.clear()
	for arrPlan: Array in arrPlans:
		var arrWay: Array = arrPlan.slice(1)
		if not arrWay.all(func(varEntry: Variant) -> bool: return not varEntry is String or _link(str(varEntry)) >= 0):
			push_warning("[RoadNet] this island has no %s" % arrPlan[0])
			arrWay = arrPlans[0].slice(1)
		var objRoute: RoadRoute = RoadRoute.new()
		objRoute.strName = str(arrPlan[0])
		for varEntry: Variant in arrWay:
			_ride_along(objRoute, varEntry)
		_finish_route(objRoute, dicStarts, dicPits, objRoute.strName)
		objRoute.use_pace(objPace)
		arrRoutes.append(objRoute)
	var strNames: PackedStringArray = PackedStringArray()
	for objRoute: RoadRoute in arrRoutes:
		strNames.append(objRoute.strName.to_lower())
	for objRoute: RoadRoute in arrRoutes:
		_turn_round(objRoute, dicStarts, dicPits, strNames)


func _finish_route(objRoute: RoadRoute, dicStarts: Dictionary[String, Vector2], dicPits: Dictionary[String, Vector2], strPlan: String) -> void:
	for intRoad: int in objRoute.intRoads:
		objRoute.bolDual = objRoute.bolDual or not arrRoads[intRoad].fltApart.is_empty()
	_join(objRoute)
	if objRoute.bolBack: # (Not the others: their lap times would start again.)
		_ease_corners(objRoute)
	if dicStarts.has(strPlan):
		_start_at(objRoute, dicStarts[strPlan])
	_bank_route(objRoute)
	objRoute.vc2Pit = dicPits.get(strPlan, Vector2.INF)


## Rounds off corners of its line that are tighter than one can ride. On the inside of a dual carriageway's bend just before a
## junction the line can come to a point, where the way round that the map was made for has the outside.
func _ease_corners(objRoute: RoadRoute) -> void:
	const FLT_TIGHTEST: float = 6.0 # Radius (m).
	const INT_AROUND: int = 3
	for intTime: int in 12:
		var bolMoved: PackedByteArray = PackedByteArray()
		bolMoved.resize(objRoute.vc3Points.size())
		for intPoint: int in objRoute.vc3Points.size():
			var fltAt: float = float(intPoint) * RoadRoute.FLT_STEP
			if absf(RoadPlanner.bend(objRoute.at(fltAt - 6.0), objRoute.at(fltAt), objRoute.at(fltAt + 6.0))) > 1.0 / FLT_TIGHTEST:
				for intNear: int in range(-INT_AROUND, INT_AROUND + 1):
					bolMoved[objRoute.on(intPoint + intNear)] = 1
		if not bolMoved.has(1):
			return
		var vc3Was: PackedVector3Array = objRoute.vc3Points.duplicate()
		for intPoint: int in vc3Was.size():
			if bolMoved[intPoint] == 1:
				objRoute.vc3Points[intPoint] = vc3Was[intPoint].lerp((vc3Was[objRoute.on(intPoint - 1)] + vc3Was[objRoute.on(intPoint + 1)]) * 0.5, 0.5)


## Makes RoadRoute.objBack: the same roads from the last to the first, joined afresh, so that it too keeps left and goes
## round roundabouts the right way. It starts at the same place, on the island at the other side of that junction. Its
## racing speeds are worked out when it is chosen.
func _turn_round(objRoute: RoadRoute, dicStarts: Dictionary[String, Vector2], dicPits: Dictionary[String, Vector2], strNames: PackedStringArray) -> void:
	var objBack: RoadRoute = RoadRoute.new()
	objBack.bolBack = true
	objBack.strName = PlacePlanner.route_name(objRoute.strName + RoadRoute.STR_BACK, strNames)
	strNames.append(objBack.strName.to_lower())
	for intItem: int in range(objRoute.intRoads.size() - 1, -1, -1):
		objBack.intRoads.append(objRoute.intRoads[intItem])
		objBack.bolForward.append(not objRoute.bolForward[intItem])
	_finish_route(objBack, dicStarts, dicPits, objRoute.strName)
	objRoute.objBack = objBack


## All routes as they are listed, and then all those that can be ridden backwards that way.
func every_route() -> Array[RoadRoute]:
	var arrAll: Array[RoadRoute] = arrRoutes.duplicate()
	for objRoute: RoadRoute in arrRoutes:
		if objRoute.objBack != null:
			arrAll.append(objRoute.objBack)
	return arrAll


## Can one turn off everywhere this route does? Not where that is across the grass of a dual carriageway.
func can_follow(objRoute: RoadRoute) -> bool:
	for intItem: int in objRoute.intRoads.size():
		var intNext: int = (intItem + 1) % objRoute.intRoads.size()
		var objRoad: RoadLine = arrRoads[objRoute.intRoads[intItem]]
		var objJunction: RoadJunction = junction_of(objRoad.intTo if objRoute.bolForward[intItem] else objRoad.intFrom)
		if objJunction == null:
			continue
		var intInto: int = objJunction.which_end(objRoute.intRoads[intItem], not objRoute.bolForward[intItem])
		var intOut: int = objJunction.which_end(objRoute.intRoads[intNext], objRoute.bolForward[intNext])
		if intInto >= 0 and intOut >= 0 and not objJunction.can_turn(intInto, intOut):
			return false
	return true


## Where its roads are banked, as it rides them.
func _bank_route(objRoute: RoadRoute) -> void:
	objRoute.fltBank.clear()
	for intRoad: int in objRoute.intRoads:
		var objRoad: RoadLine = arrRoads[intRoad]
		for vc2Bend: Vector2 in objRoad.vc2Banks:
			if objRoute.fltBank.is_empty():
				objRoute.fltBank.resize(objRoute.vc3Points.size())
			var intFrom: int = maxi(floori(vc2Bend.x / objRoad.fltStep), 0)
			var intTo: int = mini(ceili(vc2Bend.y / objRoad.fltStep), objRoad.vc3Points.size() - 1)
			var recBend: Rect2 = Rect2(objRoad.vc3Points[intFrom].x, objRoad.vc3Points[intFrom].z, 0.0, 0.0)
			for intPoint: int in range(intFrom + 1, intTo + 1):
				recBend = recBend.expand(Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z))
			recBend = recBend.grow(RoadRoute.FLT_STEP)
			for intPoint: int in objRoute.vc3Points.size():
				var vc3At: Vector3 = objRoute.vc3Points[intPoint]
				if not recBend.has_point(Vector2(vc3At.x, vc3At.z)):
					continue
				var intNear: int = -1
				var fltNear: float = RoadRoute.FLT_STEP
				for intThere: int in range(intFrom, intTo + 1):
					var fltFar: float = Vector2(objRoad.vc3Points[intThere].x - vc3At.x, objRoad.vc3Points[intThere].z - vc3At.z).length()
					if fltFar < fltNear:
						fltNear = fltFar
						intNear = intThere
				if intNear < 0:
					continue
				var vc3Road: Vector3 = objRoad.vc3Points[mini(intNear + 1, objRoad.vc3Points.size() - 1)] - objRoad.vc3Points[maxi(intNear - 1, 0)]
				var vc3Way: Vector3 = objRoute.vc3Points[objRoute.on(intPoint + 1)] - objRoute.vc3Points[objRoute.on(intPoint - 1)]
				var fltAhead: float = Vector2(vc3At.x - objRoad.vc3Points[intNear].x, vc3At.z - objRoad.vc3Points[intNear].z).dot(Vector2(vc3Road.x, vc3Road.z).normalized())
				objRoute.fltBank[intPoint] = objRoad.bank(float(intNear) * objRoad.fltStep + fltAhead) * signf(vc3Road.dot(vc3Way))


## Adds one entry of ARR_ROUTES to a route, as the lengths that road was cut into.
func _ride_along(objRoute: RoadRoute, varEntry: Variant) -> void:
	var intWhole: int = 0
	var intFrom: int = 0
	var intTo: int = 0
	var intLengths: PackedInt32Array = PackedInt32Array()
	if varEntry is Array:
		var arrPart: Array = varEntry
		intWhole = int(arrPart[0])
		intLengths = lengths_of(arrRoads, intWhole)
		intFrom = _place_on(intLengths, str(arrPart[1]))
		intTo = _place_on(intLengths, str(arrPart[2]))
	else:
		var intEntry: int = _link(str(varEntry)) if varEntry is String else int(varEntry)
		intWhole = intEntry if intEntry >= 0 else -intEntry - 1
		intLengths = lengths_of(arrRoads, intWhole)
		intFrom = 0 if intEntry >= 0 else intLengths.size()
		intTo = intLengths.size() if intEntry >= 0 else 0
	var bolForward: bool = intTo > intFrom
	for intStep: int in absi(intTo - intFrom):
		objRoute.intRoads.append(intLengths[intFrom + intStep if bolForward else intFrom - 1 - intStep])
		objRoute.bolForward.append(bolForward)


## The number of the whole road with this name, or -1.
func _link(strName: String) -> int:
	for objRoad: RoadLine in arrRoads:
		if objRoad.strName == strName:
			return objRoad.intWhole
	return -1


## Which junction along these lengths has this name: 0 is where the first begins.
func _place_on(intLengths: PackedInt32Array, strName: String) -> int:
	if str(arrNodes[arrRoads[intLengths[0]].intFrom].name) == strName:
		return 0
	for intLength: int in intLengths.size():
		if str(arrNodes[arrRoads[intLengths[intLength]].intTo].name) == strName:
			return intLength + 1
	push_error("[RoadNet] %s is not on %s" % [strName, arrRoads[intLengths[0]].strName])
	return 0


## Makes the line of a route from its roads. One for a free ride (RoadRoute.bolOpen) ends where its last road does.
func _join(objRoute: RoadRoute) -> void:
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var intCount: int = objRoute.intRoads.size()
	for intItem: int in intCount:
		var objRoad: RoadLine = arrRoads[objRoute.intRoads[intItem]]
		var bolForward: bool = objRoute.bolForward[intItem]
		var intSize: int = objRoad.vc3Points.size()
		var intNext: int = (intItem + 1) % intCount
		var objNext: RoadLine = arrRoads[objRoute.intRoads[intNext]]
		# Past a turning the line stays as the whole road has it.
		var bolOnFrom: bool = arrRoads[objRoute.intRoads[(intItem - 1 + intCount) % intCount]].intWhole == objRoad.intWhole
		var bolOnTo: bool = objNext.intWhole == objRoad.intWhole
		if objRoute.bolOpen:
			bolOnFrom = bolOnFrom or intItem == 0
			bolOnTo = bolOnTo or intItem == intCount - 1
		var fltTurn: float = 0.0 if bolOnFrom else turn_at(objRoad, bolForward)
		var intSkip: int = 0 if bolOnFrom else ceili(fltTurn / objRoad.fltStep) + 1
		var intFirst: int = vc3Line.size()
		var fltSides: PackedFloat32Array = PackedFloat32Array([objRoad.own_side(fltTurn if bolForward else objRoad.length() - fltTurn)])
		vc3Line.append(objRoad.at(fltTurn if bolForward else objRoad.length() - fltTurn))
		fltTurn = 0.0 if bolOnTo else turn_at(objRoad, not bolForward)
		for intPoint: int in range(maxi(intSkip, 1), intSize - (1 if bolOnTo else ceili(fltTurn / objRoad.fltStep) + 1)):
			vc3Line.append(objRoad.vc3Points[intPoint if bolForward else intSize - 1 - intPoint])
			fltSides.append(objRoad.own_side(float(intPoint if bolForward else intSize - 1 - intPoint) * objRoad.fltStep))
		_keep_left(vc3Line, intFirst, fltSides, arrNodes[objRoad.intFrom if bolForward else objRoad.intTo], arrNodes[objRoad.intTo if bolForward else objRoad.intFrom])
		if bolOnTo:
			continue
		var fltEnds: float = objRoad.length() - fltTurn if bolForward else fltTurn
		var fltStarts: float = fltTurn if objRoute.bolForward[intNext] else objNext.length() - fltTurn
		var vc3End: Vector3 = objRoad.at(fltEnds)
		var vc3Start: Vector3 = objNext.at(fltStarts)
		var vc2Sides: Vector2 = Vector2(objRoad.own_side(fltEnds), objNext.own_side(fltStarts))
		var vc3Node: Vector3 = arrNodes[objRoad.intTo if bolForward else objRoad.intFrom].at
		if RoadJunction.is_large(arrNodes[objRoad.intTo if bolForward else objRoad.intFrom]):
			vc3End -= vc3Node
			vc3Start -= vc3Node
			var dicRound: Dictionary = arrNodes[objRoad.intTo if bolForward else objRoad.intFrom]
			vc3Line.append_array(RoadJunction.way_round(vc3Node, Vector2(vc3End.x, vc3End.z).normalized(), Vector2(vc3Start.x, vc3Start.z).normalized(), RoadJunction.size_of(dicRound), turn_of(dicRound),
					Vector2(_left_until(dicRound, arrNodes[objRoad.intFrom if bolForward else objRoad.intTo], vc2Sides.x), _left_until(dicRound, arrNodes[objNext.intTo if objRoute.bolForward[intNext] else objNext.intFrom], vc2Sides.y)), vc2Sides))
			continue
		if vc2Sides != Vector2.ZERO:
			vc3Line.append_array(_between_sides(vc3Node, vc3End, vc3Start, vc2Sides).slice(0, -1))
			continue
		vc3Line.append_array(corner(vc3Node, vc3End, vc3Start, 0.0).slice(0, -1))
	if objRoute.bolOpen:
		var objLast: RoadLine = arrRoads[objRoute.intRoads[-1]]
		vc3Line.append(objLast.vc3Points[-1 if objRoute.bolForward[-1] else 0])
		objRoute.vc3Points = _evenly(vc3Line)
		return
	# The same line, evenly spaced.
	vc3Line.append(vc3Line[0])
	var fltLong: float = 0.0
	for intPoint: int in range(1, vc3Line.size()):
		fltLong += vc3Line[intPoint].distance_to(vc3Line[intPoint - 1])
	var intSteps: int = floori(fltLong / RoadRoute.FLT_STEP)
	var fltEach: float = fltLong / float(intSteps)
	var fltDone: float = 0.0
	for intPoint: int in range(1, vc3Line.size()):
		var fltPart: float = vc3Line[intPoint].distance_to(vc3Line[intPoint - 1])
		while objRoute.vc3Points.size() < intSteps and fltDone + fltPart >= fltEach * float(objRoute.vc3Points.size()):
			objRoute.vc3Points.append(vc3Line[intPoint - 1].lerp(vc3Line[intPoint], (fltEach * float(objRoute.vc3Points.size()) - fltDone) / maxf(fltPart, 0.0001)))
		fltDone += fltPart
	# After a large roundabout the line is back in the middle of the road only here: the start and finish.
	var dicStart: Dictionary = arrNodes[arrRoads[objRoute.intRoads[0]].intFrom if objRoute.bolForward[0] else arrRoads[objRoute.intRoads[0]].intTo]
	if RoadJunction.is_large(dicStart):
		var intOn: int = ceili((RoadJunction.size_of(dicStart) + 70.0 - turn_of(dicStart)) / RoadRoute.FLT_STEP)
		objRoute.vc3Points = objRoute.vc3Points.slice(intOn) + objRoute.vc3Points.slice(0, intOn)


## Through a junction from one road to another (from vc3A to vc3B, on their middles) for who rides so far left of the
## middle of each (vc2Sides, m): in the middle of one side of a dual carriageway.
static func _between_sides(vc3Node: Vector3, vc3A: Vector3, vc3B: Vector3, vc2Sides: Vector2) -> PackedVector3Array:
	var vc3In: Vector3 = ((vc3Node - vc3A) * Vector3(1.0, 0.0, 1.0)).normalized()
	var vc3Out: Vector3 = ((vc3B - vc3Node) * Vector3(1.0, 0.0, 1.0)).normalized()
	var vc3From: Vector3 = vc3A + Vector3(vc3In.z, 0.0, -vc3In.x) * vc2Sides.x
	var vc3To: Vector3 = vc3B + Vector3(vc3Out.z, 0.0, -vc3Out.x) * vc2Sides.y
	var vc3Off: Vector3 = vc3To - vc3From
	var fltCross: float = vc3In.x * vc3Out.z - vc3In.z * vc3Out.x
	var vc3Line: PackedVector3Array = PackedVector3Array([vc3From])
	if absf(fltCross) > 0.05:
		# Straight on from both to where their ways meet, with as round a corner as there is room for.
		var fltIn: float = (vc3Off.x * vc3Out.z - vc3Off.z * vc3Out.x) / fltCross
		var fltOut: float = (vc3Off.x * vc3In.z - vc3Off.z * vc3In.x) / fltCross * -1.0
		if fltIn > 1.0 and fltOut > 1.0:
			var fltReach: float = minf(fltIn, fltOut)
			var vc3Meet: Vector3 = vc3From + vc3In * fltIn
			vc3Meet.y = vc3Node.y
			var vc3Curve: PackedVector3Array = corner(vc3Meet, vc3Meet - vc3In * fltReach, vc3Meet + vc3Out * fltReach, 0.0)
			if fltIn - fltReach < 0.1:
				vc3Curve = vc3Curve.slice(1)
			vc3Line.append_array(vc3Curve)
			if fltOut - fltReach > 0.1:
				vc3Line.append(vc3To)
			return vc3Line
	# Nearly straight on: over from one to the other.
	var fltHandle: float = vc3Off.length() / 3.0
	for intStep: int in range(1, 13):
		vc3Line.append(vc3From.bezier_interpolate(vc3From + vc3In * fltHandle, vc3To - vc3Out * fltHandle, vc3To, float(intStep) / 12.0))
	return vc3Line


## An open line with its points RoadRoute.FLT_STEP apart. What is left over at its end is cut off.
static func _evenly(vc3Line: PackedVector3Array) -> PackedVector3Array:
	var vc3Out: PackedVector3Array = PackedVector3Array()
	var fltDone: float = 0.0
	for intPoint: int in range(1, vc3Line.size()):
		var fltPart: float = vc3Line[intPoint].distance_to(vc3Line[intPoint - 1])
		while fltDone + fltPart >= RoadRoute.FLT_STEP * float(vc3Out.size()):
			vc3Out.append(vc3Line[intPoint - 1].lerp(vc3Line[intPoint], (RoadRoute.FLT_STEP * float(vc3Out.size()) - fltDone) / maxf(fltPart, 0.0001)))
		fltDone += fltPart
	return vc3Out


## Does a barrier close this road at its junction on a free ride too? In a big city's map (CityLook.bolCity) the roads that no
## route uses are only stubs that end by themselves.
func is_shut(intRoad: int) -> bool:
	return intRoad < _bytShut.size() and _bytShut[intRoad] == 1


func _shut_stubs() -> void:
	_bytShut.clear()
	if bolStreets or not CityLook.bolCity or arrRoutes.is_empty():
		return
	_bytShut.resize(arrRoads.size())
	_bytShut.fill(1)
	for objRoute: RoadRoute in arrRoutes:
		for intRoad: int in objRoute.intRoads:
			_bytShut[intRoad] = 0


## A way on through the roads for a free ride: these roads, one after the other. Safe on any thread.
func open_route(intRoads: PackedInt32Array, bolForward: Array[bool], strName: String) -> RoadRoute:
	var objRoute: RoadRoute = RoadRoute.new()
	objRoute.bolOpen = true
	objRoute.strName = strName
	objRoute.intRoads = intRoads
	objRoute.bolForward = bolForward
	_join(objRoute)
	objRoute.bolDeadEnd = arrNodes[arrRoads[intRoads[-1]].intTo].has("end") and bolForward[-1]
	if objRoute.bolDeadEnd and not is_inf(shut_at(arrRoads[intRoads[-1]])): # It goes no further than the barrier.
		var objLast: RoadLine = arrRoads[intRoads[-1]]
		var intPast: int = ceili((objLast.length() - shut_at(objLast) + FLT_BEFORE_SHUT) / RoadRoute.FLT_STEP)
		objRoute.vc3Points.resize(maxi(objRoute.vc3Points.size() - intPast, mini(objRoute.vc3Points.size(), 8)))
	var arrHere: Array[RoadJunction] = []
	for intItem: int in intRoads.size():
		for intNode: int in [arrRoads[intRoads[intItem]].intFrom, arrRoads[intRoads[intItem]].intTo]:
			if _arrOfNode[intNode] != null and not arrHere.has(_arrOfNode[intNode]):
				arrHere.append(_arrOfNode[intNode])
	_bank_route(objRoute)
	_make_room(objRoute, arrHere)
	objRoute.use_pace(objPace)
	_find_ends(objRoute)
	return objRoute


## The way ahead stops this far before a barrier (m), so that there is room to turn round.
const FLT_BEFORE_SHUT: float = 3.0


## How far along this road a barrier closes it for good, where the map stops (m), or INF.
func shut_at(objRoad: RoadLine) -> float:
	var dicEnd: Dictionary = arrNodes[objRoad.intTo]
	return clampf(objRoad.length() - float(dicEnd.closed), 1.0, objRoad.length() - 1.0) if dicEnd.has("closed") else INF


## Fills in RoadRoute.fltEnds: for each road the point nearest to the junction at its end, looked for near where
## the roads' lengths put it (corners are cut, so the line is shorter than the roads).
func _find_ends(objRoute: RoadRoute) -> void:
	var fltFrom: float = 0.0
	for intItem: int in objRoute.intRoads.size():
		var objRoad: RoadLine = arrRoads[objRoute.intRoads[intItem]]
		var vc3Node: Vector3 = arrNodes[objRoad.intTo if objRoute.bolForward[intItem] else objRoad.intFrom].at
		var fltBest: float = INF
		var intBest: int = objRoute.vc3Points.size() - 1
		var intFirst: int = maxi(floori((fltFrom + objRoad.length() * 0.6 - 60.0) / RoadRoute.FLT_STEP), 0)
		var intLast: int = mini(ceili((fltFrom + objRoad.length() + 60.0) / RoadRoute.FLT_STEP), objRoute.vc3Points.size() - 1)
		for intPoint: int in range(maxi(intFirst, floori(fltFrom / RoadRoute.FLT_STEP)), intLast + 1):
			var fltFar: float = objRoute.vc3Points[intPoint].distance_squared_to(vc3Node)
			if fltFar < fltBest:
				fltBest = fltFar
				intBest = intPoint
		fltFrom = float(intBest) * RoadRoute.FLT_STEP
		objRoute.fltEnds.append(fltFrom)


## The road nearest to a place, however far off: {"road", "along" (m)}. It goes through all of them, which takes
## some hundredths of a second with the streets of a town: not for every frame.
func nearest_road(vc2At: Vector2) -> Dictionary:
	const INT_SKIPPED: int = 4
	var dicFar: Dictionary[int, float] = {}
	var fltBest: float = INF
	for intRoad: int in arrRoads.size():
		if is_shut(intRoad):
			continue
		var vc3Points: PackedVector3Array = arrRoads[intRoad].vc3Points
		var fltHere: float = INF
		for intPoint: int in range(0, vc3Points.size(), INT_SKIPPED):
			fltHere = minf(fltHere, Vector2(vc3Points[intPoint].x - vc2At.x, vc3Points[intPoint].z - vc2At.y).length_squared())
		dicFar[intRoad] = sqrt(fltHere) - arrRoads[intRoad].fltStep * float(INT_SKIPPED) # It may come this much nearer.
		fltBest = minf(fltBest, sqrt(fltHere))
	var dicBest: Dictionary = {}
	for intRoad: int in dicFar:
		if dicFar[intRoad] > fltBest:
			continue
		var objRoad: RoadLine = arrRoads[intRoad]
		for intPoint: int in objRoad.vc3Points.size() - 1:
			var vc2A: Vector2 = Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z)
			var vc2B: Vector2 = Vector2(objRoad.vc3Points[intPoint + 1].x, objRoad.vc3Points[intPoint + 1].z)
			var vc2On: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, vc2A, vc2B)
			if vc2On.distance_to(vc2At) < fltBest or dicBest.is_empty():
				fltBest = vc2On.distance_to(vc2At)
				dicBest = {"road": intRoad, "along": (float(intPoint) + vc2On.distance_to(vc2A) / maxf(vc2A.distance_to(vc2B), 0.01)) * objRoad.fltStep}
	if not dicBest.is_empty(): # Nobody starts behind a barrier.
		dicBest.along = minf(float(dicBest.along), maxf(shut_at(arrRoads[int(dicBest.road)]) - FLT_BEFORE_SHUT * 4.0, 1.0))
	return dicBest


## Makes the point of a route nearest to this place its first: the start and finish.
func _start_at(objRoute: RoadRoute, vc2Start: Vector2) -> void:
	var intBest: int = 0
	var fltBest: float = INF
	for intPoint: int in objRoute.vc3Points.size():
		var fltFar: float = Vector2(objRoute.vc3Points[intPoint].x, objRoute.vc3Points[intPoint].z).distance_squared_to(vc2Start)
		if fltFar < fltBest:
			fltBest = fltFar
			intBest = intPoint
	objRoute.vc3Points = objRoute.vc3Points.slice(intBest) + objRoute.vc3Points.slice(0, intBest)


## How far from a large roundabout one is back in the middle of the road at the latest (m): a street can end before
## that, and then it is where the next junction begins. On a dual carriageway (fltSide is how far left one rides there)
## it is where the roundabout's own corners end.
static func _left_until(dicRound: Dictionary, dicOther: Dictionary, fltSide: float) -> float:
	if fltSide > RoadWidths.FLT_SIDE * 0.5:
		return turn_of(dicRound)
	return (dicRound.at as Vector3).distance_to(dicOther.at as Vector3) - turn_of(dicOther) if dicRound.has("street") else INF


## Moves the part of a route's line from point intFirst on over to the left: all along a dual carriageway (fltSides, for
## every point), and near large roundabouts at its two ends, where one rides between the kerb and the island.
func _keep_left(vc3Line: PackedVector3Array, intFirst: int, fltSides: PackedFloat32Array, dicFrom: Dictionary, dicTo: Dictionary) -> void:
	var vc3Middle: PackedVector3Array = vc3Line.slice(intFirst)
	for intPoint: int in fltSides.size():
		if fltSides[intPoint] > 0.0:
			var vc3On: Vector3 = vc3Middle[mini(intPoint + 1, vc3Middle.size() - 1)] - vc3Middle[maxi(intPoint - 1, 0)]
			vc3Line[intFirst + intPoint] += Vector3(vc3On.z, 0.0, -vc3On.x).normalized() * fltSides[intPoint]
	for dicNode: Dictionary in [dicFrom, dicTo]:
		if not RoadJunction.is_large(dicNode):
			continue
		var vc3Before: PackedVector3Array = vc3Line.duplicate()
		var fltMost: float = _left_until(dicNode, dicTo if is_same(dicNode, dicFrom) else dicFrom, fltSides[0 if is_same(dicNode, dicFrom) else -1])
		for intPoint: int in range(intFirst, vc3Line.size()):
			var fltAway: float = Vector2(vc3Middle[intPoint - intFirst].x - dicNode.at.x, vc3Middle[intPoint - intFirst].z - dicNode.at.z).length()
			if fltAway > minf(RoadJunction.size_of(dicNode) + 69.0, fltMost):
				continue
			var vc3Way: Vector3 = vc3Before[mini(intPoint + 1, vc3Line.size() - 1)] - vc3Before[maxi(intPoint - 1, intFirst)]
			vc3Line[intPoint] += Vector3(vc3Way.z, 0.0, -vc3Way.x).normalized() * (RoadJunction.keeps_left(fltAway, RoadJunction.size_of(dicNode), fltMost, fltSides[intPoint - intFirst]) - fltSides[intPoint - intFirst])


## Works out how far left and right of its line there is room to ride, all the way round: less where the
## line itself keeps to one side, and none in the middle of the road where an island stands.
func _make_room(objRoute: RoadRoute, arrAt: Array[RoadJunction]) -> void:
	var intCount: int = objRoute.vc3Points.size()
	# (A racetrack is as wide all along; its narrowest road counts.)
	objRoute.fltMost = RoadRoute.FLT_MOST
	if Array(objRoute.intRoads).all(func(intRoad: int) -> bool: return arrRoads[intRoad].bolTrack and arrRoads[intRoad].fltWide > 0.0):
		objRoute.fltMost = Array(objRoute.intRoads).map(func(intRoad: int) -> float: return arrRoads[intRoad].fltWide * 0.5 - RoadRoute.FLT_FROM_EDGE).min()
		objRoute.bolWalled = Array(objRoute.intRoads).any(func(intRoad: int) -> bool: return arrRoads[intRoad].bolStreet)
	var fltMost: float = objRoute.fltMost
	objRoute.fltLeft.resize(intCount)
	objRoute.fltLeft.fill(-fltMost)
	objRoute.fltRight.resize(intCount)
	objRoute.fltRight.fill(fltMost)
	var arrTight: Array[RoadJunction] = []
	for objJunction: RoadJunction in arrAt:
		if (not objJunction.arrIslands.is_empty() or objJunction.intRound == RoadJunction.Round.LARGE) and objJunction.arrEnds.any(func(dicEnd: Dictionary) -> bool: return objRoute.uses(int(dicEnd.road))):
			arrTight.append(objJunction)
	var intTight: PackedInt32Array = PackedInt32Array()
	for objJunction: RoadJunction in arrTight:
		var fltReach: float = objJunction.fltSize + 71.0 if objJunction.intRound == RoadJunction.Round.LARGE else 32.0
		for intPoint: int in intCount:
			var vc3At: Vector3 = objRoute.vc3Points[intPoint]
			if absf(vc3At.x - objJunction.vc3At.x) > fltReach or absf(vc3At.z - objJunction.vc3At.z) > fltReach:
				continue
			var vc3Way: Vector3 = objRoute.vc3Points[objRoute.on(intPoint + 1)] - objRoute.vc3Points[objRoute.on(intPoint - 1)]
			var vc3Right: Vector3 = Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized()
			var objSpot: RoadSides.Spot = RoadSides.Spot.new()
			objSides.find(vc3At, objSpot)
			# Free to ride, every 0.3 m from left to right. (Further left, for an island on a tight corner.)
			var bolFree: Array[bool] = []
			for intOff: int in range(-12, 9):
				var vc3Here: Vector3 = vc3At + vc3Right * float(intOff) * fltMost / 8.0
				var bolRoad: bool = objSpot.intRoad >= 0 and absf(objSpot.across(vc3Here.x, vc3Here.z)) < arrRoads[objSpot.intRoad].half(objSpot.fltAlong) - RoadRoute.FLT_FROM_EDGE
				if not bolRoad: # In a corner of the junction, or of another one close to it, then?
					var objOver: RoadJunction = junction_near(vc3Here.x, vc3Here.z)
					objOver = objOver if objOver != null else objJunction
					bolRoad = objOver.surface(vc3Here.x, vc3Here.z) == RoadJunction.Surface.TARMAC
					for fltSide: float in [-1.0, 1.0]:
						var vc3Beside: Vector3 = vc3Here + vc3Right * fltSide * RoadRoute.FLT_FROM_EDGE
						bolRoad = bolRoad and objOver.surface(vc3Beside.x, vc3Beside.z) != RoadJunction.Surface.NONE
				bolFree.append(bolRoad and not objJunction.is_wrong_side(vc3Here.x, vc3Here.z, vc3Way) and objJunction.room_at(vc3Here.x, vc3Here.z) > RoadRoute.FLT_FROM_ISLAND)
			var intFree: int = 12
			while intFree > 0 and not bolFree[intFree]: # Past an island on the left.
				intFree -= 1
			if not bolFree[intFree]:
				continue
			var intLow: int = intFree
			while intLow > 0 and bolFree[intLow - 1]:
				intLow -= 1
			var intHigh: int = intFree
			while intHigh < 20 and bolFree[intHigh + 1]:
				intHigh += 1
			objRoute.fltLeft[intPoint] = maxf(objRoute.fltLeft[intPoint], float(intLow - 12) * fltMost / 8.0)
			objRoute.fltRight[intPoint] = minf(objRoute.fltRight[intPoint], float(intHigh - 12) * fltMost / 8.0)
			intTight.append(intPoint)
	# It narrows and widens gently, early enough to move over at top speed.
	var fltHardLeft: PackedFloat32Array = objRoute.fltLeft.duplicate()
	var fltHardRight: PackedFloat32Array = objRoute.fltRight.duplicate()
	for intPoint: int in intTight:
		for intOff: int in range(-INT_EASE, INT_EASE + 1):
			var intHere: int = objRoute.on(intPoint + intOff)
			var fltShare: float = smoothstep(2.0, float(INT_EASE), absf(float(intOff)))
			objRoute.fltLeft[intHere] = maxf(objRoute.fltLeft[intHere], lerpf(fltHardLeft[intPoint], -fltMost, fltShare))
			objRoute.fltRight[intHere] = minf(objRoute.fltRight[intHere], lerpf(fltHardRight[intPoint], fltMost, fltShare))


# --- The saved file ---

func _load(strPath: String, intKey: int) -> bool:
	if not FileAccess.file_exists(strPath):
		return false
	var objFile: FileAccess = FileAccess.open(strPath, FileAccess.READ)
	if objFile == null or objFile.get_length() < 28:
		return false
	if objFile.get_32() != INT_MARK or objFile.get_64() != intKey:
		print("[RoadNet] %s is for another island or an older version: planning again" % strPath)
		return false
	var intCheck: int = objFile.get_64()
	var intSize: int = objFile.get_64()
	var bytPacked: PackedByteArray = objFile.get_buffer(objFile.get_length() - objFile.get_position())
	if hash(bytPacked) != intCheck:
		push_warning("[RoadNet] %s is damaged: planning again" % strPath)
		return false
	var varSaved: Variant = bytes_to_var(bytPacked.decompress(intSize, FileAccess.COMPRESSION_ZSTD))
	if not varSaved is Dictionary:
		return false
	var dicSaved: Dictionary = varSaved
	arrNodes.assign(dicSaved.nodes as Array)
	arrRoads.clear()
	for dicRoad: Dictionary in dicSaved.roads as Array:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.strName = str(dicRoad.name)
		objRoad.intFrom = int(dicRoad.from)
		objRoad.intTo = int(dicRoad.to)
		objRoad.fltStep = float(dicRoad.step)
		objRoad.vc3Points = dicRoad.points
		objRoad.arrPieces.assign(dicRoad.pieces as Array)
		objRoad.intWhole = int(dicRoad.whole)
		objRoad.fltBefore = float(dicRoad.before)
		objRoad.vc2Bridges = dicRoad.get("bridges", PackedVector2Array()) # (An island's file has none of these.)
		arrRoads.append(objRoad)
	_arrPlans.assign(dicSaved.get("routes", []) as Array)
	return true


func _save(strPath: String, intKey: int) -> void:
	var arrOut: Array[Dictionary] = []
	for objRoad: RoadLine in arrRoads:
		arrOut.append({"name": objRoad.strName, "from": objRoad.intFrom, "to": objRoad.intTo, "step": objRoad.fltStep, "points": objRoad.vc3Points, "pieces": objRoad.arrPieces, "whole": objRoad.intWhole, "before": objRoad.fltBefore})
		if not objRoad.vc2Bridges.is_empty():
			arrOut[-1]["bridges"] = objRoad.vc2Bridges
	var dicSaved: Dictionary = {"nodes": arrNodes, "roads": arrOut}
	if not _arrPlans.is_empty():
		dicSaved["routes"] = _arrPlans
	var bytPlain: PackedByteArray = var_to_bytes(dicSaved)
	var bytPacked: PackedByteArray = bytPlain.compress(FileAccess.COMPRESSION_ZSTD)
	DirAccess.make_dir_recursive_absolute(IslandMap.STR_FOLDER)
	var strNew: String = strPath + ".new"
	var objFile: FileAccess = FileAccess.open(strNew, FileAccess.WRITE)
	if objFile == null:
		push_warning("[RoadNet] can't save the roads (%s)" % error_string(FileAccess.get_open_error()))
		return
	objFile.store_32(INT_MARK)
	objFile.store_64(intKey)
	objFile.store_64(hash(bytPacked))
	objFile.store_64(bytPlain.size())
	objFile.store_buffer(bytPacked)
	var errWrite: Error = objFile.get_error()
	objFile.close()
	if errWrite != OK or DirAccess.rename_absolute(strNew, strPath) != OK:
		push_warning("[RoadNet] can't save the roads to %s" % strPath)
		DirAccess.remove_absolute(strNew)
