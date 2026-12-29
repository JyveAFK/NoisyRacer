class_name PitStop
extends RefCounted
## Takes a rider that rides by itself into the bay (PitBay) and out again: on the lap it was given, or as soon as the fuel
## would not last another one. It picks a free box, does what needs doing, and lets whoever comes past go first.
##
## Drop it in: RaceEvent gives one to each rider in an event with stops (RoadBike.objStop), with intLap from laps_for().
## RoadBike.ride_among() asks it first: for the rivals, and for the player's bike on auto.

enum State { OUT, COMING, WORKING, LEAVING }

## It makes up its mind this far before its box (m), and brakes this hard for it on a dry road (m/s2).
const FLT_DECIDE: float = 700.0
const FLT_BRAKES: float = 5.0
## How fast it rides in the bay (m/s).
const FLT_SPEED: float = 14.0
## It moves over from this far before the bay until it is full, and back in the same way (m).
const FLT_OVER: float = 34.0
## Into its box over so many metres, and out again.
const FLT_IN: float = 9.0
## This near is there (m), and slower than this is standing (m/s).
const FLT_THERE: float = 1.2
const FLT_STANDING: float = 0.5
## Someone in its way for so long (s): then it does its jobs where it stands, or gives up.
const FLT_WAIT: float = 4.0
const FLT_GIVE_UP: float = 9.0
## The fuel it takes on lasts so many laps longer than it has to.
const FLT_SPARE: float = 0.3
## It counts on using this much fuel, against the usual.
const FLT_BURN: float = 1.04
## The tyres are changed from this much wear on.
const FLT_WORN: float = 0.3
## Riding out, it waits for someone coming past within this distance (m), for no longer than this (s).
const FLT_COMING: float = 24.0
const FLT_POLITE: float = 3.0

## After how many laps it stops.
var intLap: int = 1
var enmState: State = State.OUT
## Of ARR_BOXES, while it is on its way there or in it; else -1.
var intBox: int = -1

var _intLaps: int = 3
var _objLine: Line = null
var _intSkip: int = -1                         # it went past the bay after this many laps
var _intJobs: PackedInt32Array = PackedInt32Array()
var _fltFuelTo: float = 1.0
var _fltWaited: float = 0.0


## The way into the bay and out of it, in place of the route's own line.
class Line:
	extends RoadRoute
	var fltBox: float = 0.0
	var fltBike: float = 0.0

	func aside(fltAt: float, fltLine: float) -> float:
		var fltOnRoad: float = super.aside(fltAt, fltLine)
		return lerpf(fltOnRoad, lane(into(fltAt)), over(into(fltAt)))

	func into(fltAt: float) -> float:
		return wrapf(fltAt - fltPit, -length() * 0.5, length() * 0.5)

	## How far over it is, 0 on the road to 1 in the bay.
	func over(fltInto: float) -> float:
		return smoothstep(PitBay.FLT_EASE - 4.0 - FLT_OVER, PitBay.FLT_EASE - 4.0, fltInto) * (1.0 - smoothstep(PitBay.FLT_LONG - PitBay.FLT_EASE + 4.0, PitBay.FLT_LONG - PitBay.FLT_EASE + 4.0 + FLT_OVER, fltInto))

	## In the bay: how far right of the route's middle, so below 0.
	func lane(fltInto: float) -> float:
		var fltShare: float = smoothstep(FLT_IN + FLT_THERE, FLT_THERE, absf(fltInto - fltBox))
		return -objPit.edge(fltInto) - lerpf(PitBay.FLT_LANE_OUT - fltBike * 0.5, PitBay.FLT_BOX_OUT + fltBike * 0.8, fltShare)


func setup(nodBike: RoadBike, intLaps: int, intAfter: int) -> void:
	_intLaps = intLaps
	intLap = intAfter
	enmState = State.OUT
	intBox = -1
	_objLine = Line.new()
	for strWhat: String in ["vc3Points", "fltLeft", "fltRight", "fltMost", "fltShift", "objPit", "fltPit", "objPace"]:
		_objLine.set(strWhat, nodBike.objRoute.get(strWhat))
	_objLine.fltBike = nodBike.fltWider


## After how many laps one stop is enough for an event of this many.
static func laps_for(intLaps: int) -> PackedInt32Array:
	var intOut: PackedInt32Array = PackedInt32Array()
	var fltLasts: float = RideNeeds.tank_laps(intLaps) / FLT_BURN
	for intAfter: int in range(1, intLaps):
		if float(intAfter) <= fltLasts and float(intLaps - intAfter) <= fltLasts:
			intOut.append(intAfter)
	return intOut


