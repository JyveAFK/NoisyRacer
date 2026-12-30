class_name LakePlanner
extends RoadPlanner
## Lays out the roads round a giant lake (LakeSettings): a road close along the water all the way round, roads that leave it to
## swing high over the hills and come back, and one over the island, in by a causeway and out by a bridge. A long lake has a bridge at
## its narrows as well. Villages stand by the water, on the hill roads and on the island, and the town is on the shore.
##
## Drop it in: you don't; LakeSettings.new_planner() gives one to RoadNet. Everything from a way over the land to a finished road is
## RoadPlanner's.
## The roads are numbered: the shore's first, in the order of ring(), then those over the water, then those over the hills. A hill
## road that no good way is found for is left out, with its lap.
## Change what it gives for the same lake and you must raise LakeSettings.INT_LAKE_VERSION.

const STR_SHORE: String = "Shore road"
const STR_ISLAND: String = "Island road"
const STR_NARROWS: String = "Narrows bridge"
## Every hill road, the village on it and its lap. The first is the one behind the town.
const ARR_HILLS: Array[Array] = [
	["Fell road", "Fell village", "Town and fell lap"],
	["Moor road", "Moor village", "Moor lap"],
	["Glen road", "Glen village", "Glen lap"],
]
## Going round: the place, and how high it may be (m). Where they are is in ring().
const ARR_ROUND: Array[Array] = [["Mill village", 60.0], ["Alder junction", 60.0], ["Lake town", 40.0], ["Reed village", 60.0], ["Birch junction", 60.0], ["Heron village", 60.0], ["Causeway junction", 40.0], ["Island junction", 40.0]]
const ARR_LONG: Array[Array] = [["West bridge junction", 40.0], ["Lake town", 40.0], ["Reed village", 60.0], ["Heron village", 60.0], ["Alder junction", 60.0], ["East bridge junction", 40.0], ["Causeway junction", 40.0], ["Mill village", 60.0], ["Birch junction", 60.0], ["Island junction", 40.0]]
## Which places the hill roads go between, the town's first, and where the roundabouts are.
const ARR_HILLS_ROUND: Array[Vector2i] = [Vector2i(2, 3), Vector2i(0, 1), Vector2i(4, 5)]
const ARR_HILLS_LONG: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4), Vector2i(7, 8)]
const ARR_ROUND_ROUND: Array[Array] = [[7, "large"], [5, "small"]]
const ARR_ROUND_LONG: Array[Array] = [[6, "large"], [3, "small"]]

## The shore road keeps about this far from the water (m), and a bend in it never comes nearer than the second.
const FLT_BESIDE: float = 100.0
const FLT_NEAREST: float = 50.0
## The middle of a town or village by the shore is no nearer to the water than this (m), nor much further.
const FLT_PLACES: float = 230.0
## Where a hill road's highest point is looked for: metres behind the shore, metres up, and how many are tried at most.
const VC2_HILL_ROUND: Vector2 = Vector2(1900.0, 4300.0)
const VC2_HILL_LONG: Vector2 = Vector2(1100.0, 3900.0)
const VC2_HILL_UP: Vector2 = Vector2(105.0, 390.0)
const INT_HILL_TRIES: int = 16
## One with a deeper cutting than this (m) is left out.
const FLT_WORST_HILL: float = 28.0
## Two roads stay this far apart, and more where one is higher, up to the second; nearer than the third to a place where both
## begin they need not (m). And no corner is tighter than the last.
const FLT_APART: float = 26.0
const FLT_APART_MOST: float = 60.0
const FLT_APART_FROM: float = 75.0
const FLT_NO_TIGHTER: float = 15.0
## No way over the hills is much longer than the shore between the same places (times).
const FLT_LONGEST: float = 3.4
## A bridge's middle is this much higher than its ends (m), and it climbs over this length.
const FLT_ARCH: float = 5.5
const FLT_ARCH_LONG: float = 130.0

enum Way { SHORE, WATER, HILL }

var _resLake: LakeSettings
var _intShores: int = 0
var _intHills: int = 0
## For every point of the grid what it costs to go there: on the shore road, and into the hills.
var _fltShore: PackedFloat32Array = PackedFloat32Array()
var _fltHill: PackedFloat32Array = PackedFloat32Array()
var _enmCosts: Way = Way.WATER
## Points beside roads that are there already, where others may not run along.
var _dicTaken: Dictionary[int, bool] = {}
## It is a place by the shore that is being looked for.
var _bolByWater: bool = false
## The top of the hill road being laid.
var _vc2Top: Vector2 = Vector2.INF
## The road that is being laid, and how many ways were tried for it already.
var _intLaying: int = 0
var _intTried: int = 0


# ---------------------------------------------------------------- what is where

