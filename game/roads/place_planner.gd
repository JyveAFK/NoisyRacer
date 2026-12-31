class_name PlacePlanner
extends RoadPlanner
## The roads of a real place, in place of RoadPlanner's invented ones. NoisyMapMaker has worked them out
## already (its course.py): smooth, straight and level where they meet, evenly spaced points. This only
## turns them into the same nodes and roads that RoadPlanner gives.
##
## Drop it in: you don't; PlaceSettings hands one to RoadNet.fetch(). fault() says what is wrong with
## the "course" of a map file, before anything is built from it. make_streets() and streets_fault() do the
## same for the net of every street, for free riding.

## What the file says stands beside a road, as the kind of stretch it becomes; "open" is up to the land.
const DIC_BESIDE: Dictionary[String, RoadSides.Kind] = {"terraces": RoadSides.Kind.TOWN, "houses": RoadSides.Kind.ESTATE, "few": RoadSides.Kind.VILLAGE}
## Fewer points than this is no road, and the most there can be of nodes, of roads and of points in one.
const INT_LEAST_POINTS: int = 8
const INT_MOST: int = 20000
## What the file calls the lanes at the start and the end of a road, and the most there can be one way.
const ARR_LANES: Array[String] = ["lanes_from", "lanes_to"]
const ARR_RANKS: Array[String] = ["rank_from", "rank_to"]
const ARR_GIVES: Array[String] = ["gives_from", "gives_to"]
const INT_MOST_LANES: int = 3
## A racetrack can be this wide (m; NoisyMapMaker's track.py has the same).
const VC2_TRACK_WIDE: Vector2 = Vector2(8.0, 16.0)

var dicCourse: Dictionary = {}
## The streets instead (PlaceMap.dicStreets), if there are any, with their points.
var dicStreets: Dictionary = {}
var intPoints: PackedInt32Array = PackedInt32Array()


static func make(dicFrom: Dictionary) -> PlacePlanner:
	var objPlanner: PlacePlanner = PlacePlanner.new()
	objPlanner.dicCourse = dicFrom
	var strNames: PackedStringArray = PackedStringArray()
	for dicRoute: Dictionary in dicFrom.routes as Array:
		var strRoute: String = route_name(str(dicRoute.name), strNames)
		strNames.append(strRoute.to_lower())
		var arrWay: Array = [strRoute]
		for varRoad: Variant in dicRoute.roads as Array:
			arrWay.append(int(varRoad))
		objPlanner.arrRoutes.append(arrWay)
		if dicRoute.get("start") is Array:
			objPlanner.dicStarts[strRoute] = Vector2(float(dicRoute.start[0]), float(dicRoute.start[1]))
		if dicRoute.get("pit") is Array:
			objPlanner.dicPits[strRoute] = Vector2(float(dicRoute.pit[0]), float(dicRoute.pit[1]))
		if dicRoute.get("banked") is Array:
			for varBend: Variant in dicRoute.banked as Array:
				objPlanner.vc2Banked.append(Vector2(float(varBend[0]), float(varBend[1])))
	return objPlanner


static func make_streets(dicFrom: Dictionary, intFrom: PackedInt32Array) -> PlacePlanner:
	var objPlanner: PlacePlanner = PlacePlanner.new()
	objPlanner.dicStreets = dicFrom
	objPlanner.intPoints = intFrom
	var strNames: PackedStringArray = PackedStringArray()
	for dicStart: Dictionary in dicFrom.starts as Array:
		var strStart: String = route_name(str(dicStart.name), strNames)
		strNames.append(strStart.to_lower())
		objPlanner.arrStarts.append({"name": strStart, "at": Vector2(float(dicStart.x), float(dicStart.z)), "way": Vector2(float(dicStart.way[0]), float(dicStart.way[1])).normalized()})
	return objPlanner


## A name that laps can be kept under (RideStats, GhostRider): no other route's, nor what they call something else.
static func route_name(strWanted: String, strTaken: PackedStringArray) -> String:
	var strPlain: String = strWanted.replace("[", "").replace("]", "").replace("\"", "").replace("\\", "").strip_escapes().strip_edges()
	if strPlain.is_empty() or strPlain.to_lower() == "island":
		strPlain += " route"
	var strOut: String = strPlain.strip_edges()
	var intCount: int = 2
	while strTaken.has(strOut.to_lower()):
		strOut = "%s %d" % [strPlain, intCount]
		intCount += 1
	return strOut


