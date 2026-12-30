class_name RoadPlanner
extends RefCounted
## Lays out the island's public roads from its seed: picks the places, finds a way between them over
## the land, turns that into straights and corners, adds set pieces and works out the heights.
##
## Drop it in: you don't; RoadNet.fetch() runs plan() on a worker thread and saves what it makes.
## Change what it gives for the same island and you must raise RoadNet.INT_VERSION.

## Squares the way is searched on (m).
const FLT_GRID: float = 128.0
## How much worse a climb is than the flat: higher winds more, and climbs more gently.
const FLT_CLIMB: float = 9.0
## A road leaves a junction dead straight and level this far (m).
const FLT_STUB: float = 70.0
const FLT_LEVEL: float = 32.0
## Steepest road (rise per metre), tightest corner (m).
const FLT_STEEPEST: float = 0.15
const FLT_TIGHTEST: float = 17.0
## Steepest step of the way over the land, before it is smoothed (rise per metre).
const FLT_STEEP_STEP: float = 0.12
## Deepest cutting or highest bank to accept without trying again (m).
const FLT_DEEPEST: float = 18.0
## Most a bend may climb or drop out of its way (m).
const FLT_BEND_RISE: float = 7.0
## Least height above the sea (m).
const FLT_DRY: float = 3.5

## Roads that join two others part of the way along them: name, then the first road's number and the
## share of the way along it, the same for the second, and how twisty. They follow the roads listed in
## plan(), and their ends are places called "<name> A" and "<name> B" for RoadNet.ARR_ROUTES.
const ARR_LINKS: Array[Array] = [
	["Hollow lane", 0, 0.58, 8, 0.5, 22.0],
	["Barley lane", 3, 0.43, 11, 0.42, 30.0],
	["Cross valley road", 9, 0.42, 5, 0.62, 36.0],
	["West hills road", 4, 0.66, 5, 0.3, 30.0],
]
## Where that is no good, places this share of the road's length further along or back are tried.
const FLT_LINK_SHIFT: float = 0.08
## One with more faults than this is left out: see _faults().
const FLT_WORST_LINK: float = 40.0
## The estate: how far along the bay coast road its turning may be, and how long its road is (m).
const INT_ESTATE_ROAD: int = 6
## The roads listed in plan(), before links and side roads.
const INT_WHOLE_ROADS: int = 12
## So many throws of the dice at most: see plan_well().
const INT_TRIES: int = 8
## And so many if all that is wrong is a steep link: other dice seldom help.
const INT_TRIES_SMALL: int = 3
const VC2_ESTATE_AT: Vector2 = Vector2(700.0, 1700.0)
const FLT_ESTATE_LONG: float = 112.0
## How far from the middle of the junction the corners into lanes and into the estate begin (m).
const FLT_LANE_TURN: float = 14.0
const FLT_ESTATE_TURN: float = 15.0
## The two small roundabouts side by side: how far along the bay coast road, how far apart (points of it),
## and how far out their corners begin (m).
const VC2_PAIR_AT: Vector2 = Vector2(210.0, 1100.0)
const INT_PAIR_APART: int = 11
const FLT_PAIR_TURN: float = 16.0
## Where whole roads meet at a roundabout: the place's number and which (RoadJunction.ARR_ROUNDS).
const ARR_ROUND_AT: Array[Array] = [[2, "large"], [6, "large"], [3, "small"], [5, "small"]]
## A turning lane needs this much of the road before and after it (m).
const FLT_LANE_ROOM: float = 135.0
## Metres between side roads in the open, in towns and in villages. None on the high moor.
const VC2_LANES_OPEN: Vector2 = Vector2(850.0, 1700.0)
const VC2_LANES_TOWN: Vector2 = Vector2(230.0, 330.0)
const VC2_LANES_VILLAGE: Vector2 = Vector2(210.0, 300.0)
## How long they are (m): in the open, then where people live.
const VC2_LANE_LONG: Vector2 = Vector2(260.0, 460.0)
const VC2_STREET_LONG: Vector2 = Vector2(130.0, 210.0)
## A lane stays this far from every other road (m).
const FLT_LANE_CLEAR: float = 55.0
const FLT_LANE_STEEPEST: float = 0.09
## Where a side road meets it, the main road is level this much past the turning, and back to what it
## was over the second (m).
const FLT_SPOT_LEVEL: float = 6.0
const FLT_SPOT_EASE: float = 80.0
## Squares to look for roads in (m).
const FLT_NEAR_SQUARE: float = 64.0

var resIsland: IslandSettings
var arrNodes: Array[Dictionary] = []
var arrRoads: Array[RoadLine] = []
## The routes on them, as in RoadNet.ARR_ROUTES. Empty: those.
var arrRoutes: Array[Array] = []
## Where some of them start, by name (x, z). The others start at their first road.
var dicStarts: Dictionary[String, Vector2] = {}
## And where a racetrack wants its pit lane (x, z).
var dicPits: Dictionary[String, Vector2] = {}
## A real place: where a racetrack's banked bends are (x, z).
var vc2Banked: PackedVector2Array = PackedVector2Array()
## These are all the streets of a real place, for free riding (PlacePlanner), without routes; and where a ride may
## start on them: {"name", "at": Vector2, "way": Vector2}.
var bolStreets: bool = false
var arrStarts: Array[Dictionary] = []

## The road out of the town that has the estate, and how many whole roads there are: see INT_ESTATE_ROAD.
var _intEstateRoad: int = INT_ESTATE_ROAD
var _intWholeRoads: int = INT_WHOLE_ROADS
## Which throw of the dice this is: the first gives most seeds good roads. See plan_well().
var intDice: int = 0
## Stop as soon as the main roads are there, if anything is wrong with them.
var bolOnlyGood: bool = false
## What is wrong with the main roads (RoadFaults).
var arrFaults: Array[String] = []
## No place is nearer to the water than this (m).
var _fltFromWater: float = 350.0
var _objStar: AStar3D = AStar3D.new()
var _rngRoad: RandomNumberGenerator = RandomNumberGenerator.new()
var _nseWander: FastNoiseLite = FastNoiseLite.new()
var _intWide: int = 0
var _intLong: int = 0
## Way out of each node for each road: node number -> {road number: direction}.
var _dicStubs: Dictionary = {}
var _rngLane: RandomNumberGenerator = RandomNumberGenerator.new()
## Whole road -> [[point it is cut at, node], ...].
var _dicCuts: Dictionary = {}
## Square -> the points of roads there, seen from above.
var _dicNear: Dictionary = {}


## 1 / radius of the circle through three points seen from above, positive when it turns right.
static func bend(vc3A: Vector3, vc3B: Vector3, vc3C: Vector3) -> float:
	var vc2A: Vector2 = Vector2(vc3B.x - vc3A.x, vc3B.z - vc3A.z)
	var vc2B: Vector2 = Vector2(vc3C.x - vc3B.x, vc3C.z - vc3B.z)
	var fltSides: float = vc2A.length() * vc2B.length() * (vc2A + vc2B).length()
	return 2.0 * vc2A.cross(vc2B) / fltSides if fltSides > 0.0001 else 0.0


## The roads of a seed. If two of its main roads run into each other or one can't be ridden, it tries again with other dice, and if
## none are good takes the best. Slow: for a worker thread.
static func plan_well(resLand: IslandSettings) -> RoadPlanner:
	var intBest: int = 0
	var intLeast: int = RoadFaults.INT_BROKEN * 1000
	var objPlanner: RoadPlanner
	for intThrow: int in INT_TRIES:
		if intThrow >= INT_TRIES_SMALL and intLeast < RoadFaults.INT_POOR:
			break
		objPlanner = _throw(resLand, intThrow, true)
		if objPlanner.arrFaults.is_empty():
			return objPlanner
		print("[RoadPlanner] seed %d, throw %d: %s" % [resLand.seed, intThrow + 1, ", ".join(objPlanner.arrFaults)])
		var intWeight: int = RoadFaults.weight(objPlanner.arrFaults)
		if intWeight < intLeast:
			intLeast = intWeight
			intBest = intThrow
	print("[RoadPlanner] seed %d goes with throw %d" % [resLand.seed, intBest + 1])
	if intLeast >= RoadFaults.INT_BROKEN:
		push_warning("RoadPlanner: no good roads for seed %d" % resLand.seed)
	return _throw(resLand, intBest, false)


static func _throw(resLand: IslandSettings, intThrow: int, bolStopIfBad: bool) -> RoadPlanner:
	var objPlanner: RoadPlanner = resLand.new_planner()
	objPlanner.intDice = intThrow
	objPlanner.bolOnlyGood = bolStopIfBad
	objPlanner.plan(resLand)
	return objPlanner