## The places going round, as LakeSettings.shore_spot() wants them.
static func ring(resLake: LakeSettings) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	if resLake.bolLong:
		var fltWay: float = resLake.fltWay
		var fltFrom: float = resLake.vc2Narrows.y
		var fltIsland: float = resLake.vc2Island.y
		var fltFar: float = (resLake.fltLongHalf - absf(fltFrom)) * fltWay # From the narrows to that end.
		var fltNear: float = -fltWay * (resLake.fltLongHalf - absf(fltIsland)) # From the island to the other.
		for vc2One: Vector2 in [Vector2(-1.0, fltFrom), Vector2(-1.0, fltFrom + fltFar * 0.22), Vector2(-1.0, fltFrom + fltFar * 0.78), Vector2(1.0, fltFrom + fltFar * 0.78), Vector2(1.0, fltFrom + fltFar * 0.22), Vector2(1.0, fltFrom),
				Vector2(1.0, fltIsland), Vector2(1.0, fltIsland + fltNear * 0.2), Vector2(1.0, fltIsland + fltNear * 0.8), Vector2(-1.0, fltIsland)]:
			vc2Out.append(vc2One)
		return vc2Out
	const FLT_ASIDE: float = 0.23 # From the way to the island to its two junctions (radians).
	for intPlace: int in 6:
		vc2Out.append(Vector2(FLT_ASIDE + (TAU - FLT_ASIDE * 2.0) * (float(intPlace) + 1.0) / 7.0, 0.0))
	vc2Out.append(Vector2(-FLT_ASIDE, 0.0))
	vc2Out.append(Vector2(FLT_ASIDE, 0.0))
	return vc2Out


static func town_place(resLake: LakeSettings) -> Vector2:
	return ring(resLake)[1 if resLake.bolLong else 2]


## The first of the hill roads, by its number.
static func view_road_of(resLake: LakeSettings) -> int:
	return ARR_LONG.size() + 2 if resLake.bolLong else ARR_ROUND.size() + 1


## The laps such a lake can have, for a list of them before it is made. It may lack one of the hills'.
static func lap_names(bolLong: bool) -> Array[String]:
	var arrOut: Array[String] = [str(ARR_HILLS[0][2]), "Island lap", "Shore lap", "Grand lap", str(ARR_HILLS[1][2]), str(ARR_HILLS[2][2])]
	if bolLong:
		arrOut.append_array(["Far end lap", "Near end lap"] as Array[String])
	return arrOut


func _make_laps(arrHills: Array[Vector3i]) -> void:
	var intIslandRoad: int = _intShores
	var arrNames: Array[String] = lap_names(_resLake.bolLong)
	var arrShore: Array = [arrNames[2]]
	var arrGrand: Array = [arrNames[3]]
	for intPlace: int in _intShores:
		arrShore.append(intPlace)
		var intOver: int = arrHills.find_custom(func(vc3iHill: Vector3i) -> bool: return vc3iHill.y == intPlace)
		arrGrand.append(arrHills[intOver].x if intOver >= 0 else intPlace)
	var arrIsland: Array = [arrNames[1], 6, -intIslandRoad - 1]
	if _resLake.bolLong: # Over the bridge at the narrows and back over the island.
		arrIsland = [arrNames[1], intIslandRoad + 1, 5, intIslandRoad, 9]
	var arrOver: Array[Array] = []
	for vc3iHill: Vector3i in arrHills: # Up over the hills, and back along the water.
		arrOver.append([ARR_HILLS[vc3iHill.z][2], vc3iHill.x, -vc3iHill.y - 1])
	if not arrOver.is_empty():
		arrRoutes.append(arrOver[0])
	arrRoutes.append_array([arrIsland, arrShore])
	if not arrHills.is_empty():
		arrRoutes.append(arrGrand)
	arrRoutes.append_array(arrOver.slice(1))
	if _resLake.bolLong:
		arrRoutes.append([arrNames[6], 0, 1, 2, 3, 4, -intIslandRoad - 2])
		arrRoutes.append([arrNames[7], 7, 8, -intIslandRoad - 1, 6]) # (It could not start at a roundabout.)


# ---------------------------------------------------------------- the plan