func plan(resFrom: IslandSettings) -> void:
	resIsland = resFrom
	if not dicStreets.is_empty():
		_plan_streets()
		return
	for dicFrom: Dictionary in dicCourse.nodes as Array:
		var dicNode: Dictionary = {"name": str(dicFrom.name), "at": Vector3(float(dicFrom.x), float(dicFrom.y), float(dicFrom.z))}
		if dicFrom.has("end"):
			dicNode["end"] = true
		for strKey: String in ["turn", "size", "side"]:
			if dicFrom.has(strKey):
				dicNode[strKey] = float(dicFrom[strKey])
		if dicFrom.has("round"):
			dicNode["round"] = str(dicFrom.round)
		if dicFrom.get("monument") is bool:
			dicNode["monument"] = dicFrom.monument
		if dicFrom.get("gap") is bool:
			dicNode["gap"] = dicFrom.gap
		if dicFrom.get("lights") is bool:
			dicNode["lights"] = dicFrom.lights
		if dicFrom.get("scramble") is bool:
			dicNode["scramble"] = dicFrom.scramble
		if dicFrom.has("trunk"):
			dicNode["trunk"] = int(dicFrom.trunk)
			if not _dicCuts.has(int(dicFrom.trunk)):
				_dicCuts[int(dicFrom.trunk)] = []
			(_dicCuts[int(dicFrom.trunk)] as Array).append([int(dicFrom.point), arrNodes.size()])
		arrNodes.append(dicNode)
	for dicFrom: Dictionary in dicCourse.roads as Array:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.strName = str(dicFrom.name)
		objRoad.intFrom = int(dicFrom.from)
		objRoad.intTo = int(dicFrom.to)
		objRoad.fltStep = float(dicFrom.step)
		var arrLine: Array = dicFrom.line
		for intAt: int in range(0, arrLine.size(), 3):
			objRoad.vc3Points.append(Vector3(float(arrLine[intAt]), float(arrLine[intAt + 1]), float(arrLine[intAt + 2])))
		for varBeside: Variant in dicFrom.beside as Array:
			objRoad.intLooks.append(DIC_BESIDE.get(str(varBeside), -1))
		if dicFrom.get("track") == true:
			objRoad.bolTrack = true
			objRoad.fltWide = float(dicFrom.get("width", 0.0))
			objRoad.bolStreet = dicFrom.get("street") == true
			objRoad.intLooks.fill(RoadSides.Kind.TRACK)
		objRoad.fltApart = _apart(dicFrom)
		_read_lanes(objRoad, dicFrom)
		_read_priority(objRoad, dicFrom)
		_read_bridges(objRoad, dicFrom)
		arrRoads.append(objRoad)
	_cut()


## What is between the two sides of a dual carriageway, at every point. (Not in older files, nor for other roads.)
static func _apart(dicRoad: Dictionary) -> PackedFloat32Array:
	return PackedFloat32Array(dicRoad.apart as Array) if dicRoad.has("apart") else PackedFloat32Array()


## How many lanes there are at a large roundabout at its two ends, if the file says so.
static func _read_lanes(objRoad: RoadLine, dicRoad: Dictionary) -> void:
	for intEnd: int in 2:
		var varLanes: Variant = dicRoad.get(ARR_LANES[intEnd])
		if varLanes is Array:
			objRoad.vc2iLanes[intEnd] = Vector2i(int(varLanes[0]), int(varLanes[1]))
			objRoad.strArrows[intEnd] = str(varLanes[2])


## How big a road it is at its two ends, and where one gives way, if the file says so. (Not in older files.)
static func _read_priority(objRoad: RoadLine, dicRoad: Dictionary) -> void:
	for intEnd: int in 2:
		var varRank: Variant = dicRoad.get(ARR_RANKS[intEnd], dicRoad.get("rank"))
		objRoad.intRanks[intEnd] = int(varRank) if _is_number(varRank) else -1
		var varGives: Variant = dicRoad.get(ARR_GIVES[intEnd])
		objRoad.bolGives[intEnd] = varGives is bool and bool(varGives)