## Judges the main roads. True: they are no good, and there is no need for the rest.
func _is_given_up() -> bool:
	arrFaults.append_array(RoadFaults.of(arrRoads))
	return bolOnlyGood and not arrFaults.is_empty()


func plan(resFrom: IslandSettings) -> void:
	_begin(resFrom)
	_place_nodes()
	for arrRound: Array in ARR_ROUND_AT:
		arrNodes[int(arrRound[0])]["round"] = arrRound[1]
		if str(arrRound[1]) == "large":
			arrNodes[int(arrRound[0])]["turn"] = RoadJunction.turn_for(RoadJunction.FLT_LARGE)
	# From, to, name, how twisty (metres a corner may cut off the way found: less is twistier).
	var arrPlan: Array[Array] = [
		[0, 2, "Mountain road, south side", 26.0],
		[2, 1, "Mountain road, bay side", 12.0],
		[1, 4, "North road", 45.0],
		[4, 5, "Plain road", 60.0],
		[5, 6, "West coast road", 34.0],
		[6, 0, "Valley road", 40.0],
		[1, 3, "Bay coast road", 26.0],
		[3, 2, "Hill link", 22.0],
		[3, 0, "East coast road", 32.0],
		[0, 7, "South road", 36.0],
		[7, 6, "South-west road", 30.0],
		[5, 1, "North foot road", 34.0],
	]
	_aim_stubs(arrPlan)
	for arrOne: Array in arrPlan:
		arrRoads.append(_lay_best(int(arrOne[0]), int(arrOne[1]), str(arrOne[2]), float(arrOne[3]), 8))
		_keep_clear(arrRoads[-1])
	if _is_given_up():
		return
	_rngLane.seed = hash([resIsland.seed, "lanes"])
	for objRoad: RoadLine in arrRoads:
		_remember(objRoad)
	for arrLink: Array in ARR_LINKS:
		_add_link(arrLink)
	_add_pair()
	_add_estate()
	for intRoad: int in arrPlan.size() + ARR_LINKS.size():
		_add_lanes(intRoad)
	_cut()


## What comes before any road: the dice and the grid that ways are looked for on.
func _begin(resFrom: IslandSettings) -> void:
	resIsland = resFrom
	_rngRoad.seed = hash(Vector2i(resIsland.seed, 9176 + intDice))
	_nseWander.seed = resIsland.seed * 31 + 77 + intDice * 7919
	_nseWander.frequency = 1.0 / 900.0
	_make_grid()


## The next road. Where it would need too deep a cutting, tries again, following the land more closely.
func _lay_best(intFrom: int, intTo: int, strName: String, fltCut: float, intTries: int) -> RoadLine:
	var objBest: RoadLine = null
	for intTry: int in intTries:
		var objRoad: RoadLine = RoadLine.new()
		objRoad.intFrom = intFrom
		objRoad.intTo = intTo
		objRoad.strName = strName
		_lay(objRoad, arrRoads.size(), fltCut / float(1 + mini(intTry, 3)), maxi(2 - intTry, 0))
		if objBest == null or _deepest(objRoad) < _deepest(objBest):
			objBest = objRoad
		if _deepest(objBest) < FLT_DEEPEST:
			break
	return objBest


## Most the road is above or below the land it runs over (m).
func _deepest(objRoad: RoadLine) -> float:
	var fltMost: float = 0.0
	for vc3At: Vector3 in objRoad.vc3Points:
		fltMost = maxf(fltMost, absf(resIsland.natural_height(vc3At.x, vc3At.z) - vc3At.y))
	return fltMost


func _ground(vc2At: Vector2) -> float:
	return resIsland.natural_height(vc2At.x, vc2At.y)


# --- The places ---

func _own(fltX: float, fltAlong: float) -> Vector2:
	return Vector2(fltX, fltAlong).rotated(resIsland.fltTilt)


func _place_nodes() -> void:
	var fltSide: float = signf(resIsland.vc2Bay.rotated(-resIsland.fltTilt).x)
	var fltPeak: float = resIsland.fltPeakAlong
	var fltValley: float = resIsland.fltValleyAlong
	var fltBayAlong: float = resIsland.vc2Bay.rotated(-resIsland.fltTilt).y
	var vc2In: Vector2 = (resIsland.vc2Peak - resIsland.vc2Bay).normalized()
	_add_node("South town", _coast(fltSide, fltValley - 1200.0), 60.0)
	_add_node("Bay town", resIsland.vc2Bay + vc2In * (resIsland.fltBayRadius + 550.0), 60.0)
	var vc2Fork: Vector2 = Vector2(resIsland.vc2Peak.rotated(-resIsland.fltTilt).x + fltSide * 2300.0, fltPeak + 4600.0)
	_add_node("Mountain junction", vc2Fork.rotated(resIsland.fltTilt), 400.0)
	_add_node("Coast village", _coast(fltSide, fltBayAlong + 6200.0), 90.0)
	_add_node("Plain village", _own(fltSide * 1200.0, fltPeak - 8000.0), 60.0)
	_add_node("West village", _coast(-fltSide, fltPeak - 4500.0), 90.0)
	_add_node("West town", _coast(-fltSide, fltValley - 1200.0), 70.0)
	_add_node("South port", _own(0.0, resIsland.vc2HalfSize.y * 0.74), 60.0)


## A spot about 900 m in from the coast on one side, this far along the island.
func _coast(fltSide: float, fltAlong: float) -> Vector2:
	var fltX: float = resIsland.vc2HalfSize.x + 3000.0
	while fltX > 500.0:
		var vc2At: Vector2 = _own(fltX * fltSide, fltAlong)
		if _ground(vc2At) > 3.0 and resIsland.inland(vc2At.x, vc2At.y) > 900.0:
			return vc2At
		fltX -= 50.0
	return _own(500.0 * fltSide, fltAlong)


## Moves the spot to gentle ground nearby.
func _add_node(strName: String, vc2Wanted: Vector2, fltHighest: float) -> void:
	var vc2Best: Vector2 = vc2Wanted
	var fltBest: float = INF
	for intOut: int in 13:
		for intTurn: int in 16:
			var vc2At: Vector2 = vc2Wanted + Vector2.from_angle(TAU * float(intTurn) / 16.0) * float(intOut) * 90.0
			var fltH: float = _ground(vc2At)
			if fltH < 6.0 or resIsland.inland(vc2At.x, vc2At.y) < _fltFromWater:
				continue
			var fltSlope: float = 0.0
			for intLook: int in 8:
				fltSlope = maxf(fltSlope, absf(_ground(vc2At + Vector2.from_angle(TAU * float(intLook) / 8.0) * 110.0) - fltH) / 110.0)
			var fltCost: float = fltSlope * 12.0 + float(intOut) * 0.04 + maxf(fltH - fltHighest, 0.0) * 0.02 + _spot_cost(vc2At)
			if fltCost < fltBest:
				fltBest = fltCost
				vc2Best = vc2At
	arrNodes.append({"name": strName, "at": Vector3(vc2Best.x, maxf(_ground(vc2Best), FLT_DRY + 1.0), vc2Best.y)})


## What else speaks against a place here.
func _spot_cost(_vc2At: Vector2) -> float:
	return 0.0


func node_at(intNode: int) -> Vector2:
	var vc3At: Vector3 = arrNodes[intNode].at
	return Vector2(vc3At.x, vc3At.z)


## Every road leaves its junction towards where it is going, turned until no two are closer than
## about 70 degrees.
func _aim_stubs(arrPlan: Array[Array]) -> void:
	for intNode: int in arrNodes.size():
		var intOut: PackedInt32Array = PackedInt32Array()
		var fltAngles: PackedFloat32Array = PackedFloat32Array()
		for intRoad: int in arrPlan.size():
			var intFrom: int = int(arrPlan[intRoad][0])
			var intTo: int = int(arrPlan[intRoad][1])
			if intNode != intFrom and intNode != intTo:
				continue
			var vc2Goal: Vector2 = _goal(arrPlan[intRoad], intNode, intTo if intNode == intFrom else intFrom)
			intOut.append(intRoad)
			fltAngles.append((vc2Goal - node_at(intNode)).angle())
		var fltLeast: float = minf(deg_to_rad(72.0), TAU / float(maxi(intOut.size(), 1)) * 0.95)
		for intRound: int in 200:
			for intA: int in intOut.size():
				for intB: int in range(intA + 1, intOut.size()):
					var fltApart: float = angle_difference(fltAngles[intA], fltAngles[intB])
					if absf(fltApart) < fltLeast:
						var fltPush: float = (fltLeast - absf(fltApart)) * 0.3 * (1.0 if fltApart >= 0.0 else -1.0)
						fltAngles[intA] -= fltPush
						fltAngles[intB] += fltPush
		var dicOut: Dictionary = {}
		for intOne: int in intOut.size():
			dicOut[intOut[intOne]] = Vector2.from_angle(fltAngles[intOne])
		_dicStubs[intNode] = dicOut


