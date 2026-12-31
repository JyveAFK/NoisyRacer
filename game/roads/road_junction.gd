class_name RoadJunction
extends RefCounted
## The shape of one junction: where its tarmac ends, how each corner is rounded, which two roads are the
## main one and which give way. The tarmac, kerbs, painted lines, barriers and the bike all ask this, so
## they agree. Every road's own strip stops fltTurn metres out; inside that is all here.
##
## Drop it in: you don't; RoadNet makes one for each of its nodes (RoadNet.arrJunctions).

enum Surface { NONE, TARMAC, PATH, PAVING }
## A junction where every road gives way to those going round: a flat painted circle, or a large one with a
## solid middle. A node has "round" (one of ARR_ROUNDS) when RoadPlanner wants one there.
enum Round { NONE, SMALL, LARGE }

const ARR_ROUNDS: Array[String] = ["", "small", "large"]
## A large roundabout (m): how far out its tarmac goes (each node can have its own "size", at least 16), how
## far beyond that its roads begin to widen, how wide they are at the circle (from the middle), and the curve
## from there into the circle. Any number of roads, but see closest_ways().
const FLT_LARGE: float = 21.0
const FLT_LARGE_WAYS: float = 39.0
const FLT_FLARE: float = 7.5
const FLT_INTO: float = 14.0
## That is with two lanes in, or out; with only one, and what a third adds.
const FLT_FLARE_ONE: float = 6.2
const FLT_FLARE_MORE: float = 3.3
const FLT_LEAST_INTO: float = 4.6
## Its middle: from the outer edge in to the kerb, and to the foot of the wall behind the sloping paving, and
## how high that is there.
const FLT_IN_TO_MIDDLE: float = 11.0
const FLT_IN_TO_WALL: float = 13.2
const FLT_PAVING_HIGH: float = 0.5
const FLT_WALL_HIGH: float = 1.15
## The stone wall round the outside, from the tarmac's edge, and how thick.
const FLT_OUTER_WALL: float = 4.0
const FLT_OUTER_THICK: float = 0.45
## The way round it: how far in from the outer edge the ring is that is ridden, the curves into and out of it, and how far left of the middle
## of the road one is by then.
const FLT_IN_TO_RING: float = 6.5
const FLT_RING_INTO: float = 22.0
const FLT_LEFT: float = 3.4
## A small one: its painted circle, and where one gives way, at a junction of whole roads and at a turning.
const FLT_PAINTED_MIDDLE: float = 2.1
const FLT_SMALL: float = 13.0
const FLT_SMALL_TURNING: float = 7.6
## Bollards (m): their size against a bike, and how high.
const FLT_BOLLARD: float = 0.55
const FLT_BOLLARD_HIGH: float = 1.1

## Pavement behind the kerb in a town and in a village, and the kerb alone elsewhere (m).
const FLT_PATH_TOWN: float = 2.0
const FLT_PATH_VILLAGE: float = 1.6
const FLT_KERB: float = 0.26
## The bike is lifted onto the pavement over this far, so a kerb is a bump and not a ramp to fly off, and
## down again to the grass behind it over the second (m).
const FLT_UP: float = 0.8
const FLT_DOWN: float = 2.0
## An edge that turns more than this (degrees) is a long curve, and gets a painted kerb where people live.
const FLT_PAINTED: float = 30.0

var intNode: int = 0
var vc3At: Vector3 = Vector3.ZERO
## How far from its middle the corners begin (m).
var fltTurn: float = RoadRoute.FLT_TURN
## The ends of roads here, in order round it: {"road", "start"} as RoadNet.roads_at() gives them.
var arrEnds: Array[Dictionary] = []
## For each end, the middle of its road where the strip stops.
var vc3Ways: PackedVector3Array = PackedVector3Array()
## The two ends of the main road. The others give way to it. See _find_main().
var intMainA: int = 0
var intMainB: int = 0
## Is it in a town or village, and how wide its pavement is.
var bolBuiltUp: bool = false
var fltPath: float = FLT_KERB
## With a pavement behind its kerbs: in a town or village, and round every large roundabout.
var bolPaved: bool = false
## Is its main road one with a red surface (CityLook.is_red())?
var bolRed: bool = false
var intRound: Round = Round.NONE
## A large roundabout: from its middle to the outer edge of its tarmac, to the kerb round the middle, and to
## the wall behind that (m).
var fltSize: float = FLT_LARGE
var fltMiddle: float = FLT_LARGE - FLT_IN_TO_MIDDLE
var fltWall: float = FLT_LARGE - FLT_IN_TO_WALL
## Roundabouts: how far from the middle one gives way.
var fltGiveWay: float = 0.0
## The turning lane's node ("lane") has it, for RoadPaint.
var dicNode: Dictionary = {}
## Kerbed islands with a bollard at each end: {"a", "b": Vector3, "half": its half width}.
var arrIslands: Array[Dictionary] = []

## The kerbed grass in the middle of a dual carriageway, as far as it is in this junction: {"line":
## PackedVector3Array along its middle, "halves": half its width at each of those, "post": with a bollard at the first}.
var arrReserves: Array[Dictionary] = []
## For each end, half the width of that grass where the road's own strip stops, or 0.
var fltReserves: PackedFloat32Array = PackedFloat32Array()

## A large roundabout: for each end how many lanes go in (x) and out (y), and how many there are side by side on the circle.
var vc2iLanes: Array[Vector2i] = []
var intRing: int = 1
var _strArrows: PackedStringArray = PackedStringArray()
var _arrCorners: Array[RoundCorner] = []