func plan(resFrom: IslandSettings) -> void:
	_resLake = resFrom as LakeSettings
	_fltFromWater = FLT_PLACES
	_begin(resFrom)
	_make_costs()
	var bolLong: bool = _resLake.bolLong
	var arrPlaces: Array[Array] = ARR_LONG if bolLong else ARR_ROUND
	_intShores = arrPlaces.size()
	var vc2Ring: PackedVector2Array = ring(_resLake)
	var vc2Inland: PackedVector2Array = PackedVector2Array()
	for intPlace: int in _intShores:
		var arrSpot: Array[Vector2] = _resLake.shore_spot(vc2Ring[intPlace])
		_add_node(str(arrPlaces[intPlace][0]), arrSpot[0] + arrSpot[1] * 300.0, float(arrPlaces[intPlace][1]))
		vc2Inland.append(arrSpot[1])
	for arrRound: Array in ARR_ROUND_LONG if bolLong else ARR_ROUND_ROUND:
		arrNodes[int(arrRound[0])]["round"] = arrRound[1]
		if str(arrRound[1]) == "large":
			arrNodes[int(arrRound[0])]["turn"] = RoadJunction.turn_for(RoadJunction.FLT_LARGE)
	# From, to, name, how twisty.
	var arrPlan: Array[Array] = []
	for intPlace: int in _intShores:
		arrPlan.append([intPlace, (intPlace + 1) % _intShores, STR_SHORE, 30.0])
	arrPlan.append([6, 9 if bolLong else 7, STR_ISLAND, 20.0])
	if bolLong:
		arrPlan.append([0, 5, STR_NARROWS, 20.0])
	var intFirstHill: int = arrPlan.size()
	var arrHillsAt: Array[Vector2i] = ARR_HILLS_LONG if bolLong else ARR_HILLS_ROUND
	for intHill: int in arrHillsAt.size():
		arrPlan.append([arrHillsAt[intHill].x, arrHillsAt[intHill].y, ARR_HILLS[intHill][0], 26.0])
	_aim_stubs(arrPlan)
	for intRoad: int in intFirstHill:
		_use_costs(Way.SHORE if intRoad < _intShores else Way.WATER)
		var arrOne: Array = arrPlan[intRoad]
		var objRoad: RoadLine = _lay_best(int(arrOne[0]), int(arrOne[1]), str(arrOne[2]), float(arrOne[3]), 8)
		arrRoads.append(objRoad)
		if intRoad < _intShores:
			_keep_clear(objRoad)
	_use_costs(Way.HILL)
	var arrHills: Array[Vector3i] = [] # Its number, the shore road it leaves and comes back to, and which it is.
	for intHill: int in arrHillsAt.size():
		var vc2iEnds: Vector2i = arrHillsAt[intHill]
		for intNode: int in [vc2iEnds.x, vc2iEnds.y]: # (Its own number is lower where one before it was left out.)
			_dicStubs[intNode][arrRoads.size()] = _dicStubs[intNode][intFirstHill + intHill]
		var objRoad: RoadLine = _lay_hill(vc2iEnds, vc2Inland[vc2iEnds.x] + vc2Inland[vc2iEnds.y], arrPlan[intFirstHill + intHill])
		if objRoad == null:
			print("[LakePlanner] no good way for %s" % ARR_HILLS[intHill][0])
			continue
		arrHills.append(Vector3i(arrRoads.size(), vc2iEnds.x, intHill))
		arrRoads.append(objRoad)
		_keep_clear(objRoad)
	_intHills = arrHills.size()
	_intWholeRoads = arrRoads.size()
	_intEstateRoad = 1 if bolLong else 2
	_add_villages(arrHills)
	_rngLane.seed = hash([resIsland.seed, "lanes"])
	for objRoad: RoadLine in arrRoads:
		_remember(objRoad)
	_add_estate()
	for intRoad: int in _intWholeRoads:
		_add_lanes(intRoad)
	_cut()
	_make_laps(arrHills)


## The village on the island and those on the hill roads, where the road is level and the land open.
func _add_villages(arrHills: Array[Vector3i]) -> void:
	_add_village("Island village", _intShores, func(vc3At: Vector3) -> float: return 0.0 if _resLake.on_island(Vector2(vc3At.x, vc3At.z)) and _resLake.inland(vc3At.x, vc3At.z) > 150.0 else INF)
	for vc3iHill: Vector3i in arrHills:
		var objRoad: RoadLine = arrRoads[vc3iHill.x]
		_add_village(str(ARR_HILLS[vc3iHill.z][1]), vc3iHill.x, func(vc3At: Vector3) -> float: return _hill_village_cost(vc3At, [node_at(objRoad.intFrom), node_at(objRoad.intTo)]))


## Well up from the lake, below the open moor, and clear of the places by the water.
func _hill_village_cost(vc3At: Vector3, arrEnds: Array[Vector2]) -> float:
	var fltCost: float = maxf(80.0 - vc3At.y, 0.0) * 0.05 + maxf(vc3At.y - 215.0, 0.0) * 0.05
	for vc2End: Vector2 in arrEnds:
		fltCost += maxf(1300.0 - vc2End.distance_to(Vector2(vc3At.x, vc3At.z)), 0.0) * 0.004
	return fltCost