## Where this road is going first as it leaves this node: towards the other end, or its way over the mountain.
func _goal(arrRoad: Array, intNode: int, intOther: int) -> Vector2:
	return resIsland.vc2View if _is_winding(str(arrRoad[2])) and intNode == 1 else node_at(intOther)


## Is it the road down from the mountain, that is S-bends all the way?
func _is_winding(strName: String) -> bool:
	return strName == "Mountain road, bay side"


# --- The way over the land ---

func _make_grid() -> void:
	_intWide = floori(IslandMap.FLT_HALF_X * 2.0 / FLT_GRID) + 1
	_intLong = floori(IslandMap.FLT_HALF_Z * 2.0 / FLT_GRID) + 1
	_objStar.reserve_space(_intWide * _intLong)
	for intV: int in _intLong:
		for intU: int in _intWide:
			var vc2At: Vector2 = _grid_at(intU, intV)
			var fltH: float = _ground(vc2At)
			if fltH < FLT_DRY + 1.0:
				continue
			# Wandering costs, so that a road over open land still has reasons to bend.
			var fltCost: float = 1.0 + maxf(_nseWander.get_noise_2d(vc2At.x, vc2At.y), 0.0) * 1.6
			fltCost += smoothstep(260.0, 60.0, resIsland.inland(vc2At.x, vc2At.y)) * 3.0
			_objStar.add_point(intV * _intWide + intU, Vector3(vc2At.x, fltH * FLT_CLIMB, vc2At.y), fltCost)
	for intV: int in _intLong:
		for intU: int in _intWide:
			var intAt: int = intV * _intWide + intU
			if not _objStar.has_point(intAt):
				continue
			for vc2iWay: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(2, 1), Vector2i(-2, 1), Vector2i(1, 2), Vector2i(-1, 2)]:
				var intX: int = intU + vc2iWay.x
				var intNext: int = (intV + vc2iWay.y) * _intWide + intX
				if intX < 0 or intX >= _intWide or not _objStar.has_point(intNext):
					continue
				# No steep steps at all, so on a mountainside the way has to go to and fro.
				var fltRise: float = absf(_objStar.get_point_position(intAt).y - _objStar.get_point_position(intNext).y) / FLT_CLIMB
				if fltRise < FLT_STEEP_STEP * FLT_GRID * Vector2(vc2iWay).length():
					_objStar.connect_points(intAt, intNext)


func _grid_at(intU: int, intV: int) -> Vector2:
	return Vector2(float(intU) * FLT_GRID - IslandMap.FLT_HALF_X, float(intV) * FLT_GRID - IslandMap.FLT_HALF_Z)


## Later roads keep away from this one, except where they meet at a junction.
func _keep_clear(objRoad: RoadLine) -> void:
	for intPoint: int in range(0, objRoad.vc3Points.size(), 12):
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		var intU: int = roundi((vc3At.x + IslandMap.FLT_HALF_X) / FLT_GRID)
		var intV: int = roundi((vc3At.z + IslandMap.FLT_HALF_Z) / FLT_GRID)
		for intDown: int in range(-2, 3):
			for intOver: int in range(-2, 3):
				var intAt: int = (intV + intDown) * _intWide + intU + intOver
				if _objStar.has_point(intAt) and _grid_at(intU + intOver, intV + intDown).distance_to(Vector2(vc3At.x, vc3At.z)) < 230.0:
					if minf(_grid_at(intU + intOver, intV + intDown).distance_to(node_at(objRoad.intFrom)), _grid_at(intU + intOver, intV + intDown).distance_to(node_at(objRoad.intTo))) > 550.0:
						_objStar.set_point_disabled(intAt)
					else:
						_objStar.set_point_weight_scale(intAt, 40.0)


func _find_way(vc2From: Vector2, vc2To: Vector2) -> PackedVector2Array:
	var vc2Way: PackedVector2Array = PackedVector2Array()
	var vc3From: Vector3 = Vector3(vc2From.x, _ground(vc2From) * FLT_CLIMB, vc2From.y)
	var vc3To: Vector3 = Vector3(vc2To.x, _ground(vc2To) * FLT_CLIMB, vc2To.y)
	for intAt: int in _objStar.get_id_path(_objStar.get_closest_point(vc3From), _objStar.get_closest_point(vc3To)):
		vc2Way.append(_grid_at(intAt % _intWide, floori(float(intAt) / float(_intWide))))
	return vc2Way


## The way by the nearest spot to vc2Past that a road can get to from both ends.
func _find_way_past(vc2From: Vector2, vc2Past: Vector2, vc2To: Vector2) -> PackedVector2Array:
	var arrSpots: Array[Vector2] = []
	for intDown: int in range(-8, 9):
		for intOver: int in range(-8, 9):
			arrSpots.append(vc2Past + Vector2(float(intOver), float(intDown)) * FLT_GRID)
	arrSpots.sort_custom(func(vc2A: Vector2, vc2B: Vector2) -> bool: return vc2A.distance_squared_to(vc2Past) < vc2B.distance_squared_to(vc2Past))
	for vc2Spot: Vector2 in arrSpots:
		var vc2Down: PackedVector2Array = _find_way(vc2Spot, vc2To)
		if vc2Down.is_empty():
			continue
		var vc2Way: PackedVector2Array = _find_way(vc2From, vc2Spot)
		if not vc2Way.is_empty():
			vc2Way.append_array(vc2Down.slice(1))
			return vc2Way
	return _find_way(vc2From, vc2To)


# --- From a way to a road ---

func _way_for(objRoad: RoadLine, vc2From: Vector2, vc2To: Vector2) -> PackedVector2Array:
	if _is_winding(objRoad.strName): # By way of the view over the bay.
		return _find_way_past(vc2From, resIsland.vc2View, vc2To)
	return _find_way(vc2From, vc2To)


func _lay(objRoad: RoadLine, intRoad: int, fltCut: float, intEven: int) -> void:
	var vc2A: Vector2 = node_at(objRoad.intFrom)
	var vc2B: Vector2 = node_at(objRoad.intTo)
	var vc2OutA: Vector2 = vc2A + (_dicStubs[objRoad.intFrom][intRoad] as Vector2) * 190.0
	var vc2OutB: Vector2 = vc2B + (_dicStubs[objRoad.intTo][intRoad] as Vector2) * 190.0
	var vc2Way: PackedVector2Array = _way_for(objRoad, vc2OutA, vc2OutB)
	if vc2Way.is_empty():
		push_warning("[RoadPlanner] no gentle way for %s: it goes straight" % objRoad.strName)
	# Drop the ends that lie within reach of the junctions, then even the grid's zigzags out.
	while vc2Way.size() > 2 and vc2Way[0].distance_to(vc2A) < 330.0:
		vc2Way.remove_at(0)
	while vc2Way.size() > 2 and vc2Way[vc2Way.size() - 1].distance_to(vc2B) < 330.0:
		vc2Way.remove_at(vc2Way.size() - 1)
	for intRound: int in intEven:
		var vc2Old: PackedVector2Array = vc2Way.duplicate()
		for intPoint: int in range(1, vc2Way.size() - 1):
			vc2Way[intPoint] = vc2Old[intPoint] * 0.5 + (vc2Old[intPoint - 1] + vc2Old[intPoint + 1]) * 0.25
	vc2Way = _straighten(vc2Way, fltCut)
	vc2Way.insert(0, vc2OutA)
	vc2Way.insert(0, vc2A)
	vc2Way.append(vc2OutB)
	vc2Way.append(vc2B)
	vc2Way = _add_bends(vc2Way, objRoad)
	vc2Way = _tidy(vc2Way)
	vc2Way = _add_chicanes(vc2Way, objRoad)
	var vc2Line: PackedVector2Array = _round_corners(vc2Way)
	_even_out(vc2Line, objRoad)
	_set_heights(objRoad)


