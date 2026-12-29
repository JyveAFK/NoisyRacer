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
## What the name of a route ridden backwards has after it.
const STR_BACK: String = " backwards"
## How fast to be where the road stops (m/s).
const FLT_DEAD_END: float = 2.0
## Faster than any bike: where no bend ahead holds it back (m/s).
const FLT_NO_BEND: float = 1000.0
## The racing line (Pace.bolLine): the road smoothed over this many points to each side, three times, less the same over
## INT_LINE_WIDE, which is what takes it wide before and after a bend.
const INT_LINE_NEAR: int = 5
const INT_LINE_WIDE: int = 22
## How much of that is ridden.
const FLT_LINE_SHARE: float = 1.6


## What a bike can do, for its racing speeds: the usual one, or what RoadBike.pace() says of its class.
class Pace:
	var fltTop: float = RoadNet.FLT_TOP_SPEED
	var fltCornering: float = RoadNet.FLT_CORNERING
	var fltBraking: float = RoadNet.FLT_BRAKING
	var fltAcceleration: float = RoadNet.FLT_ACCELERATION
	## With wings (MotorbikeController.fltDownforce): so much more cornering for each (m/s)2; the share of its braking that the tyres hold
	## at a standstill, and so much more of it for each (m/s)2; and how much harder it is pressed onto the road (m/s2 for each (m/s)2).
	var fltDownforce: float = 0.0
	var fltSlowBrakes: float = 1.0
	var fltFastBrakes: float = 0.0
	var fltPressed: float = 0.0
	## The share of its cornering in a bend to the left (a sidecar's chair is on that side).
	var fltToLeft: float = 1.0
	## How much further than a bike it reaches to each side (m), and whether it has a racing line of its own.
	var fltWider: float = 0.0
	var bolLine: bool = false
	## A roller skater's: the power of their legs over a lap (watts per kg), which then goes for fltAcceleration. 0 for an engine.
	var fltSkating: float = 0.0
	var fltRolling: float = SkateLegs.FLT_ROLLING # and what their wheels take (m/s2)

	func same_as(objOther: Pace) -> bool:
		return fltTop == objOther.fltTop and fltCornering == objOther.fltCornering and fltBraking == objOther.fltBraking \
				and fltAcceleration == objOther.fltAcceleration and fltToLeft == objOther.fltToLeft and fltWider == objOther.fltWider and bolLine == objOther.bolLine and fltSkating == objOther.fltSkating and fltRolling == objOther.fltRolling \
				and fltDownforce == objOther.fltDownforce and fltSlowBrakes == objOther.fltSlowBrakes and fltFastBrakes == objOther.fltFastBrakes and fltPressed == objOther.fltPressed

	## Sideways for this bend (1 / m, positive to the right), in m/s2.
	func cornering(fltBend: float) -> float:
		return fltCornering * (fltToLeft if fltBend < 0.0 else 1.0)

	## The fastest through this bend (1 / m, either way), with so much sideways (m/s2) at a standstill and fltHold of the full grip: wings
	## add to that the faster it goes, and past some speed as much as the bend takes.
	func through(fltBend: float, fltSideways: float, fltHold: float) -> float:
		return sqrt(maxf(fltSideways, 1.0) / maxf(fltBend - fltDownforce * fltHold, 0.0001))

	## How hard it brakes at this speed (m/s2).
	func brakes(fltSpeed: float) -> float:
		return fltBraking * minf(fltSlowBrakes + fltFastBrakes * fltSpeed * fltSpeed, 1.0)

	## The fastest that it stays on the road at, where that falls away this much (1 / m).
	func over_crest(fltFalls: float) -> float:
		return sqrt(MotorbikeController.FLT_GRAVITY / maxf(fltFalls - fltPressed, 0.0001))

	## How much faster it gets at this speed, on a road that climbs so many metres for each along (m/s2).
	func gains(fltSpeed: float, fltClimb: float) -> float:
		if fltSkating > 0.0:
			return SkateLegs.racing_push(fltSkating, fltSpeed, fltClimb, fltRolling)
		var fltShare: float = fltSpeed / (fltTop * 1.08)
		return fltAcceleration * (1.0 - fltShare * fltShare) - MotorbikeController.FLT_GRAVITY * fltClimb