## Rides the bike, when it has to do with the bay now. False leaves it to the usual riding.
func ride(nodBike: RoadBike, fltPace: float, fltLine: float, fltDelta: float) -> bool:
	if nodBike.objNeeds == null or nodBike.bolCrashed:
		_let_go(nodBike)
		return false
	var fltInto: float = _objLine.into(nodBike.fltAlong)
	if enmState == State.OUT and not _is_time(nodBike, fltInto):
		nodBike.intPitJob = -1
		return false
	if enmState == State.OUT:
		_choose_box(nodBike)
	var fltLeft: float = _objLine.fltBox - fltInto # To its box.
	if enmState == State.COMING and fltLeft < -FLT_IN: # Pushed past it.
		_intSkip = _laps_at(nodBike, fltInto)
		_go(nodBike)
	if enmState == State.LEAVING and (fltInto > PitBay.FLT_LONG + FLT_OVER or fltInto < -FLT_OVER):
		_let_go(nodBike)
		return false
	if enmState == State.WORKING and not nodBike.is_in_bay():
		_let_go(nodBike)
		return false
	if enmState == State.WORKING:
		_work(nodBike, fltDelta)
		return true
	var vc2Plan: Vector2 = _round_others(nodBike, fltLine, fltInto)
	var fltMost: float = vc2Plan.y
	if fltInto > -FLT_OVER * 0.5 and fltInto < PitBay.FLT_LONG - PitBay.FLT_EASE:
		fltMost = minf(fltMost, FLT_SPEED)
	if enmState == State.COMING:
		fltMost = minf(fltMost, maxf(sqrt(2.0 * FLT_BRAKES * nodBike.hold() * maxf(fltLeft - FLT_SPEED * 0.1, 0.0)), 1.2))
		if fltInto < 0.0: # Down to the speed of the bay by its beginning.
			fltMost = minf(fltMost, sqrt(FLT_SPEED * FLT_SPEED + 2.0 * FLT_BRAKES * nodBike.hold() * maxf(-fltInto - 6.0, 0.0)))
	var fltWanted: float = minf(RoadRider.speed(nodBike, nodBike.objRoute, fltLine) * fltPace, fltMost)
	nodBike.fltSteerOverride = RoadRider.steer(nodBike, _objLine, fltLine + vc2Plan.x)
	nodBike.fltThrottleOverride = RoadRider.throttle(nodBike, fltWanted)
	nodBike.fltBrakeOverride = RoadRider.brake(nodBike, fltWanted)
	nodBike.intPitJob = -1
	if enmState == State.COMING:
		_arrive(nodBike, fltLeft, fltDelta)
	return true


## Somebody else has the bars: it starts afresh when it gets them back.
func rest() -> void:
	enmState = State.OUT
	intBox = -1


## How many laps it will have done where the bay is, for the next time it gets there.
func _laps_at(nodBike: RoadBike, fltInto: float) -> int:
	var fltDone: float = float(nodBike.intLap - 1) * _objLine.length() + nodBike.fltRound
	return roundi((fltDone - fltInto - _objLine.fltPit) / _objLine.length())


## Near enough, and either its lap to stop or no fuel for another one.
func _is_time(nodBike: RoadBike, fltInto: float) -> bool:
	var fltTo: float = PitBay.ARR_BOXES[0] - fltInto
	if fltTo < 10.0 or fltTo > FLT_DECIDE:
		return false
	var intAfter: int = _laps_at(nodBike, fltInto)
	if intAfter < 1 or intAfter >= _intLaps or intAfter == _intSkip:
		return false
	var fltLasts: float = nodBike.objNeeds.laps_left() / FLT_BURN
	return fltLasts < float(_intLaps - intAfter) and (intAfter >= intLap or fltLasts < 1.0 + FLT_SPARE * 0.2)


## The box nearest to the way out that nobody is in or on the way to.
func _choose_box(nodBike: RoadBike) -> void:
	intBox = 0
	for intTry: int in range(PitBay.ARR_BOXES.size() - 1, -1, -1):
		var bolFree: bool = true
		for nodOther: RoadBike in nodBike.arrOthers:
			var bolThere: bool = nodOther.is_in_bay() and absf(_objLine.into(nodOther.fltAlong) - PitBay.ARR_BOXES[intTry]) < 4.0
			bolFree = bolFree and not bolThere and (nodOther.objStop == null or nodOther.objStop.intBox != intTry)
		if bolFree:
			intBox = intTry
			break
	_objLine.fltBox = PitBay.ARR_BOXES[intBox]
	enmState = State.COMING
	_fltWaited = 0.0