## Fewer points: the way may move this far to the side (m). (Ramer-Douglas-Peucker.)
func _straighten(vc2Way: PackedVector2Array, fltCut: float) -> PackedVector2Array:
	if vc2Way.size() < 3:
		return vc2Way
	var vc2First: Vector2 = vc2Way[0]
	var vc2Last: Vector2 = vc2Way[vc2Way.size() - 1]
	var fltFar: float = 0.0
	var intFar: int = 0
	for intPoint: int in range(1, vc2Way.size() - 1):
		var fltOff: float = vc2Way[intPoint].distance_to(Geometry2D.get_closest_point_to_segment(vc2Way[intPoint], vc2First, vc2Last))
		if fltOff > fltFar:
			fltFar = fltOff
			intFar = intPoint
	if fltFar < fltCut:
		return PackedVector2Array([vc2First, vc2Last])
	var vc2Whole: PackedVector2Array = _straighten(vc2Way.slice(0, intFar + 1), fltCut)
	vc2Whole.append_array(_straighten(vc2Way.slice(intFar), fltCut).slice(1))
	return vc2Whole


## The rhythm of the road: fast runs left as they are, then a handful of bends close together, some
## open and some tight. The road down to the bay is S-bends all the way.
func _add_bends(vc2Way: PackedVector2Array, objRoad: RoadLine) -> PackedVector2Array:
	var bolDown: bool = _is_winding(objRoad.strName)
	var vc2New: PackedVector2Array = PackedVector2Array([vc2Way[0], vc2Way[1]])
	var fltFast: float = 0.0 if bolDown else _rngRoad.randf_range(100.0, 700.0) # Metres still to run straight.
	var intBends: int = 1000 if bolDown else _rngRoad.randi_range(3, 7)
	var fltSide: float = 1.0
	for intPoint: int in range(2, vc2Way.size() - 1):
		var vc2From: Vector2 = vc2Way[intPoint - 1]
		var vc2To: Vector2 = vc2Way[intPoint]
		var fltLong: float = vc2From.distance_to(vc2To)
		var vc2Along: Vector2 = (vc2To - vc2From) / maxf(fltLong, 0.001)
		var fltAt: float = 0.0
		while true:
			if fltFast > 0.0:
				var fltRun: float = minf(fltFast, fltLong - fltAt)
				fltFast -= fltRun
				fltAt += fltRun
				if fltFast > 0.0:
					break
			var fltGap: float = _rngRoad.randf_range(260.0, 420.0) if bolDown else _rngRoad.randf_range(120.0, 270.0)
			fltAt += fltGap
			if fltAt > fltLong - 110.0:
				break
			var fltOff: float = fltGap * (_rngRoad.randf_range(0.28, 0.46) if bolDown else _rngRoad.randf_range(0.1, 0.36))
			fltSide = -fltSide if _rngRoad.randf() < 0.85 else fltSide
			# On a slope the bend may not climb or drop much out of its way.
			var vc2Middle: Vector2 = vc2From + vc2Along * fltAt
			var fltRise: float = absf(_ground(vc2Middle + vc2Along.orthogonal() * fltSide * fltOff) - _ground(vc2Middle))
			fltOff *= minf(1.0, FLT_BEND_RISE / maxf(fltRise, 0.01))
			fltOff *= _bend_room(vc2Middle, vc2Along.orthogonal() * fltSide * fltOff)
			vc2New.append(vc2Middle + vc2Along.orthogonal() * fltSide * fltOff)
			intBends -= 1
			if intBends <= 0:
				intBends = _rngRoad.randi_range(3, 8)
				fltFast = _rngRoad.randf_range(450.0, 1700.0)
		vc2New.append(vc2To)
	vc2New.append(vc2Way[vc2Way.size() - 1])
	return vc2New


## The share of this bend that there is room for.
func _bend_room(_vc2Middle: Vector2, _vc2Off: Vector2) -> float:
	return 1.0


## Takes out points that make corners too tight for the straights beside them.
func _tidy(vc2Way: PackedVector2Array) -> PackedVector2Array:
	var bolChanged: bool = true
	while bolChanged and vc2Way.size() > 5:
		bolChanged = false
		for intPoint: int in range(2, vc2Way.size() - 2):
			var fltShort: float = minf(vc2Way[intPoint].distance_to(vc2Way[intPoint - 1]), vc2Way[intPoint].distance_to(vc2Way[intPoint + 1]))
			if fltShort < 90.0 or fltShort * 0.46 / tan(_turn(vc2Way, intPoint) * 0.5 + 0.0001) < FLT_TIGHTEST * 1.4:
				vc2Way.remove_at(intPoint)
				bolChanged = true
				break
	return vc2Way


static func _turn(vc2Way: PackedVector2Array, intPoint: int) -> float:
	return absf((vc2Way[intPoint] - vc2Way[intPoint - 1]).angle_to(vc2Way[intPoint + 1] - vc2Way[intPoint]))


## At the end of a long straight the road may jink to one side: brake hard, left, right.
func _add_chicanes(vc2Way: PackedVector2Array, objRoad: RoadLine) -> PackedVector2Array:
	var vc2New: PackedVector2Array = PackedVector2Array([vc2Way[0]])
	var fltAlong: float = 0.0
	for intPoint: int in range(1, vc2Way.size()):
		var vc2From: Vector2 = vc2Way[intPoint - 1]
		var vc2To: Vector2 = vc2Way[intPoint]
		var fltLong: float = vc2From.distance_to(vc2To)
		if fltLong > 1000.0 and intPoint > 1 and intPoint < vc2Way.size() - 1 and _rngRoad.randf() < 0.45:
			var vc2Along: Vector2 = (vc2To - vc2From) / fltLong
			var vc2Side: Vector2 = vc2Along.orthogonal() * (1.0 if _rngRoad.randf() < 0.5 else -1.0)
			var vc2Start: Vector2 = vc2From + vc2Along * (fltLong - 330.0)
			vc2New.append(vc2Start)
			vc2New.append(vc2Start + vc2Along * 55.0 + vc2Side * 36.0)
			objRoad.arrPieces.append({"kind": RoadLine.Piece.CHICANE, "at": fltAlong + fltLong - 300.0, "size": 60.0})
		fltAlong += fltLong
		vc2New.append(vc2To)
	return vc2New


## Swaps every corner point for an arc, as wide as the straights leave room for or tighter, so fast
## sweeps and slow corners both turn up. Returns a point about every metre or two.
func _round_corners(vc2Way: PackedVector2Array) -> PackedVector2Array:
	var vc2Line: PackedVector2Array = PackedVector2Array([vc2Way[0]])
	for intPoint: int in range(1, vc2Way.size() - 1):
		var vc2In: Vector2 = (vc2Way[intPoint] - vc2Way[intPoint - 1]).normalized()
		var vc2Out: Vector2 = (vc2Way[intPoint + 1] - vc2Way[intPoint]).normalized()
		var fltTurn: float = vc2In.angle_to(vc2Out)
		if absf(fltTurn) < 0.004:
			continue
		var fltRoom: float = 0.46 * minf(vc2Way[intPoint].distance_to(vc2Way[intPoint - 1]), vc2Way[intPoint].distance_to(vc2Way[intPoint + 1]))
		if intPoint == 1 or intPoint == vc2Way.size() - 2:
			fltRoom = minf(fltRoom, 190.0 - FLT_STUB)
		var fltWidest: float = fltRoom / tan(absf(fltTurn) * 0.5)
		var fltRadius: float = clampf(fltWidest * _rngRoad.randf_range(0.45, 1.0), minf(FLT_TIGHTEST * 1.4, fltWidest), 900.0)
		var fltTangent: float = fltRadius * tan(absf(fltTurn) * 0.5)
		var vc2Start: Vector2 = vc2Way[intPoint] - vc2In * fltTangent
		var vc2Middle: Vector2 = vc2Start + vc2In.orthogonal() * -signf(fltTurn) * fltRadius
		var intSteps: int = maxi(ceili(fltRadius * absf(fltTurn) / 1.5), 2)
		for intStep: int in intSteps + 1:
			vc2Line.append(vc2Middle + (vc2Start - vc2Middle).rotated(fltTurn * float(intStep) / float(intSteps)))
	vc2Line.append(vc2Way[vc2Way.size() - 1])
	return vc2Line


## Evenly spaced points, with the start and end of every corner eased.
func _even_out(vc2Line: PackedVector2Array, objRoad: RoadLine) -> void:
	var vc2Even: PackedVector2Array = _resample(vc2Line, RoadLine.FLT_STEP)
	for intRound: int in 6:
		var vc2Old: PackedVector2Array = vc2Even.duplicate()
		for intPoint: int in range(1, vc2Even.size() - 1):
			vc2Even[intPoint] = vc2Old[intPoint] * 0.5 + (vc2Old[intPoint - 1] + vc2Old[intPoint + 1]) * 0.25
	vc2Even = _resample(vc2Even, RoadLine.FLT_STEP)
	objRoad.fltStep = _long(vc2Even) / float(vc2Even.size() - 1)
	objRoad.vc3Points.resize(vc2Even.size())
	for intPoint: int in vc2Even.size():
		objRoad.vc3Points[intPoint] = Vector3(vc2Even[intPoint].x, 0.0, vc2Even[intPoint].y)


