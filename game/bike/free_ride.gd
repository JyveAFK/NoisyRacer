class_name FreeRide
extends Node
## Riding wherever there is a road, without a route. The bike still follows a RoadRoute, but an open one that is
## only the way ahead: this keeps making it, from the road the bike is on, past the junctions and straight on where
## there is a choice. Turn into another road, or round, and the way ahead starts again from there. With riding help a
## lean held towards a side road chooses it, and the bike then turns off there: when braking for it, close by, so
## that ordinary steering never does; riding by itself the lean is enough.
##
## Drop it in: a Node with nodTerrain and nodBike set. Call start_at(), start_near() or start_behind(), then put the bike on
## objRoute at fltStart; stop() ends it. changed tells the map about every new way ahead.

signal changed(objRoute: RoadRoute)

## The way is made longer when less than the first is left of it (m), to at least the second.
const FLT_LEAST_LEFT: float = 900.0
const FLT_AHEAD: float = 1400.0
## And no more than so many roads at once.
const INT_MOST_ROADS: int = 40
## This far off the way (m) and on another road, or facing back for this long (s), it starts again from there.
const FLT_OFF: float = 6.5
const FLT_BACK_TIME: float = 0.7
## A side road is one that turns off at least this much (radians).
const FLT_SIDE_ROAD: float = 0.35
## A lean held this long (s) chooses one: riding by itself up to the second ahead (m), with less help only this far
## before the corners of the junction (m) and the player braking at least so hard.
const FLT_HELD: float = 0.25
const FLT_CHOOSE_AUTO: float = 400.0
const FLT_CHOOSE: float = 60.0
const FLT_CHOOSE_BRAKE: float = 0.2
## What it takes to choose a road by itself (radians off straight on that it is worth): a dead end, a lane, a
## road ridden lately, and every step to a smaller kind of road (RoadLine.intRank), up to so many. The same name
## goes before all of that, unless the way there turns back more sharply than the last (radians).
const FLT_DEAD_END: float = 3.0
const FLT_LANE: float = 1.0
const FLT_LATELY: float = 0.7
const FLT_SMALLER: float = 0.5
const INT_SMALLER: int = 3
const FLT_SAME_NAME: float = 6.0
const FLT_SAME_TURN: float = 2.2
const INT_LATELY: int = 12
## What the map tool calls roads without a name.
const ARR_NO_NAME: Array[String] = ["Road", "Lane"]

@export var nodTerrain: NoiseTerrain
@export var nodBike: RoadBike

## The way ahead, or null when not riding freely, and where on it to get on (m).
var objRoute: RoadRoute = null
var fltStart: float = 0.0

var _objNet: RoadNet = null
## The roads ridden last, newest at the end.
var _intLately: PackedInt32Array = PackedInt32Array()
var _fltBack: float = 0.0
var _fltLeaning: float = 0.0
var _fltLeant: float = 0.0
var _bolChose: bool = false
var _intTask: int = -1
## Made by the worker, and for which way.
var _objMade: RoadRoute = null
var _fltWait: float = 0.0


func _ready() -> void:
	nodBike.moved.connect(_on_moved)
	nodBike.cbLost = find_again


func _exit_tree() -> void:
	_finish()


## A free ride from one of RoadNet.starts().
func start_at(objNet: RoadNet, dicStart: Dictionary) -> RoadRoute:
	return start_near(objNet, dicStart.at as Vector2, dicStart.way as Vector2)


## A free ride from the road nearest to this place, setting off this way as far as it can.
func start_near(objNet: RoadNet, vc2At: Vector2, vc2Way: Vector2) -> RoadRoute:
	_finish()
	_objNet = objNet
	_intLately.clear()
	_forget()
	var dicNear: Dictionary = objNet.nearest_road(vc2At)
	var intRoad: int = dicNear.road
	_make_now(intRoad, _is_forward(intRoad, float(dicNear.along), vc2Way), float(dicNear.along))
	return objRoute


## A free ride on the road somebody else is on, so far behind them (m), or where that road begins if it is nearer.
func start_behind(objNet: RoadNet, vc3At: Vector3, vc2Way: Vector2, fltGap: float) -> RoadRoute:
	start_near(objNet, Vector2(vc3At.x, vc3At.z), vc2Way)
	fltStart = maxf(fltStart - fltGap, 0.0)
	return objRoute


func stop() -> void:
	_finish()
	objRoute = null


## The road being ridden, by name.
func road_name() -> String:
	return _objNet.arrRoads[objRoute.intRoads[_item()]].strName if objRoute != null else ""