var strName: String = ""
## The same route ridden the other way round, with a name, a start and a pit bay of its own; or null where that can't be
## done. RoadNet makes it, and its racing speeds are there once use_pace() was called. bolBack: this is such a one.
var objBack: RoadRoute = null
var bolBack: bool = false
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
## For each share of the grip that there are racing speeds for: what the bends and the braking for them allow, and
## nothing else, so it is far above any top speed on a straight.
var _dicBends: Dictionary[float, PackedFloat32Array] = {}
## At every point, how far left (below 0) and right of the line there is room to ride (m). Both are left of it
## where an island stands in the middle of the road.
var fltLeft: PackedFloat32Array = PackedFloat32Array()
var fltRight: PackedFloat32Array = PackedFloat32Array()
## The most there is anywhere on it: FLT_MOST, and more on a racetrack, which is wider. RoadNet fills in all three.
var fltMost: float = FLT_MOST
## Walls stand right beside it all the way, as through the streets of a town: no room to run wide.
var bolWalled: bool = false
## Seconds for a flying lap at those speeds.
var fltLapTime: float = 0.0
## Whose speeds those are. Change it with use_pace().
var objPace: Pace = Pace.new()
## The bay to stop in, a little way past the line, or null; and how far round the route it begins (m).
var objPit: PitBay = null
var fltPit: float = 0.0
## Where a racetrack wants its pit lane (x, z), if its map says so.
var vc2Pit: Vector2 = Vector2.INF
## At every point, how much a banked bend falls to the right for each metre across (below 0 to the left). RoadNet fills it
## in; empty is level.
var fltBank: PackedFloat32Array = PackedFloat32Array()
## The racing line, at every point: metres right of the middle. Empty without one.
var fltShift: PackedFloat32Array = PackedFloat32Array()


func length() -> float:
	return FLT_STEP * float(vc3Points.size() - (1 if bolOpen else 0))


## Any whole number as the number of a point: round and round a lap, but no further than the ends of an open way.
func on(intPoint: int) -> int:
	return clampi(intPoint, 0, vc3Points.size() - 1) if bolOpen else posmod(intPoint, vc3Points.size())


## The same for metres along it.
func keep_on(fltAlong: float) -> float:
	return clampf(fltAlong, 0.0, length()) if bolOpen else fposmod(fltAlong, length())


## How far past the line the bay to stop in begins (m), or below 0 how far before the next one, whichever is nearer.
func pit_past() -> float:
	return fltPit if fltPit <= length() * 0.5 else fltPit - length()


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


## Racing speeds and lap time for this bike from now on, and its line. Does nothing if they are for the same one.
func use_pace(objFor: Pace) -> void:
	if objPace.same_as(objFor) and not fltSpeeds.is_empty():
		return
	objPace = objFor
	_dicSlower.clear()
	_dicBends.clear()
	fltShift = PackedFloat32Array() # (Not in the way while the new one is worked out.)
	fltShift = _racing_line() if objPace.bolLine and not bolOpen else PackedFloat32Array()
	fltSpeeds = racing_speeds(1.0)
	fltLapTime = 0.0
	if not bolOpen:
		for fltSpeed: float in fltSpeeds:
			fltLapTime += FLT_STEP / fltSpeed


## The same route for another rider, with racing speeds of their own. The points and so on are shared, not copied.
func ridden_by(objFor: Pace) -> RoadRoute:
	var objOwn: RoadRoute = RoadRoute.new()
	for strWhat: String in ["strName", "bolBack", "bolOpen", "bolDeadEnd", "fltEnds", "intRoads", "bolForward", "bolDual", "vc3Points", "fltLeft", "fltRight", "fltMost", "bolWalled", "fltBank", "objPit", "fltPit"]:
		objOwn.set(strWhat, get(strWhat))
	objOwn.use_pace(objFor)
	return objOwn


## How far right of the middle the racing line is here (m); 0 for those without one.
func shift_at(fltAlong: float) -> float:
	if fltShift.is_empty():
		return 0.0
	var intPoint: int = mini(floori(keep_on(fltAlong) / FLT_STEP), fltShift.size() - 1)
	return lerpf(fltShift[intPoint], fltShift[on(intPoint + 1)], fposmod(fltAlong, FLT_STEP) / FLT_STEP)