static func _long(vc2Line: PackedVector2Array) -> float:
	var fltLong: float = 0.0
	for intPoint: int in range(1, vc2Line.size()):
		fltLong += vc2Line[intPoint].distance_to(vc2Line[intPoint - 1])
	return fltLong


## The same line with points about fltStep apart, both ends kept.
static func _resample(vc2Line: PackedVector2Array, fltStep: float) -> PackedVector2Array:
	var fltLong: float = _long(vc2Line)
	var intSteps: int = maxi(roundi(fltLong / fltStep), 1)
	var fltEach: float = fltLong / float(intSteps)
	var vc2Even: PackedVector2Array = PackedVector2Array([vc2Line[0]])
	var fltDone: float = 0.0
	for intPoint: int in range(1, vc2Line.size()):
		var fltPart: float = vc2Line[intPoint].distance_to(vc2Line[intPoint - 1])
		while vc2Even.size() < intSteps and fltDone + fltPart >= fltEach * float(vc2Even.size()):
			vc2Even.append(vc2Line[intPoint - 1].lerp(vc2Line[intPoint], (fltEach * float(vc2Even.size()) - fltDone) / fltPart))
		fltDone += fltPart
	vc2Even.append(vc2Line[vc2Line.size() - 1])
	return vc2Even


# --- Heights ---

## The land's own rises and dips, smoothed to a road, never too steep, then the jumps.
func _set_heights(objRoad: RoadLine) -> void:
	var intPoints: int = objRoad.vc3Points.size()
	var fltHeights: PackedFloat32Array = PackedFloat32Array()
	fltHeights.resize(intPoints)
	for intPoint: int in intPoints:
		var vc3At: Vector3 = objRoad.vc3Points[intPoint]
		fltHeights[intPoint] = maxf(resIsland.natural_height(vc3At.x, vc3At.z), FLT_DRY)
	var fltFirst: float = (arrNodes[objRoad.intFrom].at as Vector3).y
	var fltLast: float = (arrNodes[objRoad.intTo].at as Vector3).y
	fltHeights = _smooth(fltHeights, 12)
	var fltLevelA: float = _level_at(objRoad.intFrom)
	var fltLevelB: float = _level_at(objRoad.intTo)
	for intRound: int in 3:
		_hold_ends(fltHeights, ceili(fltLevelA / objRoad.fltStep), ceili(fltLevelB / objRoad.fltStep), fltFirst, fltLast)
		_limit_climb(fltHeights, FLT_STEEPEST * 0.93 * objRoad.fltStep)
		fltHeights = _smooth(fltHeights, 6)
	fltHeights = _meet_ends(fltHeights, objRoad.fltStep, fltLevelA, fltLevelB, fltFirst, fltLast)
	for intPoint: int in intPoints:
		objRoad.vc3Points[intPoint].y = fltHeights[intPoint]
	_add_jumps(objRoad)


## The road's heights so that it meets the junctions at both ends exactly, level.
func _meet_ends(fltHeights: PackedFloat32Array, fltStep: float, fltLevelA: float, fltLevelB: float, fltFirst: float, fltLast: float) -> PackedFloat32Array:
	var intPoints: int = fltHeights.size()
	for intPoint: int in intPoints:
		var fltIn: float = float(mini(intPoint, intPoints - 1 - intPoint)) * fltStep
		var bolFirst: bool = intPoint * 2 < intPoints
		var fltLevel: float = fltLevelA if bolFirst else fltLevelB
		fltHeights[intPoint] = lerpf(fltFirst if bolFirst else fltLast, fltHeights[intPoint], smoothstep(fltLevel, fltLevel + 50.0, fltIn))
	return fltHeights


## How far from a place its roads are level (m).
func _level_at(intNode: int) -> float:
	return RoadNet.turn_of(arrNodes[intNode]) + 6.0 if RoadJunction.is_large(arrNodes[intNode]) else FLT_LEVEL


static func _hold_ends(fltHeights: PackedFloat32Array, intLevelA: int, intLevelB: int, fltFirst: float, fltLast: float) -> void:
	for intPoint: int in mini(intLevelA, fltHeights.size() >> 1):
		fltHeights[intPoint] = fltFirst
	for intPoint: int in mini(intLevelB, fltHeights.size() >> 1):
		fltHeights[fltHeights.size() - 1 - intPoint] = fltLast


## Three passes of a running average, close to a bell curve.
static func _smooth(fltIn: PackedFloat32Array, intReach: int) -> PackedFloat32Array:
	var fltOld: PackedFloat32Array = fltIn
	for intRound: int in 3:
		var fltNew: PackedFloat32Array = PackedFloat32Array()
		fltNew.resize(fltOld.size())
		var fltSums: PackedFloat64Array = PackedFloat64Array([0.0])
		for fltOne: float in fltOld:
			fltSums.append(fltSums[fltSums.size() - 1] + fltOne)
		for intPoint: int in fltOld.size():
			var intNear: int = mini(intReach, mini(intPoint, fltOld.size() - 1 - intPoint))
			fltNew[intPoint] = (fltSums[intPoint + intNear + 1] - fltSums[intPoint - intNear]) / float(intNear * 2 + 1)
		fltOld = fltNew
	return fltOld


## Never more than fltMost up or down from one point to the next: half way between the lowest line
## over the land that manages it and the highest line under it, so cuttings and banks share the work.
static func _limit_climb(fltHeights: PackedFloat32Array, fltMost: float) -> void:
	var fltOver: PackedFloat32Array = fltHeights.duplicate()
	var fltUnder: PackedFloat32Array = fltHeights.duplicate()
	for intPoint: int in range(1, fltHeights.size()):
		fltOver[intPoint] = maxf(fltOver[intPoint], fltOver[intPoint - 1] - fltMost)
		fltUnder[intPoint] = minf(fltUnder[intPoint], fltUnder[intPoint - 1] + fltMost)
	for intPoint: int in range(fltHeights.size() - 2, -1, -1):
		fltOver[intPoint] = maxf(fltOver[intPoint], fltOver[intPoint + 1] - fltMost)
		fltUnder[intPoint] = minf(fltUnder[intPoint], fltUnder[intPoint + 1] + fltMost)
	for intPoint: int in fltHeights.size():
		fltHeights[intPoint] = (fltOver[intPoint] + fltUnder[intPoint]) * 0.5


## Short, sharp crests on fast straights: over about 100 mph a bike leaves the ground.
func _add_jumps(objRoad: RoadLine) -> void:
	var fltRun: float = 0.0
	var fltSince: float = 2700.0
	var bolAny: bool = false
	for intPoint: int in range(4, objRoad.vc3Points.size() - 4):
		var fltBend: float = absf(bend(objRoad.vc3Points[intPoint - 3], objRoad.vc3Points[intPoint], objRoad.vc3Points[intPoint + 3]))
		fltRun = fltRun + objRoad.fltStep if fltBend < 0.0012 else 0.0
		fltSince += objRoad.fltStep
		if fltRun < 480.0 or fltSince < 3500.0:
			continue
		var intLook: int = roundi(230.0 / objRoad.fltStep)
		if absf(objRoad.vc3Points[intPoint - intLook + 9].y - objRoad.vc3Points[intPoint - intLook - 9].y) > 18.0 * objRoad.fltStep * 0.06:
			continue # Too steep here: the crest would not show.
		fltSince = 0.0
		if bolAny and _rngRoad.randf() < 0.3:
			continue
		bolAny = true
		# The top is well back from here, so there is straight road to land on.
		var intTop: int = intPoint - roundi(230.0 / objRoad.fltStep)
		var fltReach: float = 36.0
		var fltRise: float = _rngRoad.randf_range(1.5, 2.1)
		var intReach: int = ceili(fltReach / objRoad.fltStep)
		for intNear: int in range(intTop - intReach, intTop + intReach + 1):
			var fltOff: float = clampf(float(intNear - intTop) * objRoad.fltStep / fltReach, -1.0, 1.0)
			objRoad.vc3Points[intNear].y += fltRise * (0.5 + 0.5 * cos(PI * fltOff))
		objRoad.arrPieces.append({"kind": RoadLine.Piece.JUMP, "at": float(intTop) * objRoad.fltStep, "size": fltReach * 2.0})


# --- Side roads ---

