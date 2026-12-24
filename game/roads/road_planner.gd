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

var resIsland: IslandSettings
var arrNodes: Array[Dictionary] = []
var arrRoads: Array[RoadLine] = []

var _objStar: AStar3D = AStar3D.new()
var _rngRoad: RandomNumberGenerator = RandomNumberGenerator.new()
var _nseWander: FastNoiseLite = FastNoiseLite.new()
var _intWide: int = 0
var _intLong: int = 0
## Way out of each node for each road: node number -> {road number: direction}.
var _dicStubs: Dictionary = {}


## 1 / radius of the circle through three points seen from above, positive when it turns right.
static func bend(vc3A: Vector3, vc3B: Vector3, vc3C: Vector3) -> float:
	var vc2A: Vector2 = Vector2(vc3B.x - vc3A.x, vc3B.z - vc3A.z)
	var vc2B: Vector2 = Vector2(vc3C.x - vc3B.x, vc3C.z - vc3B.z)
	var fltSides: float = vc2A.length() * vc2B.length() * (vc2A + vc2B).length()
	return 2.0 * vc2A.cross(vc2B) / fltSides if fltSides > 0.0001 else 0.0


func plan(resFrom: IslandSettings) -> void:
	resIsland = resFrom
	_rngRoad.seed = hash(Vector2i(resIsland.seed, 9176))
	_nseWander.seed = resIsland.seed * 31 + 77
	_nseWander.frequency = 1.0 / 900.0
	_make_grid()
	_place_nodes()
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
	for intRoad: int in arrPlan.size():
		var arrOne: Array = arrPlan[intRoad]
		# Where the road would need too deep a cutting, try again, following the land more closely.
		var objBest: RoadLine = null
		for intTry: int in 8:
			var objRoad: RoadLine = RoadLine.new()
			objRoad.intFrom = int(arrOne[0])
			objRoad.intTo = int(arrOne[1])
			objRoad.strName = str(arrOne[2])
			_lay(objRoad, intRoad, float(arrOne[3]) / float(1 + mini(intTry, 3)), maxi(2 - intTry, 0))
			if objBest == null or _deepest(objRoad) < _deepest(objBest):
				objBest = objRoad
			if _deepest(objBest) < FLT_DEEPEST:
				break
		arrRoads.append(objBest)
		_keep_clear(objBest)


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
			if fltH < 6.0 or resIsland.inland(vc2At.x, vc2At.y) < 350.0:
				continue
			var fltSlope: float = 0.0
			for intLook: int in 8:
				fltSlope = maxf(fltSlope, absf(_ground(vc2At + Vector2.from_angle(TAU * float(intLook) / 8.0) * 110.0) - fltH) / 110.0)
			var fltCost: float = fltSlope * 12.0 + float(intOut) * 0.04 + maxf(fltH - fltHighest, 0.0) * 0.02
			if fltCost < fltBest:
				fltBest = fltCost
				vc2Best = vc2At
	arrNodes.append({"name": strName, "at": Vector3(vc2Best.x, maxf(_ground(vc2Best), FLT_DRY + 1.0), vc2Best.y)})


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
			var vc2Goal: Vector2 = node_at(intTo if intNode == intFrom else intFrom)
			if arrPlan[intRoad][2] == "Mountain road, bay side" and intNode == 1:
				vc2Goal = resIsland.vc2View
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

func _lay(objRoad: RoadLine, intRoad: int, fltCut: float, intEven: int) -> void:
	var vc2A: Vector2 = node_at(objRoad.intFrom)
	var vc2B: Vector2 = node_at(objRoad.intTo)
	var vc2OutA: Vector2 = vc2A + (_dicStubs[objRoad.intFrom][intRoad] as Vector2) * 190.0
	var vc2OutB: Vector2 = vc2B + (_dicStubs[objRoad.intTo][intRoad] as Vector2) * 190.0
	var vc2Way: PackedVector2Array = PackedVector2Array()
	if objRoad.strName == "Mountain road, bay side": # By way of the view over the bay.
		vc2Way = _find_way_past(vc2OutA, resIsland.vc2View, vc2OutB)
	else:
		vc2Way = _find_way(vc2OutA, vc2OutB)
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
	var bolDown: bool = objRoad.strName == "Mountain road, bay side"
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
			vc2New.append(vc2Middle + vc2Along.orthogonal() * fltSide * fltOff)
			intBends -= 1
			if intBends <= 0:
				intBends = _rngRoad.randi_range(3, 8)
				fltFast = _rngRoad.randf_range(450.0, 1700.0)
		vc2New.append(vc2To)
	vc2New.append(vc2Way[vc2Way.size() - 1])
	return vc2New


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
	var intLevel: int = ceili(FLT_LEVEL / objRoad.fltStep)
	for intRound: int in 3:
		_hold_ends(fltHeights, intLevel, fltFirst, fltLast)
		_limit_climb(fltHeights, FLT_STEEPEST * 0.93 * objRoad.fltStep)
		fltHeights = _smooth(fltHeights, 6)
	for intPoint: int in intPoints: # Meets the junctions exactly, level.
		var fltIn: float = float(mini(intPoint, intPoints - 1 - intPoint)) * objRoad.fltStep
		var fltEnd: float = fltFirst if intPoint * 2 < intPoints else fltLast
		fltHeights[intPoint] = lerpf(fltEnd, fltHeights[intPoint], smoothstep(FLT_LEVEL, FLT_LEVEL + 50.0, fltIn))
	for intPoint: int in intPoints:
		objRoad.vc3Points[intPoint].y = fltHeights[intPoint]
	_add_jumps(objRoad)


static func _hold_ends(fltHeights: PackedFloat32Array, intLevel: int, fltFirst: float, fltLast: float) -> void:
	for intPoint: int in mini(intLevel, fltHeights.size() >> 1):
		fltHeights[intPoint] = fltFirst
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