func _add_village(strName: String, intRoad: int, cbCost: Callable) -> void:
	var objRoad: RoadLine = arrRoads[intRoad]
	var intAround: int = roundi(RoadSides.FLT_VILLAGE * 0.7 / objRoad.fltStep)
	var fltBest: float = INF
	var intBest: int = -1
	for intPoint: int in range(intAround, objRoad.vc3Points.size() - intAround, 12):
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		var fltCost: float = float(cbCost.call(vc3At))
		if fltCost > 1.0e6:
			continue
		var fltSlope: float = absf(objRoad.vc3Points[intPoint + intAround].y - objRoad.vc3Points[intPoint - intAround].y) / (float(intAround) * 2.0 * objRoad.fltStep)
		for fltOut: float in [40.0, 90.0]:
			for fltTurn: float in [0.0, PI * 0.5, PI, PI * 1.5]:
				var vc2Off: Vector2 = Vector2.from_angle(fltTurn) * fltOut
				fltSlope += absf(_ground(Vector2(vc3At.x, vc3At.z) + vc2Off) - vc3At.y) / fltOut * 0.25
		fltCost += fltSlope * 8.0 + _spot_cost(Vector2(vc3At.x, vc3At.z))
		if fltCost < fltBest:
			fltBest = fltCost
			intBest = intPoint
	if intBest >= 0:
		arrNodes.append({"name": strName, "at": objRoad.vc3Points[intBest], "end": true, "place": true})


func _add_node(strName: String, vc2Wanted: Vector2, fltHighest: float) -> void:
	_bolByWater = true
	super._add_node(strName, vc2Wanted, fltHighest)
	_bolByWater = false


## No place in a wood: there would be no room for its houses.
func _spot_cost(vc2At: Vector2) -> float:
	var fltCost: float = smoothstep(0.38, 0.48, _resLake.moisture(vc2At.x, vc2At.y)) * 1.2
	return fltCost + maxf(_resLake.inland(vc2At.x, vc2At.y) - FLT_PLACES - 120.0, 0.0) * 0.005 if _bolByWater else fltCost


## The road over the island leaves for it, those over the hills go inland, and along the shore it is the next place on it.
func _goal(arrRoad: Array, intNode: int, intOther: int) -> Vector2:
	var strName: String = str(arrRoad[2])
	if strName == STR_ISLAND:
		return _resLake.vc2Island
	if strName == STR_NARROWS or strName == STR_SHORE:
		return node_at(intOther)
	var vc2Along: Vector2 = node_at(intOther) - node_at(intNode)
	var vc2In: Vector2 = vc2Along.orthogonal()
	var vc2Off: Vector2 = vc2In.normalized() * 600.0
	if _resLake.inland(node_at(intNode).x + vc2Off.x, node_at(intNode).y + vc2Off.y) < _resLake.inland(node_at(intNode).x - vc2Off.x, node_at(intNode).y - vc2Off.y):
		vc2In = -vc2In
	return node_at(intNode) + vc2Along * 0.4 + vc2In


func _is_winding(_strName: String) -> bool:
	return false


# ---------------------------------------------------------------- the ways

func _make_costs() -> void:
	_fltShore.resize(_intWide * _intLong)
	_fltHill.resize(_intWide * _intLong)
	for intAt: int in _objStar.get_point_ids():
		var vc3At: Vector3 = _objStar.get_point_position(intAt)
		var fltIn: float = _resLake.inland(vc3At.x, vc3At.z)
		var fltWander: float = maxf(_nseWander.get_noise_2d(vc3At.x, vc3At.z), 0.0)
		_fltShore[intAt] = 1.0 + fltWander * 0.8 + clampf(absf(fltIn - FLT_BESIDE) / 80.0, 0.0, 8.0)
		# Into the hills: away from the water, and rather through woods than past them.
		var fltWood: float = 0.0 if _resLake.moisture(vc3At.x, vc3At.z) > RoadSides.FLT_WOOD else 0.5
		_fltHill[intAt] = 1.0 + fltWander * 1.4 + fltWood + smoothstep(900.0, 300.0, fltIn) * 2.0
		if _resLake.on_island(Vector2(vc3At.x, vc3At.z)):
			_objStar.set_point_disabled(intAt)


func _use_costs(enmWay: Way) -> void:
	if enmWay == _enmCosts or enmWay == Way.WATER:
		return
	_enmCosts = enmWay
	var fltCosts: PackedFloat32Array = _fltShore if enmWay == Way.SHORE else _fltHill
	for intAt: int in _objStar.get_point_ids():
		if not _dicTaken.has(intAt):
			_objStar.set_point_weight_scale(intAt, fltCosts[intAt])