## What it costs to have a turning at this point of a road, or INF where there can't be one: it must be
## as good as straight and level there, away from jumps, chicanes and other turnings.
func _spot(intRoad: int, intPoint: int, fltTurn: float) -> float:
	var objRoad: RoadLine = arrRoads[intRoad]
	var vc3Points: PackedVector3Array = objRoad.vc3Points
	var intLevel: int = ceili((fltTurn + FLT_SPOT_LEVEL) / objRoad.fltStep)
	var intEase: int = intLevel + ceili(FLT_SPOT_EASE / objRoad.fltStep)
	if intPoint < intEase + 10 or intPoint > vc3Points.size() - 11 - intEase:
		return INF
	for arrCut: Array in _dicCuts.get(intRoad, []):
		if absi(int(arrCut[0]) - intPoint) < intEase * 2:
			return INF
	var fltAlong: float = float(intPoint) * objRoad.fltStep
	for dicPiece: Dictionary in objRoad.arrPieces:
		if absf(float(dicPiece.at) - fltAlong) < 170.0:
			return INF
	var vc3A: Vector3 = vc3Points[intPoint - intLevel - 2]
	var vc3B: Vector3 = vc3Points[intPoint + intLevel + 2]
	var vc2Way: Vector2 = Vector2(vc3B.x - vc3A.x, vc3B.z - vc3A.z).normalized()
	var fltOff: float = 0.0
	var fltUp: float = 0.0
	for intHere: int in range(intPoint - intLevel - 2, intPoint + intLevel + 3):
		var vc3Here: Vector3 = vc3Points[intHere]
		fltOff = maxf(fltOff, absf(vc2Way.cross(Vector2(vc3Here.x - vc3A.x, vc3Here.z - vc3A.z))))
		fltUp = maxf(fltUp, absf(vc3Here.y - vc3Points[intPoint].y))
	if fltOff > 0.3 or fltUp > 0.7:
		return INF
	# Levelled, it may not turn into a jump.
	var fltHeights: PackedFloat32Array = _levelled(objRoad, intPoint, fltTurn)
	for intHere: int in range(3, fltHeights.size() - 3):
		var fltCrest: float = (fltHeights[intHere] * 2.0 - fltHeights[intHere - 3] - fltHeights[intHere + 3]) / pow(objRoad.fltStep * 3.0, 2.0)
		if fltCrest > 0.0011:
			return INF
	return fltOff + fltUp


## The road's heights round a turning: level across it, and as they were FLT_SPOT_EASE further out.
func _levelled(objRoad: RoadLine, intPoint: int, fltTurn: float) -> PackedFloat32Array:
	var fltLevel: float = fltTurn + FLT_SPOT_LEVEL
	var intReach: int = ceili((fltLevel + FLT_SPOT_EASE) / objRoad.fltStep) + 6
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	for intHere: int in range(intPoint - intReach, intPoint + intReach + 1):
		var fltAway: float = absf(float(intHere - intPoint)) * objRoad.fltStep
		fltOut.append(lerpf(objRoad.vc3Points[intPoint].y, objRoad.vc3Points[clampi(intHere, 0, objRoad.vc3Points.size() - 1)].y, smoothstep(fltLevel, fltLevel + FLT_SPOT_EASE, fltAway)))
	return fltOut


## The best place for a turning between two distances along a road, or -1. fltWanted is preferred, and
## with vc2Towards, where the land beside the road on the way there is not too steep to leave it.
func _best_spot(intRoad: int, fltFrom: float, fltTo: float, fltWanted: float, fltTurn: float, vc2Towards: Vector2 = Vector2.INF) -> int:
	var objRoad: RoadLine = arrRoads[intRoad]
	var intBest: int = -1
	var fltBest: float = INF
	for intPoint: int in range(maxi(ceili(fltFrom / objRoad.fltStep), 0), mini(floori(fltTo / objRoad.fltStep), objRoad.vc3Points.size() - 1), 2):
		var fltCost: float = absf(float(intPoint) * objRoad.fltStep - fltWanted) * 0.004
		if fltCost < fltBest:
			fltCost += _spot(intRoad, intPoint, fltTurn)
		if fltCost < fltBest and vc2Towards.is_finite():
			var vc3At: Vector3 = objRoad.vc3Points[intPoint]
			var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
			var vc2Out: Vector2 = _right_of(intRoad, intPoint)
			vc2Out *= 1.0 if vc2Out.dot(vc2Towards - vc2At) > 0.0 else -1.0
			for fltOut: float in [60.0, 120.0, 180.0]:
				fltCost += maxf(absf(_ground(vc2At + vc2Out * fltOut) - vc3At.y) - fltOut * 0.05, 0.0) * 0.4
		if fltCost < fltBest:
			fltBest = fltCost
			intBest = intPoint
	return intBest


## To the right of a road here, seen from above.
func _right_of(intRoad: int, intPoint: int) -> Vector2:
	var vc3Way: Vector3 = arrRoads[intRoad].vc3Points[intPoint + 4] - arrRoads[intRoad].vc3Points[intPoint - 4]
	return Vector2(-vc3Way.z, vc3Way.x).normalized()


## A junction part of the way along a road. "trunk" is the road that goes straight on past it and "side"
## the side of it (1 right, -1 left) that the other road is on; "turn" is how far out its corners begin.
func _add_turning(strName: String, intRoad: int, intPoint: int, fltSide: float, fltTurn: float) -> int:
	arrNodes.append({"name": strName, "at": arrRoads[intRoad].vc3Points[intPoint], "trunk": intRoad, "side": fltSide, "turn": fltTurn})
	return arrNodes.size() - 1


## Levels the road at a turning, and has it cut there.
func _settle(intNode: int, intPoint: int) -> void:
	var intRoad: int = int(arrNodes[intNode].trunk)
	var objRoad: RoadLine = arrRoads[intRoad]
	var fltHeights: PackedFloat32Array = _levelled(objRoad, intPoint, float(arrNodes[intNode].turn))
	var intReach: int = fltHeights.size() >> 1
	for intHere: int in fltHeights.size():
		var intAt: int = intPoint - intReach + intHere
		if intAt >= 0 and intAt < objRoad.vc3Points.size():
			objRoad.vc3Points[intAt].y = fltHeights[intHere]
	if not _dicCuts.has(intRoad):
		_dicCuts[intRoad] = []
	(_dicCuts[intRoad] as Array).append([intPoint, intNode])


## A road from part of the way along one road to part of the way along another: a few places at both
## ends are tried, and the way that needs the least digging is kept.
func _add_link(arrLink: Array) -> void:
	var intRoadA: int = int(arrLink[1])
	var intRoadB: int = int(arrLink[3])
	var fltLongA: float = arrRoads[intRoadA].length()
	var fltLongB: float = arrRoads[intRoadB].length()
	var fltTurn: float = RoadRoute.FLT_TURN
	var objBest: RoadLine = null
	var intBestA: int = -1
	var intBestB: int = -1
	var dicBestA: Dictionary = {}
	var dicBestB: Dictionary = {}
	# As asked first, then further and further off.
	var vc2Shifts: PackedVector2Array = PackedVector2Array()
	for intTotal: int in 7:
		for intA: int in range(-3, 4):
			for intB: int in range(-3, 4):
				if absi(intA) + absi(intB) == intTotal:
					vc2Shifts.append(Vector2(intA, intB) * FLT_LINK_SHIFT)
	var dicTried: Dictionary = {}
	for vc2Shift: Vector2 in vc2Shifts:
		var fltAtA: float = clampf(float(arrLink[2]) + vc2Shift.x, 0.05, 0.95) * fltLongA
		var fltAtB: float = clampf(float(arrLink[4]) + vc2Shift.y, 0.05, 0.95) * fltLongB
		var vc3MiddleA: Vector3 = arrRoads[intRoadA].at(fltAtA)
		var vc3MiddleB: Vector3 = arrRoads[intRoadB].at(fltAtB)
		var intPointA: int = _best_spot(intRoadA, fltAtA - fltLongA * FLT_LINK_SHIFT, fltAtA + fltLongA * FLT_LINK_SHIFT, fltAtA, fltTurn, Vector2(vc3MiddleB.x, vc3MiddleB.z))
		var intPointB: int = _best_spot(intRoadB, fltAtB - fltLongB * FLT_LINK_SHIFT, fltAtB + fltLongB * FLT_LINK_SHIFT, fltAtB, fltTurn, Vector2(vc3MiddleA.x, vc3MiddleA.z))
		if intPointA < 0 or intPointB < 0 or dicTried.has(Vector2i(intPointA, intPointB)):
			continue
		dicTried[Vector2i(intPointA, intPointB)] = true
		var vc3Way: Vector3 = arrRoads[intRoadB].vc3Points[intPointB] - arrRoads[intRoadA].vc3Points[intPointA]
		var vc2RightA: Vector2 = _right_of(intRoadA, intPointA)
		var vc2RightB: Vector2 = _right_of(intRoadB, intPointB)
		var fltSideA: float = 1.0 if vc2RightA.dot(Vector2(vc3Way.x, vc3Way.z)) > 0.0 else -1.0
		var fltSideB: float = 1.0 if vc2RightB.dot(Vector2(vc3Way.x, vc3Way.z)) < 0.0 else -1.0
		var intNodeA: int = _add_turning("%s A" % arrLink[0], intRoadA, intPointA, fltSideA, fltTurn)
		var intNodeB: int = _add_turning("%s B" % arrLink[0], intRoadB, intPointB, fltSideB, fltTurn)
		_dicStubs[intNodeA] = {arrRoads.size(): vc2RightA * fltSideA}
		_dicStubs[intNodeB] = {arrRoads.size(): vc2RightB * fltSideB}
		var objRoad: RoadLine = _lay_best(intNodeA, intNodeB, str(arrLink[0]), float(arrLink[5]), 4)
		if objBest == null or _faults(objRoad) < _faults(objBest):
			objBest = objRoad
			intBestA = intPointA
			intBestB = intPointB
			dicBestA = arrNodes[intNodeA]
			dicBestB = arrNodes[intNodeB]
		arrNodes.resize(arrNodes.size() - 2)
		if _faults(objBest) < 8.0:
			break
	if objBest == null or _faults(objBest) > FLT_WORST_LINK:
		push_warning("[RoadPlanner] no place for %s" % arrLink[0])
		return
	arrNodes.append_array([dicBestA, dicBestB])
	arrRoads.append(objBest)
	_settle(objBest.intFrom, intBestA)
	_settle(objBest.intTo, intBestB)
	_keep_clear(objBest)
	_remember(objBest)


