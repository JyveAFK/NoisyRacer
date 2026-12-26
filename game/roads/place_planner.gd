class_name PlacePlanner
extends RoadPlanner
## The roads of a real place, in place of RoadPlanner's invented ones. NoisyMapMaker has worked them out
## already (its course.py): smooth, straight and level where they meet, evenly spaced points. This only
## turns them into the same nodes and roads that RoadPlanner gives.
##
## Drop it in: you don't; PlaceSettings hands one to RoadNet.fetch(). fault() says what is wrong with
## the "course" of a map file, before anything is built from it.

## What the file says stands beside a road, as the kind of stretch it becomes; "open" is up to the land.
const DIC_BESIDE: Dictionary[String, RoadSides.Kind] = {"terraces": RoadSides.Kind.TOWN, "houses": RoadSides.Kind.ESTATE, "few": RoadSides.Kind.VILLAGE}
## Fewer points than this is no road, and the most there can be of nodes, of roads and of points in one.
const INT_LEAST_POINTS: int = 8
const INT_MOST: int = 20000

var dicCourse: Dictionary = {}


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
	for dicFrom: Dictionary in dicCourse.nodes as Array:
		var dicNode: Dictionary = {"name": str(dicFrom.name), "at": Vector3(float(dicFrom.x), float(dicFrom.y), float(dicFrom.z))}
		if dicFrom.has("end"):
			dicNode["end"] = true
		for strKey: String in ["turn", "size", "side"]:
			if dicFrom.has(strKey):
				dicNode[strKey] = float(dicFrom[strKey])
		if dicFrom.has("round"):
			dicNode["round"] = str(dicFrom.round)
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
		arrRoads.append(objRoad)
	_cut()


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
		if not varRoute is Dictionary or not varRoute.get("roads") is Array or not varRoute.has("name") or not _route_is_good(varRoute.roads as Array, dicFrom.roads as Array) or not _start_is_good(varRoute.get("start")):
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
			and float(dicRoad.step) > 0.5 and arrLine.size() % 3 == 0 and arrLine.size() >= INT_LEAST_POINTS * 3 and arrLine.size() <= INT_MOST * 3 and arrLine.all(_is_number)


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


## Where the start and finish stand (x, z), if the file says so.
static func _start_is_good(varStart: Variant) -> bool:
	return varStart == null or (varStart is Array and (varStart as Array).size() == 2 and (varStart as Array).all(_is_number))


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