## Wide into a bend, close to the inside, and wide out again, as far as there is room. A smoothed road cuts every
## corner: how far it is off the real one says where the inside is.
func _racing_line() -> PackedFloat32Array:
	var intCount: int = vc3Points.size()
	var vc2Road: PackedVector2Array = PackedVector2Array()
	for vc3Point: Vector3 in vc3Points:
		vc2Road.append(Vector2(vc3Point.x, vc3Point.z))
	var vc2Smooth: PackedVector2Array = vc2Road
	for intTime: int in 3:
		vc2Smooth = _smoothed(vc2Smooth, INT_LINE_NEAR)
	var fltOff: PackedFloat32Array = PackedFloat32Array()
	fltOff.resize(intCount)
	var vc2Off: PackedVector2Array = PackedVector2Array() # (As the x of points, for _smoothed().)
	for intPoint: int in intCount:
		var vc2Way: Vector2 = (vc2Road[(intPoint + 1) % intCount] - vc2Road[(intPoint - 1 + intCount) % intCount]).normalized()
		fltOff[intPoint] = clampf((vc2Smooth[intPoint] - vc2Road[intPoint]).dot(Vector2(-vc2Way.y, vc2Way.x)), -6.0, 6.0)
		vc2Off.append(Vector2(fltOff[intPoint], 0.0))
	var vc2Wide: PackedVector2Array = _smoothed(vc2Off, INT_LINE_WIDE)
	for intPoint: int in intCount: # Gently up to the ends of the room: a line that stops there with a corner is no line.
		fltOff[intPoint] = fltMost * tanh((fltOff[intPoint] - vc2Wide[intPoint].x) * FLT_LINE_SHARE / fltMost)
		vc2Off[intPoint].x = aside(float(intPoint) * FLT_STEP, fltOff[intPoint])
	vc2Off = _smoothed(_smoothed(vc2Off, 3), 3)
	for intPoint: int in intCount:
		fltOff[intPoint] = aside(float(intPoint) * FLT_STEP, vc2Off[intPoint].x)
	return fltOff


## The mean of each point and its neighbours, this many to each side, round and round.
static func _smoothed(vc2In: PackedVector2Array, intReach: int) -> PackedVector2Array:
	var intCount: int = vc2In.size()
	var vc2Out: PackedVector2Array = PackedVector2Array()
	vc2Out.resize(intCount)
	for intPoint: int in intCount: # (From the first one's place, as they are far from the world's middle.)
		vc2Out[intPoint] = vc2In[intPoint] - vc2In[0]
	var vc2Shifted: PackedVector2Array = vc2Out.duplicate()
	var vc2Sum: Vector2 = Vector2.ZERO
	for intNear: int in range(-intReach, intReach + 1):
		vc2Sum += vc2Shifted[posmod(intNear, intCount)]
	for intPoint: int in intCount:
		vc2Out[intPoint] = vc2In[0] + vc2Sum / float(intReach * 2 + 1)
		vc2Sum += vc2Shifted[(intPoint + intReach + 1) % intCount] - vc2Shifted[posmod(intPoint - intReach, intCount)]
	return vc2Out


## The nearest to fltLine metres right of the line that there is room for here (m): of the racing line, for a bike that has
## one, or else the middle. The answer is from the middle.
func aside(fltAlong: float, fltLine: float) -> float:
	if fltLeft.is_empty():
		return fltLine
	var intPoint: int = mini(floori(keep_on(fltAlong) / FLT_STEP), fltLeft.size() - 1)
	var intNext: int = on(intPoint + 1)
	var fltPart: float = fposmod(fltAlong, FLT_STEP) / FLT_STEP
	var fltEnd: float = lerpf(fltRight[intPoint], fltRight[intNext], fltPart)
	var fltLeast: float = minf(lerpf(fltLeft[intPoint], fltLeft[intNext], fltPart), fltEnd)
	if objPace.fltWider > 0.0: # Less room for something wide.
		var fltSpare: float = minf(objPace.fltWider * 0.5, (fltEnd - fltLeast) * 0.5)
		fltEnd -= fltSpare
		fltLeast += fltSpare
	return clampf(fltLine + shift_at(fltAlong), fltLeast, fltEnd)


## The place fltLine metres right of the line here, or as near as there is room for, in world positions.
func beside(fltAlong: float, fltLine: float = 0.0) -> Vector3:
	var vc3At: Vector3 = at(fltAlong)
	var fltAside: float = aside(fltAlong, fltLine)
	if fltAside == 0.0:
		return vc3At
	var vc3Way: Vector3 = at(fltAlong + FLT_STEP) - at(fltAlong - FLT_STEP)
	return vc3At + Vector3(-vc3Way.z, 0.0, vc3Way.x).normalized() * fltAside - Vector3(0.0, bank_at(fltAlong) * fltAside, 0.0)


## How much it falls to the right for each metre across here (below 0 to the left).
func bank_at(fltAlong: float) -> float:
	return _speed_in(fltBank, fltAlong) if not fltBank.is_empty() else 0.0


## Racing speed here (m/s), when the tyres have this share of their full grip.
func speed_at(fltAlong: float, fltHold: float = 1.0) -> float:
	return _blended(_speeds_for, fltAlong, fltHold)