func _keep_clear(objRoad: RoadLine) -> void:
	super._keep_clear(objRoad)
	for intPoint: int in range(0, objRoad.vc3Points.size(), 12):
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		var intU: int = roundi((vc3At.x + IslandMap.FLT_HALF_X) / FLT_GRID)
		var intV: int = roundi((vc3At.z + IslandMap.FLT_HALF_Z) / FLT_GRID)
		for intDown: int in range(-2, 3):
			for intOver: int in range(-2, 3):
				var intAt: int = (intV + intDown) * _intWide + intU + intOver
				if _objStar.has_point(intAt) and _objStar.get_point_weight_scale(intAt) >= 40.0:
					_dicTaken[intAt] = true


func _way_for(objRoad: RoadLine, vc2From: Vector2, vc2To: Vector2) -> PackedVector2Array:
	if objRoad.strName == STR_ISLAND:
		return _over_the_island(vc2From, vc2To)
	if objRoad.strName == STR_NARROWS:
		return _dots(PackedVector2Array([vc2From, vc2To]))
	var dicWere: Dictionary[int, float] = _bar_stubs(objRoad)
	var vc2Way: PackedVector2Array = _over_the_hills(vc2From, vc2To) if _vc2Top.is_finite() else super._way_for(objRoad, vc2From, vc2To)
	for intAt: int in dicWere:
		_objStar.set_point_weight_scale(intAt, dicWere[intAt])
	return vc2Way


## Keeps a road out of where the others leave the two places it joins. Gives what the ground there cost before.
func _bar_stubs(objRoad: RoadLine) -> Dictionary[int, float]:
	var dicWere: Dictionary[int, float] = {}
	for intNode: int in [objRoad.intFrom, objRoad.intTo]:
		var vc2Own: Vector2 = _dicStubs[intNode][_intLaying]
		for intOther: int in _dicStubs[intNode]:
			var vc2Out: Vector2 = _dicStubs[intNode][intOther]
			if vc2Out.is_equal_approx(vc2Own):
				continue
			for fltOut: float in [190.0, 320.0, 450.0, 580.0]:
				var vc2At: Vector2 = node_at(intNode) + vc2Out * fltOut
				var intU: int = roundi((vc2At.x + IslandMap.FLT_HALF_X) / FLT_GRID)
				var intV: int = roundi((vc2At.y + IslandMap.FLT_HALF_Z) / FLT_GRID)
				for intDown: int in range(-1, 2):
					for intOver: int in range(-1, 2):
						var intAt: int = (intV + intDown) * _intWide + intU + intOver
						if _objStar.has_point(intAt) and not dicWere.has(intAt) and _grid_at(intU + intOver, intV + intDown).distance_to(vc2At) < 140.0:
							dicWere[intAt] = _objStar.get_point_weight_scale(intAt)
							_objStar.set_point_weight_scale(intAt, maxf(dicWere[intAt], 20.0))
	return dicWere


## Straight over the water to the near side of the island, round over its middle, and off again.
func _over_the_island(vc2From: Vector2, vc2To: Vector2) -> PackedVector2Array:
	var vc2Middle: Vector2 = _resLake.vc2Island
	if _resLake.bolLong:
		return _dots(PackedVector2Array([vc2From, vc2Middle + Vector2(130.0, -190.0), vc2Middle + Vector2(-130.0, 190.0), vc2To]))
	var fltReach: float = _resLake.fltIsland * (1.0 - 0.08 * float(_intTried)) # (A smaller round if the last one met itself.)
	var vc2In: Vector2 = (vc2From - vc2Middle).normalized()
	var vc2Out: Vector2 = (vc2To - vc2Middle).normalized()
	var vc2Far: Vector2 = (-(vc2In + vc2Out) * 0.5 - vc2Middle.normalized() * 0.4).normalized() # The side away from the shore.
	var vc2Aside: Vector2 = vc2Far.orthogonal() * signf(vc2Far.orthogonal().dot(vc2In - vc2Out))
	return _dots(PackedVector2Array([vc2From, vc2Middle + vc2In * 0.62 * fltReach, vc2Middle + (vc2Aside * 0.34 + vc2Far * 0.3) * fltReach,
			vc2Middle + (-vc2Aside * 0.34 + vc2Far * 0.3) * fltReach, vc2Middle + vc2Out * 0.62 * fltReach, vc2To]))


## The same line with a point about every hundred metres.
static func _dots(vc2Corners: PackedVector2Array) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array([vc2Corners[0]])
	for intCorner: int in range(1, vc2Corners.size()):
		var intSteps: int = maxi(roundi(vc2Corners[intCorner].distance_to(vc2Corners[intCorner - 1]) / 100.0), 1)
		for intStep: int in range(1, intSteps + 1):
			vc2Out.append(vc2Corners[intCorner - 1].lerp(vc2Corners[intCorner], float(intStep) / float(intSteps)))
	return vc2Out