static func steepest(objRoad: RoadLine) -> float:
	var fltSteep: float = 0.0
	for intPoint: int in range(1, objRoad.vc3Points.size()):
		fltSteep = maxf(fltSteep, absf(objRoad.vc3Points[intPoint].y - objRoad.vc3Points[intPoint - 1].y) / objRoad.fltStep)
	return fltSteep


## How bad a link is: its deepest cutting (m), and a lot more for being too steep or for running into
## another road.
func _faults(objRoad: RoadLine) -> float:
	var fltBad: float = _deepest(objRoad) + maxf(steepest(objRoad) - FLT_STEEPEST, 0.0) * 600.0
	for intPoint: int in range(0, objRoad.vc3Points.size(), 4):
		var fltIn: float = float(mini(intPoint, objRoad.vc3Points.size() - 1 - intPoint)) * objRoad.fltStep
		if _is_near(objRoad.vc3Points[intPoint], minf(FLT_LANE_CLEAR, fltIn * 0.75)):
			fltBad += 20.0
	return fltBad


## Two small roundabouts side by side on the way out of Bay town, each with a road off to its own side.
func _add_pair() -> void:
	var objRoad: RoadLine = arrRoads[_intEstateRoad]
	var fltHalf: float = float(INT_PAIR_APART) * 0.5 * objRoad.fltStep
	var fltAt: float = VC2_PAIR_AT.x
	while fltAt < VC2_PAIR_AT.y:
		var intPoint: int = _best_spot(_intEstateRoad, fltAt, fltAt + 30.0, fltAt, fltHalf + FLT_PAIR_TURN)
		fltAt += 30.0
		if intPoint < 0:
			continue
		var intA: int = intPoint - (INT_PAIR_APART >> 1)
		var arrTurnings: Array[Array] = [[intA, 1.0], [intA + INT_PAIR_APART, -1.0]]
		for intTry: int in 16:
			var intNodes: int = arrNodes.size()
			var intRoads: int = arrRoads.size()
			var fltSide: float = 1.0 if intTry & 1 == 0 else -1.0
			var bolBoth: bool = true
			var vc2Long: Vector2 = VC2_STREET_LONG if intTry < 8 else Vector2(86.0, 100.0) # Short, by the sea.
			for intOne: int in 2:
				bolBoth = bolBoth and _try_lane(_intEstateRoad, int(arrTurnings[intOne][0]), float(arrTurnings[intOne][1]) * fltSide, vc2Long.x, vc2Long.y, FLT_PAIR_TURN, "The pair %d" % (intOne + 1), false)
			if bolBoth:
				# Level from one to the other.
				var fltHeights: PackedFloat32Array = _levelled(objRoad, intPoint, fltHalf + FLT_PAIR_TURN)
				var intReach: int = fltHeights.size() >> 1
				for intHere: int in fltHeights.size():
					objRoad.vc3Points[intPoint - intReach + intHere].y = fltHeights[intHere]
				for intOne: int in 2:
					var intNode: int = arrRoads[intRoads + intOne].intFrom
					arrNodes[intNode]["round"] = "small"
					arrNodes[intNode]["at"] = objRoad.vc3Points[int(arrTurnings[intOne][0])]
					_even_start(arrRoads[intRoads + intOne], arrNodes[intNode].at as Vector3)
					_settle(intNode, int(arrTurnings[intOne][0]))
					_remember(arrRoads[intRoads + intOne])
				return
			arrNodes.resize(intNodes)
			arrRoads.resize(intRoads)
	push_warning("[RoadPlanner] no place for the two small roundabouts")


## The turning into a few new houses, not far out of Bay town.
func _add_estate() -> void:
	var objRoad: RoadLine = arrRoads[_intEstateRoad]
	var fltAt: float = VC2_ESTATE_AT.x
	while fltAt < minf(VC2_ESTATE_AT.y, objRoad.length() - 400.0):
		var intPoint: int = _best_spot(_intEstateRoad, fltAt, fltAt + 60.0, fltAt, FLT_ESTATE_TURN)
		fltAt += 60.0
		if intPoint < 0:
			continue
		for fltSide: float in [1.0, -1.0, 1.0, -1.0, 1.0, -1.0]:
			if _try_lane(_intEstateRoad, intPoint, fltSide, FLT_ESTATE_LONG, FLT_ESTATE_LONG, FLT_ESTATE_TURN, "The estate"):
				arrNodes[arrRoads[-1].intFrom]["estate"] = true
				arrNodes[arrRoads[-1].intFrom]["lane"] = true
				return
	push_warning("[RoadPlanner] no place for the estate")


## Short roads off this one that the race never takes.
func _add_lanes(intRoad: int) -> void:
	var fltLong: float = arrRoads[intRoad].length()
	var bolTurningLane: bool = intRoad == _intEstateRoad or intRoad >= _intWholeRoads # One on each main road at most.
	var fltAt: float = 150.0
	while fltAt < fltLong - 150.0:
		var vc3At: Vector3 = arrRoads[intRoad].at(fltAt)
		var vc2Apart: Vector2 = VC2_LANES_OPEN
		var vc2Long: Vector2 = VC2_LANE_LONG
		for intNode: int in arrNodes.size():
			var strPlace: String = str(arrNodes[intNode].name)
			var bolVillage: bool = strPlace.contains("village")
			if not RoadSides.is_place(arrNodes[intNode]) or not (bolVillage or strPlace.contains("town") or strPlace.contains("port")): # Only a junction.
				continue
			var fltFar: float = node_at(intNode).distance_to(Vector2(vc3At.x, vc3At.z))
			if fltFar < (RoadSides.FLT_VILLAGE if bolVillage else RoadSides.FLT_TOWN) - 40.0:
				vc2Apart = VC2_LANES_VILLAGE if bolVillage else VC2_LANES_TOWN
				vc2Long = VC2_STREET_LONG
		if vc3At.y > RoadSides.FLT_MOOR - 10.0:
			fltAt += 100.0
			continue
		var intPoint: int = _best_spot(intRoad, fltAt, fltAt + 60.0, fltAt, FLT_LANE_TURN)
		if intPoint >= 0:
			var fltSide: float = 1.0 if _rngLane.randf() < 0.5 else -1.0
			var strName: String = "%s %d" % [arrRoads[intRoad].strName, intPoint]
			var bolThere: bool = false
			for intTry: int in 6:
				if _try_lane(intRoad, intPoint, fltSide if intTry % 2 == 0 else -fltSide, vc2Long.x, vc2Long.y, FLT_LANE_TURN, strName):
					bolThere = true
					break
			if bolThere:
				var fltHere: float = float(intPoint) * arrRoads[intRoad].fltStep
				if not bolTurningLane and vc2Long == VC2_STREET_LONG and minf(fltHere - _level_at(arrRoads[intRoad].intFrom), fltLong - fltHere - _level_at(arrRoads[intRoad].intTo)) > FLT_LANE_ROOM:
					arrNodes[arrRoads[-1].intFrom]["lane"] = true
					bolTurningLane = true
				fltAt = float(intPoint) * arrRoads[intRoad].fltStep + _rngLane.randf_range(vc2Apart.x, vc2Apart.y)
				continue
		fltAt += 60.0