## The most that the bends allow here with room to brake for the next one (m/s), whatever the bike's top speed is and
## however fast it came out of the last one.
func bend_speed_at(fltAlong: float, fltHold: float = 1.0) -> float:
	return _blended(_bends_for, fltAlong, fltHold)


## cbSpeeds gives the speeds at every point for one of ARR_HOLDS.
func _blended(cbSpeeds: Callable, fltAlong: float, fltHold: float) -> float:
	if fltHold >= 0.999:
		return _speed_in(cbSpeeds.call(ARR_HOLDS[0]), fltAlong)
	var intLess: int = 1
	while intLess < ARR_HOLDS.size() - 1 and fltHold < ARR_HOLDS[intLess]:
		intLess += 1
	var fltShare: float = clampf(inverse_lerp(ARR_HOLDS[intLess], ARR_HOLDS[intLess - 1], fltHold), 0.0, 1.0)
	return lerpf(_speed_in(cbSpeeds.call(ARR_HOLDS[intLess]), fltAlong), _speed_in(cbSpeeds.call(ARR_HOLDS[intLess - 1]), fltAlong), fltShare)


func _speed_in(fltIn: PackedFloat32Array, fltAlong: float) -> float:
	var intPoint: int = mini(floori(keep_on(fltAlong) / FLT_STEP), vc3Points.size() - 1)
	return lerpf(fltIn[intPoint], fltIn[on(intPoint + 1)], fposmod(fltAlong, FLT_STEP) / FLT_STEP)


func _speeds_for(fltHold: float) -> PackedFloat32Array:
	if fltHold >= 0.999:
		return fltSpeeds
	if not _dicSlower.has(fltHold):
		_dicSlower[fltHold] = racing_speeds(fltHold)
	return _dicSlower[fltHold]


func _bends_for(fltHold: float) -> PackedFloat32Array:
	if not _dicBends.has(fltHold):
		_speeds_for(fltHold) # (Works out both.)
	return _dicBends[fltHold]


## Works out the slower speeds now, so that the first wet corner doesn't have to wait for them.
func prepare_slower() -> void:
	for fltHold: float in ARR_HOLDS:
		_speeds_for(fltHold)


## The way it rides: the points of the route, or of the racing line.
func _ridden() -> PackedVector3Array:
	if fltShift.is_empty():
		return vc3Points
	var vc3Out: PackedVector3Array = PackedVector3Array()
	for intPoint: int in vc3Points.size():
		vc3Out.append(beside(float(intPoint) * FLT_STEP))
	return vc3Out


## As fast as each corner, and each crest in a bend, allows with this share of the full grip, then held back so there is room to brake and
## speed up. Twice round, so the start of the lap follows from its end.
func racing_speeds(fltHold: float) -> PackedFloat32Array:
	if bolOpen:
		return _open_speeds(fltHold)
	var intCount: int = vc3Points.size()
	var vc3Line: PackedVector3Array = _ridden()
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	fltOut.resize(intCount)
	var intLastBend: int = -INT_CREST_AHEAD - 1 # The nearest one that is ahead of the point, going backwards round it.
	for intRound: int in intCount + INT_CREST_AHEAD:
		var intOn: int = intCount + INT_CREST_AHEAD - 1 - intRound
		var intPoint: int = intOn % intCount
		var vc3Before: Vector3 = vc3Line[(intPoint - 3 + intCount) % intCount]
		var vc3After: Vector3 = vc3Line[(intPoint + 3) % intCount]
		var fltTurn: float = RoadPlanner.bend(vc3Before, vc3Line[intPoint], vc3After)
		var fltBend: float = absf(fltTurn)
		var fltPull: float = MotorbikeController.FLT_GRAVITY * fltBank[intPoint] * signf(fltTurn) if not fltBank.is_empty() else 0.0
		fltOut[intPoint] = objPace.through(fltBend, objPace.cornering(fltTurn) * fltHold + fltPull, fltHold)
		if fltBend >= FLT_CREST_BEND:
			intLastBend = intRound
		if intRound - intLastBend <= INT_CREST_AHEAD:
			var fltFalls: float = (2.0 * vc3Points[intPoint].y - vc3Before.y - vc3After.y) / (9.0 * FLT_STEP * FLT_STEP)
			fltOut[intPoint] = minf(fltOut[intPoint], objPace.over_crest(fltFalls))
	for intRound: int in intCount * 2:
		var intPoint: int = intCount - 1 - intRound % intCount
		var fltNext: float = fltOut[(intPoint + 1) % intCount]
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(fltNext * fltNext + 2.0 * objPace.brakes(fltNext) * fltHold * FLT_STEP))
	fltOut = _keep_bends(fltHold, fltOut)
	for intRound: int in intCount * 2:
		var intPoint: int = intRound % intCount
		var intBefore: int = (intPoint - 1 + intCount) % intCount
		var fltBefore: float = fltOut[intBefore]
		var fltClimb: float = (vc3Points[intPoint].y - vc3Points[intBefore].y) / FLT_STEP
		var fltPush: float = objPace.gains(fltBefore, fltClimb)
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(maxf(fltBefore * fltBefore + 2.0 * fltPush * FLT_STEP, 25.0)))
	return fltOut