## Another start for the bike (after a crash far off, for one): the road nearest to this place.
func find_again(vc3At: Vector3) -> void:
	_finish()
	var dicNear: Dictionary = _objNet.nearest_road(Vector2(vc3At.x, vc3At.z))
	var intRoad: int = dicNear.road
	_make_now(intRoad, _is_forward(intRoad, float(dicNear.along), Vector2(nodBike.forward().x, nodBike.forward().z)), float(dicNear.along))
	nodBike.follow(objRoute, fltStart)


# ---------------------------------------------------------------- while riding

func _on_moved() -> void:
	if objRoute == null or nodBike.objRoute != objRoute:
		return
	if _intTask >= 0:
		if WorkerThreadPool.is_task_completed(_intTask):
			_swap()
		return
	var fltDelta: float = nodBike.fltClock - _fltWait
	_fltWait = nodBike.fltClock
	if nodBike.bolCrashed:
		_forget()
		return
	if _is_turned_round(fltDelta) or _is_on_another() or _is_choosing(fltDelta):
		return
	if not objRoute.bolDeadEnd and objRoute.length() - nodBike.fltAlong < FLT_LEAST_LEFT and objRoute.intRoads.size() - _item() < INT_MOST_ROADS:
		_make_from(_item(), -1)


func _forget() -> void:
	_fltBack = 0.0
	_fltLeaning = 0.0
	_fltLeant = 0.0
	_bolChose = false


## Which of the way's roads the bike is on.
func _item() -> int:
	for intItem: int in objRoute.fltEnds.size():
		if nodBike.fltAlong < objRoute.fltEnds[intItem]:
			return intItem
	return objRoute.intRoads.size() - 1


func _way(fltAlong: float) -> Vector2:
	var vc3Way: Vector3 = objRoute.at(fltAlong + 2.0) - objRoute.at(fltAlong - 2.0)
	return Vector2(vc3Way.x, vc3Way.z).normalized()


## Facing back along the road for a moment: the way is now that one. By itself it also does so where the road
## ends, and then turns round (RoadBike).
func _is_turned_round(fltDelta: float) -> bool:
	var vc2Facing: Vector2 = Vector2(nodBike.forward().x, nodBike.forward().z)
	var bolStop: bool = objRoute.bolDeadEnd and nodBike.is_auto() and objRoute.length() - nodBike.fltAlong < (9.0 if nodBike.fltSpeed < 3.0 else 0.5)
	_fltBack = _fltBack + fltDelta if vc2Facing.dot(_way(nodBike.fltAlong)) < -0.3 and not nodBike.is_auto() else 0.0
	if _fltBack < FLT_BACK_TIME and not bolStop:
		return false
	var intItem: int = _item()
	var intRoad: int = objRoute.intRoads[intItem]
	_make([intRoad], [not objRoute.bolForward[intItem]])
	return true


## Off the way, and on the tarmac of a road that is not in it.
func _is_on_another() -> bool:
	if absf(nodBike.fltAcross) < FLT_OFF:
		return false
	var objSpot: RoadSides.Spot = nodBike.spot()
	if objSpot.intRoad < 0 or objSpot.intRoad == objRoute.intRoads[_item()] or _objNet.is_shut(objSpot.intRoad):
		return false
	var objRoad: RoadLine = _objNet.arrRoads[objSpot.intRoad]
	var fltHere: float = objSpot.fltAlong
	if absf(objSpot.fltAcross) > objRoad.half(fltHere) + 1.0 or fltHere < _objNet.turn_at(objRoad, true) or fltHere > objRoad.length() - _objNet.turn_at(objRoad, false):
		return false
	_make([objSpot.intRoad], [_is_forward(objSpot.intRoad, fltHere, Vector2(nodBike.forward().x, nodBike.forward().z))])
	return true


func _is_forward(intRoad: int, fltAlong: float, vc2Way: Vector2) -> bool:
	var objRoad: RoadLine = _objNet.arrRoads[intRoad]
	var vc3Way: Vector3 = objRoad.at(fltAlong + 3.0) - objRoad.at(fltAlong - 3.0)
	return Vector2(vc3Way.x, vc3Way.z).dot(vc2Way) >= 0.0