## Its corners are drawn in so many steps. Small ones, of which the streets of a town have thousands, in fewer.
var intCurve: int = 24
const INT_CURVE_STREETS: int = 10
## Which road has priority: a road that keeps its name may bend this much more than one that doesn't (radians), and one
## step in how big a road is counts for more than any bend.
const FLT_SAME_NAME: float = 0.7
const FLT_BIGGER: float = 10.0
## A corner between roads of two widths needs at least this much of both (m).
const FLT_LEAST_REACH: float = 2.5
const FLT_EVEN: float = 0.05                      # two roads that end this near to equally far out do so equally far (m)
## For each end, from the middle to the edge of the tarmac there.
var fltHalves: PackedFloat32Array = PackedFloat32Array()
## The wall round a large one, corner by corner.
var arrWalls: Array[PackedVector3Array] = []
var _vc2Tarmac: PackedVector2Array = PackedVector2Array()
var _vc2Path: PackedVector2Array = PackedVector2Array()
var _vc2Slope: PackedVector2Array = PackedVector2Array()
## Is every road here a racetrack?
var bolTrack: bool = false
## Its traffic lights, if it has any.
var objLights: RoadLights = null


func setup(objNet: RoadNet, intAt: int) -> void:
	intNode = intAt
	vc3At = objNet.arrNodes[intAt].at
	dicNode = objNet.arrNodes[intAt]
	fltTurn = RoadNet.turn_of(dicNode)
	intRound = maxi(ARR_ROUNDS.find(str(dicNode.get("round", ""))), 0) as Round
	if dicNode.has("street") and intRound != Round.LARGE:
		intCurve = INT_CURVE_STREETS
	fltSize = size_of(dicNode)
	fltMiddle = fltSize - FLT_IN_TO_MIDDLE
	fltWall = fltSize - FLT_IN_TO_WALL
	arrEnds = objNet.roads_at(intAt)
	arrEnds.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return _angle(objNet.out_of(dicA, fltTurn)) < _angle(objNet.out_of(dicB, fltTurn)))
	for dicEnd: Dictionary in arrEnds:
		vc3Ways.append(objNet.out_of(dicEnd, fltTurn))
		var objHere: RoadLine = objNet.arrRoads[int(dicEnd.road)]
		var fltMouth: float = fltTurn if bool(dicEnd.start) else objHere.length() - fltTurn
		fltHalves.append(objHere.half(fltMouth))
		var fltApart: float = objHere.apart(fltMouth)
		vc2iLanes.append(objHere.lanes(bool(dicEnd.start)))
		_strArrows.append(objHere.strArrows[0 if bool(dicEnd.start) else 1])
		intRing = maxi(intRing, vc2iLanes[-1].x)
		fltReserves.append(fltApart if fltApart >= RoadWidths.FLT_LEAST_RESERVE - 0.001 else 0.0)
	bolTrack = arrEnds.all(func(dicEnd: Dictionary) -> bool: return objNet.arrRoads[int(dicEnd.road)].bolTrack)
	_find_main(objNet)
	bolRed = not arrEnds.is_empty() and CityLook.is_red(objNet.arrRoads[int(arrEnds[intMainA].road)].strName) and CityLook.is_red(objNet.arrRoads[int(arrEnds[intMainB].road)].strName)
	var objRoad: RoadLine = objNet.arrRoads[int(arrEnds[0].road)]
	var intKind: RoadSides.Kind = objNet.objSides.kind_at(int(arrEnds[0].road), 0.0 if bool(arrEnds[0].start) else objRoad.length())
	bolBuiltUp = RoadSides.is_built_up(intKind)
	bolPaved = bolBuiltUp or intRound == Round.LARGE
	if bolPaved:
		fltPath = CityLook.FLT_PATH if CityLook.bolOn or CityLook.bolBritish else FLT_PATH_TOWN if intKind == RoadSides.Kind.TOWN else FLT_PATH_VILLAGE
	if intRound == Round.LARGE:
		_make_corners()
	_vc2Tarmac = outline(0.0)
	_vc2Path = outline(fltPath)
	_vc2Slope = outline(fltPath + FLT_DOWN)
	_put_islands(objNet)
	if bool(dicNode.get("lights", false)) and intRound == Round.NONE and arrEnds.size() > 2 and not dicNode.has("lane"):
		objLights = RoadLights.new()
		objLights.setup(self)


## Which two ends are the main road, that has priority. First those where nobody really has to give way, then a dual
## carriageway that goes on, then the bigger road, as far as the map file knows; then the two that line up best, where a
## road that keeps its name may bend a little more. On an island only how they line up counts.
func _find_main(objNet: RoadNet) -> void:
	var bolGives: Array[bool] = []
	var intRanks: PackedInt32Array = PackedInt32Array()
	var strNames: PackedStringArray = PackedStringArray()
	for dicEnd: Dictionary in arrEnds:
		var objHere: RoadLine = objNet.arrRoads[int(dicEnd.road)]
		var intEnd: int = 0 if bool(dicEnd.start) else 1
		bolGives.append(objHere.bolGives[intEnd])
		intRanks.append(objHere.intRanks[intEnd])
		strNames.append(objHere.strName)
	var bolSigns: bool = bolGives.count(false) >= 2 # (Else everyone gives way here, and that tells nothing.)
	var bolRanks: bool = not intRanks.has(-1)
	var fltBest: float = -INF
	for intA: int in vc3Ways.size():
		for intB: int in range(intA + 1, vc3Ways.size()):
			var fltWorth: float = absf(angle_difference(_angle(vc3Ways[intA]), _angle(vc3Ways[intB])))
			if next(intA) == intB or next(intB) == intA: # Of two as good, the one with every side road on one side.
				fltWorth += 0.1
			if bolRanks:
				if strNames[intA] == strNames[intB] and not FreeRide.ARR_NO_NAME.has(strNames[intA]):
					fltWorth += FLT_SAME_NAME
				fltWorth -= float(maxi(intRanks[intA], intRanks[intB])) * FLT_BIGGER
			if fltReserves[intA] > 0.0 and fltReserves[intB] > 0.0: # The dual carriageway goes on.
				fltWorth += FLT_BIGGER * 10.0
			if bolSigns and (bolGives[intA] or bolGives[intB]):
				fltWorth -= FLT_BIGGER * 100.0
			if fltWorth > fltBest:
				fltBest = fltWorth
				intMainA = intA
				intMainB = intB