## Notes these as what the bends allow. The answer is the same, but no faster than the bike goes.
func _keep_bends(fltHold: float, fltBends: PackedFloat32Array) -> PackedFloat32Array:
	_dicBends[fltHold] = fltBends
	var fltOut: PackedFloat32Array = fltBends.duplicate()
	for intPoint: int in fltOut.size():
		fltOut[intPoint] = minf(fltOut[intPoint], objPace.fltTop)
	return fltOut


## The same for an open way, whose two ends have nothing to do with each other: down to walking pace where the road
## stops.
func _open_speeds(fltHold: float) -> PackedFloat32Array:
	var intCount: int = vc3Points.size()
	var fltOut: PackedFloat32Array = PackedFloat32Array()
	fltOut.resize(intCount)
	var fltAfter: float = FLT_DEAD_END if bolDeadEnd else FLT_NO_BEND
	var fltTight: PackedFloat32Array = PackedFloat32Array() # Street corners are short: seen from closer by.
	fltTight.resize(intCount)
	for intPoint: int in range(2, intCount - 2):
		fltTight[intPoint] = absf(RoadPlanner.bend(vc3Points[intPoint - 2], vc3Points[intPoint], vc3Points[intPoint + 2]))
	var intLastBend: int = intCount + INT_CREST_AHEAD
	for intPoint: int in range(intCount - 1, -1, -1):
		var vc3Before: Vector3 = vc3Points[maxi(intPoint - 3, 0)]
		var vc3After: Vector3 = vc3Points[mini(intPoint + 3, intCount - 1)]
		var fltFast: float = FLT_NO_BEND
		if intPoint >= 3 and intPoint < intCount - 3:
			var fltBend: float = absf(RoadPlanner.bend(vc3Before, vc3Points[intPoint], vc3After))
			var fltCorner: float = maxf(fltBend, maxf(fltTight[intPoint], maxf(fltTight[intPoint - 1], fltTight[intPoint + 1]))) # (No faster before it is through.)
			var fltPull: float = MotorbikeController.FLT_GRAVITY * fltBank[intPoint] * signf(RoadPlanner.bend(vc3Before, vc3Points[intPoint], vc3After)) if not fltBank.is_empty() else 0.0
			fltFast = minf(objPace.through(fltCorner, objPace.fltCornering * objPace.fltToLeft * fltHold + fltPull, fltHold), fltFast)
			if fltBend >= FLT_CREST_BEND:
				intLastBend = intPoint
			if intLastBend - intPoint <= INT_CREST_AHEAD:
				var fltFalls: float = (2.0 * vc3Points[intPoint].y - vc3Before.y - vc3After.y) / (9.0 * FLT_STEP * FLT_STEP)
				fltFast = minf(fltFast, objPace.over_crest(fltFalls))
		if bolDeadEnd and intPoint >= intCount - 2:
			fltFast = FLT_DEAD_END
		fltAfter = minf(fltFast, sqrt(fltAfter * fltAfter + 2.0 * objPace.brakes(fltAfter) * fltHold * FLT_STEP))
		fltOut[intPoint] = fltAfter
	fltOut = _keep_bends(fltHold, fltOut)
	for intPoint: int in range(1, intCount):
		var fltBefore: float = fltOut[intPoint - 1]
		var fltClimb: float = (vc3Points[intPoint].y - vc3Points[intPoint - 1].y) / FLT_STEP
		var fltPush: float = objPace.gains(fltBefore, fltClimb)
		fltOut[intPoint] = minf(fltOut[intPoint], sqrt(maxf(fltBefore * fltBefore + 2.0 * fltPush * FLT_STEP, 25.0)))
	return fltOut


## How sharply it bends here, seen from above: 1 / radius, positive to the right.
func bend_at(fltAlong: float) -> float:
	return RoadPlanner.bend(at(fltAlong - 10.0), at(fltAlong), at(fltAlong + 10.0))


func uses(intRoad: int) -> bool:
	return intRoads.has(intRoad)