## Adds a road that ends by itself, if the land and the roads near by leave room for it. It bends out of
## sight of the main road.
func _try_lane(intRoad: int, intPoint: int, fltSide: float, fltShort: float, fltLongest: float, fltTurn: float, strName: String, bolSettle: bool = true) -> bool:
	var vc3From: Vector3 = arrRoads[intRoad].vc3Points[intPoint]
	var vc2At: Vector2 = Vector2(vc3From.x, vc3From.z)
	var vc2Way: Vector2 = _right_of(intRoad, intPoint) * fltSide
	var fltLong: float = _rngLane.randf_range(fltShort, fltLongest)
	var vc2Line: PackedVector2Array = PackedVector2Array([vc2At])
	var fltFirst: float = fltTurn + 34.0
	vc2At += vc2Way * fltFirst
	vc2Line.append(vc2At)
	var fltDone: float = fltFirst
	var fltBend: float = 1.0 if _rngLane.randf() < 0.5 else -1.0
	while fltDone < fltLong - 20.0:
		var fltRun: float = minf(_rngLane.randf_range(70.0, 120.0), fltLong - fltDone)
		vc2Way = vc2Way.rotated(fltBend * deg_to_rad(_rngLane.randf_range(24.0, 52.0)))
		fltBend = -fltBend
		vc2At += vc2Way * fltRun
		vc2Line.append(vc2At)
		fltDone += fltRun
	for intCorner: int in vc2Line.size() - 1:
		for intStep: int in range(1, 9):
			var vc2Here: Vector2 = vc2Line[intCorner].lerp(vc2Line[intCorner + 1], float(intStep) / 8.0)
			if _ground(vc2Here) < FLT_DRY + 2.5 or resIsland.inland(vc2Here.x, vc2Here.y) < 60.0:
				return false
			if _is_near(Vector3(vc2Here.x, 0.0, vc2Here.y), minf(FLT_LANE_CLEAR, vc2Here.distance_to(vc2Line[0]) * 0.75)):
				return false
	var intNode: int = _add_turning(strName, intRoad, intPoint, fltSide, fltTurn)
	arrNodes.append({"name": strName + " end", "at": Vector3(vc2At.x, vc3From.y if fltLong < 180.0 else maxf(_ground(vc2At), FLT_DRY + 1.0), vc2At.y), "end": true})
	var objLane: RoadLine = RoadLine.new()
	objLane.strName = strName
	objLane.intFrom = intNode
	objLane.intTo = intNode + 1
	_even_out(_round_corners(vc2Line), objLane)
	_set_heights(objLane)
	if _deepest(objLane) > 5.0 or steepest(objLane) > FLT_LANE_STEEPEST:
		arrNodes.resize(intNode)
		return false
	arrRoads.append(objLane)
	if bolSettle:
		_settle(intNode, intPoint)
		_remember(objLane)
	return true


## Has a side road begin at another height, and come back to its own over its first metres.
static func _even_start(objLane: RoadLine, vc3From: Vector3) -> void:
	var fltUp: float = vc3From.y - objLane.vc3Points[0].y
	for intPoint: int in objLane.vc3Points.size():
		objLane.vc3Points[intPoint].y += fltUp * (1.0 - smoothstep(FLT_LEVEL, FLT_LEVEL + 50.0, float(intPoint) * objLane.fltStep))


## Lists a road's points for _is_near().
func _remember(objRoad: RoadLine) -> void:
	for intPoint: int in range(0, objRoad.vc3Points.size(), 2):
		var vc2At: Vector2 = Vector2(objRoad.vc3Points[intPoint].x, objRoad.vc3Points[intPoint].z)
		var vc2iSquare: Vector2i = Vector2i((vc2At / FLT_NEAR_SQUARE).floor())
		var vc2Here: PackedVector2Array = _dicNear.get(vc2iSquare, PackedVector2Array())
		vc2Here.append(vc2At)
		_dicNear[vc2iSquare] = vc2Here


## Is a road that is already there nearer than this (FLT_NEAR_SQUARE at most)?
func _is_near(vc3At: Vector3, fltFar: float) -> bool:
	var vc2At: Vector2 = Vector2(vc3At.x, vc3At.z)
	var vc2iSquare: Vector2i = Vector2i((vc2At / FLT_NEAR_SQUARE).floor())
	for intDown: int in range(-1, 2):
		for intOver: int in range(-1, 2):
			for vc2Point: Vector2 in _dicNear.get(vc2iSquare + Vector2i(intOver, intDown), PackedVector2Array()):
				if vc2Point.distance_squared_to(vc2At) < fltFar * fltFar:
					return true
	return false


## Cuts every road at its turnings, so that roads still only meet at their ends. The first length keeps
## the whole road's number; the others come after all of those.
func _cut() -> void:
	for intRoad: int in arrRoads.size():
		arrRoads[intRoad].intWhole = intRoad
	for intRoad: int in arrRoads.size():
		if not _dicCuts.has(intRoad):
			continue
		var objWhole: RoadLine = arrRoads[intRoad]
		var arrCuts: Array = _dicCuts[intRoad]
		arrCuts.sort_custom(func(arrA: Array, arrB: Array) -> bool: return int(arrA[0]) < int(arrB[0]))
		var intLast: int = objWhole.vc3Points.size() - 1
		for intLength: int in arrCuts.size() + 1:
			var intA: int = int(arrCuts[intLength - 1][0]) if intLength > 0 else 0
			var intB: int = int(arrCuts[intLength][0]) if intLength < arrCuts.size() else intLast
			var objLength: RoadLine = RoadLine.new()
			objLength.strName = objWhole.strName
			objLength.intWhole = intRoad
			objLength.fltStep = objWhole.fltStep
			objLength.fltBefore = float(intA) * objWhole.fltStep
			objLength.intFrom = int(arrCuts[intLength - 1][1]) if intLength > 0 else objWhole.intFrom
			objLength.intTo = int(arrCuts[intLength][1]) if intLength < arrCuts.size() else objWhole.intTo
			objLength.vc3Points = objWhole.vc3Points.slice(intA, intB + 1)
			objLength.intLooks = objWhole.intLooks
			if not objWhole.fltApart.is_empty():
				objLength.fltApart = objWhole.fltApart.slice(intA, intB + 1)
			for vc2Bridge: Vector2 in objWhole.vc2Bridges:
				var vc2Here: Vector2 = Vector2(maxf(vc2Bridge.x - objLength.fltBefore, 0.0), minf(vc2Bridge.y, float(intB) * objWhole.fltStep) - objLength.fltBefore)
				if vc2Here.y - vc2Here.x > 1.0:
					objLength.vc2Bridges.append(vc2Here)
			for vc2Tunnel: Vector2 in objWhole.vc2Tunnels:
				var vc2Here: Vector2 = Vector2(maxf(vc2Tunnel.x - objLength.fltBefore, 0.0), minf(vc2Tunnel.y, float(intB) * objWhole.fltStep) - objLength.fltBefore)
				if vc2Here.y - vc2Here.x > 1.0:
					objLength.vc2Tunnels.append(vc2Here)
			# In between, where only side roads meet it, it is as big as it gets.
			objLength.intRanks = PackedInt32Array([mini(objWhole.intRanks[0], objWhole.intRanks[1]), mini(objWhole.intRanks[0], objWhole.intRanks[1])])
			if intLength == 0:
				objLength.intRanks[0] = objWhole.intRanks[0]
				objLength.bolGives[0] = objWhole.bolGives[0]
				objLength.vc2iLanes[0] = objWhole.vc2iLanes[0]
				objLength.strArrows[0] = objWhole.strArrows[0]
			if intLength == arrCuts.size():
				objLength.intRanks[1] = objWhole.intRanks[1]
				objLength.bolGives[1] = objWhole.bolGives[1]
				objLength.vc2iLanes[1] = objWhole.vc2iLanes[1]
				objLength.strArrows[1] = objWhole.strArrows[1]
			for dicPiece: Dictionary in objWhole.arrPieces:
				if float(dicPiece.at) >= objLength.fltBefore and float(dicPiece.at) < float(intB) * objWhole.fltStep:
					objLength.arrPieces.append({"kind": dicPiece.kind, "at": float(dicPiece.at) - objLength.fltBefore, "size": dicPiece.size})
			if intLength == 0:
				arrRoads[intRoad] = objLength
			else:
				arrRoads.append(objLength)
