class_name RoadRoute
extends RefCounted
## A way round the public roads: a list of whole roads, each ridden forwards or backwards, joined at
## the junctions with a proper corner. This is what a race is run on; every road not in it is closed.
##
## Drop it in: get one from RoadNet.arrRoutes. at() and side() give the line by distance; a lap
## starts again at the beginning. For a free ride (FreeRide) RoadNet.open_route() gives one that is only the way
## ahead (bolOpen): it is no lap, begins and ends, and goes straight on past both ends.

const FLT_STEP: float = 4.0
## How far from a junction the route leaves one road and has joined the next (m).
const FLT_TURN: float = 26.0

## How far to either side of this line helpers may ride (m), and what they keep from the tarmac's edge and from
## islands.
const FLT_MOST: float = 2.4
const FLT_FROM_EDGE: float = 1.35
const FLT_FROM_ISLAND: float = 0.8
## Shares of the tyres' full grip that there are racing speeds for; what lies between is blended.
const ARR_HOLDS: Array[float] = [1.0, 0.8, 0.6]
## A crest is taken with the wheels on the road where the road bends at least this much (1 / m) within so many
## points after it: in the air there is no turning, and a jump there ends in the wall.
const FLT_CREST_BEND: float = 0.0004
const INT_CREST_AHEAD: int = 20
## How fast to be where the road stops (m/s).
const FLT_DEAD_END: float = 2.0

var strName: String = ""
## Not a lap but a way with two ends, and whether the road itself stops at the last one.
var bolOpen: bool = false
var bolDeadEnd: bool = false
## Of an open way: how far along it each of its roads ends, at the middle of the junction there (m).
var fltEnds: PackedFloat32Array = PackedFloat32Array()
## Numbers in RoadNet.arrRoads, and whether each is ridden from its first junction to its second.
var intRoads: PackedInt32Array = PackedInt32Array()
var bolForward: Array[bool] = []
## Does it ride a dual carriageway of the island (IslandRoads)?
var bolDual: bool = false
var vc3Points: PackedVector3Array = PackedVector3Array()
## Racing speed at every point (m/s), from the corners, the braking for them and the hills, on a dry road with
## warm tyres.
var fltSpeeds: PackedFloat32Array = PackedFloat32Array()
## The same with only ARR_HOLDS of that grip, worked out when first asked for.
var _dicSlower: Dictionary[float, PackedFloat32Array] = {}
## At every point, how far left (below 0) and right of the line there is room to ride (m). Both are left of it
## where an island stands in the middle of the road.
var fltLeft: PackedFloat32Array = PackedFloat32Array()
var fltRight: PackedFloat32Array = PackedFloat32Array()
## Seconds for a flying lap at those speeds.
var fltLapTime: float = 0.0


func length() -> float:
	return FLT_STEP * float(vc3Points.size() - (1 if bolOpen else 0))


## Any whole number as the number of a point: round and round a lap, but no further than the ends of an open way.
func on(intPoint: int) -> int:
	return clampi(intPoint, 0, vc3Points.size() - 1) if bolOpen else posmod(intPoint, vc3Points.size())


## The same for metres along it.
func keep_on(fltAlong: float) -> float:
	return clampf(fltAlong, 0.0, length()) if bolOpen else fposmod(fltAlong, length())


## The middle of the route this far round it (m), curved smoothly between the points, in world positions.
func at(fltAlong: float) -> Vector3:
	var intSize: int = vc3Points.size()
	if bolOpen:
		if fltAlong <= 0.0:
			return vc3Points[0] + (vc3Points[1] - vc3Points[0]) * (fltAlong / FLT_STEP)
		if fltAlong >= length():
			return vc3Points[-1] + (vc3Points[-1] - vc3Points[-2]) * ((fltAlong - length()) / FLT_STEP)
		var fltHere: float = fltAlong / FLT_STEP
		var intHere: int = mini(floori(fltHere), intSize - 2)
		return vc3Points[intHere].cubic_interpolate(vc3Points[intHere + 1], vc3Points[maxi(intHere - 1, 0)], vc3Points[mini(intHere + 2, intSize - 1)], fltHere - float(intHere))
	var fltPoint: float = fposmod(fltAlong, length()) / FLT_STEP
	var intPoint: int = mini(floori(fltPoint), intSize - 1)
	return vc3Points[intPoint].cubic_interpolate(vc3Points[(intPoint + 1) % intSize], vc3Points[(intPoint - 1 + intSize) % intSize], vc3Points[(intPoint + 2) % intSize], fltPoint - float(intPoint))