## Does a famous building stand in the middle of this large roundabout? Then that is paved, with a low wall and no planting.
static func has_monument(dicAt: Dictionary) -> bool:
	return is_large(dicAt) and bool(dicAt.get("monument", false))


static func is_large(dicAt: Dictionary) -> bool:
	return str(dicAt.get("round", "")) == "large"


## How far a large roundabout's tarmac goes out from its middle (m).
static func size_of(dicAt: Dictionary) -> float:
	return float(dicAt.get("size", FLT_LARGE))


## How far out the corners of a large roundabout this big begin: what its node's "turn" has to be.
static func turn_for(fltHere: float) -> float:
	return fltHere + FLT_LARGE_WAYS


## The least angle there can be between two roads next to each other at a large roundabout this big
## (about 57 degrees for 21 m, 41 for 32 m); make it bigger if they are closer.
static func closest_ways(fltHere: float) -> float:
	return asin((FLT_FLARE + FLT_LEAST_INTO) / (fltHere + FLT_LEAST_INTO)) * 2.0 + 0.02


## The islands between the ways in and out, or past a turning lane.
func _put_islands(objNet: RoadNet) -> void:
	if intRound == Round.LARGE:
		for intEnd: int in arrEnds.size():
			if fltReserves[intEnd] > 0.0: # The grass in the middle of the road comes all the way.
				var vc2Way: Vector2 = way_out(intEnd)
				arrReserves.append({"line": PackedVector3Array([vc3At + _flat(vc2Way) * (fltSize + 4.5), vc3At + _flat(vc2Way) * minf(fltSize + 16.0, fltTurn - 1.0), vc3Ways[intEnd]]),
						"halves": PackedFloat32Array([0.75, 0.85, fltReserves[intEnd]]), "post": true})
			else:
				_add_island(intEnd, fltSize + 4.5, island_end(), 0.75)
			var vc3Edge: PackedVector3Array = edge(intEnd, next(intEnd), FLT_OUTER_WALL)
			arrWalls.append(vc3Edge.slice(3, vc3Edge.size() - 3))
		fltGiveWay = fltSize
	elif intRound == Round.SMALL and dicNode.has("trunk"):
		fltGiveWay = FLT_SMALL_TURNING
		for intEnd: int in arrEnds.size():
			if fltHalves[intEnd] > RoadNet.FLT_HALF_WIDTH + 0.5:
				_add_island(intEnd, RoadWidths.VC2_ROUND_ISLAND.x, RoadWidths.VC2_ROUND_ISLAND.y, 0.6)
	elif intRound == Round.SMALL:
		fltGiveWay = FLT_SMALL # (Its islands are only painted: a race takes the short way across.)
	elif goes_on():
		var fltA: float = fltReserves[intMainA]
		var fltB: float = fltReserves[intMainB]
		var vc3Line: PackedVector3Array = line_between(intMainA, intMainB, 0.0, 0.0, 8)
		var fltHalf: PackedFloat32Array = PackedFloat32Array()
		for intPoint: int in vc3Line.size():
			fltHalf.append(lerpf(fltA, fltB, float(intPoint) / float(vc3Line.size() - 1)))
		arrReserves.append({"line": vc3Line, "halves": fltHalf, "post": false})
	elif dicNode.has("lane"):
		for intEnd: int in arrEnds.size(): # Past the turning, for those who turn right into it.
			var dicEnd: Dictionary = arrEnds[intEnd]
			var objRoad: RoadLine = objNet.arrRoads[int(dicEnd.road)]
			if objRoad.intWhole == int(dicNode.trunk) and bool(dicEnd.start) == (float(dicNode.side) > 0.0):
				var vc3A: Vector3 = objNet.out_of(dicEnd, RoadWidths.VC2_ISLAND.x)
				var vc3B: Vector3 = objNet.out_of(dicEnd, RoadWidths.VC2_ISLAND.y)
				arrIslands.append({"a": vc3A, "b": vc3B, "half": 0.65})


## Does the grass in the middle of a dual carriageway go on past this junction, without a gap to cross it?
func goes_on() -> bool:
	return intRound == Round.NONE and intMainA != intMainB and fltReserves[intMainA] > 0.0 and fltReserves[intMainB] > 0.0 and (arrEnds.size() < 3 or not bool(dicNode.get("gap", true)))


## Which of its ends is this end of a road, or -1.
func which_end(intRoad: int, bolStart: bool) -> int:
	for intEnd: int in arrEnds.size():
		if int(arrEnds[intEnd].road) == intRoad and bool(arrEnds[intEnd].start) == bolStart:
			return intEnd
	return -1


## Can one ride from one road to another here? Not across that grass: only the way in on the left and out on the left.
func can_turn(intInto: int, intOut: int) -> bool:
	if not goes_on():
		return true
	if intInto in [intMainA, intMainB] and intOut in [intMainA, intMainB]:
		return true
	# (The ends are listed clockwise seen from above, so the next one round is on the left of who comes in.)
	for intMain: int in [intMainA, intMainB]:
		if intMain != intInto and intMain != intOut and between(intInto, intMain) < between(intInto, intOut):
			return false
	return true


## A large roundabout: how far out the islands on its roads go (m), less where the next junction is close.
func island_end() -> float:
	return minf(fltSize + 19.0, fltTurn - 1.5)


func _add_island(intEnd: int, fltFrom: float, fltTo: float, fltHalf: float) -> void:
	var vc2Way: Vector2 = way_out(intEnd)
	arrIslands.append({"a": vc3At + Vector3(vc2Way.x, 0.0, vc2Way.y) * fltFrom, "b": vc3At + Vector3(vc2Way.x, 0.0, vc2Way.y) * fltTo, "half": fltHalf})