## Where it is on a bridge or in a tunnel, if the file says so.
static func _read_bridges(objRoad: RoadLine, dicRoad: Dictionary) -> void:
	for varBridge: Variant in dicRoad.get("bridges", []) as Array:
		objRoad.vc2Bridges.append(Vector2(float(varBridge[0]), float(varBridge[1])))
	for varTunnel: Variant in dicRoad.get("tunnels", []) as Array:
		objRoad.vc2Tunnels.append(Vector2(float(varTunnel[0]), float(varTunnel[1])))


static func _bridges_are_good(dicRoad: Dictionary) -> bool:
	return _parts_are_good(dicRoad.get("bridges", [])) and _parts_are_good(dicRoad.get("tunnels", []))


## Stretches of a road, from and to.
static func _parts_are_good(varBridges: Variant) -> bool:
	return varBridges is Array and (varBridges as Array).size() <= 100 and (varBridges as Array).all(func(varOne: Variant) -> bool:
		return varOne is Array and (varOne as Array).size() == 2 and _is_number(varOne[0]) and _is_number(varOne[1]) and float(varOne[0]) >= 0.0 and float(varOne[1]) > float(varOne[0]))


static func _lanes_are_good(dicRoad: Dictionary) -> bool:
	for strKey: String in ARR_LANES:
		if not dicRoad.has(strKey):
			continue
		var varLanes: Variant = dicRoad[strKey]
		if not varLanes is Array or (varLanes as Array).size() != 3 or not varLanes[2] is String:
			return false
		for intWay: int in 2:
			if not _is_number(varLanes[intWay]) or float(varLanes[intWay]) < 0.0 or float(varLanes[intWay]) > float(INT_MOST_LANES):
				return false
		if str(varLanes[2]) != "" and (str(varLanes[2]).split("|").size() != int(varLanes[0]) or not str(varLanes[2]).replace("|", "").lstrip("LAR").is_empty()):
			return false
	return true


static func _track_is_good(dicRoad: Dictionary) -> bool:
	if not dicRoad.has("width"):
		return true
	return _is_number(dicRoad.width) and float(dicRoad.width) >= VC2_TRACK_WIDE.x and float(dicRoad.width) <= VC2_TRACK_WIDE.y


static func _apart_is_good(dicRoad: Dictionary, intCount: int) -> bool:
	if not dicRoad.has("apart"):
		return true
	return dicRoad.apart is Array and (dicRoad.apart as Array).size() == intCount \
			and (dicRoad.apart as Array).all(func(varOne: Variant) -> bool: return _is_number(varOne) and float(varOne) >= 0.0 and float(varOne) <= 20.0)


## Every street is a whole road of its own here, and no junction has a main road that goes straight on.
func _plan_streets() -> void:
	bolStreets = true
	for dicFrom: Dictionary in dicStreets.nodes as Array:
		var dicNode: Dictionary = {"name": str(dicFrom.name), "at": Vector3(float(dicFrom.x), float(dicFrom.y), float(dicFrom.z)), "street": true}
		if dicFrom.has("end"):
			dicNode["end"] = true
			if dicFrom.has("closed"):
				dicNode["closed"] = float(dicFrom.closed)
		else:
			dicNode["turn"] = float(dicFrom.turn)
			if dicFrom.get("gap") is bool:
				dicNode["gap"] = dicFrom.gap
			if dicFrom.get("lights") is bool:
				dicNode["lights"] = dicFrom.lights
		if dicFrom.has("round"):
			dicNode["round"] = str(dicFrom.round)
			if dicFrom.has("size"):
				dicNode["size"] = float(dicFrom.size)
			if dicFrom.get("monument") is bool:
				dicNode["monument"] = dicFrom.monument
		arrNodes.append(dicNode)
	for dicFrom: Dictionary in dicStreets.roads as Array:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.strName = str(dicFrom.name)
		objRoad.intFrom = int(dicFrom.from)
		objRoad.intTo = int(dicFrom.to)
		objRoad.fltStep = float(dicFrom.step)
		objRoad.bolLane = bool(dicFrom.lane)
		objRoad.intRank = int(dicFrom.rank) if _is_number(dicFrom.get("rank")) else -1 # (Not in older files.)
		objRoad.intWhole = arrRoads.size()
		var intCount: int = int(dicFrom.count)
		var intFirst: int = int(dicFrom.first) * 3
		objRoad.vc3Points.resize(intCount)
		for intPoint: int in intCount:
			var intAt: int = intFirst + intPoint * 3
			objRoad.vc3Points[intPoint] = Vector3(float(intPoints[intAt]), float(intPoints[intAt + 1]), float(intPoints[intAt + 2])) * 0.001
		for varBeside: Variant in dicFrom.beside as Array:
			objRoad.intLooks.append(DIC_BESIDE.get(str(varBeside), -1))
		objRoad.fltApart = _apart(dicFrom)
		_read_lanes(objRoad, dicFrom)
		_read_priority(objRoad, dicFrom)
		_read_bridges(objRoad, dicFrom)
		if objRoad.intLooks.is_empty():
			objRoad.intLooks.append(-1)
		arrRoads.append(objRoad)