## The nearest to fltLine metres right of the line that there is room for here (m).
func aside(fltAlong: float, fltLine: float) -> float:
	if fltLeft.is_empty():
		return fltLine
	var intPoint: int = mini(floori(keep_on(fltAlong) / FLT_STEP), fltLeft.size() - 1)
	var intNext: int = on(intPoint + 1)
	var fltPart: float = fposmod(fltAlong, FLT_STEP) / FLT_STEP
	var fltMost: float = lerpf(fltRight[intPoint], fltRight[intNext], fltPart)
	return clampf(fltLine, minf(lerpf(fltLeft[intPoint], fltLeft[intNext], fltPart), fltMost), fltMost)


## The place fltLine metres right of the line here, or as near as there is room for, in world positions.
func beside(fltAlong: float, fltLine: float = 0.0) -> Vector3:
	var vc3At: Vector3 = at(fltAlong)
	var fltAside: float = aside(fltAlong, fltLine)
	if fltAside == 0.0:
		return vc3At
	var vc3Way: Vector3 = at(fltAlong + FLT_STEP) - at(fltAlong - FLT_STEP)
	return vc3At + Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized() * fltAside


## Racing speed here (m/s), when the tyres have this share of their full grip.
func speed_at(fltAlong: float, fltHold: float = 1.0) -> float:
	if fltHold >= 0.999:
		return _speed_in(fltSpeeds, fltAlong)
	var intLess: int = 1
	while intLess < ARR_HOLDS.size() - 1 and fltHold < ARR_HOLDS[intLess]:
		intLess += 1
	var fltShare: float = clampf(inverse_lerp(ARR_HOLDS[intLess], ARR_HOLDS[intLess - 1], fltHold), 0.0, 1.0)
	return lerpf(_speed_in(_speeds_for(ARR_HOLDS[intLess]), fltAlong), _speed_in(_speeds_for(ARR_HOLDS[intLess - 1]), fltAlong), fltShare)


func _speed_in(fltIn: PackedFloat32Array, fltAlong: float) -> float:
	var intPoint: int = mini(floori(keep_on(fltAlong) / FLT_STEP), vc3Points.size() - 1)
	return lerpf(fltIn[intPoint], fltIn[on(intPoint + 1)], fposmod(fltAlong, FLT_STEP) / FLT_STEP)


func _speeds_for(fltHold: float) -> PackedFloat32Array:
	if fltHold >= 0.999:
		return fltSpeeds
	if not _dicSlower.has(fltHold):
		_dicSlower[fltHold] = racing_speeds(fltHold)
	return _dicSlower[fltHold]


## Works out the slower speeds now, so that the first wet corner doesn't have to wait for them.
func prepare_slower() -> void:
	for fltHold: float in ARR_HOLDS:
		_speeds_for(fltHold)


## As fast as each corner, and each crest in a bend, allows with this share of the full grip, then held back so there is room to brake and
## speed up. Twice round, so the start of the lap follows from its end.
func racing_speeds(fltHold: float) -> PackedFloat32Array:
	if bolOpen:
		return _open_speeds(fltHold)
	var intCount: int = vc3Points.size()
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	fltOut.resize(intCount)
	var intLastBend: int = -INT_CREST_AHEAD - 1 # The nearest one that is ahead of the point, going backwards round it.
	for intRound: int in intCount + INT_CREST_AHEAD:
		var intOn: int = intCount + INT_CREST_AHEAD - 1 - intRound
		var intPoint: int = intOn % intCount
		var vc3Before: Vector3 = vc3Points[(intPoint - 3 + intCount) % intCount]
		var vc3After: Vector3 = vc3Points[(intPoint + 3) % intCount]
		var fltBend: float = absf(RoadPlanner.bend(vc3Before, vc3Points[intPoint], vc3After))
		fltOut[intPoint] = minf(sqrt(RoadNet.FLT_CORNERING * fltHold / maxf(fltBend, 0.0001)), RoadNet.FLT_TOP_SPEED)
		if fltBend >= FLT_CREST_BEND:
			intLastBend = intRound
		if intRound - intLastBend <= INT_CREST_AHEAD:
			var fltFalls: float = (2.0 * vc3Points[intPoint].y - vc3Before.y - vc3After.y) / (9.0 * FLT_STEP * FLT_STEP)
			fltOut[intPoint] = minf(fltOut[intPoint], sqrt(MotorbikeController.FLT_GRAVITY / maxf(fltFalls, 0.0001)))
	for intRound: int in intCount * 2:
		var intPoint: int = intCount - 1 - intRound % intCount
		var fltNext: float = fltOut[(intPoint + 1) % intCount]
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(fltNext * fltNext + 2.0 * RoadNet.FLT_BRAKING * fltHold * FLT_STEP))
	for intRound: int in intCount * 2:
		var intPoint: int = intRound % intCount
		var intBefore: int = (intPoint - 1 + intCount) % intCount
		var fltBefore: float = fltOut[intBefore]
		var fltClimb: float = (vc3Points[intPoint].y - vc3Points[intBefore].y) / FLT_STEP
		var fltShare: float = fltBefore / (RoadNet.FLT_TOP_SPEED * 1.08)
		var fltPush: float = RoadNet.FLT_ACCELERATION * (1.0 - fltShare * fltShare) - 9.8 * fltClimb
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(maxf(fltBefore * fltBefore + 2.0 * fltPush * FLT_STEP, 25.0)))
	return fltOut