## A lean held towards a side road ahead. Held again it takes the next sharper one there, or if there is no more on
## that side, straight on.
func _is_choosing(fltDelta: float) -> bool:
	if not nodBike.is_helped():
		return false
	var fltLean: float = nodBike.own_lean()
	if absf(fltLean) < 0.4 or signf(fltLean) != _fltLeant:
		_fltLeant = signf(fltLean) if absf(fltLean) >= 0.4 else 0.0
		_fltLeaning = 0.0
		_bolChose = false
		return false
	_fltLeaning += fltDelta
	if _bolChose or _fltLeaning < FLT_HELD:
		return false
	var intItem: int = _item()
	if intItem >= objRoute.intRoads.size() - 1:
		return false
	var fltFar: float = objRoute.fltEnds[intItem] - nodBike.fltAlong
	var intNode: int = _end_of(objRoute.intRoads[intItem], objRoute.bolForward[intItem])
	var fltRoom: float = fltFar - (_objNet.turn_at(_objNet.arrRoads[objRoute.intRoads[intItem]], not objRoute.bolForward[intItem]))
	if nodBike.is_auto():
		if fltFar > FLT_CHOOSE_AUTO:
			return false
	elif fltRoom > FLT_CHOOSE or nodBike.own_brake() < FLT_CHOOSE_BRAKE:
		return false
	# Slow enough for a corner by then?
	if nodBike.fltSpeed * nodBike.fltSpeed - 60.0 > 2.0 * objRoute.objPace.brakes(nodBike.fltSpeed * 0.7) * 0.85 * nodBike.hold() * fltRoom:
		return false
	var intNext: int = -1
	var fltNow: float = INF
	var fltBest: float = INF
	var arrWays: Array[Dictionary] = _ways_on(intNode, objRoute.intRoads[intItem], objRoute.bolForward[intItem])
	var intWas: int = objRoute.intRoads[intItem + 1] * 2 + int(objRoute.bolForward[intItem + 1])
	for dicWay: Dictionary in arrWays:
		if int(dicWay.key) == intWas:
			fltNow = float(dicWay.turn)
	for dicWay: Dictionary in arrWays:
		var fltTurns: float = float(dicWay.turn) * _fltLeant
		if fltTurns > FLT_SIDE_ROAD and fltTurns < fltBest and (fltNow * _fltLeant < FLT_SIDE_ROAD or fltTurns > fltNow * _fltLeant + 0.01):
			fltBest = fltTurns
			intNext = dicWay.key
	if intNext < 0: # None, or no more: straight on again.
		if fltNow * _fltLeant > 0.0 and fltNow * _fltLeant < FLT_SIDE_ROAD or absf(fltNow) < FLT_SIDE_ROAD:
			return false
		for dicWay: Dictionary in arrWays:
			if absf(float(dicWay.turn)) < fltBest:
				fltBest = absf(float(dicWay.turn))
				intNext = dicWay.key
	if intNext < 0 or intNext == intWas:
		return false
	_bolChose = true
	_make_from(intItem, intNext)
	return true


# ---------------------------------------------------------------- making the way ahead

func _end_of(intRoad: int, bolForward: bool) -> int:
	return _objNet.arrRoads[intRoad].intTo if bolForward else _objNet.arrRoads[intRoad].intFrom


## The roads one can go on with from the end of this one: {"key": its number * 2, + 1 forwards, "turn": how far to
## the right it turns off (radians), "road", "forward"}. Not back along the same one, nor across the grass of a dual
## carriageway.
func _ways_on(intNode: int, intRoad: int, bolForward: bool) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	var objJunction: RoadJunction = _objNet.junction_of(intNode)
	if objJunction == null:
		return arrOut
	var vc2In: Vector2 = Vector2.ZERO
	var intInto: int = -1
	for intEnd: int in objJunction.arrEnds.size():
		if int(objJunction.arrEnds[intEnd].road) == intRoad and bool(objJunction.arrEnds[intEnd].start) != bolForward:
			vc2In = -objJunction.way_out(intEnd)
			intInto = intEnd
	for intEnd: int in objJunction.arrEnds.size():
		var dicEnd: Dictionary = objJunction.arrEnds[intEnd]
		if int(dicEnd.road) == intRoad and bool(dicEnd.start) != bolForward:
			continue
		if _objNet.is_shut(int(dicEnd.road)): # Barriers stand across it.
			continue
		if intInto >= 0 and not objJunction.can_turn(intInto, intEnd):
			continue
		arrOut.append({"key": int(dicEnd.road) * 2 + int(bool(dicEnd.start)), "turn": vc2In.angle_to(objJunction.way_out(intEnd)), "road": int(dicEnd.road), "forward": bool(dicEnd.start)})
	return arrOut


## The way to go on by itself at the end of this road, as a key, or -1 where it stops: along the road of the same
## name, or else nearly straight on along the biggest.
func _straight_on(intRoad: int, bolForward: bool, intLately: PackedInt32Array) -> int:
	var objRoad: RoadLine = _objNet.arrRoads[intRoad]
	var fltBest: float = INF
	var intBest: int = -1
	for dicWay: Dictionary in _ways_on(_end_of(intRoad, bolForward), intRoad, bolForward):
		var objNext: RoadLine = _objNet.arrRoads[int(dicWay.road)]
		var fltHere: float = absf(float(dicWay.turn))
		if _objNet.junction_of(_end_of(int(dicWay.road), bool(dicWay.forward))) == null:
			fltHere += FLT_DEAD_END
		if objNext.bolLane and not objRoad.bolLane:
			fltHere += FLT_LANE
		if intLately.has(int(dicWay.road)):
			fltHere += FLT_LATELY
		if objNext.intRank >= 0 and objRoad.intRank >= 0:
			fltHere += FLT_SMALLER * float(clampi(objNext.intRank - objRoad.intRank, 0, INT_SMALLER))
		if objNext.strName == objRoad.strName and not ARR_NO_NAME.has(objRoad.strName) and absf(float(dicWay.turn)) < FLT_SAME_TURN:
			fltHere -= FLT_SAME_NAME
		if fltHere < fltBest:
			fltBest = fltHere
			intBest = dicWay.key
	return intBest