func _angle(vc3Way: Vector3) -> float:
	return atan2(vc3Way.z - vc3At.z, vc3Way.x - vc3At.x)


## Which way out of the junction this end goes, seen from above.
func way_out(intEnd: int) -> Vector2:
	return Vector2(vc3Ways[intEnd].x - vc3At.x, vc3Ways[intEnd].z - vc3At.z).normalized()


## How far round it is from one end to another, in the order they are listed (radians, 0 to TAU).
func between(intA: int, intB: int) -> float:
	return fposmod(_angle(vc3Ways[intB]) - _angle(vc3Ways[intA]), TAU)


## The edge of a road that turns here from one end to another, on the side the ends are listed towards,
## moved fltOut metres away from its tarmac (or onto it, below 0).
func edge(intA: int, intB: int, fltOut: float, intSteps: int = intCurve) -> PackedVector3Array:
	if intRound == Round.LARGE:
		return _round_edge(intA, intB, fltOut, maxi(intSteps >> 2, 4))
	return line_between(intA, intB, fltHalves[intA] + fltOut, fltHalves[intB] + fltOut, intSteps)


## A line that turns from one end to another, fltFarA and fltFarB metres to that side of the two roads' middles.
func line_between(intA: int, intB: int, fltFarA: float, fltFarB: float, intSteps: int = 24) -> PackedVector3Array:
	var vc2A: Vector2 = way_out(intA)
	var vc2B: Vector2 = way_out(intB)
	var vc3Start: Vector3 = vc3Ways[intA] - _flat(vc2A.orthogonal()) * fltFarA
	var vc3End: Vector3 = vc3Ways[intB] + _flat(vc2B.orthogonal()) * fltFarB
	if goes_straight(intA, intB):
		var vc3Line: PackedVector3Array = PackedVector3Array()
		for intStep: int in intSteps + 1:
			vc3Line.append(vc3Start.lerp(vc3End, float(intStep) / float(intSteps)))
		return vc3Line
	var fltLeast: float = minf(fltFarA, fltFarB)
	var fltFar: float = fltLeast if between(intA, intB) < PI else -fltLeast
	var bolEven: bool = absf(vc3Ways[intA].distance_to(vc3At) - vc3Ways[intB].distance_to(vc3At)) < FLT_EVEN
	if is_equal_approx(fltFarA, fltFarB) and bolEven:
		return RoadNet.corner(vc3At, vc3Ways[intA], vc3Ways[intB], fltFar, intSteps)
	# One is wider, or too short to reach as far as the other: the corner of two roads as wide as the narrower one, whose middles are moved over.
	var vc2SideA: Vector2 = -vc2A.orthogonal() * (fltFarA - fltLeast)
	var vc2AcrossB: Vector2 = vc2B.orthogonal()
	var vc2Node: Vector2 = vc2SideA + vc2A * ((fltFarB - fltLeast - vc2SideA.dot(vc2AcrossB)) / vc2A.dot(vc2AcrossB))
	var fltNearest: float = minf(fltTurn, minf(vc3Ways[intA].distance_to(vc3At), vc3Ways[intB].distance_to(vc3At))) # (A street can be too short for all of it.)
	var fltReach: float = fltNearest - maxf(maxf(vc2Node.dot(vc2A), vc2Node.dot(vc2B)), 0.0)
	if fltReach < FLT_LEAST_REACH: # Almost straight on, so there is no corner to speak of: from one width to the other.
		var vc3Straight: PackedVector3Array = PackedVector3Array() # (As many points as in a corner: barriers keep only those between the mouths.)
		for intStep: int in intSteps + 1:
			vc3Straight.append(vc3Start.lerp(vc3End, float(intStep) / float(intSteps)))
		return vc3Straight
	var vc3Node: Vector3 = vc3At + _flat(vc2Node)
	var vc3Out: PackedVector3Array = PackedVector3Array([vc3Start + _flat(vc2A) * 0.02]) # (Never twice the same place.)
	vc3Out.append_array(RoadNet.corner(vc3Node, vc3Node + _flat(vc2A) * fltReach, vc3Node + _flat(vc2B) * fltReach, fltFar, intSteps))
	vc3Out.append(vc3End + _flat(vc2B) * 0.02)
	return vc3Out


static func _flat(vc2Way: Vector2) -> Vector3:
	return Vector3(vc2Way.x, 0.0, vc2Way.y)


## The edge of a large roundabout between two of its roads: the road widens, curves into the circle, goes
## round with it and out again.
func _round_edge(intA: int, intB: int, fltOut: float, intSteps: int) -> PackedVector3Array:
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var fltBetween: float = between(intA, intB)
	var objCorner: RoundCorner = _arrCorners[intA]
	var fltCurve: float = maxf(objCorner.fltInto - fltOut, 0.05)
	for intHalf: int in 2:
		var intEnd: int = intA if intHalf == 0 else intB
		var vc2Way: Vector2 = way_out(intEnd)
		var vc2Side: Vector2 = vc2Way.rotated(PI * 0.5 if intHalf == 0 else -PI * 0.5)
		var vc3Half: PackedVector3Array = PackedVector3Array()
		var fltFlare: float = objCorner.fltFlares[intHalf]
		var fltReach: float = objCorner.fltReaches[intHalf]
		for intStep: int in 6:
			var fltAway: float = lerpf(mouth(intEnd), fltReach, float(intStep) / 5.0)
			vc3Half.append(vc3At + _flat(vc2Way * fltAway + vc2Side * (edge_at(intEnd, intHalf == 0, fltAway) + fltOut)))
		var vc2Middle: Vector2 = vc2Way * fltReach + vc2Side * (fltFlare + objCorner.fltInto)
		var vc2From: Vector2 = -vc2Side * fltCurve
		var fltSweep: float = vc2From.angle_to(-vc2Middle)
		for intStep: int in range(1, intSteps + 1):
			vc3Half.append(vc3At + _flat(vc2Middle + vc2From.rotated(fltSweep * float(intStep) / float(intSteps))))
		if intHalf == 0:
			vc3Line = vc3Half
			var fltStart: float = way_out(intA).angle() + objCorner.fltTurns[0]
			var fltRound: float = fltBetween - objCorner.fltTurns[0] - objCorner.fltTurns[1]
			for intStep: int in range(1, intSteps * 2):
				vc3Line.append(vc3At + _flat(Vector2.from_angle(fltStart + fltRound * float(intStep) / float(intSteps * 2)) * (fltSize + fltOut)))
		else:
			vc3Half.reverse()
			vc3Line.append_array(vc3Half)
	return vc3Line