## Up to the top and down again another way; empty if there is no gentle one.
func _over_the_hills(vc2From: Vector2, vc2To: Vector2) -> PackedVector2Array:
	var vc2Up: PackedVector2Array = _find_way(vc2From, _vc2Top)
	if vc2Up.is_empty():
		return vc2Up
	var dicWere: Dictionary[int, float] = {}
	for vc2At: Vector2 in vc2Up:
		if vc2At.distance_to(_vc2Top) < 500.0:
			continue
		var intU: int = roundi((vc2At.x + IslandMap.FLT_HALF_X) / FLT_GRID)
		var intV: int = roundi((vc2At.y + IslandMap.FLT_HALF_Z) / FLT_GRID)
		for intDown: int in range(-2, 3):
			for intOver: int in range(-2, 3):
				var intAt: int = (intV + intDown) * _intWide + intU + intOver
				if _objStar.has_point(intAt) and not dicWere.has(intAt):
					dicWere[intAt] = _objStar.get_point_weight_scale(intAt)
					_objStar.set_point_weight_scale(intAt, 14.0)
	var vc2Down: PackedVector2Array = _find_way(_vc2Top, vc2To)
	for intAt: int in dicWere:
		_objStar.set_point_weight_scale(intAt, dicWere[intAt])
	if vc2Down.is_empty():
		return vc2Down
	vc2Up.append_array(vc2Down.slice(1))
	return vc2Up


## The best of a few ways over the hills behind this part of the shore, or null.
func _lay_hill(vc2iEnds: Vector2i, vc2In: Vector2, arrRoad: Array) -> RoadLine:
	var vc2A: Vector2 = node_at(vc2iEnds.x)
	var vc2B: Vector2 = node_at(vc2iEnds.y)
	var vc2Reach: Vector2 = VC2_HILL_LONG if _resLake.bolLong else VC2_HILL_ROUND
	vc2In = vc2In.normalized()
	# Every spot behind it that is high enough, the best first and none close to another.
	var arrSpots: Array[Vector3] = []
	for intAcross: int in range(-9, 10):
		for intBack: int in 20:
			var vc2At: Vector2 = vc2A.lerp(vc2B, 0.5 + float(intAcross) * 0.045) + vc2In * lerpf(vc2Reach.x, vc2Reach.y, float(intBack) / 19.0)
			var fltUp: float = _ground(vc2At)
			if fltUp < VC2_HILL_UP.x or fltUp > VC2_HILL_UP.y or _resLake.inland(vc2At.x, vc2At.y) < vc2Reach.x * 0.8:
				continue
			var fltSlope: float = 0.0
			for intLook: int in 4:
				fltSlope = maxf(fltSlope, absf(_ground(vc2At + Vector2.from_angle(TAU * float(intLook) / 4.0) * 130.0) - fltUp) / 130.0)
			arrSpots.append(Vector3(vc2At.x, minf(fltUp, 300.0) - fltSlope * 500.0 - absf(float(intAcross)) * 4.0, vc2At.y))
	arrSpots.sort_custom(func(vc3A: Vector3, vc3B: Vector3) -> bool: return vc3A.y > vc3B.y)
	var arrTops: Array[Vector2] = []
	for vc3Spot: Vector3 in arrSpots:
		var vc2Spot: Vector2 = Vector2(vc3Spot.x, vc3Spot.z)
		if arrTops.all(func(vc2Other: Vector2) -> bool: return vc2Other.distance_to(vc2Spot) > 450.0):
			arrTops.append(vc2Spot)
			if arrTops.size() == INT_HILL_TRIES:
				break
	var objBest: RoadLine = null
	var fltBest: float = FLT_WORST_HILL
	var fltShoreLong: float = arrRoads[vc2iEnds.x].length()
	for vc2Top: Vector2 in arrTops:
		_vc2Top = vc2Top
		if _over_the_hills(vc2A, vc2B).is_empty():
			continue
		var objRoad: RoadLine = _lay_best(vc2iEnds.x, vc2iEnds.y, str(arrRoad[2]), float(arrRoad[3]), 5)
		var fltBad: float = _badness(objRoad) + maxf(objRoad.length() / fltShoreLong - FLT_LONGEST, 0.0) * 30.0
		if fltBad < fltBest:
			fltBest = fltBad
			objBest = objRoad
		if fltBest < FLT_DEEPEST:
			break
	_vc2Top = Vector2.INF
	return objBest