## Goes on from the end of these roads until the way is long enough. On a worker thread or the main one.
func _go_on(intRoads: PackedInt32Array, bolForward: Array[bool], fltLeft: float, intLately: PackedInt32Array) -> RoadRoute:
	var intBegan: int = intRoads.size()
	while fltLeft < FLT_AHEAD and intRoads.size() - intBegan < INT_MOST_ROADS:
		var intNext: int = _straight_on(intRoads[-1], bolForward[-1], intLately)
		if intNext < 0:
			break
		intLately.append(intRoads[-1])
		intRoads.append(intNext >> 1)
		bolForward.append((intNext & 1) == 1)
		fltLeft += _objNet.arrRoads[intNext >> 1].length()
	return _objNet.open_route(intRoads, bolForward, "Free ride")


## The way from this one of its roads on, with the one before it still behind. intNext is the way to take at its end
## (a key), or -1 to keep what was chosen and only make it longer.
func _make_from(intItem: int, intNext: int) -> void:
	var intFirst: int = maxi(intItem - 1, 0)
	var intRoads: PackedInt32Array = objRoute.intRoads.slice(intFirst, intItem + 1 if intNext >= 0 else objRoute.intRoads.size())
	var bolForward: Array[bool] = objRoute.bolForward.slice(intFirst, intItem + 1 if intNext >= 0 else objRoute.bolForward.size())
	var fltLeft: float = objRoute.length() - nodBike.fltAlong
	if intNext >= 0:
		intRoads.append(intNext >> 1)
		bolForward.append((intNext & 1) == 1)
		fltLeft = objRoute.fltEnds[intItem] - nodBike.fltAlong + _objNet.arrRoads[intNext >> 1].length()
	_begin(intRoads, bolForward, fltLeft)


func _make(intRoads: PackedInt32Array, bolForward: Array[bool]) -> void:
	_begin(intRoads, bolForward, 0.0)


func _begin(intRoads: PackedInt32Array, bolForward: Array[bool], fltLeft: float) -> void:
	_fltBack = 0.0
	_remember()
	_intTask = WorkerThreadPool.add_task(func() -> void: _objMade = _go_on(intRoads, bolForward, fltLeft, _intLately.duplicate()), true, "Way ahead")


func _remember() -> void:
	if objRoute == null:
		return
	for intItem: int in _item() + 1:
		if not _intLately.has(objRoute.intRoads[intItem]):
			_intLately.append(objRoute.intRoads[intItem])
	_intLately = _intLately.slice(-INT_LATELY)


## Puts the bike on the new way, at the same place.
func _swap() -> void:
	_finish()
	var vc3At: Vector3 = nodTerrain.to_world(nodBike.global_position)
	objRoute = _objMade
	fltStart = _place_on(objRoute, Vector2(vc3At.x, vc3At.z))
	nodBike.follow(objRoute, fltStart)
	changed.emit(objRoute)


func _finish() -> void:
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
	_intTask = -1


func _make_now(intRoad: int, bolForward: bool, fltAlong: float) -> void:
	var objRoad: RoadLine = _objNet.arrRoads[intRoad]
	var bolWay: Array[bool] = [bolForward]
	objRoute = _go_on([intRoad], bolWay, objRoad.length() - fltAlong if bolForward else fltAlong, _intLately.duplicate())
	var vc3At: Vector3 = objRoad.at(fltAlong)
	fltStart = _place_on(objRoute, Vector2(vc3At.x, vc3At.z))
	changed.emit(objRoute)


## The place on the first two of its roads that is nearest: further on it may come past again.
static func _place_on(objWay: RoadRoute, vc2At: Vector2) -> float:
	var fltBest: float = INF
	var intBest: int = 0
	var fltMost: float = objWay.fltEnds[mini(1, objWay.fltEnds.size() - 1)] + 30.0
	for intPoint: int in mini(ceili(fltMost / RoadRoute.FLT_STEP) + 1, objWay.vc3Points.size()):
		var fltFar: float = Vector2(objWay.vc3Points[intPoint].x, objWay.vc3Points[intPoint].z).distance_squared_to(vc2At)
		if fltFar < fltBest:
			fltBest = fltFar
			intBest = intPoint
	return float(intBest) * RoadRoute.FLT_STEP