## Half a road's width where it meets the circle, for so many lanes on that side of its island (m).
static func flare_for(intLanes: int) -> float:
	return FLT_FLARE_ONE if intLanes < 2 else FLT_FLARE + FLT_FLARE_MORE * float(intLanes - 2)


## One corner of a large roundabout, from an end (0) to the next one round (1): how wide the way in and the way out get
## from the middle of their roads, the curve from there into the circle, how far out on each road that begins (all m),
## and how far round the circle from each road it ends (radians).
class RoundCorner:
	var fltFlares: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var fltInto: float = FLT_INTO
	var fltReaches: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var fltTurns: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


	func measure(fltHere: float) -> void:
		for intHalf: int in 2:
			fltTurns[intHalf] = asin((fltFlares[intHalf] + fltInto) / (fltHere + fltInto))
			fltReaches[intHalf] = cos(fltTurns[intHalf]) * (fltHere + fltInto)


## As wide as the lanes ask for, with as easy a curve as there is room for between two roads.
func _make_corners() -> void:
	_arrCorners.clear()
	for intEnd: int in arrEnds.size():
		var objCorner: RoundCorner = RoundCorner.new()
		objCorner.fltFlares = PackedFloat32Array([flare_for(vc2iLanes[intEnd].x), flare_for(vc2iLanes[next(intEnd)].y)])
		objCorner.measure(fltSize)
		while objCorner.fltTurns[0] + objCorner.fltTurns[1] > between(intEnd, next(intEnd)) - 0.02:
			var intWide: int = 0 if objCorner.fltFlares[0] > objCorner.fltFlares[1] else 1
			if objCorner.fltInto > FLT_LEAST_INTO:
				objCorner.fltInto = maxf(objCorner.fltInto - 0.5, FLT_LEAST_INTO)
			elif objCorner.fltFlares[intWide] > FLT_FLARE:
				objCorner.fltFlares[intWide] = maxf(objCorner.fltFlares[intWide] - 0.5, FLT_FLARE)
			else:
				break
			objCorner.measure(fltSize)
		_arrCorners.append(objCorner)


## How far from the middle a road's own strip stops (m). (Nearer than fltTurn if the road bends at all.)
func mouth(intEnd: int) -> float:
	return Vector2(vc3Ways[intEnd].x - vc3At.x, vc3Ways[intEnd].z - vc3At.z).length()


## A large roundabout: from the middle of a road to the edge of its tarmac, this far from the circle's middle, on the
## side that goes in or the one that comes out (m).
func edge_at(intEnd: int, bolIn: bool, fltAway: float) -> float:
	var objCorner: RoundCorner = _arrCorners[intEnd if bolIn else (intEnd + arrEnds.size() - 1) % arrEnds.size()]
	var intHalf: int = 0 if bolIn else 1
	return lerpf(fltHalves[intEnd], objCorner.fltFlares[intHalf], smoothstep(mouth(intEnd), objCorner.fltReaches[intHalf], fltAway))


## The arrows in the lanes that go in from here, from the left: from the map, or else so that every lane goes somewhere.
func arrows(intEnd: int) -> PackedStringArray:
	var intLanes: int = vc2iLanes[intEnd].x
	if _strArrows[intEnd] != "" and _strArrows[intEnd].split("|").size() == intLanes:
		return _strArrows[intEnd].split("|")
	var strWays: String = "" # Which ways one can go on from here.
	for strWay: String in ["L", "A", "R"]:
		for intOther: int in arrEnds.size():
			var fltRound: float = rad_to_deg(between(intEnd, intOther))
			if intOther != intEnd and not strWays.contains(strWay) and strWay == ("L" if fltRound < 135.0 else ("A" if fltRound < 225.0 else "R")):
				strWays += strWay
	var strOut: PackedStringArray = PackedStringArray()
	for intLane: int in intLanes:
		if intLanes >= strWays.length(): # One way each, and the last one again.
			strOut.append(strWays[mini(intLane, strWays.length() - 1)])
		elif intLanes == 1:
			strOut.append("")
		else: # Three ways in two lanes.
			strOut.append("LA" if intLane == 0 else "R")
	return strOut


## How far left of the middle of the road one rides, this far from the middle of a large roundabout of this size (m).
## By fltMost it is back in the middle, or as far left (fltFar) as one rides on the dual carriageway that comes in there.
static func keeps_left(fltAway: float, fltHere: float, fltMost: float = INF, fltFar: float = 0.0) -> float:
	var fltBack: float = minf(fltHere + 65.0, fltMost)
	return lerpf(FLT_LEFT, fltFar, smoothstep(minf(fltHere + 15.0, fltBack - 4.0), fltBack, fltAway))