## Why the streets can't be used, or "". intNumbers is how many there are in the list of their points.
static func streets_fault(varStreets: Variant, intNumbers: int) -> String:
	if not varStreets is Dictionary or intNumbers % 3 != 0:
		return "its streets are damaged"
	var dicFrom: Dictionary = varStreets
	for strList: String in ["starts", "nodes", "roads"]:
		if not dicFrom.get(strList) is Array or (dicFrom[strList] as Array).size() > INT_MOST * 5:
			return "its streets are damaged"
	for varStart: Variant in dicFrom.starts as Array:
		if not varStart is Dictionary or not varStart.has("name") or not _is_number(varStart.get("x")) or not _is_number(varStart.get("z")) or varStart.get("way") == null or not _place_is_good(varStart.get("way")):
			return "one of its starts is damaged"
	var intMet: PackedInt32Array = PackedInt32Array()
	intMet.resize((dicFrom.nodes as Array).size())
	for varRoad: Variant in dicFrom.roads as Array:
		if not varRoad is Dictionary or not _street_is_good(varRoad as Dictionary, dicFrom.nodes as Array, intNumbers):
			return "one of its streets is damaged"
		intMet[int(varRoad.from)] += 1
		intMet[int(varRoad.to)] += 1
	for intNode: int in intMet.size():
		var varNode: Variant = dicFrom.nodes[intNode]
		if not varNode is Dictionary or varNode.has("trunk") or not _node_is_good(varNode as Dictionary, [] as Array[int]) or intMet[intNode] < (1 if varNode.has("end") else 2) \
				or (varNode.has("closed") and not _is_number(varNode.closed)) or not (varNode.has("end") or (float(varNode.turn) > 1.0 and float(varNode.turn) < 200.0)):
			return "one of its junctions is damaged"
	return ""


static func _street_is_good(dicRoad: Dictionary, arrNodesIn: Array, intNumbers: int) -> bool:
	for strKey: String in ["from", "to", "first", "count", "step"]:
		if not _is_number(dicRoad.get(strKey)):
			return false
	if not (dicRoad.has("name") and dicRoad.get("lane") is bool and dicRoad.get("beside") is Array):
		return false
	return _is_index(dicRoad.from, arrNodesIn.size()) and _is_index(dicRoad.to, arrNodesIn.size()) and int(dicRoad.from) != int(dicRoad.to) \
			and arrNodesIn[int(dicRoad.from)] is Dictionary and not (arrNodesIn[int(dicRoad.from)] as Dictionary).has("end") \
			and float(dicRoad.step) > 0.5 and int(dicRoad.first) >= 0 and int(dicRoad.count) >= INT_LEAST_POINTS and int(dicRoad.count) <= INT_MOST \
			and (int(dicRoad.first) + int(dicRoad.count)) * 3 <= intNumbers and _apart_is_good(dicRoad, int(dicRoad.count)) and _lanes_are_good(dicRoad) and _bridges_are_good(dicRoad)