## As for the island's roads, but a road that comes too near another, or bends too sharply, is worse than one that is cut deep.
func _lay_best(intFrom: int, intTo: int, strName: String, fltCut: float, intTries: int) -> RoadLine:
	var objBest: RoadLine = null
	var fltBest: float = INF
	for intTry: int in intTries:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.intFrom = intFrom
		objRoad.intTo = intTo
		objRoad.strName = strName
		_intLaying = arrRoads.size()
		_intTried = intTry
		_lay(objRoad, _intLaying, fltCut / float(1 + mini(intTry, 3)), maxi(2 - intTry, 0))
		var fltBad: float = _badness(objRoad)
		if fltBad < fltBest:
			fltBest = fltBad
			objBest = objRoad
		if fltBest < FLT_DEEPEST:
			break
	return objBest


func _badness(objRoad: RoadLine) -> float:
	var fltBad: float = _deepest(objRoad) + maxf(_steepest(objRoad) - FLT_STEEPEST, 0.0) * 600.0
	for intPoint: int in range(2, objRoad.vc3Points.size() - 2):
		if absf(bend(objRoad.vc3Points[intPoint - 2], objRoad.vc3Points[intPoint], objRoad.vc3Points[intPoint + 2])) > 1.0 / FLT_NO_TIGHTER:
			fltBad += 40.0
			break
	if _meets_itself(objRoad):
		fltBad += 80.0
	for objOther: RoadLine in arrRoads:
		if _meets(objRoad, objOther):
			fltBad += 80.0
	return fltBad


## Do two roads come too near each other, away from a place where both begin? The more so, the higher one is above the other.
static func _meets(objA: RoadLine, objB: RoadLine) -> bool:
	var recA: Rect2 = _around(objA).grow(FLT_APART_MOST)
	if not recA.intersects(_around(objB)):
		return false
	var dicHere: Dictionary[Vector2i, PackedInt32Array] = {}
	for bolFind: bool in [false, true]:
		var objRoad: RoadLine = objB if bolFind else objA
		var intEnds: int = floori(FLT_APART_FROM / objRoad.fltStep)
		for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
			var vc3At: Vector3 = objRoad.vc3Points[intPoint]
			if not recA.has_point(Vector2(vc3At.x, vc3At.z)):
				continue
			var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / FLT_APART_MOST), floori(vc3At.z / FLT_APART_MOST))
			if not bolFind:
				var intHere: PackedInt32Array = dicHere.get(vc2iSquare, PackedInt32Array())
				intHere.append(intPoint)
				dicHere[vc2iSquare] = intHere
				continue
			var bolEnd: bool = intPoint < intEnds or intPoint >= objRoad.vc3Points.size() - intEnds
			for intDown: int in range(-1, 2):
				for intOver: int in range(-1, 2):
					for intOther: int in dicHere.get(vc2iSquare + Vector2i(intOver, intDown), PackedInt32Array()):
						if bolEnd and (intOther < intEnds or intOther >= objA.vc3Points.size() - intEnds):
							continue
						var vc3Off: Vector3 = objA.vc3Points[intOther] - vc3At
						if Vector2(vc3Off.x, vc3Off.z).length() < minf(FLT_APART + absf(vc3Off.y) * 3.0, FLT_APART_MOST):
							return true
	return false


static func _around(objRoad: RoadLine) -> Rect2:
	var recAll: Rect2 = Rect2(objRoad.vc3Points[0].x, objRoad.vc3Points[0].z, 0.0, 0.0)
	for vc3At: Vector3 in objRoad.vc3Points:
		recAll = recAll.expand(Vector2(vc3At.x, vc3At.z))
	return recAll


## Does it come back to within a few metres of itself anywhere?
static func _meets_itself(objRoad: RoadLine) -> bool:
	const FLT_SQUARE: float = 30.0
	var dicHere: Dictionary[Vector2i, PackedInt32Array] = {}
	var intApart: int = ceili(100.0 / objRoad.fltStep)
	for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		var vc2iSquare: Vector2i = Vector2i(floori(vc3At.x / FLT_SQUARE), floori(vc3At.z / FLT_SQUARE))
		for intDown: int in range(-1, 2):
			for intOver: int in range(-1, 2):
				for intOther: int in dicHere.get(vc2iSquare + Vector2i(intOver, intDown), PackedInt32Array()):
					var vc3Other: Vector3 = objRoad.vc3Points[intOther]
					if intPoint - intOther > intApart and Vector2(vc3At.x - vc3Other.x, vc3At.z - vc3Other.z).length() < FLT_SQUARE:
						return true
		var intHere: PackedInt32Array = dicHere.get(vc2iSquare, PackedInt32Array())
		intHere.append(intPoint)
		dicHere[vc2iSquare] = intHere
	return false


# ---------------------------------------------------------------- the roads

## The road to the island and the bridge at the narrows: water on both sides of them.
static func is_over_water(objRoad: RoadLine) -> bool:
	return objRoad.strName == STR_ISLAND or objRoad.strName == STR_NARROWS