## The same for an open way, whose two ends have nothing to do with each other: down to walking pace where the road
## stops.
func _open_speeds(fltHold: float) -> PackedFloat32Array:
	var intCount: int = vc3Points.size()
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	fltOut.resize(intCount)
	var fltAfter: float = FLT_DEAD_END if bolDeadEnd else RoadNet.FLT_TOP_SPEED
	var fltTight: PackedFloat32Array = PackedFloat32Array() # Street corners are short: seen from closer by.
	fltTight.resize(intCount)
	for intPoint: int in range(2, intCount - 2):
		fltTight[intPoint] = absf(RoadPlanner.bend(vc3Points[intPoint - 2], vc3Points[intPoint], vc3Points[intPoint + 2]))
	var intLastBend: int = intCount + INT_CREST_AHEAD
	for intPoint: int in range(intCount - 1, -1, -1):
		var vc3Before: Vector3 = vc3Points[maxi(intPoint - 3, 0)]
		var vc3After: Vector3 = vc3Points[mini(intPoint + 3, intCount - 1)]
		var fltMost: float = RoadNet.FLT_TOP_SPEED
		if intPoint >= 3 and intPoint < intCount - 3:
			var fltBend: float = absf(RoadPlanner.bend(vc3Before, vc3Points[intPoint], vc3After))
			var fltCorner: float = maxf(fltBend, maxf(fltTight[intPoint], maxf(fltTight[intPoint - 1], fltTight[intPoint + 1]))) # (No faster before it is through.)
			fltMost = minf(sqrt(RoadNet.FLT_CORNERING * fltHold / maxf(fltCorner, 0.0001)), fltMost)
			if fltBend >= FLT_CREST_BEND:
				intLastBend = intPoint
			if intLastBend - intPoint <= INT_CREST_AHEAD:
				var fltFalls: float = (2.0 * vc3Points[intPoint].y - vc3Before.y - vc3After.y) / (9.0 * FLT_STEP * FLT_STEP)
				fltMost = minf(fltMost, sqrt(MotorbikeController.FLT_GRAVITY / maxf(fltFalls, 0.0001)))
		if bolDeadEnd and intPoint >= intCount - 2:
			fltMost = FLT_DEAD_END
		fltAfter = minf(fltMost, sqrt(fltAfter * fltAfter + 2.0 * RoadNet.FLT_BRAKING * fltHold * FLT_STEP))
		fltOut[intPoint] = fltAfter
	for intPoint: int in range(1, intCount):
		var fltBefore: float = fltOut[intPoint - 1]
		var fltClimb: float = (vc3Points[intPoint].y - vc3Points[intPoint - 1].y) / FLT_STEP
		var fltShare: float = fltBefore / (RoadNet.FLT_TOP_SPEED * 1.08)
		var fltPush: float = RoadNet.FLT_ACCELERATION * (1.0 - fltShare * fltShare) - 9.8 * fltClimb
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(maxf(fltBefore * fltBefore + 2.0 * fltPush * FLT_STEP, 25.0)))
	return fltOut


## How sharply it bends here, seen from above: 1 / radius, positive to the right.
func bend_at(fltAlong: float) -> float:
	return RoadPlanner.bend(at(fltAlong - 10.0), at(fltAlong), at(fltAlong + 10.0))


func uses(intRoad: int) -> bool:
	return intRoads.has(intRoad)