## On the road it goes round the others as usual; in the bay it only keeps behind them.
func _round_others(nodBike: RoadBike, fltLine: float, fltInto: float) -> Vector2:
	if _objLine.over(fltInto) < 0.25:
		return RaceTraffic.plan(nodBike, fltLine)
	var fltMost: float = INF
	for nodOther: RoadBike in nodBike.arrOthers:
		var fltAhead: float = nodBike.ahead(nodOther)
		if fltAhead <= 0.5 or fltAhead > 40.0 or nodOther.bolCrashed:
			continue
		var fltWide: float = RaceEvent.FLT_BIKE_WIDE + 0.35 + nodBike.fltWider + nodOther.fltWider
		var fltOwnThere: float = _objLine.aside(nodOther.fltAlong, fltLine)
		if absf(nodOther.fltAcross - fltOwnThere) < fltWide or (fltAhead < 5.0 and absf(nodOther.fltAcross - nodBike.fltAcross) < fltWide * 0.8):
			fltMost = minf(fltMost, maxf(RaceTraffic._behind(nodOther, fltAhead), 0.0))
	return Vector2(0.0, fltMost)


## Stops in its box, or where it can.
func _arrive(nodBike: RoadBike, fltLeft: float, fltDelta: float) -> void:
	var bolStands: bool = absf(nodBike.fltSpeed) < FLT_STANDING
	if fltLeft < FLT_THERE:
		nodBike.fltThrottleOverride = 0.0
		nodBike.fltBrakeOverride = 0.0 if bolStands else 0.5
	_fltWaited = _fltWaited + fltDelta if bolStands and fltLeft > FLT_THERE else 0.0
	if (bolStands and fltLeft < FLT_THERE and nodBike.is_in_bay()) or (_fltWaited > FLT_WAIT and nodBike.is_in_bay()):
		enmState = State.WORKING
		_fltWaited = 0.0
		_list_jobs(nodBike)
	elif _fltWaited > FLT_GIVE_UP:
		_intSkip = nodBike.intLap - 1
		_go(nodBike)


func _list_jobs(nodBike: RoadBike) -> void:
	var objNeeds: RideNeeds = nodBike.objNeeds
	var fltToGo: float = float(_intLaps - nodBike.intLap + 1) - _objLine.fltPit / _objLine.length()
	_fltFuelTo = minf((fltToGo * FLT_BURN + FLT_SPARE) / RideNeeds.tank_laps(_intLaps), 1.0)
	_intJobs = PackedInt32Array()
	if objNeeds.fltFuel < _fltFuelTo:
		_intJobs.append(RideNeeds.Job.FUEL)
	var enmBest: RideNeeds.Tyre = RideNeeds.suits(nodBike.fltSurface)
	if objNeeds.fltWear > FLT_WORN or objNeeds.enmTyre != enmBest:
		_intJobs.append(RideNeeds.Job.WET_TYRES if enmBest == RideNeeds.Tyre.WET else RideNeeds.Job.ROAD_TYRES)
	if objNeeds.fltToilet > 0.2:
		_intJobs.append(RideNeeds.Job.TOILET)


func _work(nodBike: RoadBike, fltDelta: float) -> void:
	nodBike.fltSteerOverride = 0.0
	nodBike.fltThrottleOverride = 0.0
	nodBike.fltBrakeOverride = 0.0
	while not _intJobs.is_empty():
		var bolDone: bool = nodBike.objNeeds.fltFuel >= _fltFuelTo if _intJobs[0] == RideNeeds.Job.FUEL else not nodBike.objNeeds.can_do(_intJobs[0]) or _is_new(nodBike, _intJobs[0])
		if not bolDone:
			nodBike.intPitJob = _intJobs[0]
			return
		_intJobs.remove_at(0)
	nodBike.intPitJob = -1
	_fltWaited += fltDelta
	if nodBike.objNeeds.is_away() or (_is_someone_coming(nodBike) and _fltWaited < FLT_POLITE):
		return
	_go(nodBike)


## Those tyres have just been put on.
static func _is_new(nodBike: RoadBike, intJob: int) -> bool:
	var enmTyre: RideNeeds.Tyre = RideNeeds.Tyre.WET if intJob == RideNeeds.Job.WET_TYRES else RideNeeds.Tyre.ROAD
	return intJob != RideNeeds.Job.TOILET and nodBike.objNeeds.enmTyre == enmTyre and nodBike.objNeeds.fltWear <= FLT_WORN


func _is_someone_coming(nodBike: RoadBike) -> bool:
	for nodOther: RoadBike in nodBike.arrOthers:
		var fltAhead: float = nodBike.ahead(nodOther)
		if fltAhead < 0.0 and fltAhead > -FLT_COMING and nodOther.fltSpeed > 2.0 and nodOther.fltAcross < -nodBike.objRoute.objPit.edge(PitBay.FLT_LONG) * 0.6:
			return true
	return false


func _go(nodBike: RoadBike) -> void:
	enmState = State.LEAVING
	intBox = -1
	nodBike.intPitJob = -1


func _let_go(nodBike: RoadBike) -> void:
	enmState = State.OUT
	intBox = -1
	nodBike.intPitJob = -1