## Nothing fancy on the causeway and the bridges.
func _add_bends(vc2Way: PackedVector2Array, objRoad: RoadLine) -> PackedVector2Array:
	return vc2Way if is_over_water(objRoad) else super._add_bends(vc2Way, objRoad)


func _add_chicanes(vc2Way: PackedVector2Array, objRoad: RoadLine) -> PackedVector2Array:
	return vc2Way if is_over_water(objRoad) else super._add_chicanes(vc2Way, objRoad)


func _add_jumps(objRoad: RoadLine) -> void:
	if not is_over_water(objRoad):
		super._add_jumps(objRoad)


## Bends stay out of the water.
func _bend_room(vc2Middle: Vector2, vc2Off: Vector2) -> float:
	for fltShare: float in [1.0, 0.6, 0.3]:
		var vc2At: Vector2 = vc2Middle + vc2Off * fltShare
		if _resLake.inland(vc2At.x, vc2At.y) > FLT_NEAREST:
			return fltShare
	return 0.05


## A bank in the water counts from the surface, not from the bed, and a bridge not at all.
func _deepest(objRoad: RoadLine) -> float:
	var fltMost: float = 0.0
	for vc3At: Vector3 in objRoad.vc3Points:
		var fltGround: float = _ground(Vector2(vc3At.x, vc3At.z))
		if fltGround > FLT_DRY or not is_over_water(objRoad):
			fltMost = maxf(fltMost, absf(maxf(fltGround, 0.0) - vc3At.y))
	return fltMost


## Where a hillside begins right behind a junction the road takes longer to come up from its level: never steeper than elsewhere.
func _meet_ends(fltHeights: PackedFloat32Array, fltStep: float, fltLevelA: float, fltLevelB: float, fltFirst: float, fltLast: float) -> PackedFloat32Array:
	var intPoints: int = fltHeights.size()
	for bolSmooth: bool in [false, true]:
		if bolSmooth:
			fltHeights = _smooth(fltHeights, 3)
		for intPoint: int in intPoints:
			for bolFirst: bool in [true, false]:
				var fltIn: float = float(intPoint if bolFirst else intPoints - 1 - intPoint) * fltStep
				var fltLevel: float = fltLevelA if bolFirst else fltLevelB
				var fltEnd: float = fltFirst if bolFirst else fltLast
				if bolSmooth:
					fltHeights[intPoint] = lerpf(fltEnd, fltHeights[intPoint], smoothstep(fltLevel - 6.0, fltLevel + 6.0, fltIn))
				else:
					var fltMost: float = maxf(fltIn - fltLevel - 14.0, 0.0) * FLT_STEEPEST * 0.9
					fltHeights[intPoint] = clampf(fltHeights[intPoint], fltEnd - fltMost, fltEnd + fltMost)
	return fltHeights


## The second water that the road to the island crosses has a bridge, or the first; and so has the narrows.
func _set_heights(objRoad: RoadLine) -> void:
	super._set_heights(objRoad)
	if not is_over_water(objRoad):
		return
	var arrWet: Array[Vector2i] = []
	var bolWet: bool = false
	for intPoint: int in objRoad.vc3Points.size():
		var bolHere: bool = _ground(Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z)) < 0.3
		if bolHere and not bolWet:
			arrWet.append(Vector2i(intPoint, intPoint))
		elif bolHere:
			arrWet[-1].y = intPoint
		bolWet = bolHere
	arrWet = arrWet.filter(func(vc2iPart: Vector2i) -> bool: return float(vc2iPart.y - vc2iPart.x) * objRoad.fltStep > 90.0)
	if arrWet.is_empty():
		return
	var vc2iBridge: Vector2i = arrWet[0] if objRoad.strName == STR_NARROWS or (_resLake.seed & 1) == 0 else arrWet[-1]
	var fltLong: float = float(vc2iBridge.y - vc2iBridge.x) * objRoad.fltStep
	for intPoint: int in range(vc2iBridge.x, vc2iBridge.y + 1):
		var fltIn: float = float(mini(intPoint - vc2iBridge.x, vc2iBridge.y - intPoint)) * objRoad.fltStep
		var fltArch: float = FLT_DRY + FLT_ARCH * smoothstep(0.0, minf(FLT_ARCH_LONG, fltLong * 0.5), fltIn)
		objRoad.vc3Points[intPoint].y = -IslandSettings._smooth_min(-objRoad.vc3Points[intPoint].y, -fltArch, maxf(2.0 * smoothstep(0.0, 40.0, fltIn), 0.01)) # (The higher of the two, or a steep way down gets steeper; no step at its ends.)
	objRoad.vc2Bridges = PackedVector2Array([Vector2(vc2iBridge) * objRoad.fltStep])