## Why a course can't be used, or "".
static func fault(varCourse: Variant) -> String:
	if not varCourse is Dictionary:
		return "its roads are damaged"
	var dicFrom: Dictionary = varCourse
	for strList: String in ["nodes", "roads", "routes"]:
		if not dicFrom.get(strList) is Array or (dicFrom[strList] as Array).size() > INT_MOST:
			return "its roads are damaged"
	var arrPoints: Array[int] = []
	for varRoad: Variant in dicFrom.roads as Array:
		if not varRoad is Dictionary or not _road_is_good(varRoad as Dictionary, (dicFrom.nodes as Array).size()):
			return "one of its roads is damaged"
		@warning_ignore("integer_division") # Three numbers a point, checked above.
		arrPoints.append((varRoad.line as Array).size() / 3)
	for varNode: Variant in dicFrom.nodes as Array:
		if not varNode is Dictionary or not _node_is_good(varNode as Dictionary, arrPoints):
			return "one of its junctions is damaged"
	for varRoute: Variant in dicFrom.routes as Array:
		if not varRoute is Dictionary or not varRoute.get("roads") is Array or not varRoute.has("name") or not _route_is_good(varRoute.roads as Array, dicFrom.roads as Array) or not _place_is_good(varRoute.get("start")) or not _place_is_good(varRoute.get("pit")) or not _places_are_good(varRoute.get("banked")):
			return "one of its routes is damaged"
	return ""


static func _is_number(varValue: Variant) -> bool:
	return (varValue is float or varValue is int) and is_finite(float(varValue)) and absf(float(varValue)) < 1.0e6


static func _is_index(varValue: Variant, intCount: int) -> bool:
	return _is_number(varValue) and float(varValue) >= 0.0 and int(varValue) < intCount


static func _road_is_good(dicRoad: Dictionary, intNodes: int) -> bool:
	if not (dicRoad.get("line") is Array and dicRoad.get("beside") is Array and dicRoad.has("name") and _is_number(dicRoad.get("step"))):
		return false
	var arrLine: Array = dicRoad.line
	return _is_index(dicRoad.get("from"), intNodes) and _is_index(dicRoad.get("to"), intNodes) and int(dicRoad.from) != int(dicRoad.to) \
			and float(dicRoad.step) > 0.5 and arrLine.size() % 3 == 0 and arrLine.size() >= INT_LEAST_POINTS * 3 and arrLine.size() <= INT_MOST * 3 and arrLine.all(_is_number) \
			and _apart_is_good(dicRoad, floori(float(arrLine.size()) / 3.0)) and _lanes_are_good(dicRoad) and _bridges_are_good(dicRoad) and _track_is_good(dicRoad)


static func _node_is_good(dicNode: Dictionary, arrPoints: Array[int]) -> bool:
	for strKey: String in ["x", "y", "z"]:
		if not _is_number(dicNode.get(strKey)):
			return false
	if not dicNode.has("name") or (not dicNode.has("end") and not _is_number(dicNode.get("turn"))):
		return false
	if dicNode.has("round") and (not RoadJunction.ARR_ROUNDS.has(str(dicNode.round)) or (str(dicNode.round) == "large" and not _is_number(dicNode.get("size")))):
		return false
	if not dicNode.has("trunk"):
		return true
	return _is_index(dicNode.trunk, arrPoints.size()) and _is_number(dicNode.get("side")) and _is_index(dicNode.get("point"), arrPoints[int(dicNode.trunk)] - 1) and int(dicNode.point) > 0


## Where the start and finish stand, or a racetrack's pit lane (x, z), if the file says so.
static func _place_is_good(varPlace: Variant) -> bool:
	return varPlace == null or (varPlace is Array and (varPlace as Array).size() == 2 and (varPlace as Array).all(_is_number))


## Where a racetrack's banked bends are, if the file says so.
static func _places_are_good(varPlaces: Variant) -> bool:
	return varPlaces == null or (varPlaces is Array and (varPlaces as Array).all(func(varPlace: Variant) -> bool: return varPlace is Array and _place_is_good(varPlace)))


## Each road begins where the last one ended, all the way round.
static func _route_is_good(arrWay: Array, arrAll: Array) -> bool:
	if arrWay.size() < 2:
		return false
	var intEnds: PackedInt32Array = PackedInt32Array()
	for varRoad: Variant in arrWay:
		if not _is_number(varRoad):
			return false
		var intRoad: int = int(varRoad) if float(varRoad) >= 0.0 else -int(varRoad) - 1
		if intRoad >= arrAll.size():
			return false
		var dicRoad: Dictionary = arrAll[intRoad]
		intEnds.append_array([int(dicRoad.from), int(dicRoad.to)] if float(varRoad) >= 0.0 else [int(dicRoad.to), int(dicRoad.from)])
	for intAt: int in range(1, intEnds.size(), 2):
		if intEnds[intAt] != intEnds[(intAt + 1) % intEnds.size()]:
			return false
	return true