## The way round a large roundabout, clockwise as in the UK, from fltFrom (turn_for(), or less in a tight street) out
## on one road to the same on another (vc2In and vc2Out point outwards along them). Both ends are left out. vc2Most: see keeps_left(), for both,
## as is vc2Far.
static func way_round(vc3Node: Vector3, vc2In: Vector2, vc2Out: Vector2, fltHere: float, fltFrom: float, vc2Most: Vector2 = Vector2(INF, INF), vc2Far: Vector2 = Vector2.ZERO) -> PackedVector3Array:
	var fltRing: float = fltHere - FLT_IN_TO_RING
	var vc3Line: PackedVector3Array = PackedVector3Array()
	var fltRound: float = fposmod(vc2In.angle_to(vc2Out), TAU)
	if fltRound < 0.02:
		fltRound = TAU
	var fltTurnTo: float = asin((FLT_LEFT + FLT_RING_INTO) / (fltRing + FLT_RING_INTO))
	var fltReach: float = cos(fltTurnTo) * (fltRing + FLT_RING_INTO)
	var bolPast: bool = fltRound < fltTurnTo * 2.0 # The first way out: one curve, never on the ring.
	if bolPast:
		fltReach = (fltHere - 3.6 - FLT_LEFT) / (1.0 / cos(fltRound * 0.5) - tan(fltRound * 0.5))
	var vc2Curves: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	for intHalf: int in 2:
		var vc2Way: Vector2 = vc2In if intHalf == 0 else vc2Out
		var vc2Side: Vector2 = vc2Way.rotated(PI * 0.5 if intHalf == 0 else -PI * 0.5)
		var fltAway: float = fltFrom - 4.0
		while fltAway > fltReach + 1.0:
			vc2Curves[intHalf].append(vc2Way * fltAway + vc2Side * keeps_left(fltAway, fltHere, vc2Most[intHalf], vc2Far[intHalf]))
			fltAway -= 4.0
		if not bolPast:
			var vc2Middle: Vector2 = vc2Way * fltReach + vc2Side * (FLT_LEFT + FLT_RING_INTO)
			var vc2From: Vector2 = -vc2Side * FLT_RING_INTO
			for intStep: int in 9:
				vc2Curves[intHalf].append(vc2Middle + vc2From.rotated(vc2From.angle_to(-vc2Middle) * float(intStep) / 8.0))
	for vc2At: Vector2 in vc2Curves[0]:
		vc3Line.append(vc3Node + _flat(vc2At))
	if bolPast:
		vc3Line.append_array(RoadNet.corner(vc3Node, vc3Node + _flat(vc2In) * fltReach, vc3Node + _flat(vc2Out) * fltReach, FLT_LEFT))
	else:
		var fltOnRing: float = fltRound - fltTurnTo * 2.0
		var intSteps: int = maxi(ceili(fltOnRing * fltRing / 3.0), 1)
		for intStep: int in range(1, intSteps):
			vc3Line.append(vc3Node + _flat(vc2In.rotated(fltTurnTo + fltOnRing * float(intStep) / float(intSteps)) * fltRing))
	vc2Curves[1].reverse()
	for vc2At: Vector2 in vc2Curves[1]:
		vc3Line.append(vc3Node + _flat(vc2At))
	return vc3Line


## The next end round from this one: the corner between them is edge(intEnd, next(intEnd), ...).
func next(intEnd: int) -> int:
	return (intEnd + 1) % arrEnds.size()


## All the edges one after the other: the whole junction, this much bigger than its tarmac.
func outline(fltOut: float) -> PackedVector2Array:
	var vc2Out: PackedVector2Array = PackedVector2Array()
	for intEnd: int in arrEnds.size():
		for vc3Point: Vector3 in edge(intEnd, next(intEnd), fltOut):
			vc2Out.append(Vector2(vc3Point.x, vc3Point.z))
	return vc2Out


## Is the line between these two points of the outline where a road goes in, not an edge?
func is_mouth(vc2A: Vector2, vc2B: Vector2) -> bool:
	if vc2A.distance_to(vc2B) < RoadNet.FLT_HALF_WIDTH * 1.5:
		return false
	for vc3Way: Vector3 in vc3Ways:
		if ((vc2A + vc2B) * 0.5).distance_to(Vector2(vc3Way.x, vc3Way.z)) < 1.0:
			return true
	return false


## Does the main road keep straight past this end, so that it has to give way?
func gives_way(intEnd: int) -> bool:
	return intRound == Round.NONE and arrEnds.size() > 2 and intEnd != intMainA and intEnd != intMainB


## Does a small lane come in here?
func has_lane() -> bool:
	for fltHalf: float in fltHalves:
		if fltHalf < RoadNet.FLT_HALF_WIDTH - 0.5:
			return true
	return false


## Is the way from one end to another as good as straight on?
func goes_straight(intA: int, intB: int) -> bool:
	return absf(between(intA, intB) - PI) < deg_to_rad(3.1) # (A little more than RoadNet.corner() needs.)


## A painted kerb between this end and the next? Not on streets that are open to all.
func is_painted(intEnd: int) -> bool:
	return bolPaved and not dicNode.has("street") and absf(between(intEnd, next(intEnd)) - PI) > deg_to_rad(FLT_PAINTED)


func surface(fltX: float, fltZ: float) -> Surface:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	if is_in(vc2At, _vc2Tarmac):
		return Surface.PAVING if intRound == Round.LARGE and _from_middle(fltX, fltZ) < fltMiddle else Surface.TARMAC
	return Surface.PATH if is_in(vc2At, _vc2Path) else Surface.NONE


## Is this point inside that outline? (Not Geometry2D.is_point_in_polygon(): so far from the island's middle it is
## wrong for a point now and then, and on the tarmac each of those would be a bump under the bike.)
static func is_in(vc2At: Vector2, vc2Outline: PackedVector2Array) -> bool:
	var bolIn: bool = false
	var vc2A: Vector2 = vc2Outline[vc2Outline.size() - 1] - vc2At
	for vc2Point: Vector2 in vc2Outline:
		var vc2B: Vector2 = vc2Point - vc2At
		if (vc2A.y > 0.0) != (vc2B.y > 0.0) and vc2A.x - vc2A.y * (vc2B.x - vc2A.x) / (vc2B.y - vc2A.y) > 0.0:
			bolIn = not bolIn
		vc2A = vc2B
	return bolIn


## Is this on the junction, its pavement or the slope down from it?
func is_over(fltX: float, fltZ: float) -> bool:
	return is_in(Vector2(fltX, fltZ), _vc2Slope)


## The height the bike rides at there, where fltLand is the ground's own.
func height(fltX: float, fltZ: float, fltLand: float) -> float:
	var vc2At: Vector2 = Vector2(fltX, fltZ)
	if is_in(vc2At, _vc2Tarmac):
		var fltIn: float = fltMiddle - _from_middle(fltX, fltZ)
		if intRound != Round.LARGE or fltIn < 0.0:
			return vc3At.y
		return vc3At.y + minf(fltIn * 0.4, lerpf(RoadSides.FLT_PATH_HIGH, FLT_PAVING_HIGH, clampf(fltIn / (fltMiddle - fltWall), 0.0, 1.0)))
	var fltOff: float = INF
	for intPoint: int in _vc2Tarmac.size():
		fltOff = minf(fltOff, Geometry2D.get_closest_point_to_segment(vc2At, _vc2Tarmac[intPoint], _vc2Tarmac[(intPoint + 1) % _vc2Tarmac.size()]).distance_squared_to(vc2At))
	fltOff = sqrt(fltOff)
	var fltUp: float = RoadSides.FLT_PATH_HIGH * clampf(fltOff / FLT_UP, 0.0, 1.0) if bolPaved else 0.0
	return lerpf(vc3At.y + fltUp, fltLand, clampf((fltOff - fltPath) / FLT_DOWN, 0.0, 1.0))


func _from_middle(fltX: float, fltZ: float) -> float:
	return Vector2(fltX - vc3At.x, fltZ - vc3At.z).length()


## Is this on one of its islands?
func on_island(fltX: float, fltZ: float) -> bool:
	for dicIsland: Dictionary in arrIslands:
		if _off_line(Vector2(fltX, fltZ), dicIsland.a as Vector3, dicIsland.b as Vector3).length() < float(dicIsland.half):
			return true
	return on_reserve(fltX, fltZ)


## Is this on the grass in the middle of a dual carriageway?
func on_reserve(fltX: float, fltZ: float) -> bool:
	for dicReserve: Dictionary in arrReserves:
		if _off_reserve(dicReserve, Vector2(fltX, fltZ)).x < 0.0:
			return true
	return false


## The edge of such grass on one side of its line (-1 or 1), moved fltMore metres further out.
static func beside_reserve(dicReserve: Dictionary, fltSide: float, fltMore: float) -> PackedVector3Array:
	var vc3Line: PackedVector3Array = dicReserve.line
	var fltHalf: PackedFloat32Array = dicReserve.halves
	var vc3Out: PackedVector3Array = PackedVector3Array()
	for intPoint: int in vc3Line.size():
		var vc3Way: Vector3 = vc3Line[mini(intPoint + 1, vc3Line.size() - 1)] - vc3Line[maxi(intPoint - 1, 0)]
		vc3Out.append(vc3Line[intPoint] + Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized() * fltSide * (fltHalf[intPoint] + fltMore))
	return vc3Out


## How far a place is from the edge of such grass (below 0 on it), and the number of the nearest stretch of its line.
static func _off_reserve(dicReserve: Dictionary, vc2At: Vector2) -> Vector2:
	var vc3Line: PackedVector3Array = dicReserve.line
	var fltHalf: PackedFloat32Array = dicReserve.halves
	var vc2Best: Vector2 = Vector2(INF, 0.0)
	for intEnd: int in [vc3Line.size() - 1] if bool(dicReserve.post) else [vc3Line.size() - 1, 0]: # Past there it is the road's.
		var vc3Past: Vector3 = vc3Line[intEnd] - vc3Line[intEnd - 1 if intEnd > 0 else 1]
		if (vc2At.x - vc3Line[intEnd].x) * vc3Past.x + (vc2At.y - vc3Line[intEnd].z) * vc3Past.z > 0.0:
			return vc2Best
	for intPoint: int in vc3Line.size() - 1:
		var vc2A: Vector2 = Vector2(vc3Line[intPoint].x, vc3Line[intPoint].z)
		var vc2B: Vector2 = Vector2(vc3Line[intPoint + 1].x, vc3Line[intPoint + 1].z)
		var vc2On: Vector2 = Geometry2D.get_closest_point_to_segment(vc2At, vc2A, vc2B)
		var fltOff: float = vc2On.distance_to(vc2At) - lerpf(fltHalf[intPoint], fltHalf[intPoint + 1], vc2On.distance_to(vc2A) / maxf(vc2A.distance_to(vc2B), 0.01))
		if fltOff < vc2Best.x:
			vc2Best = Vector2(fltOff, float(intPoint))
	return vc2Best


## How far a place is from the nearest thing that is solid here, or from the edge of an island (m).
func room_at(fltX: float, fltZ: float) -> float:
	var fltRoom: float = INF
	for dicIsland: Dictionary in arrIslands:
		fltRoom = minf(fltRoom, _off_line(Vector2(fltX, fltZ), dicIsland.a as Vector3, dicIsland.b as Vector3).length() - float(dicIsland.half))
	for dicReserve: Dictionary in arrReserves:
		fltRoom = minf(fltRoom, _off_reserve(dicReserve, Vector2(fltX, fltZ)).x)
	if intRound == Round.LARGE:
		fltRoom = minf(fltRoom, _from_middle(fltX, fltZ) - fltMiddle)
	return fltRoom


## Is this place beside one of its islands, but on the wrong side of it for someone riding this way?
func is_wrong_side(fltX: float, fltZ: float, vc3Way: Vector3) -> bool:
	for dicIsland: Dictionary in arrIslands:
		var vc3Along: Vector3 = dicIsland.b as Vector3 - dicIsland.a as Vector3
		var vc2Along: Vector2 = Vector2(vc3Along.x, vc3Along.z).normalized()
		var fltSame: float = vc2Along.dot(Vector2(vc3Way.x, vc3Way.z).normalized())
		var vc2Off: Vector2 = Vector2(fltX, fltZ) - Vector2((dicIsland.a as Vector3).x, (dicIsland.a as Vector3).z)
		var fltPast: float = vc2Off.dot(vc2Along)
		if absf(fltSame) < 0.6 or fltPast < -1.5 or fltPast > vc3Along.length() + 1.5:
			continue
		var fltRight: float = vc2Off.dot(Vector2(-vc2Along.y, vc2Along.x)) * signf(fltSame)
		if fltRight > 0.0 and fltRight < 9.0:
			return true
	for dicReserve: Dictionary in arrReserves:
		var vc2Off: Vector2 = _off_reserve(dicReserve, Vector2(fltX, fltZ))
		if vc2Off.x > 9.0:
			continue
		var vc3Line: PackedVector3Array = dicReserve.line
		var vc3Along: Vector3 = vc3Line[int(vc2Off.y) + 1] - vc3Line[int(vc2Off.y)]
		var vc2Along: Vector2 = Vector2(vc3Along.x, vc3Along.z).normalized()
		var fltSame: float = vc2Along.dot(Vector2(vc3Way.x, vc3Way.z).normalized())
		var vc2From: Vector2 = Vector2(fltX - vc3Line[int(vc2Off.y)].x, fltZ - vc3Line[int(vc2Off.y)].z)
		if absf(fltSame) > 0.6 and vc2From.dot(vc2Along) > -1.5 and vc2From.dot(Vector2(-vc2Along.y, vc2Along.x)) * signf(fltSame) > 0.0:
			return true
	return false


## What a bike going from one place to another runs into here: bollards, traffic lights, and the walls
## of a large roundabout; and the barrier of a dual carriageway that goes on past here. As RoadSides.hit(): which way
## pushes it back off, or zero.
func hit(vc3From: Vector3, vc3To: Vector3, fltUp: float) -> Vector2:
	var vc2To: Vector2 = Vector2(vc3To.x, vc3To.z)
	if fltUp < FLT_BOLLARD_HIGH:
		for dicIsland: Dictionary in arrIslands:
			for strEnd: String in ["a", "b"]:
				var vc3Post: Vector3 = dicIsland[strEnd]
				var vc2Off: Vector2 = -_off_line(Vector2(vc3Post.x, vc3Post.z), vc3From, vc3To)
				if vc2Off.length() < FLT_BOLLARD:
					return (Vector2(vc3From.x, vc3From.z) - Vector2(vc3Post.x, vc3Post.z)).normalized()
		for dicReserve: Dictionary in arrReserves:
			var vc3Post: Vector3 = (dicReserve.line as PackedVector3Array)[0]
			if bool(dicReserve.post) and _off_line(Vector2(vc3Post.x, vc3Post.z), vc3From, vc3To).length() < FLT_BOLLARD:
				return (Vector2(vc3From.x, vc3From.z) - Vector2(vc3Post.x, vc3Post.z)).normalized()
	if goes_on() and fltUp < RoadWidths.FLT_RAIL_HIGH:
		for dicReserve: Dictionary in arrReserves:
			var vc3Line: PackedVector3Array = dicReserve.line
			for intPoint: int in vc3Line.size() - 1:
				var vc2Off: Vector2 = _off_line(vc2To, vc3Line[intPoint], vc3Line[intPoint + 1])
				var vc2Before: Vector2 = _off_line(Vector2(vc3From.x, vc3From.z), vc3Line[intPoint], vc3Line[intPoint + 1])
				var fltRail: float = RoadWidths.rail((dicReserve.halves as PackedFloat32Array)[intPoint])
				if vc2Before.length() > fltRail and (vc2Off.length() < fltRail + RoadSides.FLT_BIKE or (vc2Off.dot(vc2Before) < 0.0 and vc2Off.length() < 3.0)):
					return vc2Before.normalized()
	if objLights != null:
		return objLights.hit(vc3From, vc3To, fltUp)
	if intRound != Round.LARGE or fltUp > FLT_WALL_HIGH:
		return Vector2.ZERO
	if _from_middle(vc3To.x, vc3To.z) < fltWall + RoadSides.FLT_BIKE:
		return Vector2(vc3To.x - vc3At.x, vc3To.z - vc3At.z).normalized()
	var fltNear: float = FLT_OUTER_THICK * 0.5 + RoadSides.FLT_BIKE
	for vc3Wall: PackedVector3Array in arrWalls:
		for intPoint: int in vc3Wall.size() - 1:
			var vc2Off: Vector2 = _off_line(vc2To, vc3Wall[intPoint], vc3Wall[intPoint + 1])
			var vc2Before: Vector2 = _off_line(Vector2(vc3From.x, vc3From.z), vc3Wall[intPoint], vc3Wall[intPoint + 1])
			if vc2Off.length() < fltNear or (vc2Off.dot(vc2Before) < 0.0 and vc2Off.length() < 3.0):
				return vc2Before.normalized()
	return Vector2.ZERO


## From the nearest place on a line to this place, seen from above.
static func _off_line(vc2From: Vector2, vc3A: Vector3, vc3B: Vector3) -> Vector2:
	return vc2From - Geometry2D.get_closest_point_to_segment(vc2From, Vector2(vc3A.x, vc3A.z), Vector2(vc3B.x, vc3B.z))


## The end this road has here, or -1.
func end_of(intRoad: int) -> int:
	for intEnd: int in arrEnds.size():
		if int(arrEnds[intEnd].road) == intRoad:
			return intEnd
	return -1
